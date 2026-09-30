<p align="center">
  <img src="project_docs/assets/wrf_gpu_banner.svg" alt="WRF-GPU: WRF v4.8.0 on NVIDIA GPUs" width="860">
</p>

<p align="center">
  <img alt="WRF v4.8.0" src="https://img.shields.io/badge/WRF-v4.8.0-492F24?style=for-the-badge&labelColor=2B1B14">
  <img alt="OpenACC" src="https://img.shields.io/badge/OpenACC-NVHPC%2025.9-FFC425?style=for-the-badge&labelColor=492F24">
  <img alt="GPUs" src="https://img.shields.io/badge/GPU-A100%20%7C%20V100-FFC425?style=for-the-badge&labelColor=492F24">
  <img alt="5 km speed-up" src="https://img.shields.io/badge/5%20km-2.62x%20a%20CPU%20node-492F24?style=for-the-badge&labelColor=2B1B14">
</p>

<p align="center">
  <a href="README.GPU.md"><b>Build &amp; run</b></a> ·
  <a href="#current-state-2026-09-28-phase-19"><b>Current state</b></a> ·
  <a href="#choosing-the-number-of-gpus-for-a-grid-a100-40-gb"><b>Choosing GPUs</b></a> ·
  <a href="#what-is-ported"><b>What is ported</b></a> ·
  <a href="#where-the-detail-lives"><b>Detail</b></a>
</p>

### WRF-ARW Modeling System — OpenACC GPU fork  ###

This is WRF v4.8.0 with an OpenACC GPU port. It was developed on NVIDIA V100s (NCAR Casper) and is
now measured on NVIDIA A100s (NCAR Derecho). The driving case since phase 13 is a **real case with
specified lateral boundaries** at 5, 2.5 and 1 km. How to configure, build, run and verify it is in
**[README.GPU.md](README.GPU.md)**. The upstream WRF readme is preserved at the bottom of this file.

#### Current state (2026-09-30, phase 20)  ####

4 x A100 per node, radiation on (`radt=5`), adaptive dt, whole-step mean. Phase 18b and phase 19
are from one palindrome A/B per case (jobs 7624861, 7624862, 7624863); N16 from jobs 7621399-401;
phase 20 (production `65f32017`, source B10: per-call managed allocations made persistent, 227 -> 0
real allocations per step at 1 km) from palindrome A/Bs 7655975, 7655974, 7655976 (threshold 100):

| case | phase-18 N16 | phase 18b | phase 19 | **current** (phase 20) | vs 18b | CPU (ifort, pristine) | GPU vs CPU |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| 5 km, 250x250x60 | 0.16112 s | 0.11715 s | 0.08187 s | **0.07951 s** | **-32.1%** | 0.2143 s, 1 node | 1 GPU node **2.70x faster** |
| 2.5 km, 500x500x60 | 0.32711 s | 0.23645 s | 0.16424 s | **0.16211 s** | **-31.4%** | 0.43278 s, 2 nodes | 1 GPU node **2.67x faster** than 2 CPU nodes |
| 1 km, 1000x1000x60 | 1.0643 s | 0.8014 s | 0.6419 s | **0.4233 s** | **-47.2%** | 0.39676 s, 8 nodes | 1 GPU node 1.07x slower than 8 CPU nodes |
| 1 km on **2 GPU nodes** (8 A100) | | | 0.32550 s | **0.27958 s** | | 0.39676 s, 8 nodes | **1.42x faster** than 8 CPU nodes |

