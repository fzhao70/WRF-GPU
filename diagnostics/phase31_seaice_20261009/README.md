# Phase 31: Noah-MP sea-ice gate (2026-10-09)

## Finding (WUS 45 km / 9 km production runs, 2026-10-09)

The WUS domains reach 70.4 N (9 km) and 87.4 N (45 km). `NoahmpGpuCapable` (production 0493240f,
`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:129,146`) rejects a tile with any `XICE >= 0.5` column
(`control: seaice_column`, `envelope: domain.has_seaice`), so that whole tile runs `NoahmpDriverHostLoop` on the CPU.

* 9 km, 4 A100 (job 7772967, stopped at 2013-08-03_08:45): rank 3 tile = 53 sea-ice + ~99k land columns. Step
  2.142 s ordinary / 3.453 s radiation (31 simulated s per wall s). perf (30 s, all ranks): ranks 0-2 and the quilt
  rank 82% `MPIR_Wait`; rank 3 = host Noah-MP (`SurfaceEnergyFluxVegetated`, `NoahmpWrfMain`, ...) + pool malloc/free.
  GPU utilization 0% in 4 of 5 one-second samples, 75-80 W.
* 45 km, 2 A100 (job 7772968, complete): rank 1 tile = 2281 sea-ice columns; step 0.413 s ordinary / 0.820 s radiation.

Why the reject is not needed: the host loop and the GPU `ColumnList` (`NoahmpBuildColumnList`) skip sea-ice columns
identically (`XICE >= XICE_THRESHOLD -> cycle`). The sea-ice writes (`ICE=1`, `SH2O(:)=1`, `LAI=0.01`) are done by
`NoahmpDriverPrepareOcean` (HostMask) on the host on both paths, and the output map copies the whole tile
(managed memory). `NoahmpIO%ICE` is overwritten (`IndicatorIceSfc = -1/0`) before any physics read.
`NoahmpIO%SEAICE` is never set by WRF (stays -9999). Sea ice itself is `seaice_noah` (host, 0 `!$acc`), called after
Noah-MP only on tiles with sea ice (`noah_tile_has_seaice`).

## Base (do not modify)

| what | path |
|---|---|
| production 0493240f build tree (copy of `real_case_multires_derecho_build/build`) | `base/tree/WRFV4.8.0` |
| production binary wrf.exe 0493240f, real.exe (sha256 checked, cmp = production) | `base/bin/` |

## Infra

* Build: `qsub -v TREE=tracks/<name> -o tracks/<name>/logs/build.pbs.log infra/build.pbs`.
* Gate: `qsub -v ARMS_FILE=<abs arms> infra/gate_wus.pbs`; arms `label | wus45|wus9 | bin dir | env`; no-ice production gates: `../phase30_sflake_20261009/infra/gate_cu.pbs` with `OUTDIR=` this folder.
  Fixed dt (120 / 54 s), 10 steps, history every step, io_form 2, unquilted.
  `NOAHMP_GPU_FORCE_HOST=1` = every tile on the host Noah-MP path (host-vs-device envelope).
* Compare: `infra/cmp_wrfout.py A B` (whole files, ULP); `infra/cmp_tiles.py A B NPX NPY [frames]` (per tile x
  {ice, water, land} cell class).

## Acceptance

1. No-sea-ice cases (ocean 5 km, coast 5 km): port vs base byte identical (capability decision unchanged there).
2. Sea-ice cases (wus45, wus9): port repeat byte identical; port vs base at frame 1: tiles without sea ice identical;
   the sea-ice tile differs only at land cells (host vs CUDA libm), within the envelope measured by
   base FORCE_HOST vs base on the GPU tiles; ice and water cells of Noah-MP outputs identical; no NOAHMP status messages.
3. Performance: wus9 / wus45 step time A/B; perf of the former host rank for residual host work (`seaice_noah`).
4. Before install (user approval): WUS 9 km 7-day run sane; production 7-day gates.

## Tracks

| track | goal | status |
|---|---|---|
| `tracks/SI_gate` | remove the two `has_seaice` rejects (+ comment in NoahmpDriverMainMod); binary f8e0a94b (build 7774748) | gates 1-3 PASS; INSTALLED with phase 30 as production 6f31f38a (`INSTALL_6f31f38a.md`) |

## Results (2026-10-09)

Gates (`gates/`): base 7774744, port 7774808, no-ice 7775085 (phase30 gate_cu.pbs), 1x4 decomposition 7775273.

| check | result |
|---|---|
| no-ice coast5 / ocean5 / thom coast5 / tk coast5, port vs base | byte identical (4/4, `gates/7775085/cmp_noice.txt`) |
| repeats p45/p45r, p9/p9r, b45/b45r | byte identical |
| NOAHMP_GPU_FORCE_HOST=1, port vs base (wus45) | byte identical (host path unchanged) |
| wus9 frame 1, port vs base, ice tile r3 land (98.6k cells) | p99 / p99.9 inside the host-vs-GPU envelope of b9 vs b9h on r0-r2 land; a few outlier cells (max LH 39.7 W/m2 at j=480 i=409) |
| outlier cells: 1x4 bands (cell on an ice-free GPU tile in base) | port 2x2 = base 1x4 on 53,364 r3-band-3 land cells: TSK/T2/TSLB/SH2O identical, HFX/LH <= 3.1e-5; the outlier was the base HOST value (`gates/cmp_1x4.txt`) |
| ice and water cells, Noah-MP / seaice_noah fields at frame 1 | identical (TSK/HFX/LH/T2/TSLB/SH2O 0 difference at r3.ice, r3.water) |

Timing (`runs/`, production layout, A B B A): wus9 1 h (7774809) mean 2.237 -> 0.450 s (-79.9%), ordinary 2.066 -> 0.284,
radiation 3.462 -> 1.644; wus45 6 h (7774810) mean 0.560 -> 0.310 s (-44.7%), ordinary 0.421 -> 0.140.
perf on the port (7775077 wus9, 7775099 wus45): every compute rank in the CUDA sync spin; `seaice_noah` and the
HostMask < 0.1% of the ice rank's samples -> no `seaice_noah` port needed.
