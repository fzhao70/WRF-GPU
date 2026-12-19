# CFBM device path: ranked speed plan (phase 60 stage 10, 2026-12-16)

Evidence and the full idea list: `RESULT.md`. Numbers are A100, strong fire. "Block" = wall time of the CFBM block
of one ordinary step (block timer, 1 GPU), hill (412x412 fire cells) / hill_big (1612x1612). M = measured with a
prototype, E = estimate from measured kernel and launch costs. Class a = bit identical, b = within rounding,
c = changes results or output content.

## Where the time is now
| | hill | hill_big |
|---|---|---|
| fire-off step | 31.8 ms | 190.4 ms |
| CFBM block, ordinary step (1 GPU) | 0.905 ms | 3.52 ms |
| CFBM block, ordinary step (4 GPUs, 2x2) | 1.77 ms | 2.32 ms |
| fire on - off, whole step, 1 GPU / 4 GPUs | 1.0-1.3 / 1.5-1.7 ms | 3.4-3.8 / 2.5 ms |
| one fire_output write | 350 ms | 782 ms |
| one wrfout write, extra with the fire on | 85 ms | 1010 ms |
hill is launch and wait bound (41 launches, 9 waits, kernels at the 4-15 us floor); hill_big is kernel bound (3.2 of
3.8 ms). On 4 GPUs about 0.9 ms of the block is halo exchange (15 message rounds) and MPI_Allreduce (11) in both
cases: the kernels scale, the fire step does not. At the test intervals (fire_output 100 s, wrfout 60 s) the two writes cost more per step than the fire step.

## Ranked plan (gain per risk); block after each item, cumulative
| # | Item (RESULT.md id) | Class | Evidence | Block hill / hill_big (ms) | Other effect |
|---|---|---|---|---|---|
| 0 | today | | | 0.905 / 3.52 | |
| 1 | fire_output: one netCDF open/define/close, fields packed on the device and copied down once (O1, O2) | a (all values; file layout differs) | M | unchanged | per write 350 -> 55 ms / 782 -> 385 ms |
| 2 | boundary extrapolation as one loop (F2) + exact early-outs in fuel left, AOD, fire tendency (K3) | a | M, verified | 0.81 / 2.98 | |
| 3 | fused RK stage kernels, one CFL wait (F1) | a | M, verified | **0.672 / 2.61** (items 2 + 3 measured together) | 4 GPUs: 1.77 -> 1.60 / 2.32 -> 2.00 (M) |
| 4 | fire tendency level-parallel without its zero-fill kernel (K1); smoke AOD only before a history/restart write (K2) | a | E | 0.50 / 2.44 | |
| 5 | rest of the fusion: 36 -> about 21 launches (F3); one wait per step, stop checks at the end (F4) | a (expected; FMA check per kernel) | E | 0.28 / 2.2 | |
| 6 | 4 GPUs: drop the halo exchanges nobody reads and merge the tign/lfn corner exchange, 15 -> 7 message rounds (H1, H2); 11 -> 2 MPI_Allreduce (F5) | a | E | 1 GPU unchanged | 4 GPUs: block hill 1.60 -> about 1.1 ms, hill_big 2.00 -> about 1.5 ms (after items 2-3) |
| 7 | spread-rate factors once per step (K4); 2-D atmosphere fields only when needed (K5) | a (expected) | E | 0.27 / 1.9 | |
| 8 | when the options are used: fuel moisture call (M1), ignition kernel (M2), tiles (M3) | a | E | | fuel moisture -1.2 of 1.7 ms per call; tiles -65 ms |

## Needs the user's decision (class c)
| Item | Effect | What changes |
|---|---|---|
| history content (O3): remove RTHFRTEN, RQVFRTEN, ZSF, DZDXF, DZDYF, NFUEL_CAT from wrfout with a runtime `iofields_filename` file | per wrfout -0.08 s (hill), -1.0 s (hill_big); no code | six variables leave the history file |
| summary print interval (K6): `fire_print_msg = 0` today | 4 GPUs -0.2 to -0.3 ms per step | no per-step fire line in rsl.out |
| time-constant fire_output fields written once (O4) | -21% of the write volume (-70 ms per write on hill_big) | lats, lons, zsf, nfuel_cat only in the first file |
| REAL32 fuel fraction and interpolation weights (K8) | hill_big -0.1 to -0.2 ms | results within rounding |
| narrow band level set (N1) | hill_big kernels 3.2 -> about 0.5 ms; the only way below the floor | lfn far from the front, the front at truncation level |
| fire_output through WRF I/O servers or a writer thread (O5) | the write leaves the step | output stream / file format |

## Floor of the present design
- Small grid: one sweep per RK stage (3 propagation + 3 reinitialisation), a halo or boundary phase before each,
  coupling in, feedback out: about 10 launches, 0.15-0.2 ms per step. The plan reaches about 0.28 ms.
- Large grid: full-grid sweeps. After the plan about 0.75 ns per fire cell and step (1.9 ms for 2.6 M cells), of which
  the six stencil sweeps are about 1.2 ms. Only a narrow band goes lower.
- A write: `nf90_put_var` of the 19 fields (15 ms for 13 MB, 320 ms for 198 MB) plus one file close (25-50 ms).

## Recommended first batch
Items 1, 2, 3: all three are measured, their prototypes exist (`proto/`), and every wrfout and fire_output value was
bit identical to the committed path on hill and hill_big, 1 and 4 GPUs (file bytes too, except the new fire_output
layout). Effect: ordinary step -26% of the CFBM block in both regimes (0.905 -> 0.672 ms, 3.52 -> 2.61 ms); one
fire_output write 6x faster on hill, 2x on hill_big. Port the generated code into `level_set_mod.F90`, `wrf_mod.F90`
and `Save_state` (the last one touches `state_mod.F90` or `netcdf_mod.F90`: full rebuild), gate with the stage 8
matrix plus a variable-level compare of fire_output. Ask the user about the history content (O3) at the same time: it
costs nothing and removes the largest single fire-related cost of a large run (1.0 s per wrfout on hill_big).
Second batch: items 4, 5, 6 (each needs its own identity check; item 6 needs 1 vs 4 GPU, 1x4, 4x1 and restart).
