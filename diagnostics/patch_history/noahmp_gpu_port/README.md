Noah-MP GPU port carrier. `phys/noahmp` is an uninitialized git submodule in
this checkout; parent-repository diffs do not retain edits inside it.

Stage 01 — forcing-copy reduction (Stage A only)

`01_forcing_reduction.patch` restricts DZ8W/T_PHY/QV_CURR/U_PHY/V_PHY to level 1
and P8W to 1, KTS, and KTS+1. A permanent assertion checks KTS==1 once per
wrapper call. Allocations, device updates, and instrumentation are unchanged.

Restore in the existing order: pinned upstream Noah-MP, profiler carrier
(`diagnostics/noahmp_baseline/carrier/`), `noahmp_gpu_port.patch`, then this patch.
The expected pre-change wrapper SHA256 is
`be2d3ae55f6cb8994027759f0af235a53dc5d167c7653e7ac40e9dd2baccf135`.
From the WRF repository root:

```sh
patch --batch --fuzz=0 -p0 < patches/noahmp_gpu_port/01_forcing_reduction.patch
sha256sum -c patches/noahmp_gpu_port/SHA256SUMS.txt
```

Gates passed on casper29: candidate history SHA256
`9143cb696c5acad3d1209956038567a0176cf9749a91f268b36390e92b44bb4d`
exactly matches the pinned baseline; omitting P8W(KTS+1) instead produces
`73902d2c2fc341dd7d270c1a61529e7883e299aecd75ae43112a605fe01df850`
with 64 differing variables. The KTS assertion did not fire.

Three repeats: input map 0.072841 s, WRF step 0.399040 s. Against the requested
casper24 pin these imply 61.20% of input-map cost removed and 24.81% step saving;
this comparison crosses nodes because casper24 was unavailable. Against the
already-recorded casper29 baseline the reductions are 60.06% and 21.46%.
Candidate step spread: 0.266%; retained casper29 baseline step spread: 1.718%.
Two PBS submissions; none on casper25. No baseline rerun or main executable rebuild.

Detailed evidence: `project_docs/DEVELOPMENT_HISTORY.md` (2026-09-11 Noah-MP forcing steps) and the scripts in `diagnostics/noahmp_forcing_ab_20260911/`.
The checksum file pins this patch and its expected live result. The existing
GPU-port patch and its manifest retain their original meanings and bytes.

## 02 - input-map tile copies

`02_inputmap_tile_copies.patch`. Hoists 118 plain per-element `NoahmpIO%X(I,J) = X(I,J)`
assignments out of the per-column `do J / do I` loop in `NoahmpWRFmainMod.F90` into
whole-array tile assignments. The 38 guarded assignments (the `present(MP_RAINC)...`
block, the `SOILCL*` block) are retained verbatim in their original order, as they
cannot be hoisted without changing when they execute.

Applies on top of 01. Measured same-node on casper29, job 5910857, three repeats:

| metric | baseline | candidate | delta |
|---|---:|---:|---:|
| wrapper input map | 0.073070 s | 0.060696 s | **-16.94%** |
| WRF step, max rank | 0.398650 s | 0.383600 s | **-3.775%** |

Both exceed their repeat spreads (1.244%/0.600% and 0.903%/0.933%). The output map
and full driver did not move beyond spread and are not claimed.

Output bit-identical: history SHA256 `9143cb69...`, unchanged. Negative control
(adding 1 K to one mapped `T_PHY` element) produced `76bbc098...` and was detected.

The input map remains 15.8% of the step afterwards; per-element loop overhead was
only ~17% of the post-Stage-A residual, and the rest is unexplained.

## 03 - forcing map on the device

`03_forcing_map_on_device.patch`. Applies on top of 02 and touches three files:
`NoahmpWRFmainMod.F90`, `NoahmpDriverMainMod.F90`, `NoahmpGpuDriverMod.F90`.

