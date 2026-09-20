# RRTMG on 4xA100: what the accepted changes do, and what limits the solvers now

Completed 2026-09-20. Timing job `7544669.desched1` (deg0071), profile job
`7544670.desched1` (deg0046). 250x250x60 real case, four A100-SXM4-40GB, four compute
ranks plus one quilting rank, timestep 40 s, STEPRA=8. Build ladder A0-A4 from
`README.md`; A4's RRTMG sources are byte-identical to committed HEAD
(`sw f09a48c8...`, `lw ad4674e3...`).

## 1. The accepted changes are worth -61.2% of radiation cost on A100

Fifteen unprofiled 60-step runs, history off, three interleaved orders (forward,
reversed, rotated). Statistics are over the **settled window only** -- see section 4.
Spread is half the range across the three repetitions.

| Arm | Cumulative change | Radiation step (s) | Ordinary step (s) | Incremental radiation (s) | vs A0 |
| --- | --- | ---: | ---: | ---: | ---: |
| A0 | stage-2c control | 3.7512 +-0.0062 | 0.1558 | 3.5954 +-0.0062 | -- |
| A1 | + SW `COLMAX` 512 -> 8192 | 2.8336 +-0.0018 | 0.1558 | 2.6778 +-0.0019 | -25.5% |
| A2 | + SW columns -> vector lanes | 2.1226 +-0.0018 | 0.1561 | 1.9665 +-0.0019 | -45.3% |
| A3 | + 39 SW transport-pool transposes | 1.9879 +-0.0033 | 0.1563 | 1.8316 +-0.0032 | -49.1% |
| A4 | + LW `routine vector` -> `routine seq` | 1.5502 +-0.0088 | 0.1567 | 1.3935 +-0.0085 | **-61.2%** |

Over a full eight-step radiation cycle the mean step falls **0.6052 -> 0.3309 s, a
1.829x speedup of the whole model**.

The V100 campaign's two results compose to -57.9%, close to the -61.2% measured here,
but **the composition is completely different** and the agreement is coincidental. See
section 3.

## 2. Where the time goes: kernel attribution

Nsight Systems, rank 0, GPU seconds summed over five warmed radiation calls.

| Arm | SW main kernel | SW geometry | SW launches/call | LW main kernel | LW geometry |
| --- | ---: | --- | ---: | ---: | --- |
| A0 | 10.180 | grid 500 x block 1 | 32 | 5.522 | grid 1000 x block 1 |
| A1 | 6.628 | grid 8125 x block 1 | 2 | 5.486 | grid 1000 x block 1 |
| A2 | 3.165 | grid 64 x block 128 | 2 | 5.493 | grid 1000 x block 1 |
| A3 | 2.481 | grid 64 x block 128 | 2 | 5.502 | grid 1000 x block 1 |
| A4 | 2.485 | grid 64 x block 128 | 2 | **3.363** | grid 1000 x block 1 |

Attribution is clean: LW main is flat at 5.49-5.52 s across A0-A3 and moves only when the
`seq` patch lands; SW main is identical in A3 and A4. Driver host time per call tracks the
timing job (A0 3.769-3.790 s, A4 1.474-1.512 s).

**In A4, LW (3.363 s) now costs more than SW (2.485 s).** LW is the new primary target.

### Launch geometry is arithmetic, not a device property

`nrowmax = max(1, COLMAX/niw)`, `ncol = nrowmax * niw`. With 4 ranks on 250x250 each rank
has `niw = 125` and 15,625 columns; every geometry above is reproduced exactly:

| | COLMAX | nrowmax | ncol | grid x block | launches |
| --- | ---: | ---: | ---: | --- | ---: |
| SW A0 | 512 | 4 | 500 | 500 x 1 | 32 |
| SW A1 | 8192 | 65 | 8125 | 8125 x 1 | 2 |
| SW A2+ | 8192 | 65 | 8125 | 64 x 128 | 2 |
| LW | 1024 | 8 | 1000 | 1000 x 1 | 16 |

No term is a function of the GPU. The same source on V100 requests the same shape; only
whether that shape *fills* the device changes.

## 3. Hardware counters: the two SW wins run in opposite directions

Nsight Compute, one warmed launch per arm, rank 0, step 9.

