# R7 — incremental ABC23 timing and 400x400x100 output identity

Reviewed 2026-09-08. Job `5848763.casper-pbs` completed both estimands on
`casper08`. The independently reduced window sums decrease beyond their
within-arm repeat spans. The step medians remain below their repeat floors,
but cannot resolve the per-radiation-call effect at this cadence.
Launch-level exercise at this geometry remains **OPEN**.

Paths below are relative to the residency-merge packet unless stated otherwise.
`RESULTS = r7/results.5848763.casper-pbs.yJbTKd/`;
`WRFROOT = /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0`.
The supplied term `400^3` denotes **400x400x100** here; no 400x400x400 run exists.
This record is an R7 contribution to R8, not an R8/G4 acceptance packet.

## 1. Job, environment and preserved refusal

| Item | Evidence / value |
|---|---|
| Job / node | `5848763.casper-pbs` / `casper08`; all 648 retained scheduler snapshots agree |
| exec_vnode, including each run's endpoints | `(casper08:ncpus=4:ngpus=4:mem=188743680kb)` |
| Requested allocation | One exclusive chunk, 4 CPUs, 4 MPI ranks, 4 V100 32GB GPUs, 180 GB; walltime `06:00:00` |
| PBS account / execution queue | `Account_Name=WYOM0247`, `queue=nvgpu` (Casper routing) in retained qstat JSON |
| Co-tenancy | Distinct full PBS job-ID count **1** in every one of 648 pbsnodes snapshots, set `{5848763.casper-pbs}`; **0 other jobs** |
| Final PBS walltime / exit status, as supplied by submitter | `03:35:15` / `Exit_status=0`; final accounting record is not retained here |
| Independently reconstructible elapsed time | Start `2026-09-07 22:14:57 America/Denver` = `2026-09-08T04:14:57Z`; final snapshot `07:50:12Z`; difference **03:35:15** |
| Last sampled PBS state | `R`, `resources_used.walltime=03:35:00`, no `Exit_status` key; this is not final accounting |
| Application completion | 16 WRF launches return 0; 16 runs x 4 successful ranks; 600 sequential rank-0 timing lines per run |
| Loaded modules | `ncarenv/25.10:nvhpc/25.9:cuda/12.9.0:ucx/1.19.0:openmpi/5.0.8:hdf5/1.14.6:netcdf/4.9.3` |
| Runtime controls | `NETCDF_classic=1`, `OMP_NUM_THREADS=1`, `OMP_DYNAMIC=FALSE`, `OMP_MAX_ACTIVE_LEVELS=1`; `NVCOMPILER_ACC_NOTIFY` unset |
| Private TMPDIR | `RESULTS/tmp.4XUxJ5`, created after module loads |

Sources: `RESULTS/node_0001_campaign_before.qstat.json`,
`RESULTS/node_0648_campaign_after.qstat.json:15,17,20,25,41`,
`RESULTS/node_0001_campaign_before.pbsnodes.json:9,12`,
`RESULTS/environment.json:8,10,17,43`, `RESULTS/summary.json:487`.
All 1,296 raw scheduler files were re-read and their SHA-256s checked against
the summary. Every per-run endpoint has the same vnode and job set.
The environment contains `PBS_ACCOUNT=WYOM0200` (`environment.json:20`);
the scheduler's `Account_Name=WYOM0247` is the allocation account used here.
Do not substitute that inherited environment value for scheduler evidence.
Exclusivity is requested and sampled; sharing entirely between snapshots is
not excluded by polling.

| MPI rank | Assigned GPU UUID, Tesla V100-SXM2-32GB |
|---:|---|
| 0 | `GPU-6783ace8-3af4-aaca-406e-cacd70eae7e6` |
| 1 | `GPU-a2874c56-e23b-a249-6222-2c7205360aac` |
| 2 | `GPU-83a80b5c-fa0c-f77c-1589-68aace52b5de` |
| 3 | `GPU-7b85bb28-2998-ab2b-fec6-e8c2c06971a7` |

