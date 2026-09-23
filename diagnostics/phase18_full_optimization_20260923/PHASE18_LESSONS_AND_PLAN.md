# Phase 18 — full optimization: what other GPU ports did, the RRTMG lesson, and what we can do

Branch `phase18_full_optimization`, created 2026-09-23 from `372bc306e` (phase 17 HEAD).
Nothing built or run in this phase yet. This document is the survey and the plan.

Inputs:
* our own measurements — `diagnostics/phase17_surface_driver_port_20260920/SESSION_2026-09-22_PHASE17.md`
  (§2 ledger, §10 RRTMG analysis), `real_case_{5km,2.5km}_derecho_4a100/VERIFICATION.md`,
  `diagnostics/phase16_async_overlap_20260919/{PLAN,RESULTS}.md`;
* a literature/web survey in three strands (WRF ports; other Fortran/C++ models; Python/Julia/JAX/DSL
  models), done by Codex and spot-checked against the primary sources. Raw survey output is in
  `research/codex_*.md`; the primary-source text I checked is in `research/verified_extracts/`.
  §9 says which claims were verified and which rest on the survey alone.

---

## 1. Headline

1. **The largest lever in the literature is not a better GPU kernel. It is not running RRTMG on the
   GPU at all.** MPAS-A's GPU port runs RRTMG on the node's CPU cores, concurrently with the GPU,
   using the model state from one radiation interval earlier ("lagged radiation"). Our GPU node has
   **60 idle Milan cores** (64 minus 4 GPU ranks), the same core type as the CPU reference node.
   From our own measured CPU-reference RRTMG times, those 60 cores would finish a radiation call
   **inside the GPU's between-call window at every resolution** (ratio 0.87 at 5 km, 0.50 at 2.5 km,
   0.14 at 1 km, §5.1). If that holds, radiation is hidden: **−49% on the 5 km mean step** (the GPU
   node goes from 0.85x to ~1.67x a CPU node) and **−41% on the 2.5 km 7-day wall** (0.69x → ~1.17x
   two CPU nodes). It changes the physics (radiation inputs one interval older), so it cannot pass
   the bit-identity gate and needs a physics-envelope gate instead. **This is a decision for you** (§7).
2. **If radiation stays on the GPU, the RRTMG rewrite in phase-17 §10.5 is the right design, and its
   kernel layout already exists in our source tree — as a design reference, not as working GPU
   code (§5.2).** WRF v4.8.0 ships `ra_lw_physics = 24`
   ("fast rrtmg scheme for GPU and MIC", `run/README.namelist:593`), whose LW
   (`phys/module_ra_rrtmg_lwf.F`, CUDA Fortran behind `!#define _ACCEL`, line 26) already runs
   `rtrnmc` over **(column × g-point)** with a `(256, 2)` block and a `70`-wide grid y (= 140 g-points),
   `taumol` over **(column × layer)**, `cldprmc` over **(column × layer × g-point)**, and a separate
   `rtrnadd` reduction kernel (lines 8880, 14998, 15066, 15096). It is compiled out
   (`-DBUILD_RRTMG_FAST=0`, `configure.wrf:246`), and its GPU mode was never finished upstream: the
   2014 commit that added it (`a56e738f6`) says "The GPU mode of operation has not been tested yet". Calibrated against RRTMGP.jl's published A100
   numbers, a rewrite of this kind has a ceiling of roughly **−61% of the radiation call**
   (§4.4) — worth −32% of the 5 km wall, −28% at 2.5 km, −8% at 1 km — against ~−100% of the
   radiation cost for lagged CPU radiation.
3. **Everything else the literature offers is single-digit percent for us, and most of it we have
   already done.** Async queues (ICON: −1.5%; ours: −7.46%), single precision (ICON dycore −8%; WRF
   is already `-r4` and our RRTMG is already `kind_rb = kind(1.0)`), device-resident halos, and the
   fault-driven port are all in place. The two untried ones with measured precedent are **CUDA
   Graphs** (ICON: −5% overall; the `accx_async_begin_capture` / `accx_graph_launch` API is present
   in our NVHPC 25.9, `openacc.h:320–328`) and **`nproc_x = 1` decomposition** (AceCAST: "up to 15%").
4. **Part of the "dead end" is the test case, not the code.** Every source that measured strong
   scaling found it ends when the GPU runs out of work: ICON stops at "about 100 000 grid points per
   GPU"; COSMO saturates near 200 × 200 points per GPU; AceCAST attributes its efficiency loss to
   "underutilization of the GPUs"; NVIDIA's 2019 WRF study was "limited by model size (GPU
   Occupancy)". Our 5 km 4xA100 arm gives each GPU **15,625 columns** — 6x below ICON's saturation
   point. AceCAST's headline 7.8x (4xA100 vs a dual-EPYC node, same physics suite as ours) is at
   **562,500 columns per GPU**. The 1- and 2-GPU arms that phase 17 has not run yet are the
   measurement that separates the two.

---

## 2. Where we stand (measured, 4xA100 unless stated)

