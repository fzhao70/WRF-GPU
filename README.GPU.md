# Running the GPU (OpenACC) build of this WRF tree

This tree is WRF v4.8.0 with an OpenACC port of the EM dycore, four microphysics schemes
(Kessler, WSM5, WSM6, WSM7), the revised MM5 surface layer, the full RRTMG longwave + shortwave
radiation chain, periodic and specified lateral boundaries, three land surface models
(thermal-diffusion slab, Noah, Noah-MP), the YSU PBL, and — since phase 16 — asynchronous
execution of the dycore and the halo unpack. See the port table in [README.md](README.md) for
which of those are tracked source and which are carried as patch files.

**Two machines are in use and they are not interchangeable.** The port was developed on NCAR
**Casper** (V100, `cc70`, `-tp=skylake`) and is now measured primarily on NCAR **Derecho**
(A100, `cc80`, `-tp=zen3`). Sections below say which one they apply to. Everything here is
written from the failures that actually happened, so do not skip the verification steps —
several of them exist because the obvious check silently lies.

For the upstream WRF model itself — registration, user support, citation and the public
domain notice — see [README.md](README.md).

Current branch: `phase18_full_optimization`. Phases 14-16 took the 4xA100 ordinary step from 0.46448
to 0.16269 s/step (**-64.98%**, directives only, bit identical); phase 17 (S2) and phase 18 then
took the **mean step with radiation on from 0.29569 to 0.11719 s at 5 km**.

**Before porting anything else, read `project_docs/reviews/UNIVERSAL_PORT_GATE.md`**, and apply
the acceptance rule of 2026-09-27: at most **1 ULP at first order** (same inputs, one call, every
output the call returns to WRF, measured with a double-call oracle), same-binary repeat identity,
and a 7-day PASS against the CPU reference.

## 0. Current performance status (2026-09-27, phase 18b)

Real case, specified BCs, **4 x A100 (Derecho)**, `radt=5` min, radiation on, adaptive dt (40 s cap
at 5 km). Palindrome A/Bs in one job; record
`diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md` §12-13.

| case | S2 (phase 17) | N16 | **current** | current vs N16 | radiation step, current |
|---|---:|---:|---:|---:|---:|
| 5 km 250x250x60 (A/B 7621399) | 0.29569 | 0.16112 | **0.11719** | **-27.3%** | 0.27699 |
| 2.5 km 500x500x60 (A/B 7621400) | 0.64771 | 0.32711 | **0.23642** | **-27.7%** | 0.88473 |
| 1 km 1000x1000x60 (job 7621401) | 1.757 | 1.0643 | **0.8026** | **-24.6%** | |

The S2 column comes from earlier jobs (7600545, 7602401, 7602402), so S2-to-current is indicative.
The current build is **bit identical to N16** at all three resolutions and over the 7-day 5 km run;
N16 passed the 7-day verification against the CPU reference (ratios 1.004-1.021).

What is in it, beyond N16: HRD (Noah-MP zero-land tiles no longer prefetch every input to the host
each step; accumulator/option loops and surface diagnostics on the device), CDD (ten
`cal_deform_and_div` edge loops on the device), SER (OpenACC sync queue merged into queue 1, then
batched routine-exit drains), RAD13 (LW descriptor-free wrappers, McICA setup and ozone on the
device) and H2 (the 0-ULP clear-sky part of a fused SW solver). The 1 km row needs
`NVCOMPILER_ACC_POOL_THRESHOLD` (section 4e).

**Against the CPU, 5 km, same case and window:** pristine WRF 4.8.0, ifort, 128 ranks, mean 0.2143 s.
4 x A100 is **1.83x faster on the mean step** (it was 1.22x at phase-18 HEAD, and the CPU node was
1.38x faster before phase 18).

**Rejected under the 1-ULP rule** (tracks kept for a retry): the fused cloudy-sky SW solver (up to
4,068 ULP in `RTHRATENSW`) and the staged YSU kernel (`delta` 2 ULP; tendencies far more). Both
were bit identical with FMA contraction off and passed 7-day runs, which is why the rule requires
a per-call oracle.

**Production:** `real_case_multires_derecho_build/` is rebuilt from this branch and staged into 8 of
the 9 arms (see its `provenance/SOURCE_REFRESH.txt`); `real_case_1km_derecho_4a100` stays on an
older binary because its 7-day chain was started on it.

### Phases 14-16: the ordinary step, radiation off (2026-09-19)

250x250x60 specified-BC real case, **4 x A100 (Derecho)**, fixed dt=40 s, `radt=5` min.
`s/step` is wall clock per model timestep; "ordinary" excludes the radiation steps.

| stage | commit | ordinary s/step | vs previous |
|---|---|---:|---:|
| phase-13 tree, as phase 14 found it | `0f8242fcc` | 0.46448 | — |
| + phase 14 action 1 (five host-only BC/tendency routines) | `67ca39323` | 0.30571 | **-34.18%** |
| + phase 15 action 2 (three more host-only routines) | `c754b2dc5` | 0.21793 | **-29.64%** |
| + phase 15 action 3 (residual host touches) | `1d5f40627` | 0.17637 | **-19.16%** |
| + phase 16 stage 2a (async dycore, 524 clauses) | `a0ca77806` | 0.16605 | -5.37% |
| + phase 16 stage 2c (async halo **unpack**, 2 clauses) | `a0ca77806` | **0.16269** | **-2.10%** |

