# Phase 20: Noah-MP runoff options on the GPU (2026-09-29)

Scope (user request): port every `opt_runsrf` / `opt_runsub` (1..8) of Noah-MP to the GPU path. Before this,
only 3/3 was GPU-capable; any other value fell back to host Noah-MP. opt_som is out of scope (it exists only
in the WRFV4.7.0som custom code, not in 4.8).

Isolation: all work is in this folder. Track `tracks/RUNOFF` is a copy of the phase-19 COMB2 production tree;
the main tree, production binaries and running cases were not touched. Nothing committed.

## Code (tracks/RUNOFF/RUNOFF.patch, 24 files)

* `GpuSoilWaterMainMod.F90`: restored all runoff calls/USEs in host order (runsrf 1,2,4..8 incl. the
  fine-step VIC/XAJ/DynVIC calls; runsub 1, 2, 5). Wetland / tile drainage / irrigation stay excluded.
* `!$acc routine seq` on 19 routines of the runoff closure; allocatable locals -> fixed 1:4 / 0:4 in
  `GpuGroundWaterTopModelMod`, `GpuShallowWaterTableMmfMod`.
* Parameter plumbing the S4c generator had pruned: BVIC, AXAJ, BXAJ, XXAJ, BBVIC, GDVIC, BDVIC, KLAT_FAC
  (per soil type), TIMEAN, FSATMX, ROUS, CMIC, DRAIN_LAYER_OPT added to the payload
  (`GpuC4ParameterTypeMod`, `NoahmpGpuPackParameters`) and copied in `GpuWaterVarInTransferMod`.
* `NoahmpGpuCapable`: runsrf/runsub envelope 1..8, opt_infdv 0..3; the 7 runoff fallback controls removed.
  New switch `NOAHMP_GPU_FORCE_HOST=1` forces the host path (used as the in-binary reference).
* `phys/Makefile`: new prerequisites.
* **Upstream bug fix (host init)**: `NoahmpInitMainMod.F90` set `STEPWTD` only on cold start, so every
  restarted opt_runsub=5 (MMF) run died with an integer divide-by-zero in
  `module_first_rk_step_part1` (`mod(itimestep,STEPWTD)`), on host and GPU alike (job 7642162).
  Moved out of the restart guard. Matters for any segmented MMF restart chain.

Implementation by Codex (1 iteration, `COMPILE OK (32 targets)`), reviewed; binaries `9dd51546` (port) and
`37ca457d` (port + STEPWTD fix), builds 7641302 / 7642229.

## Test case (cases/)

`land5km`: real_case_5km_derecho_4a100 with every ocean point turned into land (make_land_case.py):
12 USGS vegetated categories x 12 soil textures in 25x25 blocks, smooth SMOIS/VEGFRA/LAI, MMF inputs
(EQZWT -2..-8 m, RIVERBED, RECHCLIM, FDEPTH); atmosphere, terrain, LBCs unchanged; dt 30 s fixed.
`land5km_wet`: + melting snow (40 mm SWE) on half the blocks and wetter soil, so runoff schemes get
surface water input. `land5km_wet_rst33/55`: restarts from 1 h host spin-ups (same inputs for both paths
with water input active). Runner `infra/run_arms.pbs`; analysis `infra/analyze_fo.py`, `infra/compare_ulp.py`.

## Results (same binary, GPU vs NOAHMP_GPU_FORCE_HOST=1, 4xA100)

Controls:
* GPU repeat: byte-identical (3/3, 5/5 cold; 5/5 restart).
* Host path unchanged: new binary's host fallback byte-identical to COMB2 production (5/5, 7/7);
  3/3 GPU byte-identical to production; STEPWTD fix leaves 3/3 byte-identical.
* Device execution confirmed: NVCOMPILER_ACC_TIME, 5/5: `noahmpgpurun` kernel launched 120/120 steps.

**Existing default port (3/3, not changed here) is NOT within 1 ULP of host on land** at first order:
TSK 264-273 ULP, HFX/LH/EAH up to 1e4-5e6 ULP (1 step). Same mechanism as the 2026-09-05 G1 oracle
(canopy solver iteration count/contraction). It never showed in production: all production domains are water.

One step from the wet restart (runoff-effect = option minus 3/3 on host; err = GPU minus host):

