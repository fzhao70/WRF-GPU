FAILED: W3 uses call-lifetime IO mappings instead of C7 residency, and its WRF transfer inventory exceeds the frozen contracts.

W4 source audit, 2026-09-05. All deliverables are in this directory. No WRF or W3
source was edited, no existing file was deleted, renamed, or moved, and no Fortran
compiler or PBS job was invoked. The only source mutation is the retained scratch
negative control. This result reports the authored driver's contract compliance;
it is not a numerical or runtime attachment result.

The independent audit finds **zero missing required IO transfers, zero
device-written IO arrays without a return, and zero source nesting errors** in
the unmodified W3 sources. The strict overall exit is **1**, with 27 findings:
19 residency-lifetime entries, five aggregate inventory comparisons, two host
mapping provenance corrections, and one host-only site mismatch covering two
ledger entries. Inventory differences remain findings even when the extra
transfers are necessary for WRF.

**Contract and ledger counts.** The files contain 47 and 26 physical lines,
respectively, but their first lines are headers:

| Artifact | Data rows | Breakdown |
|---|---:|---|
| `diagnostics/noahmp_standalone/c6_transfer_contract.tsv` | **46** | 24 `host_to_device`, 21 `device_to_host`, 1 `host_local` |
| `diagnostics/noahmp_standalone/c7_persistent_mapping_contract.tsv` | **25** | 25 object/role entries; several are groups or host controls |
| `noahmp_wrf_transfer_ledger.tsv` | **71** | 20 `host_to_device`, 21 `device_to_host`, 20 `persistent`, 10 `parent_scalar` |

The ledger preserves one row for every original entry, including duplicates
between C6 and C7 and the two C7 group names. Every `standalone_source` identifies
the actual contract file and physical row. `reason` retains the original entry's
columns verbatim as JSON before describing the WRF disposition. Source sites and
line numbers are generated from executable statements and OpenACC directives.
For continued directives, a site identifies the first physical line of the
logical directive; semicolon-separated sites and lines correspond positionally.

Normalization follows the canonical `NoahmpIO_type` declarations: C6's four
inline scalars become `parent_scalar`; its remaining 20 H2D entries are the
19 forcing arrays plus `zsoil`. The D2H entries are 20 oracle arrays plus
`status`, which is a separate object. C7 contributes 20 `persistent` entries and
five scalar/control entries. `dynamic_forcing` expands to the C6 forcing 19 and
`required_oracle_outputs` to its 20 IO outputs only during checking and comparison.
Neither group is silently counted as one physical IO array.

The requested four-direction schema cannot express C6's `host_local` or C7's
`host_preparation_control`. Both `itimestep` entries are retained under
`parent_scalar` with `verified=no` and empty authored update sites. The contracts
literally say `host_only`; this is **not a missing device transfer**. The live
`phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:515` assigns
`NoahmpIO%ITIMESTEP = ITIMESTEP` before calling the dispatcher at line 748.
`NoahmpDriverMainMod.F90:17` calls preparation before GPU dispatch at line 19;
preparation reads `ITIMESTEP` at lines 55 and 75. The auditor verifies that ordering
and that no reachable kernel consumes `itimestep`. It does not invent an update
inside the authorized driver when the real assignment is in the wrapper.

Ledger verification is **50 yes / 21 no**: 19 C7 IO residency mismatches plus those
two host-only site entries. All eight device-parent-scalar entries (four unique
fields in both files) have per-step updates. C6 labels `yearlen` `each_step` while
C7 labels it `immutable_parent_scalar`; WRF's explicit per-step refresh at line
1216 covers both the frozen fixture and year rollover. `soil_update_steps` is
also explicitly refreshed there.

**Where the source proves transfers and coverage.** All line numbers below refer
to `w3_driver/NoahmpGpuDriverMod.F90` unless another file is named.

| Operation | Source evidence |
|---|---|
| Cache allocation | `SoaAllocateAll(ncol)` at 984; `enter data create(column_state, status) copyin(ColumnList, parameters)` at 986; matching cache exit at 950 |
| IO parent | `!$acc data copyin(NoahmpIO)` at 1025 |
| Preparation components | Inner directive at 1026–1029, 14 whole arrays |
| Remaining components | Inner directive at 1030–1076, 187 whole arrays |
| Scalar refresh | Call at 1077; explicit `update device` directives at 1207–1216, 38 unique inline scalars |
| Frozen forcing refresh | Call at 1078; directives at 1222–1226, exactly 19 whole arrays |
| Additional WRF refresh | Call at 1079; directives at 1233–1278, 182 whole arrays |
| Configuration launch | Conditional call at 1080 enters the launch at 1108; status returns at 1121 |
| Timestep launch | Directive at 1082, `NoahmpGpuDriverColumn` call at 1086, end at 1088 |
| Status return | `!$acc update self(status)` at 1089 |
| IO return | Call at 1090; directives at 1285–1326, 168 whole arrays |
| Region exits | Three `!$acc end data` statements at 1091–1093, before host replay |

