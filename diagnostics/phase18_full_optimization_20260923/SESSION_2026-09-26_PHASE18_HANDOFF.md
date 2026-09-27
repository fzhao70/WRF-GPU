# Phase 18 handoff — 2026-09-23 to 2026-09-26

**Start here.** This is the state of the port at the end of phase 18 and the order to continue
in. The research log with every measurement is `PHASE18_LESSONS_AND_PLAN.md` in this folder
(§1–9 survey and plan, §10–12 measured); where this file and the log disagree, the log's later
sections are the measured ones.

All timing is on **4 x A100 (Derecho)**, real case with specified BCs, radiation on, `radt=5`,
adaptive dt (it sits at its cap: 40 s at 5 km), unless stated. "Mean" is the whole-step mean,
"ordinary" excludes radiation steps. Every A/B is a palindrome in one job on one node against the
phase-17 binary S2 (`d417be8d`), 40 simulated minutes (20 at 1 km).

---

## 1. Headline

| | S2 (phase 17) | HEAD (phase 18) | N16 (phase 18, after HEAD) |
| --- | ---: | ---: | ---: |
| 5 km mean step | 0.29569 s | 0.17609 s (**-40.45%**) | 0.16182 s (**-8.43%** vs HEAD) |
| 2.5 km mean step | 0.64771 s | 0.38823 s (**-40.06%**) | 0.32684 s (**-15.15%**) |
| 1 km mean step | 1.757 s | 1.281 s (**-27.1%**) | 1.0635 s (**-16.90%**) |
| 5 km vs 128-core CPU node (pristine 4.8.0, ifort, mean 0.2143 s) | CPU 1.38x faster | GPU **1.22x** faster | GPU **1.32x** faster |

