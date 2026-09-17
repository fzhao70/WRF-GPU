### WRF-ARW Modeling System — OpenACC GPU fork  ###

This is WRF v4.8.0 with an OpenACC GPU port targeting large-eddy simulation on NVIDIA V100s
(NCAR Casper, nvhpc). How to configure, build, run and verify it is in
**[README.GPU.md](README.GPU.md)**. The upstream WRF readme is preserved at the bottom of this
file.

Current branch: `phase_13_test_real_case_1_pure_ocean`. Last phase completed: **Phase 13**
(2026-09-16) — a 250x250x60 specified-boundary **real case**, not an idealised LES. Phase 13
ported the specified lateral-boundary path, `sst_skin`/`sst_update`, four dycore routines, and
replaced YSU's per-column device allocation with a scratch pool. The step went **19.75 -> 1.155
s** on that case; radiation is now the bottleneck.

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
| YSU PBL | ported | wrapper tracked in `phys/`; the column routine is in the `phys/physics_mmm` submodule and is carried as `patches/ysu_gpu_workspace/` |
| YSU per-column scratch pool | ported | `phys/module_ysu_gpu_workspace.F`, tracked |
| Specified lateral boundaries (`spec_bdyupdate`, `zero_grad_bdy`, `spec_bdyupdate_ph`, open branches of `set_physical_bc2d/3d`) | ported | tracked in `share/`, `dyn_em/` |
| `sst_skin`, `sst_update` | ported | tracked in `phys/` |
| 2-D Smagorinsky (`km_opt=4`), `moist_physics_prep_em`, `rhs_ph`, `advect_scalar_pd` | ported | tracked in `dyn_em/` |

Two directories are **git submodules**, so edits inside them are invisible to this repository
and must be carried as patch files: `phys/noahmp` and `phys/physics_mmm`. This is why several of
the largest pieces of work above are patches rather than tracked source. `phys/physics_mmm` is
currently UNINITIALISED, so `git status` there prints nothing at all and any submodule
init/update silently destroys the edits — always check `patches/` before assuming a scheme's
source is tracked.

#### Measured results  ####

Each number is a controlled within-job A/B on a node verified private, against the four gates
in [UNIVERSAL_PORT_GATE.md](project_docs/reviews/UNIVERSAL_PORT_GATE.md).

| Port | Effect | Basis |
| --- | --- | --- |
| Noah-MP LSM | **2.3251× on the WRF step** (−56.991%) | `diagnostics/noahmp_port/w8_performance/W8_RESULTS.md` |
| `sfclayrev` | −29.3% on the step | roll-up citation, `PHASE_NOAHMP_PLAN.md:602` |
| Noah LSM | **−27.866%** on the 400³ all-land step | `project_docs/results/NOAH_PORT_RESULTS.md`, job 5630685 |
| RRTMG longwave | −6.46955 s/radiation call (−15.096%) | `diagnostics/lw16_discrepancy/README.md` |
| RRTMG shortwave | −3.16650 s/radiation call (−8.677%) | `diagnostics/sw17_validation/README.md` |
| Slab LSM | −7.404% on the 400³ step | `project_docs/results/SLAB_PORT_RESULTS.md`, job 5618127 |
| Asynchronous history I/O (quilting) | −9.95% wall at 11 writes/600 steps; −1.16% at 2 | `project_docs/results/PHASE10_TRACK_P_RESULTS.md` |
| **YSU scratch pool** | **16.26x on the step** (mean 18.784 -> 1.155 s; median 31.6x) | `diagnostics/ysu_p1b_20260916/RESULTS_INMODEL.md`, job 5950438 |
| Specified-BC group | −3.64% on the step | `diagnostics/phase13/PHASE13B_ATTRIBUTION_RESULTS.md`, job 5941702 |

**These numbers do not add, and most were never measured together.** Each of the pre-phase-13
rows was taken with one scheme under test; they share the same managed heap, the same four ranks
and the same four GPUs (`PHASE_NOAHMP_PLAN.md:602`). Treat those rows as per-scheme evidence,
not as a whole-model speedup.

