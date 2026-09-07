FAILED: G3 retains 13 G1-envelope excesses and lacks device sea-ice list-exclusion coverage.

W7b closes G2 and completes the requested diagnoses. The proposed uninitialized-device-copy-back mechanism is refuted for these 13 fields in the observed fixtures. Eight excesses have a demonstrated mechanism: five forcing diagnostics reflect changing coupled WRF inputs, LAI/XSAI differ through opposite FMA choices, and the ZNT excess enters Noah-MP from WRF over open water. The initiating target operation for the other five physical outputs remains unresolved; their excesses remain findings.

Carried forward unchanged: **W5B PASS**, with the named generated exclusions `phys/module_mp_wsm6.f90` and `phys/module_surface_driver.f90`; **G2 relink discipline PASS in P and G**; **G3 null, HOST fallback, pure water and pure sea-ice controls PASS, byte-identical in both 1x2 and 2x2**; the exercise executes **159,201 device land columns per step, 3,184,020 column-steps** in each decomposition. Those gates were not rerun. The new observer runs below address the requested mixed-mask and field-writing questions. Original W7/W6D reports and comparison tables remain intact.

The `set_timekeeping.o` path-length proof is **PASS**. [path_proof.py](w7b/path_proof.py) copies the original W5 and W7 `.F` and generated `.inc` inputs into fresh scratch directories. It reruns the recorded sed → cpp → standard.exe → cpp preprocessing chain and the original compiler/flags, directing module output into fresh scratch. No generated source or object is normalized for comparison. A and B have different names with equal length; C is a deliberately three-character-longer control.

| Build | Input provenance | Include-path length | `.text` bytes | Raw comparison |
| --- | --- | ---: | ---: | --- |
| A | Original W5 inputs | 103 | 73,240 | Identical to original W5 `.text` |
| B | Original W7 baseline inputs | 103 | 73,240 | **Identical to A: zero differing bytes** |
| C | Original W7 baseline inputs | 106 | 73,240 | Identical to original W7 `.text`; 196 bytes differ from A/B |

A directory: `/glade/derecho/scratch/fzhao/tmp/w7bp.api36uql/AAAAAAAAAAAAAAAAAAAAAAAAA`. B directory: `/glade/derecho/scratch/fzhao/tmp/w7bp.api36uql/BBBBBBBBBBBBBBBBBBBBBBBBB`. The appended `/inc/set_timekeeping_alarms.inc` paths are both 103 characters. A/B `.text` SHA-256: `127908c6fba2a6d3bd8b61168d399d1bb6434effa8dc6fc100326cd2e405132a`. GNU objcopy independently extracts exactly the same section bytes as the ELF parser.

C reproduces **all 196 original byte offsets**, with every change **103 → 106**. These are the immediate hidden Fortran character-length arguments for the absolute include filename passed to `wrf_check_error`. For example, the immediate at section offset `0x1472` belongs to `movq $0x67,(%rsp)` at `0x146e`, immediately before that call; the longer path gives `$0x6a`. The path-string data and full object hashes still differ, as expected. [Proof, input hashes and all offsets](w7b/path_runs/5832281.casper-pbs/proof.json), [A disassembly](w7b/path_runs/5832281.casper-pbs/A.asm), [C disassembly](w7b/path_runs/5832281.casper-pbs/C.asm).

**Corrected G2: discipline PASS; common `.text` equality PASS modulo the intended dispatcher change and the named, experimentally demonstrated absolute-include-path character-length artifact.** The original 582/584 raw matches are preserved. Of the two differences, the dispatcher is intended and the timekeeping difference is now demonstrated. Both controlled P/G executables already use the identical W5 timekeeping member; the proof builds replace neither executable.

The `fix4_mix` zero-difference result belongs to **1x2 only**. The final retained W7 table records **0 differing variables in 1x2 and 74 in 2x2**. [audit_sources.py](w7b/audit_sources.py) re-reads the exact G2 executable’s retained GDB logs and CUDA launch records; [mixed_dispatch.json](w7b/mixed_dispatch.json) pins them. The new trace independently measures the tile masks on every call:

