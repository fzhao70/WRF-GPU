### WRF-ARW Modeling System — OpenACC GPU fork  ###

This is WRF v4.8.0 with an OpenACC GPU port, developed on NVIDIA V100s (NCAR Casper) and now
measured primarily on NVIDIA A100s (NCAR Derecho). It started as a large-eddy-simulation port
and since phase 13 the driving case has been a **real case with specified lateral boundaries**.
How to configure, build, run and verify it is in **[README.GPU.md](README.GPU.md)**. The upstream
WRF readme is preserved at the bottom of this file.

Current branch: `phase17_real_multi_resolution`, opened 2026-09-20 off `phase16_async_overlap`
at `a0ca77806`. Last phase completed: **Phase 16** (2026-09-19). Phase 17 takes the same real
case to **2.5 km (500x500x60) and 1 km (1000x1000x60)** at 1, 2 and 4 A100s, because every
number below was measured at 250x250x60 and the port's open problems — 2->4 GPU scaling, the
RRTMG batch size, managed-memory behaviour — are all size-dependent. Its nine arms are built and
its assumptions are written down; **nothing in it has been run**. See
`diagnostics/phase17_multires_20260920/PLAN.md`.

Phases 14-16 were one continuous line of work on the **ordinary (non-radiation) step** of the
250x250x60 real case on 4 x A100, and they are the reason the fork is now faster than a CPU node
rather than slower:

| stage | 4xA100 ordinary s/step | vs previous | cumulative |
| --- | ---: | ---: | ---: |
| phase-13 tree, as measured at the start of phase 14 | 0.46448 | — | — |
| phase 14 action 1 — port five host-only BC/tendency routines | 0.30571 | **-34.18%** | -34.18% |
| phase 15 action 2 — port three more host-only routines | 0.21793 | **-29.64%** | -53.08% |
| phase 15 action 3 — port the residual host touches | 0.17637 | **-19.16%** | -62.03% |
| phase 16 stage 2c — asynchronous dycore + halo unpack | **0.16269** | **-7.46%** | **-64.98%** |

Every one of those steps is **bit identical** to the step before it, and every one is directives
only: not one executable statement, bound, guard or expression was changed. A 128-rank Derecho
CPU node runs the same case at **0.22734 s/step**, so four A100s went from 1.362x slower to
**1.397x faster**, and two A100s now match a whole CPU node (1.015x). Radiation was attacked
separately over the same period: the RRTMG SW column port, the LW `routine seq` conversion and
the A100 COLMAX retune are worth **-64.20%** of the incremental radiation cost on 4 x A100.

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
| **Phase 14:** `flow_dep_bdy`, `relax_bdytend_core`, `mass_weight`, `calculate_phy_tend`, the six `add_*` helpers behind `update_phy_ten` | ported | tracked in `share/module_bc.F`, `dyn_em/module_bc_em.F`, `dyn_em/module_em.F` |
| **Phase 15:** `spec_bdytend`, `spec_bdy_final`, `moist_physics_finish_em`, `phy_prep_part2`, `curvature`, plus the residual host nests in `pbl_driver` and `surface_driver` | ported | tracked in `share/module_bc.F`, `dyn_em/module_big_step_utilities_em.F`, `phys/module_pbl_driver.F`, `phys/module_surface_driver.F` |
| **Phase 16:** asynchronous dycore execution and halo unpack — 528 `async(1)` clauses, 125 `!$acc wait(1)` | ported | tracked across 9 files in `dyn_em/`, `share/`, `external/RSL_LITE/` |

Two directories are **git submodules**, so edits inside them are invisible to this repository
and must be carried as patch files: `phys/noahmp` and `phys/physics_mmm`. This is why several of
the largest pieces of work above are patches rather than tracked source. `phys/physics_mmm` is
currently UNINITIALISED, so `git status` there prints nothing at all and any submodule
init/update silently destroys the edits — always check `patches/` before assuming a scheme's
source is tracked.

#### Measured results  ####

Each number is a controlled within-job A/B on a node verified private, against the four gates
in [UNIVERSAL_PORT_GATE.md](project_docs/reviews/UNIVERSAL_PORT_GATE.md).

