PASS

W4c final residency pass, 2026-09-05. **`W4_AUDIT_STATUS=PASS`, exit 0, zero
findings.** This is a source audit of the staged driver, not a compiled or timed
GPU result. The accumulator criterion was wrong for WRF: the nine unconditional
exports at [W:833](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:833) through [W:841](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:841) require per-step host visibility.
The complete WRF output boundary is much larger than the standalone oracle.

**Per-step transfer result.** The production rank has 39,800 land columns but
44,944 allocated horizontal cells: `ims:ime=194:405`, `jms:jme=-4:207`, or
212 × 212, in [rsl.out.0001:10](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_baseline/results/target_5649134.casper-pbs/runs/runtime_b1_p2_profile_on/rsl.out.0001:10). Its land count is in [rsl.out.0001:29](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_baseline/results/target_5649134.casper-pbs/runs/runtime_b1_p2_profile_on/rsl.out.0001:29) and its
single-tile count in [rsl.out.0001:24](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_baseline/results/target_5649134.casper-pbs/runs/runtime_b1_p2_profile_on/rsl.out.0001:24). WRF assigns these memory bounds to the IO
allocation at [W:472](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:472) through [W:475](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:475). Whole-component directives copy those
allocated extents, including halos.

| IO payload per ordinary step per rank | Preserved W4b | W4c |
|---|---:|---:|
| Per-step D2H arrays | 167 | **162** |
| Bytes per allocated horizontal cell | 788 | **764** |
| **Bytes/step/rank at the actual production allocation** | **35,415,872** | **34,337,216** |
| Bytes at 39,800 horizontal cells, land-normalized comparison | 31,362,400 | 30,407,200 |
| Ordinary H2D arrays | 109 | 107 |
| H2D arrays including configuration refresh | 110 | 108 |
| Initial H2D arrays, once per domain residency | 201 | 201 |
| Normal-finalize D2H arrays | 168 | 168 |

The saving is **1,078,656 bytes/step/rank (3.0457%)** at the production allocation.
For any allocation with `Nxy=(ime-ims+1)*(jme-jms+1)`, the corresponding IO payload
is `788*Nxy` before and `764*Nxy` after. These counts exclude the separately
returned `status`, first-entry/finalize work, exceptional fallback transfers,
SoA managed-memory traffic, and runtime transfer overhead. They are source
payload volumes, not measured PCIe traffic or a speedup claim.

The shape accounting is 153/151 two-dimensional arrays before/after, 4/5 soil
arrays with four levels, three snow arrays with three levels, one snow/soil array
with seven levels, and 6/2 radiation arrays with two bands. `ISNOWXY` and `PGSXY`
are four-byte integers; the other entries use the default four-byte
`kind_noahmp` ([Machine.F90:18](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/utility/Machine.F90:18);
`configure.wrf:141` selects `-i4`). The unchanged dimension guards are at
[G:96](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:96), [G:97](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:97), [G:99](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:99). Each field's actual declaration and allocation line,
shape multiplier, and byte contribution are in
[d2h_classification.tsv](d2h_classification.tsv). A future double-precision build
needs a different byte calculation.

**Classification and the remaining readers.** For exactly the 167 preserved
W4b return fields:

| Class | Count |
|---|---:|
| `wrf_consumed_per_step` | **161** |
| `resident_only` | **6** |
| `final_only` | **0** |
| `unclassified` | **0** |

The complete `unclassified` list is **`[]`**. The six resident fields are
`albsfcdifxy`, `albsfcdirxy`, `albsnowdifxy`, `albsnowdirxy`, `radswdirfrac`,
`radswvisfrac`. They have no ordinary WRF wrapper, physics-scheme, history, or
restart reader. The bounded source scan covers 1,014 authoritative Fortran files
under `phys`, `share`, `dyn_em`, `frame`, and `main`, excluding alternate Noah-MP
model drivers and preprocessed `.tmp` copies. Every candidate reference and
source hash is retained in [w4c/audit_evidence.json](w4c/audit_evidence.json).
An unrecognized executable use becomes `unclassified` and requires a per-step
return; it is never silently treated as resident. `ForcingVarInitMod:50-51`
initializes the column's local forcing state, not an IO host reader; that
statement role is checked explicitly. The first incomplete classification and
its nonzero result remain in [w4c_initial_audit.log](w4c_initial_audit.log).

