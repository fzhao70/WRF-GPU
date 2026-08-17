# WRF GPU Port — Benchmark & Evaluation Tables (all measurements)


> ## STATUS 2026-08-16 — read this before trusting anything below
>
> Ported and validated since this document was last accurate: all four microphysics schemes
> (Kessler, WSM5, WSM6, WSM7), the full RRTMG longwave+shortwave chain including every
> cloud-overlap mode and both McICA RNGs, and the **thermal-diffusion slab land surface
> (`sf_surface_physics=1`, commit `02d6e63`, −7.404% on the 400³ step)**.
>
> Current documents, in reading order:
> - `SLAB_PORT_RESULTS.md` — the slab port, its evidence and its traps (newest work)
> - `UNIVERSAL_PORT_GATE.md` — **the acceptance procedure for any port in this tree**, which
>   replaced the seven-gate durable-packet chain on 2026-08-16
> - `PHASE_LSM_PLAN.md` — slab (done) and unified Noah (not started)
> - `phase0/SESSION_2026-08-16_HANDOFF.md` — state of the combined-build integration
> - `diagnostics/slab_port/` — the tracked slab harness and its result packet
> **New row, 2026-08-16 (job 5618127, 400³ LES, 4 ranks / 4 V100, node verified private):**
> the slab land-surface port, sole estimand candidate-host vs candidate-GPU —
> **0.24466 → 0.22655 s/step, −7.404001%**, effect 27.4× the repeat span, arms
> non-overlapping. Configuration `sf_surface_physics=1, isfflx=1, mp_physics=0, ra_*=0`,
> which is *not* the configuration of Table 0; do not pool the two.

> ## ⚠️ SUPERSEDED, 2026-07-26 — Table 1's headline is now WRONG
>
> **"A full CPU node beats 4 A100s by ~1.3×" no longer holds.** Measured 2026-07-26 at
> 400×400×100: one GPU node (8×V100) is **3.82× faster** than a full CPU node, and 4 GPUs are
> 3.02× faster. The dycore and physics have moved ~10.7× since these tables were written
> (400³ on 4 GPUs: 2.085 → 0.19488 s/step).
>
> **Also factually wrong here:** the "CPU 64 cores (full node)" rows in Tables 1 and 3 were
> **half a node** — Casper's Milan/A100 nodes have **128** cores, not 64. The conclusion that the
> workload saturates near 32 cores is unaffected, but the label is not.
>
> **The current numbers are in TABLE 0 immediately below** — kept in this file on purpose, because
> `phase0/` is a scratch working directory and is **not** version-controlled, so a reference to it
> does not survive a clone.
>
> Sections after TABLE 0 are kept as the historical record of the A100-era measurements.
> §"Roofline reality" is likewise obsolete.

---

## TABLE 0 — CURRENT (2026-07-26): CPU vs GPU scaling, commit `4226966`

Dry LES + surface layer (`mp_physics=0, sf_sfclay_physics=1, isfflx=2, diff_opt=2, km_opt=2`),
periodic lateral BCs, `time_step=1`. 23 steps, mean over steps 4–23 (first 3 discarded);
**no profiler** (nsys inflates the step 2.18×) and **no I/O** in the timing window. Identical
cached `wrfinput_d01` for every rank count within a grid.

**Hardware — note this differs from the older tables in BOTH directions.**
GPU = NVIDIA **V100-SXM2-32GB**, 8/node (older/weaker than the A100 used below).
CPU = AMD **EPYC 9554 "Genoa"**, 62 cores/node (newer/faster than the Milan used below).
Casper's Milan nodes *are* the A100 nodes (`Qlist = system,nvgpu`), so a CPU-only job cannot
land on one; Genoa is the fastest CPU the CPU-only queues can reach, which makes this the
conservative choice.

### 0a. Headline — node for node, 400×400×100

| | s/step | vs CPU node |
|---|---:|---|
| 1 CPU node — 62 Genoa cores | 0.58946 | — |
| **1 GPU node — 8×V100** | **0.15451** | **3.82× faster** |
| 1 GPU node — 4×V100 (production config) | 0.19488 | 3.02× faster |
| 2 CPU nodes — 124 Genoa cores | 0.27709 | GPU node still 1.79× faster |

