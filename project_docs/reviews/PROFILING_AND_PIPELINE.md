# Profiling & Pipelining — analysis and plan (next step)

Written 2026-07-19. Captures the reasoning behind the next optimization step. Read alongside
`PROJECT_LOG.md` §9. Status: **planned, not yet run.**

## Why we are here
A full CPU node beats 4 A100s by ~1.3× (PROJECT_LOG §5). But 4 A100s have ~20× the CPU node's
memory bandwidth and still lose → the GPU runs at **~4% of its roofline** → it is **overhead-bound,
not compute-bound**. So the question that decides whether more GPU work is worthwhile:

> **Where does a GPU step actually spend its time, and is that overhead removable?**

We must profile before optimizing. Building a "pipeline" (overlap) blind is premature.

## The overhead suspects (what the profile must separate)
Every operation in our current port is **synchronous** — kernels launch on the default queue, halos
exchange synchronously, managed pages migrate on demand. So there is currently **zero overlap**;
each of these is paid back-to-back:
1. **Kernel-launch + sync latency** — hundreds of small kernels/step, each ~5–10 µs launch + a
   device sync. At small per-rank sizes this can dominate.
2. **Halo MPI** — pack → Isend/Irecv/Wait → unpack, serialized between compute kernels.
3. **Managed migration** — host holdouts (`advect_scalar_pd`, `w_damp`, surface driver) run on the
   CPU each step → their fields migrate D2H then H2D (page faults). Shows as HtoD/DtoH traffic.
4. **Actual kernel compute** — the useful work. If this dominates, the GPU is near its limit.

## The three "pipelines" (overlap strategies), mapped to the suspect they fix
- **Pipeline #1 — Output I/O ↔ compute.** WRF already has it (async I/O "quilting":
  `nio_tasks_per_group`, `nio_groups`; `frame/module_io_quilt.F`). Dedicated I/O-server ranks write
  while compute continues. **Caveat: I/O was NOT in our benchmark s/step** (history off during
  timing), so this does NOT close the CPU-vs-GPU gap — it only hides the periodic write stall
  (~1.3 s at 100³, measured) in long production runs. Low effort (namelist), do it for production.
- **Pipeline #2 — Halo comm ↔ interior compute.** Compute the domain interior while boundary cells
  are in flight over MPI. Fixes suspect #2. Real code change: split interior/boundary, async MPI +
  async kernels/streams. High value IF the profile shows a big MPI bucket.
- **Pipeline #3 — Async kernels/transfers + kernel fusion.** Put independent kernels and the
  host-holdout migrations on async `acc` queues (CUDA streams) so launch latency and migration
  overlap compute; fuse small kernels to cut launch count. Fixes suspects #1 and #3. Cheap-ish and
  broadly applicable IF the profile shows big gaps / migration.

## Decision rule (after profiling)
| Dominant bucket | Action |
|---|---|
| Halo MPI | build pipeline #2 (comm/compute overlap) |
| Launch+sync gaps | pipeline #3 (async queues) + fuse kernels |
| Managed migration (HtoD/DtoH) | port the remaining host holdouts (advect_scalar_pd, w_damp, surface driver) so nothing migrates |
| Kernel compute | GPU is near roofline → stop; CPU node is the better tool for this workload |

## How to profile (the job to run)
Short GPU run (e.g. 100³ or 400³, ~20–40 steps, 4×A100, 1 rank/GPU via `gpu_bind.sh`), with:
1. **Nsight Systems timeline:** `nsys profile -t cuda,mpi,nvtx,osrt -o prof_%q{OMPI_COMM_WORLD_RANK}
   ./wrf.exe` (one rank is enough; `--mpi-impl openmpi`). Gives the timeline: kernel durations,
   gaps between kernels (launch/sync), MPI call time, and **unified-memory HtoD/DtoH transfers**
   (the migration bucket). `nsys stats` summarizes CUDA API time, kernel time, memops.
2. **OpenACC per-region time:** `export NV_ACC_TIME=1` → prints per-kernel/data time at exit (cheap,
   no nsys needed for a first cut).
3. **Migration counts:** `export NV_ACC_NOTIFY=3` → logs data transfers to rsl.error.* (confirms
   which host holdouts still migrate and how much).
Report the four buckets as % of step time, then apply the decision rule above.

## Notes / gotchas
- Profile at a size where the per-GPU domain is realistic (400³/4 = 200×200×100 per rank), not just
  100³ (tiny, launch-bound — will over-attribute to launch overhead).
- `nsys` on Casper: load it from the CUDA/nvhpc module; write profiles to scratch (large).
- Managed memory transfers appear in nsys as "Unified Memory" HtoD/DtoH rows — that IS the host-
  holdout migration cost; quantify it before deciding to port `advect_scalar_pd` et al.
- Keep history_interval large during profiling so I/O doesn't contaminate the step timing.

## Honest expectation
If the dominant cost is launch gaps + migration (likely, given ~4% roofline), pipelines #3 + porting
holdouts could recover a large multiple and make the GPU competitive with / beat a CPU node. If it
is halo MPI, pipeline #2 helps but is more work. If it is genuinely kernel compute, the port is near
its limit and the CPU node remains the better tool — in which case the GPU value is only free/idle
capacity. The profile settles this before more effort is spent.
