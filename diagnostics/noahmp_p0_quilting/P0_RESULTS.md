Cadence A (600 s history interval; 2 writes per 600 steps): q1 median blocking-write time is 3.599830 s/run versus q0 23.307390 s/run, a reduction of 19.707560 s/run (84.5550% reduction, denominator q0 median blocking-write seconds/run; larger than both write repeat spans); q1 write time is 0.4507% of full launch wall time and 0.7141% of 597 × the per-run median step time (medians of per-run fractions). Observed median full-launch wall reduction is 9.382559 s/run (1.1610% of q0 median full launch wall time; larger than both wall-time repeat spans); q2 median blocking-write time is 2.955020 s/run versus q0 23.307390 s/run, a reduction of 20.352370 s/run (87.3215% reduction, denominator q0 median blocking-write seconds/run; larger than both write repeat spans); q2 write time is 0.3727% of full launch wall time and 0.5922% of 597 × the per-run median step time (medians of per-run fractions). Observed median full-launch wall reduction is 10.153959 s/run (1.2564% of q0 median full launch wall time; unresolved (inside the larger paired wall-time repeat span)). Cadence B (60 s history interval; 11 writes per 600 steps): q1 median blocking-write time is 18.126110 s/run versus q0 125.576920 s/run, a reduction of 107.450810 s/run (85.5657% reduction, denominator q0 median blocking-write seconds/run; larger than both write repeat spans); q1 write time is 2.2008% of full launch wall time and 3.5953% of 597 × the per-run median step time (medians of per-run fractions). Observed median full-launch wall reduction is 91.339888 s/run (9.9496% of q0 median full launch wall time; larger than both wall-time repeat spans); q2 median blocking-write time is 15.612230 s/run versus q0 125.576920 s/run, a reduction of 109.964690 s/run (87.5676% reduction, denominator q0 median blocking-write seconds/run; larger than both write repeat spans); q2 write time is 1.9008% of full launch wall time and 3.1057% of 597 × the per-run median step time (medians of per-run fractions). Observed median full-launch wall reduction is 97.693652 s/run (10.6417% of q0 median full launch wall time; larger than both wall-time repeat spans). All 12 exact comparator checks passed across 78 paired history files, with whole-file byte identity and zero differing variables.


Job and pins


Job `5874880.casper-pbs`; hostname `casper29`; exec_vnode `(casper29:ncpus=8:ngpus=4:mem=188743680kb)`. Only this PBS job appears in all 742 checked snapshots; exclusive allocation verified. casper25 excluded.

Raw evidence and derived analysis are under `results/job.5874880.casper-pbs.Te7r5E/`. The measured order is r1, r2, r3; within each repeat A then B; within each cadence q0, q1, q2. All 18 launches used one allocation. The requested module versions, runtime environment, private TMPDIR, launch commands and scheduler snapshots are retained there.

```
arms/binaries/ideal.exe: OK c4d56a4a77b14f7c3c6b1919a6e2b636615622c5bd6e589210b6cad0b833ae41
arms/binaries/wrf.exe.G: OK 673cd431df64511db92e5065259c5949e00c3f1828f751e5062b6ee1ab0c8b17
wrfinput_d01: 32090122ba9b026c487bba9ebfcf956dbde15b4b2331265e0d88e78aab06394c
```

Final PBS state `F`, exit status `0`; see `results/submission_2_final_qstat.txt`. Both binaries were checked against their entries in the copied original `SHA256SUMS`. Literal `sha256sum -c results/binaries_selected.SHA256SUMS` output:

```text
arms/binaries/ideal.exe: OK
arms/binaries/wrf.exe.G: OK
```

All 18 run fixtures were rehashed and matched. Input hashes: `input_manifest.json`; per-run staging hashes: `staged_inputs.json` and `fixture_verified.json`. All 85 parameter assets match R7 pins. The copied binder and comparator are unchanged. The single-rank fixture uses nproc_x=nproc_y=1 because WRF requires their product to equal its rank count. All WRF launches use nproc_x=nproc_y=2 and time_step_sound=6. No rebuild was performed.

Submission 5874833.casper-pbs was cancelled while queued before any model ran, to replace the site logging qstat wrapper with /opt/pbs/bin/qstat. All measured runs belong to the single job listed above.

