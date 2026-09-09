# night provenance

All paths below are relative to WRFROOT unless stated otherwise. These are source-derived
predictions. Neither new fixture has been run. The human-submitted harness must supply
completion, exact H/G comparisons, and runtime evidence before this coverage is established.

Copied both inputs from `diagnostics/rrtmg_residency_merge/fixtures/combo_2x2/`.
`input_sounding` is byte-identical to that parent; no other runtime assets exist in the
parent fixture directory. The harness stages WRFROOT/run support files by the R5 rule,
then runs the pinned ideal.exe once and shares its input/boundary bytes between arms.
The new PROVENANCE.md is documentation, not a model input.

Three `&time_control` keys change: `start_hour` and `end_hour` 12 -> 0,
and `debug_level` 0 -> 100. The debug change exposes the existing SW dispatch
message at `phys/module_radiation_driver.F:2600`, without changing any binary.
`frame/wrf_debug.F:27-31,40` admits level 100 messages;
`frame/module_wrf_error.F:208-226` sends them to each rank's stderr log.
The harness requires at least 20 such messages per rank.
The date remains 0001-01-01; the window is 00:00:00 through 00:00:20.
`ra_sw_physics=4`, `ra_lw_physics=4`, `radt=0`, WSM6, Noah-MP, the 100x100x100 grid,
and the 2x2 decomposition remain unchanged. SW is selected and scheduled, not disabled.

Mechanism: ideal_case=9 selects LES (`Registry/Registry.EM_COMMON:3462`). The LES
land-map branch (`dyn_em/module_initialize_ideal.F:568-697`) sets CEN_LAT=40 and
CEN_LON=-105 metadata but never assigns XLAT/XLONG. These arrays retain zero from
allocation: `frame/module_domain.F:773` passes setinitval=3;
`inc/allocs_0.F:140,146,165,230` fetches and assigns the initial value;
`frame/wrf_num_bytes_between.c:34-47` supplies 0. The preserved H initializer's
preprocessed inc/allocs_0.f90 independently shows these assignments at 137,139,153,214
under `/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/`.
That generated source is corroboration, not an executable substitute.

Thus the solar geometry uses latitude=longitude=0 everywhere, NOT (40,-105).
A read-only check of the retained R5 combo G final file found XLAT and XLONG each
9801 elements, min=max=0. This is old-fixture evidence only; the new run must recheck it.
The harness rejects any nonzero XLAT/XLONG in either new fixture's output records.

`frame/module_domain.F:2439-2449` sets grid%gmt from the simulation start clock,
so start_hour=0 gives GMT=0. Do not infer this from the history GMT attribute: the
retained R5 noon output has GMT=0 in its metadata although its actual COSZEN is positive.
`phys/module_physics_init.F:2276-2277` gives STEPRA=max(nint(0),1)=1, and
`phys/module_radiation_driver.F:1133-1136` schedules radiation every step.
The RRTMG SW case and call are at `module_radiation_driver.F:2598,2639`, with COSZEN
passed at line 2702. Solar calculation is at 1253-1255 and 3559-3610.

Specifically `calc_coszen` uses
`tloctm = GMT + (mod(XTIME,1440)+equation_of_time)/60 + XLONG/15` and
`hrang = 15*(tloctm-12)*DEGRAD`, `lat = XLAT*DEGRAD`, and
`COSZEN = sin(lat)*sin(declin) + cos(lat)*cos(declin)*cos(hrang)`.
At zero latitude on Jan 1, declination is about -0.40054 radians and the equation of
time about -3.128 minutes. For this entire 20-second interval the hour angle stays
near -180 degrees, so COSZEN is strictly negative, far from a small positive solar
flux. Evaluating the cited formulas with Python double precision predicts COSZEN
-0.9207646071 at 0 s and -0.9207820487 at 20 s. These are analytical predictions,
not WRF measurements or acceptance tolerances. DPD=360/365 comes from
`share/module_model_constants.F:74`. The interval cannot approach a horizon crossing.

