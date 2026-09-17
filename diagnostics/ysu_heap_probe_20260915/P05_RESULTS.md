# YSU P0.5 gate results

**Gate verdict: PROCEED TO P1a.**

User gate met by E2.

All timing trials ran in PBS jobs `5947160.casper-pbs` and `5947562.casper-pbs` on `casper08`, the same four V100-SXM2-32GB GPUs, four compute ranks and one quilt rank. Rank-0 kernel traces used `GPU-6783ace8-3af4-aaca-406e-cacd70eae7e6` (0000:1B:00.0).
The device heap was 1 GiB. Every trial advanced 24 steps at 40 seconds; steps 1–8 were discarded and steps 9–24 measured.
Cells below give the median of trial means, the minimum/maximum trial means in brackets, and trial count. Kernel times are **profiled, rank 0 only**. E2 whole-step times are **unprofiled**. Each kernel trial contributes 16 measured launches.
Whole-step times are WRF rank-0 `Timing for main` durations, including its MPI effects; other ranks do not emit this step timer in these logs.
Full executable hashes are in the provenance table below; every raw timing row also carries node, actual rank UUIDs, hash, profiling status and trial identity.

## E1: column-count scaling

| Columns (variant) | YSU kernel s/launch [trial spread]; trials | Fitted slope | Shape |
|---|---:|---:|---|
| 3,875 (quarter) | 3.637824 [3.636958, 3.638691]; n=2 | 0.00120715591 s/column | near-linear |
| 7,750 (half) | 7.492171 [7.479632, 7.504709]; n=2 | 0.00120715591 s/column | near-linear |
| 15,625 (baseline) | 17.654083 [17.606242, 17.719982]; n=4 | 0.00120715591 s/column | near-linear |

OLS fit: `T = -1.37031 + 0.00120715591 C` seconds, R²=0.996389. Log-log exponent α=1.133036; α=1 means proportional scaling.
The fitted intercept is empirical over these three sizes; it is not a physical launch-overhead estimate or an extrapolation to zero columns.
The two balanced repetition exponents are 1.132368, 1.134071. The preregistered near-linear interval is 0.85–1.15. The measured shape is mildly superlinear.
The partial tiles use 31 and 62 complete rows of 125 columns (24.8% and 49.6% of the tile). They are **timing-only invalid forecasts**, with no numerical comparisons. Only the horizontal loop bound changed; linked GPU instructions are identical to the full-tile control.
Baseline traces t1/t2 bracket the first partial-tile repetition; t3/t4 bracket the reversed second repetition. The full-tile table uses all four.

## E2: fixed-size local scratch

| Variant | YSU kernel s/launch [trial spread]; trials | Whole-step s [trial spread]; trials | Registers/thread | Stack B | Reachable device malloc / free sites |
|---|---:|---:|---:|---:|---:|
| baseline | 17.698846 [17.677711, 17.719982]; n=2 | 19.749326 [19.729789, 19.768864]; n=2 | 255 | 1,808 | 62 / 62 |
| fixed | 0.019954 [0.019821, 0.020086]; n=2 | 2.086964 [2.073759, 2.100169]; n=2 | 254 | 8,656 | 0 / 0 |

E2 reduces the matched kernel center by 99.8873% and unprofiled whole-step center by 89.4327%.
Gate interpretation: E1 is near-linear; E2 is a substantial reduction. The operational substantial-reduction threshold was 20%, set before timing. E2 is the decisive allocation-removal diagnostic, with the code-generation qualifications below.
E2 uses the two nearby baseline traces t2 and t3, which bracket the reversed candidate sequence. Unprofiled E2 uses baseline/fixed and fixed/baseline ordering.
The allocation proof comes from the **final linked executable**: extracted cubin, SASS, relocation-resolved reachable calls, and resource records. Fixed has no allocation/packing targets, unresolved calls, or indirect branches. Its solvers and PBL-height logic are inlined into the inspected column code. The baseline has 62 reachable malloc and 62 free sites; the separately emitted unused scalar solver is not counted as reachable.
E2 changed only local declaration bounds (60 declared column arrays, including three unused arrays, plus scalar-solver `aul`). Interfaces and physics statements are unchanged. **This diagnostic hardcodes N=59/Nm=60 and is not a product.**