CPU column: Derecho CPU nodes (128 cores, 128 MPI ranks each), same case, same dt (40 / 20 / 8 s)
and same window as the GPU A/B (40 / 40 / 20 simulated minutes from the start, first 3 steps
dropped). 5 km is pristine WRF 4.8.0; 2.5 km and 1 km are pristine WRF 4.7.0 7-day runs
(`/glade/derecho/scratch/srahimi/GPUTesting/{2.5km,1km}/em_real`, window taken from their
`rsl.error.0000`). The 4.7.0 5 km run in the same place gives 0.21112 s over the same window, within
1.5% of 4.8.0. The 1 km 8-A100 row is its own 20-minute run (phase 19: job 7629344; 4 A100 same script
0.64412 s, job 7629345: 1.98x from 4 to 8 GPUs across 2 nodes; phase 20: job 7657664 on `65f32017`).
Phase 20 is byte identical to phase 19 at all three resolutions and over the 5 km 7-day run (43/43
wrfout); record in `diagnostics/phase20_whole_fix_20260929/RESULTS.md`.

* The phase-19 build is **byte identical to phase 18b** at all three resolutions and over the 7-day
  5 km run (43/43 wrfout, job 7624864); phase 18b is byte identical to N16, which passed the 7-day
  verification against the CPU reference. The 7-day 5 km run took 1,448 s (18b 2,012 s; CPU node 3,482 s).
* Production `wrf.exe` `21d319b2` is built from this branch in `real_case_multires_derecho_build/`
  (`provenance/SOURCE_REFRESH.txt` records the exact sources) and staged into all 7 arms:
  5 km 1/2/4 A100, 2.5 km 2/4 A100, 1 km 4 A100 and 1 km 8 A100 (2 nodes,
  `real_case_1km_derecho_8a100`, `nproc 4x2`, `--map-by ppr:4:node`).
* 1 km needs `NVCOMPILER_ACC_POOL_THRESHOLD=100` (set in the shared `environment.sh`); without it
  the per-call scratch of `advect_scalar_pd` / `horizontal_diffusion_s` falls out of the runtime
  pool and the step is ~2.9x slower. Values above 100 are silently ignored.

#### Choosing the number of GPUs for a grid (A100 40 GB)  ####

Measured on Derecho (4 x A100-SXM4-40GB per node), 60 levels, radiation on, whole-step mean. Memory is
the peak `nvidia-smi memory.used` per GPU (phase-19 scaling jobs 7624132/7624133, phase-18 1 km job
7582619); step times are the phase-19 scaling runs (1/2 GPU) and the current production table (4/8 GPU).
Rows marked *estimate* were not run.

| grid (x × y × 60) | columns | GPUs | columns per GPU | peak memory per GPU | mean step | note |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| 5 km, 250 × 250 | 62,000 | 1 | 62,000 | 21.6 GB | 0.224 s | fits easily |
| | | 2 | 31,000 | 19.5 GB | 0.134 s | |
| | | 4 | 15,500 | 17.0 GB | 0.082 s | only 60% efficient: too few columns per GPU |
| 2.5 km, 500 × 500 | 249,000 | 1 | 249,000 | 34.5 GB | 0.816 s | fits, near the 40 GB limit |
| | | 2 | 124,500 | 35.0 GB | 0.342 s | |
| | | 4 | 62,250 | 22.7 GB | 0.164 s | recommended |
| 1 km, 1000 × 1000 | 998,000 | 4 | 249,500 | 29.9 GB | 0.642 s | fits (1 node) |
| | | 8 (2 nodes) | 124,750 | ~20–35 GB *estimate* | 0.326 s | recommended; 1.98x from 4 GPUs |
| | | 1 or 2 | 998,000 / 499,000 | > 40 GB *estimate* | – | does not fit a 40 GB A100 |

How to read it:
* **Memory limit: about 250,000 columns x 60 levels (~15 M grid points) per 40 GB A100** — the largest
  per-GPU load measured (2.5 km on 1 GPU, 1 km on 4 GPUs), using 30–35 GB. Above that, use more GPUs (or
  an 80 GB GPU; *estimate*). Beyond the limit the managed-memory build does not fail cleanly: it pages
  to host memory and runs many times slower.
* `memory.used` is an **upper bound**: the NVHPC runtime pool keeps freed memory
  (`NVCOMPILER_ACC_POOL_THRESHOLD=100`), so it grows toward the available memory (2.5 km reads ~35 GB on
  1 and on 2 GPUs). A small grid still uses ~16 GB (CUDA context, lookup tables, pool).
