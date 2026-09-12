**Stable G wrapper input-map measurement on casper24: 0.187751 s per step, 35.38% of the measured G step, with 0.326% repeat spread.** The independent casper29 result is 0.182359 s and 35.89%, with a wider 4.101% repeat spread.

The wrapper cost was measured. The complete requested detail table is unavailable under the no-new-instrumentation restriction: the G port removed the driver and column-sample timers. This is a valid wrapper measurement with incomplete full-profiler coverage, not a claim that the original strict detail acceptance passed.

Each node has three timed runs. Every run uses the unchanged reanchor namelist, wrfinput, tables, and parser; 120 steps, the first three discarded, 117 scored. Values below are medians of three run medians. Each run median comes directly from the unchanged parser’s per-step rank-max metric. The denominator is the newly measured G step, not W8’s historical 0.516645 s.

| Metric | casper29 | casper24, independent repeat check |
|---|---:|---:|
| WRF step, max rank | 0.508040 s | 0.530710 s |
| Driver column loop, max rank | Unavailable | Unavailable |
| Per-column-step cost | Unavailable | Unavailable |
| **Wrapper input map, max rank** | **0.182359 s** | **0.187751 s** |
| Wrapper output map, max rank | 0.031726 s | 0.032257 s |
| Sampled column: input / core / output | Unavailable | Unavailable |
| Input map / G WRF step | **35.89%** | **35.38%** |

The separately available full driver call (`wrapper_driver_max_s`, including preparation, transfers, and GPU execution) is 0.085336 s on casper29 and 0.086665 s on casper24. It is a broader boundary than the requested column loop and is not substituted for that missing metric. The input map is more than twice the full driver call on casper29 and is the largest measured Noah-MP wrapper component. Compared with the host anchor’s 0.1547098 s on casper29, its G median is 17.87% higher. The hypothesized roughly 30% step share is supported and underestimated here: the measured share is about 36%.

| Job / timed run | Node | WRF step (s) | Input map (s) | Input-map share |
|---|---|---:|---:|---:|
| 5903625.casper-pbs / run_1 | casper29 | 0.505840 | 0.182359 | 36.05% |
| 5903625.casper-pbs / run_2 | casper29 | 0.508040 | 0.181773 | 35.78% |
| 5903625.casper-pbs / run_3 | casper29 | 0.514570 | 0.189252 | 36.78% |
| 5903795.casper-pbs / run_1 | casper24 | 0.531900 | 0.187751 | 35.30% |
| 5903795.casper-pbs / run_2 | casper24 | 0.530710 | 0.187232 | 35.28% |
| 5903795.casper-pbs / run_3 | casper24 | 0.530490 | 0.187844 | 35.41% |

All runs on casper29 used `exec_vnode = (casper29:ncpus=16:ngpus=4:mem=209715200kb)`. All runs on casper24 used `exec_vnode = (casper24:ncpus=16:ngpus=4:mem=209715200kb)`. The controls and GPU trace ran on the same casper29 allocation as its timed repeats. **No run used casper25.** Each launch used four ranks, a 2×2 decomposition, and `/glade/derecho/scratch/fzhao/WRF-GPU/phase0/gpu_bind_pbs.sh`. CUDA probes verified one visible V100 32GB GPU per rank and four distinct UUIDs.

All 59 before/during/after run-node snapshots contain only the owning PBS job. Both jobs requested `place=excl`. The new casper24 runs have no co-tenant; the earlier campaign’s casper24 exclusion was specifically due to co-tenancy.

| Metric | casper29 run-median min–max | Span / median | casper24 run-median min–max | Span / median |
|---|---:|---:|---:|---:|
| Input map | 0.181773–0.189252 s | 4.101% | 0.187232–0.187844 s | 0.326% |
| WRF step | 0.505840–0.514570 s | 1.718% | 0.530490–0.531900 s | 0.266% |
| Output map | 0.031474–0.033821 s | 7.398% | 0.032047–0.032305 s | 0.800% |
| Full driver call | 0.085316–0.085426 s | 0.129% | 0.086656–0.086986 s | 0.381% |

**Precision limitation:** casper29’s 4.101% input-map spread and 1.718% step spread exceed the quoted 0.476% stability reference. The raw host anchor shows that 0.476% belongs to its column-loop metric; its own input-map spread was 2.095% and WRF-step spread 0.811%. The third casper29 repeat slowed primarily in input/output mapping while the full driver call stayed within 0.129%. Verified exclusivity and binding rule out the recorded co-tenant/GPU-sharing failures, but these measurements do not identify the remaining source of timing variability. No repeat was dropped. Treat the result as roughly 0.18–0.19 s and roughly 36% on casper29, not sub-percent precision. Node results are kept separate.

**Binary and build:** timed executable md5 `b0ded726b7e6c56260b97ab543c4608f`, SHA256 `dd4f1488dee4c5e7c8da15fa055f80e112ba44cd06b8ba177b075651b7346f5b`. The retained W8 em_les G executable was found at `diagnostics/noahmp_port/w8_performance/binaries/wrf_G.exe`, md5 `c38374659284ce05c98def32366b893e`, matching its recorded SHA256 `2dd69845251244f766ff9ce9f9bb5fcfd133c3c28b499d010729e1c636170392`. Neither it nor the retained RRTMG G binary contained the profiling records. The latter’s md5 is `64ad3266916f084e0bc335d98341c25e`.

