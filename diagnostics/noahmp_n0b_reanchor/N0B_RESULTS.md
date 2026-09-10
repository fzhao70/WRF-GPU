> **SUPERSEDED IN PART, 2026-09-10.** The three jobs this record calls pending all ran and
> returned exit 0. Adding them: **casper31 19.6578**, **casper36 19.7320**, and **casper24
> 21.2575** us/column-step. casper24 is **excluded** — its `pbsnodes` snapshots show a
> co-tenant (job `5889121.casper-pbs`) and its 6.9% internal spread against 0.5-1.2% on the
> exclusive nodes is that contention, not a node property. The **three exclusive nodes agree
> to 0.43%** (span 0.0855 us), median **19.6578 us/column-step**: casper25 node effect
> **3.139x**, corrected gap **0.903x** against the recorded 21.761 us d2 anchor and **1.089x**
> against the re-measured 18.05 us one, column-loop share **0.65733** (range 0.64979-0.66062).
> Every figure is within 0.1% of the casper29-only result below, so nothing in the analysis
> changes; the single-node limitation this record flags is closed. Aggregated in
> `PHASE10_TRACK_N_RESULTS.md` section 1.0.

**INCOMPLETE AS WRITTEN (see the note above): second-node measurement was pending; six submissions have been made.** The re-measured median across 3 successful runs on 1 distinct non-casper25 nodes is **19.646 us/column-step**, 0.3184× the recorded **61.71 us** (node effect, 61.71/new: 3.1410×). Per node: casper29: 19.646 us, 0.3184× recorded cost, node effect 3.1410×, corrected gap 0.9028×. Against the user-supplied standalone arm-d2 anchor of 21.761 us/column-step (job 5818403, casper36), the corrected aggregate unexplained gap is **0.9028×**, replacing 2.84× for the measured node(s).

The headline uses the **median column of `driver_columns_max_s`**, divided by 39,800 and multiplied by 1e6. Each run excludes the first three of 120 steps; node and aggregate values are medians of run medians. Column-loop share is the ratio of `driver_columns_max_s` and `wrf_main_max_s` run medians.

| Job ID | Hostname | exec_vnode | Run | wrf_main_max_s | driver_columns_max_s | us/col-step | Column-loop share |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 5871594.casper-pbs | casper29 | `(casper29:ncpus=16:ngpus=4:mem=209715200kb)` | [run_1](results/5871594.casper-pbs/run_1/parsed/summary.tsv) | 1.1891900 | 0.7819300 | 19.6465 | 0.657532 |
| 5871594.casper-pbs | casper29 | `(casper29:ncpus=16:ngpus=4:mem=209715200kb)` | [run_2](results/5871594.casper-pbs/run_2/parsed/summary.tsv) | 1.1946400 | 0.7839089 | 19.6962 | 0.656188 |
| 5871594.casper-pbs | casper29 | `(casper29:ncpus=16:ngpus=4:mem=209715200kb)` | [run_3](results/5871594.casper-pbs/run_3/parsed/summary.tsv) | 1.1850000 | 0.7801869 | 19.6027 | 0.658386 |

Comparison to [the archived single-run casper25 summary](results/reference/summary.tsv). Every value is the median field; new values are medians across the runs on each node. Ratios below are **new/original**. The original headline 2.456105 s was a median of four detailed-run medians, while the single archived run has `driver_columns_max_s` = 2.4537008 s. Neither `driver_columns_min_s` nor `driver_columns_median_s` supplies the headline denominator.

| Metric | Original casper25 | casper29 | casper29/original |
| --- | --- | --- | --- |
| `wrf_main_max_s` | 2.93207 | 1.18919 | 0.405580 |
| `driver_columns_min_s` | 2.4375661 | 0.775657 | 0.318210 |
| `driver_columns_median_s` | 2.4465611 | 0.7781471 | 0.318057 |
| `driver_columns_max_s` | 2.4537008 | 0.78193 | 0.318674 |
| `wrapper_driver_max_s` | 2.4544611 | 0.782515 | 0.318813 |
| `wrapper_input_map_max_s` | 0.170537 | 0.1547098 | 0.907192 |
| `wrapper_output_map_max_s` | 0.0370888 | 0.032717 | 0.882126 |
| `surface_driver_call_max_s` | 2.6616859 | 0.9695859 | 0.364275 |
| `noahmp_call_share` | 0.9083792261 | 0.815732193 | 0.898008 |
| `driver_land_sum` | 159201 | 159201 | 1.000000 |
| `column2_input_median_s` | 9.999999989e-06 | 6.899999995e-06 | 0.690000 |
| `column2_core_median_s` | 6.900000002e-05 | 2.41e-05 | 0.349275 |
| `column2_output_median_s` | 1.000000001e-06 | 9.499999969e-07 | 0.950000 |