```diff
### q0_A
(identical)

### q1_A
--- q0_A.input
+++ q1_A.input
@@ -206,6 +206,6 @@
 /
 
 &namelist_quilt
- nio_tasks_per_group                 = 0,
+ nio_tasks_per_group                 = 1,
  nio_groups                          = 1,
 /

### q2_A
--- q0_A.input
+++ q2_A.input
@@ -206,6 +206,6 @@
 /
 
 &namelist_quilt
- nio_tasks_per_group                 = 0,
+ nio_tasks_per_group                 = 2,
  nio_groups                          = 1,
 /

### q0_B
--- q0_A.input
+++ q0_B.input
@@ -17,7 +17,7 @@
  end_second                          = 0,
  interval_seconds                    = 600,
  input_from_file                     = .false.,
- history_interval_s                  = 600,
+ history_interval_s                  = 60,
  frames_per_outfile                  = 1,
  restart                             = .false.,
  io_form_history                     = 2,

### q1_B
--- q0_A.input
+++ q1_B.input
@@ -17,7 +17,7 @@
  end_second                          = 0,
  interval_seconds                    = 600,
  input_from_file                     = .false.,
- history_interval_s                  = 600,
+ history_interval_s                  = 60,
  frames_per_outfile                  = 1,
  restart                             = .false.,
  io_form_history                     = 2,
@@ -206,6 +206,6 @@
 /
 
 &namelist_quilt
- nio_tasks_per_group                 = 0,
+ nio_tasks_per_group                 = 1,
  nio_groups                          = 1,
 /

### q2_B
--- q0_A.input
+++ q2_B.input
@@ -17,7 +17,7 @@
  end_second                          = 0,
  interval_seconds                    = 600,
  input_from_file                     = .false.,
- history_interval_s                  = 600,
+ history_interval_s                  = 60,
  frames_per_outfile                  = 1,
  restart                             = .false.,
  io_form_history                     = 2,
@@ -206,6 +206,6 @@
 /
 
 &namelist_quilt
- nio_tasks_per_group                 = 0,
+ nio_tasks_per_group                 = 2,
  nio_groups                          = 1,
 /
```

All 18 staged namelists match their cell templates byte-for-byte. The separate single-rank fixture namelist has only the following processor-layout changes:

```diff
--- q0_A.input
+++ ideal.input (fixture only, one MPI rank)
@@ -49,8 +49,8 @@
  parent_time_step_ratio              = 1,
  feedback                            = 0,
  smooth_option                       = 0,
- nproc_x                             = 2,
- nproc_y                             = 2,
+ nproc_x                             = 1,
+ nproc_y                             = 1,
  num_metgrid_levels                  = 100,
  num_metgrid_soil_levels             = 4,
  time_step_fract_num                 = 0,
```


Step timing (seconds; first 3 discarded, 597 scored)


| Cell | Run medians r1, r2, r3 | Median of medians | Floor–max of run medians | Repeat span | Step ratio to q0 at same cadence |
| --- | --- | --- | --- | --- | --- |
| q0_A | 0.847090, 0.839310, 0.849090 | 0.847090 | 0.839310–0.849090 | 0.009780 | 1.000000 |
| q1_A | 0.844130, 0.837540, 0.850290 | 0.844130 | 0.837540–0.850290 | 0.012750 | 0.996506 |
| q2_A | 0.844140, 0.835870, 0.854270 | 0.844140 | 0.835870–0.854270 | 0.018400 | 0.996517 |
| q0_B | 0.842660, 0.863350, 0.852350 | 0.852350 | 0.842660–0.863350 | 0.020690 | 1.000000 |
| q1_B | 0.837620, 0.848960, 0.859470 | 0.848960 | 0.837620–0.859470 | 0.021850 | 0.996023 |
| q2_B | 0.842040, 0.832970, 0.849870 | 0.842040 | 0.832970–0.849870 | 0.016900 | 0.987904 |


Write timing


Each list follows the history timestamps in order: A = 12:00:00, 12:10:00; B = every minute from 12:00:00 through 12:10:00, on 0001-01-01. Literal lines are retained in each `rsl.out.0000` and `run.json`. Fractions are per run; seconds/run are not a percentage.

