# Scan of all device code in base/tree (production 78e0a820) for the lost-store trigger

STATUS: FINAL. Three independent checks, all find **no triggering site** in production.

| check | what it sees | coverage | TRIGGERS |
|---|---|---|---|
| A source scan `tools/scan_byref.py` | rule of BUG.md s.3 on the Fortran (strict and `--loose`) | 160 sources, 21355 device statements, 590 user calls | 0 (`tmp/scan_strict.tsv`, `tmp/scan_loose.tsv`) |
| B device-IR scan `tools/gpuir_heldacross.py` | `.gpu` IR before NVVM inlining: load of X, call(&X), store to X, no store between | 153 files recompiled with the production command + `-gpu=keep` into `ptxtree/` (base untouched; `tmp/ptx_cmds.sh`), 14853 IR calls | 0 (8 hits, all SAFE, below) |
| C PTX scan `tools/ptx_heldacross.py` | same signature after inlining (non-inlined calls only) | same 153 files, 393 PTX call sites | 0 HELD (`tmp/ptx_hits.tsv`) |

The other 7 sources with `!$acc` lines (module_cu_gfl_deep, module_cu_gfl_sh, module_ra_rrtmg_swf,
module_shallowcu_driver, module_wrf_top, solve_em, f_pack) produce no device code in the production
build (no PTX with `-gpu=keep`), so their near misses below are moot.

## Validation of the checks

| check | test cases (70, BUG.md) | phase 28 v1 cuadjtqn (`t0/cu_t.f90`, the real bug) |
|---|---|---|
| A | flags every case that failed on the GPU except C11b (non-conforming aliasing); false alarms only H01/H05 (`whole-array-local`), A07 (`elem-noload`), D06 | flags 4117 -> 4119 -> 4124 (kcall=0); kcall=1/2 blocks only with `--loose` |
| B | 23 of 35 failing cases (element-by-reference class incl. inlined E01-E03); blind to whole-array/module/local-array/dummy-scalar/kernel-body classes; 0 false alarms in the 35 passing cases (A21 = SAMESTMT) | HELD at lines 4116 -> 4117/4119/4123/4124 (kcall=0) only; kcall=1/2 = SAMESTMT (legal) |
| C | 20 of 35 (same class, non-inlined calls only); 0 false alarms | 0: the foe* calls are inlined (same file) - why A and B are needed |

B independently confirms the one-line-IF boundary: in cuadjtqn the kcall=1/2 blocks (IF between call
and S2) keep the store.

## Per-scheme verdicts

| scheme / file | device stmts / calls | A | B | C | verdict |
|---|---|---|---|---|---|
| Thompson `phys/module_mp_thompson.F` | 1400 / 29 | 0 | 0 | 0 | NOT AFFECTED (rslf/rsif get `tw_*(islot,k)`, not stored again in the same block) |
| old Tiedtke `phys/module_cu_tiedtke.F` | 1020 / 51 | 0 | 0 | 0 | NOT AFFECTED (cuadjtq copies `tt=pt(jl,kk)`: local scalar argument, C01 safe) |
| KF-Eta `phys/module_cu_kfeta.F` | 954 / 15 | 0 | 0 | 0 | NOT AFFECTED (tpmix2/dtfrznew modify their args; caller reloads after the call, F05-F07) |
| BMJ `phys/module_cu_bmj.F` | 531 / 7 | 0 | 0 | 0 | NOT AFFECTED |
| WSM6 `phys/physics_mmm/mp_wsm6.F90` | 617 / 0 | 0 | 0 | 0 | NOT AFFECTED (statement functions only, B07) |
| YSU `phys/physics_mmm/bl_ysu.F90` | 1192 / 15 | 0 | 0 | 0 | NOT AFFECTED |
| sfclayrev `phys/physics_mmm/sf_sfclayrev.F90` | 342 / 129 | 0 | 0 | 0 | NOT AFFECTED |
| Noah LSM `phys/module_sf_noahlsm.F`, `module_sf_noahdrv.F` | 879 / 52, 148 / 2 | 0 | 0 | 0 | NOT AFFECTED |
| Noah-MP `phys/noahmp/src/*`, `drivers/wrf/*` | 120 files | 0 | 0 (8 SAFE) | 0 | NOT AFFECTED |
| RRTMG LW/SW `phys/module_ra_rrtmg_lw.F`, `_sw.F` | 2156 / 29, 1814 / 39 | 0 | 0 | 0 | NOT AFFECTED |
| dyn_em, share, Kessler, slab, sstskin, sfcdiags, drivers | see `tmp/coverage.txt` | 0 | 0 | 0 | NOT AFFECTED |

