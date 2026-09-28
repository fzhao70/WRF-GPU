# Phase 18 — full optimization: what other GPU ports did, the RRTMG lesson, and what we can do

Branch `phase18_full_optimization`, created 2026-09-23 from `372bc306e` (phase 17 HEAD).
The survey and the plan (§1–§9), written before anything ran. **Results measured since are in §10**;
where §1–§9 and §10 disagree, §10 is the measured one.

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

1. ~~**Decided 2026-09-23: R-LAG is built as a namelist option** (`ra_lag_opt`, default 0 = current
   bit-identical behaviour; §5.1). Whether production arms use `1` is decided after its 7-day
   CPU-reference verification.~~ **STOPPED 2026-09-26 by the project owner** on the §12.2
   measurement (net loss at 5 km). `ra_lag_opt` was never implemented; nothing is in the repository.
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

---

## 10. Results so far (2026-09-23)

All work runs in isolated track trees (`infra/`, `base/`, `tracks/`); the repository working tree and
the production build `real_case_multires_derecho_build/` are untouched. Frozen baseline binary:
phase-17 `bin_S2`, sha256 `d417be8d` (= phase-18 HEAD model source).

| item | result | record |
| --- | --- | --- |
| Cloud bias vs the reference | **The WRF version, not the port.** 4.7.0som → 4.8.0 alone (same ifort, same namelist): QCLOUD +55.1%, QRAIN +362%, CLDFRA +24.5%. Compiler ifort → nvfortran +0.79% QCLOUD; our port +0.61%. The VERIFICATION.md statement "the WRF version is not the cause" is wrong. | `cloud_bias/RESULT.md` |
| R-LAG, host RRTMG cost | Per call, 5 km, 128 CPU ranks: ifort pristine 0.480 s, **nvfortran pristine 0.525 s**, our GPU-restructured source on CPU 1.324 s. **The host copy must be the upstream source.** | `RLAG_FEASIBILITY.md` |
| R-LAG, 60 cores of one GPU node (§8 step 1) | **1.089 s per call** against the 1.197 s 5 km window: ratio 0.91, **passes** with 9% margin (GPUs idle in this test). §5.1's 0.87 used ifort numbers. | `RLAG_FEASIBILITY.md` |
| N4 D-NPX | **Closed, negative.** 1x4 +6.8%, 4x1 +3.4% mean step vs 2x2. Decomposition rule for other GPU counts written into all 18 arm namelists and `real_case_multires_derecho_build/README.md`. | `measure/ab/RESULT_N4_decomposition.md` |
| N1 1 km jump | **Kernel time, not UVM migration.** Migration bytes/step flat; `advect_scalar_pd` and `horizontal_diffusion_s` kernels grow 25–560x from step 4, ranks 0/2 first, 1/3 by steps 6–12; GPU page faults x4 on the slow ranks. Fault-by-kernel attribution running. | `measure/nsys/results/1km_jump.md` |
| infrastructure | Base tree built (`59be07e8`); NVTX profiling track built; phase-15 `analyze_steps.py` fixed for adaptive-dt timing lines. | `infra/`, `tracks/PROF_nvtx/` |

Built, A/B pending: N8 YSU pool slot-first (static checks pass, no new implicit copies), RLW1 (LW
kernel split into two launches, arithmetic unchanged), N5 `-Mstack_arrays` (full rebuild, no new
implicit copies). Running: N2 idle budget (profiling build), R-LAG contention test (GPU model and
60-rank CPU run on one node at once), WRF 4.8.0 CPU 7-day reference at 5 km, 5 km GPU 7-day re-run
on S2, Codex: 1 km fault attribution, host-only renamed upstream RRTMG for R-LAG.

Revised order: R-LAG design (b) proceeds if the contention test keeps the ratio below 1; its
verification compares against the 4.8.0 CPU reference, not R. The R-LAG margin at 5 km shrinks as the
non-radiation step gets faster, so every N-track gain must be re-checked against it.

### 10.1 Update 2026-09-24

| item | result | record |
| --- | --- | --- |
| infrastructure null arm | base-tree binary vs S2: timing inside the noise, output **bit identical** — track trees reproduce the baseline | `measure/ab/logs/ab.7582620*` |
| **N8 YSU pool slot-first** | **ordinary step −7.35% (21.7x noise floor), mean step −3.89%, BIT IDENTICAL** (5 km, 4xA100) | same job |
| RLW1 LW kernel split | radiation step +1.84% (3.5x floor), bit identical: two launches cost a little; kept only as the per-stage instrument for R-LW step 2 | same job |
| N5 `-Mstack_arrays` | **closed: crashes** — `CUDA_ERROR_ILLEGAL_ADDRESS`; automatic arrays on the host stack are unreachable from device kernels under `mem:managed` (the §4.6 risk) | `measure/ab/logs/ab.7583681*` |
| **N1 1 km jump — cause and fix** | per-call automatic arrays in `advect_scalar_pd` / `horizontal_diffusion_s` are served by the NVHPC pool at first, then by real `cuMemAllocManaged`/`cuMemFree` (3–5 -> 96 per step) whose fresh pages GPU kernels first-touch. **`NVCOMPILER_ACC_POOL_THRESHOLD=95`: 1 km ordinary step 2.227 -> 1.387 s (−37.7%)**, zero code; bit-identity check running | `measure/nsys/n1_followup/N1_FOLLOWUP.md`, `measure/pool1km/` |
| N2 idle budget (nsys-inflated, ordinary step) | 5 km: GPU busy 33%, MPI idle 32%, host idle 24%, launch+sync+other 11%; 3,258 launches, 1,218 `acc wait`, 23 small DtoH per step; YSU is the top kernel. 2.5 km: busy 44%, MPI 23%, host 25%. | `measure/nsys/results/{5km,2.5km}_budget.md` |
| WRF 4.8.0 CPU 7-day reference, 5 km | done: 15,120 steps, 43 wrfout files, 3,482 s on 128 ranks | `ref480_7day/run` |
| 5 km GPU 7-day on S2 | done: 4,506 s, 43 wrfout files (replaces the lost 2026-09-22 output) | `gpu7day_5km/run` |
| R-LAG host RRTMG copy | built in track `RLAG_host`: 34 + 32 modules renamed `_host`, reverse map byte-identical to upstream, CPU-only flags, no symbol collision, libwrflib 748 objects | `tracks/RLAG_host/` |

### 10.2 `NVCOMPILER_ACC_POOL_THRESHOLD` — what is known (2026-09-24)

* Bit identity confirmed: job 7585616, 1 km, default vs 95, the 20-minute `wrfout` (9.85 GB)
  byte-identical; ordinary step 2.224 -> 1.380 s.
* Undocumented in the NVHPC user guide and the OpenACC getting-started guide; exists in NVHPC 25.9
  `libaccdevice.so`. Default and semantics inferred from measurement only (percentage of device
  memory; default between 48% and 73%).
