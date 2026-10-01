# WRF-GPU development record

Every phase of the OpenACC port, what each change did and what it measured, the rules a change must
pass, and where each record lives. For the production state see
[README_Current_States.md](README_Current_States.md); for configure, build, run and verify see
[README_Build_Run.md](README_Build_Run.md) (its sections 1–7 are the ones this file held before
2026-09-30, with the same numbers). Overview and GPU sizing: [README.md](README.md).

## Acceptance rule (from 2026-09-27)

A change may differ from the build before it by **at most
1 ULP at first order** — the same inputs through one call, every output the call hands back to
WRF — plus same-binary repeat identity and a 7-day PASS against the CPU reference. "Identical with
FMA contraction off" plus a 7-day PASS is not enough: two such candidates (below) failed the
per-call test by thousands of ULP.

**Before porting anything else, read `project_docs/reviews/UNIVERSAL_PORT_GATE.md`.** The per-call
1-ULP test is measured with a double-call oracle (same inputs, one call, every output the call returns
to WRF).

## Performance by phase (4 x A100 per node, whole-step mean)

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

## What phase 20 did: persistent per-call scratch (B10, 2026-09-29/30)

Every automatic (per-call) array that made a real `cuMemAllocManaged`/`cuMemFree` per call under
`-gpu=mem:managed` became module-level persistent scratch (allocated once, re-allocated only on a
bounds change, `!$acc enter data create`, `data create` -> `data present`). 1 km rank-0 census:
**227 -> 0 real allocations per step**. Areas: diffusion, advection, small/big-step and `module_em`
scratch, lateral-boundary relaxation, `solve_em`'s `moist_tend`/`moist_old` (440 MB each at 1 km, via the
registry-generated `inc/i1_decl.inc`; needs a full build), WSM6 balanced padded j-chunks, the PBL /
shallow-cumulus / surface / radiation driver locals and the five RRTMG LW McICA arrays.

| case | phase 19 (OVH) | phase 20 (B10) | peak GPU memory |
| --- | ---: | ---: | ---: |
| 5 km | 0.07935 s | 0.07951 s (+0.2%, noise) | 17.1 GB |
| 2.5 km | 0.16078 s | 0.16211 s (+0.8%) | 22.8 GB |
| 1 km | 0.6318 s | 0.4233 s (**-33%**) | 32.0 GB |
| 1 km, 8 A100 (2 nodes) | 0.32550 s | 0.27958 s (-14%) | |

Byte identical to phase 19 at all three resolutions (every wrfout `cmp`), repeat controls identical,
5 km 7-day 43/43 wrfout identical. Installed as production `65f32017`. RAD4 (column-first SW solver
inputs) was identical for 40 minutes but failed the 7-day identity (4/43 files): closed, not installed.
Record: `diagnostics/phase20_whole_fix_20260929/RESULTS.md` and `SESSION_2026-09-30_PHASE20_HANDOFF.md`.

## What phase 20 did: in-kernel advection face fluxes (ADVF2, 2026-09-30/10-01)

The horizontal order-5 branch (`h_*_adv_order = 5`, the default) of `advect_scalar`, `advect_u`,
`advect_v` and `advect_w` in `dyn_em/module_advect_em.F` now computes each cell's face fluxes inside the
kernel that updates the tendency (porting lesson 4 of the WOOF GPU port of WRF):

* **y direction:** the face-flux kernel (writes the 3-D `as_/au_/av_/aw_fqy` array) and the
  flux-divergence kernel become one `collapse(3)` kernel that evaluates the fluxes at faces j and j-1 in
  registers. The polar path keeps the original two kernels.
* **x direction:** the kernel with a gang-private `fqx(i,k)` row and three inner loops becomes one
  `collapse(3)` kernel that evaluates the fluxes at faces i+1 and i per thread.
* Every face value reproduces the original assignment sequence: same expressions, same IF precedence,
  the upstream `ub`/`vb` at specified boundaries (u, v), the fixed east-face operands of `advect_v`, and
  the separate `k = ktf+1` statements of `advect_w`. Each face flux is computed twice (once per
  neighbouring cell), which costs less than the memory traffic and kernel boundary it removes.
* `advect_scalar_pd` is not changed: its positive-definite limiter rescales the outgoing fluxes from the
  stored 3-D flux arrays.

