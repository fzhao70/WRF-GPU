PASS

PASS means the measurement ran to protocol. It does not assert speed or additional correctness.

Predictions were frozen in [PREDICTIONS.md](PREDICTIONS.md) before submission, from plan §§1.7/W4/W8 and baseline job 5649134. The historical budget is **2.934040 s/step**, with **2.456105 s (83.71%)** in the Noah-MP column loop.

| Quantity | Recorded prediction | W8 comparison |
| --- | --- | --- |
| 5× column loop | 3.03× WRF step | Observed H/G 2.3251×; lower |
| 10× column loop | **4.06×** WRF step; about 0.723 s | G is 0.516645 s; paired H/G 2.3251×; 4.06× not reached |
| 20× column loop | 4.88× WRF step | Not reached |
| Infinite column loop | **6.14×** ceiling | Observed ratio remains below this historical ceiling |
| Wrapper input at 10× | 0.171 s, 23.6% of a 0.723 s step | Not isolated by the pinned binaries |
| Standalone GPU | 1.003 us/column-step, 131,072 columns, one V100 | WRF observation below; different problem size and boundary |
| WRF prediction from standalone rate | **Not derivable** while the 2.84× factor is unexplained | No standalone-derived WRF speedup claimed |
| Host-only managed-memory effect | About 1.5× on the converted host Noah-MP path | Requires a third, converted-host arm |
| Four-GPU scaling | 98.5% of linear in standalone A2 | Unverified; W8 runs one four-GPU configuration |

These are conditional Amdahl scenarios, not four independent predictions for G. The reported whole-step speedup is measured against the new H repeats. The old 2.934040 s budget came from casper25, which W8 excludes. The new H median also differs substantially from that historical budget; this campaign does not isolate why. Consequently, the old share cannot be assumed to describe the new H runs.

PBS job **5832676.casper-pbs** ran one node, four ranks/four V100 32GB GPUs, 2×2 decomposition, 400×400×100 WRF dimensions, 120 one-second model steps/run, and three warmup steps. The order was **H G G H H G G H**. H is the native pre-port P0 build; G is the exact G2 relink exercised by G3. Only run duration and matching history cadence change from the G3 exercise namelist. The regenerated initial file is byte-identical to the G3 exercise initial file.

| Run | Arm | Median of 117 steps (s) | Scored-step min–max (s) | Node | Distinct PBS jobs |
| --- | --- | ---: | --- | --- | ---: |
| 01_H | H | 1.20230 | 1.19383–1.27648 | casper30 | 1 |
| 02_G | G | 0.51785 | 0.51241–0.52256 | casper30 | 1 |
| 03_G | G | 0.51571 | 0.51145–0.52402 | casper30 | 1 |
| 04_H | H | 1.20018 | 1.19268–1.28099 | casper30 | 1 |
| 05_H | H | 1.20280 | 1.19371–1.27776 | casper30 | 1 |
| 06_G | G | 0.51421 | 0.50843–0.52010 | casper30 | 1 |
| 07_G | G | 0.51758 | 0.51113–0.52379 | casper30 | 1 |
| 08_H | H | 1.19785 | 1.19123–1.27927 | casper30 | 1 |

| Arm | Median of four run medians (s) | Floor–max run median (s) | Repeat span (s) |
| --- | ---: | --- | ---: |
| H | 1.201240 | 1.19785–1.20280 | 0.00495 |
| G | 0.516645 | 0.51421–0.51785 | 0.00364 |

**H/G = 2.3251×**, a 56.991% step-time reduction (0.684595 s). The comparison repeat floor is the larger arm span, **0.00495 s**. The effect is **outside the repeat floor** (138.30 times the floor).

Statistics follow the baseline analyzer: parse rank-zero WRF `Timing for main` records, discard steps 1–3, take each run median, then the median of four run medians. The floor–max range refers to run medians; the separate scored-step range is not the repeat span. No pooling, outlier removal or best-run selection is used.

The separate, unchanged-G OpenACC observation is PBS job **5832691.casper-pbs**, node **casper31**. Its measured accelerator interval is **0.082213 s/step**, or **2.0657 us/column-step** using the historical 39,800-column/rank normalization. That is **2.0595×** the standalone **1.003 us** reference. The synchronous timestep compute construct alone is **1.1992 us/column-step**.

The interval starts at the per-step status H2D update and ends after the last required-output D2H update. It includes the intervening transfers, GPU work and host gaps. It excludes preceding parameter packing, mask/cache validation, host preparation, and the final clean-status scan; it therefore is not the complete dispatcher/old-column-loop boundary. Runtime callbacks record monotonic clocks without adding waits or touching physics and flush at process exit. The complete observed history file is byte-identical to the unobserved G history. The observation is excluded from the eight-run performance statistics.