`RESULTS/gpu_binding.jsonl:1` and `summary.json:192` record the four-rank
probe. All 36 before/after GPU inventories (campaign, ideal, 16 WRF launches)
are byte-equal and rehash to their recorded values. The binder is
`/glade/derecho/scratch/fzhao/WRF-GPU/phase0/gpu_bind_pbs.sh`.

All three binaries were independently rehashed by the confirmation dry-run;
actual SHA-256 equals both the expected and observed hash in
`RESULTS/summary.json:2`, and the R5 pins (`r5/R5_RESULTS.md:5`).

| Binary | SHA-256 | Match |
|---|---|---|
| `arms/binaries/wrf.exe.H` | `92b401f5d6d42a432a7118f47fc55040c525ddf5e97f3ff336a250c2ab327373` | yes |
| `arms/binaries/wrf.exe.G` | `673cd431df64511db92e5065259c5949e00c3f1828f751e5062b6ee1ab0c8b17` | yes |
| `arms/binaries/ideal.exe` | `c4d56a4a77b14f7c3c6b1919a6e2b636615622c5bd6e589210b6cad0b833ae41` | yes |

Earlier job **5848761.casper-pbs self-refused** before any model or scheduler
snapshot. `r7/results.5848761.casper-pbs.texHtq/summary.json` retains 16
PENDING attempts, zero snapshots, and `PARTIAL_OR_REFUSED`. Its stdout is
**`rrtmg_r7.o5848761:2` at the packet root**, not `r7/rrtmg_r7.o5848761`:

```text
R7_RUN_FAILED: TMPDIR must be private under this results directory
```

The submitter reports a 12-second refusal and directly verified that
`module load ncarenv/25.10` resets TMPDIR to the shared
`/glade/derecho/scratch/$USER/tmp`. The wrapper had set private TMPDIR before
that load. `r7/run_r7.pbs:16` records the correction: create results and TMPDIR
after the modules. This is an observed working gate and a wrapper defect,
not a discarded performance sample. The 12-second duration is supplied
accounting, not independently recoverable from this failed summary.
Its two PARTIAL_OR_REFUSED literals belong to 5848761. The successful literals
are in **`rrtmg_r7.o5848763:2`**, and say `job=5848763.casper-pbs status=MEASURED`.
Neither stdout nor either job's summary has been edited.

## 2. Completion, reduction and two harness defects

All eight combo and all eight Noah directories have `SUCCESS COMPLETE WRF`
in each of `rsl.error.0000` through `.0003`: **64 successful rank logs**.
Each rank-0 error log has exactly **600** finite positive timings, in order
from `0001-01-01_12:00:01` through `12:10:00`: **9,600 timing records** total.
This is 600 records per run on rank zero, not 600 independently timed records
on every rank. Example: `RESULTS/combo_01_H/rsl.error.0000:639,644`.
The standalone parser checks all 16 runs without importing `run_r7.py`.
The recorded raw log SHA-256 mappings and all 16 staged namelist hashes were
also rechecked. Every run uses 400x400x100, 2x2 ranks, dt=1 s, radt=1 minute,
dx=dy=100 m, ztop=4000 m, and time_step_sound=6.

Headline window: **steps 4..599**, discarding three warmups and final history
step 600; **n=596** per run. `step_median` is the per-arm median of four
per-run medians. `window_sum` is the per-arm median of four per-run sums.
For either metric, delta=G-H, percent=100*delta/H, comparison span is the
maximum of the two within-arm max-minus-min spans. Equality is inside the
repeat floor. No pooling, run removal, percentage averaging or cross-job
absolute-time subtraction occurs. Arithmetic uses decimal timing literals;
the even-length median averages its two central values.

**Defect 1 — I omitted combo's cumulative result.** `run_r7.py:490` reduces
`sum_s` only when `case == 'noah'`. Thus `summary.json:38` has
`estimands.combo.published_window_sum=null`, and my harness's combo terminal
literal omitted the window sum. Every combo per-run sum was present. The
new derivation computes the missing aggregate from raw logs; the job evidence
remains unchanged. Restricting the supplemental metric to estimand 2 omitted
the effect-sensitive cumulative result for the phase's primary estimand.

