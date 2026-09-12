# YSU wrapper equivalence oracle

From the WRF root:

```bash
bash phys/ysu_gpu_oracle/run_wrapper_oracle.sh
bash phys/ysu_gpu_oracle/run_wrapper_mutants.sh
bash phys/ysu_gpu_oracle/run_stage2.sh
```

The production wrapper initializes cloud-water and cloud-ice tendency scratch
to positive zero in both its GPU branch and host fallback. P1/P2 retain exact
comparison of every output. P3/P4 explicitly exclude only the disabled cloud
tendencies that are undefined in the original wrapper, and require every new
tile element of those fields to be bitwise positive zero. All other outputs
retain exact comparison. P6 remains a finite smoke test.

## Sources and compilation

`module_bl_ysu_ref.F` is the original wrapper with exactly these identifier
changes: module `module_bl_ysu_ref`, public entry `ysu_ref`, `use bl_ysu_ref`,
and `call bl_ysu_run_ref`. Comments and all computations remain unchanged.
`prepare_wrapper_sources.py` checks that restriction on every build. The
reference scheme is the existing `bl_ysu_ref.F90`, not the refactored scheme.

Every compilation and link uses `nvfortran -O0 -Mnofma -Kieee -Mfree` from
`nvhpc/25.9`. There is no `-acc`: the production wrapper's new non-BEP branch
executes serially on the host. The existing source-level
`NEED_B4B_DURING_CCPP_TESTING=1` definitions remain active, including the
wrapper's division by `pi3d`. The test raises its stack limit for full-memory
comparison temporaries. Builds and compiler temporaries stay in `tmp_wrap/`;
nothing is deleted. NVHPC's existing zero-size-array warnings are retained.

## Tracer coverage and its necessary limitation

The real wrappers have **no tracer arguments**: `nmix=0` is a local parameter,
and `qmix`/`rqmixblten` are local zero-sized arrays. Consequently, the public
WRF interface cannot exercise `nmix=3` or expose tracer tendencies.

Each P1-P4 profile therefore runs two cases, in this order:

1. The actual untouched production wrapper and the required renamed original
   wrapper, both with their native `nmix=0`.
2. Clearly named test-only wrapper copies with `nmix=3`. These copies append
   `qmix`/`rqmixblten` to their arguments and turn the local storage into input
   and inout dummy storage. Modules and entry points have a `_tracers` suffix.

The copies are generated under each `tmp_wrap/` build directory, including
mutant directories. Both copies receive identical storage edits. The script
reverses those edits and asserts byte equality with each input source. No
gather, scatter, call, flag, arithmetic, or scratch initialization changes.
The unmodified `module_bl_ysu_ref.F` is retained separately and is also compiled
and executed in every build. Thus P5 is covered in **each** of P1-P4; the
three-tracer result is explicitly a test of the otherwise dormant wrapper
loops using exposed storage, not a claim that production accepts tracers.

## Data and comparisons

The memory extent is `(-2:35,1:61,-2:35)` and the tile is
`(1:32,1:60,1:32)`. The horizontal memory stride is 38, while the tile width is
32. Enclosing input/output objects are allocated; their array components have
the full WRF memory bounds. Identical deep copies are supplied to each wrapper.

The fixed integer seed is `24681357` and the explicit recurrence is
`seed = modulo(48271_int64*seed,2147483647_int64)`. There is no compiler RNG.
The profiles use the same physical ranges as `ysu_oracle.F90`, with varying
temperature, pressure, winds, moisture, tracers, and vertical spacing. Every
row contains stable/convective columns over both land and water. Input halos
are poisoned with `-7777`; the required upper pressure interface at level 61
is populated. Output storage starts at `-12345.25`, except the initialized
10-m winds and integer sentinel. BEP is always disabled so the new branch is
selected. BEP optional arrays are present in P1/P3 and absent in P2/P4.

P1/P2 enable both cloud flags, P3/P4 disable them. P1/P3 disable topdown mixing;
P2/P4 enable it. Both topographic optionals are present throughout P1-P4.

