# WRF-GPU reference notes

Standing rules and reference material for the OpenACC port. The complete record of what was done, when, why and
what it measured is [project_docs/DEVELOPMENT_HISTORY.md](project_docs/DEVELOPMENT_HISTORY.md). Production state:
[README_Current_States.md](README_Current_States.md); configure, build, run and verify:
[README_Build_Run.md](README_Build_Run.md); overview and GPU sizing: [README.md](README.md).

## Performance of the production binary

Production `806196dd` (2026-10-04) = `b526870f` + Noah-MP carrier stages 10-11 (urban/glacier columns on the GPU; land
driver costs; no device malloc) + `phys/Makefile` + `phys/module_sf_noahlsm.F`. `b526870f`: Cray MPICH 8.1.32, Noah-MP
stages 01-09, ADVF2 advection, 64-bit quilt output, phase 21 dynamics kernel fusion, RAD4 SW solver inputs, LW chunk 4096.

All-ocean case (28N 130W). `806196dd` is byte identical to `b526870f` here (5 km 7-day 43/43, job 7711658), so the
README table holds for both. Timings from the byte-identical tested build faa3ab67, jobs 7689046 (1 node) and 7689047
(2 nodes), 20-min windows, two or three passes each; the same jobs measured the previous production 42fe1a2e at
0.07359 / 0.14914 / 0.40907 / 0.22914 s (5 km / 2.5 km / 1 km 4 A100 / 1 km 8 A100).

Half-land coastal case (29.5N 91.5W, same grids, dates and namelists; `diagnostics/phase22_land_performance_20261003/`).
Phase 22 cut the GPU land penalty from +56..80% to +3.5..5.4% (5 km coastal 7-day byte identical to the tested build,
job 7711659). Timings on the byte-identical tested build d87a3cd0, jobs 7706144-7706147:

| coastal case | before (cdec3cf4) | `806196dd` | GPU vs CPU (WRF 4.8.0 ifort) |
|---|---:|---:|---|
| 5 km, 4 A100 vs 1 CPU node | 0.1127 s | 0.0759 s | 1.90x -> **2.83x** |
| 2.5 km, 4 A100 vs 2 CPU nodes | 0.2381 s | 0.1465 s | 1.84x -> **2.99x** |
| 1 km, 4 A100 vs 8 CPU nodes | 0.6969 s | 0.4003 s | 0.59x -> **1.03x** |
| 1 km, 8 A100 vs 8 CPU nodes | 0.3905 s | 0.2253 s | 1.05x -> **1.82x** |

## Acceptance rule (from 2026-09-27)

A change may differ from the build before it by **at most
1 ULP at first order** — the same inputs through one call, every output the call hands back to
WRF — plus same-binary repeat identity and a 7-day PASS against the CPU reference. "Identical with
FMA contraction off" plus a 7-day PASS is not enough: two such candidates (below) failed the
per-call test by thousands of ULP.

**Before porting anything else, read `project_docs/reviews/UNIVERSAL_PORT_GATE.md`.** The per-call
1-ULP test is measured with a double-call oracle (same inputs, one call, every output the call returns
to WRF).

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

## Standing results that are closed — do not re-open them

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