**All 161 original wrapper-consumed fields must remain under the requested
output-boundary rule.** Each is named with its exact RHS reader in the TSV.
They cover state at [W:759](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:759) through [W:843](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:843) and diagnostics at [W:879](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:879) through
[W:955](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:955). A whole-array D2H removal would violate that rule even if a downstream
WRF consumer were disabled or a particular option left a value unchanged.
Reaching roughly 17 or 20 arrays would require changing this host boundary or
accepting additional invariance exceptions; neither is part of this pass.
The frozen C6 TSV actually contains 20 IO oracle outputs plus separate status
([C6 contract](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/c6_transfer_contract.tsv:27)).

The complete output block contains **189** fields. Existing capability guards
exclude 27: two wetland fields, 20 SNICAR fields, and five WRF-Hydro fields.
[wrf_output_requirements.tsv](w4c/wrf_output_requirements.tsv) enumerates all 189,
with every reader, conditional guard, and exclusion proof. The audit derives
this inventory independently of the current driver's returns.

The supported set is **162**, including the additional `smoiseq` echo read at
[W:824](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:824) and supplied at [W:686](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:686). W4b had no D2H for it because the reachable
device code does not write it. Adding its update at [G:2162](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:2162) implements the
user's literal output-map equality; it corrects coverage under that stronger
rule, not a demonstrated stale-value defect in W4b. Thus `167 - 6 + 1 = 162`.

`acc_glaflwxy` was already absent from W4b's 167. It remains **final_only outside
that classification universe**, as required by [c7_persistent_mapping_contract.tsv:18](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/c7_persistent_mapping_contract.tsv:18) and the retained
copyout at [G:1080](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:1080). It is not an additional W4c saving.

**How the six fields remain coherent.** The four band-albedo arrays are internal
outputs written at [EnergyVarOutTransferMod.F90:148](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/EnergyVarOutTransferMod.F90:148), [EnergyVarOutTransferMod.F90:149](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/EnergyVarOutTransferMod.F90:149), [EnergyVarOutTransferMod.F90:150](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/EnergyVarOutTransferMod.F90:150), [EnergyVarOutTransferMod.F90:151](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/EnergyVarOutTransferMod.F90:151).
No WRF input transfer or output mapping reads them. Their existing normal-final
copyouts remain at [G:1082](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:1082) and [G:1083](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:1083).

The fractions are mutable internal feedback, initialized at [NoahmpIOVarInitMod.F90:707](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpIOVarInitMod.F90:707) and
[NoahmpIOVarInitMod.F90:708](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpIOVarInitMod.F90:708) and repaired by the existing physics at [AtmosForcingMod.F90:87](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/src/AtmosForcingMod.F90:87) and
[AtmosForcingMod.F90:93](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/src/AtmosForcingMod.F90:93). Both their ordinary D2H and their ordinary H2D were removed; keeping
the H2D would overwrite the repaired device value with stale host data.
`NoahmpGpuUpdateChangedInputs` now transfers precisely the 17 forcing fields
assigned by WRF ([G:2083](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:2083)). No physics or arithmetic was altered.

CPU fallback is the reader that prevents discarding the fractions altogether:
[ForcingVarInTransferMod.F90:66](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/ForcingVarInTransferMod.F90:66) and [ForcingVarInTransferMod.F90:67](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/ForcingVarInTransferMod.F90:67). After returning `status` at [G:1893](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:1893), a non-clean
column triggers the feedback return at [G:1899](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:1899), before `HostColumn` at
[G:1905](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:1905). Cleanup at [G:1911](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:1911) passes `feedback_current=.true.` so it cannot
overwrite replayed host feedback. Capability/packing fallback at [D:17](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpDriverMainMod.F90:17) and
[D:22](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpDriverMainMod.F90:22) instead uses the finalizer's feedback return at [G:1022](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:1022) before entering
the CPU driver. Normal finalization still copies both fractions at [G:1107](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:1107).
These are checked exceptional lifetime boundaries, not ordinary-step returns.
At the production allocation, their exceptional payload is 359,552 bytes.

