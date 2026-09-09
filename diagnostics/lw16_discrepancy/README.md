# LW step-16 discrepancy diagnosis (2026-08-12)

This directory is a diagnostic record, not a new project-status authority. Read
`phase0/SESSION_2026-08-12_HANDOFF.md` first and use
`phase0/SESSION_2026-08-11_HANDOFF.md` for steps 10--15, the 42.23 s budget,
and solver geometry.

## Resolved verdict

The production LW15/LW16 difference had two numerical causes, both introduced
when step 16 moved driver arithmetic from the CPU to the GPU:

1. FMA contraction placement explains the ordinary `radshort` discrepancy and
   the state-changing part of the original gate result.
2. After FMA is disabled on both processors, a deterministic 1--2 float32-ULP
   `radcloud` residual remained. It was localized to K11, the inlined GPU
   `INIRAD/O3DATA` ozone-profile calculation in
   `phys/module_ra_rrtmg_lw.F`.

This was not an indexing, slot/tail, MPI-boundary, scatter, cloud-optics, or race
defect. The cause was a different reduction tree for K11's 31-term sum. The old
host `O3DATA` loop was vectorized into eight AVX-512 lanes and then horizontally
reduced; the first GPU port accumulated the terms left-to-right. `!$acc loop
seq` constrained loop scheduling but did not recreate that host arithmetic
tree.

The live step-16 source now spells out the old eight-lane tree with named scalar
accumulators. Ordinary operators are deliberate: they reproduce the host result
in both the normal FMA-enabled build and the strict no-FMA build. CUDA
round-to-nearest intrinsics would suppress contraction and are wrong for the
normal build. The fixed source SHA-256 is
`04b2701d1677c4ad4d778213f81c9d62befe539105af07101e326535230d6bef`.
The complete LW step 16, including this fix and the explicit no-FMA acceptance
wording, is commit `a099ba8`.

Two independent full WRF runs, jobs 5560859 and 5560863, now satisfy the 08-12
handoff's strict acceptance criterion:

- `radshort`: all 194 numeric fields at all 11 records exact (2,134
  field-records), followed by literal NetCDF file identity;
- `radcloud`: all 194 numeric fields at all 13 records exact (2,522
  field-records), followed by literal NetCDF file identity;
- both jobs produced the same paired hashes, including
  `e00b7e52bfd5faeaeffb3b691bdc8a674c4876f67c10955fe1c4990e2c2302b6`
  for both cloudy outputs.

The acceptance statement is therefore **bit-identical with FMA contraction
disabled on both host and device**. This is not a relaxed tolerance: every
numeric value and the complete output files were identical. The normal-build
gate and within-job performance measurement also pass and are summarized
below.

## Final normal gate and performance

Normal-build gate job 5563750 exited 0 after running the full six-case suite
with the fixed LW16 plus the pinned SW15 source. It extracted exactly 92 rows
from both the accepted `phase0/gate_sw45.log` and the new result. The two row
files are byte-identical, both with SHA-256
`954c312a9b6ba669779450f830d42d3773e816f593f26aa412add40f9cedd485`;
the retained row diff is empty. The harness's headline `OVERALL: FAIL` is the
known accepted result because the reference radiation rows themselves contain
FAIL labels; exact reproduction of all 92 rows is the gate.
Duplicate-pool job 5563746 started just after the valid result and was canceled
to avoid spending a second 4-GPU allocation; its partial log is not evidence.

Performance job 5563753 exited 0 after running `P/U/F/P/U/F` on one 4xV100
node, with one common `wrfinput`, PBS-aware GPU binding, six radiation calls per
run, and calls 2--6 scored. Thus each variant has ten steady calls:

| variant | steady radiation mean | median | MAD | peak GPU memory |
|---|---:|---:|---:|---:|
| P: pre-step16 LW15 | 42.85678 s | 42.93582 s | 0.32079 s | 11,863 MiB |
| U: original unfixed LW16 | 36.28921 s | 36.51273 s | 0.18307 s | 11,991 MiB |
| F: fixed LW16 | 36.38723 s | 36.55098 s | 0.23115 s | 11,991 MiB |

The fixed step 16 saves **6.46955 s/call (15.096%)** versus P. Its observed
cost relative to U is **+0.09802 s/call (+0.270%)**, but that is comparable to
the U and F repeat floors (0.07845 and 0.10271 s). The two block estimates of
the fix cost are +0.00744 and +0.18860 s/call. Therefore the defensible result
is **no resolved measurable performance change from the correctness fix**, not
that its cost is exactly zero.

Across all 360 main-loop timing records per run, including the first-call
startup cost, the two-run means are P=449.23081 s, U=409.58620 s, and
F=410.53338 s. That is a measured-main-loop reduction of 38.69744 s (8.614%)
for fixed step 16. F-U is +0.94718 s (0.231%), again below the fixed variant's
1.23305 s between-repeat floor. Ordinary steps and peak memory likewise show
no fix-specific regression: U/F ordinary means are 0.52206/0.52273 s, and
both peak at 11,991 MiB. Step 16 itself adds 128 MiB over P in this telemetry;
the arithmetic repair adds none.

Raw evidence is retained in `perf_lw16_fix_5563753/`, including every rank's
RSL output, all 36 radiation-call timings, 2,124 ordinary-step timings total
(708 per variant), GPU UUID telemetry, binary hashes, the generated-input hash,
and the fixed-build manifest. The historical 42.23 s value remains context;
none of the effects above is a cross-job subtraction from it.