* **Speed:** aim for roughly **60,000–250,000 columns per GPU**. Below ~30,000 per GPU, extra GPUs add
  little (5 km: 1 -> 4 GPUs is only 2.4x); between the measured points scaling is near-linear or better
  (2.5 km: 1 -> 4 GPUs 4.3x, because 1 GPU sits at its memory limit; 1 km: 4 -> 8 GPUs 1.98x).
* Scale the column count by `levels / 60` for other vertical grids (*estimate*). All three measured
  domains are open water; land costs more time (Noah-MP: +37 ms per step for 62,000 land columns on
  4 GPUs), and its memory cost was not measured.

**Acceptance rule (from 2026-09-27).** A change may differ from the build before it by **at most
1 ULP at first order** — the same inputs through one call, every output the call hands back to
WRF — plus same-binary repeat identity and a 7-day PASS against the CPU reference. "Identical with
FMA contraction off" plus a 7-day PASS is not enough: two such candidates (below) failed the
per-call test by thousands of ULP.

#### What phase 20 did (Noah-MP runoff options, 2026-09-29)  ####

Production is still the phase-19 binary `21d319b2`; phase 20 is committed as Noah-MP carrier stage
07 and is **not yet built into production** (pending: the uncommitted `dyn_em` work on this branch
and the 1 km chains mid-run).

| step | change | gate | status |
| --- | --- | --- | --- |
| runoff options | Noah-MP `opt_runsrf` / `opt_runsub` 1, 2, 4, 5, 7, 8 (`opt_infdv` 0–3) on the GPU; before, only 3/3 was, everything else ran host Noah-MP. Carrier `patches/noahmp_gpu_port/07_runoff_options.patch` + `phys/Makefile` | water 5 km byte identical to production; 3/3 on land byte identical; 48 h vs CPU within 1.26x of the chaos floor | committed, not in production |
| VIC excluded | `opt_runsrf = 6` stays on the CPU path: the upstream fp32 formula cancels ~1e6-fold, so the 1-ULP CUDA/host `powf` difference becomes a 10–100% runoff difference (README.GPU.md §5a) | one step: 33% of the option's effect; 48 h UDROFF 2.27x floor | CPU only |
| STEPWTD | upstream fix: restarted MMF (`opt_runsub = 5`) runs divided by zero (`STEPWTD` set only on cold start) | restart runs complete | committed |
| opt_rad 1, 2 | canopy radiation `opt_rad` 1 and 2 on the GPU (the device branches already existed; only the capability check excluded them); carrier stage 08 | water byte identical; opt_rad 3 byte identical to stage 07; repeats byte identical; one-step GPU-vs-CPU at the opt_rad 3 level; 48 h vs CPU: all atmosphere/flux fields pass, worst soil/groundwater field 1.38x (opt_rad 1) and 1.47x (with MMF) the chaos floor | committed, not in production |

