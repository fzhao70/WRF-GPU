# Phase 16, stage 3 — batch the halo pack.  Survey only; nothing built.

## The target

Per rank per step, 4xA100, radiation off (phase-15 trace `g4_norad_lite.kernels.csv`):

| | launches/step | % of all launches | kernel s/step |
| --- | ---: | ---: | ---: |
| `f_pack_*` + `f_unpack_*` | **1372** | **43.0%** | 0.01584 |

The single largest launch source in the model, and disjoint from stage 2.

## How it is structured

`external/RSL_LITE/c_code.c:432` `RSL_LITE_PACK` is called **once per (variable, direction
`xy`, pack/unpack `pu`)**.  Each call handles up to two neighbours (`yp`/`ym` for `xy==0`,
`xp`/`xm` for `xy==1`) and issues one `F_PACK_INT`/`F_UNPACK_INT` per neighbour, so **one call
produces up to two kernel launches**.  A halo macro such as `HALO_EM_B.inc` expands to a run of
these calls, one per variable, and they all append into the *same* per-neighbour buffer at a
running offset (`yp_curs`, `ym_curs`, `xp_curs`, `xm_curs`).

`external/RSL_LITE/f_pack.F90` holds the kernels.  Only the `_ikj` variants carry OpenACC
(`:153`, `:422`, both `async(1)`); the other memory orders are host loops.  The `_ikj` pack is
a `collapse(3)` over `j,k,i` writing `outbuf((j-js)*(ke-ks+1)*(ie-is+1) + (k-ks)*(ie-is+1) +
(i-is) + 1)`, an index each element computes for itself, which is what makes the device buffer
layout identical to the host path and the exchange bit-identical.

## The batching shape this implies

Every call in one pack phase writes a *disjoint, contiguous* slice of one neighbour's buffer,
and the offset is already known at call time.  So the packs of a phase can be replaced by:

1. `RSL_LITE_PACK` appends a descriptor `{buf, js,je,ks,ke,is,ie, jms,jme,kms,kme,ims,ime,
   curs}` to a per-neighbour list instead of launching;
2. at the existing `acc_wait(1)` point at the top of `RSL_LITE_EXCH_{X,Y}`
   (`c_code.c:1045,1092`) and `RSL_LITE_EXCH_PERIOD_{X,Y}` (`period.c:388,443`), one kernel per
   neighbour walks the descriptor list and packs everything.

Those four sites are already the phase boundary, so the hook point exists and needs no new
synchronisation.  The descriptor list has to be device-visible (`acc_malloc`, as `outbuf`
already is).  The kernel becomes a 2-D launch over (descriptor, element) or a flat launch with
a prefix-sum lookup; either way each element still computes its own index, so **the buffer
layout is unchanged and the exchange stays bit-identical by the same argument that made the
original GPU pack bit-identical.**

## Why this is NOT directives-only, and what that costs

It changes C and Fortran interfaces in `external/RSL_LITE/` — which is in the parent repo, not
a submodule, so it travels as an ordinary diff.  Bit-identity is still the right gate (the
layout argument above), but it is no longer *guaranteed by construction*, so gate 4 carries
more weight here than it did in stage 2.

## Do not size this before stage 2a is measured

Stage 2a puts the dycore on `async(1)`, the same queue the pack already uses.  After it lands,
the pack's *launch* overhead is largely hidden by the queue.  What batching would still buy is
(a) the 0.01584 s/step of pack kernel time, since 1,372 small kernels are less efficient than a
few large ones, and (b) the host-side cost of 1,372 `RSL_LITE_PACK` C calls — for which
`c_code.c:46` already has a dedicated `RSL_LITE_PACK host` probe timer that should be read
before any of this is designed further.

**So: measure stage 2a, then re-read that probe, then size stage 3.**  This is the plan's own
stage-4 re-measure, pulled forward because it decides how much stage 3 is worth.

## The probe already in the tree answers both stage 1 and stage 3 — run it first

`external/RSL_LITE/rsl_skew_probe.h` is an opt-in build (`-DRSL_SKEW_PROBE`, via
`export RSL_SKEW_PROBE=1`) that is already written and already wired into the four call sites.
It reports four accumulators, and two of them decide questions currently open in this phase:

* **`rsl_probe_pack_s` — the host-side cost of `RSL_LITE_PACK` itself.**  That is precisely
  what stage 3's batching removes, and it is the number that should size stage 3 instead of a
  launch count.  Its own header notes: *"After B1 the pack kernel is async(1), so the
  entry-to-exit time of this routine is essentially pure HOST work plus a non-blocking launch."*

* **`rsl_probe_skew_s` vs `rsl_probe_wait_s` — the decomposition of `MPI_Wait` into rank skew
  and genuine transfer.**  An `MPI_Barrier` immediately before the Irecv/Isend posts absorbs
  the skew; whatever `MPI_Wait` still costs after it is transfer.

