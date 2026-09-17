The frozen production binary contains **eight malloc sites and eight free sites, in four device bodies**. The only confirmed automatic-array offender beyond the already-assigned shortwave work is classic Noah's `TRANSP/GX(NROOT)`. Two Noah-MP routines also allocate compiler-generated array-expression temporaries, despite having no local automatic-array declarations. **YSU passes the positive control: zero reachable scratch allocations and zero frees.**

For the matching staged 250 × 250 × 60 case, there is **no newly identified active heap-allocation target to prioritize over the existing shortwave effort**. The selected land scheme is Noah-MP, so classic Noah is inactive. Direct inspection of the staged input confirms that every one of its 62,001 mass-grid columns is water; the Noah-MP GPU driver therefore has zero land columns and returns before its physics kernel. This conclusion depends on using that staged input and configuration, as detailed below.

Everything here is a static scan. No model source was edited, no build or GPU job was run, and no file was deleted, renamed, or moved. The other instance's `diagnostics/rrtmg_ztdn_20260916/` directory was neither read nor modified. Shortwave appears only to make the binary inventory and payoff comparison complete; no shortwave implementation or experiment was attempted.

The analyzed input was `inputs/wrf.exe.frozen`, SHA-256:

```
9d65e0b40d9028e5a3525c11f9d2803ac983d66b0d8d6b15e6f6cb9254cdb250
```

The executable contains one executable `sm_70` CUDA ELF, extracted directly from that executable as `extracted/pgcudafatNlhD1qWK9ZG7.sm_70.cubin`. Its ELF type is `ET_EXEC`. No object file supplied device-code evidence. CUDA 12.9 `cuobjdump` V12.9.26 and `nvdisasm` V12.9.19 were used with private temporary directories under this scan directory. No module load was necessary; a future module load must be followed by re-exporting private `TMPDIR`, `TMP`, and `TEMP`.

The complete device inventory is [device_routines.md](tables/device_routines.md), with [CSV](tables/device_routines.csv). It contains **all 906 enumerated device functions**, including duplicate compiler helpers distinguished by their disassembler section names. Of these, **eight have potentially reachable allocation sites and 898 have zero**. Allocation-owning routines and their callers are shown here:

| Device routine | Direct malloc sites | Reachable malloc sites | Reachable free sites | Registers | Frame bytes | cuobjdump STACK bytes | LOCAL bytes |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `rrtmg_sw_rad_rrtmg_sw_10721_gpu` | 2 | 2 | 2 | 255 | 848 | 864 | 0 |
| `module_sf_noahlsm_sflx_` | 2 | 2 | 2 | 201 | 1528 | 0 | 0 |
| `module_sf_noahdrv_lsm_859_gpu` | 0 | 2 | 2 | 201 | 1648 | 3192 | 0 |
| `noahmpgpusoilwatertranspirationmod_soilwatertranspiration_` | 1 | 1 | 1 | 172 | 80 | 0 | 0 |
| `noahmpgpuenergymainmod_energymain_` | 0 | 1 | 1 | 255 | 744 | 0 | 0 |
| `noahmpgpuwatermainmod_watermain_` | 3 | 3 | 3 | 255 | 672 | 0 | 0 |
| `noahmpgpumainmod_noahmpmain_` | 0 | 4 | 4 | 28 | 40 | 0 | 0 |
| `noahmpgpudrivermod_noahmpgpurun_1888_gpu` | 0 | 4 | 4 | 255 | 0 | 1928 | 0 |
| `bl_ysu_bl_ysu_col_` — positive control | 0 | 0 | 0 | 254 | 144 | 0 | 0 |

“Reachable” means the number of distinct `(owning device body, instruction offset)` allocation/free sites in the conservative device-call closure. Each site is counted once, even if multiple paths reach it. The counts do not multiply loop trips or caller invocations, and do not prove that a conditional path executes for this namelist. Rows for callers must not be summed with rows for their callees. Inlining can duplicate one source allocation into multiple machine-code sites.

“Frame” comes from linked-ELF `EIATTR_FRAME_SIZE`; `STACK` and `LOCAL` are the separate `cuobjdump --dump-resource-usage` fields. Device subroutines can report `STACK:0` while their own frame size is nonzero. The table preserves both fields instead of reporting zero-sized frames. `LOCAL:0` does not imply zero stack traffic or zero heap traffic. Frame sizes are per device body, not the sum of all its callees' frames.