| Capture | Duration | grid x block | blocks/SM | Achieved occ. | Lanes/warp | SM tput | DRAM | L1 hit | IPC |
| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A0 SW | 63.42 ms | 500 x 1 | 8 | 7.02% | 1.00 | 19.6% | 0.94% | 98.3% | 0.81 |
| A1 SW | 684.55 ms | 8125 x 1 | 8 | 12.26% | 1.00 | 29.5% | 1.37% | 98.0% | 1.23 |
| A2 SW | 301.83 ms | 64 x 128 | 2 | 6.23% | 31.97 | 2.1% | 11.0% | 73.9% | 0.15 |
| A3 SW | 234.40 ms | 64 x 128 | 2 | 6.21% | 31.97 | 2.9% | 13.0% | 71.6% | 0.20 |
| A4 SW | 235.80 ms | 64 x 128 | 2 | 6.23% | 31.97 | 2.9% | 12.9% | 71.6% | 0.20 |
| A3 LW | 69.17 ms | 1000 x 1 | 8 | 10.60% | 1.00 | 13.4% | 0.73% | 85.7% | 0.75 |
| A4 LW | 41.63 ms | 1000 x 1 | 8 | 11.12% | 1.00 | 20.7% | 0.99% | 97.4% | 1.16 |

All kernels are at 255 registers per thread; theoretical occupancy is 12.50% throughout.
A0 SW reproduces the 2026-09-17 reference capture exactly (63.426 ms, 7.02%, 0.95% DRAM),
so these are directly comparable to it.

Three mechanisms, each different:

- **A0 -> A1 raised occupancy.** At block=1 the register limit allows 8 blocks/SM, so the
  A100 holds 864 such blocks. A0 launched 500 -- the device was 58% filled, achieving
  7.02%. A1's 8125 blocks saturate it, 12.26% of a 12.50% ceiling. Pure starvation relief.
- **A1 -> A2 *lowered* occupancy and won anyway.** block=128 costs 4 warps of registers per
  block, dropping to 2 blocks/SM and 6.23% occupancy -- but lanes per warp go 1.00 -> 31.97.
  Thirty-two times more useful work per resident warp beats halving the resident warps.
  **Occupancy alone predicts neither win; the product of resident warps and useful lanes does.**
- **LW `seq` is an instruction and locality win, not an occupancy win.** Occupancy barely
  moves (10.60 -> 11.12%). What moves is L1 hit rate 85.7 -> 97.4% and IPC 0.75 -> 1.16
  (+55%). This settles the question left open by the static analysis: the `seq` conversion
  removes 136 B of static shared and 824 B of stack but leaves registers pinned at 255, so
  the gain was never going to come from register relief -- it comes from locality.

This is why V100 mispredicted the composition. On V100's 80 SMs the same grid=500 puts 6.25
blocks per SM instead of A100's 4.6: **the bigger GPU is emptier at fixed grid**, so batch
size was a far larger lever here than there, and mapping-alone regressed there because the
batch was never raised with it.

## 4. A separate finding: the control has a 45-step transient

A0 does **not** run ordinary steps at one speed. It runs them at ~0.257 s for the first 45
steps and ~0.156 s thereafter, with the break always between step 45 and 46:

```
run 00 A0  steps 41-50:  3.835 0.258 0.258 0.256 0.222 0.156 0.156 0.156 3.741 0.156
```

Reproduced in all three A0 runs here, and in both clean repetitions of the earlier Phase-16
job `7531402` on a different node with history enabled. A1-A4 run at 0.156 s from step 2 and
never show it. Since A1 = A0 + the SW batch constant and nothing else, **raising `COLMAX`
removes a ~0.10 s/step penalty the control pays on steps that do not call radiation.**

This is not new, only larger than previously seen. The V100 LW campaign recorded the same
side-effect while measuring the LW batch: "LW's COLMAX has **none** of the managed-heap
side-effect SW's had, where COLMAX >= 4096 made non-radiation steps 10% faster"
(`../rrtmg_v100_port_20260917/candidates/LW_DIRECT/RESULTS.md` section 3). So it is an
established, reproducible property of the **SW** batch constant under `mem:managed`, worth
10% on V100 and ~39% here. The step-45 onset and the mechanism remain unexplained.

Consequences:

1. The section-1 table uses settled values only (A0's radiation calls at steps 49/57 and its
   ordinary steps from 46). The transient inflates A0's radiation and ordinary steps by
   similar amounts, so the arm deltas are robust either way.
2. **Phase-16's ordinary-step statistics need re-reading.** Its windows (steps 9-24, 41-56)
   straddle the break, which is why recomputation from those logs gives 0.217 s -- a blend of
   two regimes, not a steady-state number. The 2->4 GPU scaling ratios derived from those
   windows inherit the problem.
