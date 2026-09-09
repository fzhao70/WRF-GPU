# Periodic-BC OpenACC port — results

Implements `diagnostics/pathA_20260822/port_bc_plan.md`. Started 2026-08-29.
Status: **correctness established (all three gates PASS); performance measured.**

---

## 1. What was ported

`share/module_bc.F`, working-tree change: **+12 lines, −0 lines, every added line an `!$acc`
directive.** Verified mechanically — stripping added lines matching `^\+\s*!\$acc ` leaves an empty
diff (plan §4's mandated check).

| routine | block | nests | collapse |
|---|---|---|---|
| `set_physical_bc2d` | `periodicity_x` | 2 | 2 |
| `set_physical_bc2d` | `periodicity_y` | 2 | 2 |
| `set_physical_bc2d` | **doubly-periodic corner fix** | **4** | **2** |
| `set_physical_bc3d` | `periodicity_x` | 2 | 3 |
| `set_physical_bc3d` | `periodicity_y` | 2 | 3 |

### Deviation from the plan (deliberate)

Plan §2 specifies **8** directives in 4 windows. The delivered port has **12**. The plan's edit
surface omits the doubly-periodic **corner-fix block** at the end of `set_physical_bc2d`
(`IF ( periodic_x .and. periodic_y .and. ids==ips .and. ide==ipe .and. jds==jps .and. jde==jpe )`),
which contains four more pure-copy nests filling the four corner halos. That block fires on exactly
the `1x1`/`2x1` layouts this port exists to unblock, so leaving it on the host would have left a
host touch — and therefore a managed-memory page migration — on every call. All four were ported.

Index algebra confirming the corner nests are safe to run as independent kernels: each reads only
*interior* cells (`ids+…`/`ide−…`, `jds+…`/`jde−…`) and writes only *corner halo* cells, so they
neither read what the `periodicity_x`/`periodicity_y` kernels wrote nor write what those read.

`set_physical_bc3d` has no corner-fix block; nothing was missed there.

### House style
No `default(present)` — `dat` is an explicit-shape dummy and the build uses `-gpu=…,mem:managed`.
This matches every other ported file in the tree and plan §3's explicit warning.

---

## 2. Static audit (independent)

An independent adversarial audit of the diff returned **PASS**, having verified by running commands:

- insertions only, 0 deletions, every added line `!$acc`;
- each directive sits above exactly *N* tightly-nested `DO` loops whose body is a single
  `dat(...) = dat(...)` assignment — no branch, call, I/O or reduction;
- no directive landed in an `ELSE` branch (`symmetry_*` / `open_*` are untouched — plan §4's top
  risk);
- **race analysis with explicit index algebra**: within each block the two nests have disjoint
  read/write sets, so no cross-kernel dependency exists.
  `bdyzone = 4` (`share/module_bc.F:33`; the plan says "~3" — harmless inaccuracy).
  Nest 1 writes `[ids−bdyzone, ids−1]`, reads `[ide−bdyzone, ide−1]`;
  nest 2 writes `[ide, ide+bdyzone+istag]`, reads `[ids, ids+bdyzone+istag]`. Disjoint.
- loop indices need no `private`; no scalar accumulation needs a `reduction`.

---

## 3. Build evidence

Three builds, all incremental from the existing Path-A trees, same modules and `configure.wrf` as
the scored campaign (`nvhpc/25.9`, `-acc=gpu -gpu=cuda12.9,cc70,lineinfo,mem:managed -tp=skylake`).

| tree | `module_bc.F` | `!$acc` lines | `Generating NVIDIA GPU code` | `.nv_fatbin` |
|---|---|---|---|---|
| `build_gpu_ref` | unported + dump instrumentation | 0 | **0** | yes |
| `build_gpu` (fixture) | ported + dump instrumentation | 12 | **12** | yes |
| `build_gpu` (final) | ported, clean | 12 | **12** | yes |

`-Minfo=accel` is in `FCOPTIM`, so a clean compile is *not* the evidence — the 12 named kernels are.
Geometry: the 8 main nests get `gang, vector(128)`; the 4 corner nests get `gang, vector(32)`
(the compiler sized them to the ~4×4 corner extent).

**Source delta between the two fixture trees** (`bcport/tree_delta.txt`): across both complete
trees, exactly one file differs — `share/module_bc.F` — and every added line is `!$acc`. This
pins the fixture verdict to the port and nothing else.

---

## 4. Step-0 fixture — the acceptance test

Halo cells are not written to `wrfout`, so no existing check in this project can see this port.
Plan §3 step 0 therefore requires a dedicated fixture, and calls it mandatory.

**Design (stronger than the plan's "dump one call").** `set_physical_bc2d`/`3d` were temporarily
instrumented to dump the *entire* `dat` array — halos included — after the periodic section, for the
first 120 calls, to a little-endian stream file. Two binaries differing by exactly the 12 directives
each run the identical fixture case; the dump files must be **byte-identical**.

Fixture case: 40×40×40, `dx=dy=100 m`, `ztop=1600 m`, **1 MPI rank** (`nproc_x=nproc_y=1` — the
affected layout), `periodic_x`/`periodic_y` `.true.`, **all physics off**, 5 timesteps.
Physics off is deliberate: the 146 `set_physical_bc3d` call sites are in the dynamics, so
disabling physics removes confounders without reducing coverage.

`-byteswapio` is active in this build, so the dump unit is opened `CONVERT='LITTLE_ENDIAN'`.
A wrong-endian file would fail the reader's header validation loudly (`rec` would decode as
16777216), not misparse silently. Confirmed by compiling a standalone probe with the real build
flags and parsing its output.

### Results

| comparison | verdict |
|---|---|
| reference vs reference (run-to-run reproducibility **control**) | `IDENTICAL`, 120/120 records |
| **reference vs ported** | **`IDENTICAL`** — 120 records, 8,782,500 elements, 35,136,240 bytes |

The control matters: without it, a byte-identical result could not be distinguished from a run that
is simply deterministic for unrelated reasons.

### The fixture has power

A byte-identical dump of all zeros would prove nothing, so this was checked:

| property | value |
|---|---|
| records with non-trivial content | 88 / 120 (the 32 all-zero ones are early-init) |
| 3-D records with a **non-zero periodic halo** | **61 / 87** |
| 3-D records violating `dat(ids−1) == dat(ide−1)` | **0 / 87** |
| distinct variables exercised | 15 (`u v w t p r e f d x y`, 2-D and 3-D) |

The last row is an *independent semantic* check, not a comparison: it asserts the periodicity
identity directly, so the port is confirmed to have performed the correct copy rather than merely
the same copy as the reference.

### The comparator was itself audited

An independent adversarial audit of the comparison tooling returned **TRUST WITH CAVEATS** and
confirmed by experiment that it exits non-zero for: two empty files; a byte-identical pair
containing zero records; a record-aligned prefix; a byte-level truncation; a one-bit mantissa flip;
a header-only difference; two different NaN bit patterns; and `+0.0` vs `−0.0`. It compares raw
payload **bytes**, never decoded floats, so IEEE `0.0 == -0.0` cannot mask a difference. Control:
identical NaN bit patterns are correctly reported identical, ruling out an over-eager false failure.

---

## 5. Correctness gates — plan §3 step 4

| check | expected | result |
|---|---|---|
| 4.1 fixture bit-for-bit | bit-identical | **`IDENTICAL`** — 120 records, 8,782,500 elements |
| 4.2 30-step vs current GPU output | bit-identical | **`IDENTICAL`** — 206/206 variables bitwise equal |
| 4.3 600-step run, 0 CFL warnings | 0 | **0** in both 30-step arms; all 12 perf runs completed 600 steps |

For 4.2 the clean ported binary (`44f9be87…`) and the recovered scored pre-port binary
(`3a7576bc…`) each ran 30 steps of the 200×200×100 case at 1 GPU / `1x1` — the affected layout —
from identical staged inputs. The two 399 MB `wrfout` files are identical as whole files
(same sha256); the variable-level comparison confirms 206/206 bitwise equal, so the verdict is not
vacuous. Global attributes were also identical.

---

## 6. Performance — plan §3 step 5

Re-ran only `s400_g1`, `s400_g2`, `w200x200_g1`, `w400x200_g2`, 3 repeats each = 12 jobs.
**The 4- and 8-GPU points were not re-run and stand exactly as scored.**
Metric unchanged: sum of rank-0 `Timing for main` over steps 4–599 (596 steps), median of repeats.
Pre-port runs are preserved in place — result dirs are keyed by PBS job id, so nothing was
overwritten (`575…` = pre-port, `576…` = post-port).

| config | pre s/step | post s/step | speedup | pre spread | post spread |
|---|---|---|---|---|---|
| `s400_g1` | 8.139 | 3.957 | 2.06x | 18.8 % | **25.6 %** |
| `s400_g2` | 2.238 | 2.039 | 1.10x | 14.0 % | 6.5 % |
| `w200x200_g1` | 2.373 | 0.945 | **2.51x** | 13.7 % | 4.6 % |
| `w400x200_g2` | 1.381 | 1.017 | 1.36x | 16.4 % | 3.1 % |

### The holdout is gone

400×400×100 strong scaling:

| GPUs | pre s/step | pre speedup | pre eff | post s/step | post speedup | post eff |
|---|---|---|---|---|---|---|
| 1 | 8.139 | 1.00x | 100 % | 3.957 | 1.00x | 100 % |
| 2 | 2.238 | 3.64x | **182 %** | 2.039 | 1.94x | **97 %** |
| 4 | 1.074 | 7.58x | **189 %** | 1.074 | 3.68x | **92 %** |
| 8 | 0.614 | 13.26x | **166 %** | 0.614 | 6.44x | **81 %** |

The superlinear efficiencies that made `PHASE_C_RESULTS.md` mark these points **DO NOT QUOTE** are
gone. Every point is now sublinear and monotonically degrading with GPU count.

**Model-independent confirmation.** `s400_g2` gives each GPU 200×400 columns — twice the work of
`w200x200_g1`'s 200×200:

- pre-port: 2.238 vs 2.373 s/step — the 2× -work case ran **faster**. No well-behaved code does this.
- post-port: 2.039 vs 0.945 s/step — the 2× -work case is slower, as physics requires.

This check depends on no model of the machine, only on the campaign's own two data points, so it is
the strongest single piece of evidence that the diagnosis was right and the fix worked.

**Spread signature.** Three of the four re-run configs fell to 3.1–6.5 %, matching the 2.8–5.3 %
band the unaffected `2x2`/`4x2` layouts always had — exactly what the host-holdout diagnosis
predicted.

### The `s400_g1` spread was one degraded node, not code instability — resolved

`s400_g1` initially showed a 25.6 % spread over 3 repeats. Three further repeats were run,
giving 6 in total, and the distribution is **bimodal, not noisy**:

  fast: 2355.9, 2358.5, 2365.7, 2385.9 s     slow: 2959.9, 2960.7 s

A forensic scan of the run artifacts localises the slow mode completely:

| job | sum (s) | node | `wrf.exe` |
|---|---|---|---|
| 5765422 | 2355.9 | `casper29` | `44f9be87…` |
| 5765424 | 2358.5 | `casper30` | `44f9be87…` |
| 5765646 | 2365.7 | `casper29` | `44f9be87…` |
| 5765645 | 2385.9 | `casper36` | `44f9be87…` |
| **5765423** | **2959.9** | **`casper25`** | `44f9be87…` |
| **5765647** | **2960.7** | **`casper25`** | `44f9be87…` |

**Both slow runs ran on `casper25`; every run on another node was fast.** All six staged the
identical binary (`44f9be87…`, verified from each run's `staged_inputs.sha256`), identical inputs,
byte-identical `modules.txt`, and `scatter:excl` placement with exactly one visible GPU. The host is
confirmed independently by WRF's own `rsl.out.0000` "hostname:" line, not only by `qstat`.
`casper29` was allocated twice, in two separate submission waves, and was fast both times.
`casper25` was allocated twice, in two separate waves, and was slow both times.

The slowdown is broad, not phase-specific: ordinary steps are ~44 % slower while radiation steps are
only ~5 % slower, and 91 % of the extra seconds come from non-radiation steps. WRF's own input
processing (2.08 s vs 12.31 s) and initial history write (7.52 s vs 25.80 s) are also degraded,
i.e. the effect is present outside the scored interval and outside the GPU kernels.

**Cause not determinable from these artifacts.** The campaign records only a pre-launch plain
`nvidia-smi`, not `nvidia-smi -q`, so SM/memory clocks, throttle reasons, under-load telemetry,
VBIOS and CPU model were never captured. Any claim of thermal throttling, clock capping or
defective hardware would be a guess. What is established is *where* the slow mode occurs, and that
it is reproducible there.

**`casper25` appears in no other configuration** — `s400_g2`, `w200x200_g1` and `w400x200_g2` never
landed on it, so no other row is affected.

Baseline under both treatments:

| treatment | n | median | s/step | spread |
|---|---|---|---|---|
| all 6 repeats | 6 | 2375.8 s | 3.986 | 25.46 % |
| `casper25` excluded | 4 | 2362.1 s | **3.963** | **1.27 %** |

On healthy nodes the 1-GPU point is the *tightest* measurement in the campaign (1.27 %), which is
the opposite of the original concern. **The choice between the two baselines moves the number by
0.58 % and changes no conclusion:**

| GPUs | s/step | speedup (all 6) | eff | speedup (no `casper25`) | eff |
|---|---|---|---|---|---|
| 1 | 3.986 / 3.963 | 1.00x | 100 % | 1.00x | 100 % |
| 2 | 2.039 | 1.95x | 98 % | 1.94x | 97 % |
| 4 | 1.074 | 3.71x | 93 % | 3.69x | 92 % |
| 8 | 0.614 | 6.49x | 81 % | 6.45x | 81 % |

The conservative all-6 median is used in the headline table in §6. Because the conclusion is
insensitive to the choice, no repeat is discarded from the record.

---

## 7. Recorded assumptions

- **The CPU arm was not rebuilt.** Without `-acc=gpu` the 12 directives are inert comments, so the
  CPU binary is semantically unchanged; rebuilding would only produce a second CPU binary that none
  of the scored CPU runs used. `build_cpu/share/module_bc.F` is deliberately left at the pre-port
  revision.
- The scored pre-port GPU binary (`3a7576bc…`) was recovered from `results/gpu_job5744804/run/`
  after an incremental rebuild deleted `build_gpu/main/wrf.exe`; its sha256 matches
  `build_gpu/pathA_marker.txt` and every `GPU_RUN_COMPLETE` in the campaign. Preserved at
  `bcport/baseline/wrf.exe.scored`.
- Perf runs were verified to have staged the intended binary: post-port `44f9be87…`,
  pre-port `3a7576bc…`.