TRIGGERS: none. UNSURE: none.

## Check B hits (8, all SAFE)

`phys/noahmp/src/GpuRunoffSurfaceDynamicVicMod.tmp.f90` (compiled file) lines 151->153->154,
176->178->179, 200->203/204->206, 229->231->232, 244->246->247, 269->272/273->275: `DepthYPrev =
DepthYTmp` (load), `call RunoffSatExcessDynamicVic(..., DepthYTmp, ...)`, `DepthYTmp = ...` (store).
No store to DepthYTmp between the load and the call (the previous store is in the previous loop
iteration / before the loop, another block), DepthYTmp is `intent(in)` in the callee
(`GpuRunoffSurfaceExcessDynamicVicMod.F90:30,73`) and a local scalar: nothing can be lost. SAFE.

## Check C NOSTORE_LOCAL notes (111, all SAFE)

A local passed by reference with no earlier store in the caller's PTX: 44 are `intent(out)` dummies
(sflx outputs, VaporPressureSaturation, SoilDiffusivityConductivityOpt2, ...), the rest are `DUMMY`
placeholders and local arrays filled in loops (address not matched symbolically)
(`tmp/ptx_nostore_intents.txt`). Not the defect signature.

## Check A near misses (S1 -> call touching X, but no second store to X in the same basic block): all SAFE

54 pairs (`tmp/scan_loose_pairs.tsv`; 46 in strict mode). SAFE because the lost-store requires S2 in the same block;
where the callee modifies X and the caller reads X afterwards (KF-Eta tpmix2/dtfrznew, Noah LSM
sstep), tests F02/F05/F06/F07 show the caller reloads X after the call (correct).

