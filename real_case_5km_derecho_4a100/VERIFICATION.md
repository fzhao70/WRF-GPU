# 5 km 7-day verification: GPU 4xA100 vs the 128-rank CPU reference

Produced 2026-09-20 by `verify/verify_vs_reference.py`.

| | reference | GPU arm |
|---|---|---|
| path | `/glade/derecho/scratch/srahimi/GPUTesting/5km/em_real` | `real_case_5km_derecho_4a100/runs/7day` |
| code | WRF **V4.7.0**, srahimi's custom `som` tree | WRF **V4.8.0** + OpenACC port, commit `0f8242fcc` |
| build | intel-classic/2023.0.0, cray-mpich | nvhpc 25.9, cuda 12.9, `-gpu=cuda12.9,cc80` |
| hardware | 1 Derecho CPU node, **128 MPI ranks** | 1 Derecho GPU node, **4 A100** + 1 I/O-server rank |
| I/O | `io_form 2`, no quilting, `vario.txt` field list, wrf2d stream on | `io_form 11` (PnetCDF), 1 quilt task, standard field list |
| period | 2020-07-15_00 -> 2020-07-22_00, 169 hourly frames | same |
| dt | 40 s, 15120 steps | 40 s, 15120 steps |

`wrfinput_d01` (md5 `7ad5e58d07ee04a58747b7445a619d46`) and `wrfbdy_d01`
(md5 `a44a1ade815ccb2289a55a45bb440bfd`) are **byte identical** between the two runs.
`XLAND == 2` at every one of the 62001 mass points and `LAKEMASK == 0` everywhere, so the
`sf_lake_physics`, `opt_rad` and `opt_run*` namelist differences are inert — there is no land
or lake point for them to act on. `mp_physics=6`, `ra_lw/sw_physics=4`, `bl_pbl_physics=1`,
`sf_sfclay_physics=1`, `radt=5`, `icloud=1`, `sst_update=1`, `sst_skin=1`, `cldovrlp=2`,
`idcor=0` are the same in both.

This is **not a bit-identity gate** and cannot be one: the two runs are different source
trees, different compilers and different decompositions. The question is whether they behave
like two members of one attractor or like two different models.

## Verdict

Period-pooled, 169 hourly frames (from `verify_5km_summary.txt`):

| var | REF mean | GPU mean | bias | RMSE | RMSE / REF spatial std | corr |
|---|---|---|---|---|---|---|
| T2 (K) | 290.754 | 290.722 | -0.032 | 0.115 | 0.069 | 0.9975 |
| Q2 (g/kg) | 6.0501 | 6.0614 | +0.0113 | 0.327 | 0.115 | 0.9922 |
| CLDFRA (column max) | 0.03018 | 0.03766 | **+0.00747** | 0.196 | **1.240** | **0.328** |
| PSFC (hPa) | 1018.734 | 1018.736 | +0.0029 | 0.0224 | 0.014 | 0.9999 |
| SWDOWN (W m-2) | 378.166 | 377.559 | -0.607 | 26.96 | 0.430 | 0.867 |
| GLW (W m-2) | 266.304 | 266.793 | +0.489 | 16.33 | 0.324 | 0.938 |
| OLR (W m-2) | 330.519 | 330.384 | -0.135 | 3.16 | 0.425 | 0.893 |

SWDOWN and OLR are read from the reference's `wrf2d` stream: its `vario.txt` field list drops
them from `wrfout`.  The two streams are paired by time stamp, not by file.  SWDOWN's period
mean is halved by the night frames; the daytime-only figures are below.

**T2, Q2 and PSFC: PASS.** The error growth is textbook round-off-seeded chaotic divergence
that saturates and then stops growing:

| lead | T2 RMSE (K) | Q2 RMSE (g/kg) | PSFC RMSE (hPa) |
|---|---|---|---|
| 1 h | 0.00051 | 0.00048 | 0.00035 |
| 12 h | 0.0284 | 0.0392 | 0.0048 |
| 24 h | 0.0429 | 0.135 | 0.0079 |
| 48 h | 0.0873 | 0.321 | 0.0183 |
| 96 h | 0.0760 | 0.234 | 0.0158 |
| 168 h | 0.1086 | 0.437 | 0.0219 |

After day 2 the error stops growing and oscillates about a fixed level roughly 7% (T2), 12%
(Q2) and 1.4% (PSFC) of the field's own spatial standard deviation. The domain-mean series
lie on top of each other (correlation 0.9993 / 0.99995 / 0.999997) and the diurnal cycle,
the synoptic pressure swings and the moistening trend are reproduced.

