# Diagnosis of the Phase-14 surface-driver slowdown

Read-only investigation, 2026-09-17. No source changes, builds, model runs, or new profiles were made. This document is the only file created.

## 1. Verdict

**The 8.0x slowdown is consistent with an incomplete port of the surrounding data movement and diagnostics, executed by four host ranks instead of 32; it is not evidence that the ported land solver is slow.** This domain has zero land, lake, and sea-ice cells: Noah-MP takes its zero-land return, but only after substantial host mapping, a GPU forcing-map kernel, host preparation, a GPU accumulator reset, and updates back toward the host. Its active input/output mappings alone entail **41.375 MB of logical host reads plus writes per step on the largest GPU rank**, without a land-mask guard (`NW:544–696,783–986`; `NG:1833–1841`). The enclosing driver also leaves precipitation, exchange coefficients, nudging ratios, flux accumulation, and near-surface diagnostics on the host (`SD:1651,2471,2835,3781,3798,3891,4913`). The complete saved accelerator profile attributes **10.216 ms/rank/step to the surface-call subtree's kernels**, of which **7.109 ms is Noah-MP forcing/reset work despite zero land**, and about **0.115 ms to recorded recurring transfers**. Relative to the separately measured **50.752 ms** section, this leaves an **approximately 40.42 ms / 79.65% cross-pass remainder**, consistent with CPU work and managed-memory/runtime stalls but **not a measured 40.42 ms of page faults** (`SC:5`; `K0:1894–1972,2138–2186`, with all four ranks included below). Lake is called, but the saved optimized object skips forcing loads as well as lake physics when `LAKEMASK != 1`; it scans roughly 15.5k masks/rank/step. Thus the host/device-boundary hypothesis is supported structurally, while the claims that every host loop faults device pages, that lake physics dominates, or that an unmanaged stack-array copy explains the gap are not established by these artifacts.

## 2. Evidence notation and scope

Paths are relative to the repository root unless stated otherwise. A reference such as `SD:2835` means the following on-disk file at that line; ranges identify the complete inspected block. Binary artifacts have variables or object offsets instead of invented text line numbers.

| Alias | File or directory |
|---|---|
| `P` | `diagnostics/phase14_hotspot_20260917/` |
| `B` | `P/build_gpu/WRFV4.8.0/` |
| `SD` | `phys/module_surface_driver.F` |
| `NW` | `phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90` |
| `ND` | `phys/noahmp/drivers/wrf/NoahmpDriverMainMod.F90` |
| `NG` | `phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90` — also contains the capability module |
| `NI` | `phys/noahmp/drivers/wrf/NoahmpIOVarInitMod.F90` |
| `SL` | `phys/module_sf_sfclayrev.F` |
| `SK` | `phys/module_sf_sstskin.F` |
| `LK` | `phys/module_sf_lake.F` |
| `SI` | `phys/module_sf_noah_seaice_drv.F` |
| `NL` | `P/namelists/namelist.gpu4_norad` |
| `NO` | `P/runs/7500043.desched1_gpu4_norad_prof/namelist.output` |
| `PR0` | `P/runs/7500043.desched1_gpu4_norad_prof/rsl.error.0000` |
| `K0`, `K1`, `K2`, `K3` | `P/runs/7500043.desched1_gpu4_norad_kern/rsl.error.0000`, `.0001`, `.0002`, `.0003` respectively |
| `SC` | `P/results/sections_norad_numa.csv` |
| `KC` | `P/results/kernels_norad.csv` |
| `BC` | `P/logs/build_gpu.7500039.desched1/compile.log` |

The seven principal live files (`SD`, `NW`, `ND`, `NG`, `SL`, `SK`, `LK`) were byte-compared with their saved copies under `B` and all matched. Generated profiler line numbers are **not** the original `.F`/`.F90` line numbers; the mapping is given in section 6. The saved object files were inspected without recompilation. Build evidence is `BC:10142–10145`: EM core, MPI, OpenACC, managed memory, `-O2 -tp=zen3 -gpu=cuda12.9,cc80,lineinfo,mem:managed`; no `NOAHMP_PROFILE` or `WRF_HYDRO` define there. OpenMP is disabled at `B/configure.wrf:129–131`, so `!$OMP` annotations do not make the remaining host loops parallel within a rank.

## 3. Actual configuration, domain, and executed path

### Configuration and iteration sizes

The entire `&domains` and `&physics` blocks were read (`NL:60–130`). There is one domain, a 2x2 GPU decomposition, fixed 40 s timestep, 250x250x60 WRF dimensions, 5 km spacing, four metgrid soil levels, feedback off, and adaptive stepping off. Extra domain-list entries and adaptive-step controls do not create additional active domains or adaptive stepping (`NL:61–62,78–104`).

The physics block selects WSM6=6, cumulus=0, LW=0, SW=0, YSU=1, revised surface layer=1, Noah-MP=4, `radt=5`, `bldt=0`, `cudt=0`, `icloud=1`, `ghg_input=1`, `num_land_cat=28`, urban=0, SST update=1, SST skin=1, lake=1, and lake-depth use=1 (`NL:107–130`). `bldt=0` makes `run_param` true every step (`SD:2191–2219`). Radiation and cumulus timing settings do not activate schemes whose selector is zero. Noah-MP's explicitly supplied runoff options are both 3 (`NL:137–142`).

Relevant additional settings are `ISFFLX=1`, `MAXPATCH=10`, snow=3, snow+soil=7, radiation bands=2, anthropogenic heat=0, `TMN_UPDATE=0`, ocean model=0, fractional sea ice=0, all three sea-ice property options=0, fog settling=0, surface irrigation=0, Noah-MP wetland=0, albedo=2, soil=1, `SOILTSTEP=0`, and debug level=0 (`NO:10430,23277,23702,23715–23718,23739,23759,23995,24084–24090,24107,24538,24543,24549,24556`).