Radiation on, same case: 0.23624 -> 0.22646 (stage 2a, -4.14%) -> 0.22241 (stage 2c, -1.61%).

**Against the CPU, same machine, same case:** a 128-rank Derecho CPU node (`--map-by numa`)
runs 0.22734 s/step. Four A100s are **1.397x faster**; two A100s are a **tie** (0.22388,
1.015x). At the start of phase 14 four A100s were 1.362x *slower* than 32 NUMA-mapped ranks.

**Scaling is the open problem.** 1->2 is 1.872x, 2->4 is **1.376x** (unchanged by the async
port), 1->4 is 2.576x = 64.4% efficiency. Phase 16 removed host- and launch-side stalls, which
exist at every GPU count, and changed nothing about how much halo data crosses the wire or when.
MPI idle is now the largest single bucket in the step (0.09540 s/rank/step against 0.07883 s of
GPU kernel time), and with radiation off it decomposes 30.1% rank skew / 69.9% residual.

**Radiation** was down -64.20% incrementally on A100 (3.5934 -> 1.2864 s) from the SW column
port, the LW `routine seq` conversion and the A100 COLMAX retune (8-step cycle mean 1.909x;
`diagnostics/rrtmg_a100_changes_20260919/PROFILE_RESULTS.md`). Phase 18 then cut the radiation
extra per call a further -76.3% (1.1648 -> 0.2761 s at 5 km).

### Standing results that are closed — do not re-open them

- **Phase 18, closed on measurement:** lagged host RRTMG (R-LAG: 60 host cores slow the GPU step
  +28.3%, more than the 16-19% radiation still costs), `-Mstack_arrays` (`CUDA_ERROR_ILLEGAL_ADDRESS`
  under `mem:managed`), `nproc_x = 1` or `nproc_y = 1` at 4 GPUs (+6.8% / +3.4% vs 2x2), CUDA
  Graphs (`advance_w` graph bit identical but -0.13%, inside the noise; needs
  `NVCOMPILER_ACC_USE_GRAPH=1`), MPI transport/binding tuning (intra-node GPU MPI is already
  84 GB/s under the masked binding), and the Noah-MP output map on the device (phase 17 NM/NMC).
- **The LW column->lane mapping loses on both devices.** (Phase 18's g-point decomposition is a
  different design: it adds parallelism over g-points instead of moving columns to lanes.) V100: best mapping variant -14.4% vs
  -16.0% for `routine seq` alone. A100: **+3.81%**, reproducible. A transpose trades per-thread
  locality for cross-lane coalescing, and LW's `cldfmc(igc,lev)` already streams contiguously.
  SW's transport pools had no locality to lose, which is why the same move is SW's single
  largest contributor.
- **RRTMG SW `COLMAX` is a column count near 16k, not a share of the device.** The device-fill
  target (27,648 columns on A100) measured **1.30% worse** than 16384. The win is escaping
  starvation, not approaching residency, and the cap does not need to grow with the domain.
- **RRTMG LW `COLMAX` 1024 is optimal** — confirmed twice, on different cases and mappings.
- **Phase 16 stage 2b (dropping the routine-exit drains) RACES.** NVHPC does **not** serialise
  the OpenACC async queue against the synchronous one. Two runs of the same stage-2b binary
  differed in 57 variables with radiation on. Zero cross-stream overlap in a trace proves
  nothing — only removing the synchronisation tests it. **Fixed in phase 18b (SER):**
  `acc_set_cuda_stream(1, acc_get_cuda_stream(acc_async_sync))` in `wrf_init` puts both queues on
  one stream (a unit test went from 27,964 of 81,920 stale reads to 0), after which the drains are
  skipped only inside explicit batches that end in `!$acc wait(1)`. Measured gain 0.1-1.0%, not the
  ~2.4% the phase-16 price suggested.
- **Phase 16 stage 1 (overlap exchange with interior compute) is +1.5% SLOWER** as built. It is
  correct and bit identical; it just targeted the 6th largest exchange (1.4%) for a 1.5% cost.

**Running the land surface:** `sf_surface_physics=1` needs `isfflx=1`. At `isfflx=2` the
surface layer skips its flux block, `FLHC`/`FLQC` stay zero and the surface energy budget is
degenerate — the scheme runs and does nothing. The LES land/sea mask is the single namelist
scalar `ideal_xland` (1=land, 2=water); a mixed mask is impossible, because `phy_init`
overwrites `XLAND` domain-wide (`module_physics_init.F:1259`).

---

### Historical: phase 10 corrections and the phase 9 residuals