3. The nsys runs are 40 steps, entirely inside the transient. Radiation kernels differ only
   ~2% between regimes (3.83 vs 3.75 s), so the counter captures stand; A0's *dycore*
   timeline should not be compared against the other arms.

## 5. Ranked next work

1. **Re-test the LW lane mapping on A100.** LW is now the larger solver and runs 1.00 lane
   in 32 -- the exact waste that A1->A2 removed from SW for -52%. The V100 campaign rejected
   LW mapping, but V100 also predicted SW mapping would lose, and here it was the single
   largest win. The V100 verdict should not be inherited.
2. **Do not raise the LW batch.** LW launches 1000 blocks against a capacity of 864 and
   achieves 10.60% of a 12.50% ceiling -- it is already saturated. This is the A1-shaped
   experiment that cannot pay, and the arithmetic says so before any job is submitted.
3. **Sweep SW `COLMAX` upward on A100.** At block=128 the register limit gives 2 blocks/SM,
   so the A100 holds 216 blocks; SW launches 64, using ~30% of the machine. `COLMAX = 16384`
   at this domain collapses SW to one launch of 123 blocks. Watch resident memory: the pool
   footprint roughly doubles and has never been measured quantitatively.
4. **Make the SW batch device-adaptive rather than constant.**
   `ncol_target = numSMs x blocksPerSM x vector_length` is 27,648 on A100, 20,480 on V100,
   33,792 on H100; a fixed 8192 gives 64 blocks on all three. SW is cheap to convert -- its
   staging is already 159 runtime `allocatable, save` pools sized from `nslot`, with only 4
   references to the parameter. LW is not: 23 references, several dimensioning automatic
   arrays, and it does not need the change anyway.
   Note the ceiling is the domain: at 250x250 on 4 ranks only 15,625 columns exist per rank,
   so 216 blocks is unreachable; 500x500 and above is where SW could actually fill an A100.

## 6. What this campaign did not establish

- **Correctness was not run.** The `correctness` phase of the harness was not submitted. The
  SW combination was bit-identical across 292 fields in its V100 campaign; LW `seq` was
  **not** bit-identical under production flags (one-ULP FMA differences, exact under the
  no-FMA/IEEE oracle). Neither result has been re-verified against these A100 binaries, and
  A4 must not inherit Phase-16's bit-identity claim.
- The step-45 transient's mechanism.
- Resident-memory cost of any `COLMAX` increase.
- Whether filling the remaining 70% of SW's block slots actually pays. At 13% DRAM and 30%
  occupancy there is apparent headroom, but that is a projection.

---

# Addendum, 2026-09-20: correctness, and two new arms

Jobs: correctness `7545433.desched1` (A0-A4), builds `7545497.desched1`, relink
`7545577.desched1`, timing `7545578.desched1` (A0/A4/A5/A6), correctness `7545801.desched1`
(A4/A5). Two arms were added on top of A4:

