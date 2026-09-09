# Results: why Noah-MP costs 7.55x more inside WRF than in the standalone harness

**Run 2026-09-03.** Job `5818403`, casper36. Eight CPU-only binaries, two fixtures, three repeats,
single core, no OpenMP, all on one node with arms interleaved within each repeat. No port code was
written and no production source was touched. Artifacts in `results/cost_decomp_2026-09-03/`.

Follows `A1_A2_RESULTS_2026-09-02.md`, which closed the kernel-acceleration track and left WRF
integration as the only remaining Noah-MP item. This document prices the host side of that
integration.

## Verdict

**Build flags and source tree explain 2.66x of the 7.55x gap. 2.84x remains unexplained and is not
measurable from the standalone side.** The single largest isolated factor is OpenACC managed memory,
which costs 1.46-1.48x on the unmodified Noah-MP tree and **nothing** on the C1/C5 fixed-shape tree.

## The two anchors

| basis | per column-step |
|---|---:|
| Noah-MP inside WRF: 2.456105 s max-rank column loop / 39,800 columns per rank | **61.71 us** |
| standalone, best case measured here (a1: gfortran -O3, C5 tree, warm) | **8.169 us** |
| ratio, both re-measured or held fixed | **7.55x** |

The earlier figure of 9.57x used C8's recorded single-core anchor of 6.449 us, taken in a different
job on a different node. Measured on one node here the same-configuration anchor is 8.169 us, so the
honest total gap is **7.55x**. The per-rank column count is exact: `rsl.out.*` records
40000/39800/39800/39601 land columns, zero water, zero sea-ice.

## The matrix

Median of 3 repeats, us/column-step. Spread is max-min across the 3.

| arm | compiler | -O | managed | tree | warm | mixed |
|---|---|---|---|---|---:|---:|
| a1 | gfortran | O3 | no | C5 | **8.169** (+-1.49) | 7.404 (+-1.51) |
| a2 | gfortran | O3 | no | upstream | 10.504 (+-1.40) | 9.749 (+-1.42) |
| b1 | nvfortran | O3 | no | C5 | 12.064 (+-2.46) | 11.685 (+-2.12) |
| b2 | nvfortran | O3 | no | upstream | 13.664 (+-2.88) | 12.142 (+-2.59) |
| c1 | nvfortran | O2 | no | C5 | 12.875 (+-2.43) | 10.752 (+-1.85) |
| c2 | nvfortran | O2 | no | upstream | 14.716 (+-2.35) | 12.821 (+-2.86) |
| d1 | nvfortran | O2 | **yes** | C5 | 13.283 (+-2.60) | 11.708 (+-2.08) |
| **d2** | nvfortran | O2 | **yes** | upstream | **21.761** (+-4.17) | 18.721 (+-3.62) |
| *WRF in situ* | nvfortran | O2 | yes | upstream | *61.71* | — |

Arm `d2` is the closest reproduction of how WRF actually compiles Noah-MP. Every arm's flags were
read back from its own `flags.make` rather than assumed; all eight binaries have distinct sha256s,
so no cmake cache was reused. `arm_flags.txt` and `binaries.sha256` carry the evidence.

## Isolated factors

Each cell is warm / mixed.

| factor | on the C5 tree | on the upstream tree |
|---|---:|---:|
| gfortran -O3 -> nvfortran -O3 | 1.48x / 1.58x | 1.30x / 1.25x |
| nvfortran -O3 -> -O2 | 1.07x / 0.92x | 1.08x / 1.06x |
| **add `-acc=gpu -gpu=...,mem:managed`** | **1.03x / 1.09x** | **1.48x / 1.46x** |
| C5 tree -> upstream tree | — | 1.29x/1.32x (gnu), 1.13x/1.04x (nv -O3), 1.14x/1.19x (nv -O2), **1.64x/1.60x (managed)** |

### Managed memory is the largest single factor, and the mechanism is the finding

Adding `mem:managed` costs **~47% on the unmodified tree and nothing on the C5 tree**. That
asymmetry is the result, not a curiosity.

The C5 generator replaced all 160 allocatable Noah-MP state components with fixed explicit-shape
storage and **removed their 160 runtime allocation statements** (`generate_c5_device.py`). Its state
therefore never lands on the heap. Upstream's does, and under `mem:managed` that heap is
`cudaMallocManaged`, so every host read and write to Noah-MP state touches managed pages.

Two consequences follow, and the second is larger than this document's subject:

1. **WRF compiles every object with `-gpu=cuda12.9,cc70,lineinfo,mem:managed`** (`configure.wrf:172,187`).
   The tax therefore applies to **every host holdout in the build**, not only Noah-MP. It had not
   been quantified before.
