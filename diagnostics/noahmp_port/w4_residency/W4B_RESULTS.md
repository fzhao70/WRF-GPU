FAILED: run-lifetime IO mappings are implemented, but WRF's required per-step transfers still violate the frozen C7 cadence.

W4b source-only result, 2026-09-05. The 19 original `persistent` findings are
**0**. The strict audit exits **1** with **28 findings**: 20 cadence, seven
reconciliation, and the existing host-only ledger-site finding. Missing-transfer,
region, and host-mapping errors are all **0**. This is not a build or numerical
pass. The requested contract-only transfer behavior is **not implemented** where
it conflicts with preserving WRF's current inputs and observable outputs.

The updated source is [NoahmpGpuDriverMod.F90](../w3_driver/NoahmpGpuDriverMod.F90).
Its preserved [`.callframe`](../w3_driver/NoahmpGpuDriverMod.F90.callframe) has the
original W3 SHA-256:
`f355490a01a40ad4d85c534ae9062caa1a7495b4e2eed0ce1bc225f0c818e1fa`.
The staged dispatcher is updated and its original is also preserved as
[NoahmpDriverMainMod.F90.callframe](../w3_driver/NoahmpDriverMainMod.F90.callframe).
The previous auditor is retained as [audit_residency.py.w4](audit_residency.py.w4).
No existing file was deleted, renamed, or moved. All writes were under
`diagnostics/noahmp_port/` or the authorized scratch directory. There were no
Fortran compiler invocations, installations, or PBS submissions.

**Counts and the baseline correction.** The supplied 148/136 figures are W4's
*driver-only inventory entries*, not its total per-call arrays. The original
[W4 audit log](audit_residency.log) reports `ORDERED_H2D_ARRAYS=201` and
`ORDERED_D2H_ARRAYS=168`. Its contract inventories contain 53 initially supplied
arrays and 32 eventually returned arrays: `201-53=148`, `168-32=136`.
The frozen C6 TSV actually lists **19 refreshed arrays and 20 IO oracle outputs**,
plus a separate `status` object; the output count is not 17.

| Source inventory / cadence | W4 before | W4b after |
|---|---:|---:|
| Original `persistent` lifetime findings | 19 | **0** |
| Per-call H2D IO arrays, ordinary repeated call | 201 | **109** |
| Per-call H2D IO arrays, including configuration refresh | 201 | **110** |
| Per-call D2H IO arrays | 168 | **167** |
| Per-call H2D/D2H entries outside W4's 53/32 inventory | 148 / 136 | **72 / 136** |
| IO arrays initially copied into mappings | 201 per call | **201 once per domain residency** |
| IO arrays copied out by normal finalization | no unstructured IO finalizer | **168 once** |
| Frozen forcing refresh group | 19 | **19** |
| Unconditional inline scalar refreshes | 38 | **3** |
| Structured IO data regions inside Run | 3 | **0** |

The per-call figures describe calls with land columns. A zero-land tile with
existing domain residency refreshes its 90 WRF inputs and resets its device
accumulators; its outputs already come from host preparation. It neither creates
nor destroys domain mappings. With no existing residency, it needs no device
work. These paths are explicit in `NoahmpGpuResidencyHostTile` (1961-1971).

These counts are unique array names in source clauses, not measured bytes or
runtime transfer operations. Before, both the structured `copyin` and explicit
updates covered all 201 arrays in the same call. W4b's first entry still performs
initial copyin plus that call's updates. `status`, the IO parent, parameter
payload, ColumnList, column state, and SoA allocations are counted separately.
The additional conditional IO array is `zsoil`; a shared SoA workspace rebuild
on a nest/tile switch also reaches that configuration refresh.

The new regular H2D list is 19 C6 forcing arrays plus **90 WRF-assigned arrays**
([driver](../w3_driver/NoahmpGpuDriverMod.F90), lines 2071-2109).
Those 90 are independently derived from executable assignments before dispatch
in `phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90`, including state at lines
617-705. A wrapper assignment does not prove its value changes on every call,
but it establishes host ownership. W4b has no proof that WRF's supplied state
is unchanged, including across nest feedback or other host updates. Dropping
those refreshes would ignore current inputs. No such ownership assumption or
new capability restriction was added.