**Phase 10 correction — the Noah-MP in-WRF anchor was measured on a degraded node.**
The 61.71 us/column-step figure, and the 83.71% column-loop share derived from it, came
from job `5649134` on `casper25`. Re-running the identical binary on identical inputs on
three *exclusive* nodes gives **19.6578 us/column-step** (casper29/31/36, agreeing to
0.43%) and a column-loop share of **0.65733**. Consequences, all in
`project_docs/results/PHASE10_TRACK_N_RESULTS.md`:

  - The "2.84x unexplained gap" **does not exist**; the residual is 1.089x against a
    matched-build standalone anchor, i.e. build and source tree explain it.
  - The Amdahl ceiling on the WRF step is **2.918x, not 6.14x**, and the delivered 2.3271x
    already implies 7.54x on the column loop. Remaining headroom is 1.14-1.25x, so the
    4.06x target quoted in earlier phase documents was never reachable.
  - Both Noah-MP acceleration hypotheses were tested and refuted independently: memory
    layout (1.0048x) and solver iteration counts (1.359x against a 2.836x target).

**Any cross-job timing comparison in this repository with `casper25` on one side is
suspect.** Check the node before trusting a ratio: `grep hostname: rsl.out.0000`.
Check co-tenancy too -- Phase 10 excluded a fourth node whose `pbsnodes` snapshots showed
another job sharing it.

**Phase 10 also set `nio_tasks_per_group = 1`** in `run/namelist.input` (quilting on).
Output is bit-identical to the unquilted arm across 78 paired history files. The gain
scales with write *frequency*: -9.95% wall at 11 writes/600 steps, -1.16% at 2 writes.
**Launching now needs one extra MPI rank** (total = compute ranks + I/O tasks); keeping the
old rank count silently converts a compute rank into the I/O server. See
`project_docs/results/PHASE10_TRACK_P_RESULTS.md`.

R8 revision 2 records **overall PASS for the declared fixed single-domain scope**:
G1 **CARRIED BY HASH, not re-executed**; G2 PASS; G3 PASS; G4 PASS.
**Overall PASS does not mean no open items.** The packet carries ten residuals;
R9 was NOT APPLIED when this post-application branch record was drafted.
The packet and report are `diagnostics/rrtmg_residency_merge/r8/rrtmg_residency_result_reference.json`
and `diagnostics/rrtmg_residency_merge/r8/R8_AUDIT.md`, SHA-256 respectively
`81aee23fa2cae98a482025ec3538a231b4f6eafad5109a3dc87e0eef43a078ed` and
`5caf28d90e64c43c0af20060a933574c269120267ddcb8b9a7cc9b458075dbec`.
The original overall/G2/G3 FAILED verdicts remain in the R8 v1 packet.
The revised final acceptance chain is not established by the retained logs:
`audit_acceptance.v2.txt` has no terminal exit, `verify_acceptance.v2.txt` has
exit 1, and `negative_control_output.v2.txt` is absent. The successful old
acceptance chain accompanies overall FAILED. Human admission must resolve this
record discrepancy; the packet's PASS verdict alone does not resolve it.

G2 closed under the disclosed gate amendment committed as `00db44c` plus job
`5856641`: byte-identical link command, identical host executable sections and
device code; SASS differs only in one temporary-path identifier line per arm.
Whole relink binaries and archive packaging are not byte-identical to the pins.
G3 adds `5859459` (`combo_1x2` only), `5859460` (`night`, SW called 20 times per
rank and inert), and `5859444` (combo 400x400x100, 61 steps, traced launches and
nonuniform radiation). This is no Noah or 600-step launch-trace claim and supplies
no new timing samples; the old R7 timings remain untraced.

R5/G3 records whole-model H-vs-G bit-identity for `combo_2x2`, `noah_rrtmg_2x2`
and `null_rad_2x2` at 100x100x100, 20 s. The two radiation fixtures have three
G-only GPU functions (`radiation_driver`, `ozn_time_int`, `ozn_p_int_resident`);
the null control has none (`diagnostics/rrtmg_residency_merge/r5/R5_RESULTS.md`,
sections 1, 2 and 5).

R6 measured sampled device-memory high-water in job `5848760.casper-pbs`:
H 10731 MiB (32.75% of 32768 MiB), G 4971 MiB (15.17%), at 100x100x100, 20 s.
G is lower, opposite to the plan's +161 MiB expectation; this is one run per arm
and whole-card framebuffer occupancy, not an allocation ledger
(`diagnostics/rrtmg_residency_merge/r6/R6_RESULTS.md`, sections 1-2).

R7 job `5848763.casper-pbs` used 400x400x100, 600 steps, four runs per arm per
estimand. Cumulative window-sum changes (steps 4-599) are combo -1.197428% and
noah -1.589886%; both exceed their repeat spans. Both step-median changes are
below the repeat floor: at STEPRA=60 radiation runs on about 9 of the 596
window steps, so that metric does not resolve the cumulative timing effect.
All 16 runs have byte-identical wrfout files across repeats and H/G within each
estimand; combo and noah are separate comparisons. Source:
`diagnostics/rrtmg_residency_merge/r7/results.5848763.casper-pbs.yJbTKd/summary.json`
(`runs[*].score.sum_s`, `estimands.*.step_median`, `matched_400_history_identity`);
the combo window sum is re-derived from the per-run scores.

Ten retained residuals (packet IDs 1, 2, 5-12; detail and future closure in R8):

