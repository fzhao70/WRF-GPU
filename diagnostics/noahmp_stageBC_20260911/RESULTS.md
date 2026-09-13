M0: update device is a NO-OP under mem:managed

Stopped at Step 1. The six forcing components have no explicit upload bytes to
remove in this build and fixture, so Stage B and Stage C are closed for this
track. No Stage B/C source change, candidate, mutant, or timing campaign was
made. This finding concerns the explicit update directives; the notification
trace does not measure unified-memory page migration.

The completed measurement is job **5910196.casper-pbs** on **casper36**,
`exec_vnode = (casper36:ncpus=8:ngpus=1:mem=209715200kb)`, PBS exit **0**.
All counts below belong to this node and job. There was one completed fixture
trace, so repeat spread is **not measured / not applicable to a timing claim**.
Submission accounting is **2 accepted PBS jobs; 3 of 5 qsub calls used**,
conservatively including a client-side rejection that created no job.

The runtime used `NVCOMPILER_ACC_NOTIFY=3` and `WRF_NOAHMP_PROFILE=detail`.
It completed all **120 steps**, **480 wrapper records**, and **120
NoahmpGpuRun kernel launches on each of four ranks**, with no host fallback.
The update helper is called before that kernel in the pinned compiled source
at line 1876. The forcing directives are original F90 lines **2087/2088**,
compiled `.tmp.f90` lines **2083/2084**.

| Forcing component | Helper upload events, all ranks | Total upload bytes | Bytes/model step, all ranks |
|---|---:|---:|---:|
| DZ8W | 0 | 0 | 0 |
| T_PHY | 0 | 0 | 0 |
| QV_CURR | 0 | 0 | 0 |
| U_PHY | 0 | 0 | 0 |
| V_PHY | 0 | 0 | 0 |
| P8W | 0 | 0 | 0 |

The helper emitted no transfer events on any rank. Attribution uses routine,
pinned compiled-source line, and component name, counts each rank once, and
excludes startup and other components sharing a directive. See the
[machine-readable M0 summary](jobs/5910196.casper-pbs/wrf/m0_summary.json),
[empty target-event ledger with header](jobs/5910196.casper-pbs/wrf/six_component_events.csv),
and retained `wrf/rsl.error.0000` through `.0003` in the job directory.

Notification observation has a positive control: the separately built static
`SAVE` array reported exactly **64 bytes uploaded and 64 bytes downloaded**
under the same compiler and managed-memory flags, and its value check passed.
The [calibration log](jobs/5910196.casper-pbs/calibration.log) retains those
events. WRF itself reported **1,003 other GPU-driver transfers per rank**,
**4,012 total**, including **480 four-byte uploads each** of `julian`,
`calculate_soil`, and `yearlen` across the four ranks. Thus notification was
active inside WRF throughout the run. Those events are retained in the
[full driver ledger](jobs/5910196.casper-pbs/wrf/all_driver_transfer_events.json).

History identity **PASS**: the complete history file SHA256 is exactly
`9143cb696c5acad3d1209956038567a0176cf9749a91f268b36390e92b44bb4d`.
All eleven `md5sum -c inputs.md5` entries passed
[before](jobs/5910196.casper-pbs/wrf/input_verification_before.txt) and
[after](jobs/5910196.casper-pbs/wrf/input_verification_after.txt) WRF.
Only the executable line differs from the original host-fixture pin; the
[pin diff](evidence/inputs.md5.diff) documents it. The namelist, wrfinput,
tables, and copied profile parser are unchanged. A change-specific negative
control is **not applicable because M0 triggered the required stop before any
change**. No mutant was built, and the notification calibration is not claimed
as a negative history-control test.

The retained `-Minfo=accel` output says:

```text
noahmpgpuupdatechangedinputs:
   2083, Generating update device(noahmpio%u_phy(:,:,:),noahmpio%t_phy(:,:,:),noahmpio%qv_curr(:,:,:),noahmpio%v_phy(:,:,:))
   2084, Generating update device(noahmpio%p8w(:,:,:),noahmpio%dz8w(:,:,:),noahmpio%glw(:,:),noahmpio%swdown(:,:))
```

Those compiler messages alone do not establish transferred bytes; M0 measured
zero. The [compiler log](evidence/driver_Minfo_accel.log) and
[command record](evidence/driver_compile.command.json) are retained. The
noncontiguous-section lowering trap was **not exercised**: no narrowed section
was compiled after the zero-byte gate. Stage C's allocation-bound checks were
likewise not reached.

Placement was adapted for this traffic diagnostic. The four-GPU request on
casper29, and then on compatible Cascade Lake V100 nodes, was estimated to
wait almost a day. The completed M0 used **four MPI ranks sharing one allocated
V100 32GB on casper36**, with the required PBS GPU binder. Each rank saw the
same assigned UUID, recorded in
[gpu_binding.jsonl](jobs/5910196.casper-pbs/wrf/gpu_binding.jsonl).
Three other jobs occupied other resources on the node; before/after node
snapshots are retained. **No timing or speedup is claimed**, no pinned timing
was substituted as a control, and there is no baseline/candidate timing pair
or repeat spread. This is an explicit-transfer observation on the stated
placement, not a four-GPU performance measurement.

| qsub call | PBS job | Node | Outcome |
|---|---|---|---|
| 1 | None | None | Unsupported `qsub -d` option rejected locally; no job created |
| 2 | 5910156.casper-pbs | casper36 | Stopped before WRF: `ncarenv` reset the generic shell `WORK` variable |
| 3 | 5910196.casper-pbs | casper36 | Prefixed shell variables fixed; calibration, WRF, identity, and M0 passed |

Resource alterations of the queued second call did not submit new jobs.
The [successful final PBS record](evidence/qstat_M0_final.json), failed-job
record, submission records, and original/submitted scripts are retained under
`evidence/`. **No allocation or run used casper25.**

M0 reused an unchanged copy of the post-Stage-A executable, SHA256
`7ad05ef97cd1a4cd865425bcc24a3bacff651dd1a9f61701fd986cfc95af7556`.
Its GPU-driver object matches the retained W8 object byte for byte. The
745-member archive preserves W8 member order, including its duplicate member;
only the already-landed profiling/Stage-A IO and wrapper objects differ from
W8. See [binary provenance](evidence/binary_provenance.json).
The W8 archive was copied from the worked example's retained build inputs;
the named W8 `binaries/` directory contains executables only.
No WRF object was recompiled and no WRF binary was relinked for M0.

All artifacts and edits are under `diagnostics/noahmp_stageBC_20260911/`.
**No live source was edited. `main/wrf.exe` and `main/ideal.exe` were not
overwritten. No compile/make, git add, git checkout, or git commit was run.**
The [preservation check](evidence/preservation_verification.json) confirms
all 21 selected protected source/configuration/binary/fixture files remain
byte-identical. No write was made to either prior measurement directory,
the original reanchor fixture, or the concurrent task's directory.
