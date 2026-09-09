# Standalone Noah-MP C8 measurement results — 2026-08-21

## Decision

Three measurement gaps in the accepted C5/C6/C7 evidence are now closed. None of them changed
Noah-MP physics; all three changed what the evidence says.

1. **Batch size.** Every accepted performance number was taken at a column count where the V100
   is starved of thread blocks. Measuring to 131,072 columns raises stage-4 kernel throughput
   from 547,615 to 830,935 column-steps/s — **1.517x from batch size alone, no code change.**
2. **Fixture arrangement.** The `mixed` fixture interleaves four column classes across
   consecutive columns, so every 32-thread warp holds all four. A new `patchy` scenario — an
   exact permutation of `mixed` with one class per warp — is **at most a few percent faster and
   the sign is not reproducible.** Intra-warp class divergence is not a significant cost here.
3. **CPU baseline.** The accepted CPU reference was a single core. One 36-core Casper node
   sustains 2,460,337 column-steps/s at 131,072 columns, **3.20x the V100's best measured
   end-to-end throughput.**

WRF production dispatch remains disabled. No WRF source is compiled, edited, or dispatched.
These are standalone results for the frozen synthetic capability, not WRF or LES claims.

## Accepted jobs

| job | what | result |
|---|---|---|
| `5668417.casper-pbs` | GPU column scaling, 4,096-131,072, pre-harness-fix | 36/36 runs, PASS |
| `5678526.casper-pbs` | GPU column scaling, repeated post-harness-fix | 36/36 runs, PASS |
| `5672202.casper-pbs` | GPU fixture scenarios, pre-harness-fix | 48/48 runs, 2/2 regression, PASS |
| `5678312.casper-pbs` | GPU fixture scenarios, repeated post-harness-fix | 48/48 runs, 2/2 regression, PASS |
| `5669920.casper-pbs` | CPU thread scaling, 8,192 and 32,768 | 8/8 exact, PASS |
| `5672206.casper-pbs` | CPU thread scaling + non-OpenMP control, three sizes | 8/8 exact, PASS |

## 1. Column scaling: the accepted numbers were measured at a starved point

The stage-4 kernel launches one thread per column at `vector_length(32)`. The accepted C6
evidence measured 4,096 and 8,192 columns only. At 8,192 columns the OpenACC trace records
`grid: [256] block: [32]` — 256 blocks on an 80-SM V100, 3.2 blocks per SM, against the
register-only ceiling of `floor(65536/(132*32)) = 15` blocks per SM already documented in
`HOTSPOTS_2026-08-20.md`. Block supply, not occupancy, was the binding limit.

Job `5678526.casper-pbs`, strict stage 4, mixed fixture, three repeats per point:

| columns | thread blocks | blocks/SM | kernel colsteps/s | end-to-end colsteps/s |
|---:|---:|---:|---:|---:|
| 4,096 | 128 | 1.6 | 470,582 | 423,549 |
| 8,192 | 256 | 3.2 | 547,615 | 504,891 |
| 16,384 | 512 | 6.4 | 650,393 | 590,392 |
| 32,768 | 1,024 | 12.8 | 484,729 | 460,265 |
| 65,536 | 2,048 | 25.6 | 704,458 | 656,451 |
| 131,072 | 4,096 | 51.2 | **830,935** | **767,700** |

The curve has still not saturated at 131,072 columns. 131,072 columns is also the realistic
regime for the target LES: a 400x400 surface decomposed over a few ranks gives 10^4-10^5 land
columns per rank, i.e. above every previously measured point.

### An unexplained, reproducible dip at 32,768 columns

Kernel throughput falls from 650,393 at 16,384 columns to 484,729 at 32,768, then recovers to
704,458 at 65,536. Twice the work of the 16,384 point costs 2.68x the time. This is not noise
and not transient contention:

- per-repeat strict kernel seconds at 32,768 are 2.0269 / 2.0280 / 2.0393 (job `5678526`);
- both compiler variants reproduce it (strict 484,729, optimized 481,802);
- two independent jobs hours apart reproduce it (`5668417` strict 485,975, `5678526` 484,729).

No cause is claimed. Localizing it needs a finer sweep between 16,384 and 65,536 plus an
`NVCOMPILER_ACC_TIME` trace at the three points. Hardware counters remain unavailable
(`ERR_NVGPUCTRPERM`), so occupancy and stall attribution cannot be measured.

