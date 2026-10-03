# Current state (2026-10-02: Cray MPICH + ADVF2 + 64-bit quilt output)

What production is, how fast it is, what it has been verified against, and what is open. How to build
and run it: [README_Build_Run.md](README_Build_Run.md). How it got here: [README.GPU.md](README.GPU.md).
Overview: [README.md](README.md).

## Production

| item | state |
| --- | --- |
| Production binary | `wrf.exe` `b526870f` (installed 2026-10-02, job 7689771) = git HEAD source: B10 (phase 20 persistent per-call scratch) + Noah-MP carrier stages 01-09 + ADVF2 (in-kernel advection face fluxes) + 64-bit quilt (asynchronous output) buffer + **phase 21 dynamics kernel fusion** (advance_mu_t, advance_w, in-kernel vertical fluxes in advect_scalar/u/v/w) + **RAD4 column-first SW solver inputs (FMA order fixed)** + **RRTMG_LW_COLMAX 4096**, built against Cray MPICH 8.1.32 (`libmpi_nvidia` + `libmpi_gtl_cuda`) |
| Built in | `real_case_multires_derecho_build/` (`provenance/SOURCE_REFRESH.txt`: every tracked model source byte identical to HEAD; frozen `provenance/configure.wrf.a100_derecho_craympich`) |
| Staged in | all 7 arms: 5 km 1/2/4 A100, 2.5 km 2/4 A100, 1 km 4 A100, 1 km 8 A100 (2 nodes, `real_case_1km_derecho_8a100`, `nproc 4x2`) |
| Output (1 km, 8 A100) | one quilt I/O server per node (`wrf_quilt_setup` in `environment.sh`: `nio_tasks_per_group = 2`, 10 ranks, `MPICH_RANK_ORDER`); the compute ranks hand a history frame off in 1.35 s instead of writing it for 10.9 s. Open MPI runs stay unquilted. Other arms unchanged (5 / 2.5 km: 1 I/O server, 1 km 4 A100: unquilted) |
| MPI stack | `environment.sh` loads Cray MPICH by default and Open MPI 5.0.9 only when `cray-mpich` is unavailable or `WRF_MPI=openmpi` is set; every run script launches through `wrf_mpiexec`, which refuses a binary linked against the other MPI ([README_Build_Run.md §1](README_Build_Run.md#1-environment), [§4b](README_Build_Run.md#4b-every-multi-rank-run-must-go-through-a-gpu-binder)) |
| Previous production | `42fe1a2e` (same source without the phase 21 kernel fusion and radiation changes), kept in `real_case_multires_derecho_build/{bin,build}.42fe1a2e`; before it `8a877747` (no 64-bit quilt buffer), `7f5b7c88` (Open MPI, no ADVF2), `65f32017`, `21d319b2` |
| Noah-MP in the binary | carrier stages 01–09: runoff options (07; VIC `opt_runsrf=6` stays on the CPU path), `opt_rad` 1-3 (08), soil/snow options `opt_tksno`/`btr`/`inf`/`stc`/`gla`/`rsf`/`snf` (09). The Noah-MP port is finished; stage 09 still needs the 48 h accuracy test (see [README.GPU.md](README.GPU.md#noah-mp-on-the-gpu-port-finished-2026-10-01-production-7f5b7c88)) |
| Required environment | `NVCOMPILER_ACC_POOL_THRESHOLD=100` in the shared `environment.sh` (B10 no longer needs it, but is slightly faster with it; values above 100 are silently ignored; [README_Build_Run.md §4e](README_Build_Run.md#4e-nvcompiler_acc_pool_threshold--required-at-1-km)) |

## Performance (4 x A100 per node, radiation on, `radt=5`, adaptive dt, whole-step mean)

| case | GPU | GPU mean step | CPU (ifort, pristine WRF) | GPU vs CPU |
| --- | --- | ---: | ---: | --- |
| 5 km, 250x250x60 | 4 A100 (1 node) | 0.07259 s | 0.2143 s, 1 node | **2.95x faster** |
| 2.5 km, 500x500x60 | 4 A100 (1 node) | 0.14231 s | 0.43278 s, 2 nodes | **3.04x faster** than 2 CPU nodes |
| 1 km, 1000x1000x60 | 4 A100 (1 node) | 0.38686 s | 0.39676 s, 8 nodes | 1.03x faster than 8 CPU nodes |
| 1 km, 1000x1000x60 | 8 A100 (2 nodes) | 0.21849 s | 0.39676 s, 8 nodes | **1.82x faster** than 8 CPU nodes |

All rows: the tested combo build faa3ab67 (byte identical to the installed b526870f, jobs 7689773/7689774), jobs
7689046 (1 node) and 7689047 (2 nodes), 20-min windows; the same jobs measured 42fe1a2e at 0.07359 / 0.14914 / 0.40907 /
0.22914 s (phase 21 RESULTS.md sections 21-27).
Previous table (42fe1a2e era): 1-node rows: the installed binary, job 7672241. 2-node row: the Cray MPICH build of the same source,
job 7670276 (byte identical to the installed binary on 1 node). Against the same source on Open MPI
(jobs 7670275/7670276) Cray MPICH is -1.1 / -0.6 / -0.2 / **-15.6%**; against the phase-20 production
`65f32017` the four rows are -5.6 / -5.0 / -3.3 / -18.2%. The CPU reference and the measurement window
are described in [README.GPU.md](README.GPU.md#performance-by-phase-4-x-a100-per-node-whole-step-mean);
the MPI measurements in `diagnostics/phase21_1km_scaling_20260930/RESULTS.md` §7–12.

1 km split into ordinary and radiation steps (Cray MPICH, ADVF2, `rsl.error.0000`, dt = 8 s, one
radiation call every 37.5 steps):

| | 4 A100 (job 7672241) | 8 A100 (job 7670276) | 4 -> 8 efficiency |
| --- | ---: | ---: | ---: |
| ordinary step (median) | 0.3526 s | 0.1981 s | 89% (73% on Open MPI) |
| extra time per radiation call | 2.78 s | 1.47 s | 95% |

**History output on 8 A100** (1 km, 3 h with the production hourly output, job 7678500): quilted 331.1 / 331.2 s vs unquilted 355.3 / 356.9 s of step time (**-6.9%**), byte identical; about -8.5% on a 72 h run (inferred).

**72 h on 8 A100** (1 km, segment 0 of the 7-day chain, before the quilt change): Open MPI with ADVF2 9,768 s (job 7670274),
Cray MPICH with ADVF2 8,290 s (job 7670278; -15%), against 11,427 s for the phase-19 Open MPI binary.

## Verification

* Phase 20 is **byte identical to phase 19** at 5, 2.5 and 1 km (every wrfout `cmp`) and over the 5 km
  7-day run (43/43 wrfout); repeat controls identical; production binary identical to the B10 track
  (job 7657665).
* Phase 19 is byte identical to phase 18b, and 18b to N16, which passed the 7-day verification
  against the CPU reference.
* **Cray MPICH vs Open MPI, same ADVF2 source:** wrfout byte identical at 5, 2.5 and 1 km on one node and
  at 1 km on 2 nodes (3/3 passes each, jobs 7670275/7670276); 5 km 7-day 43/43 byte identical to the
  COMB2 reference (job 7670277); the installed `8a877747` is byte identical to that tested build at
  5, 2.5 and 1 km (job 7672241). 1 km 72 h on 8 A100, Cray MPICH vs Open MPI: **19/19 wrfout byte identical** (jobs 7670278 / 7670274).
* **64-bit quilt buffer:** 1 km 2 nodes quilted 4x2 byte identical to unquilted production (2 runs, job 7678500); 5 and 2.5 km quilted arms byte identical to `8a877747` (2 runs each, job 7685682); installed `42fe1a2e` ran the 8a100 arm end to end with its 2 I/O servers (job 7685685). Not run with it: the 5 km 7-day.
* **Phase 21 kernel fusion + radiation (b526870f):** wrfout byte identical to `42fe1a2e` at 5, 2.5 and 1 km (1 and 2 nodes;
  jobs 7687317/18, 7688027/28, 7688353/54, 7689046/47); dynfuse, dynfuse2, R4F and the combination (incl. LW 4096) passed the 5 km 7-day gate 43/43
  (7687755, 7688311, 7688355, 7689048); RAD4 oracle over the 7-day run: 0 mismatches in 2.7e12 SW solver outputs;
  installed b526870f byte identical to the tested build (7689773/7689774).
* Acceptance rule for every further change: at most 1 ULP at first order, same-binary repeat
  identity, and a 7-day PASS ([README.GPU.md](README.GPU.md#acceptance-rule-from-2026-09-27)).

## Open items

- **Resolved 2026-10-01: off-node MPI no longer goes over TCP.** With Open MPI the 2-node halos fell
  back to TCP (the module's `FI_PROVIDER=cxi+shm:lnx` names a libfabric provider that is not
  installed); production now uses Cray MPICH and the 1 km 4 -> 8 ordinary-step scaling is 89%.
  The Open MPI fallback still has the TCP limit between nodes.
- **Radiation at 1 km is ~13.5% of the 8-A100 time** (measured on Open MPI; with Cray MPICH the ordinary step is shorter, so the share is higher) and scales 95% from 4 to 8 GPUs; it costs
  ~11.7 µs per column per call at every resolution. The SW solver `rsw_kg_col` is 34% of a radiation
  call; register caps and chunk sweeps are exhausted. The remaining lever is a fused total-sky SW
  solver, rejected once at 4,068 ULP; its gain is unmeasured.
- **2.5 km is +0.8% against phase 19** at threshold 100: dynamics kernels (e.g.
  `horizontal_pressure_gradient` 2.52 -> 2.76 ms/step) are faster only in the phase-19 binary at 100,
  a memory-placement effect of the pool, not extra work. Not fixed.
- **The fixed per-step cost limits 4-GPU speed at 5 km.** Ordinary step 1/2/4 A100 0.1397 / 0.0906 /
  0.0701 s (phase 19, 2->4 only 1.29x); about 42 ms per step does not shrink with GPU count (kernel
  launches, syncs, tiny kernels).
- **No real-case domain with land has run.** All three real-case domains are open water. A synthetic
  all-land version of the 5 km case exists (phase 20); on it GPU Noah-MP is not within 1 ULP of host
  Noah-MP (CUDA and host fp32 math libraries differ) and is gated GPU-vs-GPU and verified against the
  CPU over 48 h like every other module. VIC runoff (`opt_runsrf = 6`) stays on the CPU path
  ([README_Build_Run.md §5a](README_Build_Run.md#5a-noah-mp-options-that-must-stay-on-the-cpu-path)).
- **The cloud excess against the older reference is the WRF version**, not the port: 4.7.0som ->
  4.8.0 raises QCLOUD +55.1%; the port adds +0.61%.
