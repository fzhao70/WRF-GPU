# Phase 56: the GPU port on WRF v4.8.1 (2026-11-25)

Status: branch `phase56_wrf_4.8.1`; built and checked; not installed as production, not merged into `gpu-porting`.
Scripts, logs and outputs: `/glade/derecho/scratch/fzhao/WRF-GPU/phase56_wrf481/` (`infra/`, `logs/`, `gates/`,
`runs/`, `cpu/`, `compare/`).

## What was done

| step | commit | content |
|---|---|---|
| merge | `1bac51f9d` | upstream tag `v4.8.1` (44 commits, 57 files) merged into phase 55 (`529d9e2db`). Conflicts: `.gitignore`; `advance_mu_t` in `dyn_em/module_small_step_em.F` (our fused column sum + upstream's `MU_RELAX_TEND`); `phys/noahmp` and `phys/physics_mmm` (in-tree directories: upstream's pin changes `5da0b241 -> e7b26ca4` and `550b5b49 -> d524bc9b` applied as diffs); `phys/fire_behavior` pin `f456cd5f` |
| GPU copies | `0ff0f6d99` | the 4.8.1 fixes repeated in the GPU versions: Noah-MP `GpuSurfaceEnergyFluxVegetatedMod` (wet-canopy evaporation limited by the intercepted water), `GpuSnowAgingSnicarMod`, `GpuEnergyVarOutTransferMod` (ALBEDO only when in [0,1]), `GpuPedoTransferSR2006Mod`, `GpuIOVarInitMod`; HAILCAST `hailstone_prep` ice factor `/7.`; SFIRE `tend_ls_d` `diffRx` |

Checked, no change needed: the `USTM` sea-ice wrappers changed by 4.8.1 (mynn, sfclayrev, sfclay) have no device
code; `set_physical_bc2d`, now called unconditionally in `couple_or_uncouple_em`, ends with `acc wait(1)`;
`mu_relax_tend` is a registry `i1` array like `mu_tend`, which has no explicit data clause.

## Builds

| build | job | result |
|---|---|---|
| GPU A100, `0ff0f6d99`, em_real | 8311594 | 4373 s; no NVVM/compiler error; 1607 accelerator regions; `sm_80` only; PnetCDF and Cray MPICH + GTL linked; `wrf.exe` `d43a6752`, `real.exe` `2c2c5b2c` |
| same tree, em_les | 8311594 | 37 s; `wrf.exe` `2ee1b77a`, `ideal.exe` `b7c3234e` |
| CPU reference: stock upstream `v4.8.1` (`e209f84a1`), ifort, configure option 15 | 8311596 | 1550 s; `configure.wrf` identical to the 4.8.0 CPU reference build (`CPU_WRF/wrf`); `wrf.exe` md5 `0df7db54` |

## Short runs (5 km, 4 A100, 3 steps, job 8311625)

| check | result |
|---|---|
| 10 production-physics arms (ocean, coast, glacier, Thompson, Noah, MYJ, MYNN, MYNN+MYJ) on `d43a6752` | 10/10 SUCCESS, no host-tile message |
| repeat (coast) | 279/279 variables bit identical |
| GPU Noah-MP vs host Noah-MP in the same binary (`NOAHMP_GPU_FORCE_HOST=1`), coast and glacier | 40 variables differ, the same 40 as in production 4.8.0 `aa14e7e7` with the same largest ULP per land variable (TSLB 1, SMOIS 5, ALBEDO 8, LAI 1, UDROFF 10, TSK 2431, TG 154, TV 4031); numbers of differing points within 2% except TSLB (252 vs 268) |
| em_les demo (40 x 40 x 40, 10 min, 1 A100; job 8314452, `wrf.exe` `2ee1b77a` of `0ff0f6d99`) | SUCCESS, 600 steps, 0.0124 s/step; 160/160 history variables identical to production 4.8.0 (same result with the binary of `1bac51f9d`, job 8308558) |

4.8.1 vs production 4.8.0 after 3 steps: most prognostic variables differ in all three cases, as expected from the
new boundary relaxation of mu (`mu_relax_tend`).

## 7-day runs (5 km, 2020-07-15 to 2020-07-22, 15120 steps)

| run | job | result |
|---|---|---|
| GPU 4.8.1 ocean, 4 A100 | 8311626 | SUCCESS; mean 0.09715 s/step, median 0.04340 (production run 8029669: 0.08167 / 0.04265) |
| GPU 4.8.1 coastal, 4 A100 | 8311627 | SUCCESS; mean 0.07304 s/step, median 0.04497 (production run 8029670: 0.06963 / 0.04488) |
| CPU 4.8.1 ocean, 128 ranks | 8311628 | SUCCESS; 0.2094 s/step (CPU 4.8.0: 0.2098) |
| CPU 4.8.1 coastal, 128 ranks | 8311629 | SUCCESS; 0.2207 s/step |

The GPU runs are on other nodes than the production runs; the means differ mostly in the history-write steps (ocean
99th percentile 3.26 s vs 2.06 s). No same-node timing comparison was made.

