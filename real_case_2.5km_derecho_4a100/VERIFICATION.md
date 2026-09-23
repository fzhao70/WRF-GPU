# 2.5 km 7-day verification: GPU 4xA100 vs the 256-rank CPU reference

Produced 2026-09-22 by `verify/verify_vs_reference.py` (jobs 7567087 and, for the condensate
table, 7567092).  Same method as the 5 km arm's `VERIFICATION.md`, so the two resolutions read
side by side.

| | reference | GPU arm |
|---|---|---|
| path | `/glade/derecho/scratch/srahimi/GPUTesting/2.5km/em_real` | `real_case_2.5km_derecho_4a100/runs/7day` |
| code | WRF **V4.7.0**, srahimi's custom `som` tree | WRF **V4.8.0** + OpenACC port, commit `5c32bf1b6` |
| binary | `wrf.exe` md5 `c0b4adb7…` (ifort, `mpif90 -f90=ifort`) | `wrf.exe` md5 `bfc4e65e…` (nvhpc 25.9, `-gpu=cuda12.9,cc80,mem:managed`) |
| hardware | **2 Derecho CPU nodes**, 256 MPI ranks, 16x16 (dec1807, dec1815) | **1 Derecho GPU node**, 4 A100, 4 ranks 2x2 (deg0064) |
| I/O | `io_form 2`, no quilting, `vario.txt` field list, wrf2d stream on | `io_form 11` (PnetCDF), no quilting, standard field list |
| period | 2020-07-15_00 -> 2020-07-22_00, 169 hourly frames | same |
| dt | **20 s fixed, 30240 steps** | **20 s fixed, 30240 steps** |

The adaptive stepper is on in both namelists (`use_adaptive_time_step = .true.`,
`starting_time_step = 180`, `target_cfl = 1.2`) and **both runs settled on dt = 20.00 s for
every one of their 30240 steps** — checked, not assumed: the `dt=` field of every
`Timing for main` line in both `rsl.out.0000` takes exactly one value.