`gpu_memory.log` in these jobs samples `nvidia-smi` only after each point completes and
therefore reports 5 MiB throughout. It carries no information about peak footprint; in-run
sampling is needed before any memory claim is made from it.

## 2. Fixture arrangement: intra-warp class divergence is not a significant cost

`src/StandaloneFixtureMod.F90` assigned the four column classes by `mod(i-1,4)`, so with one
column per thread and a 32-thread vector, every warp held all four classes — the maximum
divergence arrangement, and not one a spatially correlated land surface produces.

Two scenarios were added:

- **`patchy`** — the same four classes and the same class fractions as `mixed`, arranged in
  contiguous aligned runs of 32 columns, so each warp holds exactly one class. It is built as an
  exact permutation: column `i` takes the values of `mixed` column
  `4*((b/4)*32 + r) + mod(b,4) + 1` where `b = (i-1)/32` and `r = mod(i-1,32)`. That map is a
  bijection when `mod(ncol,128) == 0`, which the scenario requires.
- **`snowy`** — the deep-snow class on every column; zero class divergence, most expensive class
  everywhere.

`warm` and `mixed` are bit-for-bit unchanged, so all prior evidence stands.

### Gates

| gate | result |
|---|---|
| `warm` and `mixed` CPU output vs pre-change baselines | byte-identical |
| `patchy` vs `mixed` under the permutation map, 512 columns x 20 steps | 245,760 fields, 0 mismatches |
| same check on the identity pairing (negative control) | correctly FAILS |
| class fractions, `mixed` vs `patchy` | identical (256 / 128 / 128) |
| classes present per aligned 32-column block | `patchy` 1, `mixed` 4 |
| GPU stage-4 `warm`/`mixed` vs accepted job `5662385` outputs | byte-identical, 2/2 |
| GPU permutation gate, 512 columns | PASS |
| `patchy` with 320 columns | rejected, `mod(ncol,128)` message |

### Measurement

Kernel throughput relative to `mixed`, same variant and column count, three repeats, two
independent jobs:

| variant / columns | `patchy` / `mixed` | `snowy` / `mixed` | `warm` / `mixed` |
|---|---:|---:|---:|
| strict 8,192 | 1.0158 · 0.9871 | 1.0585 · 1.0538 | 0.9851 · 0.9746 |
| strict 131,072 | 1.0368 · 1.0565 | 1.0315 · 1.0233 | 0.9955 · 0.9797 |
| optimized 8,192 | 0.9866 · 1.0007 | 1.0652 · 1.0523 | 1.0048 · 1.0039 |
| optimized 131,072 | 1.0666 · 1.0376 | 1.0555 · 1.0597 | 1.0008 · 0.9988 |

(`5672202` · `5678312`.)

**`patchy` is not distinguishable from `mixed`.** The eight ratios span 0.9866-1.0666 and the
two jobs disagree in sign at the same configuration (strict 8,192: 1.0158 then 0.9871). The
effect is at most a few percent and is not cleanly separable from run-to-run variability.

**`snowy` is reproducibly 2-6% faster than `mixed`** — all eight values exceed one, in both
jobs. Putting the most expensive class on every column costs less than interleaving classes,
but only marginally.

**`warm` runs at the same speed as `mixed`** (0.9746-1.0048). A scenario with no snow physics at
all is not measurably cheaper than one where three quarters of the columns carry snow.

### What this refutes

A kernel whose runtime does not change when three quarters of the branch work is removed is not
bound by that branch work. This directly contradicts the expectation behind two entries in the
`HOTSPOTS_2026-08-20.md` next-modification ranking:

- "bucket columns by snow/state class and restore original order" (risk 4) is measured at
  **at most a few percent**, against real permutation/state risk. It should be dropped, not
  scheduled.
- "scalarize fixed three-snow-layer loops" (risk 3), targeting `SnowpackHydrology` at 29.752%
  exclusive, targets cycles that the `warm` result shows are not on the critical path for
  throughput.

The device-clock profile remains valid as a *cycle-consumption* locator. It is not evidence that
reducing those cycles raises throughput. The remaining candidate consistent with all three
scenarios behaving alike is a cost uniform across columns — kernel size, register pressure, and
local-memory traffic from the 132-register, 576-byte-stack fused kernel — i.e. the outlining
item (risk 5), not the snow/water work items.