- 1: G1 numerical evidence is inherited by source hash, not re-executed.
- 2: Stage C's vertical-geometry abort is **accepted and unresolved**, reachable
  unguarded outside the declared fixed single-domain scope. Fatal:
  `phys/module_ra_rrtmg_sw.F:12375`; vertical nesting:
  `share/mediation_integrate.F:678`. Acceptance did not repair the defect.
- 5: R6 magnitude is n=1 per arm, sampled whole-card occupancy without uncertainty;
  all process-accounted peaks are 608 MiB, a blind counter, not equal memory use.
- 6: R7 step medians miss sparse radiation work; the producer omitted the combo
  cumulative aggregate and used a different median window. Reanalysis is separate.
- 7: Merge/carrier and builder admission remain separate; R9 was not applied at
  drafting, and CONFIG_SHA still prevents build admission after tree repinning.
- 8: Earlier timing submission refusal is retained; its approximate duration is
  attributed, with final scheduler accounting unavailable.
- 9: Actual alternating H/G timing order differs from the prescribed balanced
  crossover; drift and order effects remain unbalanced.
- 10: The gate was amended after the failed grading, then committed unchanged;
  gate history and relink packaging differences remain disclosed provenance limits.
- 11: Trace proof is combo/61 steps only; the node guard is a name-pattern check,
  not a known-node inventory. Trace timings are excluded.
- 12: The historical combo job's claimed night scope was false; the corrected
  scope and original harness are retained. Final PBS accounting is not retained.

Historical landmarks: `02d6e63` slab land surface, `ae17b88` RRTMG step 18
(cloud-overlap modes + both McICA RNGs), `fa63eca`/`a099ba8` RRTMG SW/LW driver staging.
The step 6a–6c g-point work was reverted at `88e2a82` — see
`phase0/SESSION_2026-08-05_HANDOFF.md` §29 before re-attempting it.

The phase-13 Casper V100 picture this file used to lead with — 19.75 -> 1.155 s/step on the
same case, with radiation then 55.6% of a 27-step window — is superseded by section 0 above.
It remains the correct account of *that* tree on *that* machine.

---

## 1. Environment

**Derecho, A100 — the machine the current numbers come from.**

```bash
module purge
module load ncarenv/25.10 nvhpc/25.9 openmpi/5.0.9 netcdf/4.9.3
export NETCDF_classic=1
export WRFIO_NCD_LARGE_FILE_SUPPORT=1
export LD_LIBRARY_PATH="$NETCDF/lib64:$NETCDF/lib:${LD_LIBRARY_PATH:-}"
export WRF_GPU_ARCH=a100        # selects cc80 / -tp=zen3 in arch/configure.defaults
export OMP_NUM_THREADS=1
export NVCOMPILER_ACC_POOL_THRESHOLD=100   # required at 1 km, neutral elsewhere; see 4e
ulimit -s unlimited
```

**Casper, V100 — the machine the port was developed on.**

```bash
module purge
module load ncarenv/25.10 nvhpc/25.9 openmpi/5.0.8 netcdf/4.9.3
export NETCDF_classic=1
export WRF_GPU_ARCH=v100        # selects cc70 flags in arch/configure.defaults
ulimit -s unlimited
```

The full Derecho environment, including the `unset`s that stop a stray profiling variable from
silently changing a timing run, is `real_case_multires_derecho_build/environment.sh`; every arm's
`environment.sh` is a **symlink** to it (edit the target; `sed -i` on a link replaces it with a
copy). Source that file rather than retyping it.

**GPU architecture and the CUDA pin.** Both targets must pin the CUDA version:
`-gpu=cuda12.9,cc80,lineinfo,mem:managed` on A100, `-gpu=cuda12.9,cc70,lineinfo,mem:managed` on
V100. **CUDA 13 dropped cc70 support** — if the compile dies with an unsupported-arch error
after an nvhpc upgrade, that is why. On A100 the pin exists for a different reason: nvhpc/25.9
defaults to CUDA 13.0, which is newer than the Derecho driver is guaranteed to support and would
also move the toolkit away from the V100 reference. `-tp` takes a single value — `zen3` for the
Derecho Milan hosts, `skylake` for the Casper V100 nodes.

`nvhpc/25.9` is the same physical install on both machines (shared GLADE path), so the compiler
is not a variable between them. The MPI and netcdf builds are machine-native and are.

For Casper's L40 nodes, select `export WRF_GPU_ARCH=l40` in the build environment.
This uses `-gpu=cuda12.9,cc89,lineinfo,mem:managed` and `-tp=znver4` for the L40 GPU
and AMD Zen 4 host CPU. OpenACC and single precision remain enabled. NVHPC can
generate this code on a CPU node; a GPU allocation is needed for execution.
Use a separate, clean build when changing architectures, and use `em_real` as the
compile target for the supplied real case. The `phase13_real_case_1/` scripts
explicitly select V100. The separate [L40 case](phase13_real_case_1_l40/README.md)
provides `build_l40.pbs` to compile on an L40 node and `run_l40.pbs` to run with
one L40 plus one I/O rank. L40 execution has not yet been validated for this model.

**Managed memory is load-bearing.** The build uses `-gpu=mem:managed`; all WRF state lives in
managed allocations and host↔device movement is by page fault. Unported (host) physics simply
works — it faults pages back. Do not add `!$acc declare create` to data the host also writes
between kernels: that creates a *second*, separate device copy and the kernel reads stale data
(this exact bug produced `CUDA_ERROR_LAUNCH_FAILED` in the LW port).

