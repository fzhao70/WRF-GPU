# Phase 16, stage 1 — overlap the halo exchange with interior compute

Written 2026-09-19, while stage 1a's A/B is on the node.  Records the design and the evidence
so none of it has to be re-derived.

## 1. The premise was tested before anything was built

`PLAN.md` aims stage 1 at the MPI idle term, which after stage 2c is **0.06925 s/step, the
largest single bucket**.  Overlap can only hide the part of that which is genuine wire time, so
the first thing built was a measurement, not a port.

`RSL_SKEW_PROBE` (job 7531472) decomposes the halo wait per rank per step, radiation off:

| | s/rank/step | share |
| --- | ---: | ---: |
| skew (absorbed by a barrier before the posts) | 0.01158 | 29.6% |
| residual (`MPI_Wait` after that barrier) | 0.02753 | **70.4%** |

The residual is "transfer **plus post-barrier jitter**" by the probe's own definition, so
`stage1/halo_pingpong.c` measured the transfer part directly — same ranks, same node, same MPI,
4 KB to 1 MB, host and device buffers.

| bytes | host | device (one GPU per rank) | device as % of the 237 us/call residual |
| --- | ---: | ---: | ---: |
| 65,536 | 8.27 us | 45.84 us | 19.3% |
| 78,000 | 9.16 us | **47.64 us** | **20.1%** |
| 262,144 | 26.60 us | 120.20 us | 50.7% |

`RSL_PROBE_WAIT_BEG/END` wraps up to **four** `MPI_Wait` calls (two neighbours x send+recv), so
four ~78 KB messages at 47.64 us is ~190 us against a 237 us residual.  **Transfer plausibly
accounts for most of the residual, so the premise holds.**

**Two traps in that measurement, both paid for.**  The device variant first failed to build
(`NVHPC_ROOT` is unset here; use `CUDA_HOME`).  Then it ran with **no GPU binding**, so all four
ranks landed on device 0 and ranks 0/1 ping-ponged inside one GPU: 168 us at 4 KB, 0.34 GB/s —
not a credible path, and contradicting this machine's verified 5.0 us / 11.95 GB/s RDMA figure.
Bound correctly it is 8x faster.  **The benchmark now prints each rank's device and PCI id** so
a misconfigured run cannot be mistaken for a result.

**Do not read the host/device gap as an argument for dropping GDR.**  Device MPI caps at
2.5 GB/s against 12 GB/s host, but turning GDR off was already measured on this machine and
makes WRF **4.5% slower** — the model pays explicit D2H/H2D copies that serialise against
compute.  A single-message microbenchmark does not overturn that.

## 2. Bit-identity is achievable, and that decided the tolerance

`PLAN.md` gate 4 says the `wrfout` tolerance must be agreed before starting, because stage 1 is
"not guaranteed bit-identical".  That is a caution about the general case, not a property of
these nests.  Splitting a nest into interior and boundary gives every output point the same
expression over the same inputs; only three things can move the bits:

* an explicit `reduction(...)` — splitting changes the reduction tree;
* a scalar accumulation across iterations — an implicit reduction;
* an array recurrence along the dimension being split.

`stage1/scan_split_eligibility.py` checked all 540 nests.  **All 57 halo-adjacent nests are
eligible; zero blocked.**

| routine | halo it follows | nests | eligible |
| --- | --- | ---: | ---: |
| `set_physical_bc2d` | halo sites | 14 | 14 |
| `advance_w` | small-step loop | 11 | 11 |
| `set_physical_bc3d` | 17 halo sites | 10 | 10 |
| `rk_update_scalar` | `HALO_EM_TKE_ADVECT` | 9 | 9 |
| `advance_uv` | `HALO_EM_B`/`PERIOD_BDY_EM_B` (12x/step) | 4 | 4 |
| `rk_update_scalar_pd`, `advance_mu_t`, `set_w_surface`, `bound_tke` | | 9 | 9 |

The reason is structural: WRF's dycore is **horizontally explicit, vertically implicit**.  Every
recurrence is in k — `advance_w`'s Thomas tridiagonal solve, `advance_mu_t`'s vertical omega
integral — and each (i,j) column is independent.  Stage 1 splits in i/j, the dimension the
scheme leaves parallel.  The only real reduction in the dycore, `w_damp`'s CFL max, is not
halo-adjacent.

**The scan over-flagged twice before it was right**, and both corrections matter: it flagged
recurrences regardless of dimension (a k-recurrence is irrelevant to an i/j split), and it
counted accumulation into `private` scalars (per-thread, not cross-iteration).  A control run
over all 540 nests fires **exactly once**, on `w_damp` — a detector that never fires would be
as useless as one that always fires.