The auditor expands host helper calls at their call sites. Comparing the raw
definition lines 1207–1326 against launch line 1082 would misrepresent execution
order. It retains the enclosing region stack across the initialization helper
call as well as the timestep launch. Conditional updates count only when the
same condition dominates the launch; an initialization-only status return cannot
satisfy a timestep return.

The kernel inventory comes from the W3 entry routines and their **74 reachable
device CALL procedures** in the S9GPU tree selected by `w3_driver/INSTALL.md`,
including all five generated input and output transfer families. Comments and
quoted strings are excluded; continuations are joined; direct and ASSOCIATE IO
assignment targets are inspected. Both launches touch a combined **200 IO
arrays and 38 inline scalars**. The 201st mapped array, `xland`, belongs to host
preparation/mask handling. All 168 device-written IO arrays have explicit returns
after the timestep, including accumulators and snow geometry outside the oracle.

Whole-component clauses cover the full allocated extents in source, including
snow/soil sections read or written by the transfer layer. Parent-first nesting
and inverse exits are checked. Four cache objects cover the present clauses.
The five module-global SoA parents have `declare create` directives, allocator
storage for all 782 referenced SoA paths (including intermediate containers),
and allocator descriptor refreshes. Internal column/SoA state remains device
working storage; the mandatory return check applies to the shared **NoahmpIO
and status boundary**, not to every temporary in physics. C4's 109 members are
packed, read through `parameters`, and transported as that whole cache object.

The script is a bounded static checker of this authored Fortran form. Unknown
reachable calls, opaque IO aliases/component arguments, missing whole-field
clauses, insufficiently guarded updates, asynchronous updates, and unbalanced
regions fail closed. It is not a compiler, a complete Fortran alias analyzer,
or a runtime proof of NVHPC managed allocation or deep-copy attachment.
The live and canonical `NoahmpIO_type` bodies compare identically; their complete
files have different hashes because the live file also contains profiler code.

**Residency finding.** C7's literal lifetime is `entire_standalone_run`, and its
parent entry says `copyin(io)` with per-step
`update_device(julian,calculate_soil)`. The standalone source
`soa_c10/c0b_project/src/noahmp_c6_gpu.F90:109` opens the parent region before
`execute_timesteps(.true.)` at line 126 and closes it at lines 128–130.
W3 opens and closes its IO regions inside every `NoahmpGpuRun` call. Its own
source says at lines 1022–1023:

```fortran
! W3 correctness baseline: IO mappings have call lifetime; SoA/configuration
! have cache lifetime. W4 can extend IO residency after its ledger is gated.
```

Thus the source covers each launch but does not implement C7's between-step IO
residency. The WRF translation of run lifetime is allocation-owner/cache lifetime,
with explicit invalidation for owner/tile/mask changes. `status` already uses a
cache mapping. The 19 mismatched C7 entries are:

```text
io, zsoil, acc_ssoilxy, acc_qinsurxy, acc_qsevaxy, acc_etranixy,
acc_dwaterxy, acc_prcpxy, acc_ecanxy, acc_etranxy, acc_edirxy,
acc_glaflwxy, xland, smstav, smstot, smois, tslb, dynamic_forcing,
required_oracle_outputs
```

No W3 transfer was removed or patched. A later authorized change would need to
implement and validate the parent/component cache lifetime, preserve WRF host
preparation, and retain returns for WRF's full output set. Reducing returns to
the standalone oracle would leave 148 of WRF's 168 output arrays outside that
oracle set; the C7 preparation returns account for 12 of those 148.

**Reconciliation in both directions.** The following compares actual field sets;
the ledger's row counts are a different quantity. C7's initial `copyin` and
`copy` entries, including grouped oracle components, contribute to initial H2D
coverage. That does not claim they are all standalone per-step forcing.

| Inventory | Named/expanded by C6+C7 | Driver | Contract absent from driver | Driver absent from contracts |
|---|---:|---:|---:|---:|
| Mapped IO arrays | 53 | **201** | **0** | **148** |
| Initial/H2D IO arrays | 53 | **201** | **0** | **148** |
| Returned IO arrays | 32 | **168** | **0** | **136** |
| Per-step forcing group | 19 | **19** | **0** | **0** |
| Device parent scalars | 4 | **38** | **0** | **34** |
| Packed parameter fields | 0 | **109** | **0** | **109** |