Land performance (all-land 5 km test case, dt 30 s, 48 h): 4 x A100 **1.71x** a 128-core CPU node
(0.118 vs 0.202 s mean step; on water 2.57x median); Noah-MP adds ~37 ms/step on 4 A100 for 62,001
land columns. GPU Noah-MP is gated GPU-vs-GPU like every other module: it cannot be bit-identical to
host Noah-MP because the host and CUDA fp32 math libraries differ (details below, "Noah-MP runoff
options on land"). Stefan's WRF 4.7.0som reference uses `opt_run = 5` and `opt_rad = 1`; both are
GPU-capable after stages 07-08 (his custom `opt_som` does not exist in 4.8). Record: `diagnostics/phase20_noahmp_runoff_20260929/RESULTS.md`.

#### What phase 19 did  ####

Every item byte identical; each A/B'd alone (5 km / 2.5 km mean step), then combined (COMB2).

| step | change | 5 km / 2.5 km | status |
| --- | --- | ---: | --- |
| IPC | `acc_init` before `MPI_Init` (`main/module_wrf_top.F`). Open MPI enables its CUDA-IPC (NVLink) transport only if a CUDA context exists at `MPI_Init`; every halo had been staged through pageable host memory in 32 KB chunks | -21.1% / -20.1% | installed |
| NMHOST | Noah-MP capability scan, 11 per-step tile copies and `ACC_*` zeroing on the device (they migrated 3.7 + 2.2 MB of managed pages per step); carrier stage 06 | -5.5% / -4.3% | installed |
| YSU2 | phase-18 staged YSU plus a rounded `5*ust3`: the old 2-ULP `delta` was one FFMA contraction; oracle 0 ULP on all outputs; carrier `patches/ysu_staged_phase19/` | -3.4% / -7.4% | installed |
| HALO | one fused pack/unpack kernel per exchange (RSL_LITE); MPI skipped for exchanges with no fields | -2.8% / -1.3% | installed |
| RADCP | SW cloud optics per g-point | -0.3% / -0.2% | installed |

Record: `diagnostics/phase19_idle_optimization_II_20260927/RESULTS.md` (plan: `PLAN.md` there).

#### What phase 18 did  ####

| step | change | 5 km mean step | status |
| --- | --- | ---: | --- |
| R-LW / R-SW | RRTMG LW and SW spread over g-points and layers | -36.7% (vs S2) | installed |
| N8 | YSU scratch pool column-fastest | -3.9% | installed |
| N16 | Noah-MP state and output maps + six surface-driver loops on the device together | -8.4% | installed |
| HRD | Noah-MP zero-land tiles stop prefetching every input to the host each step; input-map accumulator/option loops and surface diagnostics on the device | -15.3% | installed |
| CDD | ten `cal_deform_and_div` edge loops on the device (also fixes an N16 host/device ordering race) | -3.5% | installed |
| SER | OpenACC sync queue merged into queue 1 (fixes the stream race behind phase-16 stage 2b), then batched routine-exit drains | ~-0.5% | installed |
| RAD13 + H2 | LW descriptor-free wrappers, McICA setup and ozone interpolation on the device; the bit-identical clear-sky part of a fused SW solver | -5.7% (RAD13 alone); H2 a further -2.5%  | installed |
| rejected | fused cloudy-sky SW solver (up to 4,068 ULP in `RTHRATENSW`), staged YSU kernel (`delta` 2 ULP), lagged host RRTMG (host contention +28.3%) | | documented, not installed |

Record: `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md` (§12–13).

Earlier phases, in one line each (all bit identical, directives only): phases 14–15 ported the
host-only boundary/tendency routines and residual host touches (ordinary step 0.46448 -> 0.17637 s,
-62%); phase 16 made the dycore and the halo unpack asynchronous (-7.5%); phase 17 ported the
cumulus guard, `cal_cldfra1`, four radiation-driver loops and the McICA wrappers (-7.3% mean).

#### What is ported  ####

| Component | Where the code lives |
| --- | --- |
| EM dycore, periodic and specified lateral boundaries, 2-D Smagorinsky, `advect_scalar_pd` | tracked in `dyn_em/`, `share/` |
| Asynchronous dycore and halo unpack (queue 1; the sync queue is merged into it) | tracked in `dyn_em/`, `share/`, `external/RSL_LITE/`, `main/module_wrf_top.F` |
| Microphysics: Kessler, WSM5, WSM6, WSM7 | tracked, except the WSM6 effectRad change: `patches/physics_mmm_wsm6_effectRad_openacc.patch` |
| RRTMG longwave + shortwave, full chain | tracked in `phys/` |
| Revised MM5 surface layer, `sst_skin`, `sst_update`, surface driver | tracked in `phys/` |
| Slab and Noah LSM | tracked in `phys/` |
| **Noah-MP LSM** | **submodule `phys/noahmp`**: carried as `patches/noahmp_gpu_port/` (port + stages 01–08; stages 07–08 committed, not yet in the production binary); `sha256sum -c patches/noahmp_gpu_port/SHA256SUMS.txt` must pass |
| **YSU PBL** | wrapper and scratch pool tracked in `phys/`; the column routine is in **submodule `phys/physics_mmm`**, carried as `patches/ysu_gpu_workspace/`, `patches/ysu_pool_slot_first/` and `patches/ysu_staged_phase19/` |

`phys/noahmp` and `phys/physics_mmm` are **git submodules**: edits inside them are invisible to
this repository and are lost on a submodule init/update. Always apply and check the carriers in
`patches/` before building, and after any refresh of a build tree.

#### Open items  ####

- **The fixed per-step cost limits 4-GPU speed at 5 km.** Ordinary step 1/2/4 A100 0.1397 / 0.0906 /
  0.0701 s (2->4 only 1.29x); about 42 ms per step does not shrink with GPU count (kernel launches,
  syncs, tiny kernels). 2.5 km scales 1.74x from 2 to 4 A100; 1 km 1.98x from 4 to 8 across 2 nodes.
  After the IPC fix `MPI_Wait` is ~6 ms of a 70 ms clean 5 km ordinary step; GPU busy is 73%.
- **Radiation is the largest GPU cost** (~26% of the 5 km mean step): SW solver 59 ms and LW
  ~60 ms per call. The lever is the SW total-sky solver under the 1-ULP oracle.
- **No real-case domain with land has run.** All three real-case domains are open water, so Noah-MP
  land physics has not run on the GPU in the real case. Phase 20 added a synthetic all-land version
  of the 5 km case; on it the default GPU Noah-MP is **not** within 1 ULP of host after one step
  (TSK up to ~270 ULP) because the CUDA and host math libraries differ, see "Noah-MP runoff options"
  below. It is gated GPU-vs-GPU and verified against the CPU like every other module.
- **The cloud excess against the older reference is the WRF version**, not the port: 4.7.0som ->
  4.8.0 raises QCLOUD +55.1%; the port adds +0.61%.

#### Noah-MP runoff options on land (phase 20: carrier stage 07 committed, production rebuild pending)  ####

Production is GPU-capable only for `opt_runsrf = opt_runsub = 3`; every other value runs host
Noah-MP. Phase 20 ported all of `opt_runsrf`/`opt_runsub` 1–8 (and `opt_infdv` 1–3 with option 8) in
track `diagnostics/phase20_noahmp_runoff_20260929/tracks/RUNOFF` (patch `RUNOFF.patch`, 24 files).
Test: the 5 km domain with all ocean turned into land (`cases/land5km*`), one step from a 1-h host
spin-up restart so both paths get identical inputs with water reaching the soil; reference is host
Noah-MP in the same binary (`NOAHMP_GPU_FORCE_HOST=1`). GPU repeats are byte-identical and the host
path is byte-identical to production.

| option | GPU − host after one step, as a fraction of the option's own effect (vs 3/3) | verdict |
| --- | --- | --- |
| 1/1, 2/2, 4/4, 7/7 | ~1e-5 (SFROFF, UDROFF); SMOIS ≤ 4 ULP | same level as the default 3/3 port |
| 5/5 MMF groundwater | ZWT ≤ 6 ULP; UDROFF ≤ 10 ULP | same level as the default 3/3 port |
| **6/6 VIC** | **0.33** (SFROFF); SMOIS up to 121 ULP | **does not work: stays on the CPU path** (see below) |
| **8/8 dynamic VIC** | **0.013**; SMOIS up to 34 ULP | ill-conditioned formula; 48 h: passes every field |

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

**Why VIC and dynamic VIC have the largest error.** Not a port defect: the error comes from fp32 cancellation in the
upstream formulas, which the GPU only exposes. VIC (`RunoffSurfaceVicMod`) computes

    RunoffSurface = Inflow*dt - SoilMoistTopMax + SoilMoistTop + SoilMoistTopMax * X**(1+b)

where each term is ~0.1 m (water in the top two soil layers) and the result is ~4e-8 m per step. One
ULP of a 0.1 m term (~7e-9 m) is then ~20% of the answer, so the 1-ULP difference between the device
and host `powf` in `X**(1+b)` becomes a 10% median (up to 100%) difference in surface runoff. Dynamic
VIC has the same structure (`RunoffSatExcessDynamicVic`: `DepthY − Wmax/(b+1)·[(1−W0/Wmax)**(b+1) −
(1−W/Wmax)**(b+1)]`, a difference of two nearly equal powers). The measured differences behave
like rounding, not like a plumbing bug: they are unbiased (50.7% GPU > host, mean ≈ 0), appear only
in cells with surface water input, and are spread over all 12 soil types (a wrong parameter would
bias the sign or pick out soil types). In fp32 the host answer is itself noise at this level: any
change of compiler, FMA contraction or libm moves it by the same amount. Making these two options
pass would need an algebraic rewrite of the upstream formula (or fp64 for it), i.e. a science-code
change; until then keep 6 and 8 on the host path.

**Why 1/1, 2/2, 4/4, 7/7 and 5/5 are not exact either.** Mostly inherited: the runoff routines get
inputs that already differ because the default GPU Noah-MP energy/canopy part is not bit-identical
to host (same mechanism as the 2026-09-05 G1 oracle: canopy-solver iteration count and FMA
contraction). In the one-step test, 74–100% of the cells where a runoff field differs also differ in
transpiration, soil evaporation, canopy evaporation or canopy/ground temperature (e.g. 5/5: 531 of 610
ZWT cells). In the remaining cells the runoff routines' own arithmetic adds ≤ 1–3 ULP (7/7 SFROFF:
17 ULP in 11 cells).