* 95 is a test value. Still to do: threshold sweep 80/85/90/95 (+100, 200 to see how out-of-range
  values are handled) at 1 km, and neutrality A/Bs at 5 km and 2.5 km, before adoption.
  **Done 2026-09-25 on HEAD (§12.3):** 80–100 equal at 1 km, 200 = default; 5 km neutral, 2.5 km −0.82%;
  byte-identical everywhere. Ready to adopt; not yet written into the production run scripts.
* Device-change rule and risks: `real_case_multires_derecho_build/README.md`, section
  "GPU memory pool: NVCOMPILER_ACC_POOL_THRESHOLD".
* Contention (job 7585614): the 60-rank host run slows the GPU model's ordinary step +28.3%
  (0.151 -> 0.194 s) and runs itself +4.5% slower (1.140 s/call). R-LAG at 5 km is therefore worth
  ~−35% of the mean step, not −49%. Next: host-core sweep (32/48/60).

### 10.3 Update 2026-09-25 — R-LW / R-SW done, and the combined HEAD

All 5 km, 4xA100, palindrome A/B against S2 (`d417be8d`), 40 simulated minutes. Records in
`tracks/RLW*/RESULT_*.md` and `tracks/HEAD_combined/RESULT_HEAD.md`.

| step | what | radiation step | vs S2 | identity | commit |
| --- | --- | ---: | ---: | --- | --- |
| R-LW 1 | LW kernel split | 1.337 | +1.6% | bit identical | `d0bdcd426` |
| R-LW 2 | `rtrnmc` over (column x g-point), ordered g-point sum | 0.941 | −28.7% | strict only (`-Mnofma -Kieee -gpu=nofma`) | `d0bdcd426` |
| R-LW 3 | LW optics over (column x layer) | 0.687 | −47.9% | identical to step 2 | `d0bdcd426` |
| R-SW 4a | SW split (taumol_sw out of spcvmc_sw) | 0.690 | — | identical to 3 | `d0bdcd426` |
| R-SW 4b | SW solver over (column x g-point), `spcvmc_sw_gpt` | 0.572 | −56.7% | strict only | `d0bdcd426` |
| R-SW 4c | SW optics over (column x layer), `laysolfr` pre-scan | 0.457 | −65.2% | identical to 4b | `3614a6a87` |
| R-SW 4d | SW solver scratch column-fastest, 1024-column chunks | 0.428 | −67.5% | identical to 4c | `88b8122d3` |

**Combined HEAD (radiation + N8), A/B 7600545:** ordinary 0.14219 s (−6.85%), radiation 0.41829 s
(−68.25%), **mean 0.17609 s (−40.45% vs S2)**; the two gains are additive; HEAD is byte-identical to
the radiation-only build. Against the CPU reference (pristine WRF 4.8.0, ifort, 128 ranks, same case
and window: mean 0.2143, ordinary 0.1541, radiation step 0.6444 s), 4xA100 is now **1.22x faster on
the mean step and 1.08x on the ordinary step**; before phase 18 it was 1.38x slower (S2 mean 0.2963).

Measurement notes:
* Quote per-call **steady state** (radiation calls 2..N) from profiles. Call 1 first-touches the
  grow-only pools (the SW zero-fill is 0.796 s on call 1, 24,405 GPU faults, 0 bytes migrated;
  0.0022 s afterwards); 20-minute totals overstate every radiation kernel 2-3x.
* The 5 km domain is **all water** (LANDMASK = 0 on all 62,001 columns): Noah-MP's per-step cost is
  its field transfer and accumulator overhead, not land physics.
* Not yet validated for production: 2.5 km and 1 km, multi-day runs, a rounding-envelope physics
  check against S2, and GPU memory at 1 km (SW scratch pool ~1.1 GB/GPU at the 1024 chunk).

GPU kernel time per step on HEAD (nsys 7601587, rank 0, steady window, 22 steps / 3 radiation calls):

| module | ms/step | share |
| --- | ---: | ---: |
| radiation (averaged over all steps) | 29.9 | 33.4% |
| dynamics: small step, tendencies, BC, diffusion | 26.2 | 29.3% |
| dynamics: advection | 8.8 | 9.8% |
| land surface (Noah-MP, all-water domain) | 7.3 | 8.2% |
| PBL (YSU) | 5.5 | 6.1% |
| halo pack/unpack (RSL) | 4.7 | 5.2% |
| microphysics (WSM6) | 2.9 | 3.2% |
| physics drivers / tendency coupling | 1.9 | 2.2% |
| surface layer | 1.0 | 1.2% |
| other | 1.3 | 1.4% |
| **all GPU kernels** | **89.7** | |

N8 cut the YSU kernel from 16.47 to 5.49 ms per call (same 254 registers/thread, 15,744 threads).

## 11. Y-track: YSU intra-column parallelism (plan, 2026-09-25)

**Status: plan only, nothing built.** Value is capped by the measurement above: YSU is now
**5.5 ms of an ordinary step of ~142 ms (≤3.9%)**, down from 16.5 ms before N8. Decide against the
other §5.7 items with that ceiling in mind; at 1 km (more columns per GPU) re-measure first.

**Why parallelism and not occupancy.** `bl_ysu_run` launches one thread per column (`collapse(2)`
over i, j; `phys/physics_mmm/bl_ysu.F90`), and each thread runs `bl_ysu_col` (~1,200 lines) for its
whole column. A 5 km rank has ~15,700 columns; an A100 holds ~221,000 resident threads, so even at
full occupancy one-thread-per-column fills ~7% of the GPU and the kernel is latency-bound (phase 16:
2% SM issue rate). The 254 registers/thread still admit ~27,000 threads, more than there are columns,
so register pressure is not the binding limit at 5 km. This is the structure R-LW/R-SW removed.

**Where the column's work can be spread:**

| part of `bl_ysu_col` | dependency | mapping |
| --- | --- | --- |
| per-level quantities (theta-v, stability, K-profiles, fluxes, tendencies) | independent per level | (column x level), as R-LW 3 / R-SW 4c |
| 5 `tridin_ysu_col_ws` solves (lines ~1271–1388) + 1 `tridi2n_col_ws` | recurrence inside each system; systems independent | (column x system) |
| `get_pblh_ws` and the other upward scans | sequential in k | stays one thread per column |

**Steps (same gating as R-LW / R-SW):**
1. **Y1 — split `bl_ysu_col` into stage kernels** at those boundaries, arithmetic unchanged, values
   crossing a boundary kept in the N8 slot-first pool; per-stage cost from nsys (steady state). This
   gives the parallelisable fraction of the 5.5 ms before anything is restructured.
2. **Y2 — tridiagonal solves over (column x system).** Each system's arithmetic is unchanged; expected
   exact.