**Phases 14-16, 4 x A100 (Derecho), 250x250x60 real case, ordinary steps, radiation off.**
These *do* compound: each was measured against the binary the previous one produced, A-B-B-A
interleaved in one job on one node, and each is bit identical to its predecessor.

| Port | Effect | Basis |
| --- | --- | --- |
| Phase 14 action 1 — five host-only BC/tendency routines | **-34.18%** (0.46448 -> 0.30571) | commit `67ca39323`, build 7506118 / run 7507028 |
| Phase 15 R04 — `spec_bdytend` boundary strips | -10.40% on V100 (measured separately) | commit `5821945a8`, jobs 5970256 / 5970381 |
| Phase 15 action 2 — three more host-only routines | **-29.64%** (0.30975 -> 0.21793) | commit `c754b2dc5`, build 7528422 / A-B 7528507 |
| Phase 15 action 3 — the residual host touches | **-19.16%** (0.21817 -> 0.17637) | commit `1d5f40627`, build 7529422 / A-B 7529453 |
| Phase 16 stage 2a — asynchronous dycore | -5.37% (0.17581 -> 0.16605) | commit `a0ca77806`, job 7531128 |
| Phase 16 stage 2c — asynchronous halo **unpack**, two clauses | **-2.10%** (-> 0.16269) | commit `a0ca77806`, jobs 7531333, 7531402, 7539251 |

**Radiation, measured separately.** The V100 rows are per radiation call on the Casper case; the
A100 row is the incremental radiation cost on Derecho.

| Port | Effect | Basis |
| --- | --- | --- |
| RRTMG SW — column->lane mapping + 39-pool transpose + COLMAX 8192 | **-49.9% on the radiation call** (4.561 -> 2.286 s), wall -29.0% | commit `6e5f84369`, job 5973946 |
| RRTMG LW — solver stages to `!$acc routine seq` | **-16.03% on the radiation call** (2.2866 -> 1.9201 s), wall -6.02% | commit `3e2b76c2c`, jobs 5974103/5974113 |
| RRTMG SW — COLMAX 16384 on A100 | **-7.55%** incremental radiation (1.3915 -> 1.2864 s) | commit `287158b24`, job 7545578 |
| **the whole accepted radiation chain on 4 x A100** | **-64.20%** (3.5934 -> 1.2864 s); 8-step cycle 1.909x | `diagnostics/rrtmg_a100_changes_20260919/PROFILE_RESULTS.md` |

**Earlier per-scheme rows, mostly 4 x V100.** These were each taken with one scheme under test;
they share the same managed heap, the same four ranks and the same four GPUs. Treat them as
per-scheme evidence, **not** as a whole-model speedup, and **do not add them**.

| Port | Effect | Basis |
| --- | --- | --- |
| Noah-MP LSM | **2.3251× on the WRF step** (−56.991%) | `diagnostics/noahmp_port/w8_performance/W8_RESULTS.md` |
| `sfclayrev` | −29.3% on the step | roll-up citation, `PHASE_NOAHMP_PLAN.md:602` |
| Noah LSM | **−27.866%** on the 400³ all-land step | `project_docs/results/NOAH_PORT_RESULTS.md`, job 5630685 |
| RRTMG longwave (driver staging, step 16) | −6.46955 s/radiation call (−15.096%) | `diagnostics/lw16_discrepancy/README.md` |
| RRTMG shortwave (driver staging, step 17) | −3.16650 s/radiation call (−8.677%) | `diagnostics/sw17_validation/README.md` |
| Slab LSM | −7.404% on the 400³ step | `project_docs/results/SLAB_PORT_RESULTS.md`, job 5618127 |
| Asynchronous history I/O (quilting) | −9.95% wall at 11 writes/600 steps; −1.16% at 2 | `project_docs/results/PHASE10_TRACK_P_RESULTS.md` |
| **YSU scratch pool** | **16.26x on the step** (mean 18.784 -> 1.155 s; median 31.6x) | `diagnostics/ysu_p1b_20260916/RESULTS_INMODEL.md`, job 5950438 |
| Specified-BC group (phase 13) | −3.64% on the step | `diagnostics/phase13/PHASE13B_ATTRIBUTION_RESULTS.md`, job 5941702 |