`201 = 14 + 187 = 19 + 182 = 53 + 148`;
`168 = 20 C6 oracle + 12 additional C7 preparation outputs + 136`.
`status` is returned separately and is not one of the 168 IO arrays.
`109` is the separate C4 payload inventory, not another 109 directly mapped IO
components. Its type and all 109 assignments at W3 lines 732–840 are checked
independently, including five integer members. None of those parameter names
appears in either frozen transfer TSV, even though the standalone C4 payload
definition and pack implementation exist on disk. All 19 forcing names match.

There are **no required concrete contract fields absent from the authored
driver's corresponding transfer inventories**. The host-only `itimestep` has
no authored update site, as described above; the `io` parent and C7 persistent
components have mappings with the wrong lifetime. These are reported separately
from absent field names. The full bidirectional comparison, including common
fields and exact driver sites, is in `reconciliation.tsv`.

Driver-only mapped/H2D names (148; identical lists in those two comparisons):

```text
acsnom, acsnow, alboldxy, albsfcdifxy, albsfcdirxy, albsnowdifxy, albsnowdirxy, albsoildifxy,
albsoildirxy, aparxy, bgapxy, canhsxy, canwat, chb2xy, chbxy, chleafxy, chucxy, chv2xy, chvxy, chxy,
cmxy, cropcat, deeprechxy, eahxy, eflxbxy, emiss, evbxy, evcxy, evgxy, fastcpxy, fifract, firaxy,
forcplsm, forcqlsm, forctlsm, forcwlsm, forczlsm, fpicexy, fsaxy, fvegxy, fwetxy, gddxy, ghbxy,
ghvxy, gppxy, grainxy, gvfmax, irbxy, ircxy, ireloss, irfivol, irfract, irgxy, irmivol, irnumfi,
irnummi, irnumsi, irrsplh, irsivol, irwatfi, irwatmi, irwatsi, isltyp, ivgtyp, lfmassxy, mifract,
neexy, nppxy, pahbxy, pahgxy, pahvxy, pahxy, pgsxy, pondingxy, psnxy, q2mbxy, q2mvxy, qdewcxy,
qdriprxy, qdripsxy, qevacxy, qfrocxy, qfrzcxy, qfx, qintrxy, qintsxy, qmeltcxy, qmeltxy, qrainxy,
qsnbotxy, qsnfroxy, qsnowxy, qsnsubxy, qsubcxy, qtdrain, qthrorxy, qthrosxy, rainlsm, rechxy, rs,
rsshaxy, rssunxy, rtmassxy, sagxy, savxy, sfcrunoff, shbxy, shcxy, shgxy, sifract, smcwtdxy,
smoiseq, sneqvoxy, snicexy, snliqxy, snowc, snowenergy, snowlsm, soilenergy, stblcpxy, stmassxy,
t2mbxy, t2mvxy, tahxy, taussxy, td_fraction, tgbxy, tgvxy, tgxy, tmn, tradxy, trxy, tsnoxy, tvxy,
udrunoff, vegfra, waxy, wgapxy, woodxy, wslakexy, wtxy, xice, xlat, xsaixy, z0, znt, zsnsoxy, zwtxy
```

Driver-only D2H names (136). In particular, `radswdirfrac` and `radswvisfrac`
are named in the contracts as inputs but lack a contract D2H entry:

```text
acsnom, acsnow, alboldxy, albsfcdifxy, albsfcdirxy, albsnowdifxy, albsnowdirxy, albsoildifxy,
albsoildirxy, aparxy, bgapxy, canhsxy, canwat, chb2xy, chbxy, chleafxy, chucxy, chv2xy, chvxy, chxy,
cmxy, deeprechxy, eahxy, eflxbxy, emiss, evbxy, evcxy, evgxy, fastcpxy, firaxy, forcplsm, forcqlsm,
forctlsm, forcwlsm, forczlsm, fpicexy, fsaxy, fvegxy, fwetxy, gddxy, ghbxy, ghvxy, gppxy, grainxy,
irbxy, ircxy, ireloss, irfivol, irgxy, irmivol, irnumfi, irnummi, irnumsi, irrsplh, irsivol,
irwatfi, irwatmi, irwatsi, lfmassxy, neexy, nppxy, pahbxy, pahgxy, pahvxy, pahxy, pgsxy, pondingxy,
psnxy, q2mbxy, q2mvxy, qdewcxy, qdriprxy, qdripsxy, qevacxy, qfrocxy, qfrzcxy, qfx, qintrxy,
qintsxy, qmeltcxy, qmeltxy, qrainxy, qsnbotxy, qsnfroxy, qsnowxy, qsnsubxy, qsubcxy, qtdrain,
qthrorxy, qthrosxy, radswdirfrac, radswvisfrac, rainlsm, rechxy, rs, rsshaxy, rssunxy, rtmassxy,
sagxy, savxy, sfcrunoff, shbxy, shcxy, shgxy, smcwtdxy, sneqvoxy, snicexy, snliqxy, snowc,
snowenergy, snowlsm, soilenergy, stblcpxy, stmassxy, t2mbxy, t2mvxy, tahxy, taussxy, tgbxy, tgvxy,
tgxy, tradxy, trxy, tsnoxy, tvxy, udrunoff, waxy, wgapxy, woodxy, wslakexy, wtxy, xsaixy, z0, znt,
zsnsoxy, zwtxy
```