3. **Y3 — per-level stages over (column x level)**, scratch in preallocated slot-first work arrays
   (no automatic arrays, no `routine vector` — the SW g-point lesson).
4. **Y4 (optional) — register reduction** by scalarising temporaries (§5.7 N6; SSEC YSU 68 -> 14
   temporaries, GMD 8, 2977). Matters when columns per GPU are enough for occupancy to bind (1 km).

**Gate:** literal-file identity against the previous step under `-Mnofma -Kieee -gpu=nofma` on both
sides (kernel boundaries can move FMA contraction, as in R-LW 2); normal flags measured and reported.
Phase 16 found YSU body restructuring not bit-identical under normal flags. **Carrier:** `bl_ysu.F90`
is in the `physics_mmm` submodule, so every step is also written to `patches/` (as N8 was).

## 12. After HEAD: re-ranking (2026-09-25)

### 12.1 Correction to §4.4: the RRTMGP.jl comparison was off by the GPU count

§4.4 divided our per-column cost by (60 × 252) and set it beside RRTMGP.jl's per-A100 number. Our
20.6 µs is per **domain** column on **4** A100s (phase-17 §10.2: call time = 20.6 µs × domain
columns at 4 GPUs); RRTMGP.jl's 1.40 s is 86,400 columns on **one** A100
(`research/verified_extracts/rrtmgpjl_gpu.txt:75–82`). Per A100:

| | µs per column per A100 | ns per cell | ratio to RRTMGP.jl FP32 |
| --- | ---: | ---: | ---: |
| RRTMGP.jl, all-sky FP32 | 16.2 | 0.536 | 1.0 |
| S2, day call (§4.4 said 1.362 ns, 2.54x) | 82.4 | 5.45 | **10.2** |
| HEAD, day call (0.2761 s extra / 15,625 columns) | 17.7 | 1.17 | **2.18** |

So the pre-phase-18 gap was 10x, not 2.5x; R-LW/R-SW cut the radiation extra per call by −76.3%
(1.1648 → 0.2761 s, A/B 7600545), past §4.4's "−61% ceiling". At RRTMGP.jl density the 5 km call
would cost 0.127 s: **what is left in radiation is ≤ −10.6% of the 5 km mean step** (0.0187 of
0.17609 s). Caveat: RRTMGP.jl's benchmark has 5.5x more columns per GPU than our 5 km arm.

### 12.2 R-LAG at 5 km: closed on measurement

| | s / step |
| --- | ---: |
| HEAD mean step | 0.17609 |
| HEAD ordinary step | 0.14219 |
| radiation still on the critical path = R-LAG ceiling | 0.03390 (**19.3%** of the mean) |
| ordinary step with 60 host ranks busy (contention +28.33%, job 7585614) | 0.18247 |
| R-LAG, 60 cores, perfect overlap, no copy cost | **+3.6% slower than HEAD** |

Break-even needs contention below +23.8%. Fewer host cores do not rescue it: the call scales as
1.089 s × 60/N (48 cores 1.36 s, 32 cores 2.04 s) against a window of 8 × 0.142–0.182 =
1.14–1.46 s, so only 48–60 cores fit. The contention job ran a whole 60-rank CPU WRF, not RRTMG
alone; an RRTMG-only host load could contend less, but it would have to fall below +10% for R-LAG
to beat HEAD by even 10%. **Decision (2026-09-26, project owner): R-LAG stopped (§7.1).** 2.5 km does not change it (job 7602401): radiation left on
the critical path is 0.38823 − 0.32386 = 0.0644 s, **16.6%** of the HEAD mean step, smaller than at
5 km; break-even contention is +19.9% against +28.3% measured at 5 km (not measured at 2.5 km). The `RLAG_host` build stays as it is; nothing was added to the
repository for it.

### 12.3 HEAD at 2.5 km and 1 km, and the pool threshold (jobs submitted 2026-09-25, premium priority)

| job | what | result |
| --- | --- | --- |
| 7602400 | 5 km: S2 / HEAD / HEAD + `POOL_THRESHOLD=95`, palindrome | **HEAD reproduces:** mean 0.17585 s (−40.55% vs S2 0.29579; 7600545 had −40.45%), ordinary −6.83%, radiation −68.34%. **Pool 95 neutral at 5 km:** mean +0.00002 s vs HEAD (floor 0.00051), wrfout byte-identical to HEAD. Controls identical. |
| 7602401 | 2.5 km: same arms | **HEAD −40.06% mean** (0.64771 → 0.38823 s), ordinary −13.20% (0.37312 → 0.32386), radiation step −71.79% (4.96269 → 1.39990). **Pool 95 on HEAD: mean −0.82%** (0.38823 → 0.38503 s, 3.4x the 0.00094 floor), ordinary −0.43%, radiation step −2.3%; wrfout byte-identical to HEAD. Controls identical. |
| 7602402 | 1 km: S2+95 and HEAD at default/80/90/95/100/200, palindrome, GPU memory, identity | **HEAD + threshold 80–100: mean 1.281 s vs S2+95 1.757 s (−27.1%)**, ordinary 1.196 vs 1.382 (−13.5%), radiation step 5.38 vs 19.75 s (−72.8%). **HEAD at the default threshold: 3.549 s mean, ordinary 3.462** — the 1 km jump is worse on HEAD than on S2 (2.22 s, job 7585616), so the threshold is mandatory with HEAD. 80, 90, 95, 100 are equal within the 0.0105 s floor; **200 behaves exactly like the default** (out-of-range value ignored). Max GPU memory 31.3–32.7 GB of 40. Every threshold byte-identical to HEAD default; all 7 controls identical. S2 vs HEAD at 20 min: T max 0.065 K (rms 1.4e-4), T2 max 0.017 K, PSFC max 0.19 Pa, SWDOWN max 11.1 W m⁻² (rms 0.026), LH max 1.05 W m⁻². |

| 7602403 | N2 idle budget on HEAD, 5 km and 2.5 km (build `tracks/PROF_HEAD`, sha `8ccc6294`; `measure/nsys/results/*_HEAD_budget.md`, S2 kept as `*_S2_budget.md`) | done, §12.5 |

`measure/ab/ab_job.pbs` gained an `env:` arm spec (`name=bin:DIR+env:FILE`, lines `KEY=VALUE`,
exported to every rank with `mpiexec -x`); dry run `ab.dry_env` staged all eight passes.

### 12.4 What is left at 5 km on HEAD

From the HEAD kernel table (§10.3, nsys 7601587) and the ordinary step of A/B 7600545: GPU kernels
take ~59.8 ms of a 142.2 ms ordinary step (89.7 − 29.9 ms radiation averaged over all steps), so
the GPU is idle **~58%** of an ordinary step. The kernel time comes from an nsys run and the wall
from a clean run, so the split is approximate; on S2 the measured idle budget was MPI 32%, host 24%,
launch + sync + other 11% (`measure/nsys/results/5km_budget.md`).