| Build | Static LDL sites in reachable SASS | Static STL sites in reachable SASS | CUPTI localMemoryTotal, B | Dynamic local-memory traffic |
|---|---:|---:|---:|---|
| baseline | 395 | 349 | 479723520 | Unmeasured: ERR_NVGPUCTRPERM |
| fixed | 1122 | 1118 | 1601699840 | Unmeasured: ERR_NVGPUCTRPERM |

Static instruction sites and CUPTI memory reservation metadata are not executed memory transactions. CUPTI reports localMemoryPerThread=0 here; that does not mean no local access. The fixed probe changes stack/local-memory behavior and compiler optimization as well as allocation. Its timing is their **net effect**, not a pure measurement of allocator seconds.

## E3: register-pressure diagnostic

| Requested maxregcount | Actual registers/thread | YSU kernel s/launch [trial spread]; trials | Blocks launched | Warps launched |
|---|---:|---:|---:|---:|
| default (255) | 255 | 17.681430 [17.609872, 17.719982]; n=4 | 123 | 492 |
| 192 | 192 | 17.595618 [17.592892, 17.735252]; n=3 | 123 | 492 |
| 128 | 128 | 17.639948 [17.615626, 17.659439]; n=3 | 123 | 492 |

The first two register-cap repetitions were comparable to baseline run variability, so section 5.4 triggered a third matched repetition. E3 pools three trials per cap and four nearby baselines: main t2/t3 plus supplemental before/after. The supplemental job verifies the same physical GPU assignment. E1 and E2 do not pool these extra baselines.
These are Nsight Systems **launch counts**, not achieved resident blocks/warps. Hardware-counter permissions prevent measuring achieved occupancy. Register-cap builds retain the original allocation sites and are separate from E2 and unprofiled headline timing.
reg192: median change from pooled baseline -0.4853%; trial ranges overlap baseline: True.
reg128: median change from pooled baseline -0.2346%; trial ranges overlap baseline: True.
The sweep found no large kernel-time reduction. These three repetitions do not resolve the subpercent cap effects; E3 has no direct discriminating power for achieved occupancy with these counters blocked.

## First-use, step phases, and host costs

| Variant / measurement | First step s | Radiation step s (steps 9, 17) | Ordinary step s | Startup/shutdown/I/O wall remainder s |
|---|---:|---:|---:|---:|
| baseline, unprofiled | 27.311650 [27.216390, 27.406910]; n=2 | 24.243370 [24.176020, 24.310720]; n=2 | 19.107320 [19.094613, 19.120027]; n=2 | 10.980397 [10.808441, 11.152353]; n=2 |
| fixed, unprofiled | 9.490455 [9.427760, 9.553150]; n=2 | 6.741970 [6.651385, 6.832555]; n=2 | 1.421963 [1.419812, 1.424114]; n=2 | 10.643417 [10.534251, 10.752584]; n=2 |

The wall remainder subtracts reported model-step times from process wall time; it is not a clean initialization-only measurement.

| Variant / measurement | First YSU launch s | Mean host launch API s | Mean synchronization API overlapping YSU completion s |
|---|---:|---:|---:|
| baseline, profiled rank 0 | 17.536473 [17.416452, 17.890323]; n=4 | 0.000033 [0.000030, 0.000035]; n=4 | 17.654416 [17.606252, 17.720568]; n=4 |
| fixed, profiled rank 0 | 0.030610 [0.030108, 0.031111]; n=2 | 0.000029 [0.000027, 0.000031]; n=2 | 0.019950 [0.019814, 0.020086]; n=2 |

Synchronization includes kernel execution; these columns must not be added as independent costs. The host-cost baseline uses all four main traces. Per-trial memcpy/memset counts, bytes and aggregate durations for the kernel-9-to-kernel-24 window are retained in `analysis.json` and each `result.json`. They cover all traced activity in that window and are not YSU-only transfer attribution.

## Provenance and numerical checks

| Compute rank | GPU UUID on casper08 | PCI bus |
|---|---|---|
| 0 | `GPU-6783ace8-3af4-aaca-406e-cacd70eae7e6` | `0000:1B:00.0` |
| 1 | `GPU-a2874c56-e23b-a249-6222-2c7205360aac` | `0000:3E:00.0` |
| 2 | `GPU-83a80b5c-fa0c-f77c-1589-68aace52b5de` | `0000:1A:00.0` |
| 3 | `GPU-7b85bb28-2998-ab2b-fec6-e8c2c06971a7` | `0000:3D:00.0` |