The eleven plain forcing copies (T_PHY, QV_CURR, U_PHY, V_PHY, DZ8W, P8W, GLW,
SWDOWN, COSZEN, RAINBL, SR) move from host array assignment into one
`!$acc parallel loop collapse(2)` carrying `if(inputs_on_device)`. When that flag
is false the identical loop body runs on the host, so the fallback, replay and
zero-land routes need no duplicated code. Stage A's level selection and the
sequential P8W 1/KTS/KTS+1 write order are preserved; the KTS==1 assertion is
unchanged. The conflicting refreshes are suppressed on the GPU-input route only
(the three clauses for those ten components, and SR alone out of its clause);
the six MP_* updates are untouched. `NoahmpGpuInputsToHost` materialises the moved
inputs at each host boundary using four disjoint halo-minus-tile rectangles, five
directives each, so the transfer count is constant in tile size.

One trap worth recording. The kernel reads P8W3D at three runtime-variable k
indices, so the compiler cannot narrow its implicit clause and emitted
`implicit copyin(p8w3d(:,:,:))` -- the whole 3-D array, ~17 MB/rank/call, which is
precisely the payload stage 01 removed. The explicit
`copyin(P8W3D(its:ite,1:forcing_kts+1,jts:jte))` on the construct suppresses it.
The other ten arrays were narrowed to their level-1 slices automatically. This was
invisible to source review and to a single-index probe; only the real compile log
showed it (job 5924411, fixed in 5924722).

Gates, job 5925433 on casper36, six interleaved runs H G G H H G, arms built in
job 5924722 from identical trees apart from these three files:

Output bit-identical. All six runs produced history SHA256
`9143cb696c5acad3d1209956038567a0176cf9749a91f268b36390e92b44bb4d`, which is also
the pinned baseline of stages 01 and 02 -- identical to the reference, not merely
self-consistent.

| metric | baseline (H) | candidate (G) | delta |
|---|---:|---:|---:|
| median step, rank 0 | 0.387800 s | 0.315240 s | **-18.711%** |
| 117-step window sum | 45.3664 s | 36.8769 s | **-18.713%** |

Largest within-arm span 0.005070 s against a 0.072560 s separation, so the result
is resolved by about 14x and the arms do not overlap. The two reductions agree
independently. These are rank-0 `Timing for main` values; do not splice them onto
the max-rank scale used in the stage 01/02 tables above.

The saving is roughly four times the planning prediction for this stage, and
exceeds the prediction for stages 03-05 combined. The likely cause is that the
per-call implicit `copyin` of the host-side forcing arrays was not free, so moving
the copy onto the device removed more than the host touch cost. That remains a
hypothesis: this build carries no `-DNOAHMP_PROFILE`, so the input-map, output-map
and driver components were not separated.

## 04 - state and output maps on the device (phase 18 N16)

`04_state_and_output_maps_on_device.patch`. Applies on top of 03 with `--fuzz=0 -p0` and touches the
same three files. It is the union of two changes that each lost when made alone:

* the phase-12 A2 change (`diagnostics/noahmp_a2_state_map_20260914/A2_rejected.patch`): the
  input-map copies of the Noah-MP state fields (SMOIS, SH2O, TSLB, SNOW, the snow layers, the
  ACC_* accumulators, ALBSOIL*, ...) move into the device forcing loop, with explicit `copyin`
  sections for the soil (`1:NSOIL`), snow (`-2:0`), combined (`-2:NSOIL`) and radiation (`1:2`)
  levels; measured alone +1.570% (job 5927524);
* the phase-17 NM change: the output map (`NoahmpIO -> WRF`) in one
  `!$acc parallel loop collapse(2) ... if(inputs_on_device)`; measured alone +0.902% (job 7552277).

