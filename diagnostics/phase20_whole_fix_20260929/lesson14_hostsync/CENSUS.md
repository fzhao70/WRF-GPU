# Lesson 14 host-sync census (2026-09-30)

Source: phase-19 p3_cudampi trace (job 7623324, pre-B10 build, same dycore), rank0.sqlite, 50 ordinary steps.
nsys inflates the step (traced ordinary step 97.4 ms) so read SHARES only. No backtraces were recorded
(callchainId empty), so attribution is NVTX range + the kernel preceding the sync. Scripts: census.py, gaps.py
(outputs census_rank0.txt, gaps_rank0.txt, gaps_rank1.txt). No fresh trace, no build, no prototype.

## Host-blocking CUDA calls per ordinary step (rank 0)
| call | where | count/step | blocked ms/step (traced) | overlapped with GPU busy | blocked while GPU idle | category |
|---|---|---:|---:|---:|---:|---|
| cuStreamSynchronize | host (OpenACC `acc wait` after every non-async construct) | 909 | 40.95 (42% of traced step) | 35.98 | 4.98 | (iii) mostly, plus halo pack (i) |
| cuStreamSynchronize | inside MPI calls (Isend/Wait) | 30 | 0.96 | 0.85 | 0.12 | (i) |
| cuMemcpyAsync | inside MPI | 136 | 1.03 | 0.00 | 1.03 | (i) |
| cuMemcpyHtoDAsync | host | 39 | 0.43 | 0.05 | 0.38 | misc (Noah-MP/tile uploads) |
| cuMemPrefetchAsync | host | 29 | 0.36 | 0.05 | 0.31 | misc |
| cuMemcpyDtoHAsync | host | 8 | 0.27 | 0.11 | 0.16 | readbacks (adaptive dt etc.) |
| cuEventSynchronize | host | 59 | 0.12 | 0 | 0.12 | misc |
| cuCtxSynchronize / cudaDeviceSynchronize / cuMemcpyDtoH (sync) | none seen | 0 | 0 | | | |

Category (ii), error/diagnostic-only readbacks or syncs: none identifiable. All DtoH are 8 calls/step, 0.27 ms
(0.28% of traced step), same as the closed N11 finding. No CPU page-fault/migration events are recorded in this trace.

## What the 909 host syncs cost
A sync is harmless while the GPU is busy (36 of 41 ms overlapped). The cost is the GPU idle gap after each sync
(sync returns -> host code/launch -> next kernel starts):
- 906 gaps/step, **46.0 ms/step traced = 47% of traced step** (rank1: 45.8). Median 22 us, p90 93 us.
  All other inter-kernel gaps (~2950/step) total only ~2 ms.
- Split: 27.7 ms is host work between sync return and next launch API (host code, not removable by async);
  18.3 ms is launch-to-start latency that async queues would hide (upper bound, if EVERY sync were removed).
- By preceding kernel: halo pack kernels (f_pack_int_ikj 69.8 syncs, 11.3 ms; f_pack_int_ijk 35.8, 4.4 ms) = 15.7 ms,
  category (i), required before MPI send. surface_driver_2737 (2.9 syncs, 4.6 ms: host Noah/sfc code follows),
  zero_tend (53 syncs, 2.19 ms), set_physical_bc3d (76, 1.91), radiation_driver_2986 (3.8, 1.66),
  advect_scalar family (~135 syncs, ~3.3 ms), then a long tail <1 ms each.
- By NVTX: outside timed ranges 14.2 ms, surf_driver 9.0, rk_tend 5.0, rk_scalar_tend 3.6, micro_driver 3.2,
  physics_block 2.5, hor_diff 1.2, update_scal 1.2.

## Ceiling and gate
- (ii) error-only: ~0 (0.28% of traced step even if all DtoH removed). Gate fails for (ii).
- (iii) `acc wait` at construct exits: upper bound 30.3 ms traced (46.0 minus halo pack 15.7) = 31% of the traced step,
  but only the launch-latency part (<= ~18 ms total, <= ~12 ms excluding pack; ~12% of traced step, ESTIMATE)
  is hideable; it is spread over ~800 syncs across ~100 constructs, none above 2.2 ms (~2% of traced step).
  Removing them means adding `async` to hundreds of constructs with explicit waits before every host reader of
  managed arrays (host Noah/surface/radiation wrappers follow most of the big ones). That is a phase-16-style
  campaign, not one prototype, and the bit-identity/race risk is high.
- Decision: lesson 14 as stated (error-only readbacks) is falsified for this code: nothing to remove.
  The only sizeable sync-related item is the generic async campaign; no single change justified, so NO prototype built.
  Cheapest candidate if pursued: zero_tend (53 syncs, 2.19 ms traced = 2.2% share upper bound, ~1% hideable, ESTIMATE).