All 15 requested output fields are compared across full memory, including
every halo and unused level, except `rqcblten` when `flag_qc=F` and `rqiblten`
when `flag_qi=F`. Each such exclusion prints its name and the reference's
uninitialized-scratch reason. Its replacement `ZERO-CHECK` covers every tile
element written by the new wrapper and compares integer representations against
positive zero; negative zero, nonzero values, and nonfinite values all fail.
Every other real comparison transfers values to same-size integers; signed
zeros count as differences, and matching nonfinite values also fail. Integer
`kpbl2d` uses exact integer comparison. Error status and success-message
agreement are checked separately.

Each profile prints one table accumulated over its native and tracer cases:

- 3-D outputs: 176,168 elements (2 times 38 times 61 times 38).
- `rqmixblten`: 264,252 elements (zero native plus 3 times 38 times 61 times 38).
- 2-D outputs: 2,888 elements (2 times 38 times 38).
- Disabled cloud `ZERO-CHECK`s: 122,880 elements (2 times 32 times 60 times 32).

`first_bad_index` is one-based in the concatenation of these two cases, in
Fortran order, or zero when equal. Stderr reports the first mismatch for each
field in each case, including profile, `nmix`, local flat index, actual WRF
coordinates, decimal values, and exact hexadecimal bits.

P6 invokes only the new **native** wrapper, with both topographic optionals
absent, clouds enabled, and topdown mixing enabled. It checks only completion
and `ieee_is_finite` for every real tile output; integer values are finite and
the native tracer extent is empty. The original wrapper is never invoked with
absent topographic optionals. P6 is explicitly a smoke test.

## Fix: deterministic cloud-disabled outputs

The scheme's `qctnp`/`qitnp` arguments are `intent(inout)` and remain unwritten
when their respective flags are false. The original wrapper passes uninitialized
row scratch and scatters it unconditionally, defeating the PBL driver's output
zeroing. The GPU branch originally had the same defect with column scratch.

Both production gather loops now zero only the cloud-water and cloud-ice
tendency staging before the scheme call. The scatters and physics are unchanged.
The original reference wrapper, scheme, and both `.pre-gpu` files are unchanged;
their undefined disabled-cloud outputs cannot supply an identity expectation.
Stage 2's byte audit permits exactly the host initialization comment and two
assignments, and continues to reject any other change to the original fallback.

## Negative controls and saved verification

W1 changes only the GPU-branch `u3d` gather from `(i,k,j)` to `(i,k,j+1)`.
W2 scatters `exch_m_col` into `exch_h`. W3 omits the `kte+1` pressure interface
from the column gather. W4 deletes only `rqiblten_col(k) = 0.` from that gather.
The mutation script asserts a single exact replacement inside the GPU branch
of a copy in `tmp_wrap/W1`, `W2`, `W3`, or `W4`. Production
and both backups are protected by before/after SHA-256 checks.

The negative-control runner first requires an unmutated control to exit 0,
pass P1-P4, and pass both P3/P4 zero checks. It validates the exact exclusion
set, reasons, remaining comparison fields, and full tile zero-check counts.
W1-W3 must exit 1 normally, produce four `WRAPPER: FAIL` verdicts, and introduce
a mismatch in both P1/P2: `rublten` for W1, `exch_h` for W2, and `rqvblten`
for W3. W4 must exit 1 normally and fail `rqiblten`'s zero check or identity
comparison in at least one profile. If uninitialized storage happens to contain
positive zero and W4 survives, the runner explicitly reports `W4 NOT DETECTED`
and fails. Crashes and compilation failures never count as detection.

The final runs are saved as `wrapper.stdout.txt`/`wrapper.stderr.txt`,
`wrapper_mutants.stdout.txt`/`wrapper_mutants.stderr.txt`, and
`wrapper_stage2.stdout.txt`/`wrapper_stage2.stderr.txt`. Full control/mutant logs
remain in their build directories. `wrapper.stack.*.txt` retains early runtime
diagnostics; it is not an acceptance result.
