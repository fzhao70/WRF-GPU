VOID. The §8.3 third-arm experiment, as designed, could not measure what it set out to measure: removing `-acc=gpu` to get a CPU-only build also removes `mem:managed` (it lives on the same `FCOPTIM` line, only ever passed alongside `-acc=gpu`) from *both* arms, so the C/D comparison actually measured is COST_DECOMP's no-managed-memory row (tree change alone), not the ~1.5x managed-memory-escape effect the plan predicted — and on top of that the timing job was killed at walltime with only 9 of 12 runs complete. The one number this campaign *can* support (C/D = 0.987x, tree change alone with managed memory off for both arms) is a miss against the 1.04–1.13x prediction, and it sits inside C's own repeat spread: no measurable difference. The two ratios involving the reused H arm (A/D = 0.193, A/C = 0.195) are void, not results — they compare a build with every GPU port active (RRTMG, WSM6, sfclayrev, slab LSM, periodic BC) against builds with all of them disabled, not a Noah-MP-specific effect.

## What ran

Two new CPU-only (`-acc=gpu` and `mem:managed` both absent) builds, from the exact same pinned source trees W8 used:

- **C** — upstream Noah-MP tree, `-acc` removed. Source: `/glade/derecho/scratch/fzhao/tmp/w7-baseline.5832083.casper-pbs.7lDXgR/tree` (the tree that produced W8's pinned H/P0 binary). Built job `5834539.casper-pbs`, node casper25 (fine for compiling; casper25 was never used for timing).
- **D** — converted/ported Noah-MP tree, `-acc` removed. Source: `/glade/derecho/scratch/fzhao/tmp/w5-build.5831530.casper-pbs.jKX9Aj/tree` (the tree that produced W8's pinned G binary). Built job `5834540.casper-pbs`, node casper36.
- **A** — W8's existing H arm, reused verbatim (sha256 `3821a9214e2c61f545e368d41914de96962b340716efeb35cc26ed7cb83ee076`), re-timed in the same interleaved job as C and D.

Both source-only copies excluded every `.o`/`.mod`/`.a`/`.exe`/`.smod` file (`third_arm/prepare_third_arm.py`), so every object in both builds is a genuine from-scratch compile under the new flags, not a stale artifact. `phys/noahmp` in the live repo was never touched; both trees live under `/glade/derecho/scratch/fzhao/tmp/` (purgeable scratch — see "Build binary verification" below for what was copied into this repo before that happens).

Timing job **`5835361.casper-pbs`**, node **casper24** throughout (278 retained before/during/after node snapshots, all showing exactly this job's ID, zero on casper25), sequence `H C D` repeated: completed **H C D H C D H C D** (9 runs) then started a 10th (H) that was killed mid-execution (83 of 120 steps recorded in `rsl.error.0000`) when the job hit its 01:30:00 walltime (PBS `Exit_status=-29`, `resources_used.walltime=01:30:46`). No 4th repeat of C or D was reached.

## Measured medians

Per-run median = median of scored steps (steps 4+ of 120; the partial 10th run scores steps 4-83, 80 scored steps, using the same convention). Per-arm value = median of run medians.

| Run | Arm | Node | Median (s) | Notes |
| --- | --- | --- | ---: | --- |
| 01 | H | casper24 | 1.22791 | complete, 117 scored steps |
| 02 | C | casper24 | 6.28890 | complete, 117 scored steps |
| 03 | D | casper24 | 6.34347 | complete, 117 scored steps |
| 04 | H | casper24 | 1.22767 | complete |
| 05 | C | casper24 | 6.20393 | complete |
| 06 | D | casper24 | 6.37061 | complete |
| 07 | H | casper24 | 1.22680 | complete |
| 08 | C | casper24 | 6.33671 | complete |
| 09 | D | casper24 | 6.40220 | complete |
| 10 | H | casper24 | 1.23748 | **partial** — killed at walltime after 83/120 steps (80 scored); included for reference, see caveat below |

| Arm | n | Median of medians (s) | Floor-max (s) | Repeat span (s) |
| --- | ---: | ---: | --- | ---: |
| H | 4 (3 complete + 1 partial) | 1.22779 | 1.22680-1.23748 | 0.01068 |
| C | 3 | 6.28890 | 6.20393-6.33671 | 0.13278 |
| D | 3 | 6.37061 | 6.34347-6.40220 | 0.05873 |

C and D each have **3 of the protocol's planned 4** repeats; H has 3 complete plus 1 partial. **Caveat on the 4th H value:** run 10 was killed before completing 120 steps. `rsl.error.0000` (which had buffered a few more lines than `rsl.out.0000` at the moment of the kill signal — 83 vs 78 "Timing for main" records) gives a median of 1.23748 over its 80 scored steps; this is retained above because it is reproducible from the raw file and is consistent with the other three H values (within 0.9%), but it is not a full-protocol 117-scored-step run and is not pooled into any repeat-floor calculation with equal standing — no ratio's conclusion changes if it is dropped instead (dropping it would give H median 1.22767, changing A/D from 0.19273 to 0.19270 and A/C from 0.19523 to 0.19520).

## The three ratios, with attribution

| Ratio | Value | Repeat floor | Classification | Attribution |
| --- | ---: | ---: | --- | --- |
| **C/D** (PRIMARY) | **0.9872x** | 0.13278 s (C's own span) | **below the repeat floor** (0.615x the floor) | Tree change alone, with managed memory off for *both* arms — see "why this isn't the predicted quantity" below |
| A/D | 0.1927x | 0.05873 s | outside the repeat floor (87.6x the floor) | **VOID** — compares "every GPU port on" against "every GPU port off," not a Noah-MP-specific effect |
| A/C | 0.1952x | 0.13278 s | outside the repeat floor (38.1x the floor) | **VOID** — same defect as A/D |

**C/D = 0.9872x means D (the converted tree) is about 1.3% *slower* than C (upstream) on this measurement**, not faster, and that 1.3% is smaller than C's own 2.1% run-to-run spread (6.20393-6.33671 s). **This is not a measurable tree-conversion effect in either direction; it is inside the repeat floor.** The predicted range was 1.04-1.13x (nvfortran -O3 figures in `COST_DECOMP_RESULTS_2026-09-03.md`; 1.14-1.19x is the closer O2/warm-fixture analog). **The prediction missed** — not by landing outside the range in the same direction, but by finding no measurable effect at all where the smallest predicted effect was ~4%. This is reported as a miss, not explained away: possible reasons (below the noise floor of a 3-repeat single-node campaign; the converted tree's benefit is specifically escaping the managed-memory heap, and with managed memory removed from *both* arms that mechanism cannot show up at all; real second-order effects from the different memory layout without the managed-memory interaction) are distinguishable only with a redesigned experiment, not this one.

**A/D and A/C are not reportable as the plan's intended quantities.** Removing `-acc=gpu` from `FCOPTIM` disables OpenACC compilation project-wide, not just for Noah-MP: RRTMG, WSM6, sfclayrev, slab LSM (Noah legacy), and the periodic-BC OpenACC port all lose their device code in the same edit that was meant to isolate Noah-MP. Both C and D run the *entire* WRF step on the host. A (H) is the production GPU build with every one of those ports active and only Noah-MP on the host. So A/D and A/C measure "the whole GPU port set on" vs "the whole GPU port set off," which is a different and much larger effect than the Noah-MP-only comparison the plan asked for.

**Incidental, not a planned result:** 1/A_over_C = **C/H ≈ 5.12x**. Read narrowly: on this one node (casper24), one 400x400x100 step, 2x2/4-rank decomposition, 3 complete repeats per arm, the full accepted GPU port set (RRTMG + WSM6 + sfclayrev + slab LSM + periodic BC + Noah-MP-on-host) is worth about 5.1x over a build with every one of those ports' `-acc` disabled. This is a by-product of a void experiment and is not attributable to Noah-MP specifically; it is recorded here because it is real and reproducible from the same data, not because it answers section 8.3's question.

## Why the design could not have answered the question

`configure.wrf:170-172`:
```
FCOPTIM  = -O2 $(GPU_TP) -acc=gpu $(GPU_TARGET) -Minfo=accel   # arch selected by WRF_GPU_ARCH above
GPU_TARGET (v100) = -gpu=cuda12.9,cc70,lineinfo,mem:managed
```
`mem:managed` is a sub-option of `-gpu=...`, and `$(GPU_TARGET)` is only ever referenced on the `FCOPTIM` line immediately after `-acc=gpu`. There is no way to keep `mem:managed` while dropping `-acc=gpu` with a single-line edit of this configuration — removing one removes the other. `COST_DECOMP_RESULTS_2026-09-03.md` is explicit that the predicted ~1.5x host-only effect *is* the managed-memory tax (1.46-1.48x on the unmodified tree, ~1.03x on the converted tree, because the conversion deleted all 160 runtime allocations that would otherwise land on the `cudaMallocManaged` heap). Building C and D without `-acc=gpu` removes that heap assignment from *both* arms, so the one mechanism the prediction rests on cannot appear in a C/D comparison built this way. What C/D measured instead is COST_DECOMP's own no-managed-memory row — the tree change with no managed-memory interaction — which is a real quantity (and the one this campaign's C/D ratio should be read as) but is not the ~1.5x prediction. **A different design is needed for section 8.3**: e.g. an in-situ allocation trace (does the converted tree's state actually avoid `cudaMallocManaged` when the production `-acc=gpu ... mem:managed` build runs the host fallback), or a build that keeps `mem:managed` while separately forcing only Noah-MP's compilation unit off the device path (not attempted here, and not obviously achievable through `configure.wrf` alone since `mem:managed` is a link/allocator-wide runtime setting, not a per-file one).

## Two findings verified by reading the source, not inferred

**The GPU build's host fallback pays the managed-memory tax in full — A/D is not an upgrade path any user can take today.** `phys/noahmp/drivers/wrf/NoahmpDriverMainMod.F90`: `NoahmpDriverMain` calls `NoahmpDriverHostLoop` both when `NoahmpGpuCapable` is false and when a capable-but-unhandled column falls back (lines 9-27). `NoahmpDriverHostLoop` (lines 178-318, bracketed `W3_BEGIN_UPSTREAM_LOOP`/`END`) explicitly `use`s the unprefixed upstream modules — `ConfigVarInTransferMod`, `EnergyVarInTransferMod`, `NoahmpMainMod`, etc., not any `Gpu*`/`Soa*` equivalent — and declares `type(noahmp_type) :: noahmp` (line 206) as a local variable, i.e. the allocating, upstream AoS representation. So a user who runs today's production GPU build (`-acc=gpu ... mem:managed`) and takes the host-fallback path (any configuration `NoahmpGpuCapable` rejects) still executes the unconverted upstream tree under `mem:managed`, and gets none of the ~1.5x this campaign was trying to measure. A/D and A/C would be void for this reason even if the managed-memory confound above did not also apply.

**D is a valid host-executable arm because the GPU driver has no runtime API dependency.** `phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90` has exactly 254 `!$acc` directive lines and **zero** OpenACC/CUDA runtime API calls (`acc_malloc`, `acc_get_device`, `cudaMalloc`, etc. — none present). `NoahmpGpuCapable` (same file) is a pure predicate over `NoahmpIO`/`model_config_rec` (mask/config/thread-count checks) with no device query at all. This is why building D without `-acc` does not crash or silently fall back to C's code path: the `!$acc` lines become inert comments and the converted (SoA, fixed-shape) computational kernels execute as ordinary host Fortran loops, so D genuinely runs the *converted* physics on the host — which is exactly what made the (confounded) C/D comparison possible at all.

## Build binary verification (stands regardless of the void timing result)

Both `check_third_arm_build.py` gates (source: `third_arm/check_third_arm_build.py`, evidence: `third_arm/build_evidence/{C,D}/`) **PASS** after one correction. The original gate greped the full recursive `ldd` closure for forbidden libraries and both arms failed on `libcudart`; that was a false positive. `ldd` on this system pulls `libcudart.so.12`/`libnvidia-ml.so.1` in **transitively through OpenMPI 5.0.8's UCX 1.19.0** (`libucp`/`libucs`/`libucm`/`libuct`), which is built CUDA-aware for GDR on Casper — every MPI binary here shows this in `ldd`, including a genuinely CPU-only one, and it says nothing about WRF's own code. The corrected gate tests the binary's **direct** `DT_NEEDED` entries via `readelf -d` instead (`third_arm/build_evidence/{C,D}/wrf_exe_dt_needed.txt`), with the full `ldd` output retained alongside as evidence and annotated with this note (`wrf_exe_ldd.txt`).

| Check | Arm C | Arm D |
| --- | --- | --- |
| `.nv_fatbin` / `__nv_relfatbin` ELF sections | absent | absent |
| Direct `DT_NEEDED`: `libacchost`/`libaccdevice`/`libaccdevaux`/`libcudadevice`/`libcudart`/`libcuda.so` | none | none |
| Direct `DT_NEEDED` (full list) | netcdff, netcdf, 4x OpenMPI, libnvf/libnvomp/libnvhpcatm/libnvcpumath-avx512/libnvc (host-only nvhpc runtime), libc/libgcc_s/libm | same |
| `libcudart`/`libnvidia-ml` in recursive `ldd` | present, transitive via UCX only | present, transitive via UCX only |
| `configure.wrf`: `-acc=gpu`, `-DWRF_OPENACC`, `$(GPU_TARGET)`/`mem:managed` on the `FCOPTIM` line | all absent | all absent |
| `Gpu*.o` objects under `phys/noahmp/drivers/wrf/` (top level) | 0 | **17** |
| `Gpu*.o` objects, whole `phys/noahmp` tree (incl. generated per-routine SoA modules) | 0 | 160 |
| `wrf.exe`/`ideal.exe` sha256 | `c4ebbe03e9...ae17` / `6985e6fe7b...ae5f4` | `f277a1fbd3...2003` / `4482ccc612...338` |
| `NoahmpMainMod.F90` source | byte-identical to D's (296ee92a..., 8904 B) — the port does not touch this file's text | byte-identical to C's |
| `NoahmpDriverMainMod.F90` source | differs from D's (confirmed by diff) | differs from C's |

At runtime (the 9 completed timing runs, all on the exclusively-reserved casper24 node, `place=excl`, so any `nvidia-smi --query-compute-apps` entry could only be our own process): **H showed a CUDA compute-app entry in every run; C and D showed none in any run.** This is a runtime, not merely static/source, confirmation that C and D genuinely never opened a CUDA context, on top of the binary-level checks above.

## What this does NOT establish

- **The predicted ~1.5x host-only managed-memory effect.** Not measured, and not measurable by this design — see "Why the design could not have answered the question" above. Still open.
- **Any Noah-MP-specific speedup or slowdown from the tree conversion, under production build settings (`mem:managed` present).** C/D here measured the no-managed-memory case only.
- **A/D or A/C as an upgrade path.** Void by two independent reasons: the managed-memory confound (this section) and the host-fallback finding (previous section) — even a clean, complete 12-run timing job under this same build design would not have fixed either.
- **The ~5.1x C/H figure as a Noah-MP result.** It is the whole accepted GPU port set (RRTMG, WSM6, sfclayrev, slab LSM, periodic BC, Noah-MP-on-host), not Noah-MP alone, and it is from 3 repeats on one node.
- **A complete 4-repeat-per-arm campaign.** C and D each have 3 complete repeats, not the protocol's planned 4; the 4th H value is a partial (83/120-step) run kept for reference only.
- **Anything about G3's open numerical-envelope items, G1, or the sea-ice/W8 items in the plan's section 8.1/8.2.** This is a timing-only campaign and establishes nothing about correctness beyond what W8/W7 already recorded.

## Provenance

- Predictions recorded before any build or timing run: `third_arm/PREDICTIONS.md`.
- Build/prepare scripts: `third_arm/prepare_third_arm.py`, `third_arm/build_third_arm.pbs`, `third_arm/check_third_arm_build.py` (corrected version, DT_NEEDED-based).
- Build evidence retained in-repo (the scratch build trees are purgeable): `third_arm/build_evidence/{C,D}/` — `build_gates.json`, `prepare_manifest.json`, `wrf_exe_ldd.txt`, `wrf_exe_dt_needed.txt`, `wrf_exe_sections.txt`, `compile.exit_status.txt`, `compile.log.gz`, module/compiler version files, and (arm D) the top-level `Gpu*.o` listing.
- Pinned, hash-verified binaries: `third_arm/binaries/{wrf_H,wrf_C,wrf_D,ideal}.exe`, pins in `third_arm/third_arm_pins.json`.
- Timing harness: `third_arm/run_timing_third_arm.py`, `third_arm/run_timing_third_arm.pbs` (includes the runtime `nvidia-smi --query-compute-apps` check added during this campaign).
- Raw timing evidence, PBS job `5835361.casper-pbs`: `third_arm/runs/5835361.casper-pbs/` (278 node snapshots, 9 complete run records + 1 partial, per-run GPU binding and compute-app JSON, `harness_pins.json`, `hashes_before.json`).
- Void-result aggregation (computed directly from the raw records above, since the strict `aggregate_third_arm.py` assumes a complete 12-run campaign and does not apply to a walltime-killed job): `third_arm/aggregation_third_arm_void.json`.
- PBS scheduler record for the timing job: `exec_vnode=(casper24:ncpus=16:ngpus=4:mem=209715200kb)`, `Account_Name=WYOM0247`, `Exit_status=-29`, `resources_used.walltime=01:30:46`.

## Next step (not undertaken here)

A separate agent is taking the corrected experiment. Candidates worth recording for that redesign: (a) an in-situ allocator trace (e.g. `LD_PRELOAD` malloc/`cudaMallocManaged` interposer) comparing the production `-acc=gpu ... mem:managed` build's host-fallback path against a hypothetical converted-tree host path, without ever removing `-acc` from the whole binary; (b) a per-translation-unit override that keeps `mem:managed` linked for the whole binary while compiling only `phys/noahmp` without `-acc`, if nvfortran's linker permits mixed `-gpu=` object files (untested here); (c) reworking the timing job's walltime budget (CPU-only arms run ~5x slower per step than the GPU arm, so a like-for-like repeat count needs roughly 5x the W8 walltime, or C/D should run in their own job separate from H).