## 3. CPU baseline: one core was never the right comparison

The accepted reference was a single-core GNU release run (306,764 column-steps/s). The only
OpenMP use in the tree was a 1-vs-2-thread race gate at 64 columns, never a timing baseline.

Job `5672206.casper-pbs` runs the column-parallel path on a 36-core Casper node of the same
class that hosts the V100s (cascadelake, 36 cores, 4-8 V100s per node), `OMP_PROC_BIND=close`,
`OMP_PLACES=cores`, seven repeats per point, median of `NOAHMP_ORACLE_DRIVER_SECONDS`.

All eight thread counts produced output bit-for-bit identical to the serial path
(`NOAHMP_C8_CPU_EXACT_COMPARISONS=8`).

| columns | 1 core, no OpenMP | 1 thread | 9 threads | 18 threads | 36 threads |
|---:|---:|---:|---:|---:|---:|
| 8,192 | 178,579 | 147,247 | 681,013 | 1,095,589 | 1,347,142 |
| 32,768 | 160,997 | 129,073 | 731,343 | 1,258,072 | 1,746,105 |
| 131,072 | 155,052 | 128,153 | 816,989 | 1,405,510 | **2,460,337** |

Matched-size comparison against strict stage-4 end-to-end GPU throughput (job `5678526`):

| columns | one V100 | one 36-core node | node / V100 | V100 / one core |
|---:|---:|---:|---:|---:|
| 8,192 | 504,891 | 1,347,142 | 2.67x | 2.83x |
| 131,072 | 767,700 | 2,460,337 | **3.20x** | 4.95x |

A V100 is worth roughly nine CPU cores here — close to its fair share of a four-GPU, 36-core
node. The correct statement is that this port does not yet beat the CPU node it runs on.

Two controls matter for reading the table:

- The OpenMP build differs from the accepted reference only by `-fopenmp`, and its serial path
  is 0.82x as fast. The `1 core, no OpenMP` column runs the accepted reference binary on the
  same node and is the honest single-core figure.
- The 1-thread column is *slower* than serial because `NoahmpDriverMainParallel` allocates a
  per-column state array every timestep while the serial path does not. Parallel efficiency at
  36 threads is 0.53 at 131,072 columns, so **2,460,337 is a lower bound** on what this node can
  do; hoisting that allocation would raise it.

## Harness defect found and fixed

`update_forcing` evaluated `trim(scenario)` **inside** the per-column loop — in the original
code at line 217, and in the first version of the new mapped-index function. At 131,072 columns
that is roughly 4.3 million string comparisons per run. Non-kernel time per run was 1.06 s
before the fix and 0.39 s after.

The arrangement flag is now computed once per call and passed as a logical. `warm`, `mixed`, and
`patchy` outputs are byte-identical across the change and the permutation gate still passes, so
this is a pure host-side harness cost with no effect on results.

Consequence: kernel timings are unaffected throughout, but **end-to-end numbers from jobs
`5668417` and `5672202` are pre-fix and understate throughput.** Both were repeated post-fix as
`5678526` and `5678312`, and only the post-fix jobs are quoted above.

## Reproduce

```bash
./run_standalone_tests.sh submit-scaling       # GPU column scaling
./run_standalone_tests.sh submit-fixture-gpu   # GPU fixture scenarios (rebuilds C6 on the node)
./run_standalone_tests.sh submit-cpu-scaling   # CPU thread scaling + non-OpenMP control
```

Host-side fixture gates, no GPU required:

```bash
./build_c8_fixture_cpu.sh
python3 check_c8_permutation.py <mixed.csv> <patchy.csv> 512
```

## What is still open

- The 32,768-column dip is reproducible and unexplained.
- Hardware counters remain unavailable, so achieved occupancy, warp efficiency, branch
  efficiency and cache behaviour are still not measurable on this cluster.
- All results are one V100 32 GB. Vector length 32, the 23.44% register ceiling, and the batch
  size at which the curve turns are V100-specific and untested on any other GPU.
- `-gpu=maxregcount` has not been swept. It changes spilling, not arithmetic, so the existing
  bit-for-bit gates decide it outright.
- `mem:separate` versus the current `mem:managed` remains the one untested architectural knob.