| | 5 km (250²×60) | 2.5 km (500²×60) | 1 km (1000²×60) |
| --- | ---: | ---: | ---: |
| columns per GPU | 15,625 | 62,500 | 250,000 |
| ordinary step | 0.14966 s (S2) | 0.41709 s (baseline) | 1.46 → 2.31 s (jump, unexplained) |
| mean step | 0.29216 s (S2) | 0.74141 s (baseline) | 2.75897 s (segment 0) |
| radiation share of wall | 53% | 46% | 14% (first 14 h) |
| RRTMG per column per call | 20.6 µs day / 14.3 µs night (flat across resolutions, §10.2) | | |
| vs CPU reference | CPU node (128 ranks) **1.30x faster** than the baseline binary; GPU/CPU = 0.85x with S2 | 2 CPU nodes (256 ranks) **1.44x faster**; the whole deficit is RRTMG (6.16x) | not yet verified |

Non-radiation work is at parity with the CPU node at 5 km (1.110x of two CPU nodes at 2.5 km).
**The GPU loses on RRTMG alone** — `real_case_2.5km_derecho_4a100/VERIFICATION.md`: RRTMG 9122.7 s
GPU vs 1481.1 s CPU, everything else 12608.9 vs 11355.1 s.

Per-step structure (phase 16, 5 km, radiation off): 3,246 kernel launches per rank per step, of
which 1,104 are halo pack/unpack; before phase 16 the GPU was idle 50.6% of the step (20.6% host,
19.4% MPI, 10.6% launch/sync). Phase 16's async port removed −7.46% of that; the idle budget has not
been re-measured on the current binary.

---

## 3. What the others did

Speedups are quoted with their own baselines; most are not comparable with ours or with each other.

| project | language / model | memory | radiation | headline (their baseline) |
| --- | --- | --- | --- | --- |
| NVIDIA+SSEC WRF 3.6.1 (WS2016, Posey & Ponder) | CUDA physics modules + OpenACC | explicit copies around each module; UM "working towards" | SSEC CUDA RRTMG, 3.4x SW / 4.1x LW vs 20 cores | **whole model 1.05x** — "excessive data transfer between CPU - GPU" |
| NVIDIA OpenACC WRF 3.6.1 (same talk) | OpenACC, 35+ routines, dynamics + 10 schemes | hybrid | RRTM + Dudhia (not RRTMG) | ~1x to 1.33x per node, K80 |
| WRFg (NVIDIA, WS2018 5.1) | OpenACC, WRF 3.7.1, 143,000 modified lines (GTC 2018) | — | `RRTMG_fast (lw,sw) 24` | CONUS 2.5: 1 CPU socket 10 h 42 m; 1 V100 2 h 45 m; 4 V100 41 m |
| NVIDIA/Argonne WRF (WS2019 3.3) | OpenACC | "keep data on GPU for reuse wherever possible" | — | "Scaling above 64 nodes (384 GPUs) limited by model size (GPU Occupancy)" |
| AceCAST / TempoQuest (docs, About_AceCAST.pdf, Abdi slides) | CUDA + OpenACC; RRTMG LW is SSEC CUDA (`../UWisc/RRTMG_LW/rrtmg_lwrad_cuda.cu`) | "runs entirely on GPU", one core per GPU for control and I/O; stack-based allocation (`ulimit -s unlimited`); dimension padding (`ACECAST_ALIGN_OPT_LEVEL`) | tiled by free GPU memory; "Process multiple tiles and columns in a kernel" | Easter1500 (1500²×51, mp6/RRTMG/YSU/Noah, radt=3): 4xA100 **7.8x** a dual-EPYC node, **15.6x** dual Xeon 6248 |
| MPAS-A GPU branch (v6) | OpenACC | explicit | **RRTMG on the CPUs, concurrent, lagged one radiation interval**, separate MPI communicator and partition | "several times faster" 1 V100 vs dual Broadwell |
| MPAS-A v8.3/8.4 | OpenACC dycore | transfers moved to "once per time step" | physics on CPU | — |
| ICON-A (Giorgetta 2022) | OpenACC | explicit deep copy before time loop | PSrad OpenACC port "did not reach any acceptable speedup" → replaced with RTE+RRTMGP (separate GPU kernels, column × spectral) | 6.4x whole, 7.4x radiation, 1 P100 vs 12-core Haswell |
| ICON NWP (GMD 19, 755, 2026) | OpenACC | "all data are copied to the GPU" | ecRad, `(ng, nlev, nproma_sub)` sub-blocked | 5.5x, 8 A100 vs 8 EPYC 7713 sockets. Steps: `-Mstack_arrays` −6.8%, async −1.5%, inlining −1.8%, **CUDA Graphs −5%**, mixed-precision dycore −8%, SP ecRad −0.9% |
| COSMO (MeteoSwiss, operational 2016) | STELLA C++/CUDA dycore + OpenACC physics | resident, `present` | — | saturates near 200×200 points/GPU |
| E3SM SCREAM | C++/Kokkos rewrite, RRTMGP-C++ (YAKL) | explicit Views + deep_copy | radiation every 300 s vs 100 s step | 1.26 SYPD at 3.25 km on Frontier |
| IFS / Loki / CLOUDSC | Fortran → source-to-source (SCC, k-caching) | field_api explicit | ecRad | layout change 1.9x, k-caching alone 0.9x, both **4.0x** (ETH thesis, A100) |
| Pace (FV3 in Python/GT4Py/DaCe) | Python DSL | compiler-managed device arrays | not ported | 3.55x vs 12-core Haswell per node; orchestration alone 10.87 → 5.56 s |
| RRTMGP.jl (CliMA) | Julia/CUDA | device-resident, allocation-free | one thread per column, all columns in one launch, g-loop inside with fused optics/source/transport | 86,400 cols × 63 lay × 480 g on 1 A100: 1.40 s FP32 / 1.92 s FP64 all-sky |
| AER RRTMGPU (2014) = our option 24 | CUDA Fortran LW + OpenACC SW | explicit | "g-points can be run in parallel"; padding to 32; lookup tables removed | radiation 12.18x vs one CPU core; whole WRF 1.70x |
| SC-W 2024 WRF FSBM (Codee, OpenMP offload) | OpenMP target | automatic arrays → preallocated scratch | — | 2.08x vs 16 ranks; **0.956x vs 256 CPU ranks** |

