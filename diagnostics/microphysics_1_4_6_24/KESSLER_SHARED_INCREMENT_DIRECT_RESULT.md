# Kessler shared-rounded-increment direct result

Status: **PASS**, superseding the arithmetic/source candidate used by full-WRF
build job 5565570 and its calibration attempts.  Those older artifacts remain
retained as diagnostic history; they are not acceptance evidence for the final
candidate.

## Accepted candidate

The literal temporary assignment `ppt=ppt*1000.` was not sufficient under
NVFORTRAN 25.9: production compilation contracted both counter updates back to
FMA.  The accepted source uses the CUDA round-to-nearest multiply intrinsic in
the WRF OpenACC preprocessing branch and an ordinary multiply in the host
branch:

```fortran
#ifdef WRF_OPENACC
   USE cudadevice, ONLY: __fmul_rn
#endif
...
#ifdef WRF_OPENACC
      ppt=__fmul_rn(ppt,1000.)
#else
      ppt=ppt*1000.
#endif
      RAINNCV(i,j)=RAINNCV(i,j)+ppt
      RAINNC(i,j)=RAINNC(i,j)+ppt
```

Candidate SHA-256:
`cb4a7543fc0a0c1ec38d21d754f100c1f8e90d72f3a190e818bfabaa4f5e1dca`.

## Retained V100 gate

- PBS job: `5565742.casper-pbs`, scheduler state `F`, exit status `0`, walltime
  `00:00:18`, V100-32GB on `casper36`.
- Result directory: `kessler_shared_increment_direct_job5565742/`.
- Submitted PBS SHA-256:
  `c7fc149c75f10b43583644007106f12965ae2f41f2be1ab936bb4f6197b9c5a7`.
- Final `job.log` SHA-256:
  `afa8a3027e2975986d5906a9c29a26cc47211fdaa6f96d3a8bead31b7b18016f`.
- Manifest SHA-256:
  `1497a646cbefc3700e2aae8abbe5943d489c57b41c3c57d1fd4a08a356fb1fb9`.
- Retained checksum-table SHA-256:
  `90cfcf405e9044ed1589013be623ac26900063f949da1e6dd4b9d1452aa10b5d`.
- Independent checksum replay: `246/246` retained entries OK; 248 regular
  files total (`job.log` and `retained.sha256` are intentionally outside their
  own table), 0 symlinks, 0 other filesystem objects.

## Exact source-attribution result

All 30 declared relations matched their expectations.  The only deliberately
different baseline/candidate records were forced-case `RAINNCV`, in both normal
and strict GPU modes.  For each arithmetic mode independently:

- forced, warm, dry, and the 32-call nonzero-RAINNC accumulation oracle had
  byte-identical baseline/candidate prognostic state;
- their accumulated `RAINNC` deltas were byte-identical;
- warm, dry, and accumulation-oracle final-call `RAINNCV` were byte-identical;
- forced `RAINNCV` changed, as required, because baseline overwrites split
  sedimentation increments and the candidate accumulates them.

The accumulation oracle starts `RAINNC` nonzero and invokes Kessler 32 times.
Its retained `rain_delta` is the total across 32 calls, whereas its retained
`RAINNCV` is the final call's timestep increment.  They are therefore not
supposed to equal one another.  The relevant proof is that each stream is
separately byte-identical between same-mode baseline and candidate.

The candidate per-call accounting contract (`RAINNC delta == RAINNCV`) was
literal float32/byte exact for forced, warm, dry, and nonunit-`kts` fixtures.
The baseline forced case reproduced the known nonzero defect.

## Device-code and runtime result

Both candidate arithmetic modes generated exactly two GPU kernels, two mapped
outer loops, seven intentional sequential sedimentation loops, and zero
unexpected accelerator restrictions.  The rain update SASS is:

- production: one `FMUL.FTZ` by 1000 followed immediately by two `FADD.FTZ`;
- strict: one `FMUL` by 1000 followed immediately by two `FADD`;
- both: zero rain-update `FFMA` and zero helper calls.

Runtime launch counts were exact: 70 per baseline invocation and 72 per
candidate invocation (the extra nonunit fixture accounts for two launches).
Normal and strict GPU repeats reproduced every output byte and the complete
launch trace.

Resource profiles were pinned and nonempty (two kernel rows per arm):

- baseline normal phase 1: 128 registers, 608 bytes constant, zero stack/local;
- baseline strict phase 1: 118 registers, 608 bytes constant, zero stack/local;
- candidate normal and strict phase 1: 125 registers, 624 bytes constant, zero
  stack/local;
- phase 2: 48 registers, 512 bytes constant, zero stack/local for every arm.

The candidate profile exactly matches the earlier fixed candidate's profile,
so the shared-round correction itself adds no registers, constant bytes, stack,
local memory, or kernel launches relative to that candidate.  Its performance
cost must still be measured in full WRF.

The compiler-derived public module-interface extraction was identical across
baseline normal GPU and all four candidate target/arithmetic arms (79 retained
rows, one public procedure record; interface SHA-256
`d122cbaf0efe8a37f2c9115c73704fc85e55793823f495d73cd57e58ce3a62ea`).

## Host/GPU gate

The accepted strict-noFMA all-field policy was rerun over forced, warm, dry, and
nonunit fixtures: 28 field records, 1,752 float32 values, zero bound failures.
Observed maxima were absolute `1.46484375e-3`, relative
`9.896127768905624e-7`, and 16 ULP.  Dry records were exact.  These are retained
drift measurements, not an assertion of wet host/GPU bit identity.

## Next required evidence

The candidate is accepted for a new controlled full-WRF build.  Full-WRF
binaries from job 5565570 must not be reused.  The rebuild must separately
prove the GPU (`WRF_OPENACC` intrinsic) and host (ordinary multiply)
preprocessed branches, canonical clean archive and public-interface identity,
unchanged non-Kessler archive members by ordinal, and a zero-compile main-only
link before calibration, frozen acceptance, and the two performance estimands.
