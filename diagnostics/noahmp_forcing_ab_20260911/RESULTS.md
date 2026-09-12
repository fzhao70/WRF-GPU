Stage A is landed in the live wrapper and its numbered carrier. The candidate is
byte-identical to the pinned history, and the deliberately omitted pressure copy
is detected. No baseline run was submitted.

The requested pinned comparison removes **61.20% of the
wrapper input-map time** and saves **24.81% of the WRF step**.
This comparison crosses nodes: the pin is casper24 and the candidate is casper29.
The already-recorded baseline on casper29 supports **60.06%**
input-map reduction and **21.46%** whole-step saving.
Those same-node values are the stronger attribution estimate.

The candidate history SHA256 is
`9143cb696c5acad3d1209956038567a0176cf9749a91f268b36390e92b44bb4d`,
exactly equal to the requested baseline. The correctness run and all three timed
runs have this same full-file hash. The identity run was submission 1; its validated
candidate executable was reused unchanged in submission 2.

The mandatory negative control completed WRF with history SHA256
`73902d2c2fc341dd7d270c1a61529e7883e299aecd75ae43112a605fe01df850`,
which differs. The exact all-record comparison found **64
different variables out of 242**, across 2 Time records,
including U, V, W, T, P, QVAPOR, TSK, HFX, QFX, and LH.
The existing `phase0/harness/compare_nc.py --tol-rel 0 --rad-tol 0` also exited 1.
Its absolute-floor behavior does not define the gate: full-file SHA256 identity
is the acceptance criterion. [Variable differences](jobs/5904358.casper-pbs/negative_control_MUTANT_DO_NOT_USE/variable_differences.json)
and [the requested comparator output](jobs/5904358.casper-pbs/negative_control_MUTANT_DO_NOT_USE/compare_nc.log)
are retained. **The KTS assertion did not fire in any run.**

The candidate and mutant correctness runs each show 120 NoahmpGpuRun launches
on each of four ranks, 480 total, and no host fallback or replay messages.
Their traces are excluded from timing. Each timed run has 120 WRF steps and
480 complete wrapper records. The unchanged parser discards steps 1–3 and
scores 117 steps. Entries below are medians of the three run medians, each
derived from the parser's per-step rank maximum.

| Metric | Pinned casper24 baseline (s) | Candidate casper29 (s) | Candidate − baseline (s) | Change |
|---|---:|---:|---:|---:|
| WRF step, max rank | 0.530710 | 0.399040 | -0.131670 | -24.810% |
| Wrapper input map, max rank | 0.187751 | 0.072841 | -0.114910 | -61.203% |
| Wrapper output map, max rank | 0.032257 | 0.033946 | +0.001689 | +5.236% |
| Full Noah-MP driver call, max rank | 0.086656 | 0.084830 | -0.001826 | -2.107% |
| Driver column loop | Unavailable | Unavailable | — | — |
| Per-column-step cost | Unavailable | Unavailable | — | — |
| Sampled column: input / core / output | Unavailable | Unavailable | — | — |
| Input map / WRF step | 35.38% | 18.25% | — | — |

The full-driver row uses the user's pinned **0.086656 s**. The earlier report and
machine-readable baseline actually give a median of 0.0866649 s (0.086665 s
rounded); 0.0866561 s is its first run and minimum. This 9-microsecond discrepancy
does not affect input-map attribution or step saving. The full driver call
includes preparation, transfers, and GPU work; it is not the missing column-loop
timer. As in the baseline, the strict full-detail parser fails because the G
dispatcher has no DRIVER/COLUMN/CORE timers and the retained surface timer is
disabled. These unavailable boundaries were not reconstructed or instrumented.

The requested six-array fraction is
`(0.187751 - 0.0728409) / 0.187751 = 0.612034556`,
or **61.203%**. The input-map reduction is
**0.1149101 s per step**. This is the net input-map cost removed
by restricting the six column copies, including their cache/page effects; the
few required-level copies remain.

The requested WRF-step reduction is
`0.530710 - 0.399040 = 0.131670 s`, or
**24.810%**, beside baseline repeat span **0.001410 s
(0.266%)** and candidate span **0.001060 s
(0.266%)**. The saving exceeds their combined
0.002470 s span, although that within-node spread does not account for the host change.

Using only the retained casper29 baseline, the input map is
`0.1823589 → 0.0728409 s`: **0.1095180 s (60.056%)** removed.
The WRF step is `0.508040 → 0.399040 s`: **0.109000 s
(21.455%)** saved, beside baseline span
**0.008730 s (1.718%)** and candidate span **0.001060 s (0.266%)**.
That saving also exceeds their combined 0.009790 s span. The input-map saving
exceeds the combined same-node input-map span of 0.0082037 s. These changes are
larger than the recorded repeat spread. The separate full-driver change on
casper29 is only 0.593%, below the candidate's 0.681% driver spread; it is not an
independently established driver improvement. The output-map increase is also
smaller than the retained casper29 output-map spread and is not a resolved regression.