The public finalizer remains caller-owned, as in W4b: its allocation owner must
call `NoahmpGpuResidencyFinalize(NoahmpIOdom(d))` before storage reuse or an
explicit final export. No normal WRF shutdown hook was installed; the existing
limitation is stated at [G:1135](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:1135). Without that call, mappings survive to process
exit and final-only exports are not materialized. The six internal fields have
no normal WRF export requiring that hook.

**Documented C7 deviations.** All 24 entire-run rows still undergo mapping
lifetime checks. The following **20 C7 rows** differ in cadence from the frozen
standalone contract. Each is justified by a WRF writer/reader or by the checked
resident-feedback handoff; none suppresses an unexplained missing transfer.

| C7 object / contract row | WRF deviation and source justification |
|---|---|
| `soil_update_steps` ([C7:6](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/c7_persistent_mapping_contract.tsv:6)) | Configuration H2D: host preparation computes it at [D:38](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpDriverMainMod.F90:38) and [D:39](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpDriverMainMod.F90:39); a changed value invalidates configuration at [G:1854](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:1854). The guarded refresh is at [G:1883](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:1883). |
| `yearlen` ([C7:7](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/c7_persistent_mapping_contract.tsv:7)) | Each-step H2D: host preparation recomputes Gregorian year length at [D:86](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpDriverMainMod.F90:86), [D:88](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpDriverMainMod.F90:88), [D:90](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpDriverMainMod.F90:90), [D:92](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpDriverMainMod.F90:92); the device dynamic-config readers are at [G:1951](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:1951) and [G:1952](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:1952). |
| `zsoil` ([C7:8](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/c7_persistent_mapping_contract.tsv:8)) | Configuration H2D: host preparation recomputes soil interfaces at [D:98](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpDriverMainMod.F90:98) and [D:100](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpDriverMainMod.F90:100); geometry comparison/refresh is at [G:1850](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:1850) and [G:1883](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:1883). |
| `acc_ssoilxy` ([C7:9](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/c7_persistent_mapping_contract.tsv:9)) | Each-step D2H: unconditional wrapper export at [W:833](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:833). Final-only copyout would leave the intermediate WRF array stale; the device reset and final copyout remain. |
| `acc_qinsurxy` ([C7:10](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/c7_persistent_mapping_contract.tsv:10)) | Each-step D2H: unconditional wrapper export at [W:834](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:834). Final-only copyout would leave the intermediate WRF array stale; the device reset and final copyout remain. |
| `acc_qsevaxy` ([C7:11](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/c7_persistent_mapping_contract.tsv:11)) | Each-step D2H: unconditional wrapper export at [W:835](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:835). Final-only copyout would leave the intermediate WRF array stale; the device reset and final copyout remain. |
| `acc_etranixy` ([C7:12](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/c7_persistent_mapping_contract.tsv:12)) | Each-step D2H: unconditional wrapper export at [W:836](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:836). Final-only copyout would leave the intermediate WRF array stale; the device reset and final copyout remain. |
| `acc_dwaterxy` ([C7:13](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/c7_persistent_mapping_contract.tsv:13)) | Each-step D2H: unconditional wrapper export at [W:837](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:837). Final-only copyout would leave the intermediate WRF array stale; the device reset and final copyout remain. |
| `acc_prcpxy` ([C7:14](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/c7_persistent_mapping_contract.tsv:14)) | Each-step D2H: unconditional wrapper export at [W:838](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:838). Final-only copyout would leave the intermediate WRF array stale; the device reset and final copyout remain. |
| `acc_ecanxy` ([C7:15](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/c7_persistent_mapping_contract.tsv:15)) | Each-step D2H: unconditional wrapper export at [W:839](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:839). Final-only copyout would leave the intermediate WRF array stale; the device reset and final copyout remain. |
| `acc_etranxy` ([C7:16](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/c7_persistent_mapping_contract.tsv:16)) | Each-step D2H: unconditional wrapper export at [W:840](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:840). Final-only copyout would leave the intermediate WRF array stale; the device reset and final copyout remain. |
| `acc_edirxy` ([C7:17](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/c7_persistent_mapping_contract.tsv:17)) | Each-step D2H: unconditional wrapper export at [W:841](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:841). Final-only copyout would leave the intermediate WRF array stale; the device reset and final copyout remain. |
| `xland` ([C7:19](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/c7_persistent_mapping_contract.tsv:19)) | Each-step H2D: WRF supplies the current mask at [W:549](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:549); residency cannot assume that input is immutable. |
| `smstav` ([C7:20](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/c7_persistent_mapping_contract.tsv:20)) | Each-step H2D and D2H: WRF supplies it at [W:626](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:626) and exports it at [W:764](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:764). |
| `smstot` ([C7:21](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/c7_persistent_mapping_contract.tsv:21)) | Each-step H2D and D2H: WRF supplies it at [W:627](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:627) and exports it at [W:765](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:765). |
| `smois` ([C7:22](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/c7_persistent_mapping_contract.tsv:22)) | Each-step H2D and D2H: WRF supplies soil state at [W:632](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:632) and exports it at [W:770](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:770). |
| `tslb` ([C7:23](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/c7_persistent_mapping_contract.tsv:23)) | Each-step H2D and D2H: WRF supplies soil temperature at [W:634](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:634) and exports it at [W:772](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:772). |
| `dynamic_forcing` ([C7:24](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/c7_persistent_mapping_contract.tsv:24)) | 17 wrapper-assigned forcing arrays refresh; the two radiation fractions are initialized at [NoahmpIOVarInitMod.F90:707](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpIOVarInitMod.F90:707) / [NoahmpIOVarInitMod.F90:708](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpIOVarInitMod.F90:708), repaired at [AtmosForcingMod.F90:87](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/src/AtmosForcingMod.F90:87) / [AtmosForcingMod.F90:93](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/src/AtmosForcingMod.F90:93), and stay resident. The CPU reader at [ForcingVarInTransferMod.F90:66](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/ForcingVarInTransferMod.F90:66) / [ForcingVarInTransferMod.F90:67](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/ForcingVarInTransferMod.F90:67) is preceded by the exceptional handoff at [G:1899](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:1899) or [G:1022](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:1022). C7's 19-array each-step H2D list differs by these two named fields. |
| `required_oracle_outputs` ([C7:25](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/c7_persistent_mapping_contract.tsv:25)) | All 20 members are exported by WRF each step; members supplied by the wrapper also require H2D. The complete member-to-reader mapping is below and in the audit evidence. |
| `status` ([C7:26](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/c7_persistent_mapping_contract.tsv:26)) | Each-step H2D reset: the existing host constructor at [G:1875](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:1875) precedes its update at [G:1876](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:1876). Reporting/replay reads code and severity at [G:1903](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:1903) and [G:1904](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:1904); retaining old failure status would change execution. The C7-required D2H remains at [G:1893](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpGpuDriverMod.F90:1893). |