An isolated relink used the retained W8 G archive and libraries, with unchanged copies of `NoahmpIOVarType.F90` and `NoahmpWRFmainMod.F90` compiled using their existing `-DNOAHMP_PROFILE` switch. Compiler: NVHPC 25.9 via OpenMPI 5.0.8; flags `-O2 -tp=skylake -acc=gpu -gpu=cuda12.9,cc70,lineinfo,mem:managed -Minfo=accel -Mfree -byteswapio -r4 -i4`. The macro-off versions of both objects match W8’s `.text` exactly. Only `NoahmpIOVarType.o` and `NoahmpWRFmainMod.o` were replaced in the 745-member archive; all remaining members, including the surface driver, GPU dispatcher, and GPU physics, and the original member order were preserved. No patch was applied and no physics source was edited.

Build evidence and the executable are in [the retained build](jobs/5903625.casper-pbs/build/). [The source and dependency pins](evidence/build_input_pins.json) and [original command records](build_inputs/records/) identify every copied build input. The job loaded `ncarenv/25.10 nvhpc/25.9 openmpi/5.0.8 netcdf/4.9.3`.

**GPU execution:** [the separate trace](jobs/5903625.casper-pbs/gpu_trace/NoahmpGpuRun_launches.txt) records `function=noahmpgpurun` from `NoahmpGpuDriverMod.tmp.f90`, line 1882, vector length 32. Each rank has exactly 120 launches, 480 total, and no host-tile or host-column fallback messages. The [retained accelerator compiler log](build_inputs/compiler_logs/1788649686945515565-67bd6f56.log) also shows generated NVIDIA GPU code for this loop. The trace used the same timed executable and fixture and is excluded from all timing medians.

**Observation controls:** W8’s original G executable measured 0.503530 s/step; the relinked binary with runtime profiling off measured 0.502240 s/step; the three detail repeats’ median is 0.508040 s/step. Differences of 0.004510 s (0.896%) and 0.005800 s (1.155%) are below the 0.008730 s repeat span. These single controls cannot establish a tighter overhead bound. The separate GPU trace measured 0.519650 s/step and is excluded. Every completed control, trace, and timed run across both nodes produced byte-identical history files.

**Fixture and parser:** all 11 `md5sum -c inputs.md5` checks passed before and after each run. The copied original pin includes the host executable, so only its `wrf.exe` hash was replaced in each new run’s pin; the unchanged original is retained as `inputs.original_host.md5`, and `inputs.md5.diff` documents the single-line change. All model-input hashes remain the original values. The parser copy is byte-identical to `diagnostics/noahmp_n0b_reanchor/parse_noahmp_profile.py`. Every timed run has 480 complete wrapper records and 120 WRF steps; the unchanged parser’s `--warmup 3` summaries contain 117 scored steps.

The exact original strict invocation (`--expect-steps 120 --expect-ranks 4 --expect-mode detail`) was executed and its failure saved in every `parser_strict.log`. G’s dispatcher emits no DRIVER/COLUMN/CORE records, and the original surface object was retained without enabling its outer timer. The same unchanged parser without strict expectations produced `parsed/summary.tsv`; separate wrapper-coverage checks passed. Therefore the original full-detail acceptance and runtime driver land-count check are not claimed. Restoring the missing timers would be a separate instrumentation task.

**Six-copy attribution:** unavailable. `input_map_s = profile_time(2) - profile_time(1)` brackets the whole I/J mapping loop. It does not separate DZ8W, T_PHY, QV_CURR, U_PHY, V_PHY and P8W column copies from the per-column scalar assignments. `scalar_s` times shared scalar setup before the loop, so it cannot supply that split. No additional instrumentation was added.

**Tropical-cyclone preservation:** before building, the current executables were copied to `ysu_build_tc_artifacts/pre_noahmp_g_input_map_20260911/wrf.em_tropical_cyclone.exe` (md5 `cedc3c58e5fa0e860f199122bab356fa`) and `ideal.em_tropical_cyclone.exe` (md5 `76d9bf629a3a0941f5856bc9e69f1c3c`). The isolated relink did not overwrite `main/wrf.exe` or `main/ideal.exe`; their hashes, the original fixture/parser, and the protected source/configuration hashes still match the pre-build record.

**Submission cap:** five submissions total. Jobs 5903459, 5903466 and 5903567 stopped before WRF execution on casper29: an overly strict duplicate-archive-name guard, a missing copied module dependency, and a macro-off surface-driver code-generation mismatch, respectively. The final build retained that surface object unchanged. Job 5903625 completed the primary campaign; job 5903795 completed the independent casper24 repeats. Both completed jobs’ final PBS records are retained with their artifacts. No existing file was deleted, renamed, or moved.

Machine-readable results: [all run medians](all_run_medians.tsv), [per-node summary](all_nodes_summary.json), [node checks](all_node_checks.json), and [primary parsed summary and verification](measurement_summary.json).