At **200×200×100** the advantage disappears — 8×V100 (0.08211) ≈ 120 Genoa cores (0.07840).
The problem is too small to keep 8 GPUs busy.

### 0b. Full curves (s/step)

| cores | CPU 400³ | CPU 200³ | | GPUs | GPU 400³ | GPU 200³ |
|---:|---:|---:|---|---:|---:|---:|
| 1 | 8.54210 | 2.21142 | | 1 | 4.41281 ⚠ | 1.19905 ⚠ |
| 2 | 4.70785 | 1.23999 | | 2 | 2.58521 ⚠ | 0.72742 ⚠ |
| 4 | 3.65086 | 0.98764 | | 4 | 0.19488 | 0.09430 |
| 8 | 3.11396 | 0.81108 | | 8 | **0.15451** | **0.08211** |
| 16 | 1.69059 | 0.45836 | | | | |
| 32 | 0.91856 | 0.21229 | | | | |
| 60 | 0.72843 | 0.14717 | | | | |
| 62 | 0.58946 | *n/a* | | | | |
| 120 | — | **0.07840** | | | | |
| 124 | **0.27709** | *n/a* | | | | |

Parallel efficiency: GPU **63%** (4→8) at 400³, **57%** at 200³. CPU **23–33%** beyond 8 cores.
*n/a* = WRF requires ≥10 cells per decomposed patch; 62 = 2×31 and 124 = 4×31 give a y-width of
6 on a 200-point grid and abort, so 60 and 120 were measured there instead.

### 0c. ⚠ The 1- and 2-GPU points are NOT GPU measurements — do not quote them as scaling

When a rank owns a **full domain direction**, WRF satisfies periodicity with a host-side local
wrap in `share/module_bc.F` — a file containing **zero** OpenACC directives — instead of the
GPU-aware path in `external/RSL_LITE/period.c`. Auto-decomposition gives 1×1 at 1 GPU and 1×2 at
2 GPUs, so it lands exactly on the low end and fakes a superlinear 2→4 jump.

Proved by holding the GPU count and total work fixed and varying only the decomposition shape:

| 200³, 4 GPUs | s/step | | 200³, 8 GPUs | s/step |
|---|---:|---|---|---:|
| 2×2 (no whole direction) | **0.09217** | | 2×4 | **0.08211** |
| 4×1 (y whole) | 0.15683 (1.70×) | | 1×8 (x whole) | 0.34648 (4.22×) |
| 1×4 (x whole) | 0.43499 (**4.72×**) | | | |

**4+ GPUs are unaffected**, so every optimisation number in this repo — all measured at 4 GPUs —
is clean. Fixing it is worth ~4.5× on 1–2 GPU runs and **nothing** in production.

### 0d. Did the sfclayrev port slow the CPU down? (identical flags, HEAD vs pre-port)

| grid | cores | pre-port | HEAD | change |
|---|---:|---:|---:|---|
| 200³ | 32 | 0.21165 | 0.21229 | +0.3% |
| 400³ | 32 | 0.90945 | 0.91856 | +1.0% |
| 400³ | 62 | 0.59054 | 0.58946 | −0.2% |

≤1%, at the edge of run-to-run noise. Substituting the pre-port CPU number moves the headline
ratio 3.815× → 3.822×; both round to 3.82×, so it is unchanged either way.

### 0e. What this is NOT

Three things changed since TABLE 1 below, and **only one is the port**: the code got 10.7× faster
(400³/4 GPU: 2.085 → 0.19488), the GPU got *weaker* (V100 not A100), and the CPU got *stronger*
(Genoa not Milan). (2) and (3) both work against the GPU, so the reversal is not cherry-picked —
but this is **not** a controlled re-measurement of TABLE 1 and must not be presented as one.
A true like-for-like update would re-run the A100 and the Milan node.

Other limits: single-node on each side (the 124-core point is the only multi-node run; Casper
caps CPU-only jobs at 144 cores, so nothing here addresses multi-node **GPU** scaling); V100
only; dry LES — moist microphysics not exercised in this evaluation.