| Run | Each write (s) | Count | Sum blocking writes (s/run) | Full launch wall (s) | Sum / full launch wall | 597 × run median (s) | Sum / (597 × run median) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| r1_A_q0 | 11.68686, 11.79073 | 2 | 23.477590 | 808.179315 | 2.9050% | 505.712730 | 4.6425% |
| r1_A_q1 | 1.83714, 1.76269 | 2 | 3.599830 | 798.796756 | 0.4507% | 503.945610 | 0.7143% |
| r1_A_q2 | 1.56340, 1.44432 | 2 | 3.007720 | 798.025356 | 0.3769% | 503.951580 | 0.5968% |
| r1_B_q0 | 11.58374, 11.56091, 11.38612, 11.39903, 11.37667, 11.45015, 11.33981, 11.31099, 11.40114, 11.39048, 11.35390 | 11 | 125.552940 | 911.978131 | 13.7671% | 503.068020 | 24.9574% |
| r1_B_q1 | 1.79411, 1.72469, 1.71434, 1.73445, 1.55155, 1.59151, 1.59171, 1.59744, 1.56051, 1.58702, 1.59324 | 11 | 18.040570 | 819.715529 | 2.2008% | 500.059140 | 3.6077% |
| r1_B_q2 | 1.61037, 1.40902, 1.51586, 1.51819, 1.34220, 1.36728, 1.37503, 1.36612, 1.36229, 1.37478, 1.37109 | 11 | 15.612230 | 820.335931 | 1.9032% | 502.697880 | 3.1057% |
| r2_A_q0 | 11.49896, 11.78543 | 2 | 23.284390 | 803.136688 | 2.8992% | 501.068070 | 4.6470% |
| r2_A_q1 | 1.79226, 1.72910 | 2 | 3.521360 | 795.425709 | 0.4427% | 500.011380 | 0.7043% |
| r2_A_q2 | 1.54519, 1.40983 | 2 | 2.955020 | 792.932035 | 0.3727% | 499.014390 | 0.5922% |
| r2_B_q0 | 11.60194, 11.76856, 11.52688, 11.44105, 11.54135, 11.51316, 11.46728, 11.46109, 11.44944, 11.42225, 11.48648 | 11 | 126.679480 | 925.487375 | 13.6879% | 515.419950 | 24.5779% |
| r2_B_q1 | 1.80496, 1.74136, 1.75538, 1.75330, 1.58467, 1.57194, 1.62440, 1.59852, 1.58420, 1.59645, 1.60681 | 11 | 18.221990 | 826.689695 | 2.2042% | 506.829120 | 3.5953% |
| r2_B_q2 | 1.54940, 1.43070, 1.51494, 1.50199, 1.33840, 1.33908, 1.39821, 1.36009, 1.34628, 1.37875, 1.35357 | 11 | 15.511410 | 816.506517 | 1.8997% | 497.283090 | 3.1192% |
| r3_A_q0 | 11.46033, 11.84706 | 2 | 23.307390 | 809.817968 | 2.8781% | 506.906730 | 4.5980% |
| r3_A_q1 | 1.78661, 1.83818 | 2 | 3.624790 | 803.090976 | 0.4514% | 507.623130 | 0.7141% |
| r3_A_q2 | 1.47661, 1.40324 | 2 | 2.879850 | 803.952267 | 0.3582% | 509.999190 | 0.5647% |
| r3_B_q0 | 11.59851, 11.70349, 11.40136, 11.39937, 11.50165, 11.21386, 11.42403, 11.33084, 11.32904, 11.35857, 11.31620 | 11 | 125.576920 | 918.029583 | 13.6790% | 508.852950 | 24.6784% |
| r3_B_q1 | 1.75847, 1.73877, 1.77700, 1.76324, 1.55912, 1.57782, 1.58427, 1.61352, 1.57984, 1.58787, 1.58619 | 11 | 18.126110 | 833.525261 | 2.1746% | 513.103590 | 3.5326% |
| r3_B_q2 | 1.56327, 1.44264, 1.50978, 1.49200, 1.35701, 1.39796, 1.40014, 1.38018, 1.36778, 1.39521, 1.39434 | 11 | 15.700310 | 825.979207 | 1.9008% | 507.372390 | 3.0944% |

Cell summaries below use the median of three write sums, the median of three full-launch wall times, and the median of three per-run fractions. The fraction columns are not ratios of the cell medians.

| Cell | Median write sum (s/run) | Median full launch wall (s/run) | Median sum / full launch wall | Median sum / (597 × run median) |
| --- | --- | --- | --- | --- |
| q0_A | 23.307390 | 808.179315 | 2.8992% | 4.6425% |
| q1_A | 3.599830 | 798.796756 | 0.4507% | 0.7141% |
| q2_A | 2.955020 | 798.025356 | 0.3727% | 0.5922% |
| q0_B | 125.576920 | 918.029583 | 13.6879% | 24.6784% |
| q1_B | 18.126110 | 826.689695 | 2.2008% | 3.5953% |
| q2_B | 15.612230 | 820.335931 | 1.9008% | 3.1057% |