The 20 expanded oracle members and their individual WRF export readers are:
`albedo` [W:768](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:768), `canicexy` [W:776](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:776), `canliqxy` [W:777](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:777), `ecanxy` [W:890](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:890), `edirxy` [W:891](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:891), `etranxy` [W:892](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:892), `grdflx` [W:763](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:763), `hfx` [W:760](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:760), `isnowxy` [W:795](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:795), `lai` [W:821](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:821), `lh` [W:762](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:762), `qsfc` [W:781](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:781), `runsbxy` [W:889](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:889), `runsfxy` [W:888](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:888), `sh2o` [W:771](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:771), `smois` [W:770](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:770), `snow` [W:773](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:773), `snowh` [W:774](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:774), `tsk` [W:759](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:759), `tslb` [W:772](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:772).

C6's two fraction rows also receive explicit deviations with initialization,
physics mutation, device persistence, and CPU handoff evidence. The frozen C6/C7
files were not edited. Every deviation, including exact transfer sites and
member expansions, is printed as `W4_AUDIT_DOCUMENTED_DEVIATION` in the full log
and recorded in the evidence JSON.

**Why PASS does not delete the old checks.** W4b's log contains 28 findings,
not only the 20 cadence findings: seven inventory comparisons and one host-only
ledger-site mismatch were also counted as failures. All bidirectional standalone
comparisons remain in [w4c/reconciliation.tsv](w4c/reconciliation.tsv); their
extras/missing names now additionally reconcile exactly against independent WRF
kernel references/writes, host assignments, wrapper exports, and C4 payload
fields. An unexplained difference still fails. There are now eight documented
inventory differences because the forcing comparison also records its two
resident fields. The two `itimestep` ledger entries retain their identities and
now cite the real host refresh at [W:515](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:515) and dispatcher reader at [D:59](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w3_driver/NoahmpDriverMainMod.F90:59);
the audit still checks ordering and exclusion from device reads. A fictitious
GPU update site is no longer required for a host-only control.