Also note **decomposition shape costs performance on the CPU too**: at 400³, 60 cores (6×10)
gives 0.72843 while 62 cores (2×31) gives 0.58946 — 3% more cores, 24% faster.

### 0f. Radiation — measured 2026-07-26 (every table in this file has radiation OFF)

`ra_lw_physics = ra_sw_physics = 0` throughout, so radiation appears nowhere above. It was
enabled once, to size it. 400x400x100, 4 ranks, RRTMG LW+SW, clear-sky:

| build / host | C_step | step with RRTMG | **C_rad** |
|---|---:|---:|---:|
| GPU build, Skylake 6240 host, **managed** | 0.195 | 62.05 | **61.85** |
| CPU build, Skylake 6240 host, no managed | 6.64 | 78.9 (n=3, sd 6.0) | 72.3 |
| CPU build, Genoa 9554 host, no managed | 3.638 | 43.699 | 40.06 |

**One radiation call = 317 dynamics steps.** If radiation were switched on it would be
**26-41% of runtime** at ordinary `radt` (30 -> 10 min) -- larger than everything the GPU port
has removed so far. RRTMG is unported: `module_ra_rrtmg_{lw,sw}.F` are 27,419 lines of host
Fortran.

Two results that decided the response:
- **The managed heap is not the cost.** 61.85 s managed vs 72.3 s not, on identical hardware.
  Radiation's expense is arithmetic, not page migration.
- **Radiation is not free on the steps where it does not run.** Firing it every 10 steps, the
  intervening steps cost 0.228-0.32 s against a 0.195 s control -- a migration tail after each
  call plus a standing +17% floor that no overlap scheme can hide.

**Conclusion: port RRTMG, do not pipeline it.** At radt=10 min radiation goes 41.3% -> ~9.9% if
perfectly pipelined, but -> ~2.6% if ported, and porting also works at short `radt` where overlap
cannot. Plan: `phase0/PHASE_RRTMG_PLAN.md`; measurements: `phase0/RADIATION_COST.md`.

Caveats: clear-sky (`mp_physics=0`) understates C_rad for a moist run; the 20x porting speedup
behind the 2.6% figure is an assumption, not a measurement; the +17% floor is measured but not
yet attributed.

Jobs: 5330282 (GPU curve), 5330365 (shape probe), 5330374 (CPU builds), 5335251 / 5335255 /
5335296 (CPU curve), 5353876 / 5353880 / 5353921 / 5353926 / 5353943 (radiation).
Working artifacts, per-step logs and the raw CSV: `phase0/` (not in git).

**Last updated:** 2026-07-19. Every number here was read from the actual job logs in `phase0/*.log`
(not estimated). Companion to `PROJECT_LOG.md` (master state) and `PROFILING_AND_PIPELINE.md`.

**Metric:** mean wall-clock **seconds per model timestep** (`s/step`, lower = better), averaged over
the run excluding the first 3 steps (warm-up). Dry LES unless noted. Hardware: NCAR Casper —
GPU = NVIDIA A100-SXM4-80GB (NVLink); CPU = AMD EPYC 7763 (64-core Milan), the same node type that
hosts the A100s. GPU runs use 1 MPI rank per GPU via `phase0/gpu_bind.sh` unless noted.

---

## TABLE 1 — HEADLINE: best GPU config vs full CPU node

| Grid | Phase 4, 4×A100 | CPU 64-core (full node) | Winner |
|---|---:|---:|---|
| 400³ | 2.085 | **1.658** | CPU node, 1.26× |
| 800³ | 8.184 | **6.164** | CPU node, 1.33× |

**A full CPU node beats 4 A100s by ~1.3×.** (100³ was never run on a full CPU node — only 4 cores.)

---

## TABLE 2 — All GPU configurations, all grids (s/step)