All **5,807 CALL instructions** were resolved through `nvdisasm` symbol definitions and checked against **5,807 call relocations** from this same ELF. There are no unresolved calls or target mismatches. There are 5,806 distinct textual relocation keys because the two separately defined `__pgi_simple_error_msg` copies each have a `vprintf` call at offset `0xc0`; the original relocation count and both disassembled calls are retained. Duplicate math-helper aliases were resolved through their `.size` definitions to their actual code sections, not treated as external calls.

The actual external function targets are exactly **`malloc`, `free`, and `vprintf`**. There is no additional compiler allocator helper in the emitted call graph. The error helpers lead to `vprintf`; they do not hide another emitted scratch allocator. Computed `BRX` control-flow instructions are recorded separately in [binary_summary.json](tables/binary_summary.json); they are not CALL instructions. The call-closure analysis conservatively includes the call sites in each device body rather than predicting branch outcomes. The CUDA runtime implementation of these external functions is not part of this executable's device ELF.

The source evidence distinguishes declared automatic arrays from compiler-generated temporaries. Counts below mean **named local array variables**, not physical source lines or declarations of dummy arrays. Separate declaration-statement counts are present in the full inventory.

| Fortran routine | Local automatic arrays | Declaration / source expression | Linked-code interpretation |
| --- | ---: | --- | --- |
| `vrtqdr_sw` | 1 | `ztdn(klev+1)`, [module_ra_rrtmg_sw.F:9300](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/devalloc_scan_20260916/scan_GQ8zQgdK/source_snapshots/phys/module_ra_rrtmg_sw.F:9300) | Two inline copies in the SW solver kernel; already assigned elsewhere |
| `TRANSP` | 1 | `GX(NROOT)`, [module_sf_noahlsm.F:4544](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/devalloc_scan_20260916/scan_GQ8zQgdK/source_snapshots/phys/module_sf_noahlsm.F:4544) | Two inline copies in `SFLX`, on mutually exclusive snow/no-snow paths |
| `SFLX` itself | 0 | Local `RTDIS` and `ZSOIL` use constant `NSOLD`; source routine starts at [module_sf_noahlsm.F:134](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/devalloc_scan_20260916/scan_GQ8zQgdK/source_snapshots/phys/module_sf_noahlsm.F:134) | Its two malloc sites belong to inlined `TRANSP`, not two new SFLX declarations |
| Noah-MP `SoilWaterTranspiration` | 0 | Array-section normalization at [GpuSoilWaterTranspirationMod.F90:90](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/devalloc_scan_20260916/scan_GQ8zQgdK/source_snapshots/phys/noahmp/src/GpuSoilWaterTranspirationMod.F90:90) | One compiler-generated temporary; not a dummy-bound local declaration |
| Noah-MP `WaterMain` | 0 | Array-section expressions at [GpuWaterMainMod.F90:115](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/devalloc_scan_20260916/scan_GQ8zQgdK/source_snapshots/phys/noahmp/src/GpuWaterMainMod.F90:115), line 180, and line 193 | Three compiler-generated temporaries; not dummy-bound local declarations |
| `bl_ysu_col` | 3 unused variables in 2 declaration statements | `adm(kts:kte)` at [bl_ysu.F90:543](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/devalloc_scan_20260916/scan_GQ8zQgdK/source_snapshots/phys/physics_mmm/bl_ysu.F90:543); `r3,f3(kts:kte)` at line 565 | Declarations have no executable references; **zero emitted or reachable allocations** |

The four Noah-MP allocations are real, but they do **not** satisfy the narrow declared-automatic-array signature. The binary points to the following array assignments, for which NVHPC creates temporary storage:

```fortran
! SoilWaterTranspiration, line 90
SoilTranspFac(soa_icol_, 1:NumSoilLayerRoot) = SoilTranspFac(soa_icol_, 1:NumSoilLayerRoot) / SoilTranspFacAcc

! WaterMain, lines 115, 180, 193
SoilIce(soa_icol_, :) = max(0.0, SoilMoisture(soa_icol_, :)-SoilLiqWater(soa_icol_, :))
TranspWatLossSoilAcc(soa_icol_, :) = TranspWatLossSoilAcc(soa_icol_, :) + TranspWatLossSoil(soa_icol_, :)
TranspWatLossSoilMean(soa_icol_, :) = TranspWatLossSoilAcc(soa_icol_, :) / NumSoilTimeStep
```