Why together: these ~90 fields are Noah-MP state making a round trip every step (output map, then
the next call's input map), and a host copy pays only when the data's last writer AND next reader
are both device code. UVM fault attribution showed it directly (phase 18 N15, job 7609938): moving
the output map alone shifted the faults to the input map on the next call.

Committed together with the phase-17 candidate A in the tracked `phys/module_surface_driver.F`
(the six surface-driver host loops, including the post-call accumulation loop and the Q2 limiter).

Gates (phase 18, 4xA100 Derecho, palindrome A/Bs against the HEAD binary; track
`diagnostics/phase18_full_optimization_20260923/tracks/N16_noahmp_maps`, binary `00217eaf`):
whole-wrfout **byte-identical** to HEAD at 5, 2.5 and 1 km; same-arm repeats identical.

| case | mean step, HEAD | N16 | change |
|---|---:|---:|---:|
| 5 km 250x250x60 (job 7610758) | 0.17671 s | 0.16182 s | **-8.43%** |
| 2.5 km 500x500x60 (job 7610759) | 0.38521 s | 0.32684 s | **-15.15%** |
| 1 km 1000x1000x60 (job 7610888) | 1.2798 s | 1.0635 s | **-16.90%** |

Record: `project_docs/DEVELOPMENT_HISTORY.md` (phase 18 Noah-MP map steps).

## 05 - host readers on the device (phase 18b, HRD)

`05_host_readers_on_device.patch`. Applies on top of 04 with `--fuzz=0 -p0`; touches
`NoahmpWRFmainMod.F90` and `NoahmpGpuDriverMod.F90`:

* `NoahmpGpuRun`, zero-land tile (`ncol == 0`): `NoahmpGpuInputsToHost` is skipped when the inputs are
  device-resident. Under `-gpu=mem:managed` its ~50 `update host` directives are whole-domain
  prefetches whose pages the device map kernels fault straight back; host readers stay coherent.
  On the all-water real-case domains every tile takes this path every step.
* the input map's nine `ACC_*` accumulator copies and the per-column option loop (soil composition,
  MP_* precipitation, wetland, SNICAR fields) run as `if(inputs_on_device)` device loops, one kernel
  per option branch, optional arguments tested on the host.
* the 11 static-field copies before `NoahmpDriverInputMapInit` stay on the host:
  `NoahmpGpuCapable` reads XLAND/XICE/IVGTYP there.

Committed together with the tracked `phys/module_surface_driver.F` changes (the sfc-diagnostics
Q2/T2 loop and the no-irrigation RAINBL loop on the device; TH2 stays on a host loop because
device powf differs by 1 ULP).

Gates (4xA100 Derecho, palindrome A/Bs against N16 `00217eaf`; track
`diagnostics/phase18_full_optimization_20260923/tracks/HRD_readers`, v2 binary `22fb141a`):
whole-wrfout byte-identical to N16 at 5 and 2.5 km; with CDD (track `COMB_cdd_hrd`, `58cb4b49`)
byte-identical at 5, 2.5 and 1 km and over the 7-day 5 km run (43/43 files, job 7614661).

| case | N16 | HRD v2 | CDD + HRD |
|---|---:|---:|---:|
| 5 km (jobs 7614398 / 7614512) | 0.16210 s | 0.13731 s (-15.3%) | 0.13111 s (-19.4%) |
| 2.5 km (7614399 / 7614513) | 0.32777 s | 0.26503 s (-19.1%) | 0.26023 s (-20.8%) |
| 1 km (7614514) | 1.0651 s | - | 0.8313 s (-21.9%) |

Record: `project_docs/DEVELOPMENT_HISTORY.md` (phase 18b steps).

## 06 - host touches on the device (phase 19, NMHOST)