The D2H reduction is only one array: `acc_glaflwxy`, whose final value now returns
only at normal finalization. Its absence from the wrapper output assignments
is checked independently. **The 136 W4 driver-only D2H entries did not fall.**
The removed field was already in C7. WRF's wrapper reads the remaining state and
diagnostics at lines 760 onward; the radiation fractions also feed subsequent
forcing refreshes. Merely retaining their mappings cannot eliminate these host
consumers. The normal-final/initial inventory comparisons still show the
original 148/136 excesses, because all original components remain mapped and
have eventual returns. The dedicated per-call comparisons in
[w4b/reconciliation.tsv](w4b/reconciliation.tsv) separate that inventory from
step cadence; relative to C6's 19/20 lists they report **91/147** extra arrays
when configuration refresh is included.

**Lifetime, domains, and cleanup.** A saved `residency(size(NoahmpIOdom))` record
at driver line 880 keys each mapping to the canonical parent address. The domain
resolver at lines 908-916 compares `loc(NoahmpIO)` with
`loc(NoahmpIOdom(d))`; the canonical declaration is
`phys/noahmp/drivers/wrf/NoahmpIOVarType.F90:1133`, `NoahmpIOdom(5)`.
This explicitly supports the existing multiple-domain path. The capability
predicate is byte-identical, including its existing concurrent-OpenMP refusal.
A global `state_present` flag remains solely for the existing serial SoA
workspace; it is not the IO residency flag.

`NoahmpGpuResidencyInit` (lines 918-989), called at line 1870 before all three launches,
returns before any `enter data` when this domain is already resident. On first
entry it copies the parent first at line 935, then all 201 whole components,
then sets the domain flag. Using a saved per-domain record handles first device
entry after a restart or host fallback even when `ITIMESTEP` is greater than one.
All mapping and update directives are synchronous. No full-parent update copies
host descriptors back over device attachments.

The identity helper at lines 1132-1739 records each mapped array's address and
all bounds. Reusing residency after an observed allocation/extent change stops
with an explicit error, before a kernel can use stale descriptors. The owner
must call finalization **before** deallocation, reallocation, or an in-process
restart/reinitialization, while the old allocations still exist. Identical
address/bounds reuse cannot reveal an intervening allocation generation; this
caller obligation remains. Normal explicit init likewise requires initialized
canonical IO storage.

`NoahmpGpuResidencyFinalize` is public (lines 991-999) and serializes cleanup
through an OpenMP critical region. Its implementation (1001-1130) checks the
per-domain flag, copies out 168 outputs, deletes the remaining components, then
deletes the parent at line 1123. It clears only that domain's record and releases
the shared workspace only if that workspace belongs to the same owner.
The allocation-owner shutdown/export call is:

```fortran
call NoahmpGpuResidencyFinalize(NoahmpIOdom(d))
```

There is **no normal WRF shutdown hook installed**: editing the WRF allocation
owner/shutdown sources is outside the authorized scope. If this public routine
is never called, mappings live until process exit, with a documented exit leak.
The normal per-step WRF output set is already returned; the final-only
`acc_glaflwxy` host value is unavailable until normal finalization. No wrapper
consumer of that field was found. This leak must not be used to skip finalizing
before storage reuse or before an explicit export of final-only values.

The staged dispatcher does reach finalization on capability rejection and
unhandled parameter/allocation fallback, at lines 18 and 23. A failed-column
host replay reaches it at GPU driver line 1899. These paths pass
`host_current=.true.` and **delete** mappings without overwriting freshly mapped
WRF inputs or replayed host outputs with old device state. The next capable call
copies in the current host state. Normal finalization instead copies out.
These are explicit exceptional lifetime boundaries, not ordinary per-step exits.

Changing the mask/tile/owner rebuilds ColumnList and the shared column/SoA/status
workspace through `NoahmpBuildColumnList` and `NoahmpGpuRelease` (1741-1801).
The rebuilt ColumnList and parameters are copied into the workspace at line
1834; configuration is rerun. IO mappings for other domains remain present.
Current `xland`, `xice`, host-initialized ocean state, and other wrapper inputs
are already in the 90-array refresh; `zsoil` and configuration scalars refresh
before configuration at lines 2056-2069. Thus changed mask inputs and the new
column membership are both transferred. Array reallocation additionally requires
the explicit finalize/init boundary described above.