| case | B10 mean step | ADVF2 mean step | ordinary step | wrfout vs B10 | A/B job |
| --- | ---: | ---: | ---: | --- | --- |
| 5 km | 0.07928 s | 0.07576 s (**-4.44%**) | -6.15% | byte identical | 7665506 |
| 2.5 km | 0.16196 s | 0.15504 s (**-4.27%**) | -5.72% | byte identical | 7665507 |
| 1 km (pool threshold 100) | 0.4231 s | 0.4100 s (**-3.10%**) | -3.57% | byte identical | 7665508 |

Same-job palindrome A/Bs against B10 (`65f32017` sources); repeat controls identical. The 1 km effect is
1.6x that job's noise floor (0.008 s, the largest span of any arm); the threshold-unset pair in the same
job gives the same -3.6%. `advect_scalar` alone (ADVF) gave -3.05 / -2.55 / -1.49%; the
`advect_u/v/w` part adds the rest. 5 km 7-day: 43/43 wrfout byte identical (job 7665908, wall 1359 s;
B10's 7-day run took 1414 s, a different job). The pre-test estimate from kernel-time share (~1% for
ADVF at 5 km) was 3x too low: the change also removes a gang-private array and a kernel boundary, which
a kernel-share ceiling does not count.

Applied to `dyn_em/module_advect_em.F` in commit `5d72a3256` (sha256 `700515b1...`); the change against the
B10 source is kept in `patches/advf_inkernel_flux/`. **The production binary has not been rebuilt with it
yet**; the next production build must be A/B checked against production `7f5b7c88` before staging.

Two other WOOF lessons were measured the same day and failed their 1% gate, so nothing was built:
lesson 12 (oversized per-thread arrays: of 1054 kernels only 10 use local memory, at most 192 B in any
kernel with GPU time; `diagnostics/phase20_whole_fix_20260929/lesson12_lmem/AUDIT.md`) and lesson 14
(error-only host readbacks: all device-to-host readbacks are 0.28% of the traced step; the idle cost is
the ~900 `acc wait` gaps per step, mostly host code between kernels;
`diagnostics/phase20_whole_fix_20260929/lesson14_hostsync/CENSUS.md`).

## Noah-MP on the GPU (port finished 2026-10-01, production `7f5b7c88`)

The Noah-MP port is finished. Production `7f5b7c88` (B10 `65f32017` + Noah-MP carrier stages 07-09) carries
every stage. With default namelists its output is byte identical to `65f32017` on the 5 km water case and on land.
By decision (2026-09-30) nothing else in Noah-MP will be ported; anything outside the GPU envelope below keeps
running upstream host Noah-MP in the same binary.