| option | SFROFF err/effect | UDROFF err/effect | SMOIS maxULP |
|---|---:|---:|---:|
| 1/1 TOPMODEL+GW | 1.1e-5 | 1.5e-5 | 3 |
| 2/2 TOPMODEL equil. WT | 1.5e-5 | 5.4e-8 | 4 |
| 4/4 BATS | 1.5e-5 | 7.6e-7 | 4 |
| 5/5 MMF (restart) | SFROFF 3355 ULP (4.7e-10 abs) | UDROFF 10 ULP; ZWT 6 ULP | 2 |
| 6/6 VIC | **0.33** | - | 121 |
| 7/7 Xinanjiang | 2.1e-5 | - | 4 |
| 8/8 DynVIC (infdv 1,2,3) | 0.013 | - | 34 |

VIC/DynVIC: differences are unbiased (50.7% GPU>host, mean diff ~0), only in cells with surface water
input, spread over all 12 soil types. Mechanism is fp32 cancellation in the upstream formula
`Inflow*dt - SoilMoistTopMax + SoilMoistTop + SoilMoistTopMax*X**(1+b)`: terms ~0.1 m, result ~4e-8 m per
step, so a 1-ULP device powf difference becomes ~10% of the runoff (median rel. diff measured 9.9%).
Not a plumbing defect (a wrong parameter would bias the sign).

1 hour (120 steps, WTABLE every 10 min, cold and after restart): no NaN; RMS(GPU-host) per option is
the same order as the 3/3 baseline for TSK/HFX/LH/T2; runoff/ZWT drift 1e-8..1e-4 of the 1-h change.

## Against the port policy (<=1 ULP first order)

No runoff option meets 1 ULP, and neither does the pre-existing default GPU Noah-MP on land. Options
1/2/4/5/7 are at the default port's level (few ULP on soil water, ~1e-5 of the option effect); VIC and DynVIC
are larger only because their formula is ill-conditioned in fp32. Decision needed from the user.

## Where the non-VIC differences come from (one step from the wet restart)

A differing cell counts as "inherited" when ETRAN, EDIR, ECAN, TG or TV also differ there (energy/canopy
part of the default port, not touched here); otherwise "own" (runoff/soil-water arithmetic).

| option | SFROFF cells (inherited / own, own max ULP) | UDROFF cells | SMOIS cells |
|---|---|---|---|
| 1/1 | 2426 (1794 / 632, 3) | 34 (30 / 4, 1) | 43 (43 / 0) |
| 2/2 | 3110 (2331 / 779, 3) | 5718 (4528 / 1190, 2) | 44 (44 / 0) |
| 4/4 | 94 (94 / 0) | 252 (195 / 57, 1) | 36 (34 / 2, 1) |
| 7/7 | 48 (37 / 11, 17) | 31 (23 / 8, 1) | 36 (34 / 2, 1) |
| 5/5 ZWT | 610 (531 / 79); ZWT 2.4-3.0 m deep, ULP 2.4e-7 m, max diff 1.4e-6 m = 6 ULP | | |

README.md section "Noah-MP runoff options on land" carries the explanation (VIC cancellation, inherited
default-port differences, meaning of the ZWT ULP).

## Gate decision (user, 2026-09-29): keep CUDA math, gate GPU against GPU

Why host-vs-GPU bit matching is not the gate: the host single-precision math library (nvfortran x86)
and CUDA's differ, and neither is correctly rounded. Probe (ulp_probe/, 2.1-4.2M inputs each): host
single exp/log/log10/atan/tanh/cos/acos differ from device single by 1-3 ULP in 0.2-45% of inputs AND
from device double-then-round in 5-56%. (An earlier note that double-then-round reproduces the host was
WRONG: that probe compared device double with host double.) FMA on/off does not change it. Noah-MP's
iterative canopy solver turns such 1-ULP seeds into ~270 ULP TSK after one step, so <=1 ULP vs host
would need one shared math implementation on both paths. Diagnostic tracks NOFMA/DBLM/DBLMS/TRACE
(not for installation) document this; the bit trace (TRACE) shows everything up to
CanopyRadiationTwoStream identical and the first divergence at its `log` (SingleScatAlb, 2 ULP).
Trap: `-gpu=nofma` is the device switch; `-Mnofma` affects the host only.

GPU-vs-GPU gate for the RUNOFF track (binary 37ca457d):
* all-water 5 km production case, 40 min: byte identical to production COMB2 in all 279 variables
  (job 7646129);
* 3/3 on land byte identical to production; repeats byte identical;
* runoff routines add <=1-3 ULP where their inputs agree (one-step restart test above).