**Therefore the gate is raw-bit identity, the same as stages 2a and 2c.**  No tolerance was
negotiated.  The residual risk is compiler contraction: the interior and boundary copies of a
body can be unrolled or contracted differently, so both may differ from the original single
loop.  A **bounds-only** split — identical body, identical nest shape, only start/end differ —
is what keeps that risk low, and the gate tests it directly.

## 3. Why the exchange must be split, and why one OpenACC queue still suffices

The obvious design — move interior compute ahead of the halo — **does not overlap anything**.
Queue 1 is in-order, so the pack would queue behind the interior kernels and the `acc_wait(1)`
inside the exchange would then wait for both.

Splitting the exchange fixes it without a second queue:

```
RSL_LITE_PACK          pack kernels on queue 1
acc_wait(1)            pack complete   <-- inside POST, BEFORE interior is launched
MPI_Irecv / MPI_Isend  posted; the NIC works
launch interior        async(1), non-blocking; the GPU computes
MPI_Wait               the host blocks here while the GPU is busy   <-- THE OVERLAP
unpack                 queue 1, after interior
launch boundary        queue 1, after unpack
```

One in-order queue, so ordering is correct by construction.  **This matters because stage 2b
established that NVHPC does not order the async queue against the synchronous one** — a design
needing a second queue would inherit that hazard.

## 4. Stage 1a: the infrastructure, proved separately

Stage 1a splits `HALO_EM_C`'s Y exchange and calls the halves **back to back, with nothing
between**.  It overlaps nothing and must be **bit identical and performance neutral**.  It
exists so that if 1b later fails a gate, the cause is the overlap and not the plumbing — the
lesson of stage 2b, where a large change failed and the mechanism could not be isolated.

Four files:

| file | change |
| --- | --- |
| `external/RSL_LITE/c_code.c` | `RSL_LITE_EXCH_Y_POST` / `_WAIT` added; the original `RSL_LITE_EXCH_Y` is preserved verbatim and still serves every other halo |
| `external/RSL_LITE/rsl_lite.h` | the two names registered in **all 3** mangling blocks, each suffix taken from the `RSL_LITE_EXCH_Y` line in its own block |
| `frame/module_comm_dm_1.F` | `HALO_EM_C_{post,wait}_sub` plus the window stash |
| `dyn_em/solve_em.F` | the small-step `HALO_EM_C` include becomes the two calls; two names join the `module_comm_dm` `ONLY` list |

**The halo subs are generated, not hand-written.**  They live in
`inc/REGISTRY_COMM_DM_1_subs.inc`, which `use_registry` regenerates every build and which git
does not track, so editing them would be undone.  `module_comm_dm_1.F` is tracked, supplies the
module context, and is re-exported wholesale by `module_comm_dm` — so no Makefile change.

**Two hazards handled rather than assumed away.**  `rsl_comm_iter` is a stateful generator whose
send/recv windows both halves need, and the wait half cannot re-run it without re-running
`RSL_LITE_INIT_EXCH` and clobbering the buffers.  So the post half **stashes the windows and
asserts it ran exactly one pass**, aborting rather than exchanging the wrong ones.  And the wait
half reads that explicit stash rather than module privates that merely happen to survive between
the two calls — correct today, silently wrong the moment anything else runs a halo in between.

## 5. Four of my own errors this stage, all caught before any number was claimed

* the caller scan's continuation join ran away on `#if`/`#endif` and comment lines inside
  continued statements — `solve_em.F` reported as **3 statements for 5,204 lines**;
* the eligibility scan over-flagged twice (dimension-blind, and private scalars);
* gate C asserted a **case-sensitive** count of names Fortran treats case-insensitively, and
  failed a correct port;
* the two new C entry points were never registered in `rsl_lite.h`, so the link failed with
  `undefined reference to rsl_lite_exch_y_post_` — **after all three source gates had passed**.
  Source assertions cannot catch a missing registration; only the link can.

Chasing the third turned up a real hazard: extending solve_em's `ONLY` list grew a line to
**130 characters** against free-form Fortran's **132**-column truncation.  Six more names would
have corrupted the list silently.  The gate now asserts no new over-length line.

## 6. Stage 1b, not yet built

Move `advance_mu_t`'s interior call between the two halves and its boundary call after, by
bounds only.  That is the first build where an overlap exists, and the first where bit-identity
is a genuine test rather than a near-tautology.  **Only after 1a passes both its gates.**
