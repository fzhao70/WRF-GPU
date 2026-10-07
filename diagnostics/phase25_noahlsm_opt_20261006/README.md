# Phase 25: Noah LSM (sf_surface_physics=2) performance (2026-10-06)

Noah LSM was ported in phase LSM/B (74f3829, LES -27.9%) and its one device-malloc site (TRANSP) removed on 2026-10-04,
but it never had a performance pass in the real cases; all phase 22 land work went into Noah-MP.
GPU code today: one `collapse(2)` column kernel in `phys/module_sf_noahdrv.F` (~line 884, `if(.NOT. NOAH_ON_HOST)`),
SFLX and helpers `routine seq` in `phys/module_sf_noahlsm.F`; the surrounding `module_surface_driver.F` LSMSCHEME
branch (line ~3053, incl. `seaice_noah`) is not reviewed.

## Base (do not modify)

| what | path |
|---|---|
| source tree = production 46b9c755 + phase 24 (same sources as the phase 24 install), built | `base/tree/WRFV4.8.0` |
| reference binary 661d5e39 | `base/bin/wrf.exe` |

## Test

Coastal case (half land), Noah LSM selected at run time:
* Gate (5 km, 4 A100, 3 steps, history every step): `qsub -v ARMS_FILE=<abs arms>,OUTDIR=<track> infra/gate.pbs`, labels
  `noah_*` set sf_surface_physics=2; run dir `real_case_coast_5km_derecho_4a100/run`. Compare `infra/cmp_wrfout.py A B`.
* Timing: `qsub -v LSM=2,GRID=<5km|1km>,NG=<4|8>,SPEC=<abs spec>,ORDER="A B B A",CASES=coast,OUTDIR=<track> ... infra/ab.pbs`
  (`LSM=4` = Noah-MP on the same binary, for the land-penalty reference). 1 km 8 A100: `-l select=2:ncpus=64:mpiprocs=5:ngpus=4:mem=480GB`.
* Build: `qsub -v TREE=tracks/<name>[,TOUCH="phys/x.F"] -o tracks/<name>/logs/build.log infra/build.pbs`.

## Acceptance

wrfout byte identical to base (5 km coastal Noah LSM + repeat; also ocean and coastal Noah-MP unchanged), lower mean
s/step in the A/B (5 km 4 A100 and 1 km 8 A100 coastal, LSM=2). Any non-identical change needs the first-order <=1 ULP
evidence (user policy) and is reported separately.

## Lessons carried from Noah-MP, YSU and RRTMG

1. Device malloc: automatic / runtime-sized locals and array-section expressions in `routine seq` code serialize on a
   GPU-wide lock (Noah-MP 10-15x). `cuobjdump -xelf all wrf.exe`; `nvdisasm`; grep `\(malloc\)|\(free\)` per function.
2. Host fallbacks: columns or cases forced to the host (Noah-MP urban/glacier went to the CPU, 5-12x slower) and
   `if(...ON_HOST)` paths; check which columns/types take them in the coastal case (sea ice, glacier, urban, water).
3. Host loops on managed arrays around the kernel (driver copies, output maps, diagnostics) cost page migration each
   step: profile UVM faults (nsys `--cuda-um-cpu-page-faults/--cuda-um-gpu-page-faults`) and name the host routine with
   addr2line on the fault PC. Noah-MP: skipping `UpdateRequiredOutputs` and porting maps paid -8..-17%.
4. Kernel shape: registers/stack/local memory of the column kernel (`-Minfo`, `cuobjdump -res-usage`); slot-first
   persistent scratch pools (YSU N8 -7.35%); idle lanes on water columns (compact the land-column list).
5. Syncs: async on one queue with one wait (phase 23); a host read of managed data written by an async kernel needs a wait.
6. Never add explicit copy/copyin data clauses (`-gpu=mem:managed`); `-Minfo` cannot tell whether a copy fires.
7. Bit identity: FMA contraction differs by kernel; keep products that must round separately in separate statements or
   use a cross-file `routine seq` rounded-multiply helper; device libm differs from host libm.
8. ncu kernel replay under managed memory inflates WRF kernels ~66x; use nsys for time, ncu only for static metrics.
9. Run nsys jobs one at a time (concurrent nsys jobs failed "All event sources failed").

## Rules

Work only inside your own `tracks/<name>/` (`cp -a base/tree tracks/<name>/tree`). Never edit `base/`, `infra/`, other
tracks, the repo checkout, production arms (`real_case_*`), `real_case_multires_derecho_build`, or phase 24 folders. No
install, no commit, no push, never delete outside your track. Codex may implement to a written spec, confined to the
track folder; review its diff line by line and verify on the built binary. Every PBS job `-l job_priority=premium`,
account WYOM0247. Deliverable: `tracks/<name>/RESULT.md` (+ `<name>.patch` vs base for code changes).

## Tracks

| track | goal | status |
|---|---|---|
| `tracks/P0_profile` | where Noah LSM time goes in the coastal case; ranked levers | DONE (`tracks/P0_profile/RESULT.md`) |
| `tracks/H_host` | P0 levers T1 (IRR_CHAN/glacier scans -> device reduction, SLDPTH=DZS copy off the device path), T2 (RA loop -> device), T3 (skip seaice_noah host loop when no sea ice), then T5 (one async queue, one wait) | DONE: T1+T2+T3 byte identical, coastal Noah LSM -5.2% (5 km) / -3.1% (1 km), bin bd8e5625; T5 within noise, not adopted |
| `tracks/K_kernel` | P0 lever T6: column kernel cost (254 regs, 2856 B stack, sflx not inlined, 626 IEEE div slow paths) | STOPPED: compute 0.125 ms (5 km) / 0.689 ms (1 km) per call, below A/B noise; no variant |
