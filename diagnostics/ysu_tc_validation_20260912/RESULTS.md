Part A **PASS**: all 205 numeric history variables lie inside the measured control envelope after 120 steps. The observed G-ysu/G-host difference is zero for all 205 variables at all seven saved horizons. Times also matches. Equality is an observed result; the acceptance rule is the matched-perturbation envelope, not bit identity.

For each variable, C = max|G-host(+1 ULP THM) − G-host| and D = max|G-ysu − G-host|, over the spatial field at step 120. Require D ≤ C without a multiplier or absolute floor.

| YSU output | Units | Control C | Observed D | Inside |
|---|---|---:|---:|---|
| RUBLTEN | m s-2 | 1.59125193e-08 | 0 | yes |
| RVBLTEN | m s-2 | 1.59125193e-08 | 0 | yes |
| RTHBLTEN | K s-1 | 2.54313818e-07 | 0 | yes |
| RQVBLTEN | kg kg-1 s-1 | 1.55324642e-11 | 0 | yes |
| PBLH | m | 0.002807617188 | 0 | yes |
| EXCH_H | m2 s-1 | 1.676380634e-08 | 0 | yes |
| KPBL |  | 0 | 0 | yes |

All-variable results: [205-field table](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_tc_validation_20260912/jobs/5918789.casper-pbs/analysis/all_fields.tsv); [extrema, indices and RMS](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_tc_validation_20260912/jobs/5918789.casper-pbs/analysis/verdict.json); [all seven horizons](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_tc_validation_20260912/jobs/5918789.casper-pbs/analysis/horizons.json). The requested [compare_nc.py](/glade/derecho/scratch/fzhao/WRF-GPU/phase0/harness/compare_nc.py) ran unchanged with every numeric variable explicitly listed. Its fixed-tolerance control FAIL is expected and does not define this gate; the device comparison passes. [Control comparator log](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_tc_validation_20260912/jobs/5918789.casper-pbs/analysis/control.compare_nc.txt); [device comparator log](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_tc_validation_20260912/jobs/5918789.casper-pbs/analysis/device.compare_nc.txt).

The perturbation advances each of the 800,000 positive float32 values of THM by exactly one representable value toward +infinity. Seed range: 4.76837158203125e-7 to 3.0517578125e-5 K. Every other initial field, attributes and dimensions remain unchanged; T was not perturbed because THM is prognostic with use_theta_m=1. [Independent ULP and unchanged-field audit](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_tc_validation_20260912/jobs/5918789.casper-pbs/perturbation_audit.json).

Build isolation: in a copied phys/module_bl_ysu.F, replace the single gate `if(.not. flag_bep) then` with `if(.false.) then`. Recompile only that wrapper object for each GPU arm, replace its archive member, and relink against identical frozen libraries and objects. The original host fallback is therefore used only in G-host. Of 745 ordered archive members, only module_bl_ysu.o differs; bl_ysu.o is unchanged. The G-ysu preprocessed source and host .text match the retained build. Module interfaces match after removing the compiler timestamp. [Build proof](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_tc_validation_20260912/jobs/5918789.casper-pbs/build/proof.json); [exact toggle patch](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_tc_validation_20260912/jobs/5918768.casper-pbs/build/ysu_toggle.patch).

Both wrapper builds use nvhpc/25.9, `-O2 -tp=skylake -acc=gpu -gpu=cuda12.9,cc70,lineinfo,mem:managed`. Both executables were then linked with the same cc89 target to provide native sm_89 code on L40; no scheme source or object changed in that relink. G-ysu launched YSU 120 times; G-host and its perturbed control launched it zero times. Kessler, sfclayrev, slab, RRTMG LW and RRTMG SW GPU kernels launched in every arm. [G-ysu launches](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_tc_validation_20260912/jobs/5918789.casper-pbs/runs/G-ysu/launch_evidence.json); [G-host launches](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_tc_validation_20260912/jobs/5918789.casper-pbs/runs/G-host/launch_evidence.json).

Part B uses three interleaved repeats per arm on one exclusive node. Each run integrates 120 steps; its measurement is the arithmetic mean of WRF `Timing for main` steps 21–120. The reported center is the median of those three run means, and the spread is their minimum–maximum. This retains 20 complete five-step radiation cycles after 20 warmup steps. Identical history settings are retained; the WRF main timer includes its before/after-solve I/O. Accelerator notification and timing instrumentation are disabled.