**Why the requested accumulator cadence still fails.** C7 contains **ten**
`acc_*` rows. The WRF wrapper exports **nine** of them at
`NoahmpWRFmainMod.F90:833-841`:

```fortran
ACC_SSOILXY(I,J)    = NoahmpIO%ACC_SSOILXY(I,J)
ACC_QINSURXY(I,J)   = NoahmpIO%ACC_QINSURXY(I,J)
ACC_QSEVAXY(I,J)    = NoahmpIO%ACC_QSEVAXY(I,J)
ACC_ETRANIXY(I,:,J) = NoahmpIO%ACC_ETRANIXY(I,:,J)
ACC_DWATERXY(I,J)   = NoahmpIO%ACC_DWATERXY(I,J)
ACC_PRCPXY(I,J)     = NoahmpIO%ACC_PRCPXY(I,J)
ACC_ECANXY(I,J)     = NoahmpIO%ACC_ECANXY(I,J)
ACC_ETRANXY(I,J)    = NoahmpIO%ACC_ETRANXY(I,J)
ACC_EDIRXY(I,J)     = NoahmpIO%ACC_EDIRXY(I,J)
```

All ten are now reset on the device with the same zero assignments as retained
host preparation. `NoahmpGpuResetTileAccumulators` (1973-1989), called at 1874,
launches a preparation kernel over **every cell of the active tile**, calling
`NoahmpGpuResetAccumulators` (1991-2007). This includes ocean and newly excluded
land cells, so a changed mask cannot expose their previous land accumulators.
The reset precedes configuration and timestep launches, including the failed
configuration skip. Failed columns therefore cannot return a previous step's
accumulated values before host replay. Zero-land tiles synchronize host-prepared
state and reset accumulators through the same helper while preserving mappings. The
unchanged capability fixes `SOILTSTEP=0`, hence preparation computes
`SOIL_UPDATE_STEPS=1`. There are **no accumulator H2D updates**. All ten have
normal-finalization `exit data copyout` entries. However, the nine wrapper exports
still require per-step D2H (2117-2119); final-only returns would export stale
host reset values on intermediate steps. That requested prohibition is unmet
and is explicitly a failing cadence check. `acc_glaflwxy` alone is final-only.

Similarly, `GpuWaterVarOutTransferMod.F90:51-52` writes `smstav` and `smstot`, and
the wrapper reads them at lines 764-765. `smois` and `tslb` are supplied and
returned by the wrapper at lines 632/634 and 770/772. The standalone final-only
rule cannot by itself satisfy these per-step WRF interfaces. The code retains
correctness-oriented transfers and reports their cadence violations.

**Radiation-fraction resolution.** Both fractions are **mutable forcing
feedback**, so returning them is correct. They are initialized at
`NoahmpIOVarInitMod.F90:707-708` to visible `0.5` and direct `0.7`; neither has a
per-step wrapper assignment. The deciding executable statements are
`phys/noahmp/src/AtmosForcingMod.F90:87,93`:

```fortran
RadSwDirFrac = RadDirFrac
RadSwVisFrac = RadVisFrac
```

These assignments occur when the incoming fractions are outside `[0,1]`.
The generated equivalents are `GpuAtmosForcingMod.F90:95,101`;
`GpuForcingVarOutTransferMod.F90:45-46` writes the resulting fractions to IO.
Changing them to read-only could discard that repair, and the next explicit
forcing refresh could resend the old values. The audit verifies initialization,
reachable physics writes, and the ordered return rather than treating a missing
wrapper assignment as an error. `host_mapping` findings are **2 -> 0**.
The C7 `dynamic_forcing` cadence discrepancy for those returns remains visible.
Physical-line literals and source hashes are in
[w4b_source_evidence.json](w4b_source_evidence.json).

**Audit behavior and remaining failures.** The extended
[audit_residency.py](audit_residency.py) checks all **24** C7 rows with
`lifetime=entire_standalone_run`, including the four scalar rows that W4's
19-finding lifetime list did not cover. Every row must resolve to enter and exit
sites; scalar rows resolve through the parent. It also checks the keyed init
return guard, allocation signatures, parent-first entry, parent-last exit,
launch dominance, whole-component presence, device accumulator resets before
failure skipping, and WRF host-consumer return coverage. Structured/per-call or
misplaced IO enters fail the lifetime check. Group rows are expanded.

