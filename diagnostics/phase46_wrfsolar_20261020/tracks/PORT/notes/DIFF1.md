# DIFF1: diff_opt=1 horizontal diffusion GPU port (stage D1)
Files changed: dyn_em/module_big_step_utilities_em.F only. module_em.F UNCHANGED (diff_opt=1 blocks 782-858, 1375-1414
contain only CALLs and scalar `khdq=3.*khdif`; no host loops). solve_em.F untouched (t2_batch condition unchanged).

Path per RK stage (diff_opt=1, km_opt=4): km via calculate_km_kh -> smag2d_km (already ported, diffusion_em);
rk_tendency (rk_step==1): horizontal_diffusion u,v,w + horizontal_diffusion_3dmp (theta) [were host];
vertical_diffusion_u/v/vertical_diffusion('w')/_3dmp only if bl_pbl_physics==0 (already ported, unchanged);
rk_scalar_tend (rk_step==1, per scalar, unless mix2_off): horizontal_diffusion 'm' [was host]; vertical_diffusion*/_mp only pbl=0 (ported).
No set_physical_bc/halo calls inside these blocks. km_opt=1 (constant K) = isotropic_km, not touched (xkmhd = constant, same routines).

Ported: horizontal_diffusion (4 branches u/v/w/else) and horizontal_diffusion_3dmp: each j,k,i triple loop ->
`!$acc parallel loop gang vector collapse(3) async(1)`; `!$acc wait(1)` before END SUBROUTINE (file convention).
Statements, order, literals unchanged. Bounds (config_flags) computed on host before kernels. No grid%, no locals
needing scratch (mrdx.. are scalars, auto-privatised), no uninitialised locals, no transcendentals, no STOP/WRITE.
Only the existing `name` dispatch stays host. No explicit present(): follows module_em/big_step convention for managed arrays
(4-D scalar slice `scalar(ims,kms,jms,im)` passed as explicit-shape dummy).
Diff_opt=2 path unchanged (these routines are only called for diff_opt=1).

Compile (cc1.sh): modified rc=0 warn=0 severe=0 implicit_copy=409; base rc=0 warn=0 severe=0 implicit_copy=396.
The +13 are "implicit copyin ... [if not already present]" on the 5 new kernels (same as all other kernels in the file; managed
memory = no copy). Logs: cc_DIFF1/, cc_DIFF1/base/.
Scanner scan_byref --loose: see cc_DIFF1/scan.tsv.

Risks / run-time checks: run diff_opt=1,km_opt=4 (and km_opt=1) vs host build; expect bit identity with -Mnofma on both
(else <=1 ULP). Compare U,V,W,T,QVAPOR + a scalar after 1 and many steps. Nested/specified/open/periodic bc variants only
alter host bounds. Per-call wait(1) adds 5 sync/step + 1 per scalar (rk_step==1 only); could be dropped later if surrounding host code is audited.
