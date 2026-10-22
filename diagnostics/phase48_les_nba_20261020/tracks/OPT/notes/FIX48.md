# FIX48 notes (phase 48 OPT, NBA) 2026-10-20, revision 2 (after job 7891175 failed byte identity)

File: dyn_em/module_sfs_nba.F only. Patch: notes/FIX48.patch (vs PORT).

## Root cause of the first OPT's mismatch (from PTX, `cuobjdump -ptx` of PORT cc_NBA vs OPT cc_FIX48)
Power-of-two exactness is not enough: when a register value replaces a stored one, the compiler picks a DIFFERENT multiplicand to contract
in `a*b + c*d`. Seen in the first OPT:
 - smnsmn: `0.25*X + 2.0*tmp*tmp` became fma(0.25, X, round(2tmp*tmp)) (PORT: fma(2tmp, tmp, smnsmn_loaded)).
 - mii M: ss13c*ss13c / ss12c*ss12c became one shared mul (CSE), so m11/m33 rounded that square and fused the other (PORT fuses it in both).
FMA-fusing the project step into M therefore changes rounding of m11..m33; m12/m13/m23 follow (smnsmn feeds all).
## What is now implemented (PTX-verified)
 - Cand 1 survives: halve kernels and kde-zero kernels removed; the project kernel computes `s/2.0` inline (merge(0.0,.,k+1.EQ.kde) for the kde level).
 - Cand 2 (fusing project+M) is DROPPED: M reads the stored projected values from the pool exactly as PORT. Pool shrinks 16 -> 8 slots (mii: 9 used,
   others 7-8). For m12/m13/m23 the own-point halved fields (ss12,rr12 / ss13,rr13 / ss23,rr23) are computed inline in the M kernel (`s/2.0`);
   mii keeps ss11/ss22/ss33 as stored pool arrays (inlining them re-created the shared-square contraction difference).
 - Cand 3 partly: smnsmn 4 loops -> 2 kernels (stage 1 stores 0.25*X; stage 2 does the three `+2*tmp*tmp` in order, fma(2tmp,tmp,sm) as PORT).
 - Cand 5: wait(1) kept at the end of calc_smnsmn and calc_m23 only (removed from mii/m12/m13).
Kernels per step: 2 (smnsmn) + 2 per routine x 4 = 10 (PORT 18).
## Verification done (static)
PTX opcode sequences of the 8 M kernels (PORT 509/559/891/917/1214/1240/1537/1563 vs new) are IDENTICAL (ops.py, own-halving 0.5 muls removed);
smnsmn stage 2 = PORT loops 2-4 chained; project kernels differ from PORT only by `fma(x,0.5,y*0.5)` replacing `x+y` of exact halves.
Compile check: cc_FIX48b: rc=0 warnings=0 severe=0, implicit copy lines 36 (managed grid dummies, none for pool arrays), scan_byref 0 candidates.
## Expected gain
Removes ~0.8 ms (halve+zero kernels, ~16 pool-array passes) + ~0.15 ms smnsmn/waits; project+M fusion (another ~0.8 ms) is lost.
## Test (lead)
Same as before: em_les 129^2 sfs1/sfs2 OPT vs PORT byte identical every step; 400^3 timing.

## Revision 3 (2026-10-21): pool size bug
Revision 2 allocated nba_pool with 8 slots but calc_mii passes 9 slices (ss11,ss22,ss33 + 6 projected): slice 9 was out of bounds
(garbage memory outside the device allocation -> page migration / races, non-deterministic, 9 s/step). Pool now 9 slots (ensure_pool bounds and ALLOCATE).
Other waits/queue use re-checked: all kernels async(1), same queue, slot reuse across routines is queue-ordered (as PORT). cc_FIX48b: rc=0, 0 W/S.
Not run locally (no private wrf.exe build); the lead's rebuild must show identity, determinism (repeat) and speed.

## Revision 4 (2026-10-21): MEASURED byte identical, repeatable (final)
Root causes of rev 2/3 (found by bisect builds in cc_FIX48c/{A,B,C} + PTX): (1) generator bug: stored projected arrays were assigned WHOLE-ARRAY
(`ss12c = 0.25*(...)` instead of `ss12c(i,k,j) = ...`) -> serial array statement per point, race, 17x slower, non-repeatable; (2) own-point halved fields
kept as register scalars changed fma pairing in M (m13/mii) -> now stored in the pool like PORT (pool 10 slots); (3) the 4-term sums in the project kernels were
a linear chain when halves/merge were inlined, PORT's compiler balances them ((a+b)+(c+d)); now written explicitly with that grouping (sfs_opt=2 m12 differed 1 ULP before).
Final design: cand 1 (halve + kde-zero kernels removed, inline `/2.0`, merge for kde level), cand 3 partly (smnsmn 4->2 kernels), cand 5 (waits only at the end of
calc_smnsmn and calc_m23). Cand 2 (project+M fusion) NOT done. Kernels/step 10 (PORT 18).
Test job 7893445 (infra/bisect2.pbs, binary cc_FIX48c/A/bin/wrf.exe sha c6939849.. -> rebuilt d.. see runs/7893445), em_les 129^2 10 s:
sfs1, sfs2, sfs1k3 on 1 GPU and sfs1, sfs2 on 4 GPU (2x2): OPT md5set == PORT md5set in all 5 configs, OPT r1 == OPT r2; mean s/step 0.556-0.568 both (no change at 129^2).