| Decomposition / rank | Land | Open water | Sea ice | `NoahmpGpuCapable` | Packed land columns | Noah-MP timestep launches / 20 steps |
| --- | ---: | ---: | ---: | --- | ---: | ---: |
| 1x2 / 0 | 1650 | 1650 | 1650 | false | 0 (not constructed) | 0 |
| 1x2 / 1 | 1617 | 1617 | 1617 | false | 0 (not constructed) | 0 |
| 2x2 / 0 | 1650 | 850 | 0 | true | 1650 | 20 |
| 2x2 / 1 | 0 | 800 | 1650 | false | 0 (not constructed) | 0 |
| 2x2 / 2 | 1617 | 833 | 0 | true | 1617 | 20 |
| 2x2 / 3 | 0 | 784 | 1617 | false | 0 (not constructed) | 0 |

The predicate scans the whole tile, sets `has_seaice` when `XICE >= XICE_THRESHOLD` (or `SEAICE > 0`), and returns false at `if (has_seaice .eqv. .true.) return`. The dispatcher calls the HOST loop when false, before `NoahmpBuildColumnList` can run. Thus **1x2 takes HOST on all 40 tile calls, constructs no packed list and launches no Noah-MP device timestep kernel**. Its exactness is a fallback observation and **cannot count as a device mask test**. [Predicate](w7b/source_evidence/NoahmpGpuDriverMod.F90), [dispatcher](w7b/source_evidence/NoahmpDriverMainMod.F90).

In **2x2**, ranks 0/2 pack **1,650 + 1,617 = 3,267 land columns per step**, giving **65,340 device column-steps**, and each launches 20 timestep kernels. Their tiles also contain **850 + 833 = 1,683 excluded open-water columns per step**. The other ranks make 40 HOST calls. This establishes active land/open-water packing coverage. **The device list builder’s sea-ice exclusion rule is untested: every tile containing sea ice is rejected by capability first.** The mixed fixture therefore supplies partial device-mask coverage, with a material sea-ice coverage gap. No mask, capability flag or fixture was changed to bypass it.

The written/returned matrix below is derived from the **actual W5 build sources** and their wrapper/init assignments, with hashes and exact statements in [written_returned_matrix.tsv](w7b/written_returned_matrix.tsv) and [source_audit.json](w7b/source_audit.json). E, F, C and W refer respectively to the GPU Energy, Forcing, Config and Water `VarOutTransferMod` source copies under [source_evidence](w7b/source_evidence/). Every assignment runs for each **packed land column with clean status**. No row has a device output assignment for excluded water or sea ice. A sea-ice-rejected tile executes no ordinary GPU return at all. All rows are in the 162-field, whole-allocated-array `update self` set; all also have first-entry `copyin`.