The observer step median is 0.51714 s, +0.000495 s relative to the primary G median: **below the repeat floor**. The observation ran on casper31 while the primary repeats ran on casper30; the difference combines node and observer effects and does not isolate measurement overhead. It records 480 timestep compute constructs (120 × 4 ranks), covering 19,104,120 device land column-steps. Physical land counts per rank are 40,000, 39,800, 39,800 and 39,601; per-rank rates using those exact counts are retained alongside the historical 39,800 normalization in [interval_analysis.json](runs/5832691.casper-pbs/interval_analysis.json). The interval and compute times above are medians of per-step rank maxima after removing three warmups.

The observation uses `exec_vnode = (casper31:ncpus=16:ngpus=4:mem=209715200kb)`; all 6 node snapshots contain exactly its own job ID. Its PBS exit is 0, its four GPU UUIDs are distinct, and its binary hash is the same pinned G hash below.

The primary G **whole-step** normalized cost is **12.9810 us/column-step** (step time / 39,800). This includes the atmosphere and host wrapper and must not be labelled isolated Noah-MP cost. The historical 61.71 us WRF host versus 8.169 us standalone ratio was 7.55×, of which build/tree explained 2.66×, leaving 2.84×. The measured accelerator-interval residual quantifies the observed post-port GPU interval; **the exact full-driver residual and attribution of the old 2.84× remain unverified**. They require the profiler carrier around the ported driver and wrapper, with observation-invariance checks. This campaign cannot distinguish transfer geometry, real-forcing solver iteration counts, and host preparation costs from each other.

The predicted ~1.5× host effect is also **unmeasurable in H versus G**: H is pre-port and G executes the GPU. A third arm must execute the converted fixed-shape tree on the host under the same fixture and managed-memory build setting. The existing HOST fallback retains the original host loop and is not that control.

Every primary run reports `exec_vnode = (casper30:ncpus=16:ngpus=4:mem=209715200kb)`. The **66** retained before/during/after node snapshots all contain exactly one distinct job ID, `5832676.casper-pbs`. The script polls during WRF at approximately 20-second intervals and checks both endpoints. It requests exclusivity but verifies actual distinct IDs instead of assuming it. Each run also has a four-rank CUDA binding probe: one visible GPU per rank, four distinct UUIDs, all V100 32GB. **No accepted run used casper25.** See [node_checks.tsv](node_checks.tsv), per-run binding JSONL, and raw PBS JSON files under the run directory.

| Binary | G3-exercised SHA-256 |
| --- | --- |
| H / P0 | `3821a9214e2c61f545e368d41914de96962b340716efeb35cc26ed7cb83ee076` |
| G / exact G2 relink | `2dd69845251244f766ff9ce9f9bb5fcfd133c3c28b499d010729e1c636170392` |
| Shared G3 ideal.exe | `4690bb3f3884a921c1fa4198310e4a3ca91d0d9314eddcbe40a6697bb64aa129` |

Expected values come from the retained W7 G2 summary and G3 model-run records, not from a new baseline hash. The job verifies both retained originals and frozen copies before the campaign, before every run and after completion; the aggregation independently rehashes them and the predecessor evidence. The binder is the pinned `../gpu_bind_pbs.sh`. The exercised hash-mismatch, casper25 and co-tenancy rejection controls are retained in [guard_controls.json](guard_controls.json).

Final scheduler records: [primary](pbs_primary_final.json), exit 0, walltime 00:17:59; [observation](pbs_observation_final.json), exit 0, walltime 00:01:38.

**Correctness caveat:** G2 PASS; every G3 exact control PASS in 1×2 and 2×2 (null, HOST fallback, water and sea ice). The open item is a **numerical envelope**, not a demonstrated functional failure: 13 fields exceed the recorded G1 envelope. W7b demonstrates forcing-diagnostic propagation, opposite LAI/XSAI FMA contractions, and incoming water ZNT differences; matched WRF numerical controls remain a separate task. W8 makes no stronger correctness claim.

Unverified: the full driver/wrapper attribution and old 2.84× mechanism; the converted-host third-arm effect; one-to-four-GPU scaling; the explanation of the historical-to-current H budget change; the open numerical-envelope verdict and longer-horizon/rare-branch coverage listed by W7b. The timing-only within-arm repeated history hashes are recorded in aggregation.json and do not close those items.

Reproduce the aggregation from `w8_performance`:

```bash
PYTHONDONTWRITEBYTECODE=1 python3 analyze_observer.py 5832691.casper-pbs
PYTHONDONTWRITEBYTECODE=1 python3 aggregate.py 5832676.casper-pbs --observation 5832691.casper-pbs
```

Artifacts: [timing PBS job](run_timing.pbs), [timing runner](run_timing.py), [aggregation script](aggregate.py), [all 960 raw step times](timings.tsv), [run medians](run_medians.tsv), [binary/fixture/evidence pins](pins.json), [observation PBS job](run_observer.pbs), [runtime observer](acc_observer.c), [observation analyzer](analyze_observer.py), [primary raw run directory](runs/5832676.casper-pbs/). Full model input/output files remain in the scratch paths recorded per run; no files were deleted, renamed or moved.