At `phys/module_ra_rrtmg_sw.F:12688-12694`, `coszrs <= 0` sets dorrsw=false.
No column increments nbatch (12672,12698), so every chunk has nbatch=0.
The `nbatch > 0` guard (13535) skips mcica_subcol_sw (13560) and rrtmg_sw (13567).
The dark branch writes zero SW flux diagnostics at 12737-12765. SW driver staging
loops, e.g. 12797-12805, lie OUTSIDE that guard and may launch with an empty column
range. Absence of all functions containing "sw" is therefore an invalid requirement.
This is inactivity of solar calculation; LW, residency, and Noah-MP still operate.

Runtime proof in run_g3_coverage.py:

- Every rank must complete, report the expected layout and one tile, and have a
  nonempty, parseable ACC trace with Noah-MP and rrtmg_lw launches.
- G must show radiation_driver, ozn_time_int, ozn_p_int_resident on every rank,
  and those three must be G-only. This rules out vacuous residency inactivity.
- Every rank must log at least 20 `CALL rrtmg_sw` dispatch messages.
- No rank in either arm may launch rrtmg_sw (nor named SW McICA helper kernels).
  rrtmg_sw has unconditional ACC launches once entered (10848 onward), making its
  absence informative with live traces and pinned binaries. The daytime combo_1x2
  requires rrtmg_sw on every rank as a positive control for this trace test.
- ncdump checks every output Time record; both records must show all 9801 coordinate
  values zero and every SWDOWN, SWDNB, SWUPB value exactly zero. Final COSZEN must
  be strictly negative everywhere. Initial COSZEN is allowed to be uncomputed zero.
  Final GLW must be nonzero; its spatial variation is reported. The JSON retains counts/extrema.
- Full function sets and differences are printed and saved, including any empty-work
  rrtmg_swrad launches. The existing debug message provides positive SW dispatch
  evidence; ACC traces establish the absence of the guarded solver with other GPU
  work still live. No added instrumentation or rebuilt executable is used.
- H/G equality of ALL output variables, records, attributes and file bytes is judged
  only by the unchanged project comparator. It detects changes outside SW ownership;
  it does not assert that evolving fields equal their time-zero values.

This addresses the plan R5 inactive-SW requirement and G3's masked-off clause to
the scheme's applicable extent. Night is not a null control for all ABC23: LW and
residency still do work. The existing null_rad_2x2 evidence remains necessary.

Input SHA256 (current copies):

```text
2d876e9ae9813a7f25f8558f94c61bd5503a5c9d2bc6a7e820e6960bd9e50da6  parent/namelist.input
6aed509b22519dcd933e3dc6ad57b60dbd0b7aa7a8b0edf983bb3c808a905b90  parent/input_sounding
366585988549f9c2e22dc3ea7d4c3a9571338bde3e5c558b9d9da58d5eb18aed  night/namelist.input
6aed509b22519dcd933e3dc6ad57b60dbd0b7aa7a8b0edf983bb3c808a905b90  night/input_sounding
```

Source snapshots are recorded in ../../g3_coverage/source_pins.json.

Exact command: `diff -u fixtures/combo_2x2/namelist.input fixtures/night/namelist.input`

```diff
--- fixtures/combo_2x2/namelist.input	2026-09-07 12:29:10.000000000 -0600
+++ fixtures/night/namelist.input	2026-09-08 12:00:07.000000000 -0600
@@ -6,13 +6,13 @@
  start_year                          = 1,
  start_month                         = 1,
  start_day                           = 1,
- start_hour                          = 12,
+ start_hour                          = 0,
  start_minute                        = 0,
  start_second                        = 0,
  end_year                            = 1,
  end_month                           = 1,
  end_day                             = 1,
- end_hour                            = 12,
+ end_hour                            = 0,
  end_minute                          = 0,
  end_second                          = 20,
  interval_seconds                    = 600,
@@ -25,7 +25,7 @@
  io_form_input                       = 2,
  io_form_boundary                    = 2,
  ignore_iofields_warning             = .false.,
- debug_level                         = 0,
+ debug_level                         = 100,
  history_interval_m                  = 0,
  restart_interval_m                  = 60,
 /
```

`diff_exit=1` (expected: the changed keys above).
