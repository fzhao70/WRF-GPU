# HYDNMP: Noah-MP GPU path under WRF_HYDRO (phase 49 stage H1, carrier stage 15) — 2026-10-20

Tree: `tracks/PORT/tree/WRFV4.8.0` (base = phase 44 COMBINED2). Patch: `notes/HYDNMP.patch` (diff -u vs COMBINED2).
phys/noahmp is a submodule carried as `patches/noahmp_gpu_port/`; this patch is the source of the future
`15_wrf_hydro_maps.patch`. All new code is inside `#ifdef WRF_HYDRO` / `#ifndef WRF_HYDRO` (see byte-identity check).

## Files changed (all `phys/noahmp/drivers/wrf/`)
| File | Change |
|---|---|
| `GpuWaterVarInTransferMod.F90` | `#ifdef WRF_HYDRO`: `WaterTableHydro <- NoahmpIO%ZWATBLE2D(I,J)`, `WaterHeadSfc <- NoahmpIO%sfcheadrt(I,J)`, same statements/position as host `WaterVarInTransferMod.F90:84-87` (after the RechargeGw lines, before SNICAR). |
| `GpuWaterVarOutTransferMod.F90` | `#ifdef WRF_HYDRO`: `infxsrt=max(RunoffSurface,0.0)`, `soldrain=max(RunoffSubsurface,0.0)`, `qtiledrain=max(TileDrain,0.0)` at the end of the routine (after the glacier `*MainTimeStep` rescale), as host `WaterVarOutTransferMod.F90:173-177`. |
| `NoahmpWRFmainMod.F90` | The host loop `sfcheadrt/INFXSRT/soldrain/qtiledrain/ZWATBLE2D -> NoahmpIO%` (was :816-824) is now `!$acc parallel loop collapse(2) gang vector present(NoahmpIO) if(inputs_on_device)` with explicit tile-section `copyin(...)` (pattern of the first input-map loop). Same statements, same order; runs on the host when the IO is not resident. Output map (:960-966, already inside the device output loop) unchanged: it covers all five. |
| `NoahmpGpuDriverMod.F90` | `NoahmpGpuCapable`: under `WRF_HYDRO` the `compiled_wrf_hydro=.true.` assignment is removed and both refusals (`control: wrf_hydro`, `envelope: wrf.compiled_wrf_hydro`) are compiled out (`#ifndef WRF_HYDRO`). Every other control/envelope condition unchanged (USGS, IOPT_TDRN=0, urban, etc.). Residency set (all `#ifdef WRF_HYDRO`): `enter data copyin` of infxsrt/qtiledrain/sfcheadrt/soldrain/zwatble2d; finalize discard branch `exit data delete` (5); finalize normal branch `copyout` infxsrt/qtiledrain/soldrain + `delete` sfcheadrt/zwatble2d; `NoahmpGpuInputSectionToHost` `update host` (5, tile sections); `NoahmpGpuUpdateWRFInputs` host-input route `update device` (5); `NoahmpGpuUpdateRequiredOutputs` `update self` (5); `NoahmpGpuIOAllocated` checks the 5 allocations. |

Not changed: the residency identity table (`identity(7,201)`) — extending it would change non-hydro text; the 5 hydro
arrays are allocated in the same `NoahmpIOVarInitDefault` call as the 201 tracked members, so a reallocation is still
detected through those. No SoA/type change needed: `water_soa%state%WaterTableHydro/WaterHeadSfc` and
`water_soa%flux%TileDrain` already exist (`GpuWaterSoaVarType.F90:44,115,121`).

## WRF_HYDRO consistency audit of the GPU sources vs host (`phys/noahmp/src`, `drivers/wrf`)
Same statements, same order, same position in every pair:
- `GpuWaterMainMod.F90:177-179` = `WaterMainMod.F90:165-167` (`SoilSfcInflow += WaterHeadSfc/MainTimeStep*0.001`).
- `GpuWaterMainGlacierMod.F90:123-125` = `WaterMainGlacierMod.F90:110-112`.
- `GpuBalanceErrorCheckMod.F90:151-158` / `GpuBalanceErrorCheckGlacierMod.F90:94-101`: `#ifndef WRF_HYDRO` around the
  water-balance error = host `BalanceErrorCheckMod.F90:137` / `BalanceErrorCheckGlacierMod.F90:78` (host write+stop,
  GPU status-set+return; both skipped under WRF_HYDRO).
