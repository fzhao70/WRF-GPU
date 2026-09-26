# R-SW step 4a — SW kernel split (optics | solver): RESULT (2026-09-25)

**No measurable cost, BIT IDENTICAL to RLW3 under normal flags** (A/B 7598019: radiation 0.68799 -> 0.68952 s,
inside the 0.020 s floor; RLW3 p02 vs RLW4a p03/p04 wrfout byte-identical).
Change (`step4a.diff`, 45 lines, SW module only; LW = RLW3): `taumol_sw` hoisted out of `spcvmc_sw`
(new trailing arg `ido_taumol`) to end kernel S1; `laytrop/layswtch/laylow` in per-column pool slots.

Steady-state per radiation call, rank 0 (nsys 7598020, calls 2..4): S2 solver 0.230 s, S1 optics 0.133 s,
all SW 0.384 s, all LW 0.089 s.

Zero-fill kernel (`rrtmg_sw_10631`, 0.634 s in the 20-min total): **one-time first touch**, not steady state.
Job 7598593 (UM fault tracing): call 1 = 0.796 s with 24,405 GPU faults and 0 bytes migrated; calls 2-4 =
0.0022 s each, 0 faults (~1.5 TB/s). The pool is grow-only and allocated on the first call. The A/B's
3-step warm-up already excludes it. Every SW kernel is 2-3x slower on call 1 — quote per-call steady state,
not 20-minute totals.
