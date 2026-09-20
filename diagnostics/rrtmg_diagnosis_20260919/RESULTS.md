# RRTMG diagnosis from the current records, 2026-09-19

RRTMG dominates the measured radiation-on workload, but the latest A100 benchmark does
**not include the accepted September 18 RRTMG optimizations**. Combining those changes
with the Phase 16 build is the first improvement to measure. The remaining solver work
should target useful parallel execution and live state, guided by a fresh profile of
that combined executable.

This is an analysis of existing runs and source/object/executable identities. No WRF
source was changed, no executable rebuilt, and no new batch job submitted.

## 1. The A100 benchmark and current source contain different RRTMG implementations

The Phase 16 stage-4 run, job `7531402.desched1`, uses executable
`7f98b79363958aef9f1b2fe3e4e3f5bd307600134f17dfa70e7f01db087b70a4`.
Its retained build tree is `../phase16_async_overlap_20260919/build_stage2c/WRFV4.8.0`.

| Property | Stage 2c A100 build | Current working source |
| --- | --- | --- |
| SW column mapping | `gang num_gangs(ncol) vector_length(1)` | `gang vector`, private column scalars |
| SW `COLMAX` | 512 | 8192 |
| SW transport layout | level first | 39 pools column first |
| LW stage routines | 20 `routine vector` directives | those 20 converted to `routine seq` |
| LW solver mapping / `COLMAX` | one thread per block / 1024 | one thread per block / 1024 |

This is supported by more than a comparison of source comments:

- RRTMG `.F`, preprocessed `.f90`, and `.o` hashes match exactly across Phase 15
  `build_port2`, Phase 16 `build_stage0`, and `build_stage2c`.
- The LW/SW members extracted from both the Phase 15 and stage-2c `libwrflib.a`
  match their respective standalone objects.
- The stage-2c build executable, published `bin_stage2c/wrf.exe`, and executable in
  `g4_rad_clean1` have the same SHA-256.
- [The stage-0 build script](../phase16_async_overlap_20260919/scripts/build_stage0.pbs)
  seeds from Phase 15 and explicitly retains its physics objects. The later async
  stages modify other modules.

The statement in the Phase 16 records that its reference is “what committed HEAD
builds” must therefore be qualified: that reference retains older RRTMG physics.
The async A/B experiment remains valid for that reference, but it does not measure
the combined current RRTMG and async implementation. Full hashes are in
[summary.json](summary.json).

## 2. How much radiation actually costs

I recalculated the unprofiled logs from both clean repetitions in the same A100 job.
The selected windows are steps **9–24 and 41–56**: four complete eight-step radiation
cycles, away from startup and the history-write region around step 31. Radiation
runs at steps 9, 17, 41 and 49 within these windows.

| A100 GPUs | Ordinary step within windows | Radiation timestep | Mean step including radiation |
| --- | ---: | ---: | ---: |
| 1 | 0.38912 s | 14.43816 s | 2.14525 s |
| 2 | 0.26176 s | 7.40151 s | 1.15423 s |
| 4 | 0.21701 s | 3.80922 s | 0.66603 s |

The radiation timestep includes dynamics and other physics. Subtracting the ordinary
step gives an incremental radiation **proxy** of 3.59221 s/call on four GPUs. The
separate section-timer run, with `WRF_PROF_SYNC=1`, attributes **66.88% of
`SOLVE_EM_TOTAL` to `rad_driver_tim`** over the same windows. These independently
support radiation as the main cost; their absolute times should not be combined.

Two qualifications change how the existing diagnosis should be read:

1. [Stage 4's 1.134x radiation-on scaling](../phase16_async_overlap_20260919/STAGE4_RESULTS.md)
   measures **ordinary timesteps with radiation timesteps excluded**. It is not
   radiation-call scaling. The selected complete-cycle means above give **1.733x**
   from two to four GPUs; the radiation timesteps themselves give **1.943x**.
   The solver remains expensive even though this scaling is fairly good.
2. These are selected-window statistics, not full-run wall times. Including all
   seven warmed radiation timesteps, including the slow step 33, gives 3.86338 s
   on four GPUs. New timing runs should disable history output rather than rely
   on exclusions.

The probe's 59.5% rank-skew share is a fraction of **instrumented halo wait**, with
barriers inserted, averaged across its run. It is not the recoverable fraction of
RRTMG time. In the four selected radiation calls, the section-timer run's maximum
minus minimum radiation duration across ranks is only 0.075–0.088 s on a roughly
3.6 s call. Rank balancing needs per-call evidence before it becomes the leading
RRTMG optimization.

## 3. Why the older solver is slow

The [September 17 A100 Nsight report](../rrtmg_nsight_derecho_20260917/RESULTS.md)
profiles the older solver mapping and supports the following mechanisms. Its exact
executable is distinct from stage 2c, and it predates the accepted SW/LW changes;
these counters must not be presented as measurements of the current source.

| Metric | SW | LW |
| --- | ---: | ---: |
| Active threads per warp | 1 of 32 | 1 of 32 |
| Registers per thread | 255 | 255 |
| Achieved warp occupancy | 7.02% | 10.91% |
| Issue-active scheduler cycles | 21.10% | 20.51% |
| DRAM throughput / peak | 0.95% | 0.71% |
| L1/TEX dependency stall share | 29.0% | 56.8% |

**Too little useful execution is available to cover instruction and memory latency.**
Each one-thread block uses only one warp lane. The long per-column call chain also
uses many registers; LW has substantial local-memory traffic. Its serial vertical
transport recurrences make latency particularly visible. High branch efficiency
in a one-active-lane warp does not imply efficient use of the warp.

This evidence does not indicate saturated DRAM bandwidth. NVIDIA's
[profiling guide](https://docs.nvidia.com/nsight-compute/ProfilingGuide/)
defines long-scoreboard waits as L1TEX dependencies, which can involve local/global
memory; they do not by themselves establish an HBM bandwidth bottleneck. The
[CUDA best-practices guide](https://docs.nvidia.com/cuda/cuda-c-best-practices-guide/index.html#occupancy)
also explains why register use constrains occupancy and why higher occupancy alone
does not guarantee better performance.

The source-correlated samples point to transport: SW `spcvmc_sw`/`vrtqdr_sw`/
`reftra_sw` account for about 82% of SW samples, and LW `rtrnmc` for 66.6% of LW
samples. These are sample shares, not separately timed routine percentages.

Residency is secondary in that capture: the SW/LW solver host ranges together
account for about 90% of the marked radiation call. Copy-engine activity is
0.0494 s and the host interval without traced GPU activity 0.3370 s, within a
3.7531 s call. GPU fault service overlaps execution and synchronization mostly
waits for kernels; neither should be added to kernel time. The audited linked
solver paths have no remaining device allocator calls.

The August [residency diagnosis](../../project_docs/reviews/RRTMG_GPU_DIAGNOSIS.md)
is historical. For example, current LW result copy-out is already a device kernel
and current SW driver staging is persistent. Reimplementing those fixes would not
address the measured bottleneck.

## 4. Why some attempted optimizations regressed

The V100 experiments provide direct A/B evidence, separate from the A100 counters.

**SW needs mapping, batch size and layout together.** The accepted combination
reduced the radiation-cost proxy from 4.561 to 2.286 s, or 49.9%; SW solver device
time fell 69.6%. Mapping alone at the old batch size regressed about 32%.
At approximately 500 columns, 128-thread column blocks give only four blocks per
launch. The larger batch supplies more blocks, and column-first hot scratch gives
adjacent lanes adjacent addresses. These measured gains are on V100, not an A100
speedup guarantee. See the [SW record](../rrtmg_v100_port_20260917/RRTMG_SW_PORT_AND_NEXT_MOVES.md).

**LW does not inherit SW's optimum.** With accepted SW already present, the
[LW experiments](../rrtmg_v100_port_20260917/candidates/LW_DIRECT/RESULTS.md) found:

| LW experiment | Radiation-cost proxy | Interpretation |
| --- | ---: | --- |
| Base, casper24 | 2.2866 s | Old LW |
| `routine seq` only, same job | **1.9201 s** | Accepted, 16.03% faster |
| Column mapping + 14 transport-pool transposes, same job | 1.9997 s | Slower than `seq` alone |
| Same mapped/transposed arm, `COLMAX=16384`, same job | 2.3098 s | Worse than base |
| Add cloud staging transposes, later paired job | 2.0659 s | Slower than that job's `seq` 1.9201 s |

The retained current-source choice is therefore LW `routine seq`, one thread per
block, `COLMAX=1024`. Mapping loses even after the tested larger batches and
partial layout changes. Larger scratch footprints, changed locality and divergent
cloud branches are plausible contributors, but the timings alone do not isolate
their individual costs. They do establish that repeating these same variants is
low priority.

Fresh static inspection of the retained V100 executables adds evidence about the
`seq` conversion: the LW main kernel's reported stack allocation falls from
**2000 to 1176 bytes**, and shared allocation from **280 to 0 bytes**, while register
count remains **255**. This is consistent with simpler generated code, but does not
measure dynamic spill traffic or establish a sole cause of the speedup.
[Resource provenance](resource_provenance.json), [base](resources_lwbase.txt),
[seq](resources_lwseq.txt).

Some explanatory prose in the earlier SW/LW records is too strong. The 39 changed
SW pools are principally 2-D level vectors; `sp_ztaug` and `sp_ztaur` remain 3-D,
and the records' example `sp_taucmc` is absent from this source. Old level-first
SW vectors also had within-column locality. The measured transpose benefits are
valid, but their explanation should be based on hot accesses and active lanes,
not the claim that only LW sacrifices within-column locality or on pool footprint
alone. The LW campaign tested the hot three staging arrays, not all eight; its
rejection applies to the measured designs, not all possible lane mappings.

## 5. Recommended next work, in order

1. **Integrate the accepted implementations in one isolated A100 build.** Start
   with the measured stage-2c tree, replace and force-recompile the SW/LW modules
   from accepted commits `6e5f84369` and `3e2b76c2c`, and relink the archive and
   executable. Retain the old executable as control. Measure SW first and LW
   second so their effects remain attributable. Confirm the compiled launch
   geometry and actual batch sizes, including final partial batches.

2. **Measure that combined build before designing a new solver.** Use same-node,
   interleaved unprofiled repeats, history disabled, fixed physics and cadence.
   Report radiation-driver time per rank, the slowest rank per call, and means of
   complete eight-step cycles. Profile representative warmed kernels separately
   on Derecho, where the earlier counter capture succeeded. Capture registers,
   occupancy, useful lanes, local traffic, eligible warps and source stalls.
   Recheck the SW batch/block-size trade on A100; 8192 is a V100-tested starting
   point, not a universal optimum.

3. **First new code experiment: separate transport from coefficient/optical
   preparation.** The current solver combines cloud optics, coefficient setup,
   gaseous optical depth and transport in one kernel. A bounded experiment can
   split immediately before LW `rtrnmc` (and, if the new profile favors SW, before
   `spcvmc_sw`), retain intermediate arrays on device, and keep each column's
   arithmetic order. This permits each stage to use an appropriate mapping and
   may reduce live state. Measure the added launch and scratch traffic as well as
   any reduction in register/local traffic. A split will not help occupancy if
   transport itself still requires the same registers. Keep `inatm` separate;
   its fusion has already failed in the compiler.

4. **If transport still dominates, test bounded spectral parallelism.** Work on
   a small band/g-point tile, with explicit scratch ownership and a fixed-order
   final accumulation. Keep vertical recurrences sequential initially. Avoid
   allocating full-depth scratch for every spectral lane: the earlier widening
   experiment was slower. This is a higher-risk research direction, not an
   established speedup.

5. **Address the newly measured residency or imbalance remainder.** Persist or
   move specific host-touched McICA/compaction data only when the combined trace
   shows meaningful time there. Record daylit/cloudy column counts and per-chunk
   durations before changing load distribution; preserve global column identity,
   McICA streams and output order if columns are reordered. Do not infer a large
   radiation load-balancing opportunity solely from the halo-skew percentage.

Correctness needs separate treatment for the two accepted physics changes. The
SW combination was bit-identical across 292 floating fields in its campaign.
LW `seq` was **not** bit-identical under production flags: the record localizes
the initiating difference to one-ULP FMA changes, with later coupled-model
divergence; the controlled no-FMA/IEEE oracle was exact. An A100 integration
should test each change against the corresponding reference and retain that
numerical qualification. A comparison against the old A100 binary cannot
silently inherit Phase 16's bit-identity claim.

As a prioritization illustration only, radiation's measured roughly two-thirds
share means halving that component would reduce cycle time by roughly one-third
if other costs stayed fixed. It is not a forecast of the V100 changes on A100.

## Reproduction

From the repository root:

```bash
python3 diagnostics/rrtmg_diagnosis_20260919/analyze_existing.py \
  --cuobjdump /glade/u/apps/common/25.10/spack/opt/spack/cuda/12.9.0/b74h/bin/cuobjdump
```

The script asserts 60 completed steps per clean run, verifies `steps.txt` against
the original WRF logs, checks the full-cycle arithmetic, compares inherited
physics source/preprocessed/object hashes, checks archive members, and verifies
the retained benchmark executable identity. It writes only the analysis artifacts
beside this report. Source lines of particular relevance in the current tree are
SW solver `phys/module_ra_rrtmg_sw.F:10990`, SW batch limit `:12089`, LW solver
`phys/module_ra_rrtmg_lw.F:12932`, LW batch limit `:13721`, and LW transport `:4139`.