**The effective soil count is four.** `NO:23711` prints five, but the Noah-MP consistency branch sets four at `share/module_check_a_mundo.F:3594–3595`; both input and history files have `soil_layers_stag=4`. The active GPU capability also requires exactly four (`NG:89–99`), consistent with the observed forcing kernel. Using the printed five to conclude GPU fallback or calculate traffic would be wrong.

Read-only `ncdump -v LANDMASK,XLAND,LAKEMASK,SEAICE,LU_INDEX` audits of the following binary files found:

| Artifact / variables | Observed values |
|---|---|
| `P/runs/7500043.desched1_gpu4_norad_prof/wrfinput_d01` (resolves to `phase13_real_case_1/inputs/wrfinput_d01`) | Each of 62,001 cells: `LANDMASK=0`, `XLAND=2`, `LAKEMASK=0`, `SEAICE=0`, `LU_INDEX=16` |
| `P/runs/7500043.desched1_gpu4_norad_prof/wrfout_d01_2020-07-15_00:00:00` | Same values in both saved records, 124,002 values per variable |
| Dimensions in both | `west_east=249`, `south_north=249`, `bottom_top=59`, `soil_layers_stag=4` |

Text corroboration is `NL:136` (zero land), `PR0:29` (water category 16), and `PR0:30` (zero lake cells). These audits establish the initial/final saved masks, not a new time-resolved mask trace; the executed zero-land path is additionally corroborated by its reset kernel and absence of a land-solver launch in `K0`–`K3`.

The caller clamps tile endpoints to `ide-1` and `jde-1` (`B/dyn_em/module_first_rk_step_part1.F:1061–1063`). The four surface tiles consequently contain **15,625, 15,500, 15,500, and 15,376 columns**, totaling 62,001; rank zero's allocated horizontal shape is 137x137 (`PR0:11–13,40–41`; corresponding rank logs show the other tile origins). In the tables below **N = 15,376–15,625 columns/rank**, and byte examples use rank zero. One tile plane is 62,500 bytes; one whole local plane including halos is 75,076 bytes. MB means decimal MB. Byte counts are logical array traffic/footprints, **not measured PCIe traffic or page-fault counts**.

### Execution order and host/device classification

Scalar dispatch, optional-argument tests, and outer tile loops execute on the host unless the table names a device region. There is one tile per rank (`PR0:40–41`).

| Order / source | Entered behavior for this case | Execution location and extent |
|---|---|---|
| `SD:1285–1538,1553` | Local automatic-array setup; unconditional `q_ref2m=0` | Host runtime allocation and host whole-array zero; see sections 4 and 7 |
| `SD:1563–1603` | Continue because surface layer is enabled; set sea-ice threshold to 0.5; no coupling | Host scalars; coupler is compiled false (`B/frame/module_cpl.f90:22`) |
| `SD:1623–1642` | Zero `u_phytmp/v_phytmp`; zero `QGH/CHS/CPM/CHS2` | Device directives **1624** and **1633**; respectively 60N and N iterations |
| `SD:1648–1682` | Accumulate/clamp precipitation, zero irrigation channel; irrigation cases do nothing | Host N-column loop |
| `SD:1724–1930` | SST update with supplied `EMISS/TSK_SAVE`; ocean/non-lake SST and first soil temperature update | Device directive **1794**, N columns. Sea-ice conversion bodies are skipped |
| `SD:2119–2142` | SST-skin pre-loop, skin call, post-loop | Device **2120**, `SK:87`, device **2135**, each N. The body at 2123 is false because `sst_update=1`, but its kernel still launches |
| `SD:2183–2306` | Select every-step surface update, no radiation adjustment, set timestep/control scalars | Host scalar work; no active topographic-radiation loops |
| `SD:2310–2336` | Populate `PSFC`, copy translated winds, apply ocean-current correction at the bottom level | Device **2310**, **2318**, **2328**; N, 59N, N respectively |
| `SD:2425–2478` | Revised surface layer, non-fractional path | Host call at **2455** launches `SL:187`; N device calls to `sf_sfclayrev_col`, which is `routine seq` at `phys/physics_mmm/sf_sfclayrev.F90:288`. Host `CH=CHS` loop follows at **2471** |
| `SD:2834–2862` | Observation-nudging ratios; clear fog deposition velocity | Host N-column loops, including when FDDA/fog physics are off |
| `SD:2898,3477,3566` | Fluxes enabled; select Noah-MP and call wrapper | Mixed host/device; detailed below. This is not a call to the ordinary Noah branch |
| `SD:3718` | Call sea-ice wrapper despite no ice | Host N-column `XICE` scan in `SI:203–214`; no ice column solver |
| `SD:3781–3831` | Accumulate fluxes; initialize and recompute 2 m diagnostics using the water branch | Host, two N-column nests |
| `SD:3890–3896` | Fill supplied aerodynamic resistance `RA` | Host N-column nest |
| `SD:4873–4905` | Lake selector is on, so call `Lake` unconditionally per tile | Host N-column mask scan in `LK:280–303`; zero `LakeMain` calls |
| `SD:4909–4937` | Reset precipitation accumulator; scan land mask for Q2 limiter | Host, two N-column nests. Q2 limiter body is skipped for every ocean column |
| `SD:4939–4981` | No topographic restoration or anthropogenic heating; return | Host dispatch and local deallocation |

The supplied optionals matter: `URATX/VRATX/TRATX`, `RA`, rainfall components, flux accumulators, `SSTSK`, `EMISS`, and `TSK_SAVE` are actually passed in the EM caller (`dyn_em/module_first_rk_step_part1.F:608–1143`, particularly `:675,893,896,1077,1080,1094`). A zero scheme selector does not make a `PRESENT(...)` test false.