**CLDFRA: one systematic signal, not chaos.** The GPU run is cloudier than the reference on
**every cloudy day of the seven**, never less:

| day | REF | GPU | diff |
|---|---|---|---|
| 2020-07-15 | 0.00000 | 0.00000 | +0.00000 |
| 2020-07-16 | 0.01878 | 0.02481 | +0.00602 |
| 2020-07-17 | 0.03225 | 0.03778 | +0.00553 |
| 2020-07-18 | 0.04176 | 0.05031 | +0.00855 |
| 2020-07-19 | 0.04330 | 0.05375 | +0.01045 |
| 2020-07-20 | 0.03185 | 0.03978 | +0.00792 |
| 2020-07-21 | 0.04350 | 0.05744 | +0.01394 |

+24.8% on the period mean, same sign on 6 of 6 cloudy days. Chaos alone would flip sign.
The point-by-point correlation of 0.33 is expected — trade cumulus at 5 km is an on/off field
and two divergent members cannot place individual cells in the same box — but the *amount*
bias is real. The 7-day-mean difference map (`verify_5km_spatial_CLDFRA.png`, lower right) is
almost entirely positive and sits exactly on the trade-cumulus band at 23-28 N, and the
matching 7-day-mean T2 difference (`verify_5km_spatial_T2.png`, lower right) is a coherent
-0.1 to -0.2 K cool anomaly in the same place, which is the expected shortwave response.

### The radiation confirms the cloud bias independently

If the GPU run really has more cloud, three radiation fields have to move, each in a
prescribed direction. All three do, over days 2-7 (day 1 is cloud-free in both runs):

| field | direction "more cloud" predicts | measured bias | frames with that sign |
|---|---|---|---|
| SWDOWN (daytime only) | **less** reaching the surface | **-1.207 W m-2 (-0.186%)** | 74 / 84 |
| GLW | **more** emitted down to the surface | **+0.572 W m-2 (+0.211%)** | 138 / 144 |
| OLR | **less** escaping to space | **-0.158 W m-2 (-0.047%)** | **144 / 144** |

And the magnitude tracks the cloud bias day by day - the daily SWDOWN deficit grows with the
daily cloud excess, monotonically:

| day | CLDFRA bias | SWDOWN bias (daytime) | GLW bias | OLR bias |
|---|---|---|---|---|
| 2020-07-15 | +0.00000 | -0.010 | +0.001 | +0.001 |
| 2020-07-16 | +0.00602 | -0.345 | +0.450 | -0.120 |
| 2020-07-17 | +0.00553 | -0.634 | +0.389 | -0.092 |
| 2020-07-18 | +0.00855 | -1.216 | +0.605 | -0.162 |
| 2020-07-19 | +0.01045 | -1.735 | +0.686 | -0.212 |
| 2020-07-20 | +0.00792 | -1.434 | +0.384 | -0.148 |
| 2020-07-21 | +0.01394 | **-1.876** | **+0.916** | -0.212 |

OLR carries the sign in **every one of the 144 frames**. A chaotic difference cannot do that.
The 7-day-mean SWDOWN difference map (`verify_5km_spatial_SWDOWN.png`, lower right) is
negative over the whole 23-28 N trade-cumulus band - the same footprint as the excess cloud
and the same footprint as the -0.1 to -0.2 K T2 cool anomaly. The radiative response is
self-consistent with the cloud excess in sign, magnitude, timing and location.

### What was checked about the cloud bias

**The proximate cause is condensate, not humidity.** Medians over 12 six-hourly samples,
2020-07-16 through 2020-07-21:

| field | GPU vs REF |
|---|---|
| QCLOUD (domain mean) | **+47.0%**, positive in 11 of 12 samples |
| QRAIN (domain mean) | **+124.5%** |
| QVAPOR (domain mean) | **-0.009%** |
| CLDFRA (column max, domain mean) | +0.0072 |

Cloud exists only at k = 6-8 and `QICE = QSNOW = QGRAUP` are identically zero everywhere in
both runs, so this is a pure warm-rain problem. It is both area and intensity: at
2020-07-19_00 the fraction of grid points with `QCLD >= 1e-6` goes 0.0660% -> 0.0715%
(+8.3% more cloudy points) while the domain-mean QCLOUD rises 25.6%. The extra cloud is not
numerical dust sitting on cal_cldfra1's `QCLDMIN = 1e-12` threshold - the counts at 1e-12,
1e-9 and 1e-6 are the same to three digits.

