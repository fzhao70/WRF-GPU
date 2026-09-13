### WRF-ARW Modeling System — OpenACC GPU fork  ###

This is WRF v4.8.0 with an OpenACC GPU port targeting large-eddy simulation on NVIDIA V100s
(NCAR Casper, nvhpc). How to configure, build, run and verify it is in
**[README.GPU.md](README.GPU.md)**. The upstream WRF readme is preserved at the bottom of this
file.

Current branch: `phase11-large_scale_cu_pbl`. Last phase completed: **Phase 10** (2026-09-10).
Phase 11 (YSU PBL + KF-Eta cumulus for coarser grids) is in progress.

#### What is ported  ####

| Component | State | Where the code lives |
| --- | --- | --- |
| EM (LES) dycore | ported | tracked in `dyn_em/` |
| Periodic lateral boundaries | ported | tracked in `dyn_em/`, `share/` |
| Microphysics: Kessler, WSM5, WSM6, WSM7 | ported | tracked, **except** the WSM6 effectRad change, carried as `patches/physics_mmm_wsm6_effectRad_openacc.patch` |
| Revised MM5 surface layer (`sfclayrev`) | ported | tracked in `phys/` |
| RRTMG longwave + shortwave, full chain | ported | tracked in `phys/` |
| Thermal-diffusion slab LSM | ported | tracked in `phys/` |
| Noah LSM | ported | tracked in `phys/` |
| Noah-MP LSM | ported | **not in the live tree** — 385 files carried as `patches/noahmp_gpu_port/` |

Two directories are **git submodules**, so edits inside them are invisible to this repository
and must be carried as patch files: `phys/noahmp` and `phys/physics_mmm`. This is why the two
largest pieces of work above are patches rather than tracked source.

#### Measured results  ####

Each number is a controlled within-job A/B on a node verified private, against the four gates
in [UNIVERSAL_PORT_GATE.md](UNIVERSAL_PORT_GATE.md).

| Port | Effect | Basis |
| --- | --- | --- |
| Noah-MP LSM | **2.3251× on the WRF step** (−56.991%) | `diagnostics/noahmp_port/w8_performance/W8_RESULTS.md` |
| `sfclayrev` | −29.3% on the step | roll-up citation, `PHASE_NOAHMP_PLAN.md:602` |
| Noah LSM | **−27.866%** on the 400³ all-land step | `NOAH_PORT_RESULTS.md`, job 5630685 |
| RRTMG longwave | −6.46955 s/radiation call (−15.096%) | `diagnostics/lw16_discrepancy/README.md` |
| RRTMG shortwave | −3.16650 s/radiation call (−8.677%) | `diagnostics/sw17_validation/README.md` |
| Slab LSM | −7.404% on the 400³ step | `SLAB_PORT_RESULTS.md`, job 5618127 |
| Asynchronous history I/O (quilting) | −9.95% wall at 11 writes/600 steps; −1.16% at 2 | `PHASE10_TRACK_P_RESULTS.md` |

**These numbers do not add, and they have never been measured together.** Each was taken with
one scheme under test; they share the same managed heap, the same four ranks and the same four
GPUs (`PHASE_NOAHMP_PLAN.md:602`). **No binary has ever held every ported scheme at once** — the
private combined build is specified but has not been run
(`diagnostics/microphysics_1_4_6_24/FINAL_COMBINED_INTEGRATION_PLAN.md:22`). Treat the table as
per-scheme evidence, not as a whole-model speedup.

#### Current state, honestly  ####

- **Noah-MP is finished, and there is little left to win.** Phase 10 established that the
  "2.84× unexplained cost gap" was an artifact of measuring the baseline on `casper25`, a
  degraded node. The corrected column-loop share is **65.73%**, not 83.71%, so the Amdahl
  ceiling on the WRF step is **2.918×, not 6.14×**. The delivered 2.3251× already implies 7.54×
  on the column loop, leaving 1.14–1.25× of headroom. The 4.06× target in earlier phase
  documents was never reachable. See [PHASE10_TRACK_N_RESULTS.md](PHASE10_TRACK_N_RESULTS.md).
- **Any cross-job timing comparison with `casper25` on one side is suspect.** Check the node
  (`grep hostname: rsl.out.0000`) and check co-tenancy — Phase 10 excluded a fourth node whose
  `pbsnodes` snapshots showed another job sharing it.
- **Quilting is on** (`nio_tasks_per_group = 1` in `run/namelist.input`), and output is
  bit-identical to the unquilted arm. It needs **one extra MPI rank**; keeping the old rank
  count silently converts a compute rank into the I/O server.