Phase 13 and everything after it runs WSM6, RRTMG LW+SW, YSU, revised MM5 surface layer and
Noah-MP together in one binary and is measured end to end on one node. The older
`FINAL_COMBINED_INTEGRATION_PLAN.md` combined build remains unrun; it targets a different
(idealised) configuration.

#### Current state, honestly  ####

- **The fork now beats a CPU node on this case, and the margin is real but narrow.** 4 x A100 at
  0.16269 s/step against 128 Derecho CPU ranks at 0.22734 s/step is 1.397x; 2 x A100 is a tie
  (1.015x). That is a within-machine comparison on the same case and statistic. It replaces the
  older, worse picture in `real_case_5km_derecho_4a100/RESULTS.md`, which was measured on the
  phase-13 tree before any of phases 14-16 and which concluded that 4 x A100 ≈ 13 Genoa cores.
  **That document's conclusion is superseded; its provenance caveats on the CPU arms are not.**
- **Multi-GPU scaling is the open problem, and phase 16 did not move it.** 2->4 GPUs is
  **1.376x**, unchanged from 1.374x before the async port; 1->4 is 2.576x (64.4% efficiency).
  Async removed host- and launch-side stalls, which exist at every GPU count, and changed nothing
  about how much halo data crosses the wire or when. `diagnostics/phase16_async_overlap_20260919/STAGE4_RESULTS.md`
- **MPI idle is now the largest single bucket in the step** (0.09540 s/rank/step after stage 2a,
  against 0.07883 s of GPU kernel time). With radiation off it decomposes 30.1% rank skew /
  69.9% residual, and the residual is "transfer *plus post-barrier jitter*" by the probe's own
  definition. Overlapping the exchange with interior compute (stage 1) is the standing candidate;
  it is built and bit identical but was **+1.5% slower** as targeted, because it hit the 6th
  largest exchange.
- **NVHPC does not serialise the OpenACC async queue against the synchronous one.** Stage 2b
  removed the routine-exit drains and raced: two runs of the same binary differed in 57
  variables with radiation on. Zero cross-stream overlap in a trace proves nothing — only
  removing the synchronisation tests it. A correct 2b is worth ~2.4%.
- **The win in phases 14-15 was migration, not arithmetic.** The ported routines' own device
  time is single-digit milliseconds across 60 steps while the step fell tens of milliseconds
  *per step*. Unified-memory migration went 244.6 -> 59.0 MB per rank per step (-75.9%) and
  sections nobody edited got faster with it. Port host loops to stop the page ping-pong, not to
  speed up their own arithmetic.
- **`-Minfo` cannot settle whether a data clause fires.** It printed an UNBOUNDED implicit
  `copy` for three `IF(PRESENT(...))` arrays in `pbl_driver` that would have been ~51 MB per
  call. It does not fire. Only an `NVCOMPILER_ACC_TIME` dump, with the previous binary as the
  control, answered it — in both phase 14 and phase 15.
- **Column->lane mapping pays in RRTMG SW and loses in LW, on both devices.** SW's transport
  pools had no per-thread locality to lose; LW's `cldfmc(igc,lev)` already streams contiguously,
  so transposing it trades locality for coalescing and loses. The LW mapping path is **closed by
  measurement** on V100 (-14.4% best variant vs -16.0% for `routine seq` alone) and on A100
  (+3.81%). Do not re-open it.
- **The RRTMG SW COLMAX optimum is a column count near 16k, not a share of the device.** The
  device-fill target (27,648 columns on A100) was measured and is **1.30% WORSE** than 16384.
  The win is escaping starvation, not approaching residency. The plan to compute the batch at
  runtime from the SM count is withdrawn.
- **Any cross-job timing comparison with `casper25` on one side is suspect.** Check the node
  (`grep hostname: rsl.out.0000`) and check co-tenancy — Phase 10 excluded a fourth node whose
  `pbsnodes` snapshots showed another job sharing it.
