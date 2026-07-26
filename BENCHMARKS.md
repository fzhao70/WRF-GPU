# WRF GPU Port — Benchmark & Evaluation Tables (all measurements)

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
> Current numbers, full 1→124-core and 1→8-GPU curves, and an explicit account of what changed
> (the GPU got *weaker* — V100 not A100 — and the CPU got *stronger* — Genoa not Milan):
> **`phase0/SCALING_EVALUATION.md`**, tables in `phase0/SCALING_TABLES.md`.
>
> Sections below are kept as the historical record of the A100-era measurements. §"Roofline
> reality" is likewise obsolete.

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