`06_phase19_host_touches_on_device.patch`. Applies on top of 05 with `--fuzz=0 -p0`; touches the
three WRF driver files. Once the Noah-MP IO is device resident (`NoahmpGpuResident`, a per-domain
mirror of `residency(d)%present` kept in `NoahmpGpuCapabilityMod`):
* the `NoahmpGpuCapable` land/ice/urban scan runs as a device OR-reduction (order independent,
  identical flags; `.not.(x >= 0)` keeps the host's NaN behaviour);
* the 11 per-step tile copies into `NoahmpIO` (IVGTYP ... SWDDIF) run as one device kernel;
* `NoahmpDriverPrepare` zeroes the ten `ACC_*` accumulators with `!$acc parallel loop ... if(dev)`.
These host touches migrated 3.7 MB (input map) and 2.2 MB (tile reset) of managed pages per launch.
A/B (phase 19, vs IPC): 5 km mean -5.5%, 2.5 km -4.3%, wrfout byte identical (jobs 7624240/41).
Installed as part of COMB2 (5 km -30.1%, 2.5 km -30.5%, 1 km -19.9% vs d548df21; 7-day 43/43
byte identical, job 7624864). Record: `diagnostics/phase19_idle_optimization_II_20260927/RESULTS.md`.

## 07 - runoff options on the device, VIC excluded (phase 20)

`07_runoff_options.patch`. Applies on top of 06 with `--fuzz=0 -p0`; 23 files. Built and gated as track
`diagnostics/phase20_noahmp_runoff_20260929/tracks/RUNOFF` (binary `37ca457d` + the VIC exclusion).

* `opt_runsrf` / `opt_runsub` 1, 2, 4, 5, 7, 8 (and `opt_infdv` 0-3) now run on the GPU; before, only 3/3
  did and everything else fell back to host Noah-MP. The generated Gpu clones already existed; the S4/S4c
  generators had pruned their calls and parameter copies. Restored: the runoff calls in
  `GpuSoilWaterMainMod` (host order), `!$acc routine seq` on 19 routines (fixed-size locals in
  `GpuGroundWaterTopModelMod`, `GpuShallowWaterTableMmfMod`), 13 parameter tables in the payload
  (BVIC/AXAJ/BXAJ/XXAJ/BBVIC/GDVIC/BDVIC/KLAT_FAC, TIMEAN/FSATMX/ROUS/CMIC, DRAIN_LAYER_OPT) and their
  copies in `GpuWaterVarInTransferMod`; capability envelope 1..8 in `NoahmpGpuCapable`.
* **VIC surface runoff (`opt_runsrf = 6`) stays on the CPU path** (new control in `NoahmpGpuCapable`): its
  upstream fp32 formula cancels ~10^6-fold, so the 1-ULP CUDA/host `powf` difference becomes a 10-100%
  runoff difference. Full reason: README.GPU.md section 5a.
* `NOAHMP_GPU_FORCE_HOST=1` (environment) forces the host path; used as the in-binary reference.
* Upstream fix, `NoahmpInitMainMod.F90`: `STEPWTD` was set only on cold start, so any restarted
  `opt_runsub = 5` (MMF) run divided by zero in `module_first_rk_step_part1`; now set outside the guard.
* Also needs the tracked `phys/Makefile` dependency line for `noahmp/src/GpuSoilWaterMainMod.o`.

Gates: all-water 5 km production case byte-identical to COMB2 in all 279 variables (job 7646129); 3/3 on
land byte-identical to production; GPU repeats byte-identical. 48 h on an all-land 5 km case against
pristine WRF 4.8.0 on 128 CPU ranks: every option within 1.26x of max(3/3 distance, its own 1-ULP chaos
floor) except VIC (UDROFF 2.27x). Record: `diagnostics/phase20_noahmp_runoff_20260929/RESULTS.md`.
In production `7f5b7c88` since 2026-10-01.

## 08 - opt_rad 1, 2, 3 on the device (phase 20)

`08_opt_rad_1_2_3.patch`. Applies on top of 07 with `--fuzz=0 -p0`; one line in `NoahmpGpuCapable`
(`IOPT_RAD /= 3` -> `IOPT_RAD < 1 .or. IOPT_RAD > 3`). The device two-stream routine
(`GpuCanopyRadiationTwoStreamMod`) already carried the opt_rad 1 and 2 branches and every parameter they read
(RC, HVT, HVB, DEN tables) was already in the payload; only the capability envelope excluded them.
Track `diagnostics/phase20_noahmp_runoff_20260929/tracks/RAD`, binary `d5c1a4c7`.

Gates: all-water 5 km byte-identical to production (279 variables, job 7657237); opt_rad = 3 byte-identical to
the stage-07 build; opt_rad = 1 and Stefan's configuration (opt_rad = 1 + MMF 5/5) GPU repeats byte-identical;
opt_rad 1 / 2 run on the device (they differ from the forced-host path) with the same one-step GPU-vs-host
level as the accepted opt_rad = 3 (TSK <= 251 vs 264 ULP; FSA <= 0.06 W m-2 against a 141-172 W m-2 option
effect) (job 7657235/7657236). 48 h against pristine WRF 4.8.0 on 128 CPU ranks: every atmosphere/flux
field passes; opt_rad 2 passes every field; opt_rad 1 worst UDROFF 1.38x its chaos floor, Stefan's configuration
worst RECH 1.47x (4e-5 of the option effect). Record: phase-20 RESULTS.md.

## 09 - soil and snow options on the device (phase 20)

`09_soil_snow_options.patch`. Applies on top of 08 with `--fuzz=0 -p0`; only `NoahmpGpuDriverMod.F90`.
Seven capability lines in `NoahmpGpuCapable` widen to `opt_tksno` 1-5, `opt_btr` 1-3, `opt_inf` 1-2,
`opt_stc` 1-3, `opt_gla` 1-2, `opt_rsf` 1-4, `opt_snf` 1-5 (each the full upstream range). The generated Gpu
clones already carried every branch (50 option tests, one-for-one with host; arithmetic identical apart from
the SoA column index), the called routines (`SoilDiffusivityConductivityOpt2` for opt_inf 2) and the forcing
inputs (MP_SNOW/GRAUP/HAIL for opt_snf 4); the per-column option values come from the unchanged
`GpuConfigVarInTransferMod`. The patch also adds the seven values to the column-configuration cache key
(they are fixed for a run, so this never fires; it adds no arithmetic). Track
`diagnostics/phase20_noahmp_runoff_20260929/tracks/OPTS`, binary `d219e42b`.

Gates: all-water 5 km byte-identical to production COMB2 (job 7664529); defaults on land byte-identical to the
stage-08 build `d5c1a4c7`; all 17 new values GPU repeats byte-identical; each differs from the forced-host
path at the default's one-step level (TSK 251-319 vs 251 ULP) (job 7664530, record
`records/opts_one_step_7664530.txt`). Not covered by the one-step case (July, no precipitation in the step,
no frozen soil, no glacier columns): opt_snf 2-5 and opt_gla 2 are inert there, opt_inf 2 changes only RUNSB.
**No 48 h accuracy test against CPU WRF was run for stage 09** (future work: README.GPU.md, "Noah-MP on the GPU", future work).