## 2. Configure

```bash
./configure          # choose 86 (NVHPC OpenACC GPU, dmpar), nesting 1
```

The NVHPC OpenACC GPU menu entry (currently option 86 for dmpar) emits a GPU TARGET
SWITCH into `configure.wrf` that reads `WRF_GPU_ARCH` at build time
(`a100` | `v100` | `l40` | `portable`, **default `v100`**). The menu label lists
A100/V100/L40; choose the GPU with the environment variable. The `portable` option
retains its generic CPU target and combined cc70/cc80 device code for V100/A100.

Since the commit that added this section, everything that used to need hand-patching after
`./configure` is generated automatically (the switch block lives in `arch/configure.defaults`;
the netcdf `lib64` path and the `-lnetcdf` detection fix live in `arch/Config.pl` and
`configure`). After any configure, verify rather than patch:

```bash
grep -c 'WRF_GPU_ARCH' configure.wrf          # >0: switch block present
grep 'lnetcdff -lnetcdf' configure.wrf        # BOTH libraries on the link line
```

If either check fails on a future WRF version bump, the reference is
`phase0/configure.wrf.known-good-v100`. `external/io_netcdf/makefile` carries its own
`-L$(NETCDFPATH)/lib64` in-tree.

## 3. Build

```bash
./compile -j 1 em_les > compile.log 2>&1
```

**`-j 1` is mandatory for a full build.** WRF's build races on `.mod` files at `-j > 1`
(`NVFORTRAN-F-0004-Unable to open MODULE file ...`). Incremental single-file rebuilds are safe
to run in parallel with nothing.

### 3a. VERIFYING the build — rc=0 is NOT a build check

Three independent things have each produced a "successful" build that was broken:

1. **The makefile swallows NVVM backend failures** (`Error 2 (ignored)`), so `./compile`
   returns 0 with no object produced. An NVVM failure is neither an `NVFORTRAN-S-` nor `-F-`
   diagnostic, so grepping severities also misses it.
2. **The build passes `-w`**, which hides warnings that matter — e.g. `NVFORTRAN-W-1054`
   (module variable used in an acc routine without `declare create`), which means the device
   code reads garbage while compiling "clean".
3. **A partial link can still produce an exe** — a wrf.exe ~6 MB smaller than usual came from
   a `libwrflib.a` missing the entire phys directory.

So after every build, check ALL of:

```bash
grep -cE 'NVVM|nvvmCompileProgram|Error 2 \(ignored\)' compile.log   # MUST be 0
ls -l phys/module_ra_rrtmg_sw.o phys/module_ra_rrtmg_lw.o           # objects EXIST
ls -l main/wrf.exe main/ideal.exe                                    # exes exist; wrf.exe ~78 MB
```

For any change to an OpenACC file, also recompile that one file by hand **without `-w`** and
require zero `NVFORTRAN-W` (the command line is in `phase0/SESSION_2026-08-05_HANDOFF.md` §5).

## 4. Running — the two things that silently void a run

### 4a. `LD_LIBRARY_PATH` needs lib64 too

```bash
export LD_LIBRARY_PATH=$NETCDF/lib:$NETCDF/lib64:$LD_LIBRARY_PATH
```

Without `lib64` the exe dies at load with **exit code 127** and no error text in rsl.

### 4b. EVERY multi-rank run must go through `gpu_bind.sh`

```bash
mpiexec -n 4 /path/to/phase0/gpu_bind.sh ./wrf.exe
```

`gpu_bind.sh` is two lines — it maps each MPI rank to its own GPU via
`CUDA_VISIBLE_DEVICES=$OMPI_COMM_WORLD_LOCAL_RANK`. **This build has no internal binding**
(the `acc_set_device_num` block in `module_wrf_top.F` is behind `#ifdef _ACCEL`, which is not
defined), so without the wrapper **all ranks share GPU 0**. Measured cost of forgetting it:
2.8× slower (205.8 vs 72.3 s radiation calls), with `nvidia-smi` showing one GPU at 32 GB and
the rest at 9 MiB. It voided a whole session of measurements once. Check `nvidia-smi` early in
any long run: all GPUs should show similar memory.

### 4c. PBS templates

**Derecho, 4 x A100.** A Derecho GPU job is allocated a **whole 4-GPU node whatever it asks
for**, so any GPU job there holds the node privately — which is why the phase-14/15/16 A/B
measurements are trustworthy without a separate exclusivity check. The working scripts are
`real_case_5km_derecho_4a100/build_a100.pbs` (build, on a CPU node in `cpudev` — nvfortran
emits cc80 without a GPU present) and `run_a100.pbs` (run, in `gpu`). Use them; the sketch is:

```bash
#PBS -A <GPU project code>
#PBS -q gpu
#PBS -l select=1:ncpus=64:mpiprocs=5:ngpus=4
source <case>/environment.sh
cd <rundir>
mpiexec -x NVCOMPILER_ACC_POOL_THRESHOLD -n 5 <case>/gpu_bind_pbs.sh ./wrf.exe   # 4 compute (2x2) + 1 quilting rank
```