**Three candidates eliminated:**

1. `cal_cldfra1` (the `icloud=1` diagnostic) is **character-for-character identical** between
   the two source trees. It is a pure function of (QV, QC, QI, QS, T, P), so the whole CLDFRA
   difference is inherited from those six inputs.
2. **McICA's random number generator is the same in both.** WRF 4.7.0som hardcodes `irng = 0`
   (KISS) at `module_ra_rrtmg_lw.F:12688`; our tree sets `irng = rrtmg_irng` and the run used
   `rrtmg_irng = 0`. Same for the SW generator. `cldovrlp = 2` and `idcor = 0` in both.
3. **The WRF version is not the cause.** Against a pristine WRF 4.8.0 tree
   (`/glade/derecho/scratch/srahimi/wrf480/WRF`, `release_version = 'V4.8.0'`), counting
   substantive lines (comments and blanks excluded):

   | file | 4.7.0som -> pristine 4.8.0 | pristine 4.8.0 -> ours |
   |---|---|---|
   | `phys/physics_mmm/mp_wsm6.F90` | **0** | 203 (67 acc) |
   | `phys/module_mp_wsm6.F` | **0** | 221 (6 acc) |
   | `phys/module_radiation_driver.F` | 4 | 149 (26 acc) |
   | `phys/physics_mmm/bl_ysu.F90` | 2 | 1597 (4 acc) |
   | `phys/physics_mmm/sf_sfclayrev.F90` | 30 | 813 (17 acc) |

   WSM6 - the scheme that makes the condensate - is byte-identical between what the reference
   ran and stock 4.8.0. Every WSM6 difference in the GPU binary is our own OpenACC port.

**What the WSM6 port audit found.** Read line by line against pristine 4.8.0, the port is
faithful in this regime:

- the inlined `slope_rain` in `nislfv_rain_plm` reproduces the real `slope_rain` term for term
  (`1./sqrt(sqrt(pidn0r/(qr*den)))`, `**bvtr`, `pvtr*rslopeb*denfac`, the `qcrmin` and the
  `qr<=0` clamps);
- the `go to 100` -> `do n = 1, iter+1 / exit` rewrite of the terminal-velocity iteration
  executes the same passes in the same order, and `was = wa` still stores the *averaged* `wa`;
- `cycle i_loop` -> `active_column: if (allold > 0)` guards exactly the same statements, and
  `precip(i) = 0` is still set for skipped columns;
- the j-chunking in `module_mp_wsm6.F` is answer-neutral: `mstepmax`, the only cross-column
  quantity in `mp_wsm6_run`, is declared and never used, and every other loop is column-local;
- `nislfv_rain_plm6` (snow + graupel) cannot matter - both species are identically zero here;
- `phys/module_sf_sstskin.F`'s port is provably output-neutral (it deletes `skinmax`/`skinmin`,
  which fed only a commented-out `print`, and interchanges a loop with no cross-point
  dependence).

So the surviving candidates are the rest of our port (YSU 1597 lines, sfclayrev 813,
the radiation driver 149, plus the advection / diffusion / boundary ports), the compiler
(intel-classic vs nvfortran) and the decomposition (8x16 vs 2x2).

### The experiment now running

Job **7552047** (`diagnostics/cldfra_attribution_20260920/run_controls.pbs`) fills the two
missing cells of the 2x2, 60 simulated hours each on 128 ranks:

| arm | source | compiler | hardware |
|---|---|---|---|
| R (have) | WRF 4.7.0som | ifort | CPU, 128 ranks |
| G (have) | 4.8.0 + our port | nvfortran | 4x A100 |
| **C1** | **pristine WRF 4.8.0** | ifort | CPU, 128 ranks |
| **C2** | 4.8.0 + our port | nvfortran | CPU, 128 ranks |

C1 vs R isolates the version change; **C1 vs C2 isolates our port** at fixed hardware and
decomposition; C2 vs G isolates GPU execution of the same source. All 15 relevant
physics and dynamics source files are byte-identical between the C2 binary's tree and the
7-day GPU binary's tree, so C2 is a clean CPU twin of G. 60 h is enough: the domain is
cloud-free until hour ~30 and the cloudy peaks are at hours 36 and 60.

## Runtime

