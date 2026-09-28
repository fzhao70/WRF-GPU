# Phase 19 — Idle optimization II (plan, 2026-09-27)

Branch `phase19_idle_optimization_II`, from `phase18_full_optimization` at `74e2f6ffe`.
Baseline binary: production **`d548df21`** (= track FINAL3 `75d1f935`, phase 18b). Record of how we
got here: `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md` §13 and
`SESSION_2026-09-27_PHASE18B_HANDOFF.md`.

**Goal.** Phase 18 cut GPU busy time and host page faults; the step is now dominated by the GPU
*waiting*. Phase 19 attacks that idle time first — MPI waits, host stalls, launch overhead — and then
finishes the performance items phase 18 left open.

## 1. Where the step goes now (measured)

Clean mean step, 4 x A100, radiation on (A/Bs 7621399/400/401): **5 km 0.11719 s, 2.5 km 0.23642 s,
1 km 0.8026 s**; 5 km is 1.83x a 128-core CPU node (0.2143 s).

Traced ordinary step, per rank (nsys N2, job 7622045, NVTX build `PROF_FINAL3`; nsys inflates the
step ~1.6x, so use for ranking only):

| ms / rank / step | 5 km N16 | **5 km now** | 2.5 km N16 | **2.5 km now** |
| --- | ---: | ---: | ---: | ---: |
| traced step | 221.7 | **186.5** | 379.5 | **296.1** |
| GPU busy | 75.7 | 59.9 (32%) | 175.6 | 133.6 (45%) |
| **idle in MPI** | 78.6 | **74.5 (40%)** | 107.7 | **105.7 (36%)** |
| **idle in host** | 39.5 | **33.6 (18%)** | 54.9 | **39.1 (13%)** |
| idle in kernel launch | 12.3 | 12.4 (6.6%) | 10.5 | 10.3 |
| idle in CUDA sync / other | 15.6 | 6.0 | 30.9 | 7.4 |

Phase 18b removed most of "host" and "other"; **MPI idle did not move** (78.6 -> 74.5 ms at 5 km) and
is now the largest block at both resolutions.

### 1.1 What the MPI idle is (5 km, rank 0, 51 ordinary steps, job 7622045)
* Per step: **116 `MPI_Isend` + 116 `MPI_Irecv` + 232 `MPI_Wait`**, i.e. ~58 halo exchanges with two
  neighbours each (2x2 decomposition). `MPI_Wait` = **76.1 ms/step**; `MPI_Allgather` 6 calls,
  2.6 ms; Isend/Irecv posting 2.1 ms.
* Wait durations: median **20 us**, p90 645 us, p99 2.1 ms; **61% of the wait time is in waits
  longer than 1 ms**. Transfer is not the cost: intra-node GPU MPI runs at 84 GB/s, 13.4 us at 64 KB
  (phase 18 N14), and ~95% of `MPI_Wait` was partner wait.
* The four ranks idle equally in MPI (72.0–76.0 ms): **no single slow rank**. A long wait means the
  partner has not finished the device work that precedes its send (pack after the queue drains).
  The halo exchange is on the critical path of every step.