On Derecho add `#PBS -l job_priority=premium` (charge factor 1.5) to shorten queue waits; it cannot
be changed with `qalter` once a job is queued.

The quilting rank shares the first compute GPU — it still needs a CUDA context in this
managed-memory build.

**Casper, 4 ranks / 4 V100.**

```bash
#PBS -q casper
#PBS -l select=1:ncpus=16:mpiprocs=4:ngpus=4:mem=300GB:gpu_type=v100_8way
module purge; module load ncarenv/25.10 nvhpc/25.9 openmpi/5.0.8 netcdf/4.9.3
export NETCDF_classic=1
export LD_LIBRARY_PATH=$NETCDF/lib:$NETCDF/lib64:$LD_LIBRARY_PATH
ulimit -s unlimited
cd <rundir>
mpiexec -n 4 <phase0>/gpu_bind.sh ./ideal.exe
mpiexec -n 4 <phase0>/gpu_bind.sh ./wrf.exe
```

Queue notes: CPU-only queues cannot reach the GPU nodes; GPU jobs charge to the GPU project
code. RRTMG runs need `ozone_plev.formatted`, `CAMtr_volume_mixing_ratio*` etc. linked into the
run directory or WRF aborts with `FIO-F-209` before step 1.

### 4d. YSU device malloc heap — SUPERSEDED 2026-09-16 by the YSU scratch pool

**This requirement is gone for binaries built after commit `7e0c0d89f`.** `bl_ysu_col`'s
automatic arrays now live in a pre-allocated, device-resident pool
(`phys/module_ysu_gpu_workspace.F`), so the routine performs **no device allocation at all**:
62/62 reachable `malloc`/`free` sites -> 0/0, verified by disassembling the linked executable.
`NVCOMPILER_ACC_CUDA_HEAPSIZE` no longer needs raising for YSU. Setting it anyway is harmless.

Measured on the 250x250x60 real case, 4xV100, 30 steps, fixed dt=40 s, same node, comparing a
binary WITHOUT the pool against one WITH it and nothing else changed:

| | mean s/step | median | min |
|---|---:|---:|---:|
| before (automatic arrays) | 18.784 | 18.206 | 17.918 |
| after (pooled scratch) | **1.155** | **0.577** | **0.568** |
| | **16.3x** | **31.6x** | **31.5x** |

History (kept because the failure mode is still worth recognising if the pool is ever
bypassed): before the pool, YSU carried ~56 automatic `(kts:kte)` arrays into an
`!$acc routine seq` call chain. NVHPC allocated those from the device malloc heap, default
8 MiB, and exceeding it aborted with

```
Accelerator Fatal Error: cuStreamSynchronize returned error 719
(CUDA_ERROR_LAUNCH_FAILED): Launch failed (often invalid pointer dereference)
```

which names neither YSU nor the heap; the real message appeared only under CUDA-GDB as
`DEVICE FORTRAN AUTO ALLOCATION FAILED (USE NVCOMPILER_ACC_CUDA_HEAPSIZE)`. Raising the CUDA
thread stack did not help. If you ever see error 719 from a PBL kernel again, that is the
mechanism. The old workaround was:

```bash
export NVCOMPILER_ACC_CUDA_HEAPSIZE=${NVCOMPILER_ACC_CUDA_HEAPSIZE:-268435456}   # 256 MiB
```

Two limits of the pool, stated because neither is fixed:
- the host/BEP path passes `islot=1`. That is safe only while OpenMP is disabled
  (`configure.wrf` lines 129-131 commented out). Enabling OMP needs thread-local slots.
- `phys/physics_mmm` is an UNINITIALISED submodule, so the `bl_ysu.F90` half of this change is
  invisible to the root repo and is destroyed by any submodule init/update. The durable copy
  is `patches/ysu_gpu_workspace/` — re-apply it after any submodule operation.

### 4d-old. (the original text, retained above)

Any run of a binary containing an UNPOOLED YSU build MUST set:

```bash
export NVCOMPILER_ACC_CUDA_HEAPSIZE=${NVCOMPILER_ACC_CUDA_HEAPSIZE:-268435456}   # 256 MiB
```

`bl_ysu_col` carries ~56 automatic `(kts:kte)` arrays into an `!$acc routine seq`
call chain, and the wrapper privatises ~28 more per column. NVHPC allocates those
through the **device malloc heap**, whose default is 8 MiB. Exceeding it aborts with:

```
Accelerator Fatal Error: cuStreamSynchronize returned error 719
(CUDA_ERROR_LAUNCH_FAILED): Launch failed (often invalid pointer dereference)
```

which names neither YSU nor the heap. The real message only appears under CUDA-GDB:
`FATAL ERROR: DEVICE FORTRAN AUTO ALLOCATION FAILED (USE NVCOMPILER_ACC_CUDA_HEAPSIZE)`.
Raising the CUDA **thread stack** does not help — 16 KB, 32 KB and 128 KB all failed.