* HEAD = the RRTMG LW/SW rewrite (spread over g-points and layers) + N8 (YSU pool slot-first).
* N16 = both Noah-MP maps and six surface-driver host loops on the device together.
* HEAD **passed the 7-day verification** at 5 km against pristine WRF 4.8.0 on 128 CPU ranks
  (RMSE ratio to S2's 1.004–1.021 on T2/Q2/PSFC/GLW/SWDOWN/OLR); the 7-day wall was 2,869 s vs S2's
  4,506 s and the CPU node's 3,482 s. N16 is bit identical to HEAD at all three resolutions.
* 1 km needs `NVCOMPILER_ACC_POOL_THRESHOLD` (now 100 in production); without it HEAD's 1 km
  ordinary step is 2.9x slower.

## 2. Where everything is

### 2.1 Git

| ref | commit | contents |
| --- | --- | --- |
| `phase18_full_optimization` (pushed) | `e93b75127` | everything below |
| `gpu-porting` (main, pushed) | `ea9763b15` | merge of the branch at `c2f04b734` — **does not yet have** `f7cca379b` (READMEs), `3eb5d612e` (N16), `e93b75127` (records) |

Phase-18 commits, oldest first: `504174cf4`, `0e00c2d0a` (survey), `dd027afe6` (N8), `d0bdcd426`,
`3614a6a87`, `88b8122d3` (RRTMG), `ce046e81c` (arm decomposition comments + pool threshold 100),
`c2f04b734` (records + harness), `f7cca379b` (READMEs), `3eb5d612e` (N16), `e93b75127` (records).

Submodule carriers — edits inside these are invisible to git and live as patches:
* `phys/physics_mmm/bl_ysu.F90` -> `patches/ysu_gpu_workspace/` then `patches/ysu_pool_slot_first/`
  (N8; `.before`/`.after` copies and SHA256SUMS).
* `phys/noahmp/drivers/wrf/{NoahmpWRFmainMod,NoahmpDriverMainMod,NoahmpGpuDriverMod}.F90` ->
  `patches/noahmp_gpu_port/` stages 01–04 (04 = N16); `sha256sum -c
  patches/noahmp_gpu_port/SHA256SUMS.txt` must pass in the working tree.

Not committed on purpose: `real_case_1km_derecho_4a100/chain/{history,state}.txt` (live chain
state), `real_case_multires_derecho_build/{build,bin}.adf15847/` (the old production tree kept for
rollback), the phase-17 `patches/phase17_candidates/` and verify plots (not phase-18 work), and all
track trees, runs and traces (`.gitignore`).

### 2.2 Binaries

| sha (first 8) | what | where |
| --- | --- | --- |
| `adf15847` | pre-phase-17 production (2026-09-20) | `real_case_1km_derecho_4a100/bin` (held), every other arm's `bin/prev_adf15847/`, `real_case_multires_derecho_build/bin.adf15847/` |
| `d417be8d` | S2, the A/B baseline | `diagnostics/phase17_surface_driver_port_20260920/bin_S2/` |
| `1dc82e79` | HEAD (track build) | `tracks/HEAD_combined/bin` |
| `c43dbbe4` | **HEAD, production build** — output byte-identical to `1dc82e79` (A/B 7611192) | `real_case_multires_derecho_build/bin`, **8 of 9 arms** |
| `00217eaf` | N16 (track build) | `tracks/N16_noahmp_maps/bin` |
| `8ccc6294` | HEAD + NVTX markers (profiling only) | `tracks/PROF_HEAD/bin` |
| `6d3ceb41` | PROF_HEAD + phase-17 NM (fault attribution only) | `tracks/NM_PROF/bin` |
| `36221448` | HEAD + `advance_w` CUDA Graph (closed) | `tracks/G_GRAPH/bin` |

### 2.3 Production

* `real_case_multires_derecho_build/` was refreshed from `f7cca379b` (`refresh_sources.sh`, 17 files)
  plus `bl_ysu.F90` set by hand from `patches/ysu_pool_slot_first/bl_ysu.F90.after` (recorded in
  `provenance/SOURCE_REFRESH.txt`); all 1,310 compiled sources then matched the HEAD track tree, and
  `configure.wrf` matched. **`refresh_sources.sh` only sees git-tracked files** — submodule carriers
  must be applied by hand and checked with the manifest comparison (§5, trap 7).
* `real_case_1km_derecho_4a100` is **held on `adf15847`**: its 7-day chain finished segments 0–4 of 14
  on that binary and is paused (nothing queued). Staging would make segments 5–13 run on a different
  binary.
* N16 is **not** in production.
* `NVCOMPILER_ACC_POOL_THRESHOLD=100` is exported in `real_case_multires_derecho_build/environment.sh`
  (every arm's `environment.sh` is a **symlink** to it) and forwarded by `mpiexec -x` in all 18 arm
  run scripts.

## 3. The ledger (what was built, measured, and decided)

| item | result | status | record |
| --- | --- | --- | --- |
| R-LW 1-3, R-SW 4a-4d (RRTMG rewrite) | radiation step -67.5%, mean -36.7% (5 km); identical to the previous step under `-Mnofma -Kieee`, not under normal flags | **committed, in production** | §10.3, `tracks/RLW*/RESULT_*.md` |
| N8 YSU pool slot-first | ordinary -7.35%, mean -3.86%; YSU kernel 16.47 -> 5.49 ms | **committed, in production** | §10.1 |
| HEAD 7-day at 5 km | PASS vs 4.8.0 CPU (ratios 1.004–1.021) | done | §12.8, `gpu7day_5km_head/` |
| Pool threshold (N1) | required at 1 km; 80–100 equal, 200 ignored; bit identical | **adopted = 100** | §10.2, §12.3, `real_case_multires_derecho_build/README.md` |
| N4 decomposition | 1x4 +6.8%, 4x1 +3.4% vs 2x2 | closed (rule written into namelists) | `measure/ab/RESULT_N4_decomposition.md` |
| N16 Noah-MP maps together | -8.43% / -15.15% / -16.90% (5 / 2.5 / 1 km), bit identical | **committed**, not in production | §12.7, §12.9 |
| N5 `-Mstack_arrays` | `CUDA_ERROR_ILLEGAL_ADDRESS` under `mem:managed` | closed | §10.1 |
| R-LAG (host RRTMG, lagged) | host contention +28.3% on the GPU step > the 16–19% radiation left | **stopped 2026-09-26** (owner decision) | §12.2 |
| N3 CUDA Graphs | `advance_w` graph bit identical, -0.13% (noise); ceiling ~8% of a traced step, fragmented | closed | §12.6 |
| N14 MPI transport | intra-node GPU MPI 84 GB/s, 13.4 us at 64 KB under the masked binding; ~95% of `MPI_Wait` is not transfer | closed (no MPI tuning) | §12.5 |
| RLW1 LW kernel split alone | +1.84% | kept only as R-LW step 1 | §10.1 |
| Cloud bias vs the old reference | the WRF version (4.7.0som -> 4.8.0: QCLOUD +55.1%), not the port (+0.61%) | settled | `cloud_bias/RESULT.md` |

## 4. Where the time still goes (5 km, HEAD; N16 not yet re-profiled)

From N2 on HEAD (job 7602403, nsys, traced step 238 ms vs 142 ms clean — rank only, not absolute):
GPU busy 30%, idle in MPI 34%, idle in host 25%, launch + sync + other 12%. Phase 18 cut GPU busy
only; every idle component was unchanged from S2. The largest idle block was the surface driver
(47 ms per traced step at 5 km, 126 ms at 2.5 km), which N16 addressed. Remaining known host-fault
sites (N15, base trace, faults per rank per step): `cal_deform_and_div` 26.2
(`dyn_em/module_diffusion_em` generated lines 824, 1012, 1229, 1249 — edge-row and boundary-copy
host loops, each after an `!$acc wait(1)`), unresolved PCs 26, `phy_prep_part2`, `dm_tile_val_int`.
Inside the surface driver on HEAD there were also a per-step whole-domain `update host` of Noah-MP
inputs (`NoahmpGpuDriverMod.F90:2121`, 5.8 ms traced) and 103 runtime-issued `cuMemPrefetchAsync`
per step (9.5 ms traced); whether N16 changed them is unmeasured.

## 5. Traps found this phase (each cost a job or nearly corrupted a result)

1. **`environment.sh` in every arm is a symlink** to `real_case_multires_derecho_build/environment.sh`.
   `sed -i` on the link replaces it with a copy; edit the target.
2. **`flock` in `infra/build_tree.pbs` does not lock across nodes.** Two builds of one tree ran at
   once. Confirm the previous job is `F` (`qstat -x <id>`) before resubmitting; `qstat -u` lags
   `qdel`/`qsub` by a minute or more.
3. **`cp -p` into a built tree keeps old mtimes**, so incremental make skips the file. `touch` it.
4. **`qalter` cannot change `job_priority`.** Delete (confirm `F`) and resubmit with
   `#PBS -l job_priority=premium` — now in every phase-18 PBS script and `build_a100.pbs`.
5. **`NVCOMPILER_ACC_POOL_THRESHOLD` above 100 is silently ignored** (200 = default = slow path).
   Every job that sources an arm's `environment.sh` — the A/B harnesses included — now runs at 100;
   a "default" arm must `unset` it.
6. **OpenACC graph capture needs `NVCOMPILER_ACC_USE_GRAPH=1`**, or the first capture aborts with
   "Please use ACC_USE_GRAPH".
7. **`refresh_sources.sh` does not see submodule edits** (`bl_ysu.F90`, the Noah-MP drivers). After
   any refresh, apply the carriers and diff the tree's `src_manifest` (`infra/common.sh`) against
   the tested track tree before building.
8. **Derecho's OpenMPI 5.0.9 has no UCX** (`--without-ucx --with-ofi`, pml `ob1`); `UCX_*`
   variables do nothing. The Casper RDMA notes are a different stack.
9. **Unit error, corrected in §12.1:** per-column radiation cost quoted "per domain column on 4 GPUs"
   must be multiplied by 4 before comparing with a per-A100 number (RRTMGP.jl). S2 was 10.2x
   RRTMGP.jl's density, not 2.5x; HEAD is 2.18x.
10. **A moved copy that "loses" may be half of a round trip.** NM (+0.902%) and A2 (+1.570%) each
    lost alone and win together (N16). Trace where the page faults go before rejecting
    (`measure/nsys/fault_lines.py`).
11. nsys inflates the 5 km step ~1.7x (238 vs 142 ms); use traces to rank, A/Bs to size.
12. Session tooling: a background shell's `&` children die when the shell exits; start each
    watcher as its own background command.

## 6. How to measure (the harnesses)

* **A/B, 5 km or 2.5 km, quilted:** `measure/ab/ab_job.pbs`, arms
  `name=bin:DIR`, `name=nml:FILE`, `name=env:FILE` and combinations
  (`ARMS="head=bin:.../HEAD_combined/bin n16=bin:.../N16_noahmp_maps/bin"`, `CASE=` for 2.5 km).
  Baseline is fixed at S2. It checks same-arm repeat identity and candidate-vs-S2 identity; compare
  two candidates' `wrfout` with `cmp` yourself.
* **1 km (unquilted, 4 ranks):** `measure/pool1km/n16_1km.pbs` (two binaries) or `head1km.pbs`
  (threshold sweep) as templates.
* **Idle budget:** `measure/nsys/n2_idle_budget.pbs` with `BIN_DIR=` an NVTX build and `OUT_TAG=`;
  NVTX builds are made by copying `tracks/PROF_nvtx/src`'s six files into a track (as `PROF_HEAD`).
* **CPU sampling inside a section:** `measure/nsys/n13_surf_sampling.pbs`.
* **Fault attribution, two binaries:** `measure/nsys/n15_nm_faults.pbs` + `fault_lines.py`.
* **Intra-node MPI:** `measure/mpi_intranode/n14_osu.pbs`.
* **7-day verification:** `gpu7day_5km_head/run_head_5km_7day.pbs` (change `EXE`/`SHA`/paths) and
  `verify_head_vs_ref480.py` (edit `ARMS`); reference `ref480_7day/run` (pristine 4.8.0, 128 ranks).
* **Tracks:** `infra/make_track.sh` copies the base tree; to build on HEAD copy
  `tracks/HEAD_combined/tree` instead (as every late track did), then
  `qsub -v TRACK=<name> infra/build_tree.pbs`.

## 7. Open decisions (for the project owner)

1. ~~Merge `f7cca379b..e93b75127` into `gpu-porting`.~~ **Done 2026-09-26** (PR #14, `f580e8833`).
2. `real_case_1km_derecho_4a100`: restart its chain from segment 0 on `c43dbbe4`, or let it finish on
   `adf15847` and stage afterwards.
3. ~~Stop R-LAG formally~~ **Done 2026-09-26:** R-LAG stopped (§12.2). `tracks/RLAG_host/` is kept
   as a record, not a candidate.

## 8. Recommended next steps, in order

1. **N16 to production (-8.4% / -15.2% / -16.9%, measured).** 7-day 5 km run of
   `tracks/N16_noahmp_maps/bin` + `verify_head_vs_ref480.py`, then `refresh_sources.sh` (apply the
   `bl_ysu.F90` and Noah-MP carriers by hand, compare manifests), `build_a100.pbs`, an identity A/B
   against the track binary, `stage_bins.sh` (skipping held arms).
2. **Re-profile N16** (N2 + N15-style fault trace on an NVTX build of N16) — the ranking below rests
   on HEAD-era profiles.
3. **Port the `cal_deform_and_div` host loops** (§4): directives, expected bit identical, largest
   known host-fault group left.
4. **The remaining surface-driver overhead** (`update host` of Noah-MP inputs, runtime prefetches),
   if the re-profile still shows it.
5. **Persistent scratch for `advect_scalar_pd` / `horizontal_diffusion_s`**, to remove the
   dependence on the undocumented pool threshold (robustness at 1 km and on other GPUs).
6. **Per-step serialisation:** a correct phase-16 stage 2b (routine-exit drains removed without the
   race; ~2.4%), N11 fewer syncs/readbacks — with same-binary self-controls, since 2b raced once.
7. Smaller: radiation to RRTMGP.jl density (<= 10.6% of the mean step), YSU intra-column
   parallelism (§11, <= 3.1%). Unmeasured: the 1- and 2-GPU arms (scaling since phase 16), and any
   land domain (all three real-case domains are all water, so Noah-MP land physics has never run
   on the GPU in the real case).
