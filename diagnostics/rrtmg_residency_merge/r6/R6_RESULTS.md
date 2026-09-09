# R6 — requirement 2, sampled combined-binary framebuffer occupancy

Job 5848760.casper-pbs, reviewed 2026-09-07. Requirement 2 is **MEASURED AND
REVIEWED** for the pinned combo fixture. Requirements 1 and 3 retain the decisions
in [R6_ANALYSIS.md](R6_ANALYSIS.md); requirement 3 is ACCEPTED AND DOCUMENTED.
This record supplies no R7 performance result or R8 acceptance packet.

Evidence directory, relative to the residency-merge packet:

    r6/results.5848760.casper-pbs.szv6Sy/

Below, `RESULTS` denotes that directory. `WRFROOT` is
`/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0`; unprefixed physics/configure/plan
citations are relative to WRFROOT. Other packet paths are relative to
`WRFROOT/diagnostics/rrtmg_residency_merge`.

## 1. Result and capacity verdict

Each row compares the same physical GPU and MPI rank across H and G. All four
cards report `Tesla V100-SXM2-32GB` and `memory.total=32768 MiB` in every sample.
Fractions are peak/32768; percentages are rounded to two decimal places.

| Rank | Assigned GPU UUID in both arms | H peak MiB | H fraction (percent) | G peak MiB | G fraction (percent) | G-H MiB |
|---:|---|---:|---:|---:|---:|---:|
| 0 | `GPU-5f09625f-5174-12da-fbe6-b499d8c7ae2e` | 10731 | 0.327484130859375 (32.75%) | 4971 | 0.151702880859375 (15.17%) | -5760 |
| 1 | `GPU-d5e1a261-6153-963b-e70b-4a6563b10158` | 10603 | 0.323577880859375 (32.36%) | 4971 | 0.151702880859375 (15.17%) | -5632 |
| 2 | `GPU-e76fec06-a34a-ab2b-03a2-d8f316371b8f` | 10603 | 0.323577880859375 (32.36%) | 4971 | 0.151702880859375 (15.17%) | -5632 |
| 3 | `GPU-04b8843c-3bd1-c4cc-73ae-fd98cde5b14c` | 10603 | 0.323577880859375 (32.36%) | 4969 | 0.151641845703125 (15.16%) | -5634 |

H's busiest card is rank 0's. G has a three-way tie at its maximum;
`summary.json:arms.G.busiest_assigned_gpu.uuid` selects rank 2's UUID. Rank 0's
own G peak equals that maximum, so the busiest-card subtraction also holds on
the same card: **4971 - 10731 = -5760 MiB; G is 5760 MiB LOWER than H.**
These are whole-card peaks, not process allocations or a sum across cards.

For this 100x100x100, 2x2, 20 s fixture, observed capacity is comfortable on a 32768 MiB V100: H peaks at 10731 MiB (32.75%) and shipped arm G, with Noah-MP and persistent RRTMG staging, at 4971 MiB (15.17%).

H is the worst observed occupancy across the two combined Noah-MP/RRTMG runs;
G is the relevant arm for the shipped configuration with stage C retained.
The capacity answer comes from these measurements, not addition of the plan's
C and Noah-MP allocation estimates. It is bounded to this fixture and run length.

## 2. Three limits on interpretation

1. **The per-process metric is blind to the managed-memory difference here.**
   Every rank process peaks at 608 MiB in
   `nvidia-smi --query-compute-apps=gpu_uuid,pid,used_gpu_memory`.
   Consequently all four `delta_G_minus_H.per_rank[*].process_accounted_peak_delta_mib`
   values are `0.0`. **`process_accounted_peak_delta_mib = 0.0` MUST NOT be read
   as "the arms use the same memory"**: that counter does not attribute the
   managed allocations responsible for the whole-GPU difference. This is not
   missing data: H returns process rows in 94 of 98 samples, G in 89 of 94;
   each arm has four distinct PIDs and every process-query return code is zero.
   The field is arithmetically correct as a difference of process-accounted
   peaks, but its bare `0.0` is misleading without this visibility qualification.
   `summary.json` is preserved as job evidence, including that value.