| Field | Device assignment (source line) | Written on clean packed land | Written on excluded water / sea ice | Ordinary H2D of this output array | Returned |
| --- | --- | --- | --- | --- | --- |
| `chleafxy` | [E:116](w7b/source_evidence/GpuEnergyVarOutTransferMod.F90), leaf exchange coefficient | Yes | No / No | No; output only | Yes |
| `chucxy` | [E:117](w7b/source_evidence/GpuEnergyVarOutTransferMod.F90), under-canopy exchange coefficient | Yes | No / No | No; output only | Yes |
| `edirxy` | [W:75](w7b/source_evidence/GpuWaterVarOutTransferMod.F90), net ground evaporation | Yes | No / No | No; output only | Yes |
| `evgxy` | [E:72](w7b/source_evidence/GpuEnergyVarOutTransferMod.F90), vegetated-ground latent heat | Yes | No / No | No; output only | Yes |
| `forcplsm` | [F:42](w7b/source_evidence/GpuForcingVarOutTransferMod.F90), reference air pressure | Yes | No / No | No; output only | Yes |
| `forcqlsm` | [F:41](w7b/source_evidence/GpuForcingVarOutTransferMod.F90), reference specific humidity | Yes | No / No | No; output only | Yes |
| `forctlsm` | [F:40](w7b/source_evidence/GpuForcingVarOutTransferMod.F90), reference air temperature | Yes | No / No | No; output only | Yes |
| `forcwlsm` | [F:43](w7b/source_evidence/GpuForcingVarOutTransferMod.F90), sqrt(east wind² + north wind²) | Yes | No / No | No; output only | Yes |
| `forczlsm` | [C:48](w7b/source_evidence/GpuConfigVarOutTransferMod.F90), reference height | Yes | No / No | No; output only | Yes |
| `lai` | [E:99](w7b/source_evidence/GpuEnergyVarOutTransferMod.F90), leaf area index | Yes | No / No | Yes, each step | Yes |
| `qsnfroxy` | [W:84](w7b/source_evidence/GpuWaterVarOutTransferMod.F90), snow-surface frost | Yes | No / No | No; output only | Yes |
| `xsaixy` | [E:100](w7b/source_evidence/GpuEnergyVarOutTransferMod.F90), stem area index | Yes | No / No | Yes, each step | Yes |
| `znt` | [E:103](w7b/source_evidence/GpuEnergyVarOutTransferMod.F90), surface momentum roughness | Yes | No / No | Yes, each step | Yes |

**Returned but not device-written for some columns: all 13 named fields, at excluded columns.** This is not uninitialized device allocation: all 13 enter through `copyin`. The ten output-only fields are initialized on the host to the defined sentinel **−9999.0**, are not overwritten by WRF’s input mapping or the ocean preparation, and retain that initialized value on excluded open water. `lai`, `xsaixy` and `znt` instead receive current WRF values and whole-array H2D each step, after host mask preparation and before the land kernel. `qsnfroxy` is explicitly reset to zero before its snow conditional; the exchange/latent-heat states are initialized before the vegetation branch. Their output transfers execute even when the corresponding physical branch is inactive.

Across the entire 162-field returned set, **`smoiseq` is the sole field with no device assignment anywhere** in the driver/output-transfer scan. Its wrapper input at line 686 and H2D at driver line 2113 precede its echo return at line 2162 and WRF export at line 824. It is initialized/refreshed data, not unwritten device allocation. The observation also checks its first soil level on the mixed tile; other levels’ preservation is supported here by the full-array source transfer, not by an added level-by-level trace.

The new [read-only observer](w7b/W7BTraceMod.F90) surrounds the original dispatcher object using linker wrapping. Only the observer was compiled; no physics object, original archive, fixture or physics/code-generation flag was changed. It reads all tile columns immediately before and after each of 20 calls in `fix4_mix_1x2`, `fix4_mix_2x2`, `exercise_399_1x2`, `exercise_399_2x2` and `fix4_snow_1x2`, in both P and G. **All ten initial inputs and all ten full 308-variable history files match the retained unobserved runs byte-for-byte.** [Commands and result manifest](w7b/trace_runs/5832396.casper-pbs/summary.json), [runner](w7b/run_trace.py).

On the GPU-active mixed tiles, **every one of the 13 fields preserves its incoming host bits across all 33,660 excluded open-water column-steps**. The ten output-only fields remain exactly −9999; LAI/XSAI/ZNT retain the current input. There are zero unexpected pre/post changes, including at the water ZNT discrepancy. [All masked checks](w7b/final_findings.json), [per-field/per-step analysis](w7b/trace_runs/5832396.casper-pbs/analysis.json). Together with complete forcing reconstruction on every land column below, this refutes the proposed missing-column/uninitialized-copy-back mechanism for these fields and runs. G1’s dropped-land-column `forcplsm` detector remains valid: dropping a required land column would omit its forcing-diagnostic assignment; these observations reconstruct that assignment for every observed land column.