Stages 07-09 are in production `7f5b7c88` (2026-10-01): B10 `65f32017` + these sources, byte identical to `65f32017`
on the 5 km water case and on land with default options (`diagnostics/phase20_noahmp_runoff_20260929/records/install_7f5b7c88.txt`).

## 10 - urban and glacier columns on the GPU (phase 22)

`10_urban_glacier_on_gpu.patch`. Applies on top of 09 with `--fuzz=0 -p0`; 31 Noah-MP files (the `phys/Makefile`
dependency lines of the same change are committed in the repository, not carried here). Before it,
`NoahmpGpuCapable` refused the GPU path for any tile with an urban (USGS 1) or glacier (USGS 24) column, and that rank
ran all its land columns through the host loop (half-land coastal case 5-12x slower). Restores urban VegType/FlagUrban,
SoilHeatCapacity and urban soil-moisture limits in the GPU in-transfers; glacier dispatch (IndicatorIceSfc, 263.15 K cap,
NoahmpMainGlacier); 35 glacier routines `routine seq`; payload fields; removes the four rejections. Track
`diagnostics/coast_land_perf_20261002/tracks/URBAN`, binary cdec3cf4. Gates: ocean and coastal-without-urban byte
identical to faa3ab67; coastal and glacier repeats identical; step 1 GPU urban vs host fallback TSK 0 ULP, HFX <= 4 ULP;
glacier identical (`diagnostics/coast_land_perf_20261002/RESULT.md`).

