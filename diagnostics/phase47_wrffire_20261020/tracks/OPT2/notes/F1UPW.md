# Phase 47 round 3, agent F1UPW: fire_upwinding 0/4/other + fire_upwind_split=1 on the device (2026-10-21)

Tree `tracks/OPT2/tree/WRFV4.8.0`. One file changed: `phys/module_fr_fire_core.F` (sha256 fb0427056ae9...).
Patch vs the OPT copy: `notes/F1UPW.patch` (+212/-6 lines). Nothing built or run.

## What changed
1. `fire_upwinding_on_device()`: was `split==0 .and. upwinding in {1,2,3,5..9}`; now `split==0 .or. split==1`
   (every fire_upwinding value). `fire_upwind_split=2` (Lax-Friedrichs) and any other split value still run the host
   `prop_ls_rk3`/`tend_ls`, which crash exactly as upstream.
2. `tend_ls_d`: the existing kernel is unchanged (source text identical) and still runs for split=0 with
   upwinding 1,2,3,5-9 (default 9). A second kernel runs when `fsplit/=0 .or. lcarry`
   (`lcarry` = upwinding not in {1,2,3,5..9}). It is the host `tend_ls` loop body statement for statement
   (verified by `diff` after renaming fp%x -> x, dx -> dx_l, module flags -> local copies): all 10 upwinding cases +
   `case default`, the `fire_upwind_split=1` branch (wind/slope advection, upstream `diffRy` in the x term kept),
   viscosity, CFL max as `reduction(max:tbmax)`. Added only: the carry block below, `rr=0.`/`ros_base=0.` per point
   (same as the existing kernel), and the crash branches removed (unreachable: split 2/other go to the host).
3. Host `tend_ls`: `diff2x=0.; diff2y=0.` before the loop (upstream fix, see below).

## The loop-carried diff2x/diff2y (proof)
For upwinding 0, 4 and `case default`, the interior branch writes only `grad`; `diff2x/diff2y` (used in `nvx,nvy`
-> `fire_ros` -> `rr`, and in the CFL bound) keep the value of the previous point in host loop order (j outer, i inner).
No other statement in the loop writes them, and every eno1 point (`i<ids+10 .or. i>ide-10 .or. j<jds+10 .or.
j>jde-10`) writes both. Hence the value at an interior point = the eno1 values of the LAST eno1 point before it in
loop order over the tile [its:ite]x[jts:jte]. The eno1 set per row is a left strip i<=ids+9, a right strip
i>=ide-9, or the whole row (j<=jds+9 or j>=jde-9); interior rows j in [jds+10,jde-10]. So for interior (i,j):
- `its<=ids+9`: source (ids+9, j) (left strip of the same row; i>=ids+10 so it precedes i, and no eno1 point between);
- else if `ite>=ide-9` and `j-1>=jts`: source (ite, j-1) (row j-1 ends in the right strip or is a full eno1 row);
- else if `jds+9>=jts`: source (ite, jds+9) (rows jds+10..j-1 contain no eno1 point when neither strip is in the tile);
- else: no eno1 point precedes (i,j) in the tile -> host value = routine-entry value.
The device evaluates the host's eno1 statements at the source point (`(lfn(+1)-lfn)/dx`, `(lfn-lfn(-1))/dx`, same in y,
`select_eno`): subtract, divide, compare/select only, no contraction possible, lfn is not written inside the loop, so
the result is bit identical to what the host carried. The 4-case formula was checked by brute force against a
sequential "last eno1 point" scan: 20,000 random domain/tile shapes, 0 mismatches.

## Upstream fix (ROUND3 rule: UB fixed in both paths)
Entry value of diff2x/diff2y is an uninitialised local in host `tend_ls`. It is read when the tile has no eno1 point
before an interior point: never with 1 patch (the tile starts at the domain edge), but with >=2x2 patches the patch with
its>=ids+10 and jts>=jds+10 reads it on its first row(s). Fix: 0. in host `tend_ls` (before the loop) and on the device.
Only affects upwinding 0/4/other; the default path never reads it.

## Not changed (pre-existing, recorded)
- `ros_base` for chaparral fuel (`ischap>0`, fuel cat 4 by default): fire_ros never sets it; host carries the previous
  point's value (data-dependent chain), device uses 0. per point. Same as the existing OPT kernel for upwinding 9;
  kept so the default path stays identical to OPT. Affects split=0 (`rr`) and split=1 (`te=-ros_base*grad`).
  case_hill uses fuel cat 1 (not chaparral), so the test does not see it.
- `rr` passed to `select_2nd` (case 5) is unused there: `rr=0.` as in the existing kernel.
- `module_fr_fire_model.F:316` comment still says "fire_upwind_split=0, fire_upwinding 1-3,5-9" (not my file).

## Transcendentals
None new: kernel 2 calls the same `fire_ros_pt` (powf) and `sqrt` as the existing kernel; host `tend_ls` -> `fire_ros`
runs host powf. Host-vs-device differences for the new options = device powf + FMA contraction only.

## Compile check (cc1.sh on derecho login, util -> phys -> core; outputs `tracks/OPT2/cc_F1UPW/`, base in `base/`)
| file | rc | NVFORTRAN-W (base) | severe | implicit copy |
|---|---|---|---|---|
| util | 0 | 0 (0) | 0 | 1 (=base) |
| phys | 0 | 0 (0) | 0 | 3 (=base) |
| core | 0 | 0 (0) | 0 | 6 (base 5; +1 = `tbmax` reduction scalar of the new kernel) |
New kernel: `default present`, no array copies; 0 malloc/free in the SASS of the object.
SASS (cuobjdump, `cc_F1UPW/sass_new.txt` vs `base/sass_base.txt`): every other kernel/function of the file identical
(only the file-name identifier line differs); the unchanged tend_ls_d kernel has an identical instruction multiset
after register/address normalisation (97 of 3722 lines reordered by scheduling), i.e. same FFMA/FMUL/MUFU set.
Lost-store scanner (phase 29, --loose): 0 candidates (`cc_F1UPW/scan_byref.tsv`).

## Test for the lead (case `case_hill/`, OPT bin = host path for these options, OPT2 bin = device)
Arms, each OPT vs OPT2, 1 GPU and 4 GPU (2x2), `fire_print_msg=0`:
1. `fire_upwinding=0` (namelist already has `fire_viscosity=0.4`);
2. `fire_upwinding=4`;
3. `fire_upwind_split=1` (upwinding 9);
4. default (upwinding 9, split 0): OPT2 must be byte identical to OPT (all wrfout frames);
5. `fire_upwind_split=2`: both must stop with `prop_ls: bad fire_upwind_split, Lax-Friedrichs not done yet`.
Compare LFN, TIGN_G, FIRE_AREA (also ROS, GRNHFX). Expected for 1-3: differences only from device powf/FMA
(small, at the front); repeat identity of OPT2 (run twice) must be byte identical. At 4 GPU, arms 1-2 may also differ
on the patch with its>=ids+10, jts>=jds+10 (first rows) because OPT reads the uninitialised entry value there.