The five `forc*lsm` arrays are **output diagnostics of the forcing consumed by Noah-MP**, declared `INTENT(OUT)` by the WRF wrapper. The actual inputs are `T_PHY`, `QV_CURR`, `U_PHY`, `V_PHY`, `P8W` and `DZ8W`. The original CPU and GPU transfer routines explicitly write:

| Diagnostic | Expression from incoming IO | First P/G difference on active land |
| --- | --- | ---: |
| `forctlsm` | `T_PHY(i,1,j)` | step 2 |
| `forcqlsm` | `QV_CURR / (1 + QV_CURR)` | step 2 |
| `forcplsm` | `(P8W(kts) + P8W(kts+1)) * 0.5` | step 3 |
| `forcwlsm` | `sqrt(FMA(v,v,round32(u*u)))` with the retained codegen | step 2 |
| `forczlsm` | `DZ8W(i,1,j) * 0.5` | step 2 |

In both exercise decompositions, mixed 2x2 and snow, the corresponding incoming WRF fields already differ on exactly those first steps. Step-1 atmospheric inputs and forcing diagnostics match; physical flux/exchange outputs begin differing in step 1. All seven traced atmospheric input slices remain bit-identical before/after each individual Noah-MP call in both arms. This establishes propagation through the separately evolving coupled WRF atmosphere. It does not identify the particular flux operation that first causes that atmospheric drift. [Timeline](w7b/trace_runs/5832396.casper-pbs/timeline.tsv), [Forcing input source](w7b/source_evidence/GpuForcingVarInTransferMod.F90).

**All five diagnostics reconstruct exactly for 6,694,740 land column-steps per arm, per field.** The initial separate-square wind reconstruction failed in both arms, with residuals up to 9.31322574615e−10; those failures remain in [analysis.log](w7b/trace_runs/5832396.casper-pbs/analysis.log). The retained host object uses `vmulss` → `vfmadd231ss` → `vsqrtss`, and device PTX uses the same rounded east-square plus fused north-square, then `sqrt.rn`. Explicit `fmaf`/`sqrtf` reconstruct every wind value with zero mismatches. [Host instructions](w7b/host_forcing.asm), [device PTX](w7b/device_forcing_definition.ptx), [device machine instructions](w7b/device_math.sass), [independent reconstruction](w7b/reconstruct_math.c), [results](w7b/mechanism_reconstruction.json). No error threshold is used. G1 supplies matched forcing to its standalone trajectories; its zero forcing-diagnostic envelope does not represent the changing inputs measured here. The original excess rows are retained.

For **LAI and XSAI**, the active WRF land is vegetation class **18**, with `dveg=4`, matching monthly tables, latitude and calendar inputs between arms. Monthly interpolation recomputes both fields. Let R denote binary32 rounding, w1/w2 the interpolation weights and t1/t2 the table entries:

```text
P host: R(FMA(w2, t2, R(w1*t1)))
G device: R(FMA(w1, t1, R(w2*t2)))
```

Host instructions at `0x128/0x130` and `0x143/0x149` multiply the first-month term, then fuse the second; device PTX multiplies the second-month term, then fuses the first. The unchanged source expression permits these opposite contraction choices. The C reconstruction matches **all 6,694,740 values per arm for each field**, using the observed host path on capability-false tiles. [Host disassembly](w7b/host_phenology.asm), [device PTX](w7b/device_phenology_definition.ptx), [captured-table reconstruction and points](w7b/mechanism_reconstruction.json). At exercise step 20, the exact reconstructed P/G values are LAI **0.20000001788139343 / 0.20000000298023224** and XSAI **0.3499993085861206 / 0.3499992787837982**. These reproduce the two original G3 maxima. G1 used no-FMA physics and different fixtures; W7b changes neither codegen nor the original comparison.