---

## 4. What they do differently from us

### 4.1 Nobody else keeps radiation on the GPU on the critical path without rewriting it

| | radiation strategy | result |
| --- | --- | --- |
| MPAS-A GPU | CPU, concurrent, lagged | hidden by construction |
| ICON-A | abandoned the directive port of PSrad; wrote a GPU-native scheme (RTE+RRTMGP) | 7.4x vs 12 cores |
| AER / WRF option 24, CAS-ESM | CUDA rewrite with g-point parallelism | 12x / 31x vs **one** core |
| AceCAST | SSEC hand-written CUDA RRTMG LW, memory-tiled | LW + SW = 4.0% of the example timer profile (case not stated) |
| SCREAM | rewrite (C++), radiation every 3rd step | — |
| **us** | **directive port of the CPU code structure**: LW `vector_length(1)`, one thread per column, 1,024 columns per launch | **6.16x slower than 256 CPU cores** |

ICON-A's authors describe exactly our situation: the directive port of the CPU radiation code "did
not reach any acceptable speedup. This was attributed to the code and data structures, where the
additional dimension for the spectral resolution plays an important role."

### 4.2 Everyone uses explicit data residency; we use `-gpu=mem:managed`

ICON, COSMO, MPAS v8.4, SCREAM, NIM, AceCAST, RRTMGP.jl and option 24 all manage device data
explicitly. The PSyclone guide warns that managed memory thrashes "especially with Fortran code
containing derived types" when CPU and GPU touch the same pages; an ASPLOS 2024 kernel study
measured 11–24x from replacing managed allocation with explicit allocation. **No source reports a
controlled whole-model managed-vs-explicit comparison on A100.**

For us this lesson is mostly already cashed: phase 15's fault-driven port took −43%, phase 17
closed the remaining named targets (§2 ledger), and a global `mem:separate` conversion was already
found blocked (Noah-MP, 4 ways) and would be WRFg-scale (143,000 lines). **Recommendation: do not
convert globally.** The one managed-memory-specific lever left with precedent is allocation
placement (§4.6).

### 4.3 They fight launch overhead with graphs and fusion; we have 3,246 launches per step

* ICON: CUDA Graphs on soil and turbulence, 3x and 3.5x locally, **−5% overall**, via NVHPC's
  `accx_begin_capture_async` / `accx_graph_launch`. Constraints they list: no CPU work inside the
  captured region, every OpenACC statement in it must be `async`, kernel arguments captured by
  value, so pointer/shape changes need a second graph.
* AceCAST 4.6.0 / 4.6.1: "reducing GPU kernel-launch and synchronization overheads that were
  significant for small per-rank patch sizes"; 4.6.1: "removing per-call allocation overhead" in
  the halo path.
* ArWen (Python/CUDA WRF-class model): cutting scalar readbacks/synchronisations 27.6 → 3.2 per step
  was −9.27%; graphs were measured and deferred (0.29% available).
* NIM, CAM-SE, Pace, COSMO: loop fusion into fewer, larger kernels.