Dead paths are: all other surface-layer cases; fractional-sea-ice wrappers and blending (`SD:2434,3518,3733`); missing-optionals SST fallback (`SD:1754` and its ELSE); albedo-error reduction **1761** (`seaice_albedo_opt=0`); TMN updating (`SD:2147`); slope-radiation adjustment/restoration (`SD:2243,4939`); irrigation leaf calls (`SD:1659`); fog-deposition solver (`SD:2863`); `ISFFLX=0` skip (`SD:2898`); ordinary Noah, slab, RUC, CLM, SSiB, and other LSM cases (`SD:2903–4837`, selection **3477**); urban processing (`SD:3638,3841,3868`); groundwater option 5 (`SD:3699`); ocean mixed-layer/PWP physics (`SD:4848`); anthropogenic heat (`SD:4964`). In particular, the four slab directives **2922,2942,2950,2959** and four ordinary-Noah directives **3392,3402,3411,3420** do not run. **Only eight of the 17 directives in `SD` are reached in this case.**

### Noah-MP's active ocean-only route

1. `NW:464–535` assigns host control metadata and the four soil depths. `NW:544–558` maps 15 full tile fields on the host. `ND:9–18` checks capability and establishes residency; the capability performs another N-column host mask scan (`NG:46–61`).
2. `NW:566–586` launches the forcing-map kernel. This is the large `noahmpwrfmain:545` entry in `KC:5`, **not the land-physics kernel**. Then `NW:587–676` makes another 90 host array assignments and `NW:678–769` traverses the tile; its six microphysics-precipitation assignments at **691–696** are active. Soil-composition, wetland, SNICAR, and compiled-out hydrology mappings are inactive for the inspected options.
3. `ND:40,64–79` clears ten accumulator arrays on the host: 13 float elements/column including the four-element soil vector. `NG:1827` packs parameters on the host, `NG:1761–1766` scans cached masks, and `ND:135–174` scans ocean/ice columns. The first-step initialization at `ND:138–158` is outside the scored steps, but must be preserved by any fix. The small host soil-interface loop is only three iterations (`ND:121–124`). Residency identity checking operates on descriptors for 201 members (`NG:1746–1749`), not atmospheric column physics.
4. There are zero eligible land columns. `NG:1838–1841` calls `NoahmpGpuResidencyHostTile` and `NoahmpGpuInputsToHost`, then returns **before** the actual land kernel at `NG:1892`. `NG:1986–1988` rechecks residency, issues whole-member device updates (`NG:2156–2178`), and launches the **GPU reset** at `NG:2001`, duplicating the host resets. `NG:2108–2109,2125–2131` then requests host availability of the just-mapped forcing fields, over the whole local allocation including halos.
5. `NW:783–986` performs the large output map on the host, with no ocean skip. There is no active per-column host land solver fallback: `ND:43–50` is bypassed because the zero-land path sets `handled=.true.` (`NG:1837`). All four logs show the forcing and reset kernels, with no `NoahmpGpuRun` land kernel or parameter-failure message.

The older 2.325x Noah-MP result was a 400x400x100, four-V100 experiment (`diagnostics/noahmp_port/w8_performance/W8_RESULTS.md:21,36–39`); the -29.3% sfclayrev result was another four-V100 400-case experiment (`../phase0/SFCLAYREV_PORT_RESULTS.md:3–4,14–23`). They demonstrate successful earlier ports, but do not imply useful land-solver work in this pure-ocean case.

## 4. Host loop inventory and ranked host-side suspects

### Every active horizontal host nest inside `surface_driver` itself

All these lack an enclosing OpenACC compute construct. The earlier `parallel loop` directives cover only their associated nests, not the rest of the subroutine. Each explicit horizontal nest below traverses N columns once per call. Outer `ij=1,num_tiles` loops have one iteration.

| Source | Active host work | Approximate rank-zero logical traffic / footprint |
|---|---|---|
| `SD:1553`; declaration `:1507` | Whole-array `q_ref2m=0`, even though CLM is not selected | 137x10x137 = **187,690 stores**, **0.751 MB** of local scratch; no device producer |
| `SD:1651–1682` | `RAINBL += RAINCV+RAINNCV+RAINSHV`, scalar clamp, clear `IRRIGATION_CHANNEL` | About **0.375 MB** counting each input read and final output write once; compiler/cache traffic may differ |
| `SD:2471–2476` | `CH=CHS` after sfclayrev kernel | **0.125 MB**, one read and one write per column |
| `SD:2835–2851` | `URATX/VRATX/TRATX` from surface winds/temperature and lowest atmospheric level | Up to about **0.625 MB** logical reads+writes, including **0.250 MB useful data** in four strided 3-D bottom planes; wind-zero branches omit some reads |
| `SD:2858–2862` | `VDFG=0` with fog settling off | **0.0625 MB** stores |
| `SD:3781–3795` | Flux accumulators, `SFCEXC=CHS`, `CHKLOWQ`, initialize `T2/TH2/Q2` | About **1.125 MB** counting nine read and nine written planes, including supplied optional accumulators |
| `SD:3798–3831` | Water-column 2 m diagnostics | Up to about **0.688 MB** for eight input and three output planes, plus any compiler-evaluated extra mask read; coefficient thresholds affect actual reads |
| `SD:3891–3895` | `RA=WSPD/UST**2` | **0.1875 MB**, two reads and one write per column |
| `SD:4913–4917` | `RAINBL=0` | **0.0625 MB** stores |
| `SD:4929–4935` | Read `XLAND`; skip land-only Q2 limiter | **0.0625 MB** useful mask reads; **zero executed QV/Q2 limiter operations** |