Both logs are instrumented identically (WRF's own `Timing for main` / `Timing for Writing`).

| | reference, 128 CPU ranks | GPU, 4xA100 | ratio |
|---|---|---|---|
| steps | 15120 | 15120 | — |
| mean s / step | **0.24948** | **0.32341** | GPU **1.296x slower** |
| integration total | 3772.2 s | 4889.9 s | 1.296x |
| job wall clock | ~3781 s (1.05 h)¹ | **4917 s (1.37 h)**² | 1.30x |
| wrfout write, 169 frames | 702.9 s (4.16 s/frame) | 166.5 s (0.99 s/frame) | GPU **4.2x faster** |
| + wrf2d stream | 51.0 s | stream off | — |

¹ The reference job left no PBS accounting record (`log.oe` is 0 bytes). The wall is bounded
by file mtimes: `namelist.output` 2026-09-14 12:56:07 -> `rsl.out.0000` 13:59:08 = 3781 s.
That agrees with the 3772.2 s integration total plus ~9 s of init.
² Measured by the chain driver around `mpiexec` and recorded in `chain/history.txt`; it
agrees with 4889.9 s of integration plus ~27 s of init.

In both runs the reported write time is not additive on top of the step timings — wall clock
equals the integration total plus init in each case — so the two columns are directly
comparable.

**One 128-core Derecho CPU node beats 4 A100 by 1.30x on this case.**

### Where the 1.30x lives: it is all RRTMG

`radt = 5` min with `dt = 40` s means RRTMG fires on every 8th step -- 1890 of the 15120.
Splitting the step timings on that index (medians, which reject the I/O outliers that the
reference's serial netCDF writes charge into its main-step timings):

| | CPU ref, 128 ranks | GPU, 4x A100 | ratio |
|---|---|---|---|
| **ordinary step** (13230 steps) | **0.15165 s** | **0.16036 s** | GPU **1.057x slower** |
| radiation step (1889 steps) | 0.63805 s | 1.46476 s | GPU **2.296x slower** |
| the RRTMG call alone (rad - ord) | 0.48640 s | 1.30440 s | GPU **2.682x slower** |
| share of the run | 24.4% | **50.5%** | |

Without radiation the two are at parity. RRTMG **is** GPU-ported in this binary (290 acc
directives in `module_ra_rrtmg_lw.F`, 215 in `module_ra_rrtmg_sw.F`), so this is a ported
kernel losing to 128 CPU ranks by 2.7x, not an unported scheme running on 4 host cores.

Read the means instead of the medians and the picture inverts misleadingly: the CPU's
ordinary-step *mean* is 0.19439 s against the GPU's 0.17477 s, because the CPU run's
`io_form 2` writes land inside its main-step timings while the GPU's quilted PnetCDF writes
do not. That is an I/O artefact, not compute.

### Why that number is not the current port's number

The binary this run used was built from commit `0f8242fcc` (2026-09-16), which is an
**ancestor of every phase-15, -16 and -17 optimization**:

| landed after this build | measured effect on the 4xA100 step |
|---|---|
| phase 15 (`c754b2dc5`, `1d5f40627`) | -43.06% |
| phase 16 async overlap (uncommitted) | -7.46% |
| phase 17 A/B stack S2 (candidate) | -7.26% |

None of those are in the 0.32341 s/step above. Re-timing the 5 km case against a current
binary is the prerequisite for any published CPU-vs-GPU number; the figure here is only
valid as a statement about the phase-13 baseline.

## Files

| file | contents |
|---|---|
| `verify/verify_vs_reference.py` | the script; `--max-times N` for a smoke test, `--replot` to redraw the two time-series figures from the CSV |
| `verify/verify_run.log` | the run that produced everything below |
| `verify_5km_stats.csv` | per-frame stats, 7 variables x 169 frames |
| `verify_5km_summary.txt` | the pooled verdict table |
| `verify_5km_timeseries.png` | domain-mean fields, both runs overlaid, 7 rows (radiation shaded) |
| `verify_5km_error.png` | GPU-minus-reference error growth, 7 rows (radiation shaded) |
| `verify_5km_spatial_T2.png` | REF / GPU / diff maps, final time and 7-day mean |
| `verify_5km_spatial_Q2.png` | same |
| `verify_5km_spatial_CLDFRA.png` | same |
| `verify_5km_spatial_SWDOWN.png` | same (radiation) |
| `verify_5km_spatial_GLW.png` | same (radiation) |
| `verify_5km_spatial_OLR.png` | same (radiation) |
| `verify_5km_spatial_PSFC.png` | same |

Reproduce with:

```
module load conda && conda activate npl
cd real_case_5km_derecho_4a100 && python3 verify/verify_vs_reference.py
```
