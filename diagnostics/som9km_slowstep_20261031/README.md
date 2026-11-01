# real_case_som_4.7.0 slow segments (2013-09-05 to 2013-11-08): diagnosis, 2026-10-31

Production chain (wrf.exe f01e2f83, 1 node 4 A100): ordinary step 0.22 s in Aug, 0.51-0.59 s from
2013-09-05 18:24 to about 2013-11-08, then 0.24-0.27 s.  Onset and end happen mid-segment on one node
(deg0072 fast->slow at 2013-09-05 18:24; deg0079 slow->fast at 2013-11-04 04Z).

## 1 h restart runs (`run_restart_1h.pbs`, isolated from the chain; restarts symlinked read-only)

| Job / node | Restart | Variant | Ordinary step (s) | NOAHMP_GPU_HOST_COLUMN lines |
|---|---|---|---|---|
| 8029141 deg0002 | 2013-08-21 | plain | 0.2249 | 0 |
| 8029141 deg0002 | 2013-09-20 | plain | 0.5485 | 1702 |
| 8029141 deg0002 | 2013-08-21 | NVCOMPILER_ACC_TIME | 0.2700 | 0 |
| 8029141 deg0002 | 2013-09-20 | NVCOMPILER_ACC_TIME | 0.6023 | 1702 |
| 8029142 deg0031 | 2013-09-20 | plain | 0.5495 | 1702 |
| 8029142 deg0031 | 2013-08-21 | plain | 0.2245 | 0 |
| 8029142 deg0031 | 2013-09-20 | nsys | 0.6489 | 1702 |

Not node related: both nodes reproduce both regimes to 0.1%.

## Cause

All 1702 events are on rank 3, `code=101 severity=1 stage=4` = `NOAHMP_WARN_GLACIER_MELTED`
(`phys/noahmp/src/GpuWaterMainGlacierMod.F90:162`, `maxval(SoilIce) < 1e-4`), the same 23 glacier
columns (IVGTYP 24) every Noah-MP call (23 x 74 calls).  Columns: 21 in coastal BC / SE Alaska
(51-59 N), 2 at 40.9 N 113.4 W (Utah salt flats classified as ice).  Upstream (`WaterMainGlacierMod.F90:146`)
only prints "GLACIER HAS MELTED"; the GPU driver replays every non-clean status, warnings included, on the
host (`NoahmpGpuDriverMod.F90:2332`), and a replay detaches NoahmpIO from the device
(`NoahmpGpuResidencyFinalize`, line 2190), so the whole Noah-MP tile migrates host<->device every step.
