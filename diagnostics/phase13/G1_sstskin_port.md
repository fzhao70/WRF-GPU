# Phase 13A / G1 ORACLE — sst_skin GPU port

**Date:** 2026-09-15. **Reference commit (pre-port):** `039a7c8c06e9faf64c9abe317073e0be794bb5fb`
**Jobs:** 5941493 (v1), 5941498 (v2), 5941499 (v3 — the accepted run).
**Artifacts:** `oracle/` (`oracle.F90` = v3, `oracle_v1_badulp.F90.bak`,
`oracle_v2_maxvsmax.F90.bak`, `g1_oracle.pbs`, `g1_oracle.log`, `g1_oracle_v1v2.log`).

## 1. What the port claims

Two files changed: `phys/module_sf_sstskin.F` (the scheme becomes one `collapse(2)` kernel)
and `phys/module_surface_driver.F` (the two elementwise nests bracketing the call become
kernels). Two source changes beyond the directives, both argued output-neutral:

- `skinmax`/`skinmin` deleted. They accumulated `amax1`/`amin1` over the tile but their only
  consumer was a commented-out `print`; they were also the nest's only sequential dependence.
- the nest is j-outer/i-inner (was i-outer/j-inner). A pure interchange, no cross-point
  dependence.

**The claim is therefore: exact on the host, bounded on the device.** Host/device bit
identity is not claimed and is not achievable — the scheme drives `exp`, `sqrt` and `x**y`,
and the device libm diverges from the host's on exactly those (the slab probe measured EXP at
up to 2 ULP on 26% of arguments, identically under `nofma`).

## 2. Design

Three arms over one deterministic input set (LCG-filled, 120x96 tile):

| arm | source | where it runs |
| --- | --- | --- |
| PRE   | pre-port file, module renamed                       | host |
| POSTH | ported file with the `!$acc` lines commented out    | host |
| POST  | ported file, directive live                          | device (built `-acc=gpu`) |

PRE vs POSTH is the exactness test. PRE vs POST is reported against a **matched control**.

Inputs straddle every branch, and the census proves it rather than asserting it:

    CENSUS water land ust<0.01 dtwo>0 :   9600   1920   1728   5703

i.e. both sides of `xland>=1.5`, 1728 points below the `MAX(ust,0.01)` floor, and 5703 points
entering the `dtwo>0 .and. qn<0` warm-layer branch.

## 3. Result (v3, accepted)

    CODEGEN normal                      ndiff    maxabs      maxULP
      SSTSK  PRE vs POSTH (host)            0   0.0000E+00      0.00
             PRE vs POST  (device)          1   3.0518E-05      1.00
      DTW1   PRE vs POSTH (host)            0   0.0000E+00      0.00
             PRE vs POST  (device)          0   0.0000E+00      0.00
    CODEGEN nofma
      SSTSK  PRE vs POSTH (host)            0   0.0000E+00      0.00
             PRE vs POST  (device)          8   3.0518E-05      1.00
      DTW1   PRE vs POSTH (host)            0   0.0000E+00      0.00
             PRE vs POST  (device)        587   2.3842E-07   3591.00

**G1-EXACT: PASS** — both codegens, both output fields, `ndiff=0`.

Matched control, 33 realizations, every real input element stepped one binary32 ULP with
seeded random sign:

    normal  SSTSK device=3.0518E-05  ctl[min=6.1035E-05 med=6.1035E-05 max=6.1035E-05] 0.50x BELOW
            DTW1  device=0.0000E+00  ctl[min=9.5367E-07 med=1.1921E-06 max=1.4305E-06] 0.00x ZERO
    nofma   SSTSK device=3.0518E-05  ctl[min=6.1035E-05 med=6.1035E-05 max=6.1035E-05] 0.50x BELOW
            DTW1  device=2.3842E-07  ctl[min=9.5367E-07 med=1.1921E-06 max=1.4305E-06] 0.20x BELOW

Every field in every codegen is BELOW the control range or exactly ZERO. Nothing is within,
comparable, or outside. `3.05176E-05` is exactly one float32 ULP at ~300 K (2^-15) and
`6.10352E-05` is two.