All accepted timing trials use this same rank-to-device assignment. The quilt rank retains rank 0 GPU visibility but does not execute YSU.

| Variant | SHA-256 of executed binary |
|---|---|
| baseline | `954c2877092b30c2893481f7af08ea8043519fb0a47cddfda257c8c4bf1707ea` |
| reconstructed_v2 | `60a0161bf9ec99d59a1b30b39f802328e2abbaeabb7b5005e99d9ab8ff060d35` |
| quarter | `f02ea9bb220f3cef148329cfde3b526a40f5d3609e8c00ea0d4eaa4c45a98813` |
| half | `e7f6e5d3197e976f2a4390c1bef51c2bc3f760c00d9e83152092a5e16010ce10` |
| fixed | `58eacc5454d35e05edaea715a47889f9eff59cbafb18dcca7113932879bb9487` |
| reg192 | `88335864531f39c1ccfb785de450f0713442548b403d603275c8a3df6de42bd8` |
| reg128 | `ef5ea629ab1c22f4465e21ec81515fa073dd0a36635b0901fbfe57dfc5de0ad7` |

The source case build had acquired seven unrelated BC/SST/dynamics edits. Their original sources were recovered and matched to the original manifest, then dependent objects reconstructed with original flags. All 665 linked device instruction sections match the frozen executable exactly. Each experiment changes only its intended YSU archive member(s).

| Full-tile trial | Fields compared | Exact stored-precision match | All numeric values finite |
|---|---:|---|---|
| 02_reconstructed_v2_plain_control | 301 | True | True |
| 03_fixed_plain_p1 | 301 | False | True |
| 04_baseline_trace_t1 | 301 | True | True |
| 07_baseline_trace_t2 | 301 | True | True |
| 08_fixed_trace_t1 | 301 | False | True |
| 09_reg192_trace_t1 | 301 | True | True |
| 10_reg128_trace_t1 | 301 | True | True |
| 11_reg128_trace_t2 | 301 | True | True |
| 12_reg192_trace_t2 | 301 | True | True |
| 13_fixed_trace_t2 | 301 | False | True |
| 14_baseline_trace_t3 | 301 | True | True |
| 17_baseline_trace_t4 | 301 | True | True |
| 18_fixed_plain_p2 | 301 | False | True |
| 19_baseline_plain_p2 | 301 | True | True |

The fixed probe differs from frozen baseline in **57 of 301 fields** after 24 steps. Initial records match. It is not bitwise-equivalent or validated for production. All four fixed runs (two profiled, two unprofiled) match each other exactly in all 301 fields; each later run retains `fixed_repeat_comparison.json` against `03_fixed_plain_p1`.

| Selected field | Maximum absolute difference, fixed versus baseline | RMS across both stored records |
|---|---:|---:|
| PBLH | 22.3387756 | 0.0684494989 |
| T | 0.016998291 | 6.42082734e-05 |
| U | 0.00659275055 | 0.000158327274 |
| V | 0.0048584938 | 0.000158312356 |
| Q2 | 5.51622361e-06 | 7.94000394e-08 |
| QVAPOR | 5.32518607e-06 | 6.17626825e-09 |

An additional baseline/fixed/fixed one-step check ran on `casper28` in PBS job `5947196.casper-pbs`. It is **excluded from all timing**. Initial records match, all fields are finite, and both fixed runs match each other exactly. Nine fields differ from baseline after one step: U, V, W, PH, T, THM, MU, P, QVAPOR. PBLH matches at this step. Maximum T difference is 6.10351562e-05 K; U/V maxima are 1.09672546e-05/1.06990337e-05 m/s. The first differing floating-point operation remains unlocalized; these checks do not establish production numerical equivalence.
Comparisons cover every history variable, including `Times`, at stored precision, both initial and final records. Metadata attributes are excluded. Per-field dimensions, finite checks, mismatch counts, errors and first differing indices are retained in each `comparison.json`. YSU tendencies absent from history were not separately checked.

## Unmeasured quantities and limits