## 48 h verification against the CPU reference (ref480: pristine WRF 4.8.0, ifort, 128 ranks)

Wet land case, fixed dt 30 s, hourly output, 48 frames. Same Noah-MP source, drivers and parameter
table as ours (checked). err = RMSE(GPU_X - CPU_X); base = same for 3/3; floor = RMSE(GPU_X pert -
GPU_X) with THM/T perturbed by 1 ULP (T alone is inert: THM is the prognostic). PASS if
err <= 1.10 x max(base, floor). Full table: verify48/verify48_result.txt (infra/verify48.py).

* T2, TSK, QFX, ACHFX, RAINNC, CANWAT, Q2: PASS for every option. 8/8 (dynamic VIC) PASS on every field.
* SH2O1 err ~3x the 3/3 base for options 1,2,4,5,6,7 is chaos, not the port: each option's own
  floor is also ~3x (e.g. 1/1 err 2.22e-4, floor 2.14e-4).
* 11 marginal flags, 10 of them 1.11-1.26x max(base, floor) with a single-realization floor:
  11 ZWT 1.11, 22 SH2O1 1.13, 22 ZWT 1.26, 55 PSFC 1.11, 55 ACLHF 1.11, 55 SH2O4 1.16, 55 SNOWH 1.12,
  66 SH2O4 1.15, 66 SNOWH 1.12, 77 SNOWH 1.11.