The auditor retains closure, alias, mapping, ordering, whole-component transfer,
parent/scalar, SoA, payload, accumulator-reset, final-copyout, and lifetime checks.
It adds per-field WRF D2H equality, forbidden resident/final-only ordinary returns,
paired feedback H2D exclusion, and ordered CPU fallback handoffs. The TSV is
recomputed from source on every audit, never trusted as an acceptance allowlist.
All 71 contract ledger entries are preserved and verified with actual sites.

Reproduce from `diagnostics/noahmp_port/`:

```bash
PYTHONDONTWRITEBYTECODE=1 python3 w4_residency/audit_residency.py
PYTHONDONTWRITEBYTECODE=1 python3 w4_residency/run_w4c_negative_controls.py
PYTHONDONTWRITEBYTECODE=1 python3 w4_residency/verify_w4c.py
```

The final read-only [audit log](w4c_audit_residency.log) and the
[emission log](w4c_audit_emit.log) both pass. Literal audit excerpt:

```text
W4_AUDIT_LEDGER_VERIFICATION={"yes":71}
W4_AUDIT_REGION_ERRORS=0
W4_AUDIT_TRANSFER_ERRORS=0
W4_AUDIT_PERSISTENT_FINDINGS=0
W4_AUDIT_CADENCE_FINDINGS=0
W4_AUDIT_ENTIRE_RUN_ROWS_CHECKED=24
W4_AUDIT_PER_CALL_H2D_UNCONDITIONAL_ARRAYS=107
W4_AUDIT_PER_CALL_H2D_ARRAY_COUNT=108
W4_AUDIT_PER_CALL_D2H_ARRAY_COUNT=162
W4_AUDIT_FINAL_D2H_ARRAYS=168
W4_AUDIT_WRF_OUTPUT_MAPPING_FIELDS=189
W4_AUDIT_WRF_SUPPORTED_OUTPUT_FIELDS=162
W4_AUDIT_D2H_CLASSIFICATION_COUNTS={"final_only":0,"resident_only":6,"unclassified":0,"wrf_consumed_per_step":161}
W4_AUDIT_D2H_UNCLASSIFIED=[]
W4_AUDIT_D2H_ADDITIONAL_REQUIRED_FIELDS=["smoiseq"]
W4_AUDIT_D2H_BYTES_PER_STEP_PRODUCTION_RANK_BEFORE=35415872
W4_AUDIT_D2H_BYTES_PER_STEP_PRODUCTION_RANK_AFTER=34337216
W4_AUDIT_DOCUMENTED_DEVIATION_COUNTS={"C6":2,"C7":20,"inventory":8}
W4_AUDIT_FINDING_CATEGORIES={}
W4_AUDIT_FINDINGS=0
W4_AUDIT_STATUS=PASS
W4_AUDIT_EXIT=0
```

**Negative controls.** Each scratch copy changes one transfer-list entry only;
final copyout remains in place. Baseline PASS is required before either mutation.
The enter-data control names the missing `acc_ssoilxy` mapping and exits 1. The
cadence control names `hfx`, cites its reader, and exits 1 while retaining zero
lifetime findings. The complete scratch sources, diffs, logs, and evidence are
retained; authored sources are unchanged by both controls. Final literals from
[w4c_negative_controls.log](w4c_negative_controls.log):

