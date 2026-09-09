# Kessler landing packet (prepared, not installed)

Date: 2026-08-13

This packet prepares the accepted Kessler source byte stream for the combined
microphysics integration stage.  It does **not** authorize or perform a live
source edit.  The Kessler-only direct, controlled-build, calibration,
acceptance, and performance gates are complete.  The remaining entry condition
is the parent combined-integration gate.

## Exact source inputs

- Live target: `phys/module_mp_kessler.F`
- Required pre-landing SHA-256:
  `dc0cd498352394a41773d520e4b257c9bc5f92c7ff670e57122c0ae6cfefe067`
- Staged candidate:
  `diagnostics/microphysics_1_4_6_24/module_mp_kessler.shared_round_candidate.F`
- Accepted candidate SHA-256:
  `cb4a7543fc0a0c1ec38d21d754f100c1f8e90d72f3a190e818bfabaa4f5e1dca`

The staged candidate is byte-identical to both independently retained source
copies:

- `kessler_shared_increment_direct_job5565742/frozen_sources/module_mp_kessler.candidate.F`
- `kessler_wrf_build_job5565778/sources/module_mp_kessler.candidate.F`

The candidate's complete semantic change set is:

1. Respect `kts` in sedimentation loops, the lower-bound density reference,
   and the initial sedimentation level.
2. Zero `RAINNCV(i,j)` before the split-fall loop and accumulate every
   substep, instead of retaining only the last substep.
3. Form the millimetre increment once and add that same rounded value to both
   `RAINNCV` and `RAINNC`.
4. Under `WRF_OPENACC`, use the device round-to-nearest multiply
   `__fmul_rn(ppt,1000.)`; retain the ordinary host multiply otherwise.

No unrelated production source is part of this landing packet.

## Validation chain

- Direct V100 oracle: job 5565742, candidate source and same-target attribution
  passed; retained manifest SHA-256
  `1497a646cbefc3700e2aae8abbe5943d489c57b41c3c57d1fd4a08a356fb1fb9`.
- Controlled WRF build: job 5565778, archive ordinal identity, public ABI,
  preprocessing branch, link-only isolation, SASS, and resources passed;
  manifest SHA-256
  `0af099abf23c8721e602513fcc8af099345a104000d347b91b2eb2df69b4480d`.
- Full-WRF calibration: job 5567027, 15 runs and 14 comparisons passed;
  manifest SHA-256
  `9c909814c85ac04db47ea6d19014c5328b16bc63aa764af4fc0749cd665c1bb9`.
- Frozen no-margin bounds: policy SHA-256
  `fb0776a994918fcb1766924e42dd54b20420be719daa2928e694d44f92cfebd9`.
- Fresh full-WRF acceptance: job 5567451 passed all 345 retained checksum
  entries, 15 activity contracts, and 14 comparisons; manifest SHA-256
  `7a5ecf40b29eb1b92766ef14ba39cb0d97fa3c6abf0c9fded44e4fbf415b2122`.
- Interleaved performance: job 5567563 passed all 330 retained checksum
  entries and all correctness gates; manifest SHA-256
  `ef781955b6f0c0c11534409139e03128bcf2aeabdc23cfe7a6e8ee4799dc5eb6`.

The source-isolation stress case changed exactly 25 final-record `RAINNCV`
values, all in the positive correction direction, while every other
field-record—including `RAINNC`—remained bit-exact.  The natural warm
baseline-GPU/fixed-GPU pair was exact across all variables.  Fixed host/GPU
comparisons passed the frozen all-field ceilings, and dry and repeat gates were
exact.

The two performance estimands remain separate:

- Correction cost, baseline GPU versus fixed GPU: median ratio `0.998316`
  (`-0.1684%` time).  This is below observed run noise and is evidence of no
  measurable whole-step overhead, not evidence of a speedup.
- Existing port, fixed host versus fixed GPU: median ratio `0.626635`, or
  `1.595824x` speedup (`37.3365%` lower time).  Both interleaved blocks agreed
  closely.

The durable result report is `KESSLER_WRF_RESULT_5567027.md`, SHA-256
`539d17186b0ae46fb19204dd6f33ccc85f27cf7e5e0f5c7a71b061ad4da42fb6`.

## Read-only landing preflight

Run from the repository root:

```bash
env KESSLER_LANDING_DEEP=1 \
  bash diagnostics/microphysics_1_4_6_24/preflight_kessler_landing.sh
```

The preflight script SHA-256 is
`0fffd0760b826ae0f87f8dbf287157861447798aea559e5816925941c0645623`.
Both its shallow contract check and its deep replay of all retained checksum
bundles passed on 2026-08-13.  It also refuses to proceed if the live target is
not the exact validated baseline or already has a tracked edit.

## Landing condition and postcondition

Only after the combined-integration entry gate is met, apply the exact staged
diff to the live target with `apply_patch`.  Immediately require:

- live target SHA-256 equals
  `cb4a7543fc0a0c1ec38d21d754f100c1f8e90d72f3a190e818bfabaa4f5e1dca`;
- the target is byte-identical to the staged and two retained candidate copies;
- no other production source changes as part of the Kessler landing;
- the combined clean build and integration suite use the landed byte stream.

Current state: **Kessler landing inputs ready; live source remains baseline and
unmodified.**
