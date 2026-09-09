Recorded before the third-arm build or any timing run. Source: `PHASE_NOAHMP_WRF_INTEGRATION_PLAN.md`
section 8.3, and `diagnostics/noahmp_standalone/COST_DECOMP_RESULTS_2026-09-03.md`.

## What is being measured

Two new CPU-only (no `-acc=gpu`, and therefore no `mem:managed`, since it lives inside
`$(GPU_TARGET)` on the same `FCOPTIM` line, `configure.wrf:170-172`) builds:

- **C** = upstream Noah-MP tree, `-acc` removed. Source: the pinned W7 baseline tree
  (`/glade/derecho/scratch/fzhao/tmp/w7-baseline.5832083.casper-pbs.7lDXgR/tree`), i.e. exactly the
  tree that produced W8's pinned H/P0 binary, with the `-acc=gpu $(GPU_TARGET)` segment of `FCOPTIM`
  removed, `-DWRF_OPENACC` removed from `CFLAGS_LOCAL`, and (matching the already-validated
  `pathA_20260822` CPU-arm recipe) `-DWRF_OPENACC` replaced by `-DNOAH_HOST_ONLY` in `ARCH_LOCAL`
  — the latter affects only the unrelated slab/Noah (`sf_surface_physics=1`) isolation-build switch
  in `module_sf_noahdrv.F` and has no effect on Noah-MP (`sf_surface_physics=4`), which is what the
  fixture exercises.
- **D** = converted/ported Noah-MP tree, same flag removal. Source: the pinned W5 build tree
  (`/glade/derecho/scratch/fzhao/tmp/w5-build.5831530.casper-pbs.jKX9Aj/tree`), i.e. exactly the tree
  that produced W8's pinned G binary.
- **A** = W8's existing H arm, reused verbatim (not rebuilt): `diagnostics/noahmp_port/w8_performance/binaries/wrf_H.exe`, sha256 `3821a9214e2c61f545e368d41914de96962b340716efeb35cc26ed7cb83ee076`, re-timed in the same interleaved job as C and D.

Both C and D are fresh, source-only compiles (no `.o`/`.mod`/`.a`/`.exe` carried over from the
already-built trees they are copied from) so every object is genuinely recompiled under the new
flags. `phys/noahmp` in the live repo is never touched; both trees live under
`/glade/derecho/scratch/fzhao/tmp/`.

## Predicted ratios

| Ratio | Meaning | Prediction | Basis |
| --- | --- | --- | --- |
| **C/D** | tree change alone, no GPU, no managed memory (PRIMARY) | **~1.04-1.13x** (nvfortran -O3 figures in COST_DECOMP; the O2/warm-fixture analog there is ~1.14-1.19x, so anything roughly in the 1.0-1.2x band is consistent with the mechanism) | `COST_DECOMP` "C5 tree -> upstream tree" row, no-managed columns |
| **A/D** | what a user actually switches between (today's GPU build, host Noah-MP, vs a pure CPU build of the ported tree) | **~1.5x**, but this conflates the tree change with the managed-memory removal and must be labelled as such | `COST_DECOMP` verdict paragraph |
| **A/C** | managed-memory tax on the *upstream* tree, in situ | **~1.46-1.48x** | `COST_DECOMP` "add `-acc=gpu -gpu=...,mem:managed`" row, upstream-tree column |

These three are not independent: A/D should approximately equal (A/C) x (C/D) if the two effects are
close to multiplicative, but COST_DECOMP explicitly found an interaction (managed memory and the
upstream tree are not independent: 1.64x combined vs 1.13-1.19x tree-only and 1.46-1.48x
managed-only), so an exact product match is not expected and will not be forced.

## What this does NOT establish, stated in advance

- **The W3 host-fallback claim.** The plan states the unmodified upstream host loop is retained
  verbatim as the GPU build's host-fallback path (plan section 3, item 2 under W3), meaning a user of
  today's GPU build who falls back to the host path still pays the managed-memory tax and does NOT
  get the ~1.5x found here. This is asserted by reading `phys/noahmp/drivers/wrf/NoahmpDriverMainMod.F90`
  and confirming the host branch calls unconverted upstream code, not the C/D fixed-shape tree — done
  below, before any measurement claim is made from it.
- No claim about the GPU path itself (arm A/G is not rebuilt or re-run here beyond reusing the pinned
  H binary).
- No claim about correctness/numerics: C and D produce host-only results from trees that are not
  claimed bit-identical to each other absent a dedicated control; this is a timing campaign only, and
  the existing G1/G3 numerical-envelope caveats are unaffected either way.
- No claim about scaling beyond the single 2x2, 4-rank/4-node-CPU-only shape used here.

## Protocol (reusing the W8 harness's mechanics)

Same fixture, same frozen `wrfinput_d01`/tables as W8 (`../fixture/`, `../binaries/ideal.exe`),
same node-identity / co-tenancy / casper25-exclusion checks, same `../../gpu_bind_pbs.sh` launch
wrapper (harmless for C/D: they do not touch CUDA, the wrapper only sets `CUDA_VISIBLE_DEVICES`),
same statistic definitions (median of 117 scored steps per run discarding the first 3 of 120; arm
median = median of run medians; repeat floor = larger of the two arms' spans being compared).
Sequence interleaves all three arms, four repeats each: `H C D H C D H C D H C D`.