- `GpuTileDrainageHooghoudtMod.F90:100-107` = `TileDrainageHooghoudtMod.F90:96-103` (outside the envelope: IOPT_TDRN=0).
- `GpuIOVarInitMod.F90:557-562,1040-1045` = `NoahmpIOVarInitMod.F90:560-565,1046-1051` (allocate + zero the 5 arrays).
- `GpuWaterVarInitMod.F90:74,82` set WaterTableHydro/WaterHeadSfc = undefined_real; `WaterVarInTransfer` now overwrites
  both every call (`NoahmpGpuDriverColumn`: WaterVarInitDefault then WaterVarInTransfer), so the
  "WaterHeadSfc undefined" trap of PLAN stage 1 is closed. `TileDrain` is zeroed in GpuWaterMainMod:113 (as host :104).
No other `WRF_HYDRO` in GPU Noah-MP sources. No uninitialised locals added; no transcendentals added (`max` only).

## Compile check (wrapper `cc_HYDNMP/cc_f90.sh` = recipe of build 7810565 compile.log for noahmp/*.F90, no `-w`,
`-module <cc> -I<cc>` first; `EXTRA_DEFS=-DWRF_HYDRO`). Hydro compiles first build `NoahmpIOVarType` with -DWRF_HYDRO.
| File | base non-hydro | new non-hydro | base hydro | new hydro |
|---|---|---|---|---|
| GpuWaterVarInTransferMod | rc0 W0 S0 ic0 | rc0 W0 S0 ic0 | rc0 W0 S0 ic0 | rc0 W0 S0 ic0 |
| GpuWaterVarOutTransferMod | rc0 W0 S0 ic0 | rc0 W0 S0 ic0 | rc0 W0 S0 ic0 | rc0 W0 S0 ic0 |
| NoahmpGpuDriverMod | rc0 W0 S0 ic4 | rc0 W0 S0 ic4 | rc0 W0 S0 ic4 | rc0 W0 S0 ic4 |
| NoahmpWRFmainMod | rc0 W0 S0 ic41 | rc0 W0 S0 ic41 | rc0 W0 S0 ic41 | rc0 W0 S0 ic41 |
(ic = "Generating implicit copy" lines; all pre-existing.) New hydro kernel Minfo: `Generating present(noahmpio)`,
`copyin(qtiledrain(its:ite,jts:jte),sfcheadrt(..),infxsrt(..),zwatble2d(..),soldrain(..))`, gang vector(128) collapse(2).

Byte identity of the non-hydro build: the preprocessed `*.tmp.f90` of all 4 changed files is byte-identical to the
base (`cmp`, cc_HYDNMP/base vs cc_HYDNMP/new). Objects differ only by the embedded source-path length
(NoahmpWRFmainMod disassembly md5 identical; NoahmpGpuDriverMod differs in 4 `mov $0x8a/$0x89` path-length immediates).

Scanner: `scan_byref.py --loose` on the 4 files: 0 candidates (`cc_HYDNMP/scan_byref.tsv`).

## Run-time checks needed (hydro binary, USGS synthetic Fulldom T1/T1w, opt_tdrn=0)
1. GPU path really taken under WRF_HYDRO: no `NOAHMP_GPU_HOST_TILE`/host-tile messages; Noah-MP kernels in nsys.
2. G-oracle: first call, GPU vs `NOAHMP_GPU_FORCE_HOST=1` on identical inputs: SFCHEADRT use (SoilSfcInflow), INFXSRT,
   SOLDRAIN, QTILEDRAIN(=0), SMOIS/SH2O, SFCRUNOFF/UDRUNOFF differ only within the Noah-MP device-libm envelope.
3. Nonzero SFCHEADRT case (hydro overland on) so WaterHeadSfc is exercised; WaterTableHydro is read only with tile
   drainage (outside the envelope) — not exercised.
4. Repeat identity (2 runs, same binary).
5. G-prod: non-hydro rebuild of this tree -> wrfout byte identical to production on the short ocean/coast arms.
6. Restart of the hydro run (INFXSRT/SOLDRAIN/SFCHEADRT are restart fields): continuity across restart.