2. **The C1/C5 fixed-shape conversion is worth roughly 1.5x on the host with no GPU involved**,
   purely by making the code immune to that tax. `PHASE_NOAHMP_PLAN.md` §6 explicitly declined to
   claim any CPU speedup for C1 ("report its measured CPU effect rather than assuming a speedup").
   It has one, and this is the measurement.

Note the direction of the interaction: managed memory and the upstream tree are not independent.
Their combination costs 1.64x relative to managed + C5, while without managed the tree is worth only
1.13-1.19x under the same compiler.

### The other factors

- **nvfortran is 1.25-1.58x slower than gfortran** on identical source. Second-largest factor, and
  it is a property of the production toolchain, not a choice this project can trade away.
- **-O3 vs -O2 is not established.** Three cells give 1.06-1.08x and one gives 0.92x; the effect
  straddles unity inside the repeat spread. Do not carry it as a factor.

## Two corrections to prior statements

1. **The fixture direction is the opposite of what was inferred.** `warm` is slower than `mixed` in
   **all eight** arms (a1: 8.169 vs 7.404). The prior reading was that `mixed`'s snow and
   frozen-soil coverage must cost more work; the measurement says warm columns cost more, plausibly
   through slower convergence in the canopy and soil solvers. WRF's fixture is warm all-land, so the
   fixture accounts for about **1.1x toward** explaining the gap rather than against it.

2. **The total gap is 7.55x, not 9.57x.** The 9.57x compared WRF against a cross-job anchor. Both
   figures are cited above; 7.55x is the one measured with the configuration held fixed on one node.

## Honest limits of this measurement

The run-to-run spread is **15-20%** (+-1.4 to +-4.2 us on medians of 8-22 us) — far noisier than the
GPU measurements in `A1_A2_RESULTS_2026-09-02.md`, because this is single-core timing on a shared
node with 3 repeats where C8 used 7. Directions and the large factors are safe. Individual
multipliers are +-10% at best, and the -O level effect is inside the noise. The a1/mixed anchor
reproduces C8's 6.449 us only to 1.148x. A confirmatory run with 7+ repeats would tighten the
factors; it would not change the verdict.

## The unexplained 2.84x

Arm `d2` matches WRF's compiler, optimisation level, managed-memory setting and source tree, and
still runs at 21.761 us against WRF's 61.71 us. Neither the build nor the tree accounts for the
remaining 2.84x. Two candidates, ranked, both requiring a WRF-side experiment:

1. **Memory locality of the transfer layer.** WRF's `InTransfer`/`OutTransfer` read about 348 fields
   per column as strided `(I,J)` slices out of full-domain 3-D WRF arrays; the standalone reads its
   own compact per-column arrays. The 2.456105 s figure is the column loop, which includes those
   transfers, so this cost is inside the number.
2. **Real heterogeneous LES forcing versus a synthetic fixture**, changing iteration counts in the
   canopy and soil solvers. The fixture measurement above shows the solvers are sensitive to
   surface state at the ~1.1x level within the standalone; real forcing spans a far wider range.

Ruled out or negligible: precision (binary32 both sides), rank imbalance (<=1.005x), the compiled-in
profiler (+0.398%), and the coupling-layer difference in the ten transfer modules — `drivers/wrf`
and `drivers/hrldas` differ only in one `use ... only` clause and one comment's whitespace.

## Consequence for the integration

The Amdahl ceiling on the WRF step is set by the column loop's 83.71% share and is nearly flat past
about 10x:

| column-loop speedup | WRF step |
|---:|---:|
| 5x | 3.03x |
| 10x | 4.06x |
| 20x | 4.88x |
| infinite | **6.14x** |

So the practical target is ~10x on the column loop, and part of it is available on the host: the
C1/C5 representation is worth ~1.5x there by escaping the managed-memory tax, at rank 7-8 risk
rather than C6a's rank 12.

## Provenance

| item | source |
|---|---|
| eight-arm matrix, flags, hashes | `results/cost_decomp_2026-09-03/`, job 5818403 |
| WRF in-situ baseline | `diagnostics/noahmp_baseline/RESULTS_2026-08-19.md`, job 5649134 |
| per-rank land column counts | `diagnostics/noahmp_baseline/results/target_5649134.casper-pbs/runs/runtime_b1_p3_profile_on/rsl.out.000{0,1,2,3}` |
| C8 single-core CPU anchor | `C8_MEASUREMENT_RESULTS_2026-08-21.md`, job 5672206 |
| C5 tree generator | `generate_c5_device.py` |
| WRF compile flags | `configure.wrf:140,172,187,195,251,418`; `phys/Makefile:448` |
| kernel-track closure | `A1_A2_RESULTS_2026-09-02.md` |