The calls add host loops described in section 3: Noah-MP's array-section assignments, N-column precipitation/output/prepare/mask loops, the N-column sea-ice scan, and the N-column lake scan. There is no additional active 60-level **host** wind-copy loop: the two large wind nests are already on the device (`SD:1624,2318`).

### Ranked suspects within the approximately 40.42 ms remainder

Ranking is an **ESTIMATED investigation priority**, based on verified work/accesses, not measured individual durations. The unknown entries cannot honestly be assigned disjoint percentages from the saved logs.

| Rank | Host-side cause / evidence | Quantification | Share of 50.752 ms |
|---|---|---|---|
| 1 | Noah-MP host input/output maps and their GPU boundaries (`NW:544–696,783–986`; `NG:1838–1840,1987–1988`) | **41.375 MB logical host reads+writes/rank-zero/step**, plus resets and mask scans; 164.179 MB across the four ranks | **Unknown individually**; leading candidate within the roughly 79.65% aggregate remainder |
| 2 | Post-sfclayrev ratios, coefficient copy, and flux/2 m/RA diagnostics (`SD:2471,2835,3781,3798,3891`) | Five tile traversals; strided bottom-level reads and host consumption of device-written fields | **Unknown individually**; shares the same remainder |
| 3 | Automatic-array allocation/deallocation and OpenACC/descriptor runtime work (`SD:1285–1538`; `NG:1827,1986,2098`) | **39 managed allocation-helper call sites per surface entry** in saved object; wind scratch alone **9.009 MB/rank** allocated extent | **Unknown individually**; source/object evidence is not an allocation-time profile |
| 4 | Precipitation and other host clears/scans (`SD:1651,2858,4913,4929`; `SI:203`) | Four wrapper passes plus one ice-mask pass; q_ref scratch zero adds 0.751 MB | **Unknown individually**; some fields may already be host resident |
| 5 | Timer-enclosed `HALO_PWP` MPI/runtime waits (`B/dyn_em/module_first_rk_step_part1.F:553–575`) | Inactive ocean fields prevent packing, but exchange calls remain; section includes more than the surface call | **Unknown individually**; must be isolated before labeling the whole remainder “host UM stall” |
| 6 | Lake entry and mask-only loop (`SD:4879`; `LK:280–303`; saved object below) | N mask comparisons; about **62.5 kB useful mask reads/rank**, no lake columns | **Unknown individually**; no evidence for a large lake-physics cost |

The comparison also assigns much more host work to each GPU rank. The compute-rank ratio is **32/4=8**, with OpenMP disabled. For scale only, **8 x 6.340 ms = 50.720 ms**, nearly the observed 50.752 ms. This is an arithmetic illustration of the disadvantage of leaving work on four host ranks, **not** a fit proving identical host throughput or an eightfold managed-memory penalty. The GPU and CPU code paths, optimization flags, decomposition, and placement differ (`SC:5`; `B/configure.wrf:129–131`; `P/RESULTS.md:20–34,48–58`; `P/scripts/run_gpu4_norad.pbs:47`). A CPU run with four compute ranks is missing from this specific section comparison.

### Derivation of Noah-MP mapping volume

Counting the active assignments, rather than every possible field in the interface:

| Mapping | Assignment sites | 4-byte elements per column | Rank-zero bytes copied | Logical source reads + destination writes |
|---|---:|---:|---:|---:|
| Host input, `NW:544–558,587–676,691–696` | 111 | 140 | 8,750,000 | 17,500,000 |
| Host output, `NW:787–871,907–983` | 162 | 191 | 11,937,500 | 23,875,000 |
| Total | 273 | 331 | **20,687,500** | **41,375,000** |

The 11 vector-valued fields in each direction have extents: `SMOIS`, `SH2O`, `TSLB`, `SMOISEQ`, `ACC_ETRANIXY` = 4 each; `TSNOXY`, `SNICEXY`, `SNLIQXY` = 3 each; `ZSNSOXY` = 7; `ALBSOILDIRXY`, `ALBSOILDIFXY` = 2 each. Allocation bounds are at `NI:142–145,180–183,300,404–405`; single-precision kind is `phys/noahmp/utility/Machine.F90:15–19`, resolved to 4 at `B/phys/noahmp/utility/Machine.tmp.f90:15`. Remaining assignments are scalar per column. The six optional precipitation arrays are passed at `SD:3631–3632`. These counts exclude the GPU forcing map, scalar metadata, mask scans, runtime copies, and the additional host reset's **0.8125 MB of stores** (`ND:67–76`). They therefore quantify real source-level work without claiming that all 41.375 MB crosses PCIe.

## 5. Same-call host/device crossings and the lake trap

### Worst crossings, ranked by verified extent and access order