```text
W4C_NEGATIVE_CONTROL_SCRATCH=/glade/derecho/scratch/fzhao/tmp/w4c-residency-negative.i84h38ue
W4C_NEGATIVE_CONTROL_BASE_STATUS=PASS
W4C_NEGATIVE_CONTROL_BASE_EXIT=0
W4C_NEGATIVE_CONTROL_SOURCE_SHA256=3b9793d66b355bd11655d1700c241db57a8264668b47aa8aaa4a446e8dcd1c37
W4C_ENTER_NEGATIVE_CONTROL_MUTATION=NoahmpGpuDriverMod.F90:938 removed NoahmpIO%acc_ssoilxy from enter data copyin
W4C_ENTER_NEGATIVE_CONTROL_MUTANT_SHA256=08ddbb09b40c3fc8a47e1db07eb042b473a13417c9f41c04eabc10d7e759259f
W4_AUDIT_FINDING=persistent:acc_ssoilxy: contract entire_standalone_run; missing enter data=noahmpio%acc_ssoilxy; missing exit data=; structured/misplaced mappings=
W4C_ENTER_NEGATIVE_CONTROL_EXIT=1
W4C_ENTER_NEGATIVE_CONTROL_CAUGHT=yes
W4C_ENTER_NEGATIVE_CONTROL_LOG=/glade/derecho/scratch/fzhao/tmp/w4c-residency-negative.i84h38ue/enter/audit.log
W4C_PERSTEP_NEGATIVE_CONTROL_MUTATION=NoahmpGpuDriverMod.F90:2145 removed NoahmpIO%hfx from update self
W4C_PERSTEP_NEGATIVE_CONTROL_MUTANT_SHA256=12184900aac094c24de5c42dda80b0e31616565b74b6b61fe9d62bc23a1c5791
W4_AUDIT_FINDING=cadence:hfx: wrf_consumed_per_step missing ordered per-step update self; reader=phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:760: hfx(i,j)            = noahmpio%hfx(i,j)
W4C_PERSTEP_NEGATIVE_CONTROL_EXIT=1
W4C_PERSTEP_NEGATIVE_CONTROL_CAUGHT=yes
W4C_PERSTEP_NEGATIVE_CONTROL_LOG=/glade/derecho/scratch/fzhao/tmp/w4c-residency-negative.i84h38ue/perstep/audit.log
W4C_NEGATIVE_CONTROL_CASES=2
W4C_NEGATIVE_CONTROL_AUTHORED_SOURCES_UNCHANGED=true
```

**Preservation and unverified behavior.**
[NoahmpGpuDriverMod.F90](../w3_driver/NoahmpGpuDriverMod.F90) is the staged result.
Both [`.callframe`](../w3_driver/NoahmpGpuDriverMod.F90.callframe) and
[`.perstep`](../w3_driver/NoahmpGpuDriverMod.F90.perstep) are retained; `.perstep`
is the exact W4b SHA-256
`70051e0fdec15b197ffe60967467e8de1d1987620d5fdcf432900daaf9533919`.
The W4b auditor is also preserved as [audit_residency.py.w4b](audit_residency.py.w4b).
[implement_w4c.py](implement_w4c.py) reproduces the staging edits from `.perstep`.
The capability/parameter prefix, device physics and arithmetic, initialization,
allocation identity checks, accumulator resets, and staged host dispatcher remain
byte-identical to W4b; [w4c_verification.log](w4c_verification.log) records the
hash and source checks: of 172 W4b-hashed files, only the staged GPU driver and
auditor changed; 1,186 final audit input hashes match.

No Fortran compilation or PBS submission occurred. NVHPC acceptance of the
unstructured derived-type component mappings and optional-argument forwarding,
runtime attachment/coherence under `mem:managed`, numerical equivalence,
changed-mask/multiple-domain execution, CPU fallback behavior, and actual
transfer time/page migration remain unverified. The source payload reduction
does not establish whether copy-back dominates the step. This completes the
last residency pass; no further residency iteration was performed.