| Run | WRF step (s) | Input map (s) | Output map (s) | Full driver (s) |
|---|---:|---:|---:|---:|
| run_1 | 0.399600 | 0.073338 | 0.034361 | 0.085255 |
| run_2 | 0.398540 | 0.072613 | 0.033297 | 0.084677 |
| run_3 | 0.399040 | 0.072841 | 0.033946 | 0.084830 |

| Metric | Baseline casper24 spread | Retained baseline casper29 spread | Candidate casper29 spread | Candidate range |
|---|---:|---:|---:|---:|
| WRF step, max rank | 0.266% | 1.718% | 0.266% | 0.398540–0.399600 s |
| Wrapper input map, max rank | 0.326% | 4.101% | 0.995% | 0.072613–0.073338 s |
| Wrapper output map, max rank | 0.800% | 7.398% | 3.134% | 0.033297–0.034361 s |
| Full Noah-MP driver call, max rank | 0.381% | 0.129% | 0.681% | 0.084677–0.085255 s |

Both PBS allocations used **casper29**, `(casper29:ncpus=16:ngpus=4:mem=209715200kb)`.
**No run used casper25. Two of five allowed submissions were used.** Both requested
account WYOM0200 through queue casper (routed to nvgpu), exclusive placement,
four ranks in a 2×2 decomposition, and one OpenMP thread per rank.
Every launch used `phase0/gpu_bind_pbs.sh`; CUDA probes verified four distinct
V100 32GB UUIDs and one visible GPU per rank. All 32 recorded node
snapshots have only the owning job. Model-input checksums passed before and
after all five model runs; only each isolated executable's pin was changed.

Submission 1 (`5904205.casper-pbs`) first requested casper24. PBS estimated a
22:34 MDT start, about 11 hours away. The queued job was changed to casper29
without another submission; [the qstat estimate](evidence/qstat_before_casper29_fallback.json)
and [qalter record](evidence/casper29_fallback_qalter.json) retain this decision.
It built and passed candidate identity, then stopped before executing the mutant
because independently compiled IO objects had different metadata bytes.
Submission 2 (`5904358.casper-pbs`, PBS exit 0) reused the exact candidate IO
object and compiled mutant wrapper in a fresh relink, detected the negative
control, and completed all three timing repeats. The correction preserved the
strict archive guard; [the preflight analysis](evidence/submission_1_preflight_stop.md)
and all original binaries/objects remain available. All mutant executables are
named `wrf.MUTANT_DO_NOT_USE.exe` in explicitly labeled directories and have
mode 0444. None is stored as a candidate binary.

The timed baseline MD5 is `b0ded726b7e6c56260b97ab543c4608f`.
The candidate MD5 is `a8a9e0958f28db761346d539e94a8e1f`, SHA256
`7ad05ef97cd1a4cd865425bcc24a3bacff651dd1a9f61701fd986cfc95af7556`.
The executed mutant MD5 is `d7928bb9757bbc03b93d517f45223428`.
The isolated build retains all 745 W8 G archive members in their original order,
including the duplicate `track_driver.o`, and replaces only `NoahmpIOVarType.o`
and `NoahmpWRFmainMod.o`. The final mutant archive differs from the candidate
archive in **only NoahmpWRFmainMod.o**. The existing `-DNOAHMP_PROFILE` switch and
NVHPC 25.9/OpenMPI 5.0.8 flags are unchanged:
`-O2 -tp=skylake -acc=gpu -gpu=cuda12.9,cc70,lineinfo,mem:managed -Minfo=accel -Mfree -byteswapio -r4 -i4`.
All GPU/physics and surface-driver objects are retained byte for byte.

The exact supplied patch is applied to
`phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90` and carried in
`patches/noahmp_gpu_port/01_forcing_reduction.patch`, with README and SHA256SUMS.txt.
Patch SHA256: `cde03dca5a9d8eb0db647016350f07f975c4149f716a2fc1b5472de03c9eeef8`.
Live wrapper SHA256: `79088488ad3a67c70517167fd8832a186561d3971b15bfd8ac3f51d579337245`.
Applying the carrier to another original source copy reproduced that exact hash.
No other physics file changed, no Stage B/C work was done, and `main/wrf.exe`,
`main/ideal.exe`, the tropical-cyclone binaries, original fixtures, configuration,
and protected trees were left intact. Preservation evidence is in `evidence/`.

The main remaining limitation is node matching: **61.20% and 24.81% are the
requested cross-node numbers, not a casper24 candidate measurement**. The
stored casper29 comparison supports 60.06% and 21.46%, but its earlier 4.101%
input-map variability remains unexplained. Neither baseline was rerun; there is
no new interleaved control for temporal drift. The runtime gates cover this
120-step GPU fixture, not a separately forced host fallback or all physics options.
Unavailable full-detail timers and the pinned full-driver discrepancy are stated above.

Machine-readable data: [results.json](results.json), [run medians](all_run_medians.tsv),
[timing summary](jobs/5904358.casper-pbs/timing_summary.json), and [landing evidence](landing.json).

Carrier commit: `a054ecb53161320372d3106b5d983f3831a65547`.
