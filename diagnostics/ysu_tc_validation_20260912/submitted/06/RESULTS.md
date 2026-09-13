Part A: **PASS**. 0 of 205 numeric variables are outside the measured final control envelope.

120 steps, dt=60 s, final time 2007-09-01 14:00:00. Both arms and the control ran in one allocation. Differences are spatial maxima of absolute differences, in the variable units. No bit-identity gate or tolerance multiplier.

| YSU output | Units | Control envelope | G-ysu minus G-host | Ratio | Inside |
|---|---|---:|---:|---:|---|
| RUBLTEN | m s-2 | 1.59125193e-08 | 0 | 0 | True |
| RVBLTEN | m s-2 | 1.59125193e-08 | 0 | 0 | True |
| RTHBLTEN | K s-1 | 2.54313818e-07 | 0 | 0 | True |
| RQVBLTEN | kg kg-1 s-1 | 1.55324642e-11 | 0 | 0 | True |
| PBLH | m | 0.00280761719 | 0 | 0 | True |
| EXCH_H | m2 s-1 | 1.67638063e-08 | 0 | 0 | True |
| KPBL |  | 0 | 0 | 0 | True |

Every numeric field is in `all_fields.tsv`; maximum locations and values are in `verdict.json`; all seven output horizons are in `horizons.json`. The unchanged requested comparator logs are `control.compare_nc.txt` and `device.compare_nc.txt`; their fixed-tolerance PASS/FAIL is not this verdict.

Correctness passed; timing work is now authorized by the task.