**Defect 2 — my terminal median verdict omitted the essential blindness
caveat.** Although the prospective prose mentioned infrequent radiation,
the bare "below the repeat floor" literal does not convey that this median
cannot resolve ABC23 at STEPRA=60. Section 5 supplies the all-run evidence.
Keep the median result, but do not read it as evidence of no ABC23 effect.

There is also an explicit **window difference from the original contract**:
`run_r7.py:84` uses steps 4..600 (597 values) for `median_s`; only its sum
uses 4..599. The supplied headline step medians are the latter-window
reanalysis, not the literal `summary.json` medians. The independent program
also reproduces the original medians below. These are separate reductions,
not a silent rewrite of the prospective protocol.

## 3. Estimand 1 — ABC23 with Noah-MP active (combo)

Both binaries contain the Noah-MP GPU port; `sf_surface_physics=4` activates
it. G adds ABC23 to H. This estimates incremental ABC23 on the combined base;
there was no prior combo percentage expectation.

| Metric, steps 4..599 | H (s) | G (s) | G-H (s) | Change | Repeat span (s) | Verdict |
|---|---:|---:|---:|---:|---:|---|
| step_median | 0.893215000 | 0.890370000 | -0.002845000 | -0.318512% | 0.004935 | below the repeat floor; radiation-blind median |
| window_sum, added derivation | 780.640090000 | 771.292485000 | -9.347605000 | -1.197428% | 4.129450 | decrease exceeds repeat span |

Step-median H range `[0.890630,0.895565]`, G `[0.889195,0.892880]` s.
Window-sum H range `[778.138640,782.268090]`, G `[770.388300,772.587250]` s.
The cumulative decrease exceeds the repeat span within this PBS job.
This does not measure the Noah-MP port's own benefit.

## 4. Estimand 2 — transfer with retained WSM6/Noah/RRTMG

`sf_surface_physics=2`: Noah-MP is inactive but its GPU port is in both
binaries. Geometry, physics, duration, initial state and metric family match
the retained published experiment. The Noah namelist is the pinned published
namelist; `r7/input_pins.json` names its retained initial file and runtime assets.

| Metric, steps 4..599 | H (s) | G (s) | G-H (s) | Change | Repeat span (s) | Verdict |
|---|---:|---:|---:|---:|---:|---|
| step_median | 0.622440000 | 0.618942500 | -0.003497500 | -0.561902% | 0.005545 | below the repeat floor; radiation-blind median |
| window_sum | 640.853675000 | 630.664835000 | -10.188840000 | -1.589886% | 3.515650 | decrease exceeds repeat span |

Step-median H range `[0.622130,0.622645]`, G `[0.618410,0.623955]` s.
Window-sum H range `[640.363910,641.213430]`, G `[630.576270,634.091920]` s.
The exact G median is 0.6189425 s and delta is -0.0034975 s; the prompt's
0.618942 and -0.003498 are their six-decimal half-even representations.

The prior published **-1.520%** was attached to a base with **no Noah-MP GPU
port** (`WRFROOT/PHASE_RRTMG_RESIDENCY_MERGE_PLAN.md:118,122`;
`/glade/derecho/scratch/fzhao/WRF-GPU/rrtmg_residency/RRTMG_RESIDENCY_RESULTS.md:3,10,63`).
An additional raw-log reparse of its eight `perf_grid400.5835096.casper-pbs/run_*`
directories reproduces the historical within-job reduction 611.491200 to
602.196220 s, -9.294980 s, -1.520051310632% (published -1.520%), span 7.753870 s.
Those absolute values are historical provenance only; no cross-job absolute
comparison is made. R7's **-1.589886%** supports transfer of the published
relative reduction to the combined base at the same geometry and metric
family. The base, node and run ordering differ; this is **not exact replication**.
Each experiment's decrease exceeds its own repeat span.

For audit agreement, these are the original harness's 4..600 step medians,
independently reproduced by `original_step_median` in the new program:

| Case, original n=597 | H (s) | G (s) | G-H (s) | Change | Span (s) |
|---|---:|---:|---:|---:|---:|
| combo | 0.893220000 | 0.890380000 | -0.002840000 | -0.317951% | 0.004930 |
| noah | 0.622445000 | 0.618955000 | -0.003490000 | -0.560692% | 0.005550 |

