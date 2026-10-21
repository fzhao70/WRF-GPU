# NBA1 port notes (phase 48, stage 1) 2026-10-20

File changed: dyn_em/module_sfs_nba.F only (diff: notes/NBA.patch vs COMBINED2). module_sfs_driver.F and module_diffusion_em.F untouched.

## Ported
- calc_smnsmn: 4 triple loops -> `!$acc parallel loop gang vector collapse(3) [private(tmp)] async(1)`; `!$acc wait(1)` before RETURN.
- calc_mii / calc_m12 / calc_m13 / calc_m23: public interface unchanged. Each now = wrapper (`nba_ensure_pool` + call) + private `calc_X_k`
  with the 15/16/16/16 former automatic arrays as explicit-shape INTENT(INOUT) dummies bound to slices `nba_pool(:,:,:,n)` of one module pool.
  Kernels: halve (collapse 3), kde zero (collapse 2; mii, m12 only), project (collapse 3), M (collapse 3, private(delta,a,b); one per sfs_opt branch).
  Total 22 kernels (plan said 18: it counted one M loop per routine, the file has an M loop per sfs_opt branch). `!$acc wait(1)` before RETURN of each `_k`.
- Module pool `nba_pool(its-1:ite+1,kms:kme,jts-1:jte+1,16)`: REAL, ALLOCATABLE, SAVE, PRIVATE; `nba_ensure_pool` reallocates on bounds change + `enter data create` (cdd_tmp1 pattern). 16 slots, mii uses 15.
- Module constants c1,c2,c3,ce,cs copied to local scalars lc1..lcs at `_k` entry; kernel text uses the local names (same expressions/literals/order otherwise).
- calc_mij_constants unchanged (host). No grid%, no routine seq, no calls in kernels. Loop bounds, statements, order identical. `s12` quirk in calc_m12 sfs_opt=2 kept bit for bit.
- Kernels carry `present(<pool arrays used>)`. The other dummies (grid arrays, managed) have no data clause, as in module_diffusion_em.F; they show "implicit copy ... [if not already present]" (33 lines, all on managed grid dummies, none on pool arrays); under mem:managed these are no-ops. default(present) not used on them (managed arrays are not in the present table; same convention as cal_titau_*).

## Uninitialised locals
Pool slots are uninitialised (like the former automatic arrays); every element read by a kernel is written earlier in the same call over the same ranges (checked by index ranges per routine). No new reads of unwritten points.

## Dependencies checked
Inputs defor*, nba_rij, tke, rdzw, fnm, fnp are written/consumed on queue 1 (cal_deform_and_div NBA branches, async(1)); fnm/fnp/dx/dy host-set grid data. Host driver halos and set_physical_bc3d run after each calc_* which ends with wait(1).

## Compile check (cc1.sh, no -w)
base: rc=0 warnings=0 severe=0. port: rc=0 warnings=0 severe=0; 22 kernels generated; implicit copy lines 33 (managed dummies only, see above).
Scanner scan_byref.py --loose: 0 candidates (cc_NBA/scan.tsv).

## Transcendentals on device
`**0.33333333` (powf) per point, sqrt (IEEE), `**2` -> expected >1 ULP possible (plan 6.1, GPU-vs-GPU gating question).

## Run-time test must check
sfs_opt=1 and 2 (km_opt=2), em_les 129^2, 1x1/2x2 ranks, repeat identity; nvdisasm (malloc)/(free)=0 in calc_*_k; NVCOMPILER_ACC_TIME: no H2D/D2H in calc_*; m11..m23 vs host fallback (max ULP, hport/smnf variants); sfs_opt=0 unchanged; pool reallocation not triggered per step.