- A new one-kernel Nsight Compute check returned `ERR_NVGPUCTRPERM`; no dynamic local-memory traffic, achieved resident blocks/warps, eligible-warps, or stall-counter attribution was obtained.
- Kernel traces cover rank 0. They do not measure the slowest compute rank’s individual YSU duration. Whole-step timing retains MPI effects.
- E3 cannot directly discriminate achieved occupancy because the counters are blocked and the launched column count is unchanged. Its timing still tests the net effect of register caps and spilling.
- Partial-tile physics diverges by design, so E1 is an indirect scaling diagnostic. E2 is preferred if the experiments disagree.
- E2 is a case-specific probe with changed stack/local access. No production arena, broader-configuration validation, or P1 implementation has been performed.

## Workspace-boundary incident

Module loading reset the parent `TMPDIR` after the PBS scripts initially set a private directory. Supplemental job `5947414.casper-pbs` consequently wrote `/glade/derecho/scratch/fzhao/assignment_check.json` outside the permitted folder. **This violated the work-only-inside instruction.** The file was left untouched, preserving the instruction against deleting or moving existing files; a copy and incident record are retained under `p05/provenance`.
The affected supplemental job was stopped after six partial model steps; none of its timings enter these results. WRF and Nsight collection used explicit private per-trial environments. Parent-side compiler/profiler utilities in earlier jobs may have used the reset global temporary directory; their exact transient writes were not audited. This report does not claim full workspace-boundary compliance.
The successful E3 retry restores and validates all private temporary/cache paths after module loading. Trace export and numerical comparisons now receive the same explicit private environment as the model. The scientific timing protocol, executable hashes, GPU assignment, and final-linked allocation evidence are unchanged.

## PBS jobs and absolute log paths

| Job | Disposition | Retained log |
|---|---|---|
| 5947156.casper-pbs | Initial recipe-parser failure before compilation | `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_heap_probe_20260915/p05/jobs/5947156.casper-pbs/job.log` |
| 5947157.casper-pbs | Corrected build; JOB END status=0 | `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_heap_probe_20260915/p05/jobs/5947157.casper-pbs/job.log` |
| 5947160.casper-pbs | Timing campaign; JOB END status=0 | `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_heap_probe_20260915/p05/jobs/5947160.casper-pbs/job.log` |
| 5947414.casper-pbs | Stopped for TMPDIR boundary error; partial timings excluded; three empty qstat polls | `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_heap_probe_20260915/p05/jobs/5947414.casper-pbs/job.log` |
| 5947562.casper-pbs | Corrected third E3 repetition; JOB END status=0 | `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_heap_probe_20260915/p05/jobs/5947562.casper-pbs/job.log` |
| 5947196.casper-pbs | One-step numerical diagnosis only; JOB END status=0 | `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_heap_probe_20260915/p05/jobs/5947196.casper-pbs/job.log` |

- Counter error: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_heap_probe_20260915/p05/jobs/5947160.casper-pbs/counter_access/ncu.log`.
- Raw per-trial launcher/RSL logs, `.nsys-rep`, SQLite, device identity and timing JSON: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_heap_probe_20260915/p05/jobs/5947160.casper-pbs`.
- Per-trial CSV: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_heap_probe_20260915/p05/jobs/5947160.casper-pbs/trials.csv`; statistical analysis: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_heap_probe_20260915/p05/jobs/5947160.casper-pbs/analysis.json`.
- Supplemental E3 provenance: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_heap_probe_20260915/p05/jobs/5947562.casper-pbs/e3_trials.csv` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_heap_probe_20260915/p05/jobs/5947562.casper-pbs/e3_summary.json`.
- One-step numerical diagnosis: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_heap_probe_20260915/p05/jobs/5947196.casper-pbs/numerical_summary.json`.
- Workspace-boundary incident: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_heap_probe_20260915/p05/provenance/tmpdir_boundary_incident.json`.
- Linked allocation proof: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_heap_probe_20260915/p05/audits/fixed/audit.json` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_heap_probe_20260915/p05/audits/fixed/reachable.sass`.
- Raw PBS polls: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_heap_probe_20260915/p05/jobs/5947160.casper-pbs/qstat_polls.log`. Completion was confirmed by the job’s own end marker.

Experimental acceptance evidence: G1 ran E1/E2/E3 on real V100s through PBS with retained logs; G2 has the linked allocation proof; G3 has node/device/hash/trial/spread/profiling provenance; G4 states the gate; G5 identifies counter, rank-scope and diagnostic limitations. The separate workspace violation remains disclosed above.