Both original verdicts remain below the repeat floor with the same blindness
qualification. All 16 raw series and per-run original medians/sums agree with
the harness; both original median aggregates and the existing Noah sum
aggregate agree within 1e-9. Combo's sum aggregate was absent, not disagreeing.
R8 can cite these two implementations for like-window agreement, and must
retain the original terminal literals as written.

## 5. Radiation-step partition — all 16 runs

Use a **single fixed threshold per case**: 1.5 times that case's H-arm median
of run medians over steps 4..599. Combo threshold=**1.339822500 s**;
Noah=**0.933660000 s**. Apply it unchanged to H/G and every repeat.
Every run has **9** steps strictly above threshold and **587** others.
The slow-step indices are exactly **61,121,181,241,301,361,421,481,541**.
This agrees with STEPRA=nint(radt*60/dt)=60 and ra_call_offset=0:
`WRFROOT/phys/module_physics_init.F:2276`,
`WRFROOT/phys/module_radiation_driver.F:1128,1141`,
`RESULTS/combo_01_H/namelist.output:23766`.
Example radiation timings: `RESULTS/combo_01_H/rsl.error.0000:100,580`.
The startup radiation call at step 1 is outside the window.

These are whole-model elapsed times on radiation-containing steps, including
other work; they are **not isolated radiation kernel or radiation-call times**.
The threshold/cadence agreement is a timing classification, not a device trace.

| Run | Slow count | Slow sum (s) | Other count | Other sum (s) | Window sum (s) |
|---|---:|---:|---:|---:|---:|
| combo_01_H | 9 | 255.444810 | 587 | 525.513420 | 780.958230 |
| combo_02_G | 9 | 247.342150 | 587 | 523.046150 | 770.388300 |
| combo_03_H | 9 | 254.764350 | 587 | 523.374290 | 778.138640 |
| combo_04_G | 9 | 247.061960 | 587 | 524.105830 | 771.167790 |
| combo_05_H | 9 | 255.377010 | 587 | 524.944940 | 780.321950 |
| combo_06_G | 9 | 247.467150 | 587 | 525.120100 | 772.587250 |
| combo_07_H | 9 | 255.836660 | 587 | 526.431430 | 782.268090 |
| combo_08_G | 9 | 248.219550 | 587 | 523.197630 | 771.417180 |
| noah_01_H | 9 | 274.004950 | 587 | 366.358960 | 640.363910 |
| noah_02_G | 9 | 266.337230 | 587 | 367.754690 | 634.091920 |
| noah_03_H | 9 | 274.187510 | 587 | 366.663020 | 640.850530 |
| noah_04_G | 9 | 266.187320 | 587 | 364.429100 | 630.616420 |
| noah_05_H | 9 | 274.023100 | 587 | 366.833720 | 640.856820 |
| noah_06_G | 9 | 266.275820 | 587 | 364.437430 | 630.713250 |
| noah_07_H | 9 | 274.278170 | 587 | 366.935260 | 641.213430 |
| noah_08_G | 9 | 266.179140 | 587 | 364.397130 | 630.576270 |

| Case / partition | H median of four sums (s) | G median of four sums (s) | G-H (s) | Repeat span (s) |
|---|---:|---:|---:|---:|
| combo / slow | 255.410910 | 247.404650 | -8.006260 | 1.157590 |
| combo / other | 525.229180 | 523.651730 | -1.577450 | 3.057140 |
| noah / slow | 274.105305 | 266.231570 | -7.873735 | 0.273220 |
| noah / other | 366.748370 | 364.433265 | -2.315105 | 3.357560 |

| Case / partition | Total across four H runs (s) | Total across four G runs (s) | G-H total (s) |
|---|---:|---:|---:|
| combo / slow | 1021.422830 | 990.090810 | -31.332020 |
| combo / other | 2100.264080 | 2095.469710 | -4.794370 |
| noah / slow | 1096.493730 | 1064.979510 | -31.514220 |
| noah / other | 1466.790960 | 1461.018350 | -5.772610 |