| Priority | Producer → next consumer(s) | Why it matters |
|---|---|---|
| 1 | GPU sfclayrev `SL:187–208` and SST `SD:1794,2135` → host `NW:592–616` → device-update requests `NG:2156–2178` → host output `NW:787–811` | `TSK/HFX/QFX/LH/EMISS/QSFC/ZNT/TSLB` and many companion fields repeatedly cross execution locations. The broad maps run even on ocean. Actual migration from an update directive is runtime-dependent; `K0:2153–2177` reports zero explicit transfer time for those update requests |
| 2 | Host accumulator clear `ND:67–76` → GPU clear `NG:2001–2025` → host output `NW:861–869` | Direct redundant ownership cycle, **13 floats/column** reset on both processors; nine of the ten arrays, including the soil vector, are copied back by the wrapper. Reset device time alone is **1.164 ms/rank/step** |
| 3 | GPU forcing map `NW:566–586` → host-update request `NG:1840,2109,2125–2131` on the zero-land path | Twelve distinct input planes are mapped although no land solver consumes them; `P8W` level 1 is assigned twice when KTS=1. Useful tile source data are about **0.750 MB**; the host update addresses about **0.901 MB** of distinct values including halos. The forcing kernel takes **5.945 ms** in the profile; these are small mappings, not expensive land physics |
| 4 | GPU translated/current-corrected winds `SD:2318–2336` and GPU surface diagnostics `SL:187` → host ratios `SD:2835–2849` | Host touches of `U_PHYTMP/V_PHYTMP/T_PHY/P_PHY` bottom planes. With `(i,k,j)` layout, adjacent selected row strips are separated by **137 x 60 x 4 = 32,880 bytes**. Page movement may greatly exceed the useful 500 bytes/row, but page granularity/residency was not measured |
| 5 | GPU `CHS` from `SL:187` → host `CH` copy `SD:2473` and `SFCEXC` `SD:3785`; GPU `PSFC` at `SD:2314` → host `SD:3805–3812`; GPU `UST/WSPD` → host `SD:3893` | Several separate host passes consume device-produced near-surface values. A field already brought to the host by an earlier pass need not fault again |
| 6 | Host `RAINBL` accumulation `SD:1654–1656` → GPU Noah-MP input read `NW:582` → host `RAINBL=0` at `SD:4915` | A concrete host→device-read→host-write sequence inside one call; source `RAINBL` and the destination `NoahmpIO%RAINBL` are distinct arrays |

These access orders confirm opportunities for managed-memory migration and synchronization. They do **not** prove one migration for each source read/write. Host-only `q_ref2m` and `IRRIGATION_CHANNEL`, already-host-resident fields, unchanged masks, compiler-eliminated loads, and any read replication are counterexamples to “every host loop necessarily faults device pages.” Migration can also stall a **device kernel**, so even the 10.216 ms device total is not pure arithmetic time.

### Lake is entered, but the saved binary only scans masks here

`sf_lake_physics=1` becomes the `LakeModel==1` dispatch at `SD:4873–4879`; there is no tile lake-count guard. Inside `Lake`, source lines `LK:283–292` appear to compute temperature, pressure, humidity, radiation, and precipitation **before** testing the mask at `LK:303`. Charging those forcing loads for every ocean column from source order alone would be a mistake.

The retained **GPU-build host object** `B/phys/module_sf_lake.o`, symbol `module_sf_lake_lake_`, was disassembled with `objdump -dl`. At object address `0x1443` it loads the mask, at `0x1449` compares it to 1, and at `0x144d/0x144f` branches back to the loop increment `0x1430` for a non-lake value. The forcing loads/calculations follow the successful test, starting in the subsequent body (`0x1480` onward). Debug attribution at the test is generated `module_sf_lake.f90:298`, corresponding to **`LK:303`**. The compiler has sunk the otherwise unnecessary computations behind the mask.

Therefore the observed all-zero mask entails **N host mask comparisons per rank per step**, about **62.5 kB useful reads** on rank zero, scalar/pointer setup, and a call/return; **zero** lake vertical copies (`LK:333–356`) and **zero** `LakeMain` calls (`LK:359`). No lake kernel appears because the lake implementation is host code, not because the wrapper call is absent. The actual elapsed mask-scan cost and whether its pages migrate are not measured. It cannot be assigned a defensible millisecond share from these logs.

## 6. Quantitative profile reconciliation and ranked time budget

### Profile method and limits

`KC` contains only the top 18 kernels (`KC:2–19`); it omits most of this call tree. I parsed the full `NVCOMPILER_ACC_TIME` summaries in `K0`–`K3`, separating kernel device time from data-transfer device time using the same categories as `P/scripts/analyze_kernels.py:32–37,70–95`. Each of the 12 relevant kernel sites launched **30 times per rank, 120 times total**. Thus `sum(device microseconds)/(4 x 30 x 1000)` gives milliseconds per rank-step. Summed **rank-seconds are not wall seconds**.

| Active kernel / source directive | Generated profiler line | Sum over ranks, seconds | ms/rank/step | Raw device-time lines `K0 / K1 / K2 / K3` |
|---|---:|---:|---:|---|
| Noah-MP forcing map, `NW:566` | 545 | 0.713371 | **5.944758** | 2184 / 2155 / 2155 / 2167 |
| Noah-MP accumulator reset, `NG:2001` | 1997 | 0.139680 | **1.164000** | 2138 / 2109 / 2109 / 2121 |
| Revised surface layer, `SL:187` | 187 | 0.133125 | **1.109375** | 1894 / 1865 / 1865 / 1877 |
| SST update, `SD:1794` | 1680 | 0.119720 | **0.997667** | 1928 / 1899 / 1899 / 1911 |
| Wind scratch zero, `SD:1624` | 1521 | 0.052027 | **0.433558** | 1912 / 1883 / 1883 / 1895 |
| SST skin, `SK:87` | 87 | 0.037935 | **0.316125** | 1903 / 1874 / 1874 / 1886 |
| PSFC extraction, `SD:2310` | 2158 | 0.022692 | **0.189100** | 1952 / 1923 / 1923 / 1935 |
| Local coefficient zero, `SD:1633` | 1530 | 0.003796 | **0.031633** | 1920 / 1891 / 1891 / 1903 |
| Wind copy, `SD:2318` | 2166 | 0.001734 | **0.014450** | 1960 / 1931 / 1931 / 1943 |
| Current correction, `SD:2328` | 2176 | 0.000943 | **0.007858** | 1968 / 1939 / 1939 / 1951 |
| SST-skin post-loop, `SD:2135` | 1985 | 0.000484 | **0.004033** | 1944 / 1915 / 1915 / 1927 |
| SST-skin pre-loop, `SD:2120` | 1970 | 0.000364 | **0.003033** | 1936 / 1907 / 1907 / 1919 |
| **Total** | 12 sites | **1.225871 rank-s** | **10.215592** | All entries above |

