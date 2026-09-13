Noah-MP GPU port carrier. `phys/noahmp` is an uninitialized git submodule in
this checkout; parent-repository diffs do not retain edits inside it.

Stage 01 — forcing-copy reduction (Stage A only)

`01_forcing_reduction.patch` restricts DZ8W/T_PHY/QV_CURR/U_PHY/V_PHY to level 1
and P8W to 1, KTS, and KTS+1. A permanent assertion checks KTS==1 once per
wrapper call. Allocations, device updates, and instrumentation are unchanged.

Restore in the existing order: pinned upstream Noah-MP, profiler carrier
(`diagnostics/noahmp_baseline/carrier/`), `noahmp_gpu_port.patch`, then this patch.
The expected pre-change wrapper SHA256 is
`be2d3ae55f6cb8994027759f0af235a53dc5d167c7653e7ac40e9dd2baccf135`.
From the WRF repository root:

```sh
patch --batch --fuzz=0 -p0 < patches/noahmp_gpu_port/01_forcing_reduction.patch
sha256sum -c patches/noahmp_gpu_port/SHA256SUMS.txt
```

Gates passed on casper29: candidate history SHA256
`9143cb696c5acad3d1209956038567a0176cf9749a91f268b36390e92b44bb4d`
exactly matches the pinned baseline; omitting P8W(KTS+1) instead produces
`73902d2c2fc341dd7d270c1a61529e7883e299aecd75ae43112a605fe01df850`
with 64 differing variables. The KTS assertion did not fire.

Three repeats: input map 0.072841 s, WRF step 0.399040 s. Against the requested
casper24 pin these imply 61.20% of input-map cost removed and 24.81% step saving;
this comparison crosses nodes because casper24 was unavailable. Against the
already-recorded casper29 baseline the reductions are 60.06% and 21.46%.
Candidate step spread: 0.266%; retained casper29 baseline step spread: 1.718%.
Two PBS submissions; none on casper25. No baseline rerun or main executable rebuild.

Detailed evidence: [Stage A A/B report](../../diagnostics/noahmp_forcing_ab_20260911/RESULTS.md).
The checksum file pins this patch and its expected live result. The existing
GPU-port patch and its manifest retain their original meanings and bytes.

## 02 - input-map tile copies

`02_inputmap_tile_copies.patch`. Hoists 118 plain per-element `NoahmpIO%X(I,J) = X(I,J)`
assignments out of the per-column `do J / do I` loop in `NoahmpWRFmainMod.F90` into
whole-array tile assignments. The 38 guarded assignments (the `present(MP_RAINC)...`
block, the `SOILCL*` block) are retained verbatim in their original order, as they
cannot be hoisted without changing when they execute.

Applies on top of 01. Measured same-node on casper29, job 5910857, three repeats:

| metric | baseline | candidate | delta |
|---|---:|---:|---:|
| wrapper input map | 0.073070 s | 0.060696 s | **-16.94%** |
| WRF step, max rank | 0.398650 s | 0.383600 s | **-3.775%** |

Both exceed their repeat spreads (1.244%/0.600% and 0.903%/0.933%). The output map
and full driver did not move beyond spread and are not claimed.

Output bit-identical: history SHA256 `9143cb69...`, unchanged. Negative control
(adding 1 K to one mapped `T_PHY` element) produced `76bbc098...` and was detected.

The input map remains 15.8% of the step afterwards; per-element loop overhead was
only ~17% of the post-Stage-A residual, and the rest is unexplained.
