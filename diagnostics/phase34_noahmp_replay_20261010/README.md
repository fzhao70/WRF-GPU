# Phase 34: Noah-MP host-replay crash fix (2026-10-10)

Status: INSTALLED as production 6432b880 (2026-10-10; carrier stage 13; record `INSTALL_6432b880.md`).

## Bug
EC-Earth3 6 km 30-day GPU run 7781832 (binary 6f31f38a; the code is unchanged in d2f854ed) died at 2030-08-29_20:43:
glacier melt at i=262 j=512 -> NOAHMP_GPU_HOST_COLUMN code=101 -> NoahmpGpuRun host replay ->
NoahmpGpuResidencyFinalize (`exit data delete(NoahmpIO)`, resident flag false) -> NoahmpWRFmainMod.F90 output map
`present(NoahmpIO) if(inputs_on_device)` with the stale inputs_on_device=.true. -> "PRESENT clause not found".
Same stale flag on the NoahmpDriverMain `.not. handled` path.

## Fix (tracks/FIX, binary 7b3ebae9, build 7788472; recompiled NoahmpWRFmainMod only)
`phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90`, after `call NoahmpDriverMain(NoahmpIO, inputs_on_device)`:
`inputs_on_device = inputs_on_device .and. NoahmpGpuResident(NoahmpIO)`

## Test hook (tracks/INJ_BASE 2d84bfd1 = production + hook; tracks/INJ_FIX c97ec076 = fix + hook; NOT for install)
`NoahmpGpuDriverMod.F90`: env `NOAHMP_FORCE_REPLAY_STEP=n` sets status code 101 on the middle column of every land
tile at step n before the column kernel (kernel skips it; the host replay path runs). Unset = inactive.
Carried as `infra/test_hook_force_replay.patch` (apply on top of stage 13, `-p0`).

## Results
| gate | job | result |
|---|---|---|
| forced replay, step 2, coastal 5 km, production code + hook | 7788493 | FATAL PRESENT noahmpio at NoahmpWRFmainMod.tmp.f90:802 on 4/4 ranks (= the 6 km crash) |
| forced replay, fix + hook, coastal and glacier 5 km | 7788493 | SUCCESS, 3/3 steps; forced repeat bit identical; hook off = production bit identical |
| forced vs unforced footprint (`infra/footprint.py`, `logs/footprint_*.txt`) | 7788493 | frames 0-1 identical; replay step: 43 land fields differ only at the 4 forced columns (max rel 2.7e-5, host vs CUDA libm), every other column bit identical; atmosphere differs within <= 9 cells |
| 5 km 120 s: ocean, coastal, coastal repeat, glacier, Noah LSM vs d2f854ed | 7788494 | 5/5 GATE PASS |
| 1 km 8 A100 quilted, ocean + coastal vs d2f854ed and repeat | 7788495 | 4/4 GATE PASS; ocean mean 0.19956 -> 0.19964 / 0.19933 s |
| 5 km ocean 7-day vs COMB2 | 7788496 | 43/43 byte identical; 0.08621 s/step |
| 5 km coastal 7-day vs 7690828 | 7788497 | 37/37 byte identical; 0.07399 s/step |