For **ZNT**, the retained final maximum is at **(i=45,j=71), step 20, mixed 2x2, rank 2**, an excluded open-water column (`XLAND=2`, `XICE=0`). P receives and returns **3.8605598092544824e-05 m**; G receives and returns **3.860551805701107e-05 m**. Their **8.003553375601768e−11 m** difference is already present on entry and survives unchanged. Land ZNT remains exact throughout the trace. The selected surface-layer scheme is `sf_sfclay_physics=1` (SFCLAYREV); its water branch writes wind-dependent roughness before the land-surface call, including `czo*ust*ust/g + 0.11*1.5e−5/ust`. [Exact point](w7b/final_findings.json), [surface-layer writer](w7b/source_evidence/sf_sfclayrev.F90), [scheme enum](w7b/source_evidence/module_state_description.f90). This is coupled upstream water roughness, preserved by Noah-MP’s echo/H2D/return path. The new all-call trace also sees a larger intermediate ZNT difference, **1.2732925824820995e−10 m at step 18**; it is retained separately from the original two-record history maximum.

For the remaining five fields, the immediate writers are physical calculations: `chleafxy` receives the completed leaf-exchange coefficient; `chucxy` receives `1 / ResistanceShUndCan`; `evgxy` receives the vegetated-ground latent heat solve; `edirxy` receives positive ground vaporization minus condensation, derived from ground latent heat divided by latent heat of vaporization; `qsnfroxy` is zero without snow and receives ground condensation when snow is present. [Vegetated energy calculation](w7b/source_evidence/GpuSurfaceEnergyFluxVegetatedMod.F90), [water calculation](w7b/source_evidence/GpuWaterMainMod.F90). Their assignments exist on every successful packed land column, and the dry/snow branch outputs are defined. The trace localizes the differences to physical output generation—step 1 for CHUC/EDIR/EVG, CHLEAF step 1 in the exercise and step 7 in snow, QSNFRO step 1 in snow—followed by coupled evolution. **A unique initiating instruction and a matched WRF sensitivity explanation for their excess amplitudes have not been proved.** W6D’s observed canopy stopping differences remain context, not a substitute attribution for these WRF runs.

The 13 original history maxima remain unchanged:

| Field | Original G3 max_abs | Diagnosis / remaining attribution |
| --- | ---: | --- |
| `chleafxy` | 0.000251349061728 | Written physical output; initiating target operation unresolved |
| `chucxy` | 9.89439431578e-05 | Written physical output; initiating target operation unresolved |
| `edirxy` | 4.48944774689e-08 | Written physical output; initiating target operation unresolved |
| `evgxy` | 0.112703323364 | Written physical output; initiating target operation unresolved |
| `forcplsm` | 0.28125 | Coupled incoming atmospheric forcing; exact reconstruction |
| `forcqlsm` | 2.23517417908e-08 | Coupled incoming atmospheric forcing; exact reconstruction |
| `forctlsm` | 0.00030517578125 | Coupled incoming atmospheric forcing; exact reconstruction |
| `forcwlsm` | 2.68444418907e-05 | Coupled incoming atmospheric forcing; exact reconstruction |
| `forczlsm` | 7.62939453125e-06 | Coupled incoming atmospheric forcing; exact reconstruction |
| `lai` | 1.49011611938e-08 | Opposite FMA contractions; exact reconstruction |
| `qsnfroxy` | 8.18545231596e-12 | Written physical output; initiating target operation unresolved |
| `xsaixy` | 2.98023223877e-08 | Opposite FMA contractions; exact reconstruction |
| `znt` | 8.0035533756e-11 | Incoming open-water roughness; exact preservation |

**Corrected G3: exact controls PASS unchanged; active land/open-water packing demonstrated in mixed 2x2; mixed 1x2 supplies HOST-fallback coverage only; device sea-ice list exclusion UNVERIFIED. Overall G3 remains FAILED under its existing numerical criterion, with all 13 excess rows retained.** Eight mechanisms are now demonstrated, and the proposed unwritten-memory explanation is refuted for this set and observation window. No tolerance, altered fixture or physics flag was introduced. The five unresolved physical-output attributions prevent claiming that all G3 anomalies are explained or accepted.