The total rows are additive diagnostics, not replacement estimands.
Medians of separate components need not add to the median of window sums.
Both radiation-containing median decreases exceed their partition repeat spans;
both other-step median differences are inside their partition spans.
The first H/G pair reproduces the supplied rounded diagnostic: combo slow
255.445 vs 247.342 s, delta -8.103 s; other 525.513 vs 523.046 s, -2.467 s.
Noah slow 274.005 vs 266.337 s, -7.668 s; other 366.359 vs 367.755 s,
**+1.396 s**. Other-step paired differences have either sign across repeats.

For this per-radiation-call optimization at **STEPRA=60**, the step median
cannot resolve the change in nine slow observations: the median remains
among the 587 steps without a scheduled radiation call. Its "below the
repeat floor" verdict is a **property of the metric, not evidence of no
effect**. The all-run partition locates the reduction predominantly in the
radiation-containing steps; the ordinary-step changes are unresolved against
repeat variation. Keep both full-window metrics and this qualification.

## 6. Output identity and determinism at 400x400x100

The independent program reads all **32** history files in full and computes
**MD5 and SHA-256** in the same pass. All SHA-256s agree with the job's recorded
output mapping. Each group below contains all four H and all four G repeats.

| Configuration / history timestamp | Identical files | Recomputed MD5 |
|---|---:|---|
| combo / 12:00:00 | 8/8 | `3eec6a8a689c5e21ca6c813e62e62208` |
| combo / 12:10:00 | 8/8 | `4ad6bead2b2dc0e1f3b5146e2dfe6e54` |
| noah / 12:00:00 | 8/8 | `2520c2c05c6bb24ea09006941b83dcb4` |
| noah / 12:10:00 | 8/8 | `0a37c46899443c3ceee5b1b52eaeceba` |

Established: **H-vs-G bit-identity AND within-arm run-to-run determinism of
the stored history output**, at 400x400x100 over 600 one-second steps for
these two configurations. The files contain the initial and final records,
not every intermediate state. Identity is within configuration and timestamp;
combo and Noah files, and initial and final files, are not equal to each other.

This closes the output-agreement coverage gap for the longer integration and
larger 400x400x100 grid named in `r5/R5_RESULTS.md:91`, and supplies four-repeat
determinism evidence R5's single H/G run per fixture did not test. It does
**not** close the corresponding non-vacuous device-exercise requirement:
R7 deliberately ran with **NVCOMPILER_ACC_NOTIFY unset**, and all 16 rank-0
logs contain zero `launch CUDA kernel` lines. These logs cannot show that
the residency device path executed at 400x400x100. Identical output without
exercise proof is exactly the vacuous-pass shape R5 was designed to exclude.
Timing differences are indirect evidence of execution, not R5's launch-level
proof at 100x100x100. The complete R5-style larger-grid correctness claim
therefore remains qualified; a literal 400x400x400 case is untested.

## 7. Prepared trace confirmation — not submitted

`r7/trace_confirm_400.pbs` and `r7/trace_confirm_400.py` prepare H then G,
combo, four ranks/four V100 32GB GPUs, 400x400x100, **61 one-second steps**,
with **NVCOMPILER_ACC_NOTIFY=1**. Radiation runs at startup step 1 and the
first subsequent cadence step 61; choosing 61 crosses the 60-step interval
without relying solely on startup. The two histories are at 12:00:00 and
12:01:01. Only run duration, end time and history interval change.

Both arms reuse `RESULTS/combo_ideal/wrfinput_d01`, SHA-256
`65fbb51ab70111ea330b6509da586cb9226cad766de95dbaff0ca0b887a0f295`.
All three R5 binary hashes gate execution, including ideal's provenance pin;
there is no new ideal launch. The scripts pin the runtime assets, binder,
probe and source namelist; recheck executable/input hashes around launches;
refuse casper25 and mixed/fewer-than-four PBS nodefile entries; verify four
distinct rank GPU bindings; and require successful, sequential completion.
They create only fresh `r7/trace400.<job>.*` output with private TMPDIR after
the module loads. They do not write to timing results or query qstat.