## 11 - land driver costs and no device malloc (phase 22)

`11_land_driver_and_no_device_malloc.patch`. Applies on top of 10; 5 files.
- `NoahmpGpuDriverMod.F90` (03_percol_cost v2, runtime mask `WRF_P22_OPT`, default 31 = all on): skip
  `NoahmpGpuUpdateRequiredOutputs` on the device-input path (whole-domain `update self` prefetches that the output-map
  kernel faulted back, ~27 ms/step on every rank with land at 1 km); status reset/scan, XLAT/IVGTYP/ISLTYP cache check and
  the XLAND/XICE mask check on the device; skip the duplicate `NoahmpGpuResetTileAccumulators`.
- `GpuWaterMainMod.F90`, `GpuSoilWaterTranspirationMod.F90`, `GpuWaterMainGlacierMod.F90`, `GpuSurfaceAlbedoGlacierMod.F90`:
  strided array-section statements on the SoA arrays rewritten as explicit loops. In `routine seq` code nvfortran built a
  device-heap temporary (malloc/free) per column per call; device malloc serializes on a GPU-wide lock. Column kernel
  118.6 -> 8.1 ms for 123k columns on one A100. The companion repository change `phys/module_sf_noahlsm.F` (TRANSP
  `GX(NROOT)` -> `GX(NSOLD)`) removes the last device malloc: the installed device code has none (nvdisasm).
Gates: byte identical to cdec3cf4 on ocean, coastal, glacier and Noah LSM (sf_surface_physics 2) cases, repeats identical.
Coastal case: 1 km 8 A100 0.3905 -> 0.2253 s/step (1.82x 8 CPU nodes), land penalty +56..80% -> +3.5..5.4%.
Record: `diagnostics/phase22_land_performance_20261003/PHASE22.md`, `06_combined/RESULT.md`.

## 12 - sea-ice columns on the GPU (phase 31)

`12_seaice_columns_on_gpu.patch`. Applies on top of 11 with `--fuzz=0 -p0`; 2 files. `NoahmpGpuCapable` refused the GPU
path for any tile with a sea-ice column (`XICE >= XICE_THRESHOLD`; `control: seaice_column`, `envelope: domain.has_seaice`),
and that rank ran all its land columns through the host loop. The two rejections are removed: `NoahmpBuildColumnList`
already skips sea-ice columns exactly as the host loop does, the sea-ice writes (`ICE`, `SH2O`, `LAI`) stay in the host
`NoahmpDriverPrepareOcean` on both paths and reach the whole-tile output map through managed memory, and `NoahmpIO%ICE` is
overwritten (`IndicatorIceSfc` = -1/0) before any physics read; `seaice_noah` is unchanged. `NoahmpDriverMainMod.F90`:
comment only. WUS ERA5 2013 cases (domains to 70/87 N): 9 km 4 A100 2.237 -> 0.450 s/step, 45 km 2 A100 0.560 -> 0.310.
Gates: no-sea-ice cases byte identical to 0493240f; repeats identical; NOAHMP_GPU_FORCE_HOST=1 byte identical; the ice
tile's land cells match the GPU result of the same cells on an ice-free tile (1x4 decomposition). Record:
`diagnostics/phase31_seaice_20261009/README.md`.

## 13 - output map after a host replay (phase 34)