Driver-only device parent scalars (34):

```text
dtbl, dx, dy, iopt_alb, iopt_btr, iopt_compact, iopt_crop, iopt_crs, iopt_dveg, iopt_frz, iopt_gla,
iopt_inf, iopt_infdv, iopt_irr, iopt_irrm, iopt_pedo, iopt_rad, iopt_rsf, iopt_runsrf, iopt_runsub,
iopt_scf, iopt_sfc, iopt_snf, iopt_soil, iopt_stc, iopt_tbot, iopt_tdrn, iopt_tksno, iopt_wetland,
kts, nsnow, nsoil, numrad, slopetyp
```

Driver-only packed parameter fields relative to these two contracts (109):

```text
akc_table, ako_table, albdry_table, alblak_table, albsat_table, arm_table, avcmx_table,
betads_table, betais_table, bexp_table, bf_table, bp_table, c3_snowcompact_table, c3psn_table,
c4_snowcompact_table, c5_snowcompact_table, cbiom_table, ch2op_table, class_alb_new_table,
class_alb_ref_table, class_sno_age_table, co2_table, csoil_table, cwpvt_table, czil_table,
den_table, dilefc_table, dilefw_table, dksat_table, dleaf_table, dm_snowcompact_table, dwsat_table,
eblforest_table, eg_table, eice_table, eta0_snowcompact_table, folnmx_table, fragr_table,
frzk_table, hvb_table, hvt_table, irr_frac_table, isbarren_table, iscrop_table, isice_table,
iswater_table, kc25_table, ko25_table, laim_table, laimin_table, ltovrc_table, mfsno_table,
mp_table, mrp_table, nroot_table, o2_table, omegas_table, psisat_table, psiwlt_table, qe25_table,
quartz_table, rc_table, refdk_table, refkdt_table, rhol_table, rhos_table, rmf25_table, rmr25_table,
rms25_table, rsurf_exp_table, rsurf_snow_table, rswoodc_table, rtovrc_table, saim_table,
scffac_table, sla_table, slope_table, smcmax_table, smcref_table, smcwlt_table, snliqmaxfrac_table,
snow_emis_table, snow_ret_fac_table, snowcompact_p1_ar24_table, snowcompact_p2_ar24_table,
snowcompact_p3_ar24_table, snowcompact_up_ar24_table, snowcompactb_ar24_table,
snowcompactm_ar24_table, snowden_max_table, ssi_table, swemaxgla_table, swemx_table, taul_table,
taus_table, tdlef_table, tmin_table, vcmx25_table, wdpool_table, wrrat_table, wslmax_table,
wstrc_table, xl_table, xsamin_table, z0lake_table, z0mvt_table, z0sno_table, z0soil_table,
zbot_table
```

The claim that all 19 forcing-group arrays are assigned by the WRF per-step
wrapper requires a correction. The live mapping assigns **17**. The other two
are initialized by `NoahmpIOVarInitMod.F90:707–708`:

```fortran
NoahmpIO%RadSwVisFrac    = 0.5
NoahmpIO%RadSwDirFrac    = 0.7
```

Generated `GpuForcingVarInTransferMod.F90:72–73` reads them and
`GpuForcingVarOutTransferMod.F90:45–46` writes them. W3 refreshes both at 1224 and
returns both at 1313. The static audit retains two provenance findings, with
those names; it finds no missing update for either field.

**Auditor output.** From the repository root:

```text
python3 diagnostics/noahmp_port/w4_residency/audit_residency.py
W4_AUDIT_MAPPED_IO_ARRAYS={"contract":53,"contract_not_in_driver":0,"driver":201,"driver_not_in_contract":148,"intersection":53}
W4_AUDIT_HOST_TO_DEVICE_ARRAYS={"contract":53,"contract_not_in_driver":0,"driver":201,"driver_not_in_contract":148,"intersection":53}
W4_AUDIT_DEVICE_TO_HOST_ARRAYS={"contract":32,"contract_not_in_driver":0,"driver":168,"driver_not_in_contract":136,"intersection":32}
W4_AUDIT_FORCING_ARRAYS={"contract":19,"contract_not_in_driver":0,"driver":19,"driver_not_in_contract":0,"intersection":19}
W4_AUDIT_PARENT_SCALARS_DEVICE={"contract":4,"contract_not_in_driver":0,"driver":38,"driver_not_in_contract":34,"intersection":4}
W4_AUDIT_PARAMETER_FIELDS={"contract":0,"contract_not_in_driver":0,"driver":109,"driver_not_in_contract":109,"intersection":0}
W4_AUDIT_C6_ROWS=46
W4_AUDIT_C7_ROWS=25
W4_AUDIT_LEDGER_ROWS=71
W4_AUDIT_C6_DIRECTIONS={"device_to_host":21,"host_local":1,"host_to_device":24}
W4_AUDIT_LEDGER_DIRECTIONS={"device_to_host":21,"host_to_device":20,"parent_scalar":10,"persistent":20}
W4_AUDIT_LEDGER_VERIFICATION={"no":21,"yes":50}
W4_AUDIT_KERNEL_IO_ARRAYS=200
W4_AUDIT_KERNEL_PARENT_SCALARS=38
W4_AUDIT_DEVICE_WRITTEN_IO_ARRAYS=168
W4_AUDIT_DEVICE_WRITTEN_NOT_RETURNED=[]
W4_AUDIT_INIT_KERNEL_LINE=1108
W4_AUDIT_TIMESTEP_KERNEL_LINE=1082
W4_AUDIT_REACHABLE_DEVICE_PROCEDURES=74
W4_AUDIT_DATA_REGIONS=3
W4_AUDIT_REGION_ERRORS=0
W4_AUDIT_TRANSFER_ERRORS=0
W4_AUDIT_DECLARED_SOA_ROOTS=5
W4_AUDIT_TOUCHED_SOA_COMPONENTS=782
W4_AUDIT_HOST_CONTROL_REFRESH="phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:515"
W4_AUDIT_HOST_MAPPING_FORCING_ARRAYS=17
W4_AUDIT_HOST_MAPPING_FORCING_NOT_ASSIGNED=["radswdirfrac","radswvisfrac"]
W4_AUDIT_ORDERED_H2D_ARRAYS=201
W4_AUDIT_ORDERED_D2H_ARRAYS=168
W4_AUDIT_ORDERED_PARENT_SCALARS=38
W4_AUDIT_STATUS_POST_STEP=true
W4_AUDIT_PARAMETER_DEVICE_READS=109
W4_AUDIT_W3_OBSERVED={"FORCING_ARRAYS":19,"MAPPED_IO_ARRAYS":201,"PARAMETER_FIELDS":109,"RETURNED_IO_ARRAYS":168}
W4_AUDIT_FINDING_CATEGORIES={"host_mapping":2,"host_only_site":1,"persistent":19,"reconciliation":5}
W4_AUDIT_FINDING=host_mapping:radswdirfrac: no per-step wrapper assignment; initialized at phys/noahmp/drivers/wrf/NoahmpIOVarInitMod.F90:708; returned by device output transfer
W4_AUDIT_FINDING=host_mapping:radswvisfrac: no per-step wrapper assignment; initialized at phys/noahmp/drivers/wrf/NoahmpIOVarInitMod.F90:707; returned by device output transfer
W4_AUDIT_FINDING=host_only_site:itimestep: two host-only contract entries have no authored update; host refresh is in NoahmpWRFmainMod
W4_AUDIT_FINDING=persistent:io: contract entire_standalone_run; authored IO mapping has call lifetime
W4_AUDIT_FINDING=persistent:zsoil: contract entire_standalone_run; authored IO mapping has call lifetime
W4_AUDIT_FINDING=persistent:acc_ssoilxy: contract entire_standalone_run; authored IO mapping has call lifetime
W4_AUDIT_FINDING=persistent:acc_qinsurxy: contract entire_standalone_run; authored IO mapping has call lifetime
W4_AUDIT_FINDING=persistent:acc_qsevaxy: contract entire_standalone_run; authored IO mapping has call lifetime
W4_AUDIT_FINDING=persistent:acc_etranixy: contract entire_standalone_run; authored IO mapping has call lifetime
W4_AUDIT_FINDING=persistent:acc_dwaterxy: contract entire_standalone_run; authored IO mapping has call lifetime
W4_AUDIT_FINDING=persistent:acc_prcpxy: contract entire_standalone_run; authored IO mapping has call lifetime
W4_AUDIT_FINDING=persistent:acc_ecanxy: contract entire_standalone_run; authored IO mapping has call lifetime
W4_AUDIT_FINDING=persistent:acc_etranxy: contract entire_standalone_run; authored IO mapping has call lifetime
W4_AUDIT_FINDING=persistent:acc_edirxy: contract entire_standalone_run; authored IO mapping has call lifetime
W4_AUDIT_FINDING=persistent:acc_glaflwxy: contract entire_standalone_run; authored IO mapping has call lifetime
W4_AUDIT_FINDING=persistent:xland: contract entire_standalone_run; authored IO mapping has call lifetime
W4_AUDIT_FINDING=persistent:smstav: contract entire_standalone_run; authored IO mapping has call lifetime
W4_AUDIT_FINDING=persistent:smstot: contract entire_standalone_run; authored IO mapping has call lifetime
W4_AUDIT_FINDING=persistent:smois: contract entire_standalone_run; authored IO mapping has call lifetime
W4_AUDIT_FINDING=persistent:tslb: contract entire_standalone_run; authored IO mapping has call lifetime
W4_AUDIT_FINDING=persistent:dynamic_forcing: contract entire_standalone_run; authored IO mapping has call lifetime
W4_AUDIT_FINDING=persistent:required_oracle_outputs: contract entire_standalone_run; authored IO mapping has call lifetime
W4_AUDIT_FINDING=reconciliation:mapped_io_arrays: driver_not_in_contract=148; names in reconciliation.tsv / audit_evidence.json
W4_AUDIT_FINDING=reconciliation:host_to_device_arrays: driver_not_in_contract=148; names in reconciliation.tsv / audit_evidence.json
W4_AUDIT_FINDING=reconciliation:device_to_host_arrays: driver_not_in_contract=136; names in reconciliation.tsv / audit_evidence.json
W4_AUDIT_FINDING=reconciliation:parent_scalars_device: driver_not_in_contract=34; names in reconciliation.tsv / audit_evidence.json
W4_AUDIT_FINDING=reconciliation:parameter_fields: driver_not_in_contract=109; names in reconciliation.tsv / audit_evidence.json
W4_AUDIT_FINDINGS=27
W4_AUDIT_STATUS=FAIL
W4_AUDIT_EXIT=1
```