| S1 | call | unit | callee | X | how the call reaches X |
|---|---|---|---|---|---|
| phys/GFL/module_cu_gfl_deep.F90:2383 | phys/GFL/module_cu_gfl_deep.F90:2386 | cu_gfl_deep_run | fct1d3 | `trcflx_in(1)` | whole-array-local |
| phys/GFL/module_cu_gfl_deep.F90:2384 | phys/GFL/module_cu_gfl_deep.F90:2386 | cu_gfl_deep_run | fct1d3 | `massflx(1)` | whole-array-local |
| phys/GFL/module_cu_gfl_deep.F90:3964 | phys/GFL/module_cu_gfl_deep.F90:3968 | cup_kbcon | get_cloud_bc | `k22(i)` | elem |
| phys/module_cu_kfeta.F:1467 | phys/module_cu_kfeta.F:1472 | kf_eta_para | tpmix2 | `kw_tu(islot,NK1)` | elem |
| phys/module_cu_kfeta.F:1468 | phys/module_cu_kfeta.F:1472 | kf_eta_para | tpmix2 | `kw_theteu(islot,NK1)` | elem |
| phys/module_cu_kfeta.F:1469 | phys/module_cu_kfeta.F:1472 | kf_eta_para | tpmix2 | `kw_qu(islot,NK1)` | elem |
| phys/module_cu_kfeta.F:1470 | phys/module_cu_kfeta.F:1472 | kf_eta_para | tpmix2 | `kw_qliq(islot,NK1)` | elem |
| phys/module_cu_kfeta.F:1471 | phys/module_cu_kfeta.F:1472 | kf_eta_para | tpmix2 | `kw_qice(islot,NK1)` | elem |
| phys/module_cu_kfeta.F:1498 | phys/module_cu_kfeta.F:1500 | kf_eta_para | dtfrznew | `kw_qice(islot,NK1)` | elem |
| phys/module_cu_kfeta.F:2011 | phys/module_cu_kfeta.F:2016 | kf_eta_para | tpmix2dd | `kw_theted(islot,LFS)` | elem |
| phys/module_cu_kfeta.F:2070 | phys/module_cu_kfeta.F:2075 | kf_eta_para | tpmix2dd | `kw_theted(islot,ND)` | elem |
| phys/module_cu_kfeta.F:2491 | phys/module_cu_kfeta.F:2493 | kf_eta_para | tpmix2dd | `kw_theteu(islot,NK1)` | elem |
| phys/module_cu_tiedtke.F:776 | phys/module_cu_tiedtke.F:778 | cu_tiedtke | tiecnv | `tkd_evap(islot)` | whole-array |
| phys/module_cu_tiedtke.F:2060 | phys/module_cu_tiedtke.F:2068 | cuini | cuadjtq | `ptenh(jl,jk)` | whole-array |
| phys/module_cu_tiedtke.F:2062 | phys/module_cu_tiedtke.F:2068 | cuini | cuadjtq | `pqsenh(jl,jk)` | whole-array |
| phys/module_cu_tiedtke.F:2063 | phys/module_cu_tiedtke.F:2068 | cuini | cuadjtq | `tki_zph(jl)` | whole-array |
| phys/module_cu_tiedtke.F:2064 | phys/module_cu_tiedtke.F:2068 | cuini | cuadjtq | `tki_loflag(jl)` | whole-array |
| phys/module_mp_thompson.F:3929 | phys/module_mp_thompson.F:3936 | mp_thompson | rslf | `tw_temp(islot,k)` | elem |
| phys/module_mp_thompson.F:4229 | phys/module_mp_thompson.F:4231 | mp_thompson | rslf | `tw_temp(islot,k)` | elem |
| phys/module_sf_noahlsm.F:683 | phys/module_sf_noahlsm.F:685 | sflx | alcalc | `SNCOVR` | elem |
| phys/module_sf_noahlsm.F:768 | phys/module_sf_noahlsm.F:769 | sflx | snowz0 | `Z0` | elem |
| phys/module_sf_noahlsm.F:811 | phys/module_sf_noahlsm.F:835 | sflx | penman | `FDOWN` | elem |
| phys/module_sf_noahlsm.F:2942 | phys/module_sf_noahlsm.F:2943 | smflx | sstep | `SH2OIN` | elem |
| phys/module_sf_noahlsm.F:2951 | phys/module_sf_noahlsm.F:2952 | smflx | sstep | `SH2OIN` | elem |
| phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:2183 | phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:2186 | noahmpgpuinitializecolumnconfig | configvarinitdefault | `column_state(c)%config%domain%ColumnIndex` | parent-object |
| phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:2184 | phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:2186 | noahmpgpuinitializecolumnconfig | configvarinitdefault | `column_state(c)%config%domain%GridIndexI` | parent-object |
| phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:2185 | phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:2186 | noahmpgpuinitializecolumnconfig | configvarinitdefault | `column_state(c)%config%domain%GridIndexJ` | parent-object |
| phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:2304 | phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:2307 | noahmpgpudrivercolumn | noahmpmainglacier | `config_soa%domain%IndicatorIceSfc(noahmp%config%domain%ColumnIndex)` | callee-references-module-var |
| phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:2305 | phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:2307 | noahmpgpudrivercolumn | noahmpmainglacier | `forcing_soa%TemperatureSoilBottom(noahmp%config%domain%ColumnIndex)` | callee-references-module-var |
| phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:2309 | phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:2310 | noahmpgpudrivercolumn | noahmpmain | `config_soa%domain%IndicatorIceSfc(noahmp%config%domain%ColumnIndex)` | callee-references-module-var |
| phys/noahmp/src/GpuEnergyMainGlacierMod.F90:118 | phys/noahmp/src/GpuEnergyMainGlacierMod.F90:121 | energymainglacier | surfaceenergyfluxglacier | `TemperatureGrdBare` | callee-references-module-var |
| phys/noahmp/src/GpuEnergyMainGlacierMod.F90:119 | phys/noahmp/src/GpuEnergyMainGlacierMod.F90:121 | energymainglacier | surfaceenergyfluxglacier | `ExchCoeffMomBare` | callee-references-module-var |
| phys/noahmp/src/GpuEnergyMainGlacierMod.F90:120 | phys/noahmp/src/GpuEnergyMainGlacierMod.F90:121 | energymainglacier | surfaceenergyfluxglacier | `ExchCoeffShBare` | callee-references-module-var |
| phys/noahmp/src/GpuEnergyMainMod.F90:208 | phys/noahmp/src/GpuEnergyMainMod.F90:222 | energymain | surfacealbedo | `VegAreaIndEff` | callee-references-module-var |
| phys/noahmp/src/GpuEnergyMainMod.F90:241 | phys/noahmp/src/GpuEnergyMainMod.F90:244 | energymain | surfaceenergyfluxvegetated | `TemperatureGrdVeg` | callee-references-module-var |
| phys/noahmp/src/GpuEnergyMainMod.F90:242 | phys/noahmp/src/GpuEnergyMainMod.F90:244 | energymain | surfaceenergyfluxvegetated | `ExchCoeffMomAbvCan` | callee-references-module-var |
| phys/noahmp/src/GpuEnergyMainMod.F90:243 | phys/noahmp/src/GpuEnergyMainMod.F90:244 | energymain | surfaceenergyfluxvegetated | `ExchCoeffShAbvCan` | callee-references-module-var |
| phys/noahmp/src/GpuEnergyMainMod.F90:249 | phys/noahmp/src/GpuEnergyMainMod.F90:252 | energymain | surfaceenergyfluxbareground | `TemperatureGrdBare` | callee-references-module-var |
| phys/noahmp/src/GpuEnergyMainMod.F90:250 | phys/noahmp/src/GpuEnergyMainMod.F90:252 | energymain | surfaceenergyfluxbareground | `ExchCoeffMomBare` | callee-references-module-var |
| phys/noahmp/src/GpuEnergyMainMod.F90:251 | phys/noahmp/src/GpuEnergyMainMod.F90:252 | energymain | surfaceenergyfluxbareground | `ExchCoeffShBare` | callee-references-module-var |
| phys/noahmp/src/GpuEnergyMainMod.F90:330 | phys/noahmp/src/GpuEnergyMainMod.F90:331 | energymain | soilsnowtemperaturemain | `HeatGroundTotMean` | callee-references-module-var |
| phys/noahmp/src/GpuGlacierTemperatureMainMod.F90:84 | phys/noahmp/src/GpuGlacierTemperatureMainMod.F90:87 | glaciertemperaturemain | glacierthermaldiffusion | `DepthSoilTempBotToSno` | callee-references-module-var |
| phys/noahmp/src/GpuSnowpackHydrologyGlacierMod.F90:122 | phys/noahmp/src/GpuSnowpackHydrologyGlacierMod.F90:123 | snowpackhydrologyglacier | snowlayercombine | `SnowIce(soa_icol_, NumSnowLayerNeg+1)` | callee-references-module-var |
| phys/noahmp/src/GpuSnowpackHydrologyMod.F90:111 | phys/noahmp/src/GpuSnowpackHydrologyMod.F90:112 | snowpackhydrology | snowlayercombine | `SnowIce(soa_icol_, NumSnowLayerNeg+1)` | callee-references-module-var |
| phys/noahmp/src/GpuSnowWaterMainGlacierMod.F90:77 | phys/noahmp/src/GpuSnowWaterMainGlacierMod.F90:91 | snowwatermainglacier | snowlayercombine | `PondSfcThinSnwComb` | callee-references-module-var |
| phys/noahmp/src/GpuSnowWaterMainGlacierMod.F90:78 | phys/noahmp/src/GpuSnowWaterMainGlacierMod.F90:91 | snowwatermainglacier | snowlayercombine | `PondSfcThinSnwTrans` | callee-references-module-var |
| phys/noahmp/src/GpuSnowWaterMainMod.F90:80 | phys/noahmp/src/GpuSnowWaterMainMod.F90:93 | snowwatermain | snowlayercombine | `PondSfcThinSnwComb` | callee-references-module-var |
| phys/noahmp/src/GpuSnowWaterMainMod.F90:81 | phys/noahmp/src/GpuSnowWaterMainMod.F90:93 | snowwatermain | snowlayercombine | `PondSfcThinSnwTrans` | callee-references-module-var |
| phys/noahmp/src/GpuSoilSnowTemperatureMainMod.F90:84 | phys/noahmp/src/GpuSoilSnowTemperatureMainMod.F90:87 | soilsnowtemperaturemain | soilsnowthermaldiffusion | `DepthSoilTempBotToSno` | callee-references-module-var |
| phys/noahmp/src/GpuSurfaceEnergyFluxGlacierMod.F90:136 | phys/noahmp/src/GpuSurfaceEnergyFluxGlacierMod.F90:139 | surfaceenergyfluxglacier | resistancebaregroundmost | `RoughLenShBareGrd` | callee-references-module-var |
| phys/noahmp/src/GpuWaterMainGlacierMod.F90:105 | phys/noahmp/src/GpuWaterMainGlacierMod.F90:114 | watermainglacier | snowwatermainglacier | `SnowDepthIncr` | callee-references-module-var |
| phys/noahmp/src/GpuWaterMainGlacierMod.F90:108 | phys/noahmp/src/GpuWaterMainGlacierMod.F90:114 | watermainglacier | snowwatermainglacier | `SublimSnowSfcIce` | callee-references-module-var |
| phys/noahmp/src/GpuWaterMainGlacierMod.F90:111 | phys/noahmp/src/GpuWaterMainGlacierMod.F90:114 | watermainglacier | snowwatermainglacier | `FrostSnowSfcIce` | callee-references-module-var |
| phys/physics_mmm/bl_ysu.F90:1444 | phys/physics_mmm/bl_ysu.F90:1445 | bl_ysu_col | get_pblh_ws | `ws_zq_1d(islot,kte+1)` | whole-array |

Reproduce: `python3 tools/scan_byref.py [--loose] [--pairs] --tsv out.tsv ../../base/tree/WRFV4.8.0 $(cat tmp/files.txt)`