The column2 split (microseconds; medians of run medians) is:

| Node | Input gather | Physics core | Output |
| --- | --- | --- | --- |
| casper29 | 6.9000 | 24.1000 | 0.9500 |

**Decomposition:** every one of all 120 steps in every successful run has `driver_land_sum = 159201`, `driver_water_sum = 0`, and `driver_seaice_sum = 0`. All successful runs pass strict four-rank/detail coverage, WRF completion, fatal-signature absence, output presence, and unchanged input checks. Independent parser outputs match job parser outputs byte for byte; see [verification](results/partial_independent_verification.txt).

**Executable:** the `wrf.exe` actually run in every successful run has MD5 **`5a3cead30aa5917d81dacab8b6b595e3`**. All 11 copied input/executable files match [the input manifest](inputs.md5) before and after each run.

## Honest limits

Within-node repeat spread is the min–max range of run-level us/column-step; percentage spread is (max−min)/median:

| Node | Runs | Median us | Minimum us | Maximum us | Spread % |
| --- | --- | --- | --- | --- | --- |
| casper29 | 3 | 19.6465 | 19.6027 | 19.6962 | 0.476 |

Between-node spread cannot be measured from one node. Across individual successful runs the corrected gap spans 0.9008–0.9051× and the node effect spans 3.1331–3.1480×.

Every measured run is below the recorded 61.71 us and its corrected gap is below 2.84×; those conclusions survive the observed repeat spread on this node.

Only one node was sampled successfully. A single node cannot separate “casper25 was degraded” from “this node is also unusual”.

These measurements compare current runs on the sampled nodes to the archived casper25 result; casper25 was excluded and was not re-measured. Node allocation and co-tenancy snapshots are retained in each job directory. The column2 split is a sampled-column statistic and is not the all-column loop average.

Job accounting (all job IDs include the `casper-pbs` suffix):

| Job ID | Hostname | exec_vnode | Status |
| --- | --- | --- | --- |
| 5871594.casper-pbs | casper29 | `(casper29:ncpus=16:ngpus=4:mem=209715200kb)` | PASS |
| 5871595.casper-pbs | casper25 | `(casper25:ncpus=16:ngpus=4:mem=209715200kb)` | ABORTED_CASPER25 (no WRF launch) |
| 5871596.casper-pbs | casper25 | `(casper25:ncpus=16:ngpus=4:mem=209715200kb)` | ABORTED_CASPER25 (no WRF launch) |
| 5871615.casper-pbs | not allocated | `not allocated` | PENDING (no measurement) |
| 5871616.casper-pbs | not allocated | `not allocated` | PENDING (no measurement) |
| 5871679.casper-pbs | not allocated | `not allocated` | PENDING (no measurement) |

The first three submissions used the requested resource selection. The two casper25 replacements retained those resources and initially selected `host=casper36` to obtain a distinct node. While queued, job 5871616 was changed to `host=casper31` so the replacements could wait for different nodes; no additional submission was used. The sixth and final submission, 5871679, selected `host=casper24`. Polls use `/opt/pbs/bin/qstat -u $USER` every 60 seconds because the site `qstat` wrapper attempts to write a usage log outside the authorized folder. All outputs, inputs, temporary directories, abort markers, and scheduler logs are retained; no files were deleted, renamed, or moved.

**Outstanding:** jobs 5871615 (requested casper36), 5871616 (requested casper31), and 5871679 (requested casper24) are queued and have no actual execution hostname, exec_vnode, or timing measurements yet. PBS reports `Not Running: Insufficient amount of resource: Qlist`. Start estimates for 5871615 and 5871616 currently fall on September 10, 2026; these are scheduler estimates, not guaranteed starts. The monitor continues, with no further submissions allowed. `finalize_when_ready.py` is running and is configured to independently verify the remaining results and replace this incomplete report after the monitored jobs finish.