Mutants, all four required to fail:

    m1_no_xland_mask      FAIL  sstsk 1920  dtw1 1203
    m2_no_dtw_writeback   FAIL  sstsk    0  dtw1 5913
    m3_flip_dtc_clamp     FAIL  sstsk 9599  dtw1    0
    m4_no_ust_floor       FAIL  sstsk 1423  dtw1  886

m2 and m3 each move only one field, which is the expected signature (m2 touches the `dtw1`
write-back, m3 the `dtc` clamp that only reaches `sstsk`); the overall verdict is FAIL for
each, which is what the gate requires.

## 4. Two rejected statistics, recorded because they nearly passed the wrong thing

**v1 (job 5941493)** computed "ULP" as the integer distance between raw bit patterns and
compared one device maximum against one control maximum. It reported **G1-ENVELOPE: FAIL**
under `nofma` (device 3591 vs control 462) while the same rows showed the device's absolute
deviation at *half* the control's. The integer bit distance is not a ULP count near zero, and
`dtw1` is clamped by `max(0.,dtw)`, so 0-vs-tiny pairs read as enormous gaps. The control also
swung 1512 -> 462 between codegens for no physical reason.

**v2 (job 5941498)** fixed the metric (`|a-b|/spacing(max(|a|,|b|))`, per field) but kept the
single-realization max-vs-max comparison, and still reported ENVELOPE: FAIL on `dtw1` under
`nofma` — 3591 ULP vs 462 ULP while device max-abs was 6x *smaller* than control max-abs. The
two metrics disagreed because each maxes over a different element: the comparison was
measuring sample size, not mechanism.

**This is the error the Noah-MP G1 already recorded** — a single-value 1-ULP control there
produced 5.29x-219.73x ratios that collapsed to 1.03-4.68x once matched. v3 adopts that
gate's shape: many random-sign realizations, per-field, verdict descriptive
(BELOW/WITHIN/OUTSIDE/ZERO), **no tolerance chosen anywhere**. Choosing a threshold after
seeing which one passes is the failure mode the four-gate chain exists to prevent.

## 5. Honest limits

- The control's `SSTSK` maximum is identical across all 33 seeds (`6.10352E-05` = 2 ULP), so
  for that field the control has **no spread** and "BELOW control range" reduces to the weaker
  statement *1 ULP < 2 ULP*. `DTW1` is where the control genuinely spreads
  (9.54E-07..1.43E-06) and the device sits 5x under its minimum.
- The tight control is a property of the scheme, not an artifact: sst_skin has no iterative
  solver, so it cannot show the chaotic amplification Noah-MP's canopy solve did.
- G1 tests the **scheme routine** in isolation. The two driver kernels in
  `module_surface_driver.F` are not exercised here; they belong to G3.
- v3 ran on casper36; v2 landed on casper25 (degraded). Irrelevant for bit-level results, and
  the node is recorded in the log either way.

## 6. Compile evidence (recorded here because `-w` normally hides it)

Both files recompiled with `-w` REMOVED and `-Minfo=accel` read in full: three kernels
generated, exit 0, no dependence warnings. Data clauses are tile-bounded, not whole-array:

    sst_skin_update 87: implicit copy(sstsk(its:ite,jts:jte)), copy(dtw1(its:ite,jts:jte))
                        implicit copyin(tsk,glw,gsw,hfx,qfx,emiss,xland,ust (its:ite,jts:jte))
    driver 1772:        implicit copy(tsk(...), tslb(...,:1,...)), copyin(sst(...), xland(...))
    driver 1787:        implicit copyin(sstsk(:,:), xland(...)), copy(tsk(...))

`sstsk(:,:)` at driver:1787 is whole-array because `SSTSK` is an OPTIONAL dummy and the
compiler cannot bound it — the same fallback the committed SLAB kernels show for
`achfx(:,:)`/`aclhf(:,:)`. For a 2-D field it exceeds the tile section only by the halo rim;
no workaround applied.

## 7. Next

G2 BUILD (one-object arms), then G3 MODEL on `phase13_real_case_1` (all-water, so the
`xland>=1.5` branch is taken at every point — its own exercise proof) with an `sst_skin=0`
null control and a land/masked-off arm, then G4 AUDIT re-deriving from pinned hashes against
`--reference-commit 039a7c8c06e9faf64c9abe317073e0be794bb5fb`.