Comparator exact output (unchanged compare_model.py; no tolerance)


`r1_A_q1` — PASS

```text
W7_COMPARE case=cadence_A pair=q0:q1 byte_identical=True differing_variables=0
```

`r1_A_q2` — PASS

```text
W7_COMPARE case=cadence_A pair=q0:q2 byte_identical=True differing_variables=0
```

`r1_B_q1` — PASS

```text
W7_COMPARE case=cadence_B pair=q0:q1 byte_identical=True differing_variables=0
```

`r1_B_q2` — PASS

```text
W7_COMPARE case=cadence_B pair=q0:q2 byte_identical=True differing_variables=0
```

`r2_A_q1` — PASS

```text
W7_COMPARE case=cadence_A pair=q0:q1 byte_identical=True differing_variables=0
```

`r2_A_q2` — PASS

```text
W7_COMPARE case=cadence_A pair=q0:q2 byte_identical=True differing_variables=0
```

`r2_B_q1` — PASS

```text
W7_COMPARE case=cadence_B pair=q0:q1 byte_identical=True differing_variables=0
```

`r2_B_q2` — PASS

```text
W7_COMPARE case=cadence_B pair=q0:q2 byte_identical=True differing_variables=0
```

`r3_A_q1` — PASS

```text
W7_COMPARE case=cadence_A pair=q0:q1 byte_identical=True differing_variables=0
```

`r3_A_q2` — PASS

```text
W7_COMPARE case=cadence_A pair=q0:q2 byte_identical=True differing_variables=0
```

`r3_B_q1` — PASS

```text
W7_COMPARE case=cadence_B pair=q0:q1 byte_identical=True differing_variables=0
```

`r3_B_q2` — PASS

```text
W7_COMPARE case=cadence_B pair=q0:q2 byte_identical=True differing_variables=0
```


GPU 0 memory and compute ranks


GPU 0 below means physical index 0 reported by nvidia-smi. PBS supplies UUIDs in a different order: binder slot 0 maps to physical GPU 1, and binder slot 1 to physical GPU 0. Therefore q1 I/O rank 4 uses physical GPU 1; q2 additionally places I/O rank 5 on physical GPU 0. The unchanged binder follows the supplied UUID order correctly.

| MPI rank | Role | Binder slot | nvidia-smi physical index | GPU UUID |
| --- | --- | --- | --- | --- |
| 0 | compute | 0 | 1 | GPU-e8ffc769-b503-592c-6acd-e278aed22434 |
| 1 | compute | 1 | 0 | GPU-578c32f3-2e13-5207-896d-ebbdd8bbb3cb |
| 2 | compute | 2 | 2 | GPU-3b6f1579-5e12-53c5-4711-b8ffe446b065 |
| 3 | compute | 3 | 3 | GPU-5f4460fc-ee6b-3ee4-cac1-6ef532c21933 |
| 4 | I/O | 0 | 1 | GPU-e8ffc769-b503-592c-6acd-e278aed22434 |
| 5 | I/O | 1 | 0 | GPU-578c32f3-2e13-5207-896d-ebbdd8bbb3cb |