| # | item | ceiling on the 5 km mean step | status |
| --- | --- | ---: | --- |
| 1 | **N2 on HEAD** — idle budget split (MPI / host / launch / sync) | measurement | **done, §12.5** |
| 2 | N3 G-GRAPH + N11 readback batching (launch + sync share) | graphs measured: `advance_w` −0.13%, inside noise (§12.6) | **N3 closed**; N11 open |
| 3 | MPI idle — wait vs transfer vs rank skew | up to the MPI share | **transport ruled out (N14, §12.5)**; ~95% is partner wait → same lever as #2 |
| 4 | radiation to RRTMGP.jl density (§12.1) | ≤ 10.6% | open |
| 5 | Noah-MP on the all-water domain: 7.3 ms/step of kernels, plus the surface driver's host output map (N13) | ≤ 4% kernels; host map closed in phase 17 (NM/NMC) | domain-specific; host map needs its host readers moved first |
| 6 | Y-track, YSU intra-column (§11) | ≤ 3.1% (5.5 of 176 ms) | plan only |
| — | R-LAG | net loss at 5 km; ceiling 16.6% at 2.5 km, below the measured contention (§12.2) | **stopped 2026-09-26** (§7.1) |

### 12.5 N2 on HEAD: the idle time did not move, and the surface driver is its largest block

nsys-inflated (traced ordinary step 238 ms at 5 km vs 142 ms clean); use for ranking only.

| ordinary step, ms/rank | 5 km S2 | 5 km HEAD | 2.5 km S2 | 2.5 km HEAD |
| --- | ---: | ---: | ---: | ---: |
| step wall (traced) | 248.1 | 238.3 | 496.2 | 448.4 |
| GPU busy | 82.4 | 70.9 | 217.9 | 169.6 |
| idle in MPI | 80.0 | 80.1 | 114.3 | 115.1 |
| idle in host | 58.6 | 58.8 | 125.3 | 125.2 |
| idle in launch + sync + other | 27.1 | 28.5 | 38.7 | 38.5 |

N8 removed GPU work only; **every idle component is unchanged to within 1.4 ms**. Launches (3,258 per
rank per step at 5 km), `acc wait`s (1,218) and small DtoH copies (23) are identical to S2.

Idle by NVTX section (`runs/7602403.desched1/*/analysis/*.sections.csv`, wall − kernel union, all
60 steps, ranks averaged; sections nest inside `physics_block_tim`):

| section | 5 km wall / kernels / idle, ms | 2.5 km wall / kernels / idle, ms |
| --- | --- | --- |
| `physics_block_tim` | 181.4 / 87.1 / 94.2 | 356.2 / 157.3 / 198.9 |
| **`surf_driver_tim`** | **57.5 / 10.1 / 47.4** | **150.2 / 24.5 / 125.7** |
| `rad_driver_tim` (3 of 60 steps) | 75.9 / 59.3 / 16.6 | 121.0 / 88.4 / 32.5 |
| `micro_driver_tim` | 8.8 / 4.6 / 4.2 | 19.5 / 11.5 / 8.1 |
| `rk_tend_tim` | 12.4 / 7.2 / 5.2 | 25.0 / 18.8 / 6.2 |
| every other section | < 4.1 each | < 5.2 each |

* **The surface driver is 20% of the traced 5 km step and 28% at 2.5 km, and it is 80–84% GPU
  idle.** Its idle grows 2.65x for 4x the columns, so it is per-column host or transfer work, not a
  fixed cost. S2 shows the same (45.9 / 128.1 ms idle, N2 job 7582618): it predates phase 18.