- Phase 9's RRTMG residency merge passed for its declared single-domain scope but carries **ten
  recorded residuals**, including an accepted, unresolved vertical-geometry exposure. PASS there
  does not mean "no open items"; see [README.GPU.md](README.GPU.md).

#### Upstream WRF defects found and fixed here  ####

These are bugs in stock WRF v4.8.0, surfaced by gates built for the port rather than by the
port itself. Each is fixed in this fork, and each fix changes observable behaviour **only
where upstream was undefined**.

**1. The YSU wrapper writes uninitialized memory into `RQCBLTEN` / `RQIBLTEN`.**
`phys/module_bl_ysu.F`, found 2026-09-10.

`qctnp` is written only inside `if(f_qc)` and `qitnp` only inside `if(f_qi)`
(`phys/physics_mmm/bl_ysu.F90:1342,1356`). Both dummies are `intent(inout)`, so when the flags
are false the callee legitimately leaves them untouched. The wrapper, however, declares
`rqcblten_hv` / `rqiblten_hv` as local automatics, **never initializes them**, and scatters them
into `RQCBLTEN` / `RQIBLTEN` unconditionally (`module_bl_ysu.F.pre-gpu:262-263, 414, 464-465`).
So whenever `flag_qc` or `flag_qi` is false, WRF writes uninitialized stack memory into those
tendency arrays — defeating the driver's own zeroing at `phys/module_pbl_driver.F:1063`.

The fingerprint is a truncated pointer sitting in a double: observed
`0x000000000E304230` (≈ 2.17e-30) where 0.0 was expected.

Affects any configuration running YSU without cloud water or without cloud ice. `mp_physics=1`
(Kessler) is warm-rain with no ice, so it sets `flag_qi = .false.` — that is the shipped
`em_tropical_cyclone` configuration, where CPU and GPU builds would otherwise receive
*different* garbage and fail a bit-identity comparison for reasons unrelated to any port.

Fix: zero the qc/qi tendency staging before the call, in both the GPU and the host path of
`phys/module_bl_ysu.F`. Both then write 0.0 — exactly what `module_pbl_driver.F:1063` already
set — so behaviour is unchanged wherever upstream was defined and becomes deterministic where
it was not.

Found by `phys/ysu_gpu_oracle/run_wrapper_oracle.sh` (profiles P3/P4, `flag_qc=flag_qi=.false.`).
Kept honest by mutant W4, which deletes the initialization and must be detected.

**2. `get_pblh` can read past the top of the column.**
`phys/physics_mmm/bl_ysu.F90`, found 2026-09-10.

The lowest-500 m search `do while (zw1d(k) .le. 500.)` carries no upper bound, while both
sibling `do while` loops in the same routine do have bailouts. In any column where `zw1d` never
exceeds 500 m, `k` walks past `kte` and the loop reads out of bounds. Latent in the CPU code;
on device it would be silent corruption rather than a trap.

Fix: `if (k .ge. kte) exit` at the end of the loop body, which preserves behaviour for every
column that terminated normally before.

#### Where the detail lives  ####

[README.GPU.md](README.GPU.md) (build and run), [UNIVERSAL_PORT_GATE.md](UNIVERSAL_PORT_GATE.md)
(what a port must prove), [BENCHMARKS.md](BENCHMARKS.md) (how to measure without fooling
yourself), [PROJECT_LOG.md](PROJECT_LOG.md) (phases 0–3 history), and the per-phase records
`PHASE*_RESULTS.md` / `diagnostics/**/*.md`.

---

### Upstream WRF-ARW Modeling System  ###

We request that all new users of WRF please register. This allows us to better determine how to support and develop the model. Please register using this form:[https://www2.mmm.ucar.edu/wrf/users/download/wrf-regist.php](https://www2.mmm.ucar.edu/wrf/users/download/wrf-regist.php).

For an overview of the WRF modeling system, along with information regarding downloads, user support, documentation, publications, and additional resources, please see the WRF Model Users' Web Site: [https://www2.mmm.ucar.edu/wrf/users/](https://www2.mmm.ucar.edu/wrf/users/).
 
Information regarding WRF Model citations (including a DOI) can be found here: [https://www2.mmm.ucar.edu/wrf/users/citing_wrf.html](https://www2.mmm.ucar.edu/wrf/users/citing_wrf.html).

The WRF Model is open-source code in the public domain, and its use is unrestricted. The name "WRF", however, is a registered trademark of the University Corporation for Atmospheric Research. The WRF public domain notice and related information may be found here: [https://www2.mmm.ucar.edu/wrf/users/public.html](https://www2.mmm.ucar.edu/wrf/users/public.html).

