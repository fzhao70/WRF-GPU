# Naming the 22.3%: what the CPU sampler says, and why the automatic-array hypothesis is dead

Job **7551971.desched1**, baseline binary, rank 0, 5 km, radiation on, 180 steps, capture
`-y 30 -d 40`, `nsys --sample=cpu --sampling-period=1000000 --backtrace=dwarf`.
**110,132 sampled call chains.** Artifacts in `logs/nsysbt.7551971.desched1/`.

## The question

`__c_mset16_avx` (13.67%), `__c_mcopy4_avx2` (4.20%), `__c_mset4_avx` (3.77%) and
`__memset_avx2_unaligned_erms` (0.66%) are **22.3% of CPU page faults** on the baseline, and the
symbol table names the libnvc intrinsic rather than the Fortran caller. Who calls them?

## Answer: nobody that costs CPU time. They are not in the sample at all.

Not one of those four symbols appears as a sample leaf. If they were burning host instructions
they would be at the top of the leaf list. They are not in it.

| leaf | share of samples |
| --- | ---: |
| `libcuda.so` (unresolved, mostly `cuStreamSynchronize`) | **70.1%** |
| `[vdso]` | 7.2% |
| **`noahmpwrfmainmod_noahmpwrfmain_`** | **4.6%** |
| `libcupti` / `libToolsInjection64` (profiler overhead) | 6.6% |
| `__fs_exp_1_avx2` | 0.4% |
| `__libc_malloc` | 0.4% |

**The two metrics measure different things.** A page fault is counted per page touched; a memset
over a large managed array generates thousands of faults, but the memset instruction is cheap and
the *service* of those faults happens in the driver. That is what the 70% in libcuda is. So the
22.3% is real migration pressure with no Fortran owner to fix -- you remove it by removing the
migration, which is exactly what `cu`, `RC` and `M1` did.

This also corrects something I had been writing loosely: `surf_driver_tim`'s **0.04047 s was
computed as wall minus kernel-union, which includes time waiting on the GPU, not host
instructions.** It was never established to be host compute, and it is not.

## The automatic-array hypothesis is refuted

The prediction was that `surface_driver`'s 46 local automatic arrays -- a `cudaMallocManaged`
plus first touch per call under `mem:managed`, ~9 MB of it in `u_phytmp`/`v_phytmp` alone -- were
a large part of its cost, by analogy with `module_cumulus_driver.F`'s `pattern_spp_conv`/
`field_conv`, whose removal was worth -2.31%.

Inclusive sampling says no:

| routine | chains containing it | inclusive | its own leaf samples |
| --- | ---: | ---: | ---: |
| `surface_driver` | 2,288 | 2.1% | **100 (0.09%)** |
| of which leaf = `noahmpwrfmain` | 1,267 | | |
| **`noahmpwrfmain`** | **6,160** | **5.6%** | **5,090 (4.6%)** |
| `ysu` | 1,330 | 1.2% | 2 |
| `radiation_driver` | 501 | 0.5% | -- |
| `cal_cldfra1` | 239 | 0.2% | 112 (+125 in `__fs_exp_1_avx2`) |
| `mcica_subcol_lw`/`_sw` | 382 | 0.3% | 99 |
| `pbl_driver` | 55 | 0.0% | 2 |
| `cumulus_driver` | **0** | -- | -- |

`surface_driver`'s own instructions are 0.09% of samples, and no `__c_mset*`, `malloc` or memset
frame appears beneath it. **Its 46 automatic arrays cost nothing measurable.** Building and A/B'ing
that candidate would spend a build and a GPU job to confirm a negative that is already measured.

## The trap this run illustrates

`cumulus_driver` appears in **zero** sample chains -- it returns immediately, so a 1 ms sampler
never catches it -- yet guarding its call measured **-2.31%**. `cal_cldfra1` is 0.2% of samples
and measured **-1.365%**. A CPU profile would have ranked both as nothing.

**Neither metric is sufficient alone.** Fault count predicts migration cost and ranked `cu`, `RC`
and `M1` correctly. CPU sampling predicts instruction cost and names `noahmpwrfmain`. Use the
fault table to find migrations and the sampler to find compute, and do not read either as the
other.

## What both metrics agree on

**`noahmpwrfmain` is the only routine that is large on both: 23.31% of CPU page faults and 5.6%
of CPU samples.** Everything else in the model is one or the other. That makes the Noah-MP
wrapper maps -- `NoahmpWRFmainMod.F90:678` and the 162-field output map at `:783` -- the next
target, and the agreement of two independent metrics is stronger evidence than this phase had
for any candidate before it was built.