| Arm | Mean step time r1 / r2 / r3 (s) | Median (s/step) | Min–max (s/step) |
|---|---|---:|---|
| G-ysu | 7.496043 / 7.495802 / 7.505720 | 7.496043 | 7.495802–7.505720 |
| G-host | 1.385158 / 1.373123 / 1.373066 | 1.373123 | 1.373066–1.385158 |
| CPU | 2.655753 / 2.690377 / 2.689963 | 2.689963 | 2.655753–2.690377 |

Part B.1: Enabling GPU YSU costs 6.122920 s/step (445.912% higher step time); G-ysu/G-host = 5.459119×. The port has no timing benefit on this case and hardware. This is the net effect on model step time, including YSU packing, allocation and data movement; it is not a kernel-only timer.

Part B.2: CPU/G-ysu step-time ratio = **0.358851×**. CPU: one MPI rank, one OpenMP thread, one core of AMD EPYC 9474F (Genoa), zero GPUs used. GPU: one MPI rank and one OpenMP thread on the same Genoa host, plus one NVIDIA L40. This is a single-core CPU versus one GPU-assisted rank comparison, not a whole-CPU-node throughput comparison. Both are on casper46; PBS reserves 8 CPU cores, 1 GPU and 160 GB with exclhost placement.

The CPU arm follows the Path A precedent exactly: -DNOAH_HOST_ONLY, no -DWRF_OPENACC, and no -acc=gpu compiler flag. It is a fresh build of a dereferenced private copy; copied Makefile submodule updates are disabled. Both host compiler targets remain skylake. [The three configuration changes](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_tc_validation_20260912/provenance/cpu_vs_gpu_config.patch); [compile-error audit](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_tc_validation_20260912/jobs/5918872.casper-pbs/cpu_build/error_audit.json).

| Executable | .nv_fatbin | SHA-256 |
|---|---|---|
| G-ysu | PRESENT | `20bc1e02d36efce3956c2a94328827df3b2501653bd30966de81f523a5313e28` |
| G-host | PRESENT | `47de1604bbce44d7d065092a3e0a7752d87fbdd108b778b68fb2e575d902c65f` |
| CPU | ABSENT | `4ee01018ef0ffc0dd334317412313615a5151ca581e3b6723486ff30f976750e` |

[Arm-separation proof](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_tc_validation_20260912/jobs/5918872.casper-pbs/arm_separation.json) and per-executable readelf output are retained. [All nine run means](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_tc_validation_20260912/timing_runs.csv); [paired ratios and differences](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_tc_validation_20260912/paired_timing.json); [full timing results](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_tc_validation_20260912/jobs/5918872.casper-pbs/PART_B_COMPLETE.json). Each run directory includes every step time, launcher binding record, input/binary hashes, finite-value checks, hostname, exec_vnode and GPU status.

Step choice: 120 × 60 seconds = two simulated hours, six times the old 20-step smoke test. The 201×201×21 fixture uses 200×200×20 unstaggered cells. History every 20 steps shows whether differences develop. Both arms use noon–14:00 UTC and RRTMG LW/SW=4/4 to exercise daytime radiation; other shipped cyclone settings, including Kessler, sfclayrev, slab and periodic boundaries, are retained.

| Run | Hostname | exec_vnode |
|---|---|---|
| A: G-host | casper46 | `(casper46:ncpus=4:ngpus=1:mem=67108864kb)` |
| A: G-host-ulp | casper46 | `(casper46:ncpus=4:ngpus=1:mem=67108864kb)` |
| A: G-ysu | casper46 | `(casper46:ncpus=4:ngpus=1:mem=67108864kb)` |
| B: r1 G-ysu | casper46 | `(casper46:ncpus=8:ngpus=1:mem=167772160kb)` |
| B: r1 G-host | casper46 | `(casper46:ncpus=8:ngpus=1:mem=167772160kb)` |
| B: r1 CPU | casper46 | `(casper46:ncpus=8:ngpus=1:mem=167772160kb)` |
| B: r2 CPU | casper46 | `(casper46:ncpus=8:ngpus=1:mem=167772160kb)` |
| B: r2 G-ysu | casper46 | `(casper46:ncpus=8:ngpus=1:mem=167772160kb)` |
| B: r2 G-host | casper46 | `(casper46:ncpus=8:ngpus=1:mem=167772160kb)` |
| B: r3 G-host | casper46 | `(casper46:ncpus=8:ngpus=1:mem=167772160kb)` |
| B: r3 CPU | casper46 | `(casper46:ncpus=8:ngpus=1:mem=167772160kb)` |
| B: r3 G-ysu | casper46 | `(casper46:ncpus=8:ngpus=1:mem=167772160kb)` |