| Run | GPU 0 baseline MiB | GPU 0 during median MiB | During min–max MiB | Compute ranks with CUDA context | Compute GPUs with sampled activity | I/O context samples |
| --- | --- | --- | --- | --- | --- | --- |
| r1_A_q0 | 5.0 | 11801.0 | [1355.0, 12537.0] | [0, 1, 2, 3] | 4 | 0 |
| r1_A_q1 | 5.0 | 11963.0 | [4985.0, 12683.0] | [0, 1, 2, 3] | 4 | 38 |
| r1_A_q2 | 5.0 | 12455.0 | [6017.0, 13211.0] | [0, 1, 2, 3] | 4 | 74 |
| r1_B_q0 | 5.0 | 11799.0 | [1355.0, 12535.0] | [0, 1, 2, 3] | 4 | 0 |
| r1_B_q1 | 5.0 | 11999.0 | [4985.0, 12697.0] | [0, 1, 2, 3] | 4 | 39 |
| r1_B_q2 | 5.0 | 12475.0 | [6017.0, 13999.0] | [0, 1, 2, 3] | 4 | 78 |
| r2_A_q0 | 5.0 | 11801.0 | [1355.0, 12537.0] | [0, 1, 2, 3] | 4 | 0 |
| r2_A_q1 | 5.0 | 11955.0 | [4985.0, 12669.0] | [0, 1, 2, 3] | 4 | 38 |
| r2_A_q2 | 5.0 | 12453.0 | [6017.0, 13175.0] | [0, 1, 2, 3] | 4 | 76 |
| r2_B_q0 | 5.0 | 11799.0 | [1355.0, 12505.0] | [0, 1, 2, 3] | 4 | 0 |
| r2_B_q1 | 5.0 | 11947.0 | [4985.0, 12697.0] | [0, 1, 2, 3] | 4 | 34 |
| r2_B_q2 | 5.0 | 12467.0 | [6285.0, 13999.0] | [0, 1, 2, 3] | 4 | 70 |
| r3_A_q0 | 5.0 | 11801.0 | [1357.0, 12537.0] | [0, 1, 2, 3] | 4 | 0 |
| r3_A_q1 | 5.0 | 11959.0 | [4985.0, 12697.0] | [0, 1, 2, 3] | 4 | 39 |
| r3_A_q2 | 5.0 | 12455.0 | [5.0, 13193.0] | [0, 1, 2, 3] | 4 | 76 |
| r3_B_q0 | 5.0 | 11799.0 | [1355.0, 12503.0] | [0, 1, 2, 3] | 4 | 0 |
| r3_B_q1 | 5.0 | 11947.0 | [4985.0, 12623.0] | [0, 1, 2, 3] | 4 | 40 |
| r3_B_q2 | 5.0 | 12469.0 | [6017.0, 13999.0] | [0, 1, 2, 3] | 4 | 80 |

CUDA contexts belonging to I/O rank PIDs were observed. The table reports NVML memory attributed to each I/O rank, separately from total GPU memory. Exact PID/rank/UUID/memory samples are in `analysis.json` and per-run `gpu_*.processes.csv`.

| Run | I/O rank | nvidia-smi physical index | GPU UUID | Samples | Attributed median MiB | Attributed min–max MiB |
| --- | --- | --- | --- | --- | --- | --- |
| r1_A_q1 | 4 | 1 | GPU-e8ffc769-b503-592c-6acd-e278aed22434 | 38 | 402.000000 | 402.0–402.0 |
| r1_A_q2 | 4 | 1 | GPU-e8ffc769-b503-592c-6acd-e278aed22434 | 37 | 402.000000 | 402.0–402.0 |
| r1_A_q2 | 5 | 0 | GPU-578c32f3-2e13-5207-896d-ebbdd8bbb3cb | 37 | 402.000000 | 402.0–402.0 |
| r1_B_q1 | 4 | 1 | GPU-e8ffc769-b503-592c-6acd-e278aed22434 | 39 | 402.000000 | 402.0–402.0 |
| r1_B_q2 | 4 | 1 | GPU-e8ffc769-b503-592c-6acd-e278aed22434 | 39 | 402.000000 | 402.0–402.0 |
| r1_B_q2 | 5 | 0 | GPU-578c32f3-2e13-5207-896d-ebbdd8bbb3cb | 39 | 402.000000 | 402.0–402.0 |
| r2_A_q1 | 4 | 1 | GPU-e8ffc769-b503-592c-6acd-e278aed22434 | 38 | 402.000000 | 402.0–402.0 |
| r2_A_q2 | 4 | 1 | GPU-e8ffc769-b503-592c-6acd-e278aed22434 | 38 | 402.000000 | 402.0–402.0 |
| r2_A_q2 | 5 | 0 | GPU-578c32f3-2e13-5207-896d-ebbdd8bbb3cb | 38 | 402.000000 | 402.0–402.0 |
| r2_B_q1 | 4 | 1 | GPU-e8ffc769-b503-592c-6acd-e278aed22434 | 34 | 402.000000 | 402.0–402.0 |
| r2_B_q2 | 4 | 1 | GPU-e8ffc769-b503-592c-6acd-e278aed22434 | 35 | 402.000000 | 402.0–402.0 |
| r2_B_q2 | 5 | 0 | GPU-578c32f3-2e13-5207-896d-ebbdd8bbb3cb | 35 | 402.000000 | 402.0–402.0 |
| r3_A_q1 | 4 | 1 | GPU-e8ffc769-b503-592c-6acd-e278aed22434 | 39 | 402.000000 | 402.0–402.0 |
| r3_A_q2 | 4 | 1 | GPU-e8ffc769-b503-592c-6acd-e278aed22434 | 38 | 402.000000 | 402.0–402.0 |
| r3_A_q2 | 5 | 0 | GPU-578c32f3-2e13-5207-896d-ebbdd8bbb3cb | 38 | 402.000000 | 402.0–402.0 |
| r3_B_q1 | 4 | 1 | GPU-e8ffc769-b503-592c-6acd-e278aed22434 | 40 | 402.000000 | 402.0–402.0 |
| r3_B_q2 | 4 | 1 | GPU-e8ffc769-b503-592c-6acd-e278aed22434 | 40 | 402.000000 | 402.0–402.0 |
| r3_B_q2 | 5 | 0 | GPU-578c32f3-2e13-5207-896d-ebbdd8bbb3cb | 40 | 402.000000 | 402.0–402.0 |