| Config | 100³ | 400³ | 800³ |
|---|---:|---:|---:|
| **Phase 4 (GPU-aware halos), 4×A100, 1 rank/GPU** | **0.337** | **2.085** | **8.184** |
| managed, 4×A100, 1 rank/GPU | 0.742 | 4.942 | 20.036 |
| managed, 1×A100, 4 ranks | 1.566 | 9.371 | 36.458 |
| managed + full port, 1×A100, 4 ranks | 1.566 | — | — |
| Phase 4, 1×A100, 4 ranks (wrong regime) | 2.628 | — | — |
| Phase 3b union-sync residency, 1×A100 (ABANDONED) | 16.9 | — | — |
| Phase 5 full port + union-sync, 1×A100 (ABANDONED) | 18.333 | — | — |
| Phase 3b narrow-sync, 1×A100 (BROKEN) | — | crashed | — |

---

## TABLE 3 — All CPU configurations (s/step)

| Config | 100³ | 400³ | 800³ |
|---|---:|---:|---:|
| CPU 4 cores | 0.35 | 4.220 | 16.496 |
| CPU 32 cores | — | 1.674 | 6.344 |
| CPU 64 cores (full node) | — | **1.658** | **6.164** |

**CPU saturates at ~32 cores** — 32→64 cores gains only 1.01× (400³) and 1.03× (800³). WRF LES is
memory-bandwidth-bound, and half the node's cores already saturate its bandwidth. Practical
consequence: a "full node" and a "half node" perform nearly the same for this workload.

---

## TABLE 4 — Phase 4 (GPU-aware halos) vs managed, same 4 GPUs

| Grid | managed | Phase 4 | Phase 4 speedup |
|---|---:|---:|---:|
| 100³ | 0.742 | 0.337 | **2.20×** |
| 400³ | 4.942 | 2.085 | **2.37×** |
| 800³ | 20.036 | 8.184 | **2.45×** |

Phase 4 is a consistent **2.2–2.5× win within the GPU world**, growing slightly with grid size.
This is the one clearly successful optimization of the project.

---

## TABLE 5 — Multi-GPU scaling (1 GPU → 4 GPUs)

| Config | 1×A100 (4 ranks) | 4×A100 (1 rank/GPU) | Scaling |
|---|---:|---:|---:|
| **Phase 4** @100³ | 1.566 (managed ref) | 0.337 | **4.65×** |
| managed @100³ | 1.566 | 0.742 | 2.11× |
| managed @400³ | 9.371 | 4.942 | 1.90× |
| managed @800³ | 36.458 | 20.036 | 1.82× |

**Managed scales poorly (1.8–2.1× on 4 GPUs) because every halo stages through the host.**
Phase 4 removes that and restores near-linear scaling (4.65× on 4 GPUs). This is why Phase 4
matters for any multi-GPU deployment (incl. the 10×V100 plan).

Note: Phase 4 on a *single* GPU with 4 ranks is *slower* (2.628 vs managed 1.566) — 4 ranks sharing
one GPU makes halo messages tiny and intra-GPU, so device-pack + cuda_ipc overhead exceeds the
host-migration it avoids. Phase 4 is for **1 rank per GPU**.

---

## TABLE 6 — Roofline / efficiency check (why the GPU loses)

| Quantity | 4×A100 | CPU node (EPYC 7763) | Ratio |
|---|---:|---:|---:|
| Aggregate memory bandwidth (approx. HW peak) | ~8.2 TB/s (4×2.04) | ~0.4 TB/s (8ch DDR4-3200) | **~20×** |
| Measured 800³ performance | 8.184 s/step | 6.164 s/step | **0.75×** (GPU slower) |
| ⇒ Implied GPU efficiency vs its own roofline | **~4%** | — | — |

**Interpretation:** the GPU has ~20× the bandwidth yet runs 1.3× slower ⇒ it is achieving only
~4% of what its hardware allows ⇒ the port is **overhead-bound, not compute/bandwidth-bound**
(many small synchronous kernel launches, managed page migration for host holdouts, serialized
halos). Large headroom exists *if* that overhead is removable — this is what the planned profile
(`PROFILING_AND_PIPELINE.md`) will determine.

---

## TABLE 7 — Correctness validation