For complete instruction attribution, see [allocation_attribution.csv](tables/allocation_attribution.csv). The binary's line information refers to preprocessed `.f90`/`.tmp.f90` files; the table below crosswalks those locations to original source. Every allocation-owning source file matches its production build source byte for byte. The full inline stacks, including all eight free sites, are retained in [allocation_sites.csv](tables/allocation_sites.csv) and [disasm_lines.txt](raw/disasm_lines.txt).

| Owning device body / source routine | malloc instruction | free instruction | Compiled source line at malloc | Original declaration or expression |
| --- | --- | --- | --- | --- |
| SW solver / `vrtqdr_sw`, clear sky | `0x4c030` | `0x4e700` | `module_ra_rrtmg_sw.f90:8988`, inline callers 9765 → 10881 | `module_ra_rrtmg_sw.F:9300`; original call at 10014 |
| SW solver / `vrtqdr_sw`, cloudy sky | `0x4efc0` | `0x516c0` | same routine entry, inline callers 9772 → 10881 | same declaration; original call at 10021 |
| `SFLX` / `TRANSP`, NOPAC path | `0xd880` | `0xfdc0` | `module_sf_noahlsm.f90:4430`, callers 1478 → 2103 → 856 | `module_sf_noahlsm.F:4544` |
| `SFLX` / `TRANSP`, SNOPAC path | `0x63160` | `0x656a0` | same routine entry, callers 1478 → 3286 → 872 | same declaration |
| Noah-MP `SoilWaterTranspiration` | `0x2870` | `0x39d0` | `GpuSoilWaterTranspirationMod.tmp.f90:90` | `GpuSoilWaterTranspirationMod.F90:90` |
| Noah-MP `WaterMain` | `0x2780` | `0x37a0` | `GpuWaterMainMod.tmp.f90:115` | `GpuWaterMainMod.F90:115` |
| Noah-MP `WaterMain` | `0x4ba0` | `0x5b10` | `GpuWaterMainMod.tmp.f90:177` | `GpuWaterMainMod.F90:180` |
| Noah-MP `WaterMain` | `0x5e40` | `0x7150` | `GpuWaterMainMod.tmp.f90:190` | `GpuWaterMainMod.F90:193` |

The independent source sweep read **1,618 canonical source files** across `phys`, `dyn_em`, `share`, `frame`, `external`, `main`, `inc`, `chem`, and `wrftladj`. Canonical `.F`/`.F90` sources and native lowercase sources were used, excluding generated duplicates and the YSU oracle copy. Symlinks were resolved and deduplicated; submodule sources were read in place, without updating submodules. All **207 routine directives** were assigned to routines: **184 seq and 23 vector**. Every annotated routine has a parsed end, and no annotated routine contains an unexpanded include. The scan retained preprocessing alternatives and excluded dummy arrays, module pools, pointer/allocatable arrays, saved arrays, and parameter arrays from the automatic count. All other dimensioned locals in these routines were reviewed: their nonnumeric bounds are fixed module constants (`NSOLD`, `nbndlw`, `max_slab_soil_layers`), not hidden aliases for dummy-dependent extents.

There are only **five dummy-dependent local arrays across the 184 seq routines**: `ztdn`, `GX`, and YSU's three unused variables. This is why a declaration-only scan would incorrectly flag pooled YSU. The full [source routine table](tables/source_routines.md), [array table](tables/source_arrays.csv), [automatic declaration list](tables/automatic_arrays.csv), and [file coverage/hashes](tables/source_coverage.csv) include zeros as well as findings. Three implicated host wrappers are also inventoried; classic Noah's host `lsm` wrapper has 30 automatic arrays, but its device kernel has no direct malloc sites. Those host declarations must not be counted as 30 device scratch allocations.

| Requested source scope | Canonical files read | `routine seq` routines |
| --- | ---: | ---: |
| `phys/module_ra_rrtmg_lw.F` | 1 | 2 |
| `phys/module_ra_rrtmg_sw.F` | 1 | 23 |
| `phys/module_mp_wsm6.F` | 1 | 0 |
| `phys/module_sf_noahdrv.F` | 1 | 1 |
| `phys/module_sf_noahlsm.F` | 1 | 29 |
| `phys/module_sf_sfclayrev.F` | 1 | 0 |
| `phys/module_sf_slab.F` | 1 | 1 |
| `phys/module_cu_gfl_*.F` aliases, covered through `phys/GFL/` | 8 | 2 |
| `phys/physics_mmm/` | 13 | 16 |
| `phys/noahmp/` | 385 | 77 |
| `dyn_em/` | 36 | 0 |
| canonical `phys/module_bl_*.F` wrappers | 19 | 0 |