Both arm archives and all compiler objects are unchanged from the verified cc70 build. Both WRF executables and ideal.exe were relinked with the common target `-gpu=cuda12.9,cc89,lineinfo,mem:managed`, producing native `sm_89` cubins for L40. This removed the CUDA 12.9 PTX-JIT requirement on the installed CUDA 12.7 driver; no compatibility driver overlay was used. The two arms still differ only in their YSU wrapper object. NVIDIA describes the distinction between native-code minor-version compatibility and PTX JIT requirements in its [compiler guide](https://docs.nvidia.com/hpc-sdk/archive/25.9/compilers/hpc-compilers-user-guide/index.html#ptx-jit-compilation).


Build isolation: the copied wrapper changed only `if(.not. flag_bep) then` to `if(.false.) then`, retaining the original host fallback and identical OpenACC compiler/link flags. Both arms recompiled the wrapper. The G-ysu preprocessed source and host .text match the retained job-5899848 object. The public module matches after removing its compiler timestamp. The archives preserve member order and differ only in `module_bl_ysu.o`.

Archive members: 745. Both executables contain `.nv_fatbin`; G-host remains a GPU arm. Runtime launch evidence requires YSU GPU kernels in G-ysu, zero YSU GPU kernels in G-host, and Kessler, sfclayrev, slab, RRTMG LW and RRTMG SW GPU kernels in every run.

Compiler: nvhpc/25.9 with ncarenv/25.10, openmpi/5.0.8 and netcdf/4.9.3. Wrapper flags: `-O2 -tp=skylake -acc=gpu -gpu=cuda12.9,cc70,lineinfo,mem:managed -Minfo=accel -w -Mfree -byteswapio -r4 -i4`. Every compile, link and preprocessor command is retained beside its log under `build/`.

G-ysu wrf.exe SHA-256: `20bc1e02d36efce3956c2a94328827df3b2501653bd30966de81f523a5313e28`. G-host: `47de1604bbce44d7d065092a3e0a7752d87fbdd108b778b68fb2e575d902c65f`.

Control audit: exactly one field, THM, changed at 800,000 values, each by exactly +1 binary32 ULP. Absolute seed range 4.76837158e-07 to 3.05175781e-05 K; maximum relative seed 1.19208778e-07. Every other variable, including T, and all variable/global attributes and dimensions were audited unchanged.

The 120-step choice gives two hours of model evolution, six times the previous smoke test and 24 five-minute radiation intervals. Domain 201x201x21 (200x200x20 unstaggered), dt=60 s. Clock shifted to noon at longitude zero and RRTMG enabled in both arms to exercise both LW and SW. Standard Kessler, sfclayrev, slab, YSU, and periodic idealized dycore configuration otherwise retained.

Comparison hardware: casper46; every arm uses 1 MPI rank, 1 OpenMP thread, and 1 allocated NVIDIA GPU, with 4 CPU cores requested and exclusive node placement. Node GPU inventory: ['NVIDIA L40, GPU-0fdd57a5-746e-ec40-56ec-c7a640b14603, 8.9']. NVHPC heap is 1073741824 bytes in all runs. Binding is through the original `phase0/gpu_bind_pbs.sh`.

| Run | Hostname | exec_vnode |
|---|---|---|
| G-host | casper46 | `(casper46:ncpus=4:ngpus=1:mem=67108864kb)` |
| G-host-ulp | casper46 | `(casper46:ncpus=4:ngpus=1:mem=67108864kb)` |
| G-ysu | casper46 | `(casper46:ncpus=4:ngpus=1:mem=67108864kb)` |

Submission attempts used: 5/6. All submitted job IDs: 5918732.casper-pbs, 5918768.casper-pbs, 5918784.casper-pbs, 5918789.casper-pbs, 5918837.casper-pbs.

Protected live-file verification: 8,271 paths checked, zero changes. Git tracked-file status is unchanged. No git add, commit or checkout was used. All work lives in `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_tc_validation_20260912`.

Limits: this is a whole-field one-ULP THM control and a per-variable spatial-maximum envelope, not a confidence interval or an exhaustive proof over other atmospheres. Earlier horizons and RMS values are retained to make threshold amplification visible. The frozen GPU archive predates the latest inactive Noah-MP wrapper update; the case uses slab. The scheme source matches the committed carrier checksum and the wrapper matches HEAD. This is not a fresh build of every current HEAD source. No CPU-only arm or CPU/GPU performance ratio exists if Part A fails.

Largest failures (zero-based NetCDF indices, final Time record):

CPU hardware record:

```text
Architecture:                            x86_64
CPU op-mode(s):                          32-bit, 64-bit
Address sizes:                           52 bits physical, 57 bits virtual
Byte Order:                              Little Endian
CPU(s):                                  96
On-line CPU(s) list:                     0-95
Vendor ID:                               AuthenticAMD
Model name:                              AMD EPYC 9474F 48-Core Processor
CPU family:                              25
Model:                                   17
Thread(s) per core:                      2
Core(s) per socket:                      48
Socket(s):                               1
Stepping:                                1
Frequency boost:                         enabled
CPU(s) scaling MHz:                      38%
CPU max MHz:                             4114.4229
CPU min MHz:                             1500.0000
BogoMIPS:                                7200.49
Flags:                                   fpu vme de pse tsc msr pae mce cx8 apic sep mtrr pge mca cmov pat pse36 clflush mmx fxsr sse sse2 ht syscall nx mmxext fxsr_opt pdpe1gb rdtscp lm constant_tsc rep_good amd_lbr_v2 nopl nonstop_tsc cpuid extd_apicid aperfmperf rapl pni pclmulqdq monitor ssse3 fma cx16 pcid sse4_1 sse4_2 x2apic movbe popcnt aes xsave avx f16c rdrand lahf_lm cmp_legacy svm extapic cr8_legacy abm sse4a misalignsse 3dnowprefetch osvw ibs skinit wdt tce topoext perfctr_core perfctr_nb bpext perfctr_llc mwaitx cpb cat_l3 cdp_l3 hw_pstate ssbd mba perfmon_v2 ibrs ibpb stibp ibrs_enhanced vmmcall fsgsbase bmi1 avx2 smep bmi2 erms invpcid cqm rdt_a avx512f avx512dq rdseed adx smap avx512ifma clflushopt clwb avx512cd sha_ni avx512bw avx512vl xsaveopt xsavec xgetbv1 xsaves cqm_llc cqm_occup_llc cqm_mbm_total cqm_mbm_local user_shstk avx512_bf16 clzero irperf xsaveerptr rdpru wbnoinvd amd_ppin cppc amd_ibpb_ret arat npt lbrv svm_lock nrip_save tsc_scale vmcb_clean flushbyasid decodeassists pausefilter pfthreshold avic v_vmsave_vmload vgif x2avic v_spec_ctrl vnmi avx512vbmi umip pku ospke avx512_vbmi2 gfni vaes vpclmulqdq avx512_vnni avx512_bitalg avx512_vpopcntdq la57 rdpid overflow_recov succor smca fsrm flush_l1d debug_swap ibpb_exit_to_user
Virtualization:                          AMD-V
L1d cache:                               1.5 MiB (48 instances)
L1i cache:                               1.5 MiB (48 instances)
L2 cache:                                48 MiB (48 instances)
L3 cache:                                256 MiB (8 instances)
NUMA node(s):                            1
NUMA node0 CPU(s):                       0-95
Vulnerability Gather data sampling:      Not affected
Vulnerability Indirect target selection: Not affected
Vulnerability Itlb multihit:             Not affected
Vulnerability L1tf:                      Not affected
Vulnerability Mds:                       Not affected
Vulnerability Meltdown:                  Not affected
Vulnerability Mmio stale data:           Not affected
Vulnerability Reg file data sampling:    Not affected
Vulnerability Retbleed:                  Not affected
Vulnerability Spec rstack overflow:      Mitigation; Safe RET
Vulnerability Spec store bypass:         Mitigation; Speculative Store Bypass disabled via prctl
Vulnerability Spectre v1:                Mitigation; usercopy/swapgs barriers and __user pointer sanitization
Vulnerability Spectre v2:                Mitigation; Enhanced / Automatic IBRS; IBPB conditional; STIBP always-on; PBRSB-eIBRS Not affected; BHI Not affected
Vulnerability Srbds:                     Not affected
Vulnerability Tsa:                       Vulnerable: No microcode
Vulnerability Tsx async abort:           Not affected
Vulnerability Vmscape:                   Mitigation; IBPB before exit to userspace
```

GPU hardware record:

```text
Sat Sep 12 22:59:47 2026       
+-----------------------------------------------------------------------------------------+
| NVIDIA-SMI 565.57.01              Driver Version: 565.57.01      CUDA Version: 12.7     |
|-----------------------------------------+------------------------+----------------------+
| GPU  Name                 Persistence-M | Bus-Id          Disp.A | Volatile Uncorr. ECC |
| Fan  Temp   Perf          Pwr:Usage/Cap |           Memory-Usage | GPU-Util  Compute M. |
|                                         |                        |               MIG M. |
|=========================================+========================+======================|
|   0  NVIDIA L40                     On  |   00000000:82:00.0 Off |                    0 |
| N/A   48C    P8             38W /  300W |     102MiB /  46068MiB |      0%      Default |
|                                         |                        |                  N/A |
+-----------------------------------------+------------------------+----------------------+
                                                                                         
+-----------------------------------------------------------------------------------------+
| Processes:                                                                              |
|  GPU   GI   CI        PID   Type   Process name                              GPU Memory |
|        ID   ID                                                               Usage      |
|=========================================================================================|
|    0   N/A  N/A     30301      G   /usr/bin/X                                     52MiB |
|    0   N/A  N/A     30336      G   /usr/bin/gnome-shell                           21MiB |
+-----------------------------------------------------------------------------------------+
```