Our position: async is done (phase 16, 524 `async(1)` clauses); halo-pack batching was measured at
≤2.3% of the step and deferred (phase 16 stage 3). **Graphs are untried.** WRF's per-domain arrays
do not swap pointers between steps (no ICON two-time-level issue), which makes the dycore's
acoustic loop and the YSU/sfclay/Noah-MP physics sequence capture candidates, provided no host code
runs inside them. Expected: ≤5% (ICON's number), more at 5 km where launches are a larger share.

### 4.4 Their radiation parallelises over g-points and columns; ours over columns only

Arithmetic density per (column · layer · g-point), FP32 (both WRF and our RRTMG are 4-byte reals):

| | ns per cell | ratio to RRTMGP.jl FP32 |
| --- | ---: | ---: |
| RRTMGP.jl, A100, all-sky FP32 (1.40 s / 86,400 × 63 × 480) | 0.536 | 1.0 |
| ours, day call (20.6 µs / 60 × 252) | 1.362 | 2.54 |
| ours, LW only (14.3 µs / 60 × 140) | 1.702 | **3.18** |
| ours, SW only (6.3 µs / 60 × 112) | 0.938 | 1.75 |

LW is the part furthest from state of the art, consistent with it being the part still at
`vector_length(1)` (SW was already remapped column → lane in the 2026-09 SW work). If both reached
the RRTMGP.jl density, a call would cost ~8.1 µs/column instead of 20.6 (−61%).

**This is an order-of-magnitude ceiling, not a prediction:** RRTMGP's gas optics, g-point sets and
cloud optics differ from RRTMG's, WRF's RRTMG adds layer(s) above the model top, and RRTMGP.jl's
McICA is "statistically but not deterministically reproducible" on the GPU while ours is bit
identical.

Two mappings exist in the literature, and they are different mechanisms:
* **RTE+RRTMGP accel / WRF option 24 / CLAW RRTMGP / ICON:** separate kernels per stage; transport
  over `(col, gpt)` with the layer loop sequential; `(ncol, nlay, ngpt)` work arrays; a separate,
  ordered broadband reduction. Our phase-17 §10.5 plan steps 1–4 are this design.
* **RRTMGP.jl:** one thread per column, all columns in one launch, the g-point loop inside the
  thread with optics, source, transport and flux accumulation fused, no `(nlay × ngpt)`
  intermediates. Needs the 16 `taumol` band routines rewritten to produce one g-point at a time.
  Our phase-17 §10.5 step 5.

The closed "LW mapping path" (memory: `rrtmg-lw-column-port`) moved columns to lanes and kept
parallelism capped at the column count; neither mapping above does that.

### 4.5 They measure on cases that fill the GPU

| source | where strong scaling stops |
| --- | --- |
| ICON NWP | "about 100 000 Grid points per GPUs" |
| COSMO | ~200 × 200 horizontal points per GPU |
| AceCAST 2023 | "GPU efficiency drops are primarily attributed to underutilization of the GPUs" |
| NVIDIA/Argonne 2019 | "limited by model size (GPU Occupancy)" |
| Veros (JAX) | 16 A100 only 3.4x one A100 |
| **ours** | 5 km 4xA100: **15,625** columns/GPU; 2→4 GPUs 1.376x |

Our 2→4 scaling result (phase 16) is what these sources predict at our per-GPU size. AceCAST also
reports that decomposing with `ACECAST_NPROC_X=1` "can reduce overall runtimes by up to 15%"; we run
`nproc_x = 2, nproc_y = 2`.

### 4.6 Scratch and automatic arrays are allocated deliberately

* ICON: `-Mstack_arrays` −6.8% of GPU runtime, because OpenACC code still allocates the CPU
  automatic arrays "even if never used on the CPU".
* AceCAST: "stack-based allocation in performance-critical code paths"; requires `ulimit -s unlimited`.
* ECMWF/Loki: "pre-allocate all temporaries before GPU kernel launch"; SC-W 2024 FSBM and the
  NOAA Thompson/GF port found automatic arrays serialising allocations.

Counter-evidence from our own data: phase 17's CPU sampling refuted the automatic-array hypothesis
for `surface_driver` (its 46 automatic arrays "cost nothing measurable"). Under `mem:managed` a heap
automatic array is a managed allocation; `-Mstack_arrays` moves them to the host stack, which a
device kernel cannot see without a data clause. **The flag can therefore help, do nothing, or add
implicit copies; only an A/B answers it.** It is a one-line build change, so it is worth one A/B.

### 4.7 Verification: tolerance envelopes, with bit identity kept for kernels

AceCAST validates against two CPU baselines within "a specific range" plus bit-for-bit regression
tests; its 2023 talk brackets GPU differences with CPU `-O0` vs `-O3`. ICON uses probtest (perturbed
ensembles), Pace 10⁻¹⁴ relative, ICON-EXCLAIM 10⁻¹². HOMMEXX keeps a separate correctness build with
FMA off. Our gate — literal bit identity against the previous binary — is stricter than any of them.
It stays right for layout/scheduling changes; it cannot judge a change of algorithm (lagged
radiation, option 24, precision). For those we already have the machinery: the 7-day
`VERIFICATION.md` comparison against the 128/256-rank CPU references.

---

## 5. What we can do — candidates

Estimates are arithmetic from our measured numbers; none is measured yet.

### 5.1 R-LAG: RRTMG on the host cores, concurrent and lagged (MPAS-A design)

Assumption to test first: CPU RRTMG time scales linearly in cores from the reference nodes to the
60 free cores of a GPU node (same EPYC 7763 cores; the GPU node is single socket, so half the memory
bandwidth per node — the main risk).

| | 5 km | 2.5 km | 1 km |
| --- | ---: | ---: | ---: |
| CPU RRTMG per call, reference | 0.48640 s on 128 ranks | 0.73468 s on 256 ranks | (scaled from 2.5 km) |
| core-seconds per column per call | 0.996 ms | 0.752 ms | 0.752 ms (assumed) |
| projected on 60 cores | 1.038 s | 3.13 s | 12.5 s |
| GPU non-radiation time per radiation interval | 8 × 0.14966 = 1.197 s | 15 × 0.41709 = 6.26 s | 37.5 × 2.31 = 86.6 s |
| **fits?** (ratio) | yes (0.87) | yes (0.50) | yes (0.14) |
| projected effect | mean step 0.29216 → ~0.150 s (**−49%**); GPU node 0.85x → ~1.67x a CPU node | wall 22,420 → ~13,300 s (**−41%**); 0.69x → ~1.17x two CPU nodes | −14% |

Not counted: the host copy of the radiation inputs and outputs (per GPU at 2.5 km, ~62,500 columns ×
60 levels × ~10 fields × 4 B ≈ 150 MB each way per call, a few ms at PCIe rates), and the CPU cost
of `radiation_driver`'s preparation code if it stays on the host.

Physics change: WRF already holds radiative tendencies fixed for `radt` (5 min); lagging makes them
come from a state 5 min older. A smaller lag is possible (start the CPU call at step *n*, apply at
step *n* + *k* where *k* is the number of steps the CPU needs — 7 of 8 at 5 km, ~8 of 15 at 2.5 km).

**It is a run-time option, not a replacement.** A new `&physics` switch (working name
`ra_lag_opt`, one value for all domains; Registry `rconfig` entry): `0` (default) keeps today's
synchronous GPU RRTMG, bit identical to the current binary, so every existing gate and arm is
unaffected; `1` runs RRTMG on the host cores, concurrent and lagged. The same binary serves both, and
an A/B between the two settings is a namelist change. (Registry trap from memory: editing
`Registry.EM_COMMON` does not retrigger the registry build and `ar` then drops `share/`; the build
must be clean.)

**Which cores run it.** Today each of the 4 GPU ranks is bound to one core
(`run_7day.pbs:115`, `mpiexec --bind-to core --map-by slot -n 4`) and the build has OpenMP off
(`configure.wrf:129–131`), so all host work runs on 4 cores and 60 cores idle. R-LAG uses those 60:
* in design (b), each GPU rank is bound to 16 cores instead of 1 (`--map-by slot:PE=16 --bind-to core`
  or the equivalent `ppr:4:node:pe=16`), keeps 1 core for launching GPU work, and runs RRTMG on the
  other 15 with an OpenMP team over WRF tiles. 4 ranks x 15 threads = 60 cores. The 1-GPU arm has
  63 cores for its one rank. OpenMP only needs to be enabled for the host RRTMG copy and its driver,
  not for the whole model (the whole-model OpenMP path carries the YSU pool slot-1 race documented in
  `diagnostics/ysu_p1b_20260916/REPORT.md:24`).
* in design (a), the 60 cores become 60 extra MPI ranks that do nothing but radiation.
Either way RRTMG is not limited to the 4 GPU-driving cores.

Implementation shape, two options:
* **(a) MPAS-style:** separate CPU MPI ranks for radiation, own decomposition, state/tendency exchange
  every radiation interval. Most general, largest change (second communicator, second partition,
  two log streams).
* **(b) in-rank:** each GPU rank snapshots the radiation inputs into non-managed host buffers, and a
  host thread team (15 cores per GPU rank) runs a host-compiled copy of RRTMG over WRF tiles while
  the master thread keeps launching GPU work. Needs a second, `-acc`-free build of the RRTMG modules
  under renamed module names (the Noah-MP `NoahmpGpu*` rename is the precedent) and a join point.

Gate: not bit identical by design. 7-day run against the CPU reference with the existing
`VERIFICATION.md` metrics; accept if T2/Q2/PSFC/GLW/SWDOWN/OLR errors are not worse than the
current GPU arm's.

### 5.2 R-LW: RRTMG LW rewrite, bit-identity capable (phase-17 §10.5, now with a template)

Phase-17 §10.5 steps 1–5 stand. Changes from this survey:
* **Status of option 24 (RRTMG-fast) — its GPU path is unfinished.** Git history of
  `phys/module_ra_rrtmg_{lwf,swf}.F` (27 commits):
  - `a56e738f6` (2014-12-20) added it as an experimental option ("added as separate experimental
    versions for time being"). The commit message: "They are
    correct but not bit for bit with the '4' versions"; "The GPU mode of operation has not been
    tested yet; this is AER's responsibility"; "The CPU mode of operation is not currently faster on
    CPU than the '4' versions".
  - 2015: the last commits that touch the GPU code. `73949ec29` "a couple of minor changes for the GPU
    parts"; `545feaa4e` says the "PGI accelerator" configure options "have fallen out of repair" and
    applies a quick fix. The remaining 21 commits (2015–2026) are science fixes shared with option 4
    (two, `09fc55229` and `506c0e16e`, carry the change into the GPU branch's `#ifndef _ACCEL`
    guards and `!$acc copyout` lists) and a 2018 GNU-compiler workaround (`17b5ac406`); none enables
    or tests the GPU mode.
  - WRF v4.2 release notes (2020): FAST and KIAPS are no longer compiled by default because "These
    codes break the GNU compiler (v6.3.0 through v8.*)".
  - The GPU path needs `_ACCEL`, which is a global macro. Our own audit
    (`diagnostics/microphysics_1_4_6_24/ARCHITECTURE_AUDIT.md:74–84`) found it also swaps in the old
    WSM5 accelerator source, drops arguments from the microphysics driver, and changes WSM3 and
    `main/module_wrf_top.F`: "It must not be used for this port."
  Porting option 4 instead of option 24 therefore still stands: option 24 is not bit-for-bit with
  option 4, its GPU mode was never validated, and it is K20-era CUDA Fortran with its own device
  arrays next to our `mem:managed` data. **I withdraw the "build option 24 as-is" step** from the
  first version of this document. Option 24 is used only as a reading reference for kernel
  boundaries and launch geometry.
* Steps 1–4 copy option 24's kernel boundaries and launch geometry; the arithmetic stays option 4's,
  which keeps bit identity reachable (phase-17 §10.6: exact under `-Mnofma -Kieee`, normal flags to
  be measured; no reduction trees, ordered band → g-point sum).
* Ceiling: −61% of the radiation call (§4.4) = −32% (5 km), −28% (2.5 km), −8% (1 km) of wall.
* **If R-LAG is adopted, R-LW's value at 5 and 2.5 km drops to what radiation would still cost on the
  critical path** (the host copy only). It then matters only for runs where the CPU cannot keep up,
  or if you keep the bit-identity requirement for production.

### 5.3 G-GRAPH: CUDA Graphs for the repeated physics and acoustic sequences

NVHPC 25.9 provides `accx_async_begin_capture`, `accx_async_end_capture`, `accx_graph_launch` (C
API, `openacc.h:320–328`; Fortran needs an `ISO_C_BINDING` interface — same recipe as the
`cudaMemPrefetchAsync` binding). Candidates: the acoustic small-step loop, the YSU + sfclay + Noah-MP
sequence. Precondition: no host statement inside the captured region under the current async port.
Expected ≤5% (ICON). Expected bit identical (same kernels, same order); verify with the harness.

### 5.4 D-NPX: `nproc_x = 1, nproc_y = 4`

Namelist only. AceCAST: up to −15%. Our halo pack for north/south faces is contiguous in `i`; with
`nproc_x = 1` there are no east/west faces. Total halo bytes per rank rise (250-wide faces instead of
125), so the sign has to be measured. Bit identity across decompositions is not guaranteed; compare
the wrfout against the 2 × 2 run.

### 5.5 A-STACK: `-Mstack_arrays`

One flag. ICON −6.8%. Our own phase-17 evidence points to null (§4.6). One A/B.

### 5.6 Case size (not an optimization — a measurement)

Run the missing 1- and 2-GPU arms (phase-17 handover item 4). 5 km on 1 A100 is 62,500 columns per
GPU; comparing it with 2.5 km on 4 A100 (also 62,500 per GPU) separates per-GPU load from
resolution. Report GPU-node vs CPU-node at matched per-GPU load before calling the port a dead end.

### 5.7 The non-radiation track

At 1 km radiation is 14% of wall, so the non-radiation step is the lever there; at 5 and 2.5 km it
is what remains once radiation is off the critical path. In order:

1. **N1 — the 1 km step-time jump.** Both 1 km segments run ~1.46 s/step for a few steps, then
   2.31 s (cold start) or 3.64 s (restart); probe 7578814 showed it is deterministic and that GPU
   memory is not full (29.8 of 40 GB). Returning to 1.46 s would be −37% (cold) / −60% (restart) of
   the 1 km ordinary step — larger than any other non-radiation item. Next step is the one phase 17
   named: an nsys trace of steps 1–12 (kernel times and UVM migrations) around the jump. Measurement
   only.
2. **N2 — re-measure the per-step idle budget on the current binary.** The 50.6% GPU-idle figure
   (20.6% host, 19.4% MPI, 10.6% launch/sync) is from before phase 16's async port and phase 17's
   S2. N3–N6 are ranked by guesses until this exists. One nsys job, 5 km and 2.5 km.
3. **N3 — G-GRAPH** (§5.3), ≤5% on precedent; the only launch-overhead lever not yet tried.
4. **N4 — D-NPX** (§5.4) and **N5 — A-STACK** (§5.5): zero code, one A/B each.
5. **N6 — YSU kernel restructuring.** Phase 16 measured YSU at 22.7% of kernel time with a 2% SM
   issue rate (per-thread state in `bl_ysu_col`, inside the `phys/physics_mmm` submodule). The YSU
   scratch-pool work (P1b, `diagnostics/ysu_p1b_20260916`) already removed the per-column heap
   allocation; the kernel body is unchanged. Precedent for the body: SSEC YSU cut temporaries
   68 → 14 by scalarization (GMD 8, 2977); IFS/CLOUDSC gained 4.0x from layout + k-caching together
   and 0.9x from k-caching alone. Re-measure its share first (N2); phase 16 recorded it as not
   bit-identical and needing its own correctness envelope.
6. **N7 — the case-size arms** (§5.6), which decide how much of the remaining gap is per-GPU load.
7. **N8 — transpose the YSU scratch pool to column-fastest.** The P1b pool stores all 57 pooled
   column arrays slot-last, `ws_*(k, islot)` (`phys/physics_mmm/bl_ysu.F90:667–717`), while one GPU
   thread owns one slot. Adjacent threads therefore touch addresses one column (60 levels) apart, so
   every pooled load or store is uncoalesced. Column-fastest `ws_*(islot, k)` is the layout
   RRTMGP.jl uses for its scratch (their release notes: −25–36% LW time), the one our own SW port
   won with (SW pool transpose, part of the −49.9% radiation-call commit `6e5f84369`), and CLOUDSC's
   "changed array order only" row (1.9x, survey-only). Storage change only, same arithmetic in the
   same order: expected bit identical. `physics_mmm` is a submodule, so it is carried as a patch
   file. Not measured; YSU's share of the step has to come from N2 first.
8. **N9 — fuse adjacent small dycore loops** into one `parallel` region (ICON "fusing adjacent
   similar loops"; COSMO "fused some imperfectly nested loops"; NCAR WSM5 loops "jammed into a single
   large loop", 1.67x). This attacks the same launch overhead as N3 plus the intermediate arrays;
   do N3 first and fuse where a graph cannot be used. Fusion can move FMA contraction across the old
   kernel boundary (the `lw_seq` lesson), so identity must be measured, not assumed.
9. **N10 — run independent kernels on separate async queues** to fill the GPU at small patch sizes
   (ICON runs its soil tiles concurrently on different queues). Candidates are per-species scalar
   advection and independent physics pieces. Queue discipline has to follow the phase-16 stage-2b
   lesson (streams under `acc wait` do not serialise the way the directives suggest).
10. **N11 — batch host readbacks and synchronisations.** ArWen (survey-only) went 27.6 → 3.2 scalar
    readbacks/syncs per step for −9.27%. Count ours in the N2 trace: device-to-host scalar copies,
    `acc wait` points, and the adaptive-dt CFL reduction path (`adapt_timestep_em.F` has no
    directives; `wrf_dm_maxtile_real` at line 257).

Already tried and closed for the ordinary step (do not repeat): halo/compute overlap (phase 16
stage 1e, correct but +1.54% slower), halo-pack batching (≤2.3%), Noah-MP address-arithmetic
reduction (−37% of instructions bought 1.7%), further fault-driven host-loop porting (phase 17
ledger), `cudaMemPrefetchAsync` (+0.315%), single precision (already FP32).

### 5.8 Considered and not recommended

| idea | why not |
| --- | --- |
| global `mem:managed` → explicit data | blocked 4 ways (Noah-MP), WRFg-scale effort, no controlled evidence of the payoff for us after phase 15 |
| single precision | already FP32 (`RWORDSIZE = 4`, RRTMG `kind_rb = kind(1.0)`) |
| rewrite in Python/Julia/DSL (Pace, ICON4Py, RRTMGP.jl) | their gains came from fusion, layout and orchestration that we can apply in Fortran; Pace's 3.55x is against a 12-core CPU; a rewrite loses WRF's physics coverage |
| halo-pack batching | measured ≤2.3% of step (phase 16 stage 3) |
| more fault-driven host-loop porting | phase 17 closed it on measurement (§2 ledger) |
| replace RRTMG with RRTMGP | WRF v4.8.0 has no RRTMGP option (0 matches in Registry/README.namelist); a new physics option, not an optimization |
| build option 24 (RRTMG-fast) as-is | GPU mode never tested upstream; `_ACCEL` changes unrelated code (§5.2) |
| benchmark against AceCAST directly | declined (2026-09-23) |

---

## 6. Ranking

| # | candidate | expected on 5 km mean step | effort | bit identical | evidence |
| --- | --- | ---: | --- | --- | --- |
| 1 | R-LAG | −49% (if CPU fits, §5.1) | large | **no** | MPAS-A design; our CPU timings |
| 2 | R-LW | up to −32% | large | yes (gated) | option 24 kernel layout (reference only), RTE+RRTMGP, ICON-A, RRTMGP.jl |
| 3 | G-GRAPH | ≤ −5% | medium | yes | ICON |
| 4 | D-NPX | ± up to 15% | none | compare | AceCAST |
| 5 | A-STACK | 0 to −7% | none | yes | ICON; our own counter-evidence |
| 6 | N8 YSU pool transpose | not estimated (needs N2) | small | expected yes | our SW pool transpose, RRTMGP.jl, CLOUDSC |
| 7 | N9 loop fusion / N10 multi-queue / N11 readback batching | not estimated (needs N2) | medium | measure | ICON, COSMO, NCAR WSM5, ArWen |
| — | case-size arms | reframes the result | runs only | — | ICON, COSMO, AceCAST, NVIDIA 2019 |

R-LAG and R-LW overlap: both remove radiation from the critical path. R-LAG removes more and
changes physics; R-LW removes less and can stay bit identical.

---

## 7. Decisions for you

1. **Decided 2026-09-23: R-LAG is built as a namelist option** (`ra_lag_opt`, default 0 = current
   bit-identical behaviour; §5.1). Whether production arms use `1` is decided after its 7-day
   CPU-reference verification.
2. **(a) MPAS-style separate radiation ranks or (b) in-rank host threads.** Both use all 60 free
   cores (§5.1). My recommendation is (b): it keeps WRF's decomposition and I/O unchanged and reuses
   the WRF tile loop that RRTMG already supports on the host.
3. **Decided 2026-09-23: no AceCAST comparison.**

---

## 8. Phase 18 order

1. **Feasibility measurement for R-LAG (no code change):** run the existing CPU build's RRTMG on
   60 ranks of one Derecho GPU node (5 km case, radiation on), read RRTMG time per call. Pass if
   ≤ 1.197 s (5 km window). This single job tests the assumption everything in §5.1 rests on.
2. N1 (1 km jump nsys trace) and N2 (idle budget on the current binary, including the N11
   readback/sync count). Measurement only. N2 sets the value of N8, N3 and N9.
3. N8: YSU scratch-pool transpose to column-fastest (patch file for the `physics_mmm` submodule),
   A/B with the palindrome harness; expected bit identical.
4. N4/N5: D-NPX and A-STACK A/Bs with the phase-17 palindrome harness
   (`patches/phase17_candidates/ab_job.pbs`). Zero code, one job each.
5. If step 1 passes: R-LAG design (b) behind `ra_lag_opt`. If it fails: R-LW steps 1–4.
6. N3 G-GRAPH on the acoustic loop and the YSU/sfclay/Noah-MP sequence; then N9 loop fusion where a
   graph cannot be used; N10 multi-queue and N11 readback batching if N2 shows the idle time for them;
   N6 (YSU kernel body) if N2 still ranks YSU high after N8.
7. The 1- and 2-GPU arms at matched per-GPU load (phase-17 handover), on whichever binary is current.

---

## 9. Sources and what was verified

**Verified by reading the primary text** (extracts in `research/verified_extracts/`):

| claim | source |
| --- | --- |
| WS2016 talk: whole-model 1.05x, WSM6 + RRTMG on K80, "excessive data transfer"; OpenACC ~1x–1.33x per node | [Posey & Ponder, WS2016 4.4](https://www2.mmm.ucar.edu/wrf/users/workshops/WS2016/oral_presentations/4.4.pdf) |
| AceCAST: CUDA + OpenACC; one MPI rank per GPU; NCCL option; timers; `ACECAST_NPROC_X=1` "up to 15%"; alignment option; RRTMG memory tiling; SSEC CUDA LW path; launch/sync reduction 4.6.x; stack allocation; verification method | [AceCAST docs](https://acecast-docs.readthedocs.io/en/latest/) — Releases, AdvancedTopics, RunningAcecast, CommonIssues, Verification pages |
| AceCAST 7.8x / 15.6x Easter1500 single node, physics list, "one core per GPU for job control and IO" | [About_AceCAST.pdf](https://acecast-docs.readthedocs.io/en/latest/_static/About_AceCAST.pdf) |
| AceCAST 2023: "underutilization of the GPUs", 2x EPYC 7713 CPU nodes | [AceCAST-WRFMPAS2023.pdf](https://acecast-docs.readthedocs.io/en/latest/_static/AceCAST-WRFMPAS2023.pdf) |
| TempoQuest: "Process multiple tiles and columns in a kernel", radiation off, single precision, ~5x 4 P100 | [Abdi, CISL slides](https://www.cisl.ucar.edu/sites/default/files/2021-10/Abdi-Acceleration%20of%20WRF%20on%20the%20GPU.pdf) |
| WRFg timings, `RRTMG_fast (lw,sw) 24` | [WS2018 5.1](https://www2.mmm.ucar.edu/wrf/site_linked_files/workshops/slides/2018/5.1.pdf) |
| "keep data on GPU", "limited by model size (GPU Occupancy)" | [WS2019 3.3](https://www2.mmm.ucar.edu/wrf/users/workshops/WS2019/oral_presentations/3.3.pdf) |
| MPAS-A lagged radiation on CPUs, separate communicators and partitions | [MPAS GPU docs](https://mpas-dev.github.io/atmosphere/OpenACC/lagged_radiation.html), [running](https://mpas-dev.github.io/atmosphere/OpenACC/running.html) |
| ICON NWP: `-Mstack_arrays` −6.8%, async −1.5%, CUDA Graphs −5% (3x/3.5x local), mixed precision −8%, 5.5x, ~100,000 points/GPU scaling limit | [GMD 19, 755 (2026)](https://gmd.copernicus.org/articles/19/755/2026/) §6 |
| ICON-A: PSrad "did not reach any acceptable speedup" → RTE+RRTMGP GPU kernels; 7.4x radiation | [GMD 15, 6985 (2022)](https://gmd.copernicus.org/articles/15/6985/2022/) and its discussion |
| RRTMGP.jl: one thread per column, column-first buffers, A100 timings table | [RRTMGP.jl GPU guide](https://clima.github.io/RRTMGP.jl/dev/howto/gpu/) |
| SC-W 2024 FSBM: 2.08x vs 16 ranks, automatic arrays removed for `collapse(3)` | [arXiv 2409.07232](https://arxiv.org/abs/2409.07232) |
| Derecho GPU node: 1 × 64-core Milan, 4 A100 40 GB | [NCAR Derecho docs](https://ncar-hpc-docs.readthedocs.io/en/latest/compute-systems/derecho/) |
| option 24 kernel geometry; `BUILD_RRTMG_FAST=0`; RRTMG `kind_rb = kind(1.0)`; `RWORDSIZE = 4`; NVHPC `accx_*` graph API | local files, line numbers quoted in the text |

**From the Codex survey only, not re-read by me** (treat as leads; each carries its source link in
`research/codex_*.md`): CLOUDSC thesis 1.9x / 0.9x / 4.0x; ASPLOS 2024 managed-vs-explicit 11–24x;
ArWen 27.6 → 3.2 syncs/step; CAM-SE derived-type removal 1.13x; SSEC YSU/WSM5/WSM6 details; AER
RRTMGPU poster numbers (the poster URL returned HTML, not a PDF, when I fetched it); COSMO 200 × 200
saturation; SCREAM host-buffer penalty; Pace table values; Oceananigans; GRIST; NICAM; NIM.