* Where (the NVTX section that ran just before each out-of-section wait; 79% of the wait time is
  between sections, in `solve_em`'s own `HALO_EM_*` calls):

  | after section | ms/step | waits/step | mean wait |
  | --- | ---: | ---: | ---: |
  | `bc_2d_tim` | 10.33 | 24 | 431 us |
  | `calc_p_rho_tim` | 8.51 | 8 | 1,063 us |
  | `small_step_prep_tim` | 8.50 | 12 | 708 us |
  | `bc_end_tim` | 6.82 | 16 | 427 us |
  | `small_step_finish_tim` | 6.29 | 28 | 225 us |
  | `cald_p_rho_tim` (acoustic loop) | 5.74 | 40 | 143 us |
  | `spec_bdy_uv_tim` (acoustic loop) | 4.84 | 40 | 121 us |
  | `step_prep_tim` | 4.62 | 12 | 385 us |
  | `moist_phys_end_tim` | 4.53 | 4 | 1,132 us |
  | inside `physics_block_tim` | 10.02 | 32 | |

### 1.2 Host idle (5 km, fault trace 7621650, CPU page faults per rank per ordinary step)
78.5 total (N16: 126): unresolved PCs **32.1**; `NoahmpWRFmainMod` line 524 (the 11 static-field
copies read by `NoahmpGpuCapable`) **10.1**; `NoahmpDriverPrepare` 10.5; `module_surface_driver`
3730 (the host TH2 loop) **5.0**; `solve_em` 1086 3.0; `wrf_dm_tile_val_int` 2.8;
`phy_prep_part2` 2.5.

### 1.3 Kernels (5 km, per rank per ordinary step)
3,296 kernel launches per step; halo pack `f_pack_int_ikj` and unpack `f_unpack_int_ikj` run
**552 launches each** per rank per step (1.78 + 1.42 ms of kernel time); `zero_tend` 100 launches.
Largest kernels: YSU `ysu_373` **5.11 ms**, Noah-MP input map 1.72 ms + tile reset 1.13 ms (on an
all-water domain), `advect_scalar` family ~4.8 ms, `advance_mu_t` 1.48 ms. Radiation: the radiation
step costs 0.277 s against 0.095 s ordinary (5 km), i.e. ~23 ms per step on the mean (~19%).

## 2. Tracks — idle first

Sizes are ceilings from the traced budget (rank-only), not promises; every track is measured by a
palindrome A/B against `d548df21`.

### I0 — Baselines that phase 18 never took (measurement only, do first)
* 1- and 2-GPU arms (`real_case_{5km,2.5km,1km}_derecho_{1,2}a100`) on `d548df21`: scaling has not
  been measured since phase 16 (2->4 was 1.376x then). The 5 km domain keeps 4 A100s ~32% busy; the
  answer decides whether phase 19 optimises 4-GPU latency or per-GPU throughput.
* A cross-rank **per-exchange arrival-skew probe**: for each of the ~58 exchanges, the spread of the
  four ranks' `MPI_Isend` times (clock-aligned across ranks) and which rank is last. Tells I1/I2
  which exchanges are partner-compute bound. Tooling: `measure/nsys/` traces already have
  `MPI_P2P_EVENTS` per rank; see memory note on the RSL skew probe before trusting a guess.

### I1 — Halo aggregation and pack/unpack fusion (MPI idle + launch idle; bit identical)
Consecutive `HALO_EM_*` calls with no compute between them each pay a drain, a pack, a message pair
and an unpack (e.g. 24 waits after `bc_2d_tim`, 40 each after `cald_p_rho_tim` and
`spec_bdy_uv_tim`). Merge adjacent exchanges into one message per neighbour and one fused pack /
unpack kernel per exchange (1,104 launches per step today). Fewer synchronisation points is the only
lever on partner wait that does not change arithmetic. Ceiling: the launch share (12.4 ms) plus part
of the MPI idle. Expected output: byte identical.

### I2 — Overlap communication with interior compute (MPI idle)
Split the kernels feeding the costliest exchanges (§1.1: `calc_p_rho` 1.06 ms/wait,
`small_step_prep`, `moist_phys_end`, `bc_2d`) into boundary strips + interior: compute the strips,
start the exchange, compute the interior, then wait. **Lesson from phase 16 stage 1** (+1.5% as
built): it targeted the 6th largest exchange; start from the largest by §1.1 / I0, and keep the
queue-merge of SER (a single stream) so no drain is reintroduced. Expected output: byte identical
if the split does not reorder any reduction.

### I3 — Remaining host faults (host idle)
* Resolve the **32.1 unresolved-PC faults** first (`addr2line` on nsys `originalFaultPc`, memory note
  "UVM fault PC names the host routine").
* `NoahmpGpuCapable` re-reads XLAND/XICE/IVGTYP on the host every step (10.1 faults): these are
  static; cache the capability decision per domain and invalidate only when they change (e.g. sea-ice
  update), so the 11 static copies can move to the device.
* TH2 back on the device: measured **1 ULP** (85/124,002 points at 5 km) — allowed under the 1-ULP
  rule (5.0 faults). Binary `HRD_readers/bin_v1_th2device` is the tested version.
* `NoahmpDriverPrepare` (10.5), `phy_prep_part2`, `wrf_dm_tile_val_int`.

### I4 — Launch and synchronisation overhead
* Fuse `zero_tend` (100 launches/step) and other same-shape elementwise kernels.
* SER's untouched routine-exit drain groups: **diffusion, advection, moist** (SER batched only the
  largest groups; measured SER gain 0.1–1.0%).
* The 6 `MPI_Allgather` per step (2.6 ms): identify the caller (adaptive-dt reductions) and check
  whether one fused reduction suffices.

## 3. Unfinished optimisation carried over from phase 18