Cadence A, q0: GPU 0 per-run during-launch memory medians [11801.0, 11801.0, 11801.0] MiB; median of these medians 11801.0 MiB.

Cadence A, q2: GPU 0 per-run during-launch memory medians [12455.0, 12453.0, 12455.0] MiB; median of these medians 12455.0 MiB.

Cadence B, q0: GPU 0 per-run during-launch memory medians [11799.0, 11799.0, 11799.0] MiB; median of these medians 11799.0 MiB.

Cadence B, q2: GPU 0 per-run during-launch memory medians [12475.0, 12467.0, 12469.0] MiB; median of these medians 12469.0 MiB.


Honest limits


Repeat spans are the max-minus-min of three per-run statistics. For each paired comparison the larger of its two cell spans is used as the resolution threshold; this is a descriptive repeat-span rule, not a statistical confidence interval.

Cadence A, q1/q0 step ratio 0.996506; median difference -0.002960 s; q0 span 0.009780 s, q1 span 0.012750 s: unresolved (inside repeat span).

Cadence A, q1 minus q0 blocking write seconds/run: -19.707560; q0 repeat span 0.193200 s, q1 repeat span 0.103430 s: difference exceeds repeat span.

Cadence A, q1 minus q0 full launch wall seconds/run: -9.382559; q0 repeat span 6.681280 s, q1 repeat span 7.665267 s: difference exceeds repeat span.

Cadence A, q2/q0 step ratio 0.996517; median difference -0.002950 s; q0 span 0.009780 s, q2 span 0.018400 s: unresolved (inside repeat span).

Cadence A, q2 minus q0 blocking write seconds/run: -20.352370; q0 repeat span 0.193200 s, q2 repeat span 0.127870 s: difference exceeds repeat span.

Cadence A, q2 minus q0 full launch wall seconds/run: -10.153959; q0 repeat span 6.681280 s, q2 repeat span 11.020233 s: unresolved (inside repeat span).

Cadence B, q1/q0 step ratio 0.996023; median difference -0.003390 s; q0 span 0.020690 s, q1 span 0.021850 s: unresolved (inside repeat span).

Cadence B, q1 minus q0 blocking write seconds/run: -107.450810; q0 repeat span 1.126540 s, q1 repeat span 0.181420 s: difference exceeds repeat span.

Cadence B, q1 minus q0 full launch wall seconds/run: -91.339888; q0 repeat span 13.509244 s, q1 repeat span 13.809733 s: difference exceeds repeat span.

Cadence B, q2/q0 step ratio 0.987904; median difference -0.010310 s; q0 span 0.020690 s, q2 span 0.016900 s: unresolved (inside repeat span).

Cadence B, q2 minus q0 blocking write seconds/run: -109.964690; q0 repeat span 1.126540 s, q2 repeat span 0.188900 s: difference exceeds repeat span.

Cadence B, q2 minus q0 full launch wall seconds/run: -97.693652; q0 repeat span 13.509244 s, q2 repeat span 9.472690 s: difference exceeds repeat span.

The write-line sum measures time reported on rank 0, including asynchronous handoff when quilting is enabled; it does not by itself measure background I/O service time. Full launch wall time includes final shutdown and draining. Fractions using 597 × median step time are normalized proxies, not fractions of actual summed step durations. Memory samples alone do not assign a causal timing effect to a context. All cadence claims apply to the stated writes per 600-step run.
