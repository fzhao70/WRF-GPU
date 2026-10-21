# FIX47B: open lateral BCs on the all-GPU advection path (PROFILE candidate 1)

Agent FIX47B, 2026-10-20. Tree `tracks/OPT/tree/WRFV4.8.0`, file `dyn_em/module_advect_em.F` only.
Patch: `tracks/OPT/notes/FIX47B.patch` (diff -u against the PORT tree copy; PORT copy = COMBINED2 base copy, cmp identical).

## What changed

1. Selector in `advect_u`, `advect_v`, `advect_scalar`, `advect_w` (4 identical lines):
   `adv_gpu = h5 .AND. v3 .AND. .NOT.(polar .OR. open_xs .OR. open_xe .OR. open_ys .OR. open_ye)` became
   `adv_gpu = h5 .AND. v3 .AND. .NOT. polar`. Polar stays on the host path.
2. The 20 open-BC radiative strip loops after `horizontal_order_test` (the only open-BC-specific host loops in these
   routines; the h5 and v3 sections were already device kernels for every BC type, and their `open_*` references only set
   scalar index bounds) got a directive line each. Statements, loop order and loop bounds are unchanged:

| routine | strip | directive |
|---|---|---|
| advect_u | open_xs, open_xe (j,k) | `parallel loop gang vector collapse(2) private(ub)` |
| advect_u | open_ys, open_ye (i outer with mrdy/ip/im, k inner) | `parallel loop gang private(mrdy,ip,im)` + `loop vector private(vw,vb,dvm,dvp)` |
| advect_v | open_ys, open_ye (i,k) | `collapse(2) private(vb)` |
| advect_v | open_xs, open_xe (j outer with mrdx/jp/jm, k inner) | `gang private(mrdx,jp,jm)` + `loop vector private(uw,ub,dup,dum)` |
| advect_scalar | open_xs, open_xe (j,k); open_ys, open_ye (k,i) | `collapse(2) private(ub)` / `private(vb)` |
| advect_w | each side: k=kts+1..ktf loop (collapse(2)) and the separate k=ktf+1 loop (1-D) | `private(uw,ub)` / `private(vw,vb)` |

   Every directive carries `if(adv_gpu) async(1)`: on the GPU path the strips run on queue 1 in program order (after the
   h5 kernels, before the v3 kernel), so the read-modify-write order of `tendency` at the strip corners (x strip then y strip
   at (its,jts) etc.) is the same as on the host; when `adv_gpu` is false (h6/h4/h3/v5..., polar) the construct runs on
   the host exactly as before, after the existing `!$acc wait(1)`.
3. Within one strip every `tendency` element is written once and only read by its own iteration; other arrays are read only.
   No reductions, no new locals, no new module data, no device calls, no transcendentals.

Not changed: `advect_scalar_pd` already had device open-BC strips (same pattern, unconditional async(1)); the WENO/mono/
wenopd routines have no device path and no adv_gpu selector (host routines; out of scope). Polar blocks unchanged.

## Production byte identity (static evidence)
- Production configs (specified/nested, h5/v3) never enter the `IF(open_*)` blocks and `adv_gpu` keeps its value (.TRUE.),
  so they execute the same statements in the same order.
- SASS of all 67 pre-existing kernels in the file (base vs OPT, names and branch labels normalised): 67/67 identical
  (`tracks/OPT/cc_FIX47B/fma/existing_kernels_sass_identical.txt`). 20 new kernels only.

## Host (PORT) vs device (OPT) arithmetic on open BCs
Compared the PORT host scalar loops (objdump of a `-gopt` compile) with the new kernels' SASS (`tracks/OPT/cc_FIX47B/fma/`):
- Per-iteration FMA/MUL/ADD/MIN counts match for all 20 strips. Operand-level dataflow checked for advect_u xs
  (`fma(c1,mut,c2)`, `fma(-cb,X,ru)`, min, `rdx*ub`, `t - (rdx*ub)*d`), advect_u ys (`vb*d` MUL, `fma(dvm+dvp, 0.5u, vb*d)`,
  `fma(-mrdy,X,t)`), advect_scalar xs (`ub*d` MUL, `fma(field, ru-diff, ub*d)`, `fma(-rdx,X,t)`) and advect_w k=ktf+1
  (`fma(2-fzm, S1, -(fzp*S2))`, `w*Y` MUL, `fma(ub,d,..)`, `fma(-rdx,..,t)`): identical contraction on host and device.
  advect_v strips have the same op counts as the matching u/scalar patterns. Only difference: host hoists the loop-invariant
  `2.-fzm(k-1)` (same value).
- Residual non-FMA differences: device instructions are `.FTZ` (denormals flushed; the host flush mode was not checked) and `FMNMX` vs
  `vminss` may differ in the sign of a zero result. Both matter only for denormal/±0 operands.
- Expectation for test (a): byte identical; if not, differences should be <=1 ULP at the first boundary rows/columns.

## Compile check / scanner
- `cc1.sh`: rc=0, warnings 0 (base 0), severe 0. implicit_copy 251 -> 307: the 56 new lines are the file's usual
  `implicit copyin/copy(...) [if not already present]` on managed dummies (same convention as the existing h5/v3 and pd
  strip kernels). All sections are narrowed (strip planes, e.g. `tendency(its,kts:ktf,jts:j_end)`); the widest are
  `rv(:,kts:ktf,jts:jts+1)` / `ru(its:its+1,kts:ktf,:)` (2 planes, from ip/im, jp/jm). No `(:,:,:)`, no config_flags in the
  new kernels. Logs: `tracks/OPT/cc_FIX47B/module_advect_em.log`, base `tracks/OPT/cc_FIX47B/base/`.
- `scan_byref.py --loose`: 0 candidates (`tracks/OPT/cc_FIX47B/scan_byref.tsv`).

## Async / drain notes
- With adv_gpu now true for open BCs, the entry/mid `!$acc wait(1)` are skipped and the exit drain is skipped inside a
  SER/T2 batch (as for specified BCs). No caller (module_em.F, solve_em.F) has open-BC-specific host code; rhs_ph open strips
  are already device kernels. hill_simple has km_opt=2, so `t2_batch` is false there anyway.
- Unrelated to this fix: the git checkout has commit e10236ed4 (IDLE: skip host vflux zeroing in advect_v/advect_w for
  v_order 3) that is NOT in the COMBINED2/PORT/OPT trees; those two host loops on a managed automatic array still run here.
  This patch does not touch those lines (they merge independently).

## Tests for the lead
(a) em_fire hill_simple (open BCs, h5/v3, moist/scalar_adv_opt=1), fire off (ifire=0) and fire on, 1 A100, OPT vs PORT:
    wrfout byte identical expected (all fields; U, V, W, T, QVAPOR, TKE first). If not identical, report max ULP and where
    (expect only i=1/ide-1, j=1/jde-1 rows). Timing: expected ~0.169 -> ~0.035 s/step (periodic proxy ceiling 0.0337);
    nsys CPU faults in advect_* should drop from 726/step to ~0.
    Also hill_big 4 A100 (2x2): interior ranks never run strips, boundary ranks do; OPT vs PORT byte identical, s/step.
(b) Production 5 km coast/ocean + CONUS 2 h, OPT vs PORT: byte identical (no open BCs: unchanged statements; 67/67 kernels
    same SASS).
(c) em_les periodic: OPT vs PORT byte identical, step time unchanged.