Individual rank averages are **10.0572, 9.8203, 10.3740, 10.6109 ms**. The sum of the largest single-launch device time at each site, across all ranks, is **17.437 ms**: a conservative upper bound for the sum of these kernels in **any one profiled rank-step**, since each site executes once. Its corresponding elapsed-kernel bound is **17.797 ms**. These are genuine bounds within the kernel pass, including its startup steps; they are not bounds on CPU time or a guarantee about another run. Even this pessimistic device sum is far below 50.752 ms.

Recurring recorded data time is **6,757 us** across ranks for the eight `surface_driver` sites, plus **7,010 us** for `NoahmpGpuInputSectionToHost`: **0.114725 ms/rank/step**. For example, `K0:1914–1972` reports 60 small copyin transfers per surface site over 30 calls, and `K0:2142–2151` reports 174 transfers for the host-input update. The latter is labeled “data copyin” by the runtime even though the source says `update host`; the tally uses the recorded category without reinterpreting its direction. The additional **29,159 us summed across ranks** in `NoahmpGpuResidencyInit` occurs at initialization (`K0:1974–2131` and matching blocks in the other logs), so it is not charged as a recurring warm-step transfer cost.

Summing each site's reported **elapsed kernel time** instead of device time gives **10.46718 ms/rank/step**, only **0.25159 ms** extra. This reported kernel interval is still not the whole host allocation/data-environment/API interval; it does not close the roughly 40 ms gap (`K0:1895–1969,2139,2185`, corresponding lines in K1–K3).

The section statistic is mean over steps 4–30 of the maximum over compute ranks (`P/RESULTS.md:76–78`; `P/scripts/analyze_sections.py:90–119`). In contrast, the kernel totals include all 30 calls and are rank averages. Moreover, section and kernel profiles were **different passes**: `WRF_PROF=1` versus `WRF_PROF=0,NVCOMPILER_ACC_TIME=1` (`P/scripts/run_gpu4_norad.pbs:12–19,58–60`). The latter inflated whole-step time by 10.7%, and its own analysis warns against treating absolute per-region times as undistorted (`P/RESULTS.md:129`; `P/scripts/analyze_kernels.py:19–25`). No correction factor is assumed here.

### Ranked estimated budget for the measured 50.752 ms

The section total **50.752 ms** and CPU **6.340 ms** are **MEASURED** (`SC:5`). The following is an explicitly approximate reconciliation: kernel/data entries are **DERIVED** normalizations of measured profiler counters; their shares of the separate section measurement are estimates. The remainder is **ESTIMATED**, not a separately measured component. Rows nominally sum to 50.752 ms but are not a same-run latency decomposition.

| Rank | Cause / component | ms/step | Share of 50.752 ms | Evidence class | Evidence |
|---|---|---:|---:|---|---|
| 1 | CPU work, managed-memory/runtime stalls, allocation, and enclosed halo overhead not resolved by these counters | **~40.422** | **~79.65%** | **ESTIMATED** | `SC:5` minus the following profile proxies; host candidates in section 4 |
| 2 | Noah-MP forcing map + accumulator reset despite zero land | **7.109** | **14.01%** | **DERIVED** | 0.853051 rank-s / 120; `NW:566`, `NG:2001`; raw lines above |
| 3 | Eight `surface_driver` kernels combined | **1.681** | **3.31%** | **DERIVED** | 0.201760 rank-s / 120; `K0:1909–1972` and other ranks |
| 4 | Revised surface-layer kernel | **1.109** | **2.19%** | **DERIVED** | 0.133125 rank-s / 120; `K0:1894` and other ranks |
| 5 | SST-skin kernel | **0.316** | **0.62%** | **DERIVED** | 0.037935 rank-s / 120; `K0:1903` and other ranks |
| 6 | Recorded recurring explicit transfers | **0.115** | **0.23%** | **DERIVED** | 0.013767 rank-s / 120; transfer blocks described above |

There is no defensible way to split row 1 into measured percentages for the host maps, faults, allocator, MPI, and other CPU loops using these artifacts alone. In particular, **small explicit transfer counters do not measure or exclude managed-memory page migration**.

### The section includes a halo, and the “zero async” statement needs qualification

The saved timer starts at `B/dyn_em/module_first_rk_step_part1.F:553`, before scalar setup and **`HALO_PWP.inc` at 575**, and stops at **1155**. The Noah-MP hydrology halo is inactive because `opt_runsub=3` (`:557`), but the PWP halo call is unconditional. PWP ocean fields are disabled (`NO:23995`), so `om_tmp`, for example, has the 1x1x1 dummy allocation (`B/inc/in_use_for_config_o.inc:327–332`; `B/inc/allocs_5.f90:1819,1873–1877`). The generated halo skips field packing when horizontal size is one (`B/frame/module_comm_dm_3.f90:468–477` and equivalent guards for the other fields), yet still calls exchange in Y and X (`:545,718`). The exchange implementation tests neighbor/halo width rather than packed byte count and issues MPI calls/waits (`B/external/RSL_LITE/c_code.c:1054–1073,1101–1120`). Zero packed payload does not imply zero host synchronization cost.

Also, `P/RESULTS.md:73–74` says there are zero async clauses, but the saved generated halo pack source contains **`async(1)`** at `B/external/RSL_LITE/f_pack.f:152,349`, with `acc_wait(1)` in exchange at `B/external/RSL_LITE/c_code.c:1045,1092`. The active surface physics kernels themselves are synchronous. This discrepancy does not invalidate the existence of the measured slow section, but it reinforces the need to measure the exact call and its enclosed waits before calling its entire non-kernel time UM stall. No halo-pack kernel time was arbitrarily assigned to the surface subtree: with these inactive fields its pack guards fail.