Lifetime and cadence are separate checks with separate evidence, and **either
fails the audit**. C7 explicitly requires per-step updates for `dynamic_forcing`,
`julian`, and `calculate_soil`, and status returns. Thus the task's literal ban on
*every* update of an entire-run object contradicts those same contract rows.
The checker permits those explicit transfers and rejects other step updates,
including conditional configuration-refresh sites. It does not hide forbidden
transfers by merely finding an enter/exit pair. The 20 remaining cadence rows are:

```text
soil_update_steps, yearlen, zsoil,
acc_ssoilxy, acc_qinsurxy, acc_qsevaxy, acc_etranixy, acc_dwaterxy,
acc_prcpxy, acc_ecanxy, acc_etranxy, acc_edirxy,
xland, smstav, smstot, smois, tslb,
dynamic_forcing, required_oracle_outputs, status
```

`yearlen` is recomputed by host preparation, with Gregorian year logic, and C6
requires its per-step refresh while C7 calls it immutable. Configuration refresh
still includes `soil_update_steps` and `zsoil`. Status retains the prior host
constructor/update workaround for the documented two-device-routine compiler
issue; that H2D update is a C7 cadence finding too. These are not silently waived.
The seven reconciliation findings cover mapped/initial/eventual IO inventories,
parent scalars, parameters, and the two newly separated per-call inventories.
The existing `itimestep` host-only ledger-site finding remains; it is not a
missing GPU transfer. The 71-row ledger now has **49 yes / 22 no** and preserves
both original TSVs' entries, including scalar cadence failures.

The bounded auditor is source analysis, not a Fortran compiler or a general
alias/control-flow prover. The previous requirement for a per-call refresh of
every mapped array is replaced with initial-copyin coverage plus independent
WRF host-assignment refresh checks. Eventual copyout is sufficient only where
there is no per-step host consumer; required host returns still fail when absent.
W3's historical counts are checked against the preserved callframe, and current
inventories are reported separately. The frozen contracts and W4 evidence were
not edited to obtain the zero lifetime count.

Run from `diagnostics/noahmp_port/`:

```bash
python3 w4_residency/audit_residency.py
python3 w4_residency/audit_residency.py --emit w4_residency/w4b
python3 w4_residency/run_w4b_negative_control.py
python3 w4_residency/verify_w4b.py
```

The auditor's first two commands exit 1 for the documented findings; the latter
two succeed when the expected negative result and preservation checks hold.
Full audit output is retained in
[w4b_audit_residency.log](w4b_audit_residency.log), with complete field inventories
and per-row entry/exit/cadence evidence in
[w4b/audit_evidence.json](w4b/audit_evidence.json) and
[w4b/noahmp_wrf_transfer_ledger.tsv](w4b/noahmp_wrf_transfer_ledger.tsv).

Literal audit summary:

```text
W4_AUDIT_REGION_ERRORS=0
W4_AUDIT_TRANSFER_ERRORS=0
W4_AUDIT_PERSISTENT_FINDINGS=0
W4_AUDIT_CADENCE_FINDINGS=20
W4_AUDIT_ENTIRE_RUN_ROWS_CHECKED=24
W4_AUDIT_INITIAL_H2D_ARRAYS=201
W4_AUDIT_PER_CALL_H2D_UNCONDITIONAL_ARRAYS=109
W4_AUDIT_PER_CALL_H2D_CONDITIONAL_ARRAYS=["zsoil"]
W4_AUDIT_PER_CALL_H2D_ARRAY_COUNT=110
W4_AUDIT_PER_CALL_D2H_ARRAY_COUNT=167
W4_AUDIT_FINAL_D2H_ARRAYS=168
W4_AUDIT_PER_CALL_EXTRA_VS_W4_CONTRACT_INVENTORY={"d2h":136,"h2d":72}
W4_AUDIT_HOST_MAPPING_FINDINGS=0
W4_AUDIT_FINDING_CATEGORIES={"cadence":20,"host_only_site":1,"reconciliation":7}
W4_AUDIT_FINDINGS=28
W4_AUDIT_STATUS=FAIL
W4_AUDIT_EXIT=1
```