* Inside it (5 km, rank 0, per step), OpenACC runtime events: `noahmpwrfmain` compute construct 6.2 ms
  + wait 6.0 ms; **`NoahmpGpuInputSectionToHost` `update host` 4.9 + 0.9 ms**
  (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:2121–2123`, called with the whole memory domain
  when `inputs_on_device`); `NoahmpGpuResetTileAccumulators` enter data 2.6 ms + wait 3.9 ms.
  CUDA API: `cuStreamSynchronize` 12.9 ms, **`cuMemPrefetchAsync` 9.5 ms in 103 calls** — no
  prefetch call exists in our source, so these come from the NVHPC runtime. MPI wait 3.1 ms.
  Together ~27 ms of the 57.5; **the other ~30 ms is host code outside any OpenACC or CUDA call**.
* **N13 (job 7602601, CPU IP sampling with DWARF backtraces, same build, 5 km, 53,071 samples inside
  `surf_driver_tim` on the 4 ranks' main threads):** 45.1% have `noahmpwrfmain` itself as the leaf
  (49.1% as the first WRF frame); `NoahmpGpuResetTileAccumulators` 3.0%, the surface driver's own
  code 2.7%, `HALO_PWP` 2.7%, OpenMPI progress (`btl_sm`, `part_persist`, `opal_progress`) ~9%,
  `sfclayrev` 0.9%. Resolving the `noahmpwrfmain` leaf IPs with `addr2line`: **65.5% are one line,
  `NoahmpWRFmainMod.tmp.f90:750`, the host loop that copies the Noah-MP outputs back into WRF
  arrays** (`TSK(I,J) = NoahmpIO%TSK(I,J)`, …) right after `NoahmpDriverMain`; lines 523–658 (the
  input map) hold most of the rest. So ~30% of the surface driver's host samples are that output
  loop touching device-written managed pages.
* **This target is already closed on measurement** (phase-17 §2 ledger): the output map on the device
  (NM) was +0.902% mean step, and NM with its immediate consumers (NMC, job 7567202) +0.644% and not
  bit identical. The fields' next readers are host code, so moving the copy moves the page faults
  (memory `wrapper-copy-payoff-depends-on-last-writer`). N13 confirms it is still the largest host
  cost in the step; it does not reopen it. Reopening needs every host reader of the ~90 WRF output
  fields on the device first — larger than any directives-only change, and not planned.
* **MPI idle is the halo `MPI_Wait`, and it sits outside the instrumented sections.** Rank 0, 5 km,
  per traced step: `MPI_Wait` 89.0 ms in 232 calls (116 halo exchanges: 116 `Irecv` + 116 `Isend`),
  `MPI_Allgather` 2.5 ms; ranks 1–3 wait 86.2–88.9 ms, so it is not one slow rank. Only 6.6 ms of
  the MPI time falls inside named NVTX sections (surface driver 3.1, microphysics 2.1). Phase 16's
  skew probe split the same wait into ~30% rank skew and ~70% post-barrier transfer at
  ~237 µs per ~78 KB message, i.e. ~0.33 GB/s between GPUs on one node (memory
  `rsl-skew-probe-refutes-guesses`). **N14: which path carries the intra-node halo messages.**
  Derecho's OpenMPI 5.0.9 (the one WRF links) is built `--without-ucx --with-ofi --with-cuda`
  (pml `cm`/mtl `ofi`, or pml `ob1` with btl `smcuda`); and `gpu_bind_pbs.sh` gives each rank only
  its own GPU in `CUDA_VISIBLE_DEVICES`, which can rule out CUDA IPC between processes. Job 7602641
  (`measure/mpi_intranode/n14_osu.pbs`): device-to-device `osu_latency`/`osu_bw`, GPUs 0↔1, with
  {masked, rotated visibility} x {default MCA, `pml ob1` + `btl smcuda`}.
* **N14 result: the transport is not the problem; keep the binding.** OpenMPI selects `pml ob1`
  (`cm` fails to initialise) in every configuration. With WRF's masked binding, GPU0↔GPU1 device
  buffers: 12.4 µs at 1 KB, **13.4 µs at 64 KB**, 57 µs at 4 MB; bandwidth **84 GB/s at 4 MB**
  (NVLink class; host staging could not exceed PCIe). Forcing `btl smcuda` changes nothing; letting
  each rank see all four GPUs (rotated) is slower (15.2 µs, 80 GB/s). A ~78 KB halo message costs
  ~14 µs to move, so 232 waits per step are ~3 ms of transfer against ~89 ms of traced `MPI_Wait`:
  **~95% of the MPI wait is not transfer**; most likely it is waiting for the partner (rank skew, the
  partner's pack and stream sync before it posts), not bytes on the wire. Phase 16's "~0.33 GB/s transfer" was
  post-barrier jitter, as that probe's own note warned. The lever for the MPI share is therefore
  the same as for launch/sync: less serialisation per step (N3 graphs, N11 fewer syncs), not MPI
  tuning.

### 12.6 N3 CUDA Graphs: feasibility measured before building (2026-09-25)

API: NVHPC 25.9's `openacc` Fortran module already provides `type(acc_graph_t)`,
`accx_async_begin_capture(async)`, `accx_async_end_capture(async, graph)`,
`accx_graph_launch(graph, async)`, `accx_graph_delete(graph)` (HPC Compilers User's Guide §6.6,
"OpenACC and CUDA Graphs"); no C binding needed. The guide's constraint: "CUDA graphs capture all the
variables by value. That means that all the FIRSTPRIVATE scalars, array shapes, and … addresses …
are baked into the graph object"; host compute inside a capture region is not captured, and any
host–device dependency inside it is an error.

Capturable work, measured on the HEAD trace (N2 job 7602403, 5 km, rank 0, 49 ordinary steps;
`tracks/G_GRAPH/capture_runs.py`, `run_contents.py`). A run is a maximal sequence of async launches
on the step thread with no blocking CUDA call and no MPI call between them:

| | per traced step (241 ms) |
| --- | ---: |
| host-free runs of ≥ 2 launches | 601 |
| launches inside them | 2,972 of 3,258 |
| runs with < 8 launches | 482 (80%) |
| longest run | 40 launches |
| **GPU idle inside all run windows = ceiling for graphs** | **19.2 ms (8.0%)** |

The ceiling is fragmented: the largest single run signature is `set_physical_bc3d` pairs (127
runs/step × 2 kernels, 1.43 ms), then `relax_bdytend_core` (6 × 26 kernels, 1.36 ms; takes `dtbc`,
which changes every step), then unpack→pack sequences between halos (≤ 1.35 ms each), then
`advance_w` (10 × 10 kernels, 0.93 ms). No signature exceeds 0.6% of the step; the top 20 sum to
~11 ms (4.6%), each needing its own graph per call site (different field addresses). ICON's −5%
came from soil and turbulence blocks with long host-free sequences; ours are broken every few
kernels by `acc wait`, halo MPI and host code (the surface driver, §12.5).

`dt` is constant at 40 s for all 15,120 steps of the 5 km 7-day run (the adaptive stepper sits at its
cap), so dt-dependent scalars are stable in practice; `dtbc` and anything else that changes each step
would have to move into device memory before its kernels could be replayed.

**Verdict: the graph ceiling is ≤ 8% of the traced step (lower in a clean run: nsys inflates launch
cost more than kernel time), realisable only
by ~20 separate per-call-site graphs, each ≤ 0.6%.** Only the `advance_w` proof of concept was
built (below).

**`advance_w` proof of concept (track `tracks/G_GRAPH`, sha `36221448`, generator
`make_advw_graph.py`, diff `advw_graph.diff`).** The body became `advance_w_core` (3 lines changed:
`rhs3` from an automatic array to persistent module scratch, the final wait moved, the name); a
wrapper with the same interface keys a graph on all 41 array addresses, the 8 real scalars, the 18
dims, `top_lid` and the 7 config fields the core reads, captures on a miss (8-slot cache) and
replays on a hit; `WRF_GRAPH_ADVW=1` enables it. The runtime also needs
**`NVCOMPILER_ACC_USE_GRAPH=1`**: without it the first capture aborts with "Please use
ACC_USE_GRAPH" (job 7604002; User's Guide §6.6 says so).

A/B 7604172 (5 km, 4xA100, palindrome, 40 min):

| arm | ordinary | mean | wrfout vs HEAD |
| --- | ---: | ---: | --- |
| HEAD `1dc82e79` | 0.14203 (span 0.00025) | 0.17590 | — |
| g0: graph build, switch off | 0.14203 (0.00011) | 0.17614 | byte-identical |
| g0u: switch off, `ACC_USE_GRAPH=1` | 0.14277 (0.00159) | 0.17685 | byte-identical |
| **g1: graphs on** | **0.14184 (0.00032)** | **0.17599** | **byte-identical** |

* It works: **4 captures per rank** (calls 1, 2, 11, 12: the first RK sub-step's `dts` and the
  first step's addresses differ), then every call replays — ~596 of 600 calls per rank.
* **The effect is inside the noise:** g1 vs g0 is −0.00019 s on the ordinary step (−0.13%) and
  −0.00015 s on the mean, smaller than g1's own repeat span (0.00032 s). The trace estimate was ≤ 0.93
  ms per traced step (≤ 0.4% clean); the measurement is consistent with a real gain of ~0.1–0.2%.
* `ACC_USE_GRAPH=1` alone costs nothing resolvable (g0u's larger span is one slow pass, p07).
* Scaling the measured yield to the ~20 candidate sites of the table above gives ~1–2% of the
  step for ~20 separate keyed wrappers. **N3 closed: graphs work here and are bit identical, but
  the per-site saving is too small to pay for the code.** The G_GRAPH track stays as the record;
  nothing enters the repository.

### 12.7 N15: who reads the Noah-MP output fields on the host (2026-09-26)

Job 7609938 (`measure/nsys/n15_nm_faults.pbs`, `fault_lines.py`; output
`measure/nsys/results/N15_fault_lines.txt`): 5 km, 20 min, 4 unquilted ranks, same node, CPU page
faults per rank per ordinary step resolved to source lines (`addr2line` on `originalFaultPc`).
Base = `PROF_HEAD` (`8ccc6294`); NM = `NM_PROF` (`6d3ceb41`, the phase-17 NM change: output map on
the device, 3 directive lines).

| | base | NM |
| --- | ---: | ---: |
| CPU faults / rank / step | 171.3 | 242.4 |
| output map `NoahmpWRFmainMod.tmp.f90:750` | 41.8 | 0 |
| `noahmpwrfmain` total | 79.5 | 136.2 |
| `surface_driver` total | 23.5 | 37.5 |

With the output map on the device its faults vanish, but the lines that gain are almost all
**Noah-MP's own input map on the next call** (lines 523–658): `SMCWTDXY` +17.3, `IRNUMSI` +10.2,
`ACC_DWATERXY` +7.8, `SNOW` +7.5, `SMOIS` +7.4, `IRFRACT` +7.3, `LFMASSXY` +7.0, `ALBSOILDIFXY` +4.2,
`SMOISEQ` +4.0, `IVGTYP` +3.4, `QRAINXY`, `ISNOWXY`, `TSNOXY`, `ZSNSOXY`, `SNICEXY`, `SH2O`, `SMSTOT`,
… The other readers are `surface_driver.f90:3608` (the post-call accumulation loop: `SFCEVP`,
`SFCEXC`, `ACHFX`; +7.5) and `:4506` (the Q2 limiter; +2.0). `cal_deform_and_div` is unchanged.

**Reading.** The ~90 WRF output fields are Noah-MP state making a round trip every step:
`NoahmpIO -> WRF array` (output map) then `WRF array -> NoahmpIO` (input map), with no other
per-step host reader except the two surface-driver loops (history writes read them hourly). That is
why each half lost when moved alone: phase 12 A2 moved the input side (+1.570%) while the output side
was on the host; phase 17 NM moved the output side (+0.902%) while the input side was on the host.
By the corrected rule (memory `wrapper-copy-payoff-depends-on-last-writer`: device last writer
**and** device next reader) the pair has to move together.

**Next candidate, N16: both Noah-MP maps on the device together** — NM (output map) + the input map's
state fields (lines 523–658, the A2 set) + the two `surface_driver` loops at 3608 and 4506.
Directives only; expected bit identical (same assignments). In the base trace the two maps and the
two loops hold ~90 of 171 CPU faults per rank per step (`noahmpwrfmain` 79.5 + line 3608 11.0), and N13 put ~30% of the surface driver's
host samples on the output map alone, so the ceiling is a large share of the surface driver's
47 ms (5 km) / 126 ms (2.5 km) of traced GPU idle. Not built yet.

### 12.8 HEAD 7-day verification at 5 km: PASS (2026-09-26)

Job 7609880 (`gpu7day_5km_head/run_head_5km_7day.pbs`): HEAD `1dc82e79`, 4xA100, one 168 h segment,
cold start, `NVCOMPILER_ACC_POOL_THRESHOLD=100`; 15,120 steps, 43 wrfout files, **wall 2,869 s**
(S2 7-day 4,506 s: **-36.3%**; pristine WRF 4.8.0 on 128 CPU ranks 3,482 s: **1.21x faster**). Mean
step 0.18809 s, ordinary 0.14439 s over the whole week (includes history writes).

`gpu7day_5km_head/verify_head_vs_ref480.py` -> `verify_head_vs_ref480.txt`: HEAD and S2 against the
4.8.0 CPU reference, 168 hourly frames paired by time; gate RMSE(HEAD) <= 1.10 x RMSE(S2).

| field | RMSE S2 vs ref | RMSE HEAD vs ref | HEAD/S2 | RMSE HEAD vs S2 |
| --- | ---: | ---: | ---: | ---: |
| T2 (K) | 0.08399 | 0.08438 | 1.005 | 0.08272 |
| Q2 (kg/kg) | 2.805e-4 | 2.821e-4 | 1.006 | 2.754e-4 |
| PSFC (Pa) | 1.746 | 1.760 | 1.008 | 1.716 |
| GLW (W/m2) | 14.64 | 14.73 | 1.006 | 14.54 |
| SWDOWN (W/m2) | 16.83 | 17.18 | 1.021 | 16.79 |
| OLR (W/m2) | 2.794 | 2.804 | 1.004 | 2.775 |
| CLDFRA / QCLOUD / RAINNC (info) | | | 1.010 / 1.018 / 1.064 | |

**OVERALL PASS**, last day alone 1.000–1.011. HEAD's distance from the CPU run equals S2's distance
from it, and HEAD vs S2 is the same size again: all three are members of one chaotic ensemble; the
radiation rewrite adds no systematic error (domain-mean biases all within the noise, e.g. T2
+0.0008 K S2 vs +0.0005 K HEAD). HEAD is cleared for staging into the production arms.

### 12.9 N16: both Noah-MP maps on the device together — -8.4% at 5 km, -15.2% at 2.5 km, bit identical

Track `tracks/N16_noahmp_maps` (binary `00217eaf`, diff `N16.diff`, 4 files): HEAD + phase-12 A2
(`diagnostics/noahmp_a2_state_map_20260914/A2_rejected.patch`, input-map state fields; applies
cleanly) + phase-17 NM (`src/NM.patch`, output map) + phase-17 candidate A
(`patches/phase17_candidates/src/A/phys/module_surface_driver.F`: the six surface-driver host loops,
including the 3608 accumulation loop and the Q2 limiter). Directives only; each part had been
bit identical on its own and each part alone had lost or been null (A2 +1.570%, NM +0.902%, A null).

| A/B vs HEAD (palindrome, base S2) | HEAD | N16 | change | wrfout N16 vs HEAD |
| --- | ---: | ---: | ---: | --- |
| 5 km ordinary (7610758) | 0.14278 | 0.12747 | **-10.72%** | |
| 5 km mean | 0.17671 | 0.16182 | **-8.43%** | **byte-identical** |
| 2.5 km ordinary (7610759) | 0.32252 | 0.26438 | **-18.03%** | |
| 2.5 km mean | 0.38521 | 0.32684 | **-15.15%** | **byte-identical** |

The gain grows with columns per GPU, as the surface-driver idle did (47 -> 126 ms traced). At 5 km
4xA100 is now 0.2143 / 0.16182 = **1.32x** the 128-core CPU node on the mean step (HEAD 1.22x).
**1 km** (job 7610888, `measure/pool1km/n16_1km.pbs`, threshold 100 on both): ordinary 1.1961 ->
0.9797 s (**-18.09%**), mean 1.2798 -> 1.0635 s (**-16.90%**), radiation step -3.99%; wrfout
byte-identical to HEAD; peak GPU memory 32.7 -> 33.2 GB of 40. Against S2 at 1 km (1.757 s mean)
N16 is -39.5%.

This is the phase-17 last-writer/next-reader rule applied to a round trip: the map pair had to
move together. **Committed as `3eb5d612e`**: the three Noah-MP files (submodule) as carrier stage
`patches/noahmp_gpu_port/04_state_and_output_maps_on_device.patch` (applies on 03 with `--fuzz=0`;
`SHA256SUMS.txt` updated), plus the tracked `phys/module_surface_driver.F`; the working-tree model
source then matched `tracks/N16_noahmp_maps/tree` on every compiled file.

### 12.10 HEAD staged into production (2026-09-26)

`real_case_multires_derecho_build/`: the old tree and binary were moved aside
(`build.adf15847/`, `bin.adf15847/`, `provenance/SOURCE_REFRESH.adf15847.txt`); `refresh_sources.sh`
refreshed 17 tracked files to `f7cca379b`; `bl_ysu.F90` (submodule) was set to
`patches/ysu_pool_slot_first/bl_ysu.F90.after` by hand and recorded in `SOURCE_REFRESH.txt`. All
1,310 compiled source files then matched `tracks/HEAD_combined/tree` exactly, and
`provenance/configure.wrf.a100_derecho` matched the phase-18 base `configure.wrf`. Clean build
7610709: `wrf.exe` `c43dbbe4`. A/B 7611192 (5 km): wrfout **byte-identical** to the HEAD track binary,
mean step 0.17547 vs 0.17511 s (inside the 0.00095 s floor).

Staged into 8 arms (old binaries in `bin/prev_adf15847/`). **Held:** `real_case_1km_derecho_4a100`,
whose 7-day chain has finished segments 0-4 of 14 on `adf15847` and would otherwise continue on a
different binary mid-run. N16 (§12.9) is not in production; it needs its carrier commit, a 7-day
check and another rebuild.

## 13. Phase 18b: five tracks on N16, the 1-ULP rule, and what was installed (2026-09-26/27)

All numbers: 4xA100 Derecho, palindrome A/B in one job against N16 (`00217eaf`), mean step unless
stated, 40 simulated min (20 at 1 km). Tracks are under `tracks/`; every figure below was re-read
from its job log.

### 13.1 N16 7-day and re-profile
* 7-day 5 km (job 7612402): 43/43 wrfout **byte-identical** to HEAD's 7-day run; verify PASS with
  HEAD's ratios; wall 2,652 s (CPU node 3,482 s). Record `gpu7day_5km_n16/VERIFY_RESULT.txt`.
* Re-profile (`measure/nsys/results/N16_REPROFILE.md`; N2 7612797, faults 7612419): host idle
  58.8 -> 39.5 ms (5 km) and 125 -> 55 ms (2.5 km) per traced ordinary step; MPI idle became the
  largest block; CPU faults 171 -> 126 per rank per step. The first N2 attempt (7612418, node
  deg0057) failed inside nsys ("All event sources failed", no reports) and passed unchanged on resubmit.

### 13.2 The tracks

| track | change | 5 km | 2.5 km | 1 km | output vs N16 |
| --- | --- | ---: | ---: | ---: | --- |
| CDD_deform | 10 host edge/boundary loops of `cal_deform_and_div` after `!$acc wait(1)` -> `async(1)` device loops | -3.5% (7613421) | -1.7% (7613422) | | byte-identical |
| HRD_readers v2 | Noah-MP zero-land tile skips `NoahmpGpuInputsToHost`; input-map ACC_* and option loops on device; sfc-diagnostics Q2/T2 and RAINBL loops on device | -15.3% (7614398) | -19.1% (7614399) | | byte-identical |
| COMB = CDD + HRD v2 | | **-19.4%** (7614512) | **-20.8%** (7614513) | **-21.9%** (7614514) | byte-identical; 7-day 43/43 identical (7614661) |
| SER_serial | stage M (sync queue merged into queue 1) + batched routine-exit drains | -0.12% / -1.00% (7613660/61) | -0.51% (7613662) | | byte-identical, repeat identical in 3 jobs |
| RAD_density rad3 | LW descriptor wrappers + McICA prologue on device (step 1), fused SW solver (step 2), ozone gang/vector (step 3) | -6.5% (7614396) | -5.1% (7614397) | | identical at 40 min, differs from 07-16_00 on; 7-day PASS (7614400) |
| YSU_intracol | `bl_ysu_col` as 7 staged kernels (column x level) | -2.6% (7613652) | -4.7% (7613653) | -4.3% (7613663) | differs at 40 min; strict-flag identical (7614531); 7-day PASS (7614502) |
| ALL = all five | | -29.2% (7618389) | -31.7% (7618390) | -28.3% (7618402) | 7-day PASS (7618392), wall 1,966 s |

Findings that matter beyond the numbers:
* **HRD's lever was a round trip, not a kernel.** On the all-water domains every tile has zero land
  columns, and that path called `NoahmpGpuInputsToHost` every step: ~50 `update host` clauses over
  the whole memory domain. Under `mem:managed` they are prefetches, and the device map kernels then
  fault the same pages back (14–20 GPU fault groups per launch). N16's explicit DtoH count (8,968)
  and runtime prefetches (5,282 -> 5,288) had not changed.
* **CDD fixed a real N16 ordering race.** The `jde` copy of `defor13/defor23` ran on the host with its
  only `!$acc wait(1)` inside the `i_end == ide-1` block, so ranks with `j_end == jde-1` but not
  `i_end == ide-1` read rows a queued kernel may still have been writing. The output did not change.
* **HRD v1 put TH2 on the device** and differed from N16 in TH2 only (device `powf`): exactly 1 ULP at
  85 of 124,002 points (5 km) and 356 of 498,002 (2.5 km). v2 computes TH2 in a host loop; the gain is
  inside noise.
* **SER** (agent report, timings re-read): the old stage 2b raced because OpenACC's synchronous queue
  (`cudaStreamPerThread`) and queue 1 are different streams; unit test 27,964 of 81,920 stale reads
  without the merge, 0 with `acc_set_cuda_stream(1, acc_get_cuda_stream(acc_async_sync))`. The merge
  alone costs +0.2–0.5%, and it also closes a latent N16 hazard (the async halo unpack followed by
  synchronous constructs). N11 is not a separate lever: 2,018 of the 3,316 syncs per step are
  OpenMPI's own, and the 23 small readbacks cost 0.17% of the traced step.

### 13.3 Acceptance rule (project owner, 2026-09-27) and the first-order measurements
Rule: a change may differ from its predecessor by **at most 1 ULP at first order** (same inputs, one
call, every WRF-facing output), plus same-binary repeat identity and a 7-day ref480 PASS.
"Identical under `-Mnofma -Kieee` + 7-day PASS" is **not** evidence of <= 1 ULP; the rule needs a
double-call oracle.

| candidate | oracle | result | verdict |
| --- | --- | --- | --- |
| TH2 on device (HRD v1) | wrfout TH2 (only differing field; inputs T2/PSFC identical) | max 1 ULP | pass (not taken: noise-level gain) |
| RAD step 2, fused SW solver | `tracks/RAD_oracle`, both solvers every call, 5 km 25 h (7618986), 2.5 km 40 min (7618987) | RTHRATENSW up to **4,068 ULP** (52 points in 4 of 1,128 call-rank records), SWCF 192, SWUPT 44, swvisdif 8; first at 23:49 UTC day 1; solver zfu up to 480 ULP (SW g-points 75–97) | **FAIL** |
| YSU staged | `tracks/YSU_oracle` v3, both paths every call, 5 km (7619240) and 2.5 km (7619241), 40 min | `delta` **2 ULP** on call 2 (451 elements); rublten/rvblten/rthblten/rqvblten 5e4–8e8 ULP ((f-x)*rdt cancellation amplifies the solved-state difference); the other 9 outputs 0 ULP | **FAIL** |
| RAD step 1 (+ `copy(seed_ierr)`) | 25 h run byte-identical to N16's 7-day through 07-16_01 (7614593) | 0 ULP | pass |
| RAD13 = step 1 + `copy(seed_ierr)` + ozone | `tracks/RAD13_oz`: N16 and RAD13 ozone interpolation every call, 5 km 25 h (7619764), 2.5 km 40 min (7619765); A/B 7619260/61: -5.7% / -5.2%, byte-identical | o3 0 ULP in all 1,128 + 32 call-rank records; 25 h run frame-identical to N16 through 07-16_01 | **pass** |
| H2 = rad3 with N16's total-sky SW optics, `reftra_sw` call and combine loop restored (clear-sky fused loop and `vrtqdr_sw_f` kept) | `RAD_oracle` with H2 as the new path, 5 km 25 h (7619438) | 0 ULP on 1.54e12 solver and 3.09e9 WRF-facing points; A/B 7619512 -7.02% (5 km), 7620063 -6.78% (2.5 km), byte-identical | pass; 7-day 7620064 43/43 byte-identical to N16; **installed** (owner decision 2026-09-27) |

### 13.4 Installed, rejected, deferred
* Note: the first RAD13 25 h check reported DIFFER at 07-16_00 only because a 25 h run's last wrfout holds 2 frames and N16's 7-day file holds 4; a whole-file `cmp` cannot match. Frame-by-frame the two frames are identical (re-checked, every time-dependent variable).
* **Installed in the working tree (2026-09-27):** CDD (`dyn_em/module_diffusion_em.F`), HRD
  (`phys/module_surface_driver.F` + carrier `patches/noahmp_gpu_port/05_host_readers_on_device.patch`,
  `SHA256SUMS.txt` updated, `sha256sum -c` OK) and SER (`main/module_wrf_top.F`,
  `dyn_em/{module_big_step_utilities_em,module_small_step_em,module_em,module_bc_em,solve_em}.F`,
  `share/module_bc.F`) and RAD13 (`phys/module_ra_rrtmg_{lw,sw}.F`, `phys/module_radiation_driver.F`).
  Verified as track `FINAL2` (sources = the working tree, 0 mismatches; `916f8423`): A/B vs N16
  5 km 0.16141 -> **0.11991 s (-25.7%)** (7620039), 2.5 km 0.32780 -> **0.24230 s (-26.1%)** (7620040),
  1 km 1.0626 -> **0.8103 s (-23.7%)** (7620041); byte-identical to N16 in all three; 7-day 5 km
  (7620042) 43/43 wrfout byte-identical to N16, wall 2,032 s (CPU node 3,482 s: 1.71x).
* **Rejected under the 1-ULP rule, kept as tracks for a later retry:**
  * YSU staged (`tracks/YSU_intracol`, `f56722d5`; 2.6/4.7/4.3% at 5/2.5/1 km). The old kernel runs
    at 254 registers, 7.0% occupancy; the staged path cuts the YSU kernel 5.14 -> 1.10 ms (5 km).
    A retry must make `delta` (`bl_ysu_col` line 1116, fed by 1027–1028) round exactly as the N8
    kernel does under normal flags.
  * RAD step 2 (`tracks/RAD_density` `bin_rad2`/`bin_rad3`; radiation step -19.6% at 5 km with
    step 1). fp32 intermediates move an `exp_tbl` index or flip `zwo >= zwcrit` / `ze2 == 1`,
    so a 1-ULP intermediate becomes hundreds to thousands of ULP. A retry must keep those
    expressions evaluated exactly as in `spcvmc_sw_gpt`.
* **Deferred:** TH2 on the device (passes, no measurable gain).

### 13.5 What is left (ranked from the N16 profile; re-profile of ALL pending, jobs 7618907/08)
MPI idle (35% of the traced 5 km step, ~95% partner wait), the SW solver K_g (67 ms per radiation
call, 38% of it; RAD agent trace), the Noah-MP map kernels on the all-water domain (12.7 ms/step on
N16, fault-driven before HRD), the remaining routine-exit drain groups (diffusion, advection, moist),
the unresolved-PC host faults (30.7 per rank per step on N16). Not performance but open: a domain
with land, and the dependence on `NVCOMPILER_ACC_POOL_THRESHOLD` at 1 km.

### 13.6 H2 installed: the phase-18b production build (FINAL3)
The owner approved H2 on 2026-09-27. H2 changes only `phys/module_ra_rrtmg_sw.F` relative to RAD13:
the clear-sky part of the fused SW solver and `vrtqdr_sw_f` are kept (both 0 ULP in the oracle),
and the total-sky optics, the total-sky `reftra_sw` call and the combine/direct-beam loop are N16's
verbatim. Track `FINAL3` = FINAL2 + that file (`75d1f935`); its sources are the working tree.

| case (job) | N16 | FINAL2 | **FINAL3** | FINAL3 vs N16 | radiation step N16 -> FINAL3 |
| --- | ---: | ---: | ---: | ---: | ---: |
| 5 km (7621399) | 0.16112 | 0.12017 | **0.11719** | **-27.3%** | 0.40527 -> 0.27699 |
| 2.5 km (7621400) | 0.32711 | 0.24203 | **0.23642** | **-27.7%** | 1.31065 -> 0.88473 |
| 1 km (7621401) | 1.0643 | - | **0.8026** | **-24.6%** | |

wrfout byte-identical to N16 in all three jobs; same-arm repeats identical. 5 km: the CPU node's
0.2143 s mean step is **1.83x** FINAL3's. Against the phase-17 S2 (cross-job, indicative): 5 km
0.29569 -> 0.11719 s (-60%), 2.5 km 0.64771 -> 0.23642 s (-63%).

7-day 5 km (job 7621402): 43/43 wrfout byte-identical to N16's 7-day run; wall 2,012 s (CPU node
3,482 s: 1.73x). FINAL3 is the phase-18b production build.