2. **n = 1 per arm: one H run, then one G run, one PBS job, one node.**
   There is no repeat span and no uncertainty estimate on 5760 MiB. The
   rise-versus-plateau shape and negative same-GPU deltas support the direction
   across all four GPUs; those GPUs are ranks in the same run, not independent
   repeat experiments. The magnitude is one observation, not a characterised
   saving. Run order, allocator/cache history and migration history are unseparated.
3. **Framebuffer occupancy is not an allocation ledger.** The operational
   definition is the maximum sampled `memory.used` MiB on each assigned GPU
   from launch through the first post-exit boundary sample; before-launch
   samples are retained but excluded from peaks (`r6/measure_r6.py:346-367`).
   It includes resident managed pages, explicit device allocations, contexts
   and other framebuffer consumers; it excludes managed pages currently on
   the host. At a 0.5 s target cadence, these 48.342 s H and 46.081 s G launch
   windows can miss transients. GPU and process queries are sequential and
   take time. This is neither a continuous-time maximum nor proof that every
   Noah-MP and C managed page was simultaneously on-device. The capacity
   observation does not establish behavior for larger grids or longer runs.

## 3. Job identity, environment and completion

| Pin | Evidence/value |
|---|---|
| PBS job / node | `5848760.casper-pbs` / `casper28`; summary identity, rank metadata, and every scheduler snapshot agree. |
| exec_vnode | `(casper28:ncpus=4:ngpus=4:mem=188743680kb)`, unchanged across ideal, H and G snapshots. |
| Final PBS walltime / Exit_status | `00:01:52` / `0`, supplied by the project owner's completed-job report. The retained scheduler snapshots were taken while job_state was `R`; they do not independently contain final accounting. No new scheduler query was made for this review. |
| Co-tenancy | One distinct job, `5848760.casper-pbs`, in all retained snapshots: initial, ideal (2), H (6), G (6). Raw pbsnodes state is `job-exclusive`; no foreign compute PID is observed on the assigned GPUs. |
| Scheduler resources | Four CPUs, four MPI ranks, four assigned GPUs, 180 GB request, `place=excl`. The node advertises eight GPUs; only the four UUIDs in section 1 are visible/assigned to these runs. |
| Queue / account | Retained scheduler JSON: `queue=nvgpu`, `Account_Name=WYOM0247`. The script requests queue `casper`; inherited `PBS_ACCOUNT=WYOM0200` in the environment is not the scheduler's account value. |
| Modules | `r6/measure_r6.pbs:15`: `ncarenv/25.10 nvhpc/25.9 openmpi/5.0.8 netcdf/4.9.3`; recorded library paths identify the NVHPC, OpenMPI and NetCDF versions. |
| Runtime environment | Summary records `CUDA_VERSION=12.9.0`, `CUDA_DEVICE_ORDER=PCI_BUS_ID`, `NETCDF_classic=1`, `OMP_NUM_THREADS=1`, `NVCOMPILER_ACC_NOTIFY=0`. Rank visibility matches the UUID table. |
| Fixture | `fixtures/combo_2x2/namelist.input`: 100x100x100, 2x2, one domain/tile per rank, 20 s, fixed 1 s timestep, RRTMG LW/SW and Noah-MP. Both staged namelists match the fixture hash. |

Binary SHA-256 values below were read from `summary.json:binaries`, compared
with its expected hashes, and independently recomputed from the preserved files:

    arms/binaries/wrf.exe.H  92b401f5d6d42a432a7118f47fc55040c525ddf5e97f3ff336a250c2ab327373
    arms/binaries/wrf.exe.G  673cd431df64511db92e5065259c5949e00c3f1828f751e5062b6ee1ab0c8b17
    arms/binaries/ideal.exe  c4d56a4a77b14f7c3c6b1919a6e2b636615622c5bd6e589210b6cad0b833ae41

