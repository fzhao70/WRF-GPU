# Phase 54: glacier-melted warning keeps the GPU result (2026-10-31)

Status: INSTALLED as production aa14e7e7 (2026-10-31; record `INSTALL_aa14e7e7.md`); branch `phase54_glacier_warning`. Diagnosis: `diagnostics/som9km_slowstep_20261031/README.md`.

## Problem
A melted Noah-MP glacier point (`maxval(SoilIce) < 1e-4`) sets GPU status code 101 (`NOAHMP_WARN_GLACIER_MELTED`, WARNING)
every step. The driver replayed every non-clean status on the host and then detached NoahmpIO from the device, so the
whole Noah-MP tile migrated host<->device each step: WUS 9 km (`real_case_som_4.7.0`), 23 points, ordinary step
0.22 -> 0.55 s from 2013-09-05 to ~2013-11-08. Upstream `WaterMainGlacierMod.F90:146` only prints "GLACIER HAS MELTED".

## Fix (`patches/glacier_warning.diff`, one file: `phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90`)
- `NoahmpGpuStatusReplay` (acc routine seq): non-clean status except (code 101, severity WARNING).
- `NoahmpGpuDriverColumn`: out transfers run unless `NoahmpGpuStatusReplay`; a code-101 column keeps its GPU result.
- `NoahmpGpuRun`: device scan counts replay columns (`nbad`) and code-101 columns (`nmelt`); host replay, host input
  materialisation and `NoahmpGpuResidencyFinalize` only for replay columns; every other status replays as before.
- `NoahmpGpuReportGlacierMelted`: upstream's message once per point and run (upstream repeats it every step).

Track FIX = copy of production build tree 65c142a3 + the diff; build 8029569, wrf.exe `c895b39c` (4 modules recompiled).

## Gates
| gate | job | result |
|---|---|---|
| WUS 9 km 1 h restart 2013-09-20, 65c142a3 vs FIX (same node deg0062) | 8029667 | ordinary step 0.5469 -> 0.2323 s; host replays 1702 -> 0; message lines 1702 -> 23 |
| same, FIX repeat | 8029667 | 303/303 variables bit identical (00 and 01 UTC) |
| same, 65c142a3 vs FIX footprint (`logs/footprint_0920_base_vs_fix.txt`) | 8029667 | 01 UTC: 302/303 variables bit identical; ALBOLD differs at 3 of the 23 points, max rel 3.5e-7 |
| WUS 9 km 1 h restart 2013-08-21 (no melted point), 65c142a3 vs FIX | 8029667 | GATE PASS, 303/303 bit identical; step 0.2243 / 0.2243 s |
| 5 km 10 production-physics arms vs installed 65c142a3 (phase52 gate 8024362) | 8029668 | 10/10 wrfout byte identical |
| 5 km ocean 7-day vs 7900270 | 8029669 | 43/43 byte identical; 0.08167 s/step |
| 5 km coastal 7-day vs 7900271 | 8029670 | 37/37 byte identical; 0.06963 s/step |