| item | state | what a retry needs | size (5 km unless stated) |
| --- | --- | --- | --- |
| **YSU staged kernel** (`tracks/YSU_intracol`, `f56722d5`) | rejected: `delta` 2 ULP at first order (oracle `tracks/YSU_oracle`, jobs 7619240/41) | make `delta` (`bl_ysu_col` line 1116, fed by 1027–1028) round exactly as the N8 kernel; re-run the v3 ULP oracle | YSU kernel 5.1 -> 1.1 ms; -2.6% / -4.7% / -4.3% mean at 5 / 2.5 / 1 km |
| **Total-sky fused SW solver** (`tracks/RAD_density` rad2 minus H2) | rejected: up to 4,068 ULP in `RTHRATENSW` (job 7618986) | evaluate the cloudy optics, `reftra_sw` and the combine loop exactly as `spcvmc_sw_gpt` (fp32 `exp_tbl` index and `zwo >= zwcrit` / `ze2 == 1` flips amplify 1 ULP); oracle `tracks/RAD_oracle` | radiation step: rad3 0.319 vs H2 0.311 vs now 0.277 s (different jobs; re-measure) |
| **Remaining radiation kernels** | not started | from the RAD trace (ms per radiation call): SW K_g total-sky part, LW `taumol` 15.0, SW optics 12.6, LW transport 12.2, LW `inatm` 7.1 **on only 5 thread blocks** | radiation ~19% of the mean step; ~1.5x RRTMGP.jl's per-column cost |
| **Noah-MP maps on an all-water domain** | open | restrict the input map (1.72 ms) and tile reset (1.13 ms) kernels to land columns (the column list exists) | ~2.8 ms GPU per step |
| **Persistent scratch for `advect_scalar_pd` / `horizontal_diffusion_s`** | open | allocate once instead of per call, so 1 km no longer depends on the undocumented `NVCOMPILER_ACC_POOL_THRESHOLD` (above 100 is silently ignored) | robustness; 1 km 2.9x slower without the threshold |
| TH2 on the device | passes (1 ULP), not taken | see I3 | inside noise; 5 faults/step |
| SER remaining drain groups | open | see I4 | <= ~1% |

Not performance, but open and blocking some decisions:
* **A real-case domain with land.** All three domains are open water; Noah-MP land physics has never
  run on the GPU in the real case, and several phase-19 items (I3 capability cache, Noah-MP maps)
  behave differently with land.
* **`real_case_1km_derecho_4a100`**: held on `adf15847` with `HOLD_BINARY` (7-day chain at segment 5
  of 14). Restart on `d548df21` or finish on the old binary — owner decision.

Closed — do not re-open without new evidence: R-LAG (host contention +28.3%), CUDA Graphs on
`advance_w` (-0.13%), `-Mstack_arrays` (crashes under `mem:managed`), MPI transport tuning (NVLink
speed already), `nproc_x/nproc_y = 1` decompositions, the LW column->lane mapping, N11 readback
batching (the syncs are OpenMPI's own; readbacks are 0.17% of the step).

## 4. Gates and measurement rules (unchanged from phase 18b)
* **Acceptance:** first-order difference <= 1 ULP on every WRF-facing output of a call (double-call
  oracle on identical inputs), same-binary repeat identity, 7-day 5 km PASS against the pristine
  4.8.0 CPU reference. Report ULPs, never `maxabs`. Bit-identical tracks (I1, I2, I4) need only the
  A/B `cmp` against the baseline plus the 7-day identity check.
* Timing: palindrome A/B in one job (`measure/ab/ab_job.pbs`), never across jobs; `cmp` against the
  baseline yourself (the harness only compares against S2).
* **Run nsys jobs one at a time** (4 of 4 concurrent N2 runs failed with "All event sources failed").
* Before any production build: check `HOLD_BINARY` files; `build_a100.pbs` stages automatically.
* Compare wrfout across different run lengths frame by frame, not by whole-file `cmp`.

## 5. Order
1. I0 (scaling baseline + skew probe) — measurement only, decides the balance between I1 and I2.
2. I1 halo aggregation + pack/unpack fusion, and I3 (unresolved PCs, capability cache, TH2) in
   parallel tracks — both expected bit identical.
3. I2 overlap on the largest exchanges from I0.
4. I4 and the §3 carry-overs, highest measured share first; YSU and SW retries only with the ULP
   oracle ready.
5. Land-domain case before any Noah-MP-specific change is declared done.