**That second one is the stage-1 go/no-go.**  Stage 1 (overlap the halo exchange with interior
compute) is the plan's largest and hardest item, aimed at 0.03414 s/step of MPI idle.  It pays
only if that idle is *transfer latency*.  If it is *rank skew* — the peer has not reached its
Isend because it is still running host-side pack code — then overlapping buys nothing and the
fix is to shorten the host critical path, which is stage 3's job, not stage 1's.

The header already states which way the indirect evidence points, from the 400^3 4xV100 data:

> from 100^3 to 400^3 the per-rank halo face grows 4x but MPI_Wait per call grows only 1.63x
> (207.9 -> 338.7 us), implying ~48% of it is size-independent; and the whole halo volume is
> ~55 MB/step, which is 1-11 ms of transfer even on a slow link, not 160 ms.

**It also names a candidate fix far cheaper than batching.**  `RSL_LITE_PACK` redoes
`MPI_Comm_f2c` and `MPI_Cart_shift` on *every one of its ~996 invocations per step*
(`c_code.c:466,500`, timed separately as `rsl_probe_topo_s`), which the header calls "the
suspected bulk of that host cost".  Caching the communicator and the four neighbour ranks is a
few lines and risks nothing numerical.  **If `topo` is most of `pack`, do that before designing
any descriptor-list kernel.**

**Recommended order, revised:** stage 2a (running) -> one `RSL_SKEW_PROBE` build and run ->
then decide stage 3's shape and stage 1's fate from measured numbers rather than launch counts.
The probe build is one extra compile and one short job, and it is the cheapest information in
the phase.  Note the probe's own caveat: the barrier serialises what was pipelined, so its
totals are a decomposition and **must never be quoted as s/step**.

## Post-stage-2a census — the kernel-time upside is small

Paired Nsight UVM traces from A/B job 7531128, rank 0, per step:

| | baseline | stage 2a |
| --- | ---: | ---: |
| total launches | 3246 | **3246** |
| total kernel time | 0.07941 s | 0.07735 s |
| `f_pack`/`f_unpack` launches | 1372 | **1372** |
| `f_pack`/`f_unpack` kernel time | 0.00510 s | **0.00472 s** |

**Launch count is unchanged, as it must be** — async removes barriers, not launches.  Kernel
time fell 2.6% overall because GPU page faults taken during a kernel are charged to that
kernel's duration and stage 2a took some of those away.

**The halo pack is 42.3% of the launches but only 6.1% of the kernel time (0.00472 of
0.07735 s/step).**  So the most batching can recover on the device side is a fraction of 4.7
ms/step, and only the part that comes from 1,372 small kernels being less efficient than a few
large ones — not the whole 4.7 ms, which is real work that still has to happen.

(Note the earlier `g4_norad_lite` trace charges the same kernels 0.01584 s/step.  The two
traces attribute differently; the paired UVM pair above is the internally consistent one and is
what stage 3 should be sized against.)

**This moves the case for stage 3 almost entirely onto the HOST side** — the cost of making
1,372 `RSL_LITE_PACK` calls per rank per step — which is what `rsl_probe_pack_s` measures and
why the probe run must come first.


## MEASURED 2026-09-19 — this section's hypotheses were wrong.  See PROBE_RESULTS.md.

The probe was built (job 7531221) and run (job 7531242).  Both of the leads above are closed:

* **`topo` is 1.6% of the pack host cost, not "the bulk".**  Caching the communicator and the
  neighbour ranks is worth 0.00013 s/rank/step.  Do not write it.
* **Skew is 30.1% with radiation off, not dominant.**  The header's 400^3 4xV100 physics-off
  reasoning does not carry to 250x250x60 4xA100 with physics.  Stage 1 is not dismissed.

What survives, and it is the useful part: **`RSL_LITE_PACK`'s host cost is 0.00836 s/rank/step,
5.0% of the stage-2a step**, at 6.1 us across 1,380 calls.  That is stage 3's target.  The
device side is secondary: the pack kernels are 42.3% of launches but 6.1% of kernel time.


## RE-SIZED 2026-09-19 after stage 2c — stage 3 is now MARGINAL

Probe 2 (job 7531472) re-measured on the stage-2c binary:

    RSL_LITE_PACK host   0.00836 -> 0.00369 s/rank/step   (6.1 -> 2.7 us/call)

**Stage 2c removed 56% of stage 3's target with two `async(1)` clauses**, because the dominant
term was the implicit barrier at the end of each unpack call, not the packing work.

What is left is 0.00369 s/rank/step = **2.3% of the step**, of which batching can realistically
recover 1-2%.  Against that: a C+Fortran restructuring of external/RSL_LITE, loss of
bit-identity-by-construction, and an unsolved flush point for the LAST unpack of a halo (the
pack has the existing acc_wait(1) in RSL_LITE_EXCH_*; the unpack has nothing after it).

**Do stage 2b first, and settle stage 1.**  See PROBE_RESULTS.md, "What this does to stage 3".