All three actual and expected values agree exactly. Shared ideal completed once
with `rc=0`; both staged `wrfinput_d01` files independently hash to the summary's
`367f42b347c276169faf39a5da0dcf0f7fd9aa92957b281cba408b50f14f48de`.
The current harness and fixture hashes also match `RESULTS/input_pins.json`.

| Summary field | H | G |
|---|---|---|
| status / rc / success_complete_wrf | COMPLETE / 0 / true | COMPLETE / 0 / true |
| partial / contaminated / measurement_usable | false / false / true | false / false / true |
| errors / foreign_pids_on_assigned_gpus | `[]` / `[]` | `[]` / `[]` |
| maximum_distinct_node_jobs | 1 | 1 |
| Full memory samples / samples during process | 98 / 96 | 94 / 92 |
| Peak-window samples, including post-exit boundary | 97 | 93 |
| exit_monotonic - start_monotonic, seconds | 48.3415395480115 | 46.081096663023345 |
| maximum_observed_sample_gap_seconds | 0.5001939100911841 | 0.5001284370664507 |

The campaign's maximum gap is thus approximately 0.5002 s at a 0.5 s target.
Both arms' raw GPU/process query return codes are zero throughout; raw CSV rows
match the JSONL parsed records. Raw scheduler JSON confirms the one-job counts,
UUID/PID records establish one distinct GPU per rank, and the completion literal
was re-read at `RESULTS/H/rsl.error.0000:58` and `RESULTS/G/rsl.error.0000:58`
(also at line 35 of each arm's `.0001` through `.0003`).

Campaign `summary.json` reports `status=MEASURED_SAMPLED`, `partial=false`,
`errors=[]`, and `delta_G_minus_H.status=OBSERVED_SAMPLED_DIFFERENCE`.
Its `requirement_2=SAMPLED_OBSERVATION_REQUIRES_REVIEW` is the runner's immutable
handoff state; this document records that review. The retained terminal line is
at `rrtmg_r6.o5848760:8`:

```text
R6_MEMORY status=MEASURED_SAMPLED H_peak_MiB=10731.0 G_peak_MiB=4971.0 delta_G_minus_H_MiB=-5760.0 partial=false summary=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r6/results.5848760.casper-pbs.szv6Sy/summary.json
```

Scheduler snapshots target 10 s and cannot exclude shorter intervening co-tenancy;
compute queries do not enumerate every system/graphics consumer. The isolation
finding is no observed co-tenant, supported by the exclusive allocation.

## 4. Series shape and process accounting, re-extracted

Statistics here use every JSONL row, including the baseline and exit samples;
the peak-window maxima independently equal these full-series maxima. Sample
numbers below are one-based JSONL line numbers. Medians use the two central
values for these even-length series. Values are MiB.

| Arm / rank | n | min | median | max | Shape before final two teardown samples |
|---|---:|---:|---:|---:|---|
| H / 0 (busiest) | 98 | 5 | 7147 | 10731 | Nondecreasing, samples 1-96 |
| H / 1 | 98 | 5 | 7147 | 10603 | Nondecreasing, samples 1-96 |
| H / 2 | 98 | 5 | 7147 | 10603 | Nondecreasing, samples 1-96 |
| H / 3 | 98 | 5 | 7147 | 10603 | Nondecreasing, samples 1-96 |
| G / 0 | 94 | 5 | 4971 | 4971 | 4971 at samples 23-92 (70 samples) |
| G / 1 | 94 | 5 | 4971 | 4971 | 4971 at samples 27-92 (66 samples) |
| G / 2 (summary's tied busiest) | 94 | 5 | 4969 | 4971 | 4969 at samples 23-89 (67); 4971 at 90-92 (3) |
| G / 3 | 94 | 5 | 4969 | 4969 | 4969 at samples 27-92 (66 samples) |

The full H/rank-0 series, in sample order (`RESULTS/H/memory.jsonl:1-98`):

```text
5,9,9,323,539,539,681,681,681,2475,3395,3781,4047,4175,
4457,4457,4585,4585,4843,4843,4843,4843,5099,5099,5227,5227,
5483,5483,5611,5611,5611,5867,5867,5867,5867,6123,6123,6251,
6251,6507,6507,6635,6635,6763,6763,6891,6891,7147,7147,7275,
7275,7531,7531,7659,7659,7659,7915,7915,7915,7915,8171,8299,
8299,8299,8555,8555,8683,8683,8811,8811,8939,8939,9195,9195,
9323,9323,9579,9579,9707,9707,9963,9963,9963,9963,9963,10219,
10347,10347,10347,10603,10603,10731,10731,10731,10731,10731,8825,5
```

The full G/rank-2 series, with its constant stretch encoded as a repeat count
(`RESULTS/G/memory.jsonl:1-94`):

```text
samples 1-22: 5,9,9,411,539,539,681,681,681,2883,3523,4175,4175,4183,4585,4585,4585,4585,4841,4841,4841,4841
samples 23-89: 4969 repeated 67 times
samples 90-94: 4971,4971,4971,75,5
```

This reproduces the reported rise-versus-plateau contrast. The G median of 4969
belongs to the summary-selected rank-2 card; rank 0's median is 4971. Both reach
the same G peak. The contrast holds across all four GPUs, independently of the
summary's choice among tied maxima.

| Rank | H PID | H process peak MiB | G PID | G process peak MiB | Process peak G-H MiB |
|---:|---:|---:|---:|---:|---:|
| 0 | 17763 | 608 | 18537 | 608 | 0.0 |
| 1 | 17764 | 608 | 18538 | 608 | 0.0 |
| 2 | 17765 | 608 | 18539 | 608 | 0.0 |
| 3 | 17766 | 608 | 18540 | 608 | 0.0 |

Each H PID has 94 numeric observations; each G PID has 89. Their observed
process-counter ranges are all 402-608 MiB. The zero differences are differences
of those counter maxima only; section 2's blindness qualification is essential.

## 5. Source mechanism and the direction error in the plan

The retained H source is
`/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/phys/module_ra_rrtmg_sw.F`
(`H_SW` below). G's source is live `WRFROOT/phys/module_ra_rrtmg_sw.F` (`G_SW`).
Direct parsing finds 91 allocation statements in each arm, with identical names
and shapes after whitespace normalization.

| Operation | Re-read source evidence |
|---|---|
| H allocates on every radiation call | `H_SW:12362-12466`, beginning with `allocate(ib2i(nslot))`; no first-use allocation guard. |
| H frees at end of call | `H_SW:13701` ends `jchunk_loop`; `:13702-13708` explicitly deallocate 75 arrays. The remaining 16 `_b` arrays are local allocatables without SAVE (`:12065-12068`) and are implicitly deallocated at subroutine return (`:13713`). Thus all 91 have per-call lifetimes; the explicit deallocate alone does not list all 91. |
| G retains and reuses | `G_SW:12025-12034,12074-12077` declare SAVE ownership; `:12393-12498` allocate only if `ib2i` is unallocated, and `:12499-12501` save the geometry. Matching geometry skips allocation and release. |
| G release exception / normal exit | Only changed horizontal capacity enters `G_SW:12379-12391`, including the device wait and release; `:13737-13745` returns without releasing staging. Fixed combo geometry therefore allocates once and retains until process exit. |
| Managed build | `configure.wrf:172` sets `-gpu=cuda12.9,cc70,lineinfo,mem:managed`; `:187` uses it in FCOPTIM. H's retained `logs/compile.log:6794,11486` confirms it for SW and NoahmpGpuDriverMod; G's retained `logs/compile.log:6805` confirms it for SW. |
| Radiation cadence | `fixtures/combo_2x2/namelist.input:34-35,68`: `time_step=1`, adaptive stepping false, `radt=0`. `r0/target_pin.json:68-72` records the STEPRA derivation, rechecked at `phys/module_physics_init.F:2276-2277`: `nint(0*60/1)=0`, then `max(0,1)=1`. Radiation runs every timestep, so H repeats the allocation/free cycle every step. |

The compile-log roots are
`/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/`
and `/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.G.5846346.casper-pbs.8UAP0z/`.
The source audit corrects the supplied shorthand that the explicit H deallocate
frees all 91 arrays: it frees 75 explicitly and 16 implicitly at return. The
per-call churn conclusion is unchanged.

Under this managed build, H's repeated allocation/free cycle accompanies rising
resident framebuffer occupancy, while G's retained workspace plateaus. The
source-supported interpretation is that H pays more in allocator/managed
residency from per-call churn than G's retained arrays cost. Retaining the arrays
lowers the observed peak in this comparison. This mechanism is an inference
from lifetimes and series shape, not a trace of allocator internals: A/B/C all
differ between arms, so the 5760 MiB cannot be uniquely assigned to C, a named
allocator pool, or a leak. Freeing a Fortran array does not establish that its
resident framebuffer immediately returns to the driver.

**This is the opposite direction from the plan's expectation.** R6's additive
expectation (`PHASE_RRTMG_RESIDENCY_MERGE_PLAN.md:280-290`) was that retaining
C's 161.097 MiB would add footprint alongside Noah-MP's roughly 366 MB per rank.
The observed signed difference is negative on every card. The plan's expectation
was wrong in direction, not merely in size; its capacity expectation is supported
for this fixture. The measured magnitude remains a single observation.

The source ledger itself is not contradicted. Re-evaluating all 91 shapes gives
168922344 bytes = 161.0969009399414 MiB at `nslot=398,kts=1,kte=99`.
Combo instead uses 500 slots on ranks 0/2 and 490 on ranks 1/3: 212214000 bytes
= 202.38304138183594 MiB and 207969720 bytes = 198.33538055419922 MiB per rank.
The run's tile bounds are at `RESULTS/H/rsl.out.0000:11,25` and `.0001-.0003:11,23`
and agree with G; clipping and slot derivation are in R6_ANALYSIS section 4.
Noah-MP's roughly 366 MB is the plan's prior estimate, not separately measured
by this experiment. Neither ledger is added to or subtracted from the counter
to manufacture an attribution.

## 6. Re-derivation and evidence pins

Review used Python standard-library `json`, `csv`, `statistics` and `hashlib`:
parsed every raw GPU/process CSV response, checked equality with the JSONL rows,
recomputed maxima/fractions/medians, matched PIDs to UUIDs, subtracted matched
peaks, and recomputed gaps from launch bounds and sample-start monotonic times.
It also parsed every retained scheduler snapshot and rehashed the binaries,
harness, fixture and shared inputs. All figures under the supplied independent
measurement check reproduce, including its rounded percentages and approximate
gap. No model, compiler, PBS submission or live scheduler query ran in this review.

SHA-256 of the reviewed evidence, relative to RESULTS:

    summary.json          7d1436b9998d2acb7a8b6eb22567e3895ecff434c14d15fd913de823bdc24146
    H/memory.jsonl        7c532ab4b7b964617c2baad18ad5998d4ecfe9b66a748bdd9ae7d05f4f946999
    G/memory.jsonl        3fd2ab98a92058d81ca30d999f55d5f0e0f89f9c4551aba9549413d5efc680d4
    H/scheduler.jsonl     362f70525fdcda10177eca7aeabebc26b0feeca73c262dde1aa92c0605d37b37
    G/scheduler.jsonl     14d8e83df27a212be7e0403b182dc17d5bbef6b6cd6b1d6db4e97981e397051f
    ideal/scheduler.jsonl 23f81548d37c13800e2307051d1f5d5f2b36d341d02f31467b28b82d5ebdec15

Re-read source SHA-256:

    H_SW dbd73e7adeed5fd392fe3cc0ae4c75ad0f17a3a95cfedac8b81fa3f2ce49a7e1
    G_SW 4281d3206047e840626db7445d196133fe648bc12d60b4d59cd64017b238338f