**Phase 13 is the exception and supersedes the old "no binary has ever held every ported scheme"
statement for this configuration.** The phase-13 real case runs WSM6, RRTMG LW+SW, YSU, revised
MM5 surface layer and Noah-MP together in one binary, with the phase-13 ports on top, and was
measured end to end on one node: **19.75 -> 1.155 s/step**. The two phase-13 rows above are
within-binary A/B comparisons on that case, not per-scheme extrapolations. The older
`FINAL_COMBINED_INTEGRATION_PLAN.md` combined build remains unrun; it targets a different
(idealised) configuration.

#### Current state, honestly  ####

- **Radiation is now the bottleneck, and every profile predating 2026-09-16 is useless for
  targeting it.** With `radt=5` min at dt=40 s, RRTMG fires every 7.5 steps: ~5.78 s against
  ~0.577 s for an ordinary step, so 3 radiation steps are **55.6%** of a 27-step window. The old
  profiles were 92.7% YSU and say nothing about where time goes now. Get a fresh one before
  optimising anything.
- **The port is nearly clean of the device-heap allocation trap, and there is no second YSU
  hiding.** A static scan of the production binary (906 device functions, 5,807 device calls,
  all 184 `routine seq` routines) found **8 malloc sites** total, and a companion scan of seven
  other trap classes established **no new order-of-magnitude slowdown**. The one live offender
  is `vrtqdr_sw`'s `ztdn(klev+1)` in RRTMG shortwave. See
  [diagnostics/STATIC_SCAN_20260916.md](diagnostics/STATIC_SCAN_20260916.md).
- **Page-fault rankings predict direction, not magnitude.** Phase 13 measured a group
  accounting for 55.3% of GPU unified-memory page faults and got **3.6%** of runtime for it,
  because the GPU was busy 91.9% of the step and 92.7% of that was one kernel. Rank causes with
  faults; size work with time.

- **Noah-MP is finished, and there is little left to win.** Phase 10 established that the
  "2.84× unexplained cost gap" was an artifact of measuring the baseline on `casper25`, a
  degraded node. The corrected column-loop share is **65.73%**, not 83.71%, so the Amdahl
  ceiling on the WRF step is **2.918×, not 6.14×**. The delivered 2.3251× already implies 7.54×
  on the column loop, leaving 1.14–1.25× of headroom. The 4.06× target in earlier phase
  documents was never reachable. See [PHASE10_TRACK_N_RESULTS.md](project_docs/results/PHASE10_TRACK_N_RESULTS.md).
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

[diagnostics/STATIC_SCAN_20260916.md](diagnostics/STATIC_SCAN_20260916.md) (what static analysis
of the current binary does and does not show),
[README.GPU.md](README.GPU.md) (build and run), [UNIVERSAL_PORT_GATE.md](project_docs/reviews/UNIVERSAL_PORT_GATE.md)
(what a port must prove), [BENCHMARKS.md](project_docs/BENCHMARKS.md) (how to measure without fooling
yourself), [PROJECT_LOG.md](project_docs/PROJECT_LOG.md) (phases 0–3 history), and the per-phase records
`PHASE*_RESULTS.md` / `diagnostics/**/*.md`.

---

### Upstream WRF-ARW Modeling System  ###

We request that all new users of WRF please register. This allows us to better determine how to support and develop the model. Please register using this form:[https://www2.mmm.ucar.edu/wrf/users/download/wrf-regist.php](https://www2.mmm.ucar.edu/wrf/users/download/wrf-regist.php).

For an overview of the WRF modeling system, along with information regarding downloads, user support, documentation, publications, and additional resources, please see the WRF Model Users' Web Site: [https://www2.mmm.ucar.edu/wrf/users/](https://www2.mmm.ucar.edu/wrf/users/).
 
Information regarding WRF Model citations (including a DOI) can be found here: [https://www2.mmm.ucar.edu/wrf/users/citing_wrf.html](https://www2.mmm.ucar.edu/wrf/users/citing_wrf.html).

The WRF Model is open-source code in the public domain, and its use is unrestricted. The name "WRF", however, is a registered trademark of the University Corporation for Atmospheric Research. The WRF public domain notice and related information may be found here: [https://www2.mmm.ucar.edu/wrf/users/public.html](https://www2.mmm.ucar.edu/wrf/users/public.html).

