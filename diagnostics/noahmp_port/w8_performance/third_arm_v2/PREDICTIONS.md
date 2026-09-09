Recorded before any build or timing run. Source: `PHASE_NOAHMP_WRF_INTEGRATION_PLAN.md` section 8.3 and `diagnostics/noahmp_standalone/COST_DECOMP_RESULTS_2026-09-03.md`.

## What is being measured

Three arms, all full GPU builds with `-acc=gpu` and `mem:managed` intact for the whole of WRF. They differ ONLY in the Noah-MP objects:

- **Arm E** = existing pre-port W8 H binary (upstream Noah-MP + full GPU build flags). Reused from `diagnostics/noahmp_port/w8_performance/binaries/wrf_H.exe`, sha256 `3821a9214e2c61f545e368d41914de96962b340716efeb35cc26ed7cb83ee076`. No new build.
- **Arm E2** (new build) = upstream Noah-MP tree, but Noah-MP source files compiled WITHOUT `-acc`/`-gpu` while the rest of WRF keeps them. Source tree: `/glade/derecho/scratch/fzhao/tmp/w7-baseline.5832083.casper-pbs.7lDXgR/tree` (the same one arm C used in the void attempt). Because `configure.wrf` remains unmodified, `mem:managed` still reaches all objects compiled with the normal compiler path. But Noah-MP objects compiled through the wrapper have no device code.
- **Arm F** (new build) = converted/ported Noah-MP tree, Noah-MP files compiled WITHOUT `-acc`/`-gpu`, rest of WRF keeps them. Source tree: `/glade/derecho/scratch/fzhao/tmp/w5-build.5831530.casper-pbs.jKX9Aj/tree` (the same one arm D used).

The key difference from the void attempt: **`configure.wrf` is unchanged**. The `-acc=gpu` and `mem:managed` flags remain in FCOPTIM. Only Noah-MP source files (anything under `phys/noahmp/`) are compiled through a wrapper that strips those flags per-file, while every other object gets full flags including managed memory.

## Predicted ratios

| Ratio | Meaning | Prediction | Basis |
| --- | --- | --- | --- |
| **E/F** | what a user buys from the port on the host, in a normal GPU build (PRIMARY) | **~1.5x** | `COST_DECOMP` verdict: ~1.46-1.48x managed tax on upstream tree (E) vs nothing on the C1/C5 fixed-shape tree (F with no GPU) |
| **E/E2** | managed-memory tax on the upstream tree, measured in situ | **~1.46-1.48x** | `COST_DECOMP` "add `-acc=gpu -gpu=...,mem:managed`" row, upstream-tree column |
| **E2/F** | tree change alone, both with no managed tax applied to Noah-MP | **~1.04-1.13x** | `COST_DECOMP` "C5 tree -> upstream tree" row, no-managed columns (nvfortran -O2 measurements) |

These three are not independent: E/F should approximately equal (E/E2) × (E2/F) if the two effects are multiplicative. `COST_DECOMP` explicitly found an interaction (managed memory + upstream tree are not independent: 1.64x combined vs 1.13-1.19x tree-only and 1.46-1.48x managed-only). An exact product match is not expected and will not be forced.

## What this does NOT establish, stated in advance

- **The W3 host-fallback claim.** The plan states the upstream host loop is retained as the GPU build's fallback. A user who falls back to the host path still pays the managed-memory tax in arm E and does NOT get the ~1.5x found here. This is verified by reading `phys/noahmp/drivers/wrf/NoahmpDriverMainMod.F90` and confirming the host branch calls unconverted upstream modules, not the C/D fixed-shape tree — done below, before any measurement claim is made from it.
- No claim about the GPU path itself (arm E is not rebuilt; G/V100 is not retested).
- No claim about correctness/numerics: E2 and F produce host-only results; G1/G3 numerical caveats are unaffected.
- No claim about scaling beyond single 2×2, 4-rank/4-V100 configuration.

## The mechanism (from COST_DECOMP)

Adding `mem:managed` costs 1.46-1.48x on the unmodified (upstream) Noah-MP tree because the 160 runtime allocations land on `cudaMallocManaged` heap and every host read/write touches managed pages. The converted C5/F tree deleted all 160 allocations, replacing them with fixed explicit-shape storage. Its state never lands on managed heap, so the tax does not apply. Therefore:

- Arm E (upstream + managed) runs slow because of managed memory.
- Arm E2 (upstream + no-managed on Noah-MP only) removes the tax from Noah-MP but the wrapper still strips only Noah-MP flags.
- Arm F (converted + no-managed on Noah-MP) has no allocations to manage either way, but runs the faster converted tree.

The E/F ratio measures what a host-path user gets: the tree change (1.04-1.13x) plus the managed-memory relief from converting allocations away (an additional 1.46-1.48x factor). The prediction is ~1.5x, which is the product of these plus or minus interaction.

## The compiler wrapper approach

Unlike the void attempt (which edited `configure.wrf` globally), this implementation keeps `configure.wrf` unchanged and routes compilation through a wrapper only for Noah-MP files. The wrapper:

- Detects the input filename
- If it is under `phys/noahmp/`, strips `-acc=gpu` and any `-gpu=...` arguments, then calls the compiler
- Otherwise, passes all arguments through untouched

This preserves `mem:managed` in the rest of WRF while removing device code from Noah-MP.

## Proof the wrapper worked

Post-build verification gates:

1. **Noah-MP objects contain no device code**: `readelf -S wrf.exe | grep '.nv_fatbin'` absent for E2 and F.
2. **Rest of WRF still has device code**: `.nv_fatbin` section IS present in E2 and F (unlike the void attempt, which had none).
3. **Rest of WRF still links OpenACC/CUDA runtime**: `readelf -d wrf.exe | grep NEEDED` still shows device runtimes for E2 and F.
4. **Noah-MP did not build with GPU flags**: Extract Noah-MP build lines from compile.log and verify `-acc=gpu` and `-gpu=...` are absent from them.

## Protocol (reusing the W8 harness)

Same fixture, frozen `wrfinput_d01` and tables as W8 (`../fixture/`, `../binaries/ideal.exe`), same node checks/casper25 exclusion, same `../../gpu_bind_pbs.sh` launcher. Sequence interleaves E2/F/E four repeats each: `E2 F E E2 F E E2 F E E2 F E` (starts with E2, rotates through). Per-arm median = median of four run medians. Repeat floor = larger of the two arms' spans. Report scored-step medians and run-median ranges separately.

## Historical baseline

From `W8_RESULTS.md`: arm H median = 1.201240 s/step, span 0.00495 s. This E run will differ from historical H because of node variation.