Zero seq directives does not mean no GPU code. The binary sweep covers outlined kernels as well: all **445 device bodies attributed to `dyn_em`** have zero reachable allocation sites, as do the **46 WSM6 device bodies**, the revised surface layer and slab kernels, and the RRTMG longwave call trees. There are no additional longwave or shortwave allocation sites beyond those listed above.

Two extra source hazards appear in GFL **vector** routines: `fct1d3` has 13 automatic arrays (`trflx_out`, `dtovdz`, `trmax`, `trmin`, `flx_lo`, `antifx`, `clipped`, `soln_hi`, `totlin`, `totlout`, `soln_lo`, `clipin`, `clipout`) in two declaration statements at [module_cu_gfl_deep.F90:2642](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/devalloc_scan_20260916/scan_GQ8zQgdK/source_snapshots/phys/GFL/module_cu_gfl_deep.F90:2642) and line 2645; `get_zu_zd_pdf_fim` has `zuh(kts:kte)` at line 5169. This executable has neither GFL device symbols nor GFL inline source records. These are **source-only watchlist entries, not ranked binary-confirmed offenders**. Their eventual device allocator lowering cannot be determined from this binary, and cumulus is disabled in the case. The two GFL seq routines have zero automatic arrays.

The payoff ranking uses execution gates and measured time share first, then allocation repetition as supporting evidence. The configuration used is [phase13_real_case_1/ysu_perf/namelist.full](source_snapshots/phase13_real_case_1/ysu_perf/namelist.full): one domain, 250 × 250 × 60, a 2 × 2 compute decomposition, `time_step=40`, `radt=5`, WSM6=6, RRTMG=4/4, YSU=1, surface scheme=4 (Noah-MP), and cumulus=0. The binary itself does not encode the runtime namelist; this is the matching staged case, not a recovered launch configuration. Its newer Noah-MP option values are used rather than the older `run/namelist.input` or historical README options.

Radiation cadence is `STEPRA=nint(RADT*60/DT)=8`, as implemented at [module_physics_init.F:2276](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/devalloc_scan_20260916/scan_GQ8zQgdK/source_snapshots/phys/module_physics_init.F:2276). The actual supplied 27-step window has three radiation events, so calculations for that window use **3/27**, not an assumed exact 1/8 event fraction. The four GPUs imply about 15,625 nominal columns per GPU; the actual mass grid has 62,001 columns over the whole domain, with boundaries and daylight filtering reducing applicable column counts. Allocation totals below are aggregate counts per radiation call across its batches, not per individual kernel launch.

The masks were read directly from `phase13_real_case_1/inputs/wrfinput_d01` using `ncdump`: **62,001 values each of LANDMASK=0, XLAND=2, and LU_INDEX=16**. The output is preserved in [input_masks.cdl](raw/input_masks.cdl). Noah-MP's column builder excludes `XLAND>=1.5` at [NoahmpGpuDriverMod.F90:1782](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/devalloc_scan_20260916/scan_GQ8zQgdK/source_snapshots/phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:1782), and its driver returns when `ncol==0` at line 1838. Classic Noah and Noah-MP are separate scheme cases in `module_surface_driver.F:2976` and 3477. These gates, not allocation counts, give the land candidates zero weight here.

| Priority for this case | Candidate | Frequency / allocation weighting | Expected payoff basis |
| --- | --- | --- | --- |
| 1, **already assigned elsewhere** | SW `vrtqdr_sw/ztdn` | Two allocations per spectral g-point × 112 g-points × daylit columns × three radiation events in the window. Full-daylight nominal upper estimate: 3.50 million allocations and matching frees per GPU per radiation call, across batches. | Only active confirmed heap offender. Radiation steps dominate the supplied timing window. No new work on it was performed. |
| Tied at zero; deferred | Classic Noah `TRANSP/GX` — same automatic-array trap | Scheme 2 is not selected. If enabled on a different land case, at most one TRANSP allocation per eligible column per surface update; the two machine copies are mutually exclusive NOPAC/SNOPAC branches, further gated by evaporation and vegetation. | Zero current-case savings. A valid remaining automatic-array offender for a future classic-Noah land case; no measured timing share available. |
| Tied at zero; related temporary-allocation finding | Noah-MP `WaterMain` | Zero active land columns. On an eligible land case: two unconditional temporary allocations plus one when `FlagSoilProcess` is true, per column/main update. | Zero current-case savings. Potential future traffic of up to three pairs per eligible column/update; allocation count alone is not a time estimate. |
| Tied at zero; related temporary-allocation finding | Noah-MP `SoilWaterTranspiration` | Zero active land columns. On an eligible land case: one temporary allocation per soil column per call from `EnergyMain`; guarded by `SurfaceType==1`. | Zero current-case savings. This is a compiler temporary, not a local automatic declaration. |

