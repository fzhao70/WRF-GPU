The whole-tile copy candidate reduces input-map time beyond the combined repeat spans.

PBS submissions used: **1/5**. Job: `5910857.casper-pbs`. Node: **casper29**.
`exec_vnode`: `(casper29:ncpus=16:ngpus=4:mem=209715200kb)`. All results below belong to this single allocation.

| Assignment class | Count | Action |
|---|---:|---|
| Plain copy | 118 | All hoisted, in statement order |
| Guarded | 38 | Retained verbatim in original I/J order |
| Computed value | 0 | None |

The [complete assignment table](ASSIGNMENTS.md) was created before candidate editing. It covers the full loop (baseline lines 541–750), including the in/out state. The plain set comprises 99 two-dimensional scalar copies, 11 state-column section copies, and 8 fixed-level copies. The guarded set comprises SOIL (5), optional MP precipitation (6), WETLAND (2), ALB/SNICAR (20), and WRF_HYDRO (5, inactive in this build). The 34 commented-out statements are excluded. Index arithmetic in KTS+1 is not a computed field value.

The six Stage-A forcing fields retain exactly the same levels and P8W copy order. The KTS==1 assertion, all profile boundaries, and output mapping are unchanged.

**Identity: PASS. Negative control: PASS.**

The initial baseline and candidate identity runs have history SHA256 `9143cb696c5acad3d1209956038567a0176cf9749a91f268b36390e92b44bb4d`.
The deliberately corrupted mutant has SHA256 `76bbc098a98233939d28219aa310bf2289b91c4b9e14983010fe14b9cc58a64e`.
It adds 1 K to exactly one global mapped T_PHY element, `(ids+10,1,jds+10)`, on the owning tile each wrapper call. It changes no other copy. All mutant executables are non-executable after the run.

The exact all-record comparison finds 64 differing variables out of 242; the requested `compare_nc.py --tol-rel 0 --rad-tol 0` exits 1.
[Differing-variable list](jobs/5910857.casper-pbs/negative_control_MUTANT_DO_NOT_USE/variable_differences.json) and [requested comparator output](jobs/5910857.casper-pbs/negative_control_MUTANT_DO_NOT_USE/compare_nc.log).

Timing on **casper29**, **1/5 submissions used**. Three repeats per arm; every repeat is retained. Each run median uses the unchanged parser with steps 1–3 discarded (117 scored per-step rank maxima). The reported central value is the median of the three run medians. Spread is `(maximum − minimum) / median`; the listed spans are full ranges, not error bars.

| Metric | Baseline median (s) | Baseline min–max (s); spread | Candidate median (s) | Candidate min–max (s); spread | Candidate − baseline (s; %) | Exceeds combined spans? |
|---|---:|---|---:|---|---|---|
| Input map | 0.0730700 | 0.0722429–0.0731521; 1.244% | 0.0606959 | 0.0606921–0.0610561; 0.600% | -0.0123741; -16.935% | Yes |
| WRF step, max rank | 0.3986500 | 0.3962400–0.3998400; 0.903% | 0.3836000 | 0.3820800–0.3856600; 0.933% | -0.0150500; -3.775% | Yes |
| Output map | 0.0337779 | 0.0316501–0.0340381; 7.070% | 0.0314881 | 0.0314240–0.0333851; 6.228% | -0.0022898; -6.779% | No |
| Full driver, including transfers | 0.0850749 | 0.0845969–0.0853450; 0.879% | 0.0850870 | 0.0846231–0.0851121; 0.575% | +0.0000121; +0.014% | No |

Run order: baseline 1, candidate 1, candidate 2, baseline 2, baseline 3, candidate 3. Correctness and traced negative-control runs are excluded from timing.

| Run | Node | WRF step (s) | Input map (s) | Output map (s) | Full driver (s) |
|---|---|---:|---:|---:|---:|
| baseline_run_1 | casper29 | 0.3998400 | 0.0731521 | 0.0340381 | 0.0845969 |
| candidate_run_1 | casper29 | 0.3836000 | 0.0606959 | 0.0314881 | 0.0850870 |
| candidate_run_2 | casper29 | 0.3856600 | 0.0610561 | 0.0333851 | 0.0851121 |
| baseline_run_2 | casper29 | 0.3962400 | 0.0722429 | 0.0316501 | 0.0853450 |
| baseline_run_3 | casper29 | 0.3986500 | 0.0730700 | 0.0337779 | 0.0850749 |
| candidate_run_3 | casper29 | 0.3820800 | 0.0606921 | 0.0314240 | 0.0846231 |

Individual run medians above are the observations defining the arm spreads in the preceding table; they are not additional repeat estimates.

The existing G dispatcher lacks DRIVER/COLUMN/CORE profiling records, and the retained surface timer is disabled. The strict full-detail parser failure is retained for every timed run. Separate checks require all 480 wrapper records and 120 WRF steps, followed by the unchanged non-strict parser. No unavailable timing boundary is reconstructed.

The staged patch is [patches/inputmap_tile_copies.patch](patches/inputmap_tile_copies.patch). It has **not** been applied to live source. Applying it to another isolated baseline copy reproduces the candidate exactly.

`patch -p0 --dry-run < diagnostics/noahmp_inputmap_residual_20260911/patches/inputmap_tile_copies.patch` (repository root), exit 0:

```text
checking file phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90
```

Builds use the pinned 745-member W8 G archive retained by the worked example (the stated W8 binaries directory contains executables only). All archive members and their order are preserved except the existing Stage-A/profile IO and wrapper members. Against the isolated Stage-A baseline, candidate and mutant each differ in **only NoahmpWRFmainMod.o**. The IO object is reused byte for byte, and all GPU, initialization, physics, and surface-driver objects are unchanged. Only changed wrappers were compiled with `-DNOAHMP_PROFILE` and the exact requested optimization/accelerator flags. [Build provenance](evidence/build_provenance.json) and [baseline equivalence](evidence/baseline_control_equivalence.json).

One missing NetCDF include path was corrected during login-node preflight, before the first PBS submission; its failed build log is retained. Compilation and relinking used no GPU and did not invoke make or ./compile.

Each model run records hostname and exec_vnode, verifies the copied model inputs before and after with `md5sum -c inputs.md5`, checks four distinct V100 GPU UUIDs under the required binder, and verifies exclusive node ownership. Only the isolated executable entry changes in the original fixture checksum list; those diffs are retained. The traced gate runs require 120 NoahmpGpuRun launches per rank and no fallback.

No live source was edited, no git add/checkout/commit was run, and neither main executable was overwritten. All protected-file hashes and Git HEAD remain unchanged.

No model run used casper25. The first scheduler estimate selected casper25; the same queued job was constrained to casper29 with qalter, consuming no extra submission. [Submission ledger](submissions.json).

[Machine-readable timing](jobs/5910857.casper-pbs/timing_summary.json) and [full campaign log](jobs/5910857.casper-pbs/campaign.log).