## 7. Checks for previously fatal port patterns

| Pattern | Finding for this executed path | Attribution consequence |
|---|---|---|
| Runtime-index whole-array implicit copy | **Already fixed for Noah-MP P8W.** `NW:561–568` explicitly bounds the copy to `1:forcing_kts+1`; here KTS=1, hence two levels, about 0.125 MB useful data/rank-zero rather than the 4.505 MB allocated atmospheric array. **Still present as a compiler clause in sfclayrev:** `BC:6955` lists whole `u3d/v3d/t3d/qv3d/p3d/dz8w` arrays for the calls at `SL:190–191` | The six full allocated descriptors total about **27.027 MB/rank**, versus **0.375 MB** useful bottom-plane input. This is a risk, **not proof of a 27 MB physical copy**: the clause is “[if not already present],” and `K0:1896` has a data region but no explicit transfer count. Its measured kernel budget is only 1.109 ms |
| Automatic array assumed to be an unmanaged host stack array | `SD:1285–1294,1441–1459,1507,1530,1538` declares many locals, but saved `B/phys/module_surface_driver.o` calls **`pgf90_auto_alloc04m_i8` 39 times** in the entry prologue (relocations `0x18c` through `0x4f9`). `q_ref2m` zero is a `pgf90_mzero4` call at relocation `0x51b`, mapped to `SD:1553` | These are managed allocation-helper calls, not evidence of unmanaged stack copies. They can still cost allocation/migration time. Count is helper call sites, not a measured count of underlying CUDA allocations; pooling may intervene |
| YSU-style automatic device scratch allocation | The cited `06c9b7da9` fix pooled device-column scratch; retained audit shows **62 device malloc sites → 0**, not merely an implicit copy of a host stack array (`diagnostics/ysu_p1b_20260916/REPORT.md:37–47`). Active sfclayrev column arguments/locals are scalar and the routine is device callable (`phys/physics_mmm/sf_sfclayrev.F90:266–288`); Noah-MP land kernel is not entered | No analogous active per-column allocation failure was established in this subtree. YSU runs in its own `pbl_driver_tim` section (`SC:8`), not inside this call |
| Host scalar reduction over device arrays | `SD:4414,4419` has `SUM` only in the inactive CLM case. Albedo reduction at `SD:1761` is inactive. SST-skin's old unused extrema were removed (`SK:73–77`). `MAX` on one rainfall scalar at `SD:1656` is not a whole-array reduction | No active atmosphere-sized host `MAXVAL/MINVAL/SUM` found here. Small metadata tests such as four-element `ALL(bounds==...)` at `NG:1759` do execute and are not a device-field reduction |
| Printing/error handling in hot loops | `wrf_debug(100/200)` calls are disabled by debug level 0; guard is `B/frame/wrf_debug.f90:27–37`. Missing-argument/error branches are not taken. `NOAHMP_PROFILE` is absent (`BC:10142`). First-step ice warning at `ND:141` has a false mask; parameter-pack failure warning at `NG:1829` is absent from all logs | No evidence that repeated I/O or fatal-message formatting explains this section. A complete successful run by itself would not rule out nonfatal printing; the guards and logs were also inspected |
| Per-column call to unported leaf | Active `sf_sfclayrev_col` is device `routine seq`; old host fallback is bypassed by the return at `SL:212`. Lake and sea-ice host leaves are guarded out (`LK:303,359`; `SI:207–214`); irrigation leaves are not selected (`SD:1659–1678`); Noah-MP host-column fallback is not selected (`ND:43–50`) | The active unported bulk work is the mapping/diagnostic loops and host dispatch, not 15.5k calls to a hidden CPU land/lake solver |

Historical evidence was used to check mechanisms, not to import timings: `../phase0/A0_ATTRIBUTION_RESULTS.md:93–110` explicitly corrects the “automatic means stack” misconception for this compiler configuration; `diagnostics/noahmp_g_input_map_20260911/RESULTS.md:12–17,55` measured expensive wrapper maps in another experiment but could not split the individual input copies. Neither gives a current-case per-loop duration.

## 8. Ranked concrete fixes and expected savings

These are proposed changes only. Savings overlap and must not be added blindly. “Budget” denotes work that a correct implementation could target; it is not a measured post-fix speedup. No artifact supports precise millisecond predictions for individual host loops.