The GPU arm does not merely match the reference's initial and boundary conditions, it
**symlinks the reference's own files**: `runs/7day/wrfinput_d01 -> …/srahimi/GPUTesting/2.5km/
em_real/wrfinput_d01` (md5 `4532106e800c67a9c3c0f9f25890e0c9`) and likewise `wrfbdy_d01`
(md5 `3479601117b5ece793b1b9e8e6b33b6a`) and `wrflowinp_d01`.  `XLAND == 2` at every one of the
249001 mass points and `LANDMASK = LAKEMASK = SEAICE = 0` everywhere, so the `sf_lake_physics`,
`opt_rad` and `opt_run*` namelist differences are inert — there is no land, lake or ice point
for them to act on.  `mp_physics=6`, `ra_lw/sw_physics=4`, `bl_pbl_physics=1`,
`sf_sfclay_physics=1`, `sf_surface_physics=4`, `radt=5`, `icloud=1`, `sst_update=1`,
`sst_skin=1`, `cldovrlp=2`, `idcor=0` are the same in both, and so is the McICA generator
(the reference hardcodes `irng = 0`, KISS, at `module_ra_rrtmg_lw.F:12688`; our tree sets
`irng = rrtmg_irng` and the run's `namelist.output` records `RRTMG_IRNG = 0`).

This is **not a bit-identity gate** and cannot be one: different source trees, different
compilers, different decompositions.  The question is whether the two runs behave like two
members of one attractor or like two different models.

## Verdict

Period-pooled, 169 hourly frames (from `verify_2.5km_summary.txt`):

| var | REF mean | GPU mean | bias | RMSE | RMSE / REF spatial std | corr |
|---|---|---|---|---|---|---|
| T2 (K) | 290.640 | 290.620 | -0.021 | 0.106 | 0.076 | 0.9970 |
| Q2 (g/kg) | 6.5132 | 6.5235 | +0.0103 | 0.406 | 0.167 | 0.9851 |
| CLDFRA (column max) | 0.02772 | 0.03217 | **+0.00445** | 0.201 | **1.385** | **0.166** |
| PSFC (hPa) | 1018.771 | 1018.774 | +0.0021 | 0.0221 | 0.015 | 0.9999 |
| SWDOWN (W m-2) | 375.461 | 375.137 | -0.324 | 26.96 | 0.461 | 0.843 |
| GLW (W m-2) | 273.889 | 274.179 | +0.290 | 16.67 | 0.382 | 0.917 |
| OLR (W m-2) | 329.952 | 329.873 | -0.079 | 3.44 | 0.520 | 0.844 |

SWDOWN and OLR are read from the reference's `wrf2d` stream: its `vario.txt` field list drops
them from `wrfout` (verified with `ncdump -h` on both streams).  The two streams are paired by
time stamp, not by file.  SWDOWN's period mean is halved by the night frames; daytime only
(98 frames), REF 647.448, GPU 646.889, bias **-0.560 W m-2 (-0.09%)**.

**T2, Q2 and PSFC: PASS.**  Round-off-seeded chaotic divergence that saturates and then stops
growing:

| lead | T2 RMSE (K) | Q2 RMSE (g/kg) | PSFC RMSE (hPa) |
|---|---|---|---|
| 1 h | 0.00049 | 0.00021 | 0.00035 |
| 6 h | 0.0338 | 0.0728 | 0.0065 |
| 12 h | 0.0865 | 0.2333 | 0.0146 |
| 24 h | 0.0845 | 0.5052 | 0.0185 |
| 48 h | 0.0838 | 0.4778 | 0.0201 |
| 96 h | 0.0732 | 0.3229 | 0.0181 |
| 144 h | 0.0950 | 0.4987 | 0.0225 |
| 168 h | 0.0972 | 0.4685 | 0.0209 |

After day 1 the error stops growing and oscillates about a fixed level — 7.6% (T2), 16.7%
(Q2) and 1.5% (PSFC) of the field's own spatial standard deviation.  The domain-mean series
lie on top of each other (correlations 0.997 / 0.985 / 0.9999) and the diurnal cycle, the
synoptic pressure swings and the moistening trend are reproduced
(`verify_2.5km_timeseries.png`).  Saturation is reached **faster than at 5 km** — by hour 12
rather than hour 48 — which is what halving the grid spacing should do to the error-growth
time scale.

## CLDFRA: one systematic signal, not chaos

The GPU run is cloudier than the reference on **every cloudy day of the seven**, never less:

| day | REF | GPU | diff |
|---|---|---|---|
| 2020-07-15 | 0.00001 | 0.00001 | +0.00000 |
| 2020-07-16 | 0.01032 | 0.01193 | +0.00162 |
| 2020-07-17 | 0.02234 | 0.02502 | +0.00269 |
| 2020-07-18 | 0.04134 | 0.04639 | +0.00505 |
| 2020-07-19 | 0.04635 | 0.05310 | +0.00674 |
| 2020-07-20 | 0.03420 | 0.04022 | +0.00602 |
| 2020-07-21 | 0.03963 | 0.04866 | +0.00903 |

**+16.0% of the reference mean over the 144 frames past hour 24, with the sign positive in
144 of 144 frames.**  Chaos alone would flip sign.  The point-by-point correlation of 0.17 is
expected — trade cumulus at 2.5 km is an on/off field and two divergent members cannot place
individual cells in the same box — but the *amount* bias is real.  The 7-day-mean difference
map (`verify_2.5km_spatial_CLDFRA.png`, lower right) is almost entirely positive and sits on
the trade-cumulus band at 23-28 N / 136-124 W, and the matching 7-day-mean T2 difference
(`verify_2.5km_spatial_T2.png`, lower right) is a coherent -0.05 to -0.10 K cool anomaly with
the same footprint, which is the expected shortwave response.

This is the **same sign and the same mechanism as the 5 km arm**, at about two-thirds the
magnitude (5 km carried +24.8%).

### The radiation confirms the cloud bias independently

If the GPU run really has more cloud, three radiation fields have to move, each in a prescribed
direction.  All three do, over the 144 frames past hour 24 (day 1 is essentially cloud-free in
both runs):

| field | direction "more cloud" predicts | measured bias | frames with that sign |
|---|---|---|---|
| SWDOWN (daytime only) | **less** reaching the surface | **-0.653 W m-2 (-0.101%)** | 75 / 84 |
| GLW | **more** emitted down to the surface | **+0.340 W m-2 (+0.122%)** | 139 / 144 |
| OLR | **less** escaping to space | **-0.093 W m-2 (-0.028%)** | **144 / 144** |
| T2 | **cooler** at the surface | **-0.0242 K** | **143 / 144** |

And the magnitude tracks the cloud bias day by day, monotonically:

| day | CLDFRA bias | SWDOWN bias (daytime) | GLW bias | OLR bias | T2 bias |
|---|---|---|---|---|---|
| 2020-07-15 | +0.00000 | -0.012 | +0.002 | +0.001 | +0.000 |
| 2020-07-16 | +0.00162 | -0.099 | +0.115 | -0.038 | -0.010 |
| 2020-07-17 | +0.00269 | -0.319 | +0.189 | -0.050 | -0.016 |
| 2020-07-18 | +0.00505 | -0.645 | +0.354 | -0.083 | -0.018 |
| 2020-07-19 | +0.00674 | -0.969 | +0.450 | -0.125 | -0.029 |
| 2020-07-20 | +0.00602 | -0.762 | +0.346 | -0.112 | -0.037 |
| 2020-07-21 | +0.00903 | **-1.049** | **+0.576** | -0.147 | -0.036 |

OLR carries the sign in **every one of the 144 frames** and T2 in 143 of 144.  A chaotic
difference cannot do that.  The radiative response is self-consistent with the cloud excess in
sign, magnitude, timing and location.

### The proximate cause is condensate, not humidity

Domain-mean mixing ratios, 14 six-hourly samples through the run (`verify/condensate.py`,
output in `verify/condensate.log`):

| field | GPU vs REF, median over samples | samples with that sign |
|---|---|---|
| QCLOUD | **+27.7%** | 13 / 13 |
| QRAIN | **+65.6%** | 12 / 12 |
| QVAPOR | **+0.045%** | 11 / 14 |
| QICE, QSNOW | identically zero in both, every sample | — |

`QGRAUP` is denormal noise (~1e-44, i.e. below single-precision minimum normal) and carries no
information.  So this is a **pure warm-rain problem**, exactly as at 5 km.  It is both area and
intensity: the fraction of grid points carrying `QCLOUD >= 1e-6` is higher in the GPU run at
every cloudy sample, by +6.5% to +17.7%.

### What was already established at 5 km and carries over unchanged

Both resolutions run the same two binaries, so the 5 km attribution work applies verbatim:

1. `cal_cldfra1` (the `icloud=1` diagnostic) is **byte identical** between the two source trees
   — re-checked here, both extract to md5 `4798b45c2ca5592e28f3842ea71745c4`.  It is a pure
   function of (QV, QC, QI, QS, T, P), so the whole CLDFRA difference is inherited from those
   inputs.
2. **McICA's random number generator is the same in both** (`irng = 0`, KISS; `cldovrlp = 2`,
   `idcor = 0` in both), re-checked above.
3. **The WRF version is not the cause.**  `phys/physics_mmm/mp_wsm6.F90` and
   `phys/module_mp_wsm6.F` are character-identical between WRF 4.7.0som and pristine WRF 4.8.0;
   every WSM6 difference in the GPU binary is our own OpenACC port.
4. **Our ported WSM6 is bit identical to pristine WSM6 on the host** — see
   `diagnostics/cldfra_attribution_20260920/WSM6_VERDICT.md`, which drives both copies with
   62001 real columns and gets zero differing values in 3,658,059 comparisons.  On the device
   0.07% of values move by a few float32 ULP, which is FMA contraction.

The open question is therefore the same one the 5 km arm left open — whether that per-call
device round-off is *unbiased* — and it is being pursued in
`diagnostics/cldfra_attribution_20260920/`, not here.  What this arm adds is that the bias
**survives a halving of the grid spacing with the same sign and a self-consistent radiative
response**, which is what one would expect of a systematic term and not of a chance alignment.

## Runtime

Both logs are instrumented identically (WRF's own `Timing for main` / `Timing for Writing`).
Note the hardware is **not** matched here: the reference used two CPU nodes, the GPU arm one
GPU node.

| | reference, 256 ranks / **2 CPU nodes** | GPU, 4xA100 / **1 node** | ratio |
|---|---|---|---|
| steps | 30240 | 30240 | — |
| mean s / step | **0.51429** | **0.74141** | GPU **1.442x slower** |
| integration total | 15552.2 s | 22420.4 s | 1.442x |
| job wall clock | ~15580 s (4.33 h)¹ | **22467 s (6.24 h)**² | 1.442x |
| wrfout write, 169 frames | 15.16 s/frame | **3.52 s/frame** | GPU **4.3x faster** |
| + wrf2d stream | 0.65 s/frame | stream off | — |

¹ The reference job left no PBS accounting record (`log.oe` is 0 bytes).  The wall is bounded
by file mtimes: `namelist.output` 2026-09-19 17:41:41 -> `rsl.out.0000` 22:01:21 = 15580 s,
which agrees with the 15552.2 s integration total plus ~28 s of init.
² Measured by the chain driver around `mpiexec` and recorded in `chain/history.txt`; it agrees
with 22420.4 s of integration plus ~47 s of init.

In both runs the reported write time is **not** additive on top of the step timings — the
history write lands inside the step it is issued from (every 180th step here, which is also a
radiation step: the reference's median radiation-plus-write step is 17.081 s against 1.353 s
for a radiation step with no write, and the difference 15.73 s is the 15.16 + 0.65 s of
reported write; the GPU's are 9.139 s and 5.566 s, difference 3.57 s against 3.52 s reported).
Wall clock equals the integration total plus init in each case, so the two columns are directly
comparable.

### Where the time goes: it is all RRTMG

`radt = 5` min with `dt = 20` s means RRTMG fires on every 15th step — 2016 of the 30240 — and
the hourly history write falls on every 180th, which is a subset of those.  Charging the
ordinary-step median to every step, the mean excess on a radiation step that carries no write
to RRTMG, and the excess on a write step to I/O:

| | CPU ref, 256 ranks / 2 nodes | GPU, 4x A100 / 1 node | ratio |
|---|---|---|---|
| **everything except radiation and I/O** | **11355.1 s** (73.0%) | **12608.9 s** (56.2%) | GPU **1.110x slower** |
| RRTMG, 2016 calls | 1481.1 s (9.5%), 0.735 s/call | 9122.7 s (40.7%), 4.525 s/call | GPU **6.16x slower** |
| history write, 169 frames | 2727.9 s (17.5%) | 698.4 s (3.1%) | GPU **3.9x faster** |
| total | 15552.2 s | 22420.4 s | 1.442x |

(The three parts reconstruct the measured total to within 12 s on both sides.)

**One GPU node's dycore-plus-non-radiation-physics is within 11% of two CPU nodes'.  The
entire deficit is RRTMG.**  (Restating that as "1.8x one CPU node" requires assuming the CPU
reference scales linearly from 1 to 2 nodes on this case, which was not measured — there is no
1-node 2.5 km reference run.  The 11% figure assumes nothing.)  Hold RRTMG at the CPU's cost and
the GPU node finishes the 7 days in ~14.8 ks against the two CPU nodes' 15.6 ks.  RRTMG *is*
GPU-ported in this binary, so this is a ported kernel losing to 256 CPU ranks by 6.2x, not an
unported scheme running on 4 host cores.

Splitting the radiation steps by day and night (the two clusters are cleanly separated —
GPU 5.577 s and 4.001 s, reference 1.358 s and 0.718 s) shows where the 6.16x comes from: the
**daytime** RRTMG call (LW + SW) is 5.160 s against 0.982 s, a 5.25x deficit, while the
**night-time** call (LW only) is 3.584 s against 0.343 s, a **10.5x** deficit.  The longwave
scheme is the worse of the two on the GPU.

### How this scales against the 5 km arm

Both arms ran the same GPU binary (`bfc4e65e…`) and the same reference binary
(`c0b4adb7…`), so the two resolutions are directly comparable.

| | 5 km (249x249x59) | 2.5 km (499x499x59) |
|---|---|---|
| GPU nodes / reference nodes | 1 / 1 | 1 / **2** |
| GPU vs reference, total | 1.296x slower | 1.442x slower |
| GPU vs reference, non-radiation | 1.057x slower | 1.110x slower |
| GPU vs reference, RRTMG | 3.16x slower | 6.16x slower |
| GPU non-radiation cost per column-step | 2586 ns | **1675 ns (-35%)** |
| GPU RRTMG cost per column per call | 18.55 us | **18.16 us (flat)** |
| CPU non-radiation cost per core-column-step | 313 ns | 386 ns (+23%) |
| CPU RRTMG cost per core-column per call | 751 us | 756 us (flat) |

Read the ratios and the GPU looks worse at 2.5 km; read the per-column costs and the opposite
is true.  The reference doubled its core count between the two arms while the GPU arm did not,
so the ratio columns are measuring that, not the port.  At fixed hardware:

- the GPU's **non-radiation** cost per column-step **falls 35%** going from 5 km to 2.5 km —
  the larger domain fills the A100s better, exactly the direction the port wants;
- the GPU's **RRTMG** cost per column per call is **flat to 2%**, so radiation neither gains
  nor loses from the larger domain;
- the CPU reference gets 23% *less* efficient per core on the non-radiation work, which is the
  usual strong-scaling cost of going 128 -> 256 ranks.

So the port's weak scaling is healthy and RRTMG is the single thing standing between this GPU
node and a 2-CPU-node result.

### Provenance correction for the 5 km document

`real_case_5km_derecho_4a100/VERIFICATION.md` closes with a section claiming its 0.32341 s/step
figure came from a binary built at commit `0f8242fcc`, an ancestor of phases 15-17.  **That is
wrong.**  The 5 km 7-day run's own `runs/7day/wrf.exe` is md5 `bfc4e65e7ce8d995479bcc1c100c9bbb`
— byte identical to the binary this 2.5 km run used — staged 2026-09-20 16:55 and run to
completion at 18:17, and `real_case_multires_derecho_build/provenance/SOURCE_REFRESH.txt`
records that tree as refreshed from `0f8242fcc` to HEAD `5c32bf1b6`.  Spot-checking five of the
14 refreshed files (`dyn_em/module_em.F`, `phys/module_ra_rrtmg_{lw,sw}.F`, `share/module_bc.F`,
`dyn_em/module_advect_em.F`) against `git show 5c32bf1b6:` confirms the built tree matches HEAD
and not `0f8242fcc`.  `5c32bf1b6` contains phase 14 (`67ca39323`), phase 15 (`c754b2dc5`,
`1d5f40627`), phase 16 async (`a0ca77806`) and the RRTMG LW `routine seq` and SW COLMAX work.
It does **not** contain the phase-17 A/B candidate stack, which is still uncommitted.

So the 5 km "one CPU node beats 4 A100 by 1.30x" is the *current* port's number, not a stale
phase-13 baseline, and the same applies to everything above.

## Files

| file | contents |
|---|---|
| `verify/verify_vs_reference.py` | the comparison script; `--max-times N` for a smoke test, `--replot` to redraw the two time-series figures from the CSV |
| `verify/verify.pbs` | the batch job that runs it (develop queue; the GPU wrfout files are 4.9 GB each and this does not belong on a login node) |
| `verify/verify_run.log` | the run that produced everything below |
| `verify/tables.py` | derives the error-growth, per-day and sign-count tables above from the CSV |
| `verify/condensate.py`, `verify/condensate.pbs`, `verify/condensate.log` | the QCLOUD / QRAIN / QVAPOR attribution |
| `verify_2.5km_stats.csv` | per-frame stats, 7 variables x 169 frames |
| `verify_2.5km_summary.txt` | the pooled verdict table |
| `verify_2.5km_timeseries.png` | domain-mean fields, both runs overlaid, 7 rows (radiation shaded) |
| `verify_2.5km_error.png` | GPU-minus-reference error growth, 7 rows (radiation shaded) |
| `verify_2.5km_spatial_<VAR>.png` | REF / GPU / diff maps, final time and 7-day mean, for each of the 7 variables |

Reproduce with:

```
cd real_case_2.5km_derecho_4a100 && qsub verify/verify.pbs && qsub verify/condensate.pbs
```