**"Water table 6 ULP"** means the water-table depth ZWT itself (opt 5, MMF). It differs in 610 of
62,001 columns, all with the water table 2.4–3.0 m deep (just below the 2 m soil column, where soil
and aquifer exchange water); one ULP there is 2.4e-7 m, so the maximum difference is 1.4e-6 m
(1.4 µm) after one step. The derived recharge RECH differs at the same cells (≤ 1e-4 mm, large ULP
counts only because RECH is near zero).

**Why the GPU Noah-MP is not bit-identical to host Noah-MP (and why other modules never showed it).**
The host path uses nvfortran's x86 single-precision math library, the GPU path CUDA's; they differ
(and neither is correctly rounded): exp/log/log10/atan/tanh/cos/acos differ by 1–3 ULP in 0.2–45%
of inputs (`ulp_probe/`), with FMA on or off. A bit trace of one column shows host and GPU identical
up to `CanopyRadiationTwoStream`, whose first `log` differs by 2 ULP; the iterative canopy energy
solver then turns that into ~270 ULP in TSK within the same call. Other modules were gated GPU
against GPU (same library on both sides) and verified against the CPU over 7 days, never bit-matched
to host. Decision (2026-09-29): keep CUDA math and gate Noah-MP the same way.

**Gate and verification of the runoff options** (binary `37ca457d`):
- all-water 5 km production case byte-identical to production in all 279 variables; 3/3 on land
  byte-identical to production; GPU repeats byte-identical;