**How it runs.** Each Noah-MP call goes through `NoahmpGpuCapable` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90`),
once per call for each MPI rank's tile. If the tile and the namelist are inside the envelope, the whole tile runs on the
GPU: one thread per land column, generated `Gpu*Mod` clones of the Noah-MP source in SoA layout, and the
forcing, input, state and output maps on the device. Otherwise the whole tile runs the unchanged host Noah-MP loop,
so a configuration outside the envelope is slower but never wrong. `NOAHMP_GPU_FORCE_HOST=1` (environment)
forces the host path in any build; it is the in-binary reference for the gates. `phys/noahmp` is a git
submodule, so the port is carried as `patches/noahmp_gpu_port/` (apply stages 01-09 in order;
`sha256sum -c patches/noahmp_gpu_port/SHA256SUMS.txt` must pass).

**What runs where** (every WRF 4.8 namelist default is on the GPU):

| setting | on the GPU | host Noah-MP only |
| --- | --- | --- |
| `opt_runsrf` / `opt_runsub` | `opt_runsrf` 1-5, 7, 8 and `opt_runsub` 1-8 (3/3 default, 5 = MMF); `opt_infdv` 0-3 | `opt_runsrf = 6` (VIC; fp32 cancellation, see "Noah-MP runoff options on land") |
| `opt_rad` | 1, 2, 3 (default) | - |
| `opt_tksno` | 1 (default) - 5 | - |
| `opt_btr` | 1 (default) - 3 | - |
| `opt_inf` | 1 (default), 2 | - |
| `opt_stc` | 1 (default) - 3 | - |
| `opt_gla` | 1 (default), 2 (glacier columns themselves run on the host) | - |
| `opt_rsf` | 1 (default) - 4 | - |
| `opt_snf` | 1 (default) - 5 | - |
| `dveg` | 4 (default) | all others |
| `opt_crs`, `opt_sfc`, `opt_frz`, `opt_scf`, `opt_soil`, `opt_pedo` | 1 (default) | all others |
| `opt_alb`, `opt_tbot`, `opt_compact` | 2 (default) | all others (incl. SNICAR, `opt_alb = 3`) |
| crop, irrigation, tile drainage, wetland | off (default) | on |
| land use / soil | USGS, 4 soil + 3 snow layers | MODIS (`MODIFIED_IGBP_MODIS_NOAH`), 5 soil layers |
| tile content | land and water | any urban, glacier or sea-ice column, or `sf_urban_physics /= 0`, sends the whole tile to the host |
| other | `soiltstep = 0`, `noahmp_acc_dt = 0`, `noahmp_output = 1`, no WRF-Hydro, one OpenMP thread | otherwise |

**Port history.**

| stage | what moved to the GPU | measured |
| --- | --- | --- |
| port (2026-08/09) | Noah-MP column physics as one device kernel: AoS -> SoA for 784 fields, `NoahmpGpu*` module clones, residency | in-WRF cost 61.71 -> 2.07 us per column-step; 2.33x on the WRF step |
| 01 | forcing copies cut to the levels Noah-MP reads | input map -60%, step -21.5% (casper29) |
| 02 | input-map tile copies | step -3.8% |
| 03 | forcing map on the device | median step -18.7% |
| 04 (N16) | state and output maps on the device | -8.4 / -15.2 / -16.9% at 5 / 2.5 / 1 km |
| 05 (HRD) | zero-land tiles stop prefetching inputs to the host; input-map option loops on the device | -15.3 / -19.1% at 5 / 2.5 km |
| 06 (NMHOST) | capability scan, tile copies and `ACC_*` zeroing on the device | -5.5 / -4.3% at 5 / 2.5 km |
| 07 | runoff options 1, 2, 4, 5, 7, 8; VIC kept on the host; upstream STEPWTD restart fix | 48 h vs CPU within 1.26x of the chaos floor (VIC 2.27x) |
| 08 | `opt_rad` 1, 2 | 48 h: worst 1.38x (opt_rad 1), 1.47x with MMF |
| 09 | `opt_tksno`, `opt_btr`, `opt_inf`, `opt_stc`, `opt_gla`, `opt_rsf`, `opt_snf` (all values) | one step only (see future work) |

Stages 01-03 were measured on Casper (casper29) and 04-06 on Derecho 4 x A100. Detail and gates per stage:
`patches/noahmp_gpu_port/README.md`.

Phase-20 stage gates:

| step | change | gate | status |
| --- | --- | --- | --- |
| runoff options | Noah-MP `opt_runsrf` / `opt_runsub` 1, 2, 4, 5, 7, 8 (`opt_infdv` 0–3) on the GPU; before, only 3/3 was, everything else ran host Noah-MP. Carrier `patches/noahmp_gpu_port/07_runoff_options.patch` + `phys/Makefile` | water 5 km byte identical to production; 3/3 on land byte identical; 48 h vs CPU within 1.26x of the chaos floor | in production `7f5b7c88` |
| VIC excluded | `opt_runsrf = 6` stays on the CPU path: the upstream fp32 formula cancels ~1e6-fold, so the 1-ULP CUDA/host `powf` difference becomes a 10–100% runoff difference (README_Build_Run.md §5a) | one step: 33% of the option's effect; 48 h UDROFF 2.27x floor | CPU only |
| STEPWTD | upstream fix: restarted MMF (`opt_runsub = 5`) runs divided by zero (`STEPWTD` set only on cold start) | restart runs complete | committed |
| opt_rad 1, 2 | canopy radiation `opt_rad` 1 and 2 on the GPU (the device branches already existed; only the capability check excluded them); carrier stage 08 | water byte identical; opt_rad 3 byte identical to stage 07; repeats byte identical; one-step GPU-vs-CPU at the opt_rad 3 level; 48 h vs CPU: all atmosphere/flux fields pass, worst soil/groundwater field 1.38x (opt_rad 1) and 1.47x (with MMF) the chaos floor | in production `7f5b7c88` |
| soil/snow options | `opt_tksno` 2–5, `opt_btr` 2–3, `opt_inf` 2, `opt_stc` 2–3, `opt_gla` 2, `opt_rsf` 2–4, `opt_snf` 2–5 on the GPU (the device branches, callees and inputs already existed; only the capability check excluded them); carrier stage 09, binary `d219e42b` | water byte identical to production; defaults byte identical to stage 08; 17/17 repeats byte identical; each value runs on the device at the default's one-step GPU-vs-host level (TSK 251–319 vs 251 ULP); **no 48 h test vs CPU** (see below) | in production `7f5b7c88` |

**Accuracy.** GPU Noah-MP is gated GPU-vs-GPU like every other module (byte identity to the previous GPU build,
repeat identity) and checked against pristine WRF 4.8.0 on CPUs over 48 h. It cannot be bit-identical to host
Noah-MP, because the host and CUDA fp32 math libraries differ by 1-3 ULP and the canopy energy solver amplifies
that (TSK ~250 ULP after one step); see "Noah-MP runoff options on land" below.

**Performance.** Land performance (all-land 5 km test case, dt 30 s, 48 h): 4 x A100 **1.71x** a 128-core CPU node
(0.118 vs 0.202 s mean step; on water 2.57x median). Noah-MP adds ~37 ms/step on 4 A100 for 62,001 land columns.
The production real-case domains are open water, so Noah-MP there is the zero-land path (stages 05-06). Stefan's
WRF 4.7.0som reference uses `opt_run = 5` and `opt_rad = 1`; both run on the GPU (his custom `opt_som` does not
exist in 4.8). Record: `diagnostics/phase20_noahmp_runoff_20260929/RESULTS.md`.

**Future work.**
1. **48 h accuracy test for stage 09.** Stage 09 has passed only the one-step test. Before relying on any stage-09
   value in a science run, do the 48 h test the runoff and opt_rad options passed:
   - run GPU `g48_<opt><val>` on `cases/land5km_wet`, and its 1-ULP chaos floor `p48_<opt><val>` on
     `cases/land5km_wet_pert`;
   - run `infra/verify48.py` against the pristine WRF 4.8.0 CPU reference `verify48/cpu_<opt><val>`
     (17 CPU runs submitted 2026-09-30, `arms/opts_cpu_jobs.txt`);
   - limit `err <= 1.10 x max(base, floor)` (handoff `SESSION_2026-09-30_PHASE20_NOAHMP_HANDOFF.md` section 3 steps 4-5).
2. **A winter test case.** The July case cannot exercise every value: there is no precipitation in the one-step test
   (opt_snf 2-5 inert), no frozen soil (opt_inf 2 changes only RUNSB) and no glacier columns (opt_gla 2 inert). A
   case with snowfall and frozen soil is needed to test those.
3. **The host-only items** in the table above stay on the host by decision. VIC (`opt_runsrf = 6`) would need an
   algebraic rewrite or fp64 for its runoff expression, which is a science change. Urban, glacier and sea-ice
   tiles, MODIS land use, crop, irrigation, wetland and tile drainage would each be a separate port.

## What phase 19 did

Every item byte identical; each A/B'd alone (5 km / 2.5 km mean step), then combined (COMB2).

| step | change | 5 km / 2.5 km | status |
| --- | --- | ---: | --- |
| IPC | `acc_init` before `MPI_Init` (`main/module_wrf_top.F`). Open MPI enables its CUDA-IPC (NVLink) transport only if a CUDA context exists at `MPI_Init`; every halo had been staged through pageable host memory in 32 KB chunks | -21.1% / -20.1% | installed |
| NMHOST | Noah-MP capability scan, 11 per-step tile copies and `ACC_*` zeroing on the device (they migrated 3.7 + 2.2 MB of managed pages per step); carrier stage 06 | -5.5% / -4.3% | installed |
| YSU2 | phase-18 staged YSU plus a rounded `5*ust3`: the old 2-ULP `delta` was one FFMA contraction; oracle 0 ULP on all outputs; carrier `patches/ysu_staged_phase19/` | -3.4% / -7.4% | installed |
| HALO | one fused pack/unpack kernel per exchange (RSL_LITE); MPI skipped for exchanges with no fields | -2.8% / -1.3% | installed |
| RADCP | SW cloud optics per g-point | -0.3% / -0.2% | installed |

Record: `diagnostics/phase19_idle_optimization_II_20260927/RESULTS.md` (plan: `PLAN.md` there).

## What phase 18 did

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

## Noah-MP runoff options on land (carrier stage 07; in production `7f5b7c88`)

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

## Upstream WRF defects found and fixed here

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

## Records by phase

[README_Build_Run.md](README_Build_Run.md) (build, run, verify — read it before running anything),
[UNIVERSAL_PORT_GATE.md](project_docs/reviews/UNIVERSAL_PORT_GATE.md) (what a port must prove),
[BENCHMARKS.md](project_docs/BENCHMARKS.md) (how to measure without fooling yourself),
`phase0/PROJECT_LOG.md` (the whole port history).

| Phase | Record |
| --- | --- |
| 14–15 — host-only BC/tendency routines, UVM fault attribution | `diagnostics/phase14_hotspot_20260917/RESULTS.md`, `diagnostics/phase15_uvm_attrib_20260918/PORT_RESULTS.md` |
| 16 — asynchronous execution | `diagnostics/phase16_async_overlap_20260919/RESULTS.md` |
| 17 — three resolutions, surface-driver port | `diagnostics/phase17_surface_driver_port_20260920/SESSION_2026-09-22_PHASE17.md`, `real_case_{5km,2.5km}_derecho_4a100/VERIFICATION.md` |
| 18 — full optimization | `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md`, `SESSION_2026-09-27_PHASE18B_HANDOFF.md` |
| 19 — idle-time optimization (IPC, NMHOST, YSU2, HALO, RADCP, OVH) | `diagnostics/phase19_idle_optimization_II_20260927/RESULTS.md`, `PLAN.md` |
| 20 — persistent per-call scratch (B10, production `65f32017`) | `diagnostics/phase20_whole_fix_20260929/RESULTS.md`, `SESSION_2026-09-30_PHASE20_HANDOFF.md` |
| 20 — Noah-MP runoff options on land | `diagnostics/phase20_noahmp_runoff_20260929/RESULTS.md` |
| 20 — in-kernel advection face fluxes (ADVF2, source applied, binary not rebuilt) | `patches/advf_inkernel_flux/README.md`, `diagnostics/phase20_whole_fix_20260929/lesson12_lmem/AUDIT.md`, `lesson14_hostsync/CENSUS.md` |

Only markdown records and small result packets under `diagnostics/` are tracked; run trees,
binaries and profiles are not (see `.gitignore`).

---

## 0. Performance status at phase 18b (2026-09-27, historical)

Real case, specified BCs, **4 x A100 (Derecho)**, `radt=5` min, radiation on, adaptive dt (40 s cap
at 5 km). Palindrome A/Bs in one job; record
`diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md` §12-13.

| case | S2 (phase 17) | N16 | **current** | current vs N16 | radiation step, current |
|---|---:|---:|---:|---:|---:|
| 5 km 250x250x60 (A/B 7621399) | 0.29569 | 0.16112 | **0.11719** | **-27.3%** | 0.27699 |
| 2.5 km 500x500x60 (A/B 7621400) | 0.64771 | 0.32711 | **0.23642** | **-27.7%** | 0.88473 |
| 1 km 1000x1000x60 (job 7621401) | 1.757 | 1.0643 | **0.8026** | **-24.6%** | |

The S2 column comes from earlier jobs (7600545, 7602401, 7602402), so S2-to-current is indicative.
The current build is **bit identical to N16** at all three resolutions and over the 7-day 5 km run;
N16 passed the 7-day verification against the CPU reference (ratios 1.004-1.021).

What is in it, beyond N16: HRD (Noah-MP zero-land tiles no longer prefetch every input to the host
each step; accumulator/option loops and surface diagnostics on the device), CDD (ten
`cal_deform_and_div` edge loops on the device), SER (OpenACC sync queue merged into queue 1, then
batched routine-exit drains), RAD13 (LW descriptor-free wrappers, McICA setup and ozone on the
device) and H2 (the 0-ULP clear-sky part of a fused SW solver). The 1 km row needs
`NVCOMPILER_ACC_POOL_THRESHOLD` (README_Build_Run.md §4e).

**Against the CPU, 5 km, same case and window:** pristine WRF 4.8.0, ifort, 128 ranks, mean 0.2143 s.
4 x A100 is **1.83x faster on the mean step** (it was 1.22x at phase-18 HEAD, and the CPU node was
1.38x faster before phase 18).

**Rejected under the 1-ULP rule** (tracks kept for a retry): the fused cloudy-sky SW solver (up to
4,068 ULP in `RTHRATENSW`) and the staged YSU kernel (`delta` 2 ULP; tendencies far more). Both
were bit identical with FMA contraction off and passed 7-day runs, which is why the rule requires
a per-call oracle.

**Production:** `real_case_multires_derecho_build/` is rebuilt from this branch and staged into 8 of
the 9 arms (see its `provenance/SOURCE_REFRESH.txt`); `real_case_1km_derecho_4a100` stays on an
older binary because its 7-day chain was started on it.

### Phases 14-16: the ordinary step, radiation off (2026-09-19)

250x250x60 specified-BC real case, **4 x A100 (Derecho)**, fixed dt=40 s, `radt=5` min.
`s/step` is wall clock per model timestep; "ordinary" excludes the radiation steps.

| stage | commit | ordinary s/step | vs previous |
|---|---|---:|---:|
| phase-13 tree, as phase 14 found it | `0f8242fcc` | 0.46448 | — |
| + phase 14 action 1 (five host-only BC/tendency routines) | `67ca39323` | 0.30571 | **-34.18%** |
| + phase 15 action 2 (three more host-only routines) | `c754b2dc5` | 0.21793 | **-29.64%** |
| + phase 15 action 3 (residual host touches) | `1d5f40627` | 0.17637 | **-19.16%** |
| + phase 16 stage 2a (async dycore, 524 clauses) | `a0ca77806` | 0.16605 | -5.37% |
| + phase 16 stage 2c (async halo **unpack**, 2 clauses) | `a0ca77806` | **0.16269** | **-2.10%** |

Radiation on, same case: 0.23624 -> 0.22646 (stage 2a, -4.14%) -> 0.22241 (stage 2c, -1.61%).

**Against the CPU, same machine, same case:** a 128-rank Derecho CPU node (`--map-by numa`)
runs 0.22734 s/step. Four A100s are **1.397x faster**; two A100s are a **tie** (0.22388,
1.015x). At the start of phase 14 four A100s were 1.362x *slower* than 32 NUMA-mapped ranks.

**Scaling is the open problem.** 1->2 is 1.872x, 2->4 is **1.376x** (unchanged by the async
port), 1->4 is 2.576x = 64.4% efficiency. Phase 16 removed host- and launch-side stalls, which
exist at every GPU count, and changed nothing about how much halo data crosses the wire or when.
MPI idle is now the largest single bucket in the step (0.09540 s/rank/step against 0.07883 s of
GPU kernel time), and with radiation off it decomposes 30.1% rank skew / 69.9% residual.

**Radiation** was down -64.20% incrementally on A100 (3.5934 -> 1.2864 s) from the SW column
port, the LW `routine seq` conversion and the A100 COLMAX retune (8-step cycle mean 1.909x;
`diagnostics/rrtmg_a100_changes_20260919/PROFILE_RESULTS.md`). Phase 18 then cut the radiation
extra per call a further -76.3% (1.1648 -> 0.2761 s at 5 km).

### Standing results that are closed — do not re-open them

- **Phase 18, closed on measurement:** lagged host RRTMG (R-LAG: 60 host cores slow the GPU step
  +28.3%, more than the 16-19% radiation still costs), `-Mstack_arrays` (`CUDA_ERROR_ILLEGAL_ADDRESS`
  under `mem:managed`), `nproc_x = 1` or `nproc_y = 1` at 4 GPUs (+6.8% / +3.4% vs 2x2), CUDA
  Graphs (`advance_w` graph bit identical but -0.13%, inside the noise; needs
  `NVCOMPILER_ACC_USE_GRAPH=1`), MPI transport/binding tuning (intra-node GPU MPI is already
  84 GB/s under the masked binding), and the Noah-MP output map on the device (phase 17 NM/NMC).
- **The LW column->lane mapping loses on both devices.** (Phase 18's g-point decomposition is a
  different design: it adds parallelism over g-points instead of moving columns to lanes.) V100: best mapping variant -14.4% vs
  -16.0% for `routine seq` alone. A100: **+3.81%**, reproducible. A transpose trades per-thread
  locality for cross-lane coalescing, and LW's `cldfmc(igc,lev)` already streams contiguously.
  SW's transport pools had no locality to lose, which is why the same move is SW's single
  largest contributor.
- **RRTMG SW `COLMAX` is a column count near 16k, not a share of the device.** The device-fill
  target (27,648 columns on A100) measured **1.30% worse** than 16384. The win is escaping
  starvation, not approaching residency, and the cap does not need to grow with the domain.
- **RRTMG LW `COLMAX` 1024 is optimal** — confirmed twice, on different cases and mappings.
- **Phase 16 stage 2b (dropping the routine-exit drains) RACES.** NVHPC does **not** serialise
  the OpenACC async queue against the synchronous one. Two runs of the same stage-2b binary
  differed in 57 variables with radiation on. Zero cross-stream overlap in a trace proves
  nothing — only removing the synchronisation tests it. **Fixed in phase 18b (SER):**
  `acc_set_cuda_stream(1, acc_get_cuda_stream(acc_async_sync))` in `wrf_init` puts both queues on
  one stream (a unit test went from 27,964 of 81,920 stale reads to 0), after which the drains are
  skipped only inside explicit batches that end in `!$acc wait(1)`. Measured gain 0.1-1.0%, not the
  ~2.4% the phase-16 price suggested.
- **Phase 16 stage 1 (overlap exchange with interior compute) is +1.5% SLOWER** as built. It is
  correct and bit identical; it just targeted the 6th largest exchange (1.4%) for a 1.5% cost.

**Running the land surface:** `sf_surface_physics=1` needs `isfflx=1`. At `isfflx=2` the
surface layer skips its flux block, `FLHC`/`FLQC` stay zero and the surface energy budget is
degenerate — the scheme runs and does nothing. The LES land/sea mask is the single namelist
scalar `ideal_xland` (1=land, 2=water); a mixed mask is impossible, because `phy_init`
overwrites `XLAND` domain-wide (`module_physics_init.F:1259`).

---

### Historical: phase 10 corrections and the phase 9 residuals

**Phase 10 correction — the Noah-MP in-WRF anchor was measured on a degraded node.**
The 61.71 us/column-step figure, and the 83.71% column-loop share derived from it, came
from job `5649134` on `casper25`. Re-running the identical binary on identical inputs on
three *exclusive* nodes gives **19.6578 us/column-step** (casper29/31/36, agreeing to
0.43%) and a column-loop share of **0.65733**. Consequences, all in
`project_docs/results/PHASE10_TRACK_N_RESULTS.md`:

  - The "2.84x unexplained gap" **does not exist**; the residual is 1.089x against a
    matched-build standalone anchor, i.e. build and source tree explain it.
  - The Amdahl ceiling on the WRF step is **2.918x, not 6.14x**, and the delivered 2.3271x
    already implies 7.54x on the column loop. Remaining headroom is 1.14-1.25x, so the
    4.06x target quoted in earlier phase documents was never reachable.
  - Both Noah-MP acceleration hypotheses were tested and refuted independently: memory
    layout (1.0048x) and solver iteration counts (1.359x against a 2.836x target).

**Any cross-job timing comparison in this repository with `casper25` on one side is
suspect.** Check the node before trusting a ratio: `grep hostname: rsl.out.0000`.
Check co-tenancy too -- Phase 10 excluded a fourth node whose `pbsnodes` snapshots showed
another job sharing it.

**Phase 10 also set `nio_tasks_per_group = 1`** in `run/namelist.input` (quilting on).
Output is bit-identical to the unquilted arm across 78 paired history files. The gain
scales with write *frequency*: -9.95% wall at 11 writes/600 steps, -1.16% at 2 writes.
**Launching now needs one extra MPI rank** (total = compute ranks + I/O tasks); keeping the
old rank count silently converts a compute rank into the I/O server. See
`project_docs/results/PHASE10_TRACK_P_RESULTS.md`.

R8 revision 2 records **overall PASS for the declared fixed single-domain scope**:
G1 **CARRIED BY HASH, not re-executed**; G2 PASS; G3 PASS; G4 PASS.
**Overall PASS does not mean no open items.** The packet carries ten residuals;
R9 was NOT APPLIED when this post-application branch record was drafted.
The packet and report are `diagnostics/rrtmg_residency_merge/r8/rrtmg_residency_result_reference.json`
and `diagnostics/rrtmg_residency_merge/r8/R8_AUDIT.md`, SHA-256 respectively
`81aee23fa2cae98a482025ec3538a231b4f6eafad5109a3dc87e0eef43a078ed` and
`5caf28d90e64c43c0af20060a933574c269120267ddcb8b9a7cc9b458075dbec`.
The original overall/G2/G3 FAILED verdicts remain in the R8 v1 packet.
The revised final acceptance chain is not established by the retained logs:
`audit_acceptance.v2.txt` has no terminal exit, `verify_acceptance.v2.txt` has
exit 1, and `negative_control_output.v2.txt` is absent. The successful old
acceptance chain accompanies overall FAILED. Human admission must resolve this
record discrepancy; the packet's PASS verdict alone does not resolve it.

G2 closed under the disclosed gate amendment committed as `00db44c` plus job
`5856641`: byte-identical link command, identical host executable sections and
device code; SASS differs only in one temporary-path identifier line per arm.
Whole relink binaries and archive packaging are not byte-identical to the pins.
G3 adds `5859459` (`combo_1x2` only), `5859460` (`night`, SW called 20 times per
rank and inert), and `5859444` (combo 400x400x100, 61 steps, traced launches and
nonuniform radiation). This is no Noah or 600-step launch-trace claim and supplies
no new timing samples; the old R7 timings remain untraced.

R5/G3 records whole-model H-vs-G bit-identity for `combo_2x2`, `noah_rrtmg_2x2`
and `null_rad_2x2` at 100x100x100, 20 s. The two radiation fixtures have three
G-only GPU functions (`radiation_driver`, `ozn_time_int`, `ozn_p_int_resident`);
the null control has none (`diagnostics/rrtmg_residency_merge/r5/R5_RESULTS.md`,
sections 1, 2 and 5).

R6 measured sampled device-memory high-water in job `5848760.casper-pbs`:
H 10731 MiB (32.75% of 32768 MiB), G 4971 MiB (15.17%), at 100x100x100, 20 s.
G is lower, opposite to the plan's +161 MiB expectation; this is one run per arm
and whole-card framebuffer occupancy, not an allocation ledger
(`diagnostics/rrtmg_residency_merge/r6/R6_RESULTS.md`, sections 1-2).

R7 job `5848763.casper-pbs` used 400x400x100, 600 steps, four runs per arm per
estimand. Cumulative window-sum changes (steps 4-599) are combo -1.197428% and
noah -1.589886%; both exceed their repeat spans. Both step-median changes are
below the repeat floor: at STEPRA=60 radiation runs on about 9 of the 596
window steps, so that metric does not resolve the cumulative timing effect.
All 16 runs have byte-identical wrfout files across repeats and H/G within each
estimand; combo and noah are separate comparisons. Source:
`diagnostics/rrtmg_residency_merge/r7/results.5848763.casper-pbs.yJbTKd/summary.json`
(`runs[*].score.sum_s`, `estimands.*.step_median`, `matched_400_history_identity`);
the combo window sum is re-derived from the per-run scores.

Ten retained residuals (packet IDs 1, 2, 5-12; detail and future closure in R8):

- 1: G1 numerical evidence is inherited by source hash, not re-executed.
- 2: Stage C's vertical-geometry abort is **accepted and unresolved**, reachable
  unguarded outside the declared fixed single-domain scope. Fatal:
  `phys/module_ra_rrtmg_sw.F:12375`; vertical nesting:
  `share/mediation_integrate.F:678`. Acceptance did not repair the defect.
- 5: R6 magnitude is n=1 per arm, sampled whole-card occupancy without uncertainty;
  all process-accounted peaks are 608 MiB, a blind counter, not equal memory use.
- 6: R7 step medians miss sparse radiation work; the producer omitted the combo
  cumulative aggregate and used a different median window. Reanalysis is separate.
- 7: Merge/carrier and builder admission remain separate; R9 was not applied at
  drafting, and CONFIG_SHA still prevents build admission after tree repinning.
- 8: Earlier timing submission refusal is retained; its approximate duration is
  attributed, with final scheduler accounting unavailable.
- 9: Actual alternating H/G timing order differs from the prescribed balanced
  crossover; drift and order effects remain unbalanced.
- 10: The gate was amended after the failed grading, then committed unchanged;
  gate history and relink packaging differences remain disclosed provenance limits.
- 11: Trace proof is combo/61 steps only; the node guard is a name-pattern check,
  not a known-node inventory. Trace timings are excluded.
- 12: The historical combo job's claimed night scope was false; the corrected
  scope and original harness are retained. Final PBS accounting is not retained.

Historical landmarks: `02d6e63` slab land surface, `ae17b88` RRTMG step 18
(cloud-overlap modes + both McICA RNGs), `fa63eca`/`a099ba8` RRTMG SW/LW driver staging.
The step 6a–6c g-point work was reverted at `88e2a82` — see
`phase0/SESSION_2026-08-05_HANDOFF.md` §29 before re-attempting it.

The phase-13 Casper V100 picture this file used to lead with — 19.75 -> 1.155 s/step on the
same case, with radiation then 55.6% of a 27-step window — is superseded by section 0 above.
It remains the correct account of *that* tree on *that* machine.

---