PBS jobs and nodes are grounded in [pbs_records.txt](w7b/pbs_records.txt):

| Job | Node | Purpose | PBS exit |
| --- | --- | --- | ---: |
| 5832281.casper-pbs | casper36 | Equal-length rebuilds and +3-character control | 0 |
| 5832388.casper-pbs | casper28 | Initial observer preparation; link failed before any model run | 1 |
| 5832396.casper-pbs | casper28 | Final read-only P/G observation, ten runs | 0 |
| 5832182.casper-pbs (carried) | casper30 | Original exact-G2 GDB/CUDA dispatch evidence, re-read in W7b | 0 |

The failed observer preparation left an unresolved original-driver reference because its wrapper object followed the archive. Moving the wrapper **argument before the archive in the new diagnostic link command** fixes resolution; no file was moved and no original object was edited. The failed log and command remain at `/glade/derecho/scratch/fzhao/tmp/w7bt.jacvq_td/link_P.log` and `link_P.command.json`. Model jobs requested `-A WYOM0247`, `casper`, `v100_32gb` and launched through `noahmp_port/gpu_bind_pbs.sh` (the required `../gpu_bind_pbs.sh` from w7_gates). The path proof is compile-only. Final verification rehashes **204 consumed original inputs/objects/libraries/source files: failures=[]**. [Input verification](w7b/input_verification.json). All writes are in noahmp_port or authorized scratch; diagnostic commands deleted, renamed or moved no files.

Commands producing the principal evidence, run from `diagnostics/noahmp_port` (PBS submissions from `w7_gates/w7b`):

```bash
/opt/pbs/bin/qsub path_proof.pbs                    # 5832281
/opt/pbs/bin/qsub run_trace.pbs                     # 5832388, failed link
/opt/pbs/bin/qsub run_trace.pbs                     # 5832396, final observer
PYTHONDONTWRITEBYTECODE=1 python3 w7_gates/w7b/audit_sources.py
PYTHONDONTWRITEBYTECODE=1 /glade/work/fzhao/conda-envs/export_data/bin/python \
  w7_gates/w7b/analyze_trace.py 5832396.casper-pbs
gcc -O2 -ffp-contract=off -shared -fPIC w7_gates/w7b/reconstruct_math.c \
  -lm -o w7_gates/w7b/reconstruct_math.so
PYTHONDONTWRITEBYTECODE=1 /glade/work/fzhao/conda-envs/export_data/bin/python \
  w7_gates/w7b/reconstruct_mechanisms.py
PYTHONDONTWRITEBYTECODE=1 /glade/work/fzhao/conda-envs/export_data/bin/python \
  w7_gates/w7b/finalize_evidence.py
```

What remains unverified:

- A capable device tile containing sea ice, and execution of the list builder’s sea-ice skip branch. The current predicate precludes it; 1x2 exactness does not close this gap.
- The initiating target operation and matched coupled-WRF sensitivity for `chleafxy`, `chucxy`, `edirxy`, `evgxy` and `qsnfroxy`; the precise causal chain from their first differences to each later atmospheric maximum. No new WRF perturbation control or iteration-residual probe was run.
- Changing masks/list rebuilds, changing allocation/IO owners, multiple tiles/domains per rank, and non-clean-status replay. Full allocated halos were not traced; the runtime no-clobber observation covers physical tile columns. Static full-array initialization/refresh is distinguished from that runtime observation.
- The seven G1 arrays absent from the WRF history wrapper, W6D’s four precipitation-heat excesses, rare branches, longer horizons, and W8 timing/performance remain unverified as in W7/W6D. The dry WRF runs do not resolve the precipitation findings.