- **Quilting is on** (`nio_tasks_per_group = 1` in `run/namelist.input`), and output is
  bit-identical to the unquilted arm. It needs **one extra MPI rank**; keeping the old rank
  count silently converts a compute rank into the I/O server.
- **Noah-MP is finished, and there is little left to win.** The "2.84× unexplained cost gap" was
  an artifact of measuring the baseline on `casper25`, a degraded node. The corrected
  column-loop share is **65.73%**, so the Amdahl ceiling on the WRF step is **2.918×, not
  6.14×**; the delivered 2.3251× already implies 7.54× on the column loop. See
  [PHASE10_TRACK_N_RESULTS.md](project_docs/results/PHASE10_TRACK_N_RESULTS.md).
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

[README.GPU.md](README.GPU.md) (build and run — read it before running anything),
[UNIVERSAL_PORT_GATE.md](project_docs/reviews/UNIVERSAL_PORT_GATE.md) (what a port must prove),
[BENCHMARKS.md](project_docs/BENCHMARKS.md) (how to measure without fooling yourself),
[diagnostics/STATIC_SCAN_20260916.md](diagnostics/STATIC_SCAN_20260916.md) (what static analysis
of the binary does and does not show), [PROJECT_LOG.md](project_docs/PROJECT_LOG.md) (phases 0–3
history).

Per-phase records for the current line of work, all under `diagnostics/`:

| Phase | Record |
| --- | --- |
| 14 — host-only BC/tendency hotspots | `diagnostics/phase14_hotspot_20260917/RESULTS.md`, `PORT_REPORT.md`, `RELAX_BDY_REPORT.md` |
| 15 — UVM fault attribution and the port it drove | `diagnostics/phase15_uvm_attrib_20260918/PORT_RESULTS.md`, `diagnostics/phase15_nsight_20260917/NONRADIATION_BOTTLENECKS_RANKED.md` |
| 16 — asynchronous execution | `diagnostics/phase16_async_overlap_20260919/` — `PLAN.md`, `RESULTS.md`, `STAGE0/2A/2B/2C/4_RESULTS.md`, `PROBE_RESULTS.md`, `stage2/DESIGN.md` |
| RRTMG on V100 | `diagnostics/rrtmg_v100_port_20260917/` — `PLAN.md` and `candidates/*/RESULTS.md` |
| RRTMG on A100 | `diagnostics/rrtmg_a100_changes_20260919/PROFILE_RESULTS.md` (with its two addenda) |
| 17 — the real case at three resolutions, 1 to 4 GPUs | `diagnostics/phase17_multires_20260920/PLAN.md`; the nine arms are `real_case_{5km,2.5km,1km}_derecho_{1,2,4}a100/` and the shared build is `real_case_multires_derecho_build/` — **scaffolding only, nothing run** |
| Derecho A100 hardware arms (pre-phase-14 baseline) | `real_case_5km_derecho_{1,2,4}a100/RESULTS.md` — **superseded on performance**, see above |

Only markdown records and small result packets under `diagnostics/` are tracked; the run trees,
binaries and profiles are not (see `.gitignore`).

---

### Upstream WRF-ARW Modeling System  ###

We request that all new users of WRF please register. This allows us to better determine how to support and develop the model. Please register using this form:[https://www2.mmm.ucar.edu/wrf/users/download/wrf-regist.php](https://www2.mmm.ucar.edu/wrf/users/download/wrf-regist.php).

For an overview of the WRF modeling system, along with information regarding downloads, user support, documentation, publications, and additional resources, please see the WRF Model Users' Web Site: [https://www2.mmm.ucar.edu/wrf/users/](https://www2.mmm.ucar.edu/wrf/users/).
 
Information regarding WRF Model citations (including a DOI) can be found here: [https://www2.mmm.ucar.edu/wrf/users/citing_wrf.html](https://www2.mmm.ucar.edu/wrf/users/citing_wrf.html).

The WRF Model is open-source code in the public domain, and its use is unrestricted. The name "WRF", however, is a registered trademark of the University Corporation for Atmospheric Research. The WRF public domain notice and related information may be found here: [https://www2.mmm.ucar.edu/wrf/users/public.html](https://www2.mmm.ucar.edu/wrf/users/public.html).