- 48 h on the wet land case against the pristine WRF 4.8.0 CPU reference (ifort, 128 ranks, same
  Noah-MP source and tables): PASS if RMSE(GPU−CPU) ≤ 1.10 × max(3/3 value, the option's own
  1-ULP chaos floor). T2, TSK, QFX, ACHFX, RAINNC, CANWAT, Q2 pass for every option and dynamic VIC
  passes every field. 10 fields are at 1.11–1.26× a single-realization floor. The one outlier is
  VIC subsurface runoff (UDROFF 2.27× floor, 0.8% of the option's effect), the cancellation above.

Detail: `diagnostics/phase20_noahmp_runoff_20260929/RESULTS.md` and `verify48/verify48_result.txt`.

#### Upstream WRF defects found and fixed here  ####

These are bugs in stock WRF v4.8.0, surfaced by gates built for the port. Each fix changes
behaviour **only where upstream was undefined**.

**1. The YSU wrapper writes uninitialized memory into `RQCBLTEN` / `RQIBLTEN`**
(`phys/module_bl_ysu.F`). `qctnp`/`qitnp` are written only inside `if(f_qc)`/`if(f_qi)`, but the
wrapper scatters its never-initialized staging arrays into the tendencies unconditionally, so any
configuration without cloud water or cloud ice (e.g. Kessler, `em_tropical_cyclone`) receives stack
garbage (observed `0x000000000E304230` where 0.0 was expected). Fix: zero the qc/qi staging before
the call in both the GPU and host paths. Found by `phys/ysu_gpu_oracle/run_wrapper_oracle.sh`.

**2. `get_pblh` can read past the top of the column** (`phys/physics_mmm/bl_ysu.F90`). The
lowest-500 m search `do while (zw1d(k) .le. 500.)` has no upper bound. Fix: `if (k .ge. kte) exit`,
which preserves every column that terminated normally before.

**3. Restarted Noah-MP MMF runs divide by zero** (`phys/noahmp/drivers/wrf/NoahmpInitMainMod.F90`).
`STEPWTD` (steps between lateral groundwater calls) is set only inside the cold-start branch and is
not in the restart file, so any `opt_runsub = 5` run started from a restart dies at the first step in
`module_first_rk_step_part1` (`mod(itimestep, STEPWTD)`), on host and GPU alike. Fix: set it outside
the restart guard. Fixed in the phase-20 track only (not yet in the carrier).

#### Where the detail lives  ####

[README.GPU.md](README.GPU.md) (build, run, verify — read it before running anything),
[UNIVERSAL_PORT_GATE.md](project_docs/reviews/UNIVERSAL_PORT_GATE.md) (what a port must prove),
[BENCHMARKS.md](project_docs/BENCHMARKS.md) (how to measure without fooling yourself).

| Phase | Record |
| --- | --- |
| 14–15 — host-only BC/tendency routines, UVM fault attribution | `diagnostics/phase14_hotspot_20260917/RESULTS.md`, `diagnostics/phase15_uvm_attrib_20260918/PORT_RESULTS.md` |
| 16 — asynchronous execution | `diagnostics/phase16_async_overlap_20260919/RESULTS.md` |
| 17 — three resolutions, surface-driver port | `diagnostics/phase17_surface_driver_port_20260920/SESSION_2026-09-22_PHASE17.md`, `real_case_{5km,2.5km}_derecho_4a100/VERIFICATION.md` |
| 18 — full optimization | `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md`, `SESSION_2026-09-27_PHASE18B_HANDOFF.md` |
| 20 — Noah-MP runoff options on land | `diagnostics/phase20_noahmp_runoff_20260929/RESULTS.md` |

Only markdown records and small result packets under `diagnostics/` are tracked; run trees,
binaries and profiles are not (see `.gitignore`).

---

### Upstream WRF-ARW Modeling System  ###

We request that all new users of WRF please register. This allows us to better determine how to support and develop the model. Please register using this form:[https://www2.mmm.ucar.edu/wrf/users/download/wrf-regist.php](https://www2.mmm.ucar.edu/wrf/users/download/wrf-regist.php).

For an overview of the WRF modeling system, along with information regarding downloads, user support, documentation, publications, and additional resources, please see the WRF Model Users' Web Site: [https://www2.mmm.ucar.edu/wrf/users/](https://www2.mmm.ucar.edu/wrf/users/).
 
Information regarding WRF Model citations (including a DOI) can be found here: [https://www2.mmm.ucar.edu/wrf/users/citing_wrf.html](https://www2.mmm.ucar.edu/wrf/users/citing_wrf.html).

The WRF Model is open-source code in the public domain, and its use is unrestricted. The name "WRF", however, is a registered trademark of the University Corporation for Atmospheric Research. The WRF public domain notice and related information may be found here: [https://www2.mmm.ucar.edu/wrf/users/public.html](https://www2.mmm.ucar.edu/wrf/users/public.html).

