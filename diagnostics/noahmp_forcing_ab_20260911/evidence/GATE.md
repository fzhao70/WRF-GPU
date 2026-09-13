# Stage A correctness gate

`run_gate.sh` is prepared for later execution. It has **not been run or
submitted**. No model correctness result is claimed by this staging packet.
`verification_output.txt` records offline checks of the implementation and
synthetic inputs; those are not G1/G2/G-neg results.

The required result is identical **stored value bits in every wrfout variable,
every record, every output file**. No arithmetic, ordering, or precision changes
are part of Stage A. A nonzero numerical tolerance would hide a missed reader.

| Gate | What is executed and required | What failure means |
| --- | --- | --- |
| G0 | The candidate's permanent KTS assertion survives the entire R7 combo run. | The assumed wrapper contract is false; stop and investigate initialization/decomposition. |
| G1 | Rebuilt R7 G control versus Stage A candidate, both through the GPU path, same 600-step R7 combo inputs. Every raw variable value must match. | A missed reader, stale build/input, unexpected dispatch, or nondeterminism invalidates the proposed identity claim. Do not accept a tolerance. |
| G2 | Fresh control and candidate builds with the same test-only `capable = .false.` dispatcher override, exercising the existing host loop. Repeat the complete byte gate. | The host arm consumes something the reduction failed to preserve, or the controlled experiment is invalid. Passing G1 alone does not cover this arm. |
| G-neg (mandatory) | A fresh Stage A build deliberately omits the single `P8W(I,NoahmpIO%KTS+1,J)` assignment. The same G1 comparison must return a real byte mismatch. | If comparison returns 0, **overall FAILURE: G-neg did not fail**. The fixture/observables or comparator cannot detect this deliberately missed reader. |

G1 must pass before G2; G2 must pass before G-neg. Compilation errors, incomplete
WRF runs, missing variables/files/records, unsupported data types, missing trace
evidence, and comparator invocation errors fail the entire gate. In particular,
a negative-arm build error, crash, or missing output is **not** accepted as a
successful negative control. G-neg succeeds only on comparator status 1 after
a completed GPU run; status 0 and status 2 are failures. The negative tree and
failure output are retained. Nothing needs to be restored or deleted.

The pressure midpoint actually reads `KTS+1` in the host and GPU transfers
(`ForcingVarInTransferMod.F90:44`, `GpuForcingVarInTransferMod.F90:50`). A fresh
negative process starts that uncopied level with `undefined_real=-9999.0`
(`NoahmpIOVarInitMod.F90:593`; `utility/Machine.F90:22`). We expect the missing
copy to change outputs, but the gate measures that expectation rather than
assuming the sentinel guarantees an observable failure.

## Existing comparator and additional exact check

The script invokes the existing
`/glade/derecho/scratch/fzhao/WRF-GPU/phase0/harness/compare_nc.py` for **each**
wrfout pair with `--tol-rel 0 --rad-tol 0 --vars <all numeric variable names>`.
No changes are made to that file. Its diagnostic reports are retained inside
`G1.log`, `G2.log`, and `G-neg.log`.

The plan overstates what that command alone proves:

- `last_time()` selects only the last Time record and converts values to float64.
- Default variables are a subset; missing variables can be SKIP rather than failure.
- `ABS_FLOOR` remains active even with `--tol-rel 0`, and radiation has a separate
  relative override unless `--rad-tol 0` is supplied.
- `np.array_equal` after conversion is numerical equality, not bit equality:
  it misses signed-zero differences, among other representation distinctions.

`compare_all_bits.py` therefore also checks the exact output-file set,
variable/dimension sets, dimension lengths, variable dimensions/dtypes/shapes,
and every record of every variable, including character `Times`, scalars, and
variables without Time. It disables netCDF automatic masking, scale/offset
unpacking, and character conversion; compares the typed arrays' bytes; and
preserves signed zero, fill-value bits, and NaN payload distinctions. It never
casts these arrays to float64. It rejects object/variable-length types rather
than silently guessing. The current fixture uses classic netCDF (`io_form_history=2`).
Container encoding and global run-description attributes are not model variable
values and are not compared. The native stored values are the literal-identity
criterion; the existing comparator's more permissive verdict cannot override it.

Offline synthetic checks confirmed that an early-record one-ULP change, a
signed-zero change, and a character change fail this byte gate even when the
existing comparator's final numeric record passes. See `verification/compare_*.log`.
The small synthetic netCDF files remain in `verification/ref` and `verification/test`.

## Rebuild and exercise proof

First submit the **build-control** mode, then validate the rebuilt control's
R7 G timing baseline as described in README.md. It copies the retained source
at
`/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.G.5846346.casper-pbs.8UAP0z/tree`
into a fresh workspace directory and rebuilds it. It never uses today's live
`main/wrf.exe` as the control. The R7 arm manifest identifies G's radiation
source commit as `a7e95a5eabeca9cad830cbcd8eacb6bcde527c5b`. All 40 original WRF
driver F90 files in the census, including the wrapper, match this retained tree;
the three radiation hashes are verified against its recorded arm manifest.

`GATE_MODE=check` takes `GATE_CONTROL_RUN`, verifies the control binary's saved
hash, and makes fresh candidate, host-control, host-candidate, and negative
source trees from the rebuilt control's source. Existing binaries/objects/mods/
archives are excluded, and each tree compiles `./compile -j 1 em_les`. Compiler
flags and the R7 compiler recorder are retained; its `W5_BUILD_TREE` and
`W5_LOG_DIR` point inside the new arm. Only the absolute source-root override is
rewritten in configure.wrf. The generated Registry input is regenerated as in
the recorded build. The two WRFDA-only `crtm_coeffs` links, which escape the
retained tree, are excluded; every other copied build symlink must be relative
and resolve within the independent tree. Em_les uses no WRFDA coefficient link.

The **production patch** changes only `NoahmpWRFmainMod.F90`. G2's dispatcher
change exists only in its two test trees. The forced-host marker is emitted
from the actual `NoahmpDriverMain` dispatch site; the capability predicate is
bypassed without changing any physics option. The unchanged `else` arm then
calls `NoahmpDriverHostLoop`. This is more direct than inventing a nonexistent
Noah-MP environment switch or setting `ACC_DEVICE_TYPE=host`, which would not
prove use of the WRF host fallback dispatcher.

All model runs use four MPI ranks, four V100 GPUs, one OpenMP thread per rank,
and the existing PBS GPU binder. Runtime input files are copied (not linked)
from R7's SHA-pinned asset manifest. The identical retained combo `wrfinput_d01`
is used in each arm; no independent ideal initialization can create an A/B
input difference. The original 600-step namelist and output cadence are retained.

`NVCOMPILER_ACC_NOTIFY=1` supplies dispatch evidence. Every GPU arm must show
exactly 600 `NoahmpGpuRun` launches on **each** rank, no fallback/replay report,
600 consecutive completed model timestamps, and WRF success. Every G2 arm must
show 600 forced-host markers on each rank and zero NoahmpGpuRun launches. The
script checks model completion and output existence as well. RSL and captured
rank stderr streams are compared, never blindly concatenated and double counted.
The parser was checked against the retained four-rank 61-step R7 trace.

Use an existing Python environment containing numpy/netCDF4. The default
`/glade/u/apps/opt/conda/envs/npl/bin/python` imports both successfully on this
node; `COMPARE_PYTHON` may select another existing interpreter. No dependencies
are installed. The deferred fresh builds require substantial GPU allocation
time and disk space; evidence survives a job walltime limit, and a timed-out
job has not passed the gate. No cleanup command is included.