256 MiB was verified sufficient at 201x201x21 on a V100-32GB (`em_tropical_cyclone`,
job 5899848); 64 and 128 MiB failed. It is **one heap per device context, not per
thread**, so the cost is small. The requirement scales with resident threads x
per-thread automatics, so **256 MiB is not established for larger domains** —
if a bigger case dies with error 719, raise this before suspecting the port.

No previously ported scheme needed this: sfclayrev and the others pass scalars into
their per-column routines and carry almost no automatic storage.

### 4e. `NVCOMPILER_ACC_POOL_THRESHOLD` — required at 1 km

Under `-gpu=mem:managed`, `advect_scalar_pd` and `horizontal_diffusion_s` allocate large automatic
scratch arrays on every call. While the NVHPC runtime's memory pool serves them their pages are
already on the GPU; at 1 km on A100 40 GB the run's footprint (~31 GB) is above the pool's default
threshold, so from step 4 the pool returns them to `cuMemAllocManaged`/`cuMemFree` and every
kernel first-touches fresh pages. On the phase-18 HEAD binary (job 7602402):

| threshold | default | 80 | 90 | 95 | 100 | 200 |
|---|---:|---:|---:|---:|---:|---:|
| 1 km ordinary s/step | 3.462 | 1.196 | 1.195 | 1.196 | 1.197 | 3.462 |
| peak GPU memory, GB of 40 | 31.3 | 31.4 | 31.4 | 31.5 | 32.7 | 31.3 |

Output is byte-identical for every value, 200 is silently ignored, 2.5 km gains -0.82% and 5 km
nothing. Production sets **100** in the shared `environment.sh` and forwards it with `mpiexec -x`.
The variable is undocumented; the threshold is a share of device memory, so re-measure on any
other GPU (`real_case_multires_derecho_build/README.md`, "GPU memory pool").

## 5. Correctness gates

```bash
bash phase0/harness/regress_correct.sh <label> <path/to/wrf.exe> <path/to/ideal.exe>
```

Runs six cases: `dry1step dry100 kesshort kessler radshort radcloud` (100³, 4 ranks, bound).
How to read them — **the PASS/FAIL word is not the signal**:

- The four non-radiation cases must reproduce the current reference vector EXACTLY for any
  order-preserving change.
- `radshort`/`radcloud` print FAIL against a stale 1e-6 tolerance regardless; judge them by
  diffing **all ~74 per-field rows against the PREVIOUS step's own gate log**, not against a
  remembered vector (a stale reference vector in the handoff once made a correct change look
  like a regression for a whole step).
- Once a change moves arithmetic onto the device, bit-identity is impossible (FMA contraction);
  the bar becomes magnitude: ~1e-12 relative is noise, near 1e-6 on radiation fields is a
  defect. SWDOWN's agreement with the independent host reference (~1e-5) is the anchor.

**Known blind spots of the gates** (things they cannot catch, learned the hard way):
uniform-surface cases hide per-column scalar bugs (`tbound`); 100³ gives ncol=50, so
launch-shape bugs that need ncol≈200 pass the gates and crash at 400³ — **smoke-test any
launch-shape change at 400³**; and RAINNC is identically zero in some cases, so those paths are
simply not exercised.

### 5a. Noah-MP options that must stay on the CPU path

**VIC surface runoff (`opt_runsrf = 6`) does not work on the GPU and must stay on the CPU path.**
`NoahmpGpuCapable` returns false for it, so every tile with `opt_runsrf = 6` runs host Noah-MP.

Reason: the upstream VIC formula (`RunoffSurfaceVicMod.F90`) is ill-conditioned in single precision.

    RunoffSurface = Inflow*dt - SoilMoistTopMax + SoilMoistTop + SoilMoistTopMax * X**(1+b)
    X = 1 - (WaterDepthInit + Inflow*dt) / WaterDepthMax

`SoilMoistTopMax` and `SoilMoistTop` (water held in the top two soil layers) are ~0.1-0.2 m, while the
runoff they produce is ~4e-8 m per step: the result is the difference of numbers ~10^6 times larger than
itself. One fp32 ULP of a 0.1 m term is 7.45e-9 m, i.e. ~20% of the answer, so any 1-ULP difference in
`X**(1+b)` becomes a 10-100% difference in the runoff. The GPU's `powf` (CUDA) and the host's (nvfortran
x86) differ by 1 ULP in ~6% of inputs, so the GPU cannot reproduce the host VIC runoff, and the port
cannot fix this without changing the science formula (an algebraic rewrite or fp64 for this expression).

Measured (land5km_wet, phase 20):
* one step from identical inputs: GPU-host surface-runoff difference = 33% of the VIC option's own
  effect (median 10% per cell, max 944,004,843 ULP); soil moisture differs in 8,279 columns (121 ULP);
* the differences are unbiased (50.7% GPU > host, mean ~0), occur only in columns with water reaching
  the soil, and are spread over all 12 soil types - the signature of rounding, not of a wrong
  parameter;
* 48 h against the ifort CPU reference: VIC subsurface runoff (UDROFF) error is 2.27x its own 1-ULP
  chaos floor, the only field of any option above 1.26x.

Detail and all other runoff options: README.md "Noah-MP runoff options on land" and
`diagnostics/phase20_noahmp_runoff_20260929/RESULTS.md`.

## 6. Measuring performance

Protocol that survives this cluster's variability:

- **Never compare timings across jobs.** Node-to-node variation once manufactured a convincing
  +9.1% regression that did not exist. Run both binaries **A-B-B-A interleaved in ONE job on
  ONE node**, and read A1-vs-A2 / B1-vs-B2 first — that spread is the noise floor; only a gap
  larger than it is real. Template: `phase0/rad_ab_sw45.pbs`; the phase-18 harness is
  `diagnostics/phase18_full_optimization_20260923/measure/ab/ab_job.pbs` (palindrome, any number of
  `bin:` / `nml:` / `env:` arms, whole-wrfout identity check). Every phase-14/15/16 number in
  section 0 was taken this way; phase 15 action 3's two clean passes both returned 0.17637, a
  repeat span of zero at five decimal places, against an effect of 0.0418.
- **A race can pass a single comparison by luck.** Since phase 16 the comparison set also
  includes **candidate against itself**, and an A-vs-A control so that a null result cannot be
  the test failing to detect anything. That is what caught stage 2b: two runs of the same
  binary differed in 57 variables.
- **`WRF_PROF_SYNC=1` before trusting any per-section timer on an async binary.** It drains the
  device at every clock read. On a binary with zero `async` clauses, drain ON and OFF agree to
  +0.12% on the total, which is what makes the instrumented numbers comparable across the async
  port. `diagnostics/phase16_async_overlap_20260919/STAGE0_RESULTS.md`
- Parse `rsl.out.0000`'s `Timing for main` lines and split ordinary from radiation steps by
  magnitude. Record peak GPU memory per device from `nvidia-smi` — an unbalanced pattern means
  the binding failed.
- `radt` is in **minutes**. At `radt=5` and `dt=40` s, radiation fires every 7.5 steps, which is
  the split used throughout section 0.
- **Size work with time, rank causes with faults.** Phase 13 measured a group accounting for
  55.3% of GPU page faults and got 3.6% of runtime for it. Phase 14 saw the reverse: the five
  ported routines gave up 0.10589 s of their own cost and the step fell 0.15981 s, because the
  host loops had been dragging pages the next kernel dragged back. Page-fault rankings predict
  direction, not magnitude, in either direction.
- **`-Minfo` cannot settle whether a data clause fires.** "implicit copyout(...) [if not already
  present]" is decided at runtime. Only an `NVCOMPILER_ACC_TIME` dump, with the previous binary
  as the control, answers it — that is how phase 14 proved the `rfield`/`rscalar` staging moved
  zero bytes and how phase 15 proved an unbounded `copy` on three `IF(PRESENT(...))` arrays
  never fires.
- **Time every refactor, including "pure enabling" ones.** A bit-identical gate says nothing
  about cost: three enabling commits once stacked into a 2.8× radiation-call regression before
  anything was timed.

Historical reference numbers (Casper, 400³/4 ranks, per radiation call): host everything 87.8 s
→ LW ported 72.9 s → SW ported (`91d9da6`) **68.3 s**; ordinary step ~0.48 s. These predate the
RRTMG column port and the A100 move; section 0 is the current picture.

## 7. Where the detail lives

**Start with phase 18:** `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md`
— the literature survey (§1-9), what was measured (§10-12), the idle-time attribution on the
current binary (§12.5) and every lever measured away. It supersedes the ranking in the older
records below.

**If you are here to make the ordinary step faster**, the standing candidates and everything
already measured away before phase 18 are in `diagnostics/phase16_async_overlap_20260919/` — `RESULTS.md` for
the state, `PLAN.md` for the design, `PROBE_RESULTS.md` for what MPI idle is actually made of,
and `STAGE2B_RESULTS.md` / `stage3/NOTES.md` for the two things not to build speculatively.

**If you are here to make radiation faster**, start with
`diagnostics/rrtmg_a100_changes_20260919/PROFILE_RESULTS.md` (the A100 profile and its two
addenda) and `diagnostics/rrtmg_v100_port_20260917/PLAN.md` with the per-candidate
`candidates/*/RESULTS.md`. Both record what was tried and rejected, with the measurement, so you
do not repeat it. `project_docs/reviews/RRTMG_GPU_DIAGNOSIS.md` is the older structural audit of
the host/device boundary and `phase0/RRTMG_OPTIMIZATION_PLAN.md` the older consolidated plan;
both predate the column port.

**If you are here to port another host routine**, the method is in
`diagnostics/phase15_uvm_attrib_20260918/PORT_RESULTS.md`: profile with Nsight, resolve the
unified-memory fault instruction pointers back to source lines, and port what the faults name.
`diagnostics/phase14_hotspot_20260917/RESULTS.md` and `PORT_REPORT.md` are the same method one
phase earlier.

- `project_docs/reviews/UNIVERSAL_PORT_GATE.md` — what a port must prove before it lands.
- `phase0/SESSION_2026-08-05_HANDOFF.md` — per-phase measurements, every trap with its
  evidence, and §29 on the reverted 6a–6c g-point attempt.
- `phase0/PROJECT_LOG.md` — the whole port history.
- `git log` — each commit message carries its design rationale, its measurement, the repeat
  span it was judged against, and the defects found. That is the primary record; these files
  summarise it.