| Arm | Change | Rationale |
| --- | --- | --- |
| A5 | SW `RRTMG_SW_COLMAX` 8192 -> 16384 | At `niw=125` the rank holds 15,625 columns, so 16384 stages them in ONE launch of 123 blocks instead of two of 64. Section 3 measured the A100 as able to hold 216 such blocks. |
| A6 | A4 + LW patches 02 + 03 + 05 | The best LW mapping arm the V100 campaign produced (-14.4% there vs `seq`'s -16.0%), rebuilt on A100 to test whether the rejection transfers to 108 SMs. |

Relink verification for both: **only `module_ra_rrtmg_lw.o` and `module_ra_rrtmg_sw.o`
differ among 747 archive members**, all seven external archives byte-equal to the seed,
10 standalone link objects restored. Binaries A4 `9532364e`, A5 `3698a4eb`, A6 `a50b02d0`.

## A1. A5 pays -7.55%; A6 is a regression

Twelve runs, three interleaved orders, settled window, history off.

| Arm | Radiation step (s) | Ordinary (s) | Incremental radiation (s) | vs A4 |
| --- | ---: | ---: | ---: | ---: |
| A0 | 3.7496 +-0.0063 | 0.1562 | 3.5934 +-0.0062 | +158.25% |
| A4 | 1.5476 +-0.0041 | 0.1562 | 1.3915 +-0.0039 | -- |
| **A5** | 1.4427 +-0.0052 | 0.1563 | **1.2864 +-0.0054** | **-7.55%** |
| A6 | 1.6004 +-0.0004 | 0.1560 | 1.4445 +-0.0005 | **+3.81%** |

A5 brings the total to **-64.20% below the stage-2c control**, and the eight-step cycle mean
to **0.6054 -> 0.3171 s, a 1.909x whole-model speedup** (A4 alone gave 1.829x).
Cross-job reproducibility is good: A4 measured 1.3915 here and 1.3935 in job 7544669 on a
different node, 0.14% apart.

**A6 settles the LW mapping question: the V100 rejection transfers, and A100 is MORE hostile,
not less.** On V100 the best mapping arm sat 1.6 pp behind `seq` alone (about 1.9% worse);
here it is 3.81% worse, reproducible to +-0.0005 s across three runs. The extra SMs do not
rescue it, because the coalescing still lands inside the low-duty-cycle cloud branches that
`patches/rrtmg_lw_column_port/README.md` identified. **The planned follow-on -- transposing
`s_fracs` (a 17-interface, ~53-site edit through `taumol` and 16 `taugb*` routines) -- was
gated on A6 closing the gap. A6 widened it, so that work is not worth writing.** Note also
that `s_taug` was never a candidate: it is not read inside `rtrnmc` at all, only written by
`taumol` and copied to `s_taut`.

## A2. Correctness

Whole-model, 301 `wrfout` variables, both time records (00:00 and 00:40), raw on-disk values
with netCDF4 scale/offset and auto-masking bypassed. All arms completed 60 steps with
`SUCCESS COMPLETE WRF`.

| Comparison | Verdict |
| --- | --- |
| A0 vs A0 repeat | **PASS, bitwise equal** |
| A4 vs A4 repeat | **PASS, bitwise equal** |
| A0 vs A1 (SW `COLMAX` 8192) | **PASS, bitwise equal** |
| A0 vs A2 (+ columns to lanes) | **PASS, bitwise equal** |
| A0 vs A3 (+ 39 pool transposes) | **PASS, bitwise equal** |
| A3 vs A4 and A0 vs A4 (LW `seq`) | **NOT bitwise equal**: 57 of 301 variables differ |

The whole SW column port changes no bits under production cc80 flags, and both controls are
deterministic. This extends the V100 campaign's 292-field result to this hardware rather than
inheriting it, and confirms that all arithmetic risk in A4 sits on the LW `seq` conversion
alone. A0-vs-A4 and A3-vs-A4 produce identical difference sets, as they must when A0 through
A3 are bitwise equal.

The LW `seq` differences are smaller on A100 than the V100 record measured:

| Field | V100 record | A100 (this job) |
| --- | ---: | ---: |
| fields differing | 60 of 292 | 57 of 301 |
| T / THM | 0.0864 K | **0.0368 K** |
| PH | 0.485 | **0.154** |
| PBLH | 45.7 m | **1.651 m** |
| HFX | 0.085 | **0.0633** |
| U / V | 0.0115 m/s | 0.0115 m/s |
| W | 0.00203 m/s | **0.00183 m/s** |

Four independent checks say this is chaotic divergence, not a defect:

1. **The initial record is bitwise identical in every field.** T, PH, GLW, SWDOWN, PBLH, TSK
   and QVAPOR all show exactly 0 differing elements at t=0 and differ only at t=40 min. A
   static or initialisation fault would appear in record 0.
2. **Dimensions, masks, metadata and global attributes are equal, and every value is finite**
   in both files. No NaN, no Inf, no changed fill pattern.
3. **`GLW` is physically sane**: 137.49 to 241.94, mean 213.89 W/m2. The cc70
   independent-thread-scheduling race that patch 01 guards against zeroes GLW outright; it is
   absent here on cc80.
4. **The `max_rel = 2.0` entries are sign flips of near-zero cells**, exactly as the V100
   record described. `max_rel = 2` means `a = -b`. The huge companion ULP counts (order 1e9)
   are an artifact of crossing zero in float32 and carry no magnitude information; `max_abs`
   is the meaningful column.

Accumulated fields carry the largest absolute numbers (`ACSWDNB` 1909.75, `ACHFX` 12.81) at
relative differences of 0.1% and 51%; `ACHFX` passes through zero, which is what produces the
large ratio. Instantaneous radiative fluxes are tight: `GLW` 6.1e-5 relative, `OLR` 1.4e-5,
`SWDNT` 2 ULP, `TSK` 4 ULP.

**A5 is bitwise equal to A4.** Job `7545801.desched1` (4 runs, exit 0) gives:

| Comparison | Verdict |
| --- | --- |
| A4 vs A5 | **PASS, bitwise equal** across all 301 variables and both records |
| A4 vs A4 repeat | PASS, bitwise equal |
| A5 vs A5 repeat | PASS, bitwise equal |

So `RRTMG_SW_COLMAX = 16384` is bit-preserving, as A1 predicted for a `COLMAX` change, and
A5 clears both gates: **-7.55% with zero bit change.**

## A3. Revised next work

1. **Adopt A5.** Bit-identity confirmed; a one-constant change worth -7.55%.
2. **Make the SW batch device-adaptive** rather than a constant, per section 5 item 4. A5
   shows the lever is real; 16384 is right for 250x250 on 4 ranks and wrong elsewhere.
   At 500x500 and above the rank holds enough columns to reach the full 216 blocks.
3. **The LW mapping path is closed on both devices.** Do not reopen it, and do not write the
   `s_fracs` transpose. LW's remaining lever is reducing live state -- splitting the kernel
   before `rtrnmc` so transport and coefficient preparation can map independently -- which
   does not depend on lane coalescing.
4. The step-45 managed-memory transient still has no mechanism.

---

# Addendum 2, 2026-09-20: the device-fill model is refuted

Arm A7 = A4 chain with `RRTMG_SW_COLMAX = 27648`, the block-occupancy target
`numSMs * blocksPerSM * vector_length` = 108*2*128. Build `7548274.desched1`, relink
`7548275.desched1` (only the two RRTMG objects differ among 747 archive members),
timing `7548280.desched1`.

Measured on **two** A100s with `nproc_x=2, nproc_y=1`, which keeps `niw=125` exactly as in
the four-rank runs but gives each rank 250 j-rows and 31,250 columns, so the cap is what
binds rather than the rank size. Both arms issue TWO launches, so launch count cannot
confound the comparison.

| Arm | COLMAX | columns staged | blocks | launches | Incremental radiation (s) | vs A5 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| A5 | 16384 | 16,375 | 128 | 2 | 2.5659 +-0.0069 | -- |
| A7 | 27648 | 27,625 | 216 | 2 | 2.5993 +-0.0066 | **+1.30%** |

Three repetitions each, three interleaved orders, non-overlapping ranges (A5 2.5611-2.5749,
A7 2.5922-2.6055).

**Filling the remaining block slots costs 1.30%; it does not pay.** The two measured steps on
this ladder are therefore:

    64  -> 128 blocks   -7.55%    (arm A4 -> A5, four ranks)
    128 -> 216 blocks   +1.30%    (arm A5 -> A7, two ranks)

So the A5 win is **escaping starvation**, not approaching residency, and there is a plateau
below full occupancy past which the larger staging footprint costs more than the extra
parallelism buys. This reproduces the non-monotonic, early-arriving plateau that the original
V100 `COLMAX` sweep already recorded in `phys/module_ra_rrtmg_sw.F`. **That sweep was the
better guide; the block-occupancy arithmetic in section 3 was not**, and the recommendation
in section A3 item 2 -- make the batch device-adaptive -- is withdrawn.

Two consequences:

1. **16384 does not need to grow with the domain.** The optimum is a column count near 16k,
   not a share of the device. At 500x500 on four ranks, 16384 stages 16,250 columns in 127
   blocks, already at the measured optimum. The adaptive-batch work would have targeted the
   wrong number.
2. **The peak is bracketed, not located.** All that is established is that it lies between
   64 and 216 blocks. A finer sweep (say 12288, 16384, 20480) would place it; the present
   evidence only says 16384 beats both 8192 and 27648.

The committed source comment and `patches/rrtmg_sw_column_port/README.md` asserted the
device-fill target and predicted the cap should rise at larger domains. Both were written
before this measurement and are corrected in the follow-up commit.

## Revised next work

1. `RRTMG_SW_COLMAX = 16384` is installed and correct; **do not make it adaptive.**
2. Optional: a three-point sweep to locate the plateau exactly. Low value -- the arms either
   side of 16384 are 8192 (-7.55% worse) and 27648 (+1.30% worse), so the remaining headroom
   is bounded by roughly one percent.
3. LW's lever remains reducing live state (splitting the kernel before `rtrnmc`). The lane
   mapping is closed on both devices.
4. The step-45 managed-memory transient still has no mechanism.