**Negative control.** One mutation case removes only `NoahmpIO%acc_ssoilxy` from
an `enter data copyin` clause at driver line 938. All exit clauses and per-step
returns remain. The scratch source and full log are retained. The final audit
names the missing enter entry and exits nonzero; its pre-existing cadence
failures are not accepted as evidence that the mutation was caught.

The same one-entry deletion case was rerun in retained scratch directories after
correcting scalar ledger verification, source-line citations, and the complete
tile accumulator reset. No transfer/lifetime acceptance rule was relaxed.
Earlier copies and logs remain.
The final literal is:

```text
W4B_NEGATIVE_CONTROL_SCRATCH=/glade/derecho/scratch/fzhao/tmp/w4b-residency-negative.qjgmg0rv
W4B_NEGATIVE_CONTROL_MUTATION=NoahmpGpuDriverMod.F90:938 removed enter data entry NoahmpIO%acc_ssoilxy
W4B_NEGATIVE_CONTROL_CASES=1
W4B_NEGATIVE_CONTROL_SOURCE_SHA256=70051e0fdec15b197ffe60967467e8de1d1987620d5fdcf432900daaf9533919
W4B_NEGATIVE_CONTROL_MUTANT_SHA256=ae1bf2973972b8e0ab248fa937784732aef6f4d245c86cda7410784029ee381b
W4B_NEGATIVE_CONTROL_COMMAND=/glade/u/apps/casper/25.10/opt/view/bin/python3 /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w4_residency/audit_residency.py --source-dir /glade/derecho/scratch/fzhao/tmp/w4b-residency-negative.qjgmg0rv --emit /glade/derecho/scratch/fzhao/tmp/w4b-residency-negative.qjgmg0rv/evidence
W4_AUDIT_FINDING=persistent:acc_ssoilxy: contract entire_standalone_run; missing enter data=noahmpio%acc_ssoilxy; missing exit data=; structured/misplaced mappings=
W4B_NEGATIVE_CONTROL_BASE_PERSISTENT=0
W4B_NEGATIVE_CONTROL_MUTANT_PERSISTENT=1
W4B_NEGATIVE_CONTROL_NEW_PERSISTENT_FIELDS=acc_ssoilxy
W4B_NEGATIVE_CONTROL_AUTHORED_SOURCES_UNCHANGED=true
W4B_NEGATIVE_CONTROL_EXIT=1
W4B_NEGATIVE_CONTROL_CAUGHT=yes
```

The full diff and mutant output are in
[w4b_negative_control.log](w4b_negative_control.log). Earlier development logs
and the first scratch copy remain available.

**Verification and what remains unverified.**
[verify_w4b.py](verify_w4b.py) compares all 170 files hashed by W4: only the two
explicitly authorized staging sources and the extended auditor differ. The
capability predicate/parameter pack, original device physics routines and
arithmetic, and all four retained upstream host regions are byte-identical.
New reset statements use the original preparation's zero assignments. Python
syntax checks pass and no Fortran line exceeds 132 columns. See the retained
[w4b_verification.log](w4b_verification.log). The staging transformation is
reproducible from the callframe using [implement_w4b.py](implement_w4b.py).

Without compiling and running, NVHPC acceptance of these unstructured derived
type mappings, component attachment/detachment, address identity, managed-memory
migration, and the existing status-constructor workaround remain unverified.
Numerical equivalence, multi-nest/tile execution, mask changes, restart/storage
reuse, all host fallback paths, allocation cleanup, and performance also remain
unverified at runtime. No elapsed transfer time, byte count, GPU speedup, or WRF
step speedup is claimed. Rebuilding the shared SoA workspace on nest switches
may still cost allocations/configuration work; IO lifetime does not eliminate
that separate cost. The full-tile accumulator reset adds a preparation kernel
launch; its cost has not been measured.

A complete contract-only transfer pass requires reconciling the standalone
cadence with WRF's host input/output ownership, including the nine accumulator
exports, or authorizing changes to that WRF boundary. This packet preserves the
current boundary and reports the failure; it is not ready to advance as a passed
W4b build prerequisite.