* One outlier: 6/6 VIC UDROFF 2.27x its floor (0.8% of the option's own effect) - the fp32
  cancellation in the upstream VIC formula documented above.


## Decision (user, 2026-09-29): VIC stays on the CPU path

**VIC surface runoff (`opt_runsrf = 6`) does not work on the GPU and must stay on the CPU path.**
`NoahmpGpuCapable` returns false for it, so every tile with `opt_runsrf = 6` runs host Noah-MP.

Reason: the upstream VIC formula (`RunoffSurfaceVicMod.F90`) is ill-conditioned in single precision.

    RunoffSurface = Inflow*dt - SoilMoistTopMax + SoilMoistTop + SoilMoistTopMax * X**(1+b)
    X = 1 - (WaterDepthInit + Inflow*dt) / WaterDepthMax

`SoilMoistTopMax` and `SoilMoistTop` (water held in the top two soil layers) are ~0.1-0.2 m, while the
runoff they produce is ~4e-8 m per step: the result is the difference of numbers ~10^6 times larger than
itself. One fp32 ULP of a 0.1 m term is 7.45e-9 m, i.e. ~20% of the answer, so any 1-ULP difference in
`X**(1+b)` becomes a 10-100% difference in the runoff. The GPU's `powf` (CUDA) and the host's (nvfortran
x86) differ by 1 ULP in ~6% of inputs, so the GPU cannot reproduce the host VIC runoff, and the port
cannot fix this without changing the science formula (an algebraic rewrite or fp64 for this expression).

Measured (land5km_wet, phase 20):
* one step from identical inputs: GPU-host surface-runoff difference = 33% of the VIC option's own
  effect (median 10% per cell, max 944,004,843 ULP); soil moisture differs in 8,279 columns (121 ULP);
* the differences are unbiased (50.7% GPU > host, mean ~0), occur only in columns with water reaching
  the soil, and are spread over all 12 soil types - the signature of rounding, not of a wrong
  parameter;
* 48 h against the ifort CPU reference: VIC subsurface runoff (UDROFF) error is 2.27x its own 1-ULP
  chaos floor, the only field of any option above 1.26x.

## Committed (2026-09-29), production rebuild pending

Carrier stage `patches/noahmp_gpu_port/07_runoff_options.patch` (23 files; = COMB2 -> RUNOFF track incl. the
VIC exclusion; final track binary e02e3bb6, build 7650239; applies with --fuzz=0 and reproduces the track byte for byte), SHA256SUMS.txt (7 stages + 25
live files), tracked `phys/Makefile` dependency line. Installed on the GPU: opt_runsrf/opt_runsub 1, 2, 4,
5, 7, 8 (opt_infdv 0-3); VIC (opt_runsrf = 6) on the CPU path. Production rebuild deferred by the user
until the separate uncommitted dyn_em work (phase20_whole_fix) is settled and the 1 km chain arms carry
HOLD_BINARY; then check byte identity on the 5 / 2.5 / 1 km water cases.

## opt_rad 1, 2, 3 on the GPU (carrier stage 08, committed 2026-09-30)

Track RAD (d5c1a4c7) = RUNOFF + one line in NoahmpGpuCapable. The device two-stream routine already held the
opt_rad 1/2 branches and all their parameters. Gates (records/opt_rad_*.txt):
* water 5 km byte-identical to production (7657237); opt_rad 3 byte-identical to RUNOFF e02e3bb6; opt_rad 1 and
  Stefan's configuration (opt_rad 1 + 5/5) repeats byte-identical (7657235/36);
* one step from the wet restart, GPU vs forced host (max ULP): TSK 264 / 251 / 250, ALBEDO 4685 / 5727 / 5826,
  FSA max |diff| 0.049 / 0.060 / 0.061 W m-2 for opt_rad 3 / 1 / 2, against an option effect of 141-172 W m-2;
* 48 h against the CPU reference (cpu_rad1/rad2/stefan, develop jobs 7657964/65/66; GPU 7657238, chaos floors
  7657239; verify48/verify48_{rad1,rad2,stefan}.txt): every atmosphere/flux field passes for all three.
  opt_rad 2 passes every field (worst 1.01x). opt_rad 1: UDROFF 1.38x, SH2O1 1.15x, SFROFF 1.14x, SH2O4 1.13x,
  SNOWH 1.12x (UDROFF error = 0.9% of the option effect). Stefan (opt_rad 1 + 5/5): RECH 1.47x, SMCWTD 1.42x,
  UDROFF 1.37x, SH2O4 1.11x - errors 4e-5, 4e-6 and 1.5e-4 of the option effect. These exceed the runoff
  options' 1.11-1.26x band; the floor is a single realization. Accepted (GPU-vs-GPU gate passed, no
  mechanism like VIC's); a second chaos realization would tighten the bound.

## Soil and snow options on the GPU (carrier stage 09, committed 2026-09-30)

Track `tracks/OPTS` (Codex, verified independently), binary `d219e42b` (build 7664240). Only
`NoahmpGpuDriverMod.F90` changes (patch `tracks/OPTS/OPTS.patch` = carrier `09_soil_snow_options.patch`):
`NoahmpGpuCapable` admits `opt_tksno` 1-5, `opt_btr` 1-3, `opt_inf` 1-2, `opt_stc` 1-3, `opt_gla` 1-2,
`opt_rsf` 1-4, `opt_snf` 1-5, plus the seven values in the column-configuration cache key (inert: fixed per run).
Source check: no file deleted; host Noah-MP sources unchanged; all 50 option tests of the host code present
one-for-one in the Gpu clones with identical arithmetic (SoA column index only); `SoilDiffusivityConductivityOpt2`
present and called; opt_snf 4 inputs (MP_SNOW/GRAUP/HAIL) filled for every option; per-column option values from
the unchanged `GpuConfigVarInTransferMod`.

Gates (jobs 7664529 water, 7664530 land one step; `records/opts_one_step_7664530.txt`):
- water 5 km byte-identical to production COMB2; defaults (3/3, opt_rad 1) byte-identical to the stage-08 build
  d5c1a4c7 and to its earlier run; GPU repeats byte-identical for the default and all 17 values;
- every value differs from the forced-host path at the default's level: TSK 251-319 ULP (default 251),
  max |TSK| difference <= 0.0097 K; HFX <= 1.01 W m-2, LH <= 0.66 W m-2 (default 1.01 / 0.64);
- option effect vs the default on the GPU: tksno 0.09-0.33 K TSK, btr 1.06 K, stc 8.2-8.8 K, rsf 0.49-2.98 K;
  inf 2 changes only RUNSB (450 cells, <= 4 ULP, identical cells and size on GPU and host);
  **opt_snf 2-5 and opt_gla 2 are inert in this test** (no precipitation in the step: RAINNC = SNOWNC = SR = 0;
  no glacier columns).

Not done (left for future work, README.GPU.md): the 48 h accuracy test against the CPU reference (17 CPU
references `verify48/cpu_<opt><val>` submitted, 6 finished on 2026-09-30) and a winter case for opt_snf,
opt_inf and opt_gla. The Noah-MP port ends here (user decision, 2026-09-30).

## Production install (2026-10-01)

Production `7f5b7c88` = B10 `65f32017` + Noah-MP stages 07-09 (build 7665919). Byte identical to `65f32017` on
the 5 km water case (7665928) and on land with default options (opt_rad 3, 3/3; 7669617). Staged into all seven
arms. Record: `records/install_7f5b7c88.txt` (includes why the first land gate, with opt_rad 1, had to differ).
