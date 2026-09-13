This directory owns the M0 measurement and any conditional Stage B/C work.

M0 is the first decision gate. No Stage B/C source edit, candidate build,
negative-control build, or timing campaign is authorized by an unmeasured
assumption that the forcing directives transfer bytes. A zero-byte M0 result
closes both stages as requested.

The copied post-Stage-A executable is SHA256
`7ad05ef97cd1a4cd865425bcc24a3bacff651dd1a9f61701fd986cfc95af7556`.
It is reused unchanged for M0. Its 745-member archive has the original W8
member order; only the two previously enabled profiling/Stage-A objects differ.
The GPU-driver object matches the retained W8 compiler record byte for byte.
See `evidence/binary_provenance.json` and `evidence/copied_input_pins.json`.
No WRF compilation or relinking is needed for this observation-only run.

The named W8 binaries directory contains executables only. Its corresponding
retained archive was copied from the worked example's
`noahmp_g_input_map_20260911/build_inputs/libwrflib.W8_G.a`.

`stage_m0.py` copies all checksum-listed reanchor fixture files and the original
parser, preserving the original host pin. The run pin changes only `wrf.exe`
to the post-Stage-A executable; `evidence/inputs.md5.diff` records that change.
Every WRF launch runs `md5sum -c inputs.md5` before and after execution.

`m0_measure_update_device.pbs` adapts the supplied phase11 M0 script to this
workspace, the 120-step fixture, post-Stage-A executable, and runtime detail
profiling. `NVCOMPILER_ACC_NOTIFY=3` is used for the known static 64-byte
upload/download probe and for WRF. All four MPI rank streams are retained.
The probe is compiled with NVHPC 25.9 and the specified managed-memory flags.

`analyze_m0.py` requires the exact history SHA256, all 120 steps, 480 wrapper
records, 120 NoahmpGpuRun launches per rank, and successful calibration.
It attributes transfers by routine, pinned compiled-source line, and component.
It counts each rank once, excluding duplicate RSL representations, startup
transfers, unrelated arrays on the same directive, and managed-memory page
migration. Compiled source lines 2083/2084 correspond to the two forcing
directives, which the retained compiler log says it generates.

M0 is a traffic diagnostic, with no performance timing claim. A four-rank M0
run sharing one allocated V100 can establish directive traffic and history
identity if four GPUs remain queued. The analyzer records actual allocation,
GPU UUIDs, node sharing, and hostname rather than assuming an exclusive node.
Any subsequent performance comparison requires its own four-GPU, exclusive,
same-node baseline and candidate campaign.

Submission records count qsub invocations conservatively, including an initial
client-side option rejection that created no job. Resource alterations of the
queued job are separately recorded and do not submit another job. The total
qsub-call limit is five. All writes are confined to this directory; no live
source, shared fixture, main executable, or Git index/commit is changed.