The default command is read-only. `--emit` generates the ledger, reconciliation,
and `audit_evidence.json`; ordinary auditing independently recomputes the sites
and verification, checks the existing ledger, and never trusts its `yes` column.
An alternate `--source-dir` uses the same contract row identities and re-derives
all sites rather than rejecting every shifted line number in a scratch mutant.
Any finding causes a nonzero exit; there is no permissive/ignore-findings mode.

**One negative control.** Exactly one source mutation was constructed in
`/glade/derecho/scratch/fzhao/tmp/w4-residency-negative.u4rscjik/`: delete the whole
line `!$acc update self(status)` at W3 line 1089. The initialization return
remains (original line 1121, mutant line 1120). The dispatcher copy is byte
identical, and all other GPU source bytes retain their order. The auditor names
`status` and returns 1 because the remaining return precedes the timestep launch
in execution order.

The one retained mutant was audited twice. Review of the first transcript found
that the auditor unnecessarily rejected an initialization return guarded by the
same condition as its initialization launch. Its guard comparison was corrected;
the same mutant bytes were audited again. The timestep and contract failures
remain. This is one mutation/control case, not a second removed line or a relaxed
timestep-return requirement. `negative_control.log` retains the first invocation
and its one-line diff; `negative_control_final.log` contains the final invocation.