Submissions: **6/6**. No assigned node was casper25.

| Submission | Job | Node / exec_vnode | Outcome |
|---|---|---|---|
| 1 | 5918732.casper-pbs | `unassigned` | Cancelled while held; no node or model run |
| 2 | 5918768.casper-pbs | `(casper45:ncpus=4:ngpus=1:mem=67108864kb)` | Setup failure: CUDA 12.9 PTX JIT on the installed driver; zero steps |
| 3 | 5918784.casper-pbs | `(casper46:ncpus=4:ngpus=1:mem=67108864kb)` | Setup failure: strict history-field mask caught duplicate/name errors; zero steps |
| 4 | 5918789.casper-pbs | `(casper46:ncpus=4:ngpus=1:mem=67108864kb)` | Part A PASS: three 120-step integrations |
| 5 | 5918837.casper-pbs | `(casper46:ncpus=8:ngpus=1:mem=167772160kb)` | Stopped CPU build: stale generated communication stub; zero timing runs |
| 6 | 5918872.casper-pbs | `(casper46:ncpus=8:ngpus=1:mem=167772160kb)` | Recovered CPU build and nine timing repeats |

Every GPU-arm run used `phase0/gpu_bind_pbs.sh` and a 1 GiB NVHPC device heap, retaining the required default export. No device run occurred on the login node. The unused V100 request was cancelled; the numerical and timing results here apply to L40, not V100.

The whole-model CPU repeat 1 differs from the fixed GPU baseline in 62/205 numeric fields: max |dT|=0.00347900391 K, max |dU|=0.001550138 m/s, and max |dV|=0.00160744786 m/s. These differences combine all CPU/GPU component changes. No CPU-only matched-perturbation control was run, so Part B.2 does not establish whole-model numerical correctness. [All CPU/GPU field differences](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_tc_validation_20260912/jobs/5918872.casper-pbs/timing/r1_CPU/numeric_checks.json).

Limits that affect interpretation:

- The sampled atmosphere is dry and stable: QCLOUD, QRAIN and RAINNC remain zero, HFX is negative, and KPBL=1 at every post-initial saved horizon. The below-PBL Prandtl exp() block requires k < kpbl, so these samples provide little coverage of that branch or the documented device-libm ULP floor. This is evidence for this case, not full YSU validation over deep or cloudy boundary layers. [Coverage values](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_tc_validation_20260912/jobs/5918789.casper-pbs/case_coverage.json).
- The control perturbs one whole field; the envelope is a per-variable spatial maximum, not a pointwise bound or statistical confidence interval.
- The CPU arm retains the committed non-BEP gather/scatter branch, executed serially without OpenACC. It is the current source compiled for CPU, not restored pre-port YSU source. G-host alone uses the original fallback for the isolated contribution.
- The frozen GPU archive predates the latest inactive Noah-MP wrapper update; this case uses slab. The YSU wrapper matches HEAD and the scheme matches its committed carrier checksum. The CPU build is fresh from the recorded private source snapshot.
- Timing is specific to L40/Genoa, one rank, this grid, these physics and skylake host compiler targets. The GPU objects were compiled for cc70 and relinked natively for L40; this is not a fresh compilation optimized specifically for L40. Three repeats give a measured range, not a robust confidence interval. GPU timing outputs were checked against the frozen Part A envelope; CPU/GPU whole-model output differences are recorded descriptively and do not extend the isolated YSU correctness claim.

Live-tree audit: 8,271 protected paths checked, zero changes; tracked-file status unchanged. No git add, commit or checkout was used. [Final protection audit](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_tc_validation_20260912/provenance/protected_live_final.json). CPU build copy: `/glade/derecho/scratch/fzhao/tmp/ysu_tc_cpu_20260912/tree`. All campaign scripts and other evidence are under this report directory.