| Test | Config | Result |
|---|---|---|
| Phase 4 vs managed (dry) | 4×A100, 100³, 20 steps, evolved state | **BIT-IDENTICAL**, worst rel diff **0.00e+00** across U,V,W,T,PH,MU,P; all finite |
| managed vs per-kernel-copy standard build | 40³, step 1 | bit-identical (0) |
| Kessler device vs host — dry/short (weak test) | 4×A100, mp_physics=1, 30 s | 0.00e+00 but **qc=qr=0** → scheme never activated; **test invalid** |
| Kessler device vs host — moist, 5 min | qv 16–18 g/kg, 300 steps | cloud formed (0.4 g/kg); **no rain** → sedimentation still unexercised |
| **Kessler device vs host — precipitating, 12 min** | qv 19–20 g/kg, 720 steps | **cloud AND rain form**; FMA-level agreement; **surface rain RAINNC identical (8.797e-3 mm)** → sedimentation recurrence validated |

### Kessler precipitating-case field diffs (device vs host)
| Field | host max | device max | max abs diff | rel diff |
|---|---:|---:|---:|---:|
| QVAPOR | 1.903e-2 | 1.903e-2 | 4.146e-6 | 2.18e-4 |
| QCLOUD | 1.163e-3 | 1.163e-3 | 3.758e-6 | 3.23e-3 |
| QRAIN | 9.873e-6 | 9.874e-6 | 3.929e-8 | 3.98e-3 |
| T | 1.265e+1 | 1.265e+1 | 4.736e-2 | 3.74e-3 |
| RAINNC (surface) | 8.797e-3 mm | 8.797e-3 mm | 0 | 0 |

Relative diffs look large only because the denominators are near-zero cloud/rain values; **absolute**
diffs are tiny (4e-6 cloud, 4e-8 rain) and consistent with FMA vs non-FMA arithmetic. Device kernels
use fused multiply-add; for strict bit-compare against CPU use `-nofma -Kieee`.

---

## TABLE 8 — I/O cost (not included in any s/step above)

| Measurement | Value |
|---|---|
| Normal step (100³, moist Kessler) | ~0.455 s |
| Step that writes history output | 1.710 s |
| **I/O stall per write** | **~1.25 s** |

All benchmark s/step figures above were measured with **no output written during timing** (history
interval longer than the run). So I/O is *not* part of the CPU-vs-GPU comparison. WRF's async I/O
("quilting", `nio_tasks_per_group`/`nio_groups`, code in `frame/module_io_quilt.F`) can hide this
stall in production runs but **will not change the CPU-vs-GPU result**.

---

## Provenance (job IDs → tables)

| Job | Produces | Log |
|---|---|---|
| 5252317 | managed+fullport 100³ = 1.566 | `build_managed_fullport.log` |
| 5254077 | Phase 4 1-GPU 100³ = 2.628 | `build_phase4.log` |
| 5254089 | Phase 4 & managed, 4×A100, 100³ | `multigpu_test.log` |
| 5254098 | Phase 4 bit-identical validation | `validate_phase4.log` |
| 5257562 | Phase 4 & managed @400³/800³ | `sweep_400_800.log` |
| 5257657 | Kessler build + dry-limit validation | `build_kessler.log` |
| 5257667 / 5257682 | Kessler moist & precipitating validation | `validate_kessler_moist.log` |
| 5257722 | **CPU 32/64-core node benchmark** | `cpu_node_bench.log` |
| (earlier) | managed/CPU 400³ & 800³ 1-GPU refs, union-sync, fullport | `build_perf400.log`, `build_fullport.log`, etc. |

## Measurement caveats (read before citing these numbers)
1. **The 4-core CPU column is not a fair baseline.** Early conclusions ("GPU 2× faster") used it and
   were wrong at node level. Always compare against a full CPU node (Table 1).
2. 100³ has **no** full-CPU-node measurement — the 100³ "CPU 0.35" is 4 cores only.
3. Runs are short (30 steps at 400³/800³; 40 at 100³), first 3 steps excluded. Warm-up on GPU is
   real (first step ~1.48 s vs 0.337 steady at 100³) — long production runs amortize it.
4. All GPU numbers use `mem:managed`; the abandoned explicit-residency variants are shown only for
   the historical record.
5. Single-node only. Inter-node (multi-node GPU, e.g. the 10×V100 plan) is **not yet measured**.