Literal final evidence (the baseline's 27 findings alone are not the control):

```text
W4_NEGATIVE_CONTROL_SCRATCH=/glade/derecho/scratch/fzhao/tmp/w4-residency-negative.u4rscjik
W4_NEGATIVE_CONTROL_MUTATION=NoahmpGpuDriverMod.F90:1089 deleted "!$acc update self(status)"
W4_NEGATIVE_CONTROL_CASES=1
W4_NEGATIVE_CONTROL_AUDIT_INVOCATIONS=2
W4_AUDIT_FINDING=device_to_host:status: /glade/derecho/scratch/fzhao/tmp/w4-residency-negative.u4rscjik/NoahmpGpuDriverMod.F90:1082: no unconditional explicit update after launch
W4_AUDIT_FINDING=device_to_host:status: frozen contract has no correctly ordered update
W4_NEGATIVE_CONTROL_BASE_TRANSFER_ERRORS=0
W4_NEGATIVE_CONTROL_MUTANT_TRANSFER_ERRORS=2
W4_NEGATIVE_CONTROL_NEW_TRANSFER_FIELDS=status
W4_NEGATIVE_CONTROL_REMAINING_INIT_STATUS_UPDATES=1
W4_NEGATIVE_CONTROL_AUTHORED_SOURCES_UNCHANGED=true
W4_NEGATIVE_CONTROL_EXIT=1
W4_NEGATIVE_CONTROL_CAUGHT=yes
```

`run_negative_control.py` reproduces this single deletion in a fresh scratch
directory and asserts that the new transfer failures name only `status`.

**Decision: keep `mem:managed` for this phase.** It is selected by the WRF build
configuration, and changing it would be a separate whole-build experiment.
Verified current `configure.wrf` literals:

```text
164: WRF_GPU_ARCH ?= v100
172:   GPU_TARGET    =       -gpu=cuda12.9,cc70,lineinfo,mem:managed
187: FCOPTIM         =       -O2 $(GPU_TP) -acc=gpu $(GPU_TARGET) -Minfo=accel # arch selected by WRF_GPU_ARCH above # -Mfprelaxed
251: FCFLAGS         =    $(FCOPTIM) $(FCBASEOPTS)
```

`decision_evidence.json` also preserves these physical lines and source hashes.
The flag is not a W3 per-routine switch.

`diagnostics/noahmp_standalone/COST_DECOMP_RESULTS_2026-09-03.md:58`, job 5818403,
literally reports the managed-build factor as **`1.03x / 1.09x` on C5** and
**`1.48x / 1.46x` upstream**, ordered **warm / mixed**. The table medians verify it:

| Tree | Warm managed / ordinary (us/column-step) | Mixed managed / ordinary |
|---|---:|---:|
| Upstream | 21.761 / 14.716 = **1.47873x** | 18.721 / 12.821 = **1.46018x** |
| C5 fixed shape | 13.283 / 12.875 = **1.03169x** | 11.708 / 10.752 = **1.08891x** |

Thus the requested **1.46–1.48x** is verified; **1.03x** is the warm fixed-shape
result and should not replace the measured **1.09x** mixed result. The same file
at lines 66–69 says the generator replaced all **160 allocatable state
components** with explicit-shape storage and **“removed their 160 runtime
allocation statements”**, avoiding the per-column `cudaMallocManaged` state
heap. These are the C1/C5 column-state allocations; W3 still allocates its SoA
cache. The source report also records 15–20% repeat spread at lines 105–108, so
its prose “nothing on the C5 tree” should be read alongside the actual table,
not as a measured zero tax. No new timing is claimed here.

**Decision: retain the frozen standalone residency/refresh contract; do not fuse
the host input mapping into the kernel this phase.** The standalone parent
region, forcing refresh and scalar refresh are visible at
`soa_c10/c0b_project/src/noahmp_c6_gpu.F90:109`, `380–391`:

```fortran
!$acc data copyin(io) if(use_persistent_io_parent)
!$acc update device(io%julian, io%calculate_soil)
```

The forcing helper updates 19 whole arrays. The correct oracle-output helper at
394–400 contains **20 IO arrays**, consistent with C6's 20 output entries plus
separate status; the plan's 17-array summary is not the actual list. Keeping
the frozen contract as the reference does not certify W3's current call-lifetime
implementation or erase its additional WRF obligations. The residency and
inventory findings remain open; no contract or driver was rewritten to obtain PASS.

`diagnostics/noahmp_baseline/RESULTS_2026-08-19.md:20–21,60–69`, job
**5649134.casper-pbs**, reports 400×400×100, four ranks/V100s, 120 steps and three
warmup steps. The relevant median-of-four-detailed-run-median literals are:

```text
WRF main max-rank step                 2.934040 s
wrapper input mapping, max rank       0.170641 s
driver column loop, max rank          2.456105 s
```

The 0.170641 s measures the whole wrapper input mapping, not only the 17 assigned
forcing arrays. Applying the stated 10x column-loop scenario with all other work
held fixed gives:

```text
2.934040 - 2.456105 + 2.456105/10 = 0.7235455 s
100 * 0.170641/0.7235455          = 23.5840040467% ≈ 23.6%
2.934040/0.7235455               = 4.0550870678x
```

This verifies the plan's roughly **0.723 s** / **23.6%** consequence; ordinary
rounding to three decimal places is **0.724 s**. It is a conditional Amdahl
calculation from published CPU times, not a prediction that W3 achieves 10x or
that its additional transfer/allocation overhead is zero.

## What W4 cannot measure yet

**There is no built and running W3/S9GPU Noah-MP-in-WRF arm from which W4 can
measure a post-port per-column cost.** `w3_driver/INSTALL.md` begins “Nothing in
this directory has been installed or compiled,” and `W3_RESULTS.md` explicitly
leaves compilation, attachment, numerical execution and performance unverified.
The integration plan assigns build integration to W5 and the validated model
arms to W7. Existing standalone results and other GPU WRF experiments do not
supply a measurement of this authored driver. No compile or job was attempted
in W4.

`COST_DECOMP_RESULTS_2026-09-03.md:13–28,112–124` provides the existing anchors:

```text
WRF: 2.456105 s / 39,800 columns = 61.71 us/column-step
standalone a1, same cost-decomposition campaign: 8.169 us/column-step
closest WRF-build/tree standalone d2:             21.761 us/column-step
61.71 / 8.169 = 7.55x total
21.761 / 8.169 = 2.66x build/tree
61.71 / 21.761 = 2.84x unexplained
```

That unexplained **2.84x has not been measured after the port**. The report names
strided WRF transfer-layer access and heterogeneous LES forcing/solver iteration
counts as candidates. Static residency counts cannot select between them.
`SOA_CONVERSION_RESULTS_2026-08-30.md:22,39` records **997,315
column-steps/s end-to-end at 131,072 columns on one V100**, whose reciprocal is
**1.0026922286 us ≈ 1.003 us**. It is an existing standalone measurement, not a
WRF estimate. In particular, 61.71/1.003 is not a measured WRF speedup.

The run that would produce the missing number is the following, after W5 and
the W7 build/model gates establish the ported binaries:

1. Use the pinned **400×400×100 warm all-land LES fixture**, supported Noah-MP
   configuration, **2×2 decomposition, four ranks and four V100s**, **120 steps,
   first three excluded**. Verify actual rank land-column counts instead of
   dividing by the nominal tile area: the existing baseline records
   **40000/39800/39800/39601**, totaling **159201**. Record the new run's counts,
   device-path exercise, any fallback columns, namelist and binary hashes.
2. Apply the plan's W8 measurement protocol to the **G3-passed binaries**:
   interleaved **H G G H twice**, one healthy node, one GPU per rank via
   `gpu_bind_pbs.sh`, and co-tenancy checked by distinct PBS job IDs. Align the
   profiler treatment because W3 replaces the old instrumented driver. The
   plan warns about `casper25`; the old baseline used that node, so retain node
   identities and do not assign cross-node differences to the transfer layer.
3. Instrument synchronized WRF-side intervals for the host wrapper input
   mapping, packing/cache preparation, H2D/parent refresh, initialization when
   performed, **column kernel including generated InTransfer/NoahmpMain/
   OutTransfer**, D2H/status, fallback and region exit, and complete
   `NoahmpGpuRun`. Record each rank's times and actual executed land columns
   for every scored step. Kernel time must be measured after completion, not
   as launch latency. Record one-time residency/init costs separately and their
   amortized contribution to the end-to-end boundary.
4. Compute the observed **microseconds per executed column-step** from each
   rank's measured interval and column count, then report the per-run medians,
   per-arm median of run medians, floor–max and repeat span specified by W8.
   Report both kernel-only and end-to-end driver rates. Compare the measured
   end-to-end value with the standalone **1.003 us** reference, stating the
   boundary and column-count differences. That comparison ratio is the observed
   post-port residual against the reference; it is not established to remain
   2.84x. A companion standalone replay at the same per-rank column counts,
   forcing/state, hardware and timing boundary is needed to attribute any
   residual specifically to WRF layout versus heterogeneous forcing. Solver
   iteration counters and transfer/core timing separate those candidates.

The required WRF times, residency transfer bytes/times, page migration,
attachment behavior, fallback costs and post-port residual are **unmeasured**.
This document supplies the exact measurements to collect and no estimate of them.

**Artifacts and verification record.** `audit_evidence.json` contains counts,
findings, call-site/guard/region evidence, device IO write sites, SoA declarations
and descriptor updates, and SHA-256 hashes of every source read by the auditor.
`decision_evidence.json` records physical-line literals, source hashes and
arithmetic for the decisions and performance anchors. `artifact_hashes.tsv` and
`verification.log` record the final packet checks. All 71 ledger rows and the
full field reconciliation are machine-readable in the two TSVs.

The two W3 raw source hashes remain exactly those recorded by W3:

```text
NoahmpGpuDriverMod.F90  f355490a01a40ad4d85c534ae9062caa1a7495b4e2eed0ce1bc225f0c818e1fa
NoahmpDriverMainMod.F90 5f49618fc821db561cd4ea82817d8cb056e1e1e643bf343e35c0a8eb22614c78
```

Development logs are retained. The initial payload selector included only real
declarations and was not restricted to the payload type; the final selector
reads both real and integer members inside that type. Initial H2D reconciliation
omitted the C7 oracle group's `copyin_common_region`; expanding that original
entry gives 53 rather than 35 initial H2D arrays. A development ledger-metadata
finding correctly noted that regeneration changed its recorded reasons. Final
read-only auditing checks the regenerated ledger. These were auditor/source
selection corrections; no W3 source or frozen contract was changed and no final
finding is ignored.