| Rank | Concrete fix and source to touch | Expected saving for this configuration | Basis / qualification |
|---|---|---|---|
| 1 | Add an early, persistent **zero-land/ocean-only route before the bulk Noah-MP maps** at `NW:544,559,566,783`; coordinate `NG:1838–1841,1980–1988` and `ND:138–158`. Preserve ocean initialization, accumulator semantics, diagnostics/output state, and mask-change handling | Target the **7.109 ms/step profiled forcing+reset kernel budget**, plus an **unmeasured potentially large** part of the 40.42 ms remainder from unnecessary maps/updates. Net saving is not measured | Best case-specific opportunity: no land solve occurs, yet 273 mapping assignments and two kernels remain. A bare early `RETURN` is not correct without preserving required side effects |
| 2 | Keep remaining required Noah-MP input/output maps and accumulator ownership on device: `NW:544–558,587–696,783–986`; eliminate duplicate CPU/GPU reset at `ND:64–79` / `NG:2001` and unnecessary ocean forcing-host update at `NG:2109` | Targets **41.375 MB/rank-zero/step of logical host mapping traffic** and ownership transitions. Host milliseconds **unknown**; reset has a **1.164 ms** device budget, already included in rank 1 | General solution for mixed/land domains as well. For this all-ocean case most benefit overlaps rank 1; do not count both as independent wins |
| 3 | Port/fuse the wrapper's active host nests at `SD:1651,2471,2835,2858,3781,3798,3891,4913`; avoid computing unused FDDA ratios if their consumers permit it | Removes about eight host horizontal passes and the identified 3-D bottom-plane host touches. **No defensible ms estimate**; draws from the same ~40.42 ms aggregate remainder | Preserve optional-argument guards on host, numerical order where needed, and model-visible diagnostics. Porting the diagnostics with their upstream producers avoids introducing new crossings |
| 4 | Reuse local managed/device workspaces, and allocate inactive-scheme scratch only when needed: `SD:1285–1538`; avoid unconditional CLM `q_ref2m` zero at `SD:1553` | Targets **39 per-call managed allocation-helper sites**, at least **9.009 MB wind scratch extent**, and **0.751 MB host zero stores**. Time **unknown** until allocation/API timing is collected | Do not assume a global `-Mstack_arrays` flag is a demonstrated cure; saved object shows managed heap helpers. Workspace lifetime and multiple-domain/tile ownership need correct handling |
| 5 | Guard inactive PWP halo at `B/dyn_em/module_first_rk_step_part1.F:575` (live counterpart `dyn_em/module_first_rk_step_part1.F:571`); measure exact call separately | Removes inactive-ocean exchange/runtime overhead from this section; **unknown ms**, no field-pack GPU budget in this configuration | Gate consistently with allocated ocean fields/selector. Useful both as a fix candidate and to make attribution unambiguous |
| 6 | Use cached zero-lake/zero-ice eligibility to skip `SD:4879` / `SD:3718`, and optionally the all-ocean Q2 limiter scan at `SD:4929` | About **three N-column mask scans**, roughly **0.188 MB useful reads/rank-zero**; **unknown and likely secondary** elapsed saving | Do not replace them with a new per-step whole-array host reduction. `LakeMain` already costs zero here; porting lake physics would save no lake-physics time in this case |
| 7 | Narrow sfclayrev's runtime-KTS data clauses around `SL:187–191`, after measuring whether whole descriptors cause runtime work | Can eliminate the **27.027 MB whole-array descriptor exposure** versus **0.375 MB useful input**. Actual transfer saving **unproven**; current sfclayrev kernel budget is only **1.109 ms** | Lower priority than verified host maps. Managed presence may make these copy clauses effectively redundant; compiler wording alone is insufficient |

If pursuing small kernel cleanup after these, the `SD:2120` pre-loop has a known false body under `sst_update=1` and costs only **0.003 ms device time** plus launch/runtime overhead (`K0:1933–1940` and matching rank entries). It is not a leading explanation for an 8x slowdown.

## 9. What I could not determine and what measurement would settle it

| Undetermined quantity | Why the current artifacts cannot answer it | Measurement that would settle it |
|---|---|---|
| Exact split of the ~40.42 ms remainder among CPU copies/arithmetic, host UVM faults, device migration, allocation, OpenACC API overhead, and MPI waits | Separate section/kernel passes; no host stacks or UVM event trace for this call; counters do not measure implicit migration | Same-run warm-step CPU/GPU timeline with UVM faults/transfers and CUDA/OpenACC API duration, correlated to ranges for the exact `surface_driver` call, Noah input/output maps, resets, ratios, diagnostics, and lake |
| Exact steady device fraction of the 50.752 ms timer | Kernel summaries include steps 1–3 and rank means; section uses per-step rank maxima; profiler perturbs runtime | Record section and device events together for steps 4–30 with rank/step identifiers, and compare a profiling-disabled control. Use low-overhead tracing first; do not scale all regions by the whole-step 10.7% perturbation |
| Magnitude and direction of each page migration, including strided bottom planes | Source establishes access order, not physical page state/granularity or read replication | UVM address/fault attribution against field allocation ranges; count bytes and faults for `U_PHYTMP/V_PHYTMP/T_PHY/P_PHY`, flux fields, and Noah-MP accumulator/forcing arrays |
| Whether 39 allocation-helper calls dominate runtime | Object identifies helper sites, but underlying pool reuse/allocation latency is absent | Host call-stack/API sampling with allocation/pool events; separately time entry/setup/exit and first steady kernel |
| Lake and sea-ice scan latency | Mask-only paths verified, but no inner-call timer | Range around each call, plus host samples and UVM events; retain the zero-lake fixture. No lake-physics benchmark is needed to answer this specific skip-path question |
| PWP exchange/wait share and any async boundary effects | Halo lies inside section; no call-specific MPI timing. Saved async pack source contradicts the blanket zero-async statement | Separate ranges around `HALO_PWP` and exact surface call, MPI wait tracing, and stream synchronization events |
| CPU parallelism versus managed-memory penalty | Current comparison is four GPU host ranks versus 32 CPU ranks and different compiled paths | Four-rank NUMA-correct CPU section baseline on a comparable host, plus current 32-rank baseline and the unchanged GPU arm; identical case/warmup/statistic |
| Actual savings and preserved science from proposed fixes | No edits/builds/runs were authorized or performed | Individual controlled A/B changes with field/history checks, including first-step ocean initialization and mixed land/ice/lake cases, then repeat section timings. Measure joint changes to avoid double-counting overlapping savings |

The present artifacts support a concrete diagnosis of **where substantial unnecessary work and host/device crossings occur**, and show that the land solver and lake solver do not explain the observed delay. They do not support an exact measured per-loop attribution of all 50.752 ms. The ranked tables retain that distinction rather than assigning invented page-fault times.