From the supplied timings, the modeled window is `3*5.78 + 24*0.577 = 31.188 s`. Radiation steps occupy **55.6%**. Their incremental cost above ordinary steps is `3*(5.78-0.577) = 15.609 s`, **50.05%** of that window. Eliminating that entire increment would be about a **2.00× window speedup**; this is a ceiling for removing all incremental radiation cost, **not a forecast for eliminating the shortwave heap allocations**. The scan cannot separate SW allocation time from LW, arithmetic, memory traffic, or other radiation overhead. It does not extrapolate YSU's speedup to other routines or divide the radiation cost in proportion to allocation-site counts.

YSU's positive control is particularly strong: both `bl_ysu_bl_ysu_col_` and its launch kernel `module_bl_ysu_ysu_373_gpu` have **zero direct and transitive malloc/free sites**. The column routine's callees are only floating-point divide, reciprocal, and square-root helpers. The wrapper also calls the pooled workspace zeroing routine, which is clean. The three residual source declarations are unused and therefore do not contradict the linked-code result.

The limits and attribution uncertainties are explicit:

- No per-routine allocation timing, heap contention, or speedup was measured. The report uses the user's existing timing measurements; it submitted no GPU jobs.
- Exact daylit-column counts in the 27-step window were not determined. The 3.50-million SW allocation count is a full-daylight nominal per-GPU estimate, not a measured event count. For all 62,001 mass columns in full daylight, the corresponding domain total would be 13,888,224 allocations per radiation call.
- `vrtqdr_sw` and `TRANSP` have no standalone device body in this executable: each is inlined twice. Registers and frames belong to their enclosing SW kernel / `SFLX`, so assigning standalone register counts to those source routines would be wrong. The malloc line stacks resolve both source owners. They do not make two source declarations out of one.
- **`SFLX/TRANSP` has one ambiguous inline-parent annotation at the second free.** Its malloc at `0x63160` has the SNOPAC inline stack, while the free at `0x656a0` carries the NOPAC stack in `nvdisasm` output. The owner, two allocation sites, and unique `GX(NROOT)` declaration are clear; the inconsistent parent label on that free is not used to infer an extra allocation or execution path.
- The Noah-MP temporary variable names are compiler-generated and not available as Fortran declarations. The statement attribution is precise; calling them named local automatic arrays would be false.
- GFL's vector-routine automatic arrays cannot be assigned a binary allocator count because no corresponding device emission or inline source record exists here. They are not represented as confirmed heap offenders.
- Source inventory is a declaration parser with manual review, not a complete Fortran compiler. It keeps preprocessing alternatives and scans explicit dummy/host-dummy dependencies; constant-bound locals were separately checked. Binary evidence, not source counts, determines confirmed scratch allocation.
- The zero-payoff land ranking applies to the staged all-water input and identified namelist. A different land mask or surface-scheme selection requires reweighting. Linking a routine into a production executable does not establish that the real case executes it.

All 87 relevant source/configuration snapshots match the files read during the scan, and every available matching production-build source snapshot is byte-identical. [source_snapshot_manifest.csv](tables/source_snapshot_manifest.csv) records hashes and comparisons. [validation.json](tables/validation.json), [binary_summary.json](tables/binary_summary.json), and [case_weighting.json](tables/case_weighting.json) contain the main checks and assumptions. The frozen binary hash was checked again while assembling the report.

The review artifacts are reproducible from the retained raw dumps with `scripts/analyze_binary.py`, `scripts/scan_source.py`, and `scripts/assemble_evidence.py`. The binary script verifies complete function coverage, resolves helper aliases, cross-checks relocation targets, and asserts the YSU positive control. The source script reads canonical model source and writes inventories only into this scan directory. The assembly script freezes evidence and generates the review tables. Tool versions and extraction/disassembly stderr are preserved under `raw/`.