## Evidence ladder

### 1. First direct production-build divergence

Jobs 5559917 and 5559921 compare the saved LW15/LW16 binaries from the same
generated input at every simulated second. Time 0 and time 1 are exact across
all 194 numeric fields. The first difference, at time 2, is sparse and
unstructured:

- `GLW`: 1/9801 cells, 3.0517578125e-05 (one float32 ULP)
- `OLR`/`LWUPT`/`LWUPTC`: 17/9801 cells, 1.52587890625e-05
- `SWDOWN`: exact

Job 5559939 reproduced both per-arm hashes on another node, ruling out run noise
or a race for this case. See `firstcall.log`.

### 2. Correct host-and-device no-FMA control

Job 5559987 compiles only LW with both required controls:

```
-Mnofma                         # host contraction
-gpu=cuda12.9,cc70,...,nofma   # device contraction
```

It also pins `EM_CORE=1` and restores SW15 in the node-local build copy. The
LW15/LW16 `radshort` outputs have the same SHA-256 and all 194 fields are exact
at all 11 records. See `nofma.log` and
`compile_nofma_lw16_5559987.log`.

This demonstrates that FMA contraction explains the normal `radshort` seed.
`!$acc loop seq` orders iterations; it does not prohibit contraction within an
iteration or compiler expression reassociation.

### 3. Strict cloudy residual

Job 5560011 uses the same strict binaries on `run_rad_cloud`:

- time 0 and 5 min: all 194 fields exact
- time 10 min: only three field names differ
- `OLR` and `LWUPT` are duplicate assignments of the same all-sky TOA flux, so
  there are only three unique differing column results
- one all-sky result differs by 2 ULP; two clear-sky results differ by 1 and 2
  ULP
- every state field, `RTHRATEN`, `GLW`, `SWDOWN`, moisture field, and model-layer
  flux is exact

Job 5560175 reproduced the exact per-arm hashes on another run. Job 5560178
saved every simulated minute: only these TOA fields appear intermittently; no
accepted model state diverges through 12 min. See `nofma_radcloud.log`,
`nofma_radcloud_repeat.log`, and `nofma_radcloud_minute.log`.

The three cells span ranks and chunks and avoid the partial final chunk. Two are
clear-sky results, so cloud water/radius arithmetic cannot be the common cause.

### 4. K11 isolation

Jobs 5560223/5560224 make one node-local diagnostic change to LW16: the K11
ozone nest runs on the host; every other step-16 change remains. The build has
zero severe/fatal diagnostics, and its generated-GPU-code count changes by
exactly one (96 to 95). Both comparisons then become byte-identical:

- `radshort`: all 194 fields exact at all 11 records
- `radcloud`: identical file SHA-256
  `e00b7e52bfd5faeaeffb3b691bdc8a674c4876f67c10955fe1c4990e2c2302b6`,
  all 194 fields exact at all 13 minute records

See `nofma_hostk11.log` and `nofma_hostk11_radcloud.log`. This isolates the
strict cloudy residual to GPU K11.

## Mechanism

With `P_TOP=79300.41 Pa` and 99 WRF model layers, RRTMG constructs roughly 198
artificial layers above the model top. With `o3input=2`, model-layer ozone is
copied from WRF, while K11 still constructs the shifted climatological ozone in
that artificial buffer. A last-bit perturbation there can change TOA `uflx` or
`uflxc` while rounding out of all model-layer heating and surface fluxes. That
is exactly the observed signature.

Code generation explains why the first K11 port differed:

- old CPU `O3DATA` is AVX-512 vectorized across the 31-term `JJ` sum and uses a
  horizontal reduction;
- the first GPU K11 accumulated the terms in a different order even though its
  inner loop was marked `seq`;
- strict GPU K11 still uses `MUFU.RCP` plus `FFMA` for division refinement.
  These FFMAs implement the device division algorithm and are not source-level
  multiply-add contraction. The division-isolation test proves that this
  implementation produces the same quotient when given identical operands.

Thus the original comment overstated the guarantee: `seq` did not reproduce the
old CPU reduction tree. Division required no change.

Adding host `-Kieee` to no-FMA is not a fix. Jobs 5560173/5560208 move the first
seed to other divided expressions (notably the heating-rate scatter), after
which it couples into model state. See `nofma_ieee.log` and
`nofma_ieee_radcloud_minute.log`.

## Resolution evidence

The standalone K11 micro-harness evaluated 1,216,512 representative layer
cases. The first GPU formulation differed from the host in 88,694 raw
numerators and 88,489 normalized results. Feeding the host numerator to either
ordinary GPU division or `__fdiv_rn` produced zero mismatches, proving that
division was not the cause. The explicit scalar tree produced zero numerator
and normalized mismatches under both normal and strict compilation. It uses no
stack, local, or shared memory.

The fixed production builds then generated all expected kernels (LW 36, SW 33
in the live code-generation proof), with zero refused driver loops and without
global Fortran warning suppression. The strict binaries and both complete
verification runs are retained under `strict_verify_5560725_5560859/` and
`strict_verify_5560725_5560863/`; micro-test details are in
`variant_work/README.md`.

The live physics source was changed only after the isolation tests identified
the arithmetic tree. The host-K11 version remains diagnostic evidence, not the
fix: keeping K11 on the host would reintroduce host work and managed-memory
migration.
