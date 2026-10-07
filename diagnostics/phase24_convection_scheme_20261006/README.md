# Phase 24: GPU port of BMJ (cu_physics=2) and KF-Eta (cu_physics=1) (2026-10-06)

Branch `phase24_convection_scheme` (from origin/gpu-porting ecae71737). Today both schemes run on the host inside the
GPU build (0 `!$acc` lines in `phys/module_cu_bmj.F`, `phys/module_cu_kfeta.F`, `phys/module_cumulus_driver.F`);
the tendency coupling downstream (`module_em.F`, `module_big_step_utilities_em.F`, `add_a2a`) is already on the device.

## Base (do not modify)

| what | path |
|---|---|
| source tree = production 46b9c755 build tree (copy of `real_case_multires_derecho_build/build`) | `base/tree/WRFV4.8.0` |
| reference binary 46b9c755 (scheme on the host) | `base/bin/wrf.exe` |
| base gate: 5 km ocean, cu_physics 1 and 2, 600 s (15 steps), history every step, each run twice | job 7733967, `base/gates/7733967/` |

## Test (the simplest one only)

5 km ocean case (`real_case_5km_derecho_4a100/run`), 4 A100, fixed dt 40 s, `cudt=0` (scheme called every step).
* Gate: `qsub -v ARMS_FILE=<abs arms>,OUTDIR=<track>,RUNSEC=600,HIST=40 infra/gate.pbs`. Label prefix sets the scheme:
  `kf_*` -> cu_physics=1, `bmj_*` -> cu_physics=2. Compare with `infra/cmp_wrfout.py DIR_A DIR_B` (reports ULP).
* Timing: `qsub -v CU=<1|2>,GRID=5km,NG=4,SPEC=<abs spec>,ORDER="A B B A",CASES=ocean,OUTDIR=<track> -l select=1:ncpus=64:mpiprocs=4:ngpus=4:mem=480GB -l walltime=01:00:00 infra/ab.pbs`
  (20 simulated minutes, adaptive dt; metric = mean s/step, first 3 steps dropped).
* Build: `qsub -v TREE=tracks/<name>[,TOUCH="phys/x.F"] -o tracks/<name>/logs/build.log infra/build.pbs` (single core, develop queue).

## Acceptance

1. Exercise proof: the scheme actually fires (RAINC > 0 / non-zero cumulus tendencies in some columns) in the base and port runs.
2. Same-binary repeat byte identical (port run twice).
3. Port vs base: wrfout byte identical is the target. If not, the first frame after the first step must be <= 1 ULP
   (user policy, `port-accepts-1ulp`) with the cause named (device vs host libm `exp/log/**`, or FMA contraction).
   Report ULP, never maxabs. A difference > 1 ULP at first order, or any non-reproducible difference, fails.
4. Performance: 5 km 4 A100 A/B (A = base, B = port) shows a lower mean s/step.

## Lessons carried from the YSU and RRTMG ports

1. Column pattern: one `!$acc parallel loop gang vector collapse(2)` over (i,j) calling a `!$acc routine seq` column
   routine (sfclayrev, YSU `bl_ysu_col`, RRTMG LW: only `routine seq` paid; mapping/batch variants lost).
2. No automatic arrays, no runtime-bounded locals, no array-section expressions (`a(:) = ...`, `a(i,:)` actuals) in
   `routine seq` code: each is a per-thread device-heap malloc under a GPU-wide lock (Noah-MP 10-15x).
   Check the cubin: `cuobjdump -xelf all wrf.exe`, `nvdisasm`, grep `\(malloc\)|\(free\)` per function -> must be zero.
3. Per-column scratch: persistent module pool `!$acc declare create`, allocated once, layout slot-first `ws(islot,k)`
   (YSU N8: slot-last was uncoalesced, -7.35% when transposed). Pattern: `phys/module_ysu_gpu_workspace.F`.
   Pass explicit-shape twins instead of strided pool sections.
4. Module SAVE lookup tables: `!$acc declare create(...)` + `!$acc update device(...)` after the init routine fills them.
5. Never add explicit `copy/copyin/copyout/create` data clauses on grid arrays: WRF runs `-gpu=mem:managed`; use
   `default(present)` only where the arrays are already device resident. `-Minfo` cannot tell whether a copy fires at
   run time (NVCOMPILER_ACC_TIME can).
6. Bit identity traps: the backend fuses a multiply into an add (FMA) inside one basic block; keep products that must
   round separately in separate statements or use a cross-file `routine seq` rounded-multiply helper
   (`ysu_mul_rounded`); device libm differs from host libm by 1-3 ULP for exp/log/pow (cannot be fixed; measure ULP).
7. No I/O in device code: remove/guard `wrf_message`, `WRITE`, `PRINT`; replace `wrf_error_fatal` with a device error
   flag (reduction) that the host checks after the kernel.
8. Async: a host read of managed data written by an async kernel needs `!$acc wait` first; keep queue numbers
   consistent with the producer/consumer regions.
9. WRF compiles with `-w`: a clean log does not prove the directives are sound; check `-Minfo=accel` for the files.

## Tracks (one subagent each)

| track | scheme | files |
|---|---|---|
| `tracks/BMJ` | Betts-Miller-Janjic, cu_physics=2 | `phys/module_cu_bmj.F` (+ its part of `module_cumulus_driver.F`) |
| `tracks/KFETA` | Kain-Fritsch Eta, cu_physics=1 | `phys/module_cu_kfeta.F` (+ its part of `module_cumulus_driver.F`, HALO_CUP_G3_IN) |

Rules: work only inside your own `tracks/<name>/` (`cp -a base/tree tracks/<name>/tree`). Never edit `base/`, `infra/`,
the other track, the repo checkout, production arms (`real_case_*`), or `real_case_multires_derecho_build`. No install,
no commit, no push, never delete outside your track. Codex may implement to a written spec, confined to the track
folder; review its diff line by line and verify on the built binary. Every PBS job: `-l job_priority=premium`,
account WYOM0247. Deliverable: `tracks/<name>/RESULT.md` + `tracks/<name>/<name>.patch` vs base.