The rank-0 parser collects the **set** of `function=` names only on
`launch CUDA kernel` lines. It writes both complete sets, G-minus-H and
H-minus-G to `confirmation.json`, prints both differences, and requires
exactly `radiation_driver`, `ozn_time_int`, `ozn_p_int_resident` in G only,
with no H-only functions. Empty traces, missing expected functions, extra
set differences or unequal H/G history hashes exit nonzero. Traces/logs
remain available on failure. The parser reproduces R5's two radiation-fixture
differences and empty null-control difference from its retained rank-0 logs.

`--dry-run` validates paths and hashes and constructs the short namelist in
memory, without PBS, GPU access, subprocesses or file creation. Its passing
exit does **not** supply exercise proof. This review did not submit the job.
A future successful run would establish short-run combo exercise with these
pins; it cannot retrospectively prove every 600-step timing run or Noah's
400-grid device path. Traced timings must not enter the R7 performance sample.

## 8. What R7 does NOT establish

- Launch-level ABC23 residency exercise at 400x400x100, or a non-vacuous
  R5-style correctness pass there; the confirmation is prepared only.
- Finite-field, physical-validity or spatially varying radiation checks at
  this geometry. Whole-file equality also permits identical invalid fields.
- Identity of unrecorded intermediate state, determinism on other jobs/nodes,
  longer than 600 steps, or a literal 400x400x400 integration.
- A null ABC23 effect from the step median; its cadence blindness is explicit.
- Noah-MP's own GPU benefit, additive ABC23-plus-Noah-MP percentages, a pooled
  combo/Noah effect, or exact replication of the earlier published percentage.
- Statistical significance, confidence intervals, or immunity to order/drift.
  Four repeats per arm are observed variation in one allocation. H always
  precedes G in the alternating sequence; this is not balanced crossover.
- R6 lifecycle/memory conclusions at this geometry, 1x2 decomposition, night,
  nesting, other physics, G1 re-execution, or the independent R8/G4 packet.

## 9. Evidence integrity and reproduction

`r7/derive_r7_metrics.py:37` parses the raw timing and completion logs;
`:63` independently reduces runs; `:111` defines the fixed partition threshold;
`:86` hashes full history files. It never imports `run_r7.py`. Summary values
are consulted only for agreement checks after raw-data reduction, never as
inputs to the reported timing statistics. `r7/derivation_review.log` retains
the first completed re-derivation; `r7/acceptance_review.log` retains the final
requested acceptance output and exit codes. The original importing self-test
remains a harness regression check, not the independent second implementation.

Reviewed SHA-256s, unchanged job evidence:

```text
RESULTS/summary.json       7fc1f1072b0864b861df5e421d4a5ab12e8f98d84a2e2dee5832949763e53bdb
RESULTS/environment.json   3eb33b0e46ee34ec15232b19fd503332b36a84ecb060fb25faec6c0d56e8fc13
rrtmg_r7.o5848761          1302a9f7488748dd15c4f7177a224c81db99f4a3e443c351faa3908f487a66e4
rrtmg_r7.o5848763          2ac0cba2c2e122458076fcb75ac4343e237dd8c3a2e21df86d6e118a9704c8bd
```

All supplied R7 timing figures, first-pair rounded partitions, completion
counts and four history MD5s reproduce. The published reduction also
reproduces at its stated precision. Final PBS Exit_status=0 and the earlier
12-second refusal lack retained final accounting; they are attributed to the
submitter, not silently promoted to independently verified metadata. The
reported 03:35:15 is independently reconstructible to the final snapshot.
The supplied stdout paths and literal `400^3` geometry need the corrections
above. The supplied step medians use a different window from the original
summary; both windows are preserved and labeled here.

Only files under `r7/` were created/edited. `r7/README.md` and
`r7/R7_PROTOCOL.md` now point to this completed record, correct the TMPDIR
ordering, and retain their original preparation text as historical context.
No job evidence, harness implementation, existing directory name, Git state,
other worker's files, or files outside `r7/` were changed; no model, compiler,
PBS submission or live scheduler query ran during this review.