Byte identity with the 4.8.0 GPU runs (7900270, 7900271) is 0/43 and 0/37, as expected: 4.8.1 changes the model.
The test is therefore GPU minus CPU on the same version, against the accepted 4.8.0 GPU minus CPU. Domain RMSE of
hourly frames (`infra/lead_rmse.py`, 169 paired frames each; `compare/*.csv`):

Ocean, all points:

| pair | var | 1 h | 12 h | 24 h | 48 h | 96 h | 168 h |
|---|---|---|---|---|---|---|---|
| GPU 4.8.1 - CPU 4.8.1 | T2 (K) | 0.00051 | 0.0271 | 0.0420 | 0.0692 | 0.0534 | 0.0958 |
| GPU 4.8.0 - CPU 4.8.0 | T2 (K) | 0.00051 | 0.0278 | 0.0426 | 0.0685 | 0.0547 | 0.0972 |
| GPU 4.8.1 - CPU 4.8.1 | Q2 (g/kg) | 0.00048 | 0.0364 | 0.123 | 0.288 | 0.200 | 0.419 |
| GPU 4.8.0 - CPU 4.8.0 | Q2 (g/kg) | 0.00048 | 0.0381 | 0.127 | 0.291 | 0.219 | 0.420 |
| GPU 4.8.1 - CPU 4.8.1 | PSFC (hPa) | 0.00035 | 0.0045 | 0.0077 | 0.0159 | 0.0118 | 0.0206 |
| GPU 4.8.0 - CPU 4.8.0 | PSFC (hPa) | 0.00035 | 0.0046 | 0.0078 | 0.0156 | 0.0125 | 0.0206 |

The version change itself is the same on both sides: PSFC 4.8.1 - 4.8.0 at 1 h is 0.009967 hPa on the CPU and
0.009965 hPa on the GPU (T2 0.001526 / 0.001525 K).

Coastal, land points:

| pair | var | 1 h | 6 h | 12 h | 24 h | 48 h | 96 h | 168 h |
|---|---|---|---|---|---|---|---|---|
| GPU 4.8.1 - CPU 4.8.1 | T2 (K) | 0.0074 | 0.0771 | 0.1032 | 0.0229 | 0.0861 | 0.1010 | 0.1097 |
| GPU 4.8.0 - CPU 4.8.0 | T2 (K) | 0.0044 | 0.0770 | 0.0974 | 0.0231 | 0.0818 | 0.1136 | 0.1167 |
| GPU 4.8.1 - CPU 4.8.1 | TSK (K) | 0.0095 | 0.1152 | 0.0773 | 0.0259 | 0.0745 | 0.1247 | 0.1184 |
| GPU 4.8.0 - CPU 4.8.0 | TSK (K) | 0.0066 | 0.1193 | 0.0709 | 0.0278 | 0.0745 | 0.1218 | 0.1248 |
| GPU 4.8.1 - CPU 4.8.1 | LH (W/m2) | 0.046 | 1.30 | 1.29 | 0.90 | 2.93 | 3.26 | 3.08 |
| GPU 4.8.0 - CPU 4.8.0 | LH (W/m2) | 0.035 | 1.18 | 1.46 | 1.03 | 2.79 | 3.31 | 3.38 |

Coastal, water points: T2 0.00066 / 0.00066 K at 1 h and 0.083 / 0.076 K at 168 h (4.8.1 / 4.8.0); PSFC 4.8.1 - 4.8.0
at 1 h 0.005249 hPa on the CPU and 0.005248 hPa on the GPU.

The 1 h land values of 4.8.1 are 1.5-1.7x the 4.8.0 ones. The distribution over the 30772 land points is the same in
both versions (T2 median 0.00031 K, 90th percentile 0.0014 K, 99th 0.0045 / 0.0043 K, 36 / 33 points above 0.05 K);
one point (0.97 K) carries 56% of the squared 4.8.1 difference, and without the 3 largest points the RMSE is 0.0045
(4.8.1) and 0.0037 K (4.8.0). From 2 h on the 4.8.1 values are equal to or below the 4.8.0 ones. That column was not
traced.

Noah-MP fixes seen in the 7-day coastal runs:
- ALBEDO: 4.8.1 - 4.8.0 on land is 5443 (1 h) and 9999 (6 h) RMSE on both the CPU and the GPU, i.e. 4.8.0 wrote
  undefined albedo at night and 4.8.1 keeps the last valid value; GPU 4.8.1 - CPU 4.8.1 is 4e-7.
- Canopy evaporation: canopy water reaches 0.37 kg/m2 and up to 19% of the land points are wet in both 4.8.1 runs,
  so the new branch runs; GPU - CPU CANWAT RMSE is 0.0063 kg/m2 at 12 h (4.8.0: 0.0061).

## Not covered

- HAILCAST and SFIRE: their GPU copies carry the 4.8.1 one-line fixes, but no run here uses `hailcast_opt = 1` or
  `ifire = 2`.
- SNICAR snow albedo, the SR2006 pedotransfer option, urban columns with a changed allocation path, sea-ice tiles
  with MYNN/`sfclay` surface layers, nested domains (`couple_or_uncouple_em`), WRF-Hydro, WRF-Solar.
- 2.5 km and 1 km grids, more than 4 GPUs, quilted output.
- Performance on 4.8.1 (no same-node comparison).