`13_host_replay_output_map.patch`. Applies on top of 12 with `--fuzz=0 -p0`; 1 file. When a GPU column returns a
non-OK status (for example code 101, glacier melted), `NoahmpGpuRun` recomputes it on the host and then
`NoahmpGpuResidencyFinalize` deletes `NoahmpIO` from the device (the `.not. handled` path of `NoahmpDriverMain` does the
same). `inputs_on_device` was not updated, so the output map in `NoahmpWRFmainMod.F90`
(`present(NoahmpIO) if(inputs_on_device)`) aborted with "data in PRESENT clause was not found on device: name=noahmpio"
(EC-Earth3 6 km 30-day run 7781832, day 28.86). After `NoahmpDriverMain` the flag is now ANDed with
`NoahmpGpuResident(NoahmpIO)`: the output map of that step runs on the host, the next step re-enters residency.
Gates (track 7b3ebae9): forced host replay (test-only hook) reproduces the abort without the fix and completes with it;
replayed columns differ from the GPU result by <= 2.7e-5 relative, every other column bit identical; without a replay
byte identical to d2f854ed (5 km set, 1 km 8 A100, ocean 7-day 43/43, coastal 7-day 37/37). Record:
`diagnostics/phase34_noahmp_replay_20261010/README.md`.

## 14 - sea-ice prepare on the device (phase 38)

`14_seaice_prepare_on_device.patch`. Applies on top of 13 with `--fuzz=0 -p0`; 1 file (`NoahmpDriverMainMod.F90`).
`NoahmpDriverPrepareOcean` ran the sea-ice test (`XICE >= XICE_THRESHOLD`) and the sea-ice `SH2O`/`LAI` writes on the
host every step. `XICE` was last written by the device input map, so the host loop faulted its managed pages back each
step. From step 2, when `NoahmpIO` is device resident (`NoahmpGpuResident`), the same test and the same constant stores
run in one device loop (`reduction(+:nice)` sets `ICE = 1`); the `I`/`J` cursors end as the host loop leaves them.
Step 1 and the non-resident path keep the host loop. Part of phase 38 track V3 (small CPU-fault fixes) and of the
installed combination C1. Gates: wrfout byte identical to 54f923a7 (TH2 aside, which another C1 file changes) on the 5 km
set, WUS 45 km (sea-ice tile) and 9 km, 1 km ocean/coastal, CONUS 6 km, ocean 7-day 43/43, coastal 7-day 37/37. Record:
`diagnostics/phase38_conus_followup_20261012/small/RESULTS.md`, `combined/RESULTS.md`.

## 15 - WRF-Hydro exchange on the device (phase 49)

`15_wrf_hydro_exchange_on_gpu.patch`. Applies on top of 14 with `--fuzz=0 -p0`; 4 files in `drivers/wrf/`
(`NoahmpGpuDriverMod.F90`, `NoahmpWRFmainMod.F90`, `GpuWaterVarInTransferMod.F90`, `GpuWaterVarOutTransferMod.F90`).
In a `WRF_HYDRO` build `NoahmpGpuCapable` refused the GPU path (`control: wrf_hydro`), so every Noah-MP call ran on the
host. All changes are under `#ifdef WRF_HYDRO`: the two refusals are compiled out; the GPU column transfers read
`ZWATBLE2D`/`sfcheadrt` and write `infxsrt`/`soldrain`/`qtiledrain` with the statements and order of the host
`WaterVarInTransferMod.F90`/`WaterVarOutTransferMod.F90`; the host loop that copies the five hydro arrays into
`NoahmpIO` is a device loop when the IO is resident; the five arrays join the residency set (enter/exit data, host and
device updates). A build without `WRF_HYDRO` compiles the same code as stage 14: production `f01e2f83` (stage 15
applied) is byte identical to the phase 44 build on the 5 km set and the ocean/coastal 7-day runs. Under `WRF_HYDRO`,
Noah-MP on the GPU differs from the host path by the device libm (gated GPU-vs-GPU, as for stages 01-14); repeat runs
are byte identical; synthetic coastal 5 km case, 4 A100: 0.5026 -> 0.2216 s/step from this stage alone (hydro routing
on the host in both). Record: `diagnostics/phase49_wrfhydro_20261020/tracks/PORT/{RESULT.md,notes/HYDNMP.md}`.
