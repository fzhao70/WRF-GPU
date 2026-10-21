# SOLDIAG (phase 46 stage 4 + MYNN selector widening)
Files: phys/module_diag_solar.F, phys/module_pbl_driver.F (selector only). Patch: SOLDIAG.patch. cc: cc_SOLDIAG/.

## Task A solar_diag
- `!$acc wait(1)` then one `!$acc parallel loop gang vector collapse(2) default(present)` per tile over (i,j) (num_tiles=1).
  Kernel is synchronous (no async), so outputs are visible to the host on return (rule 12).
- Integrate_1var/2var inlined as `!$acc loop seq` k loops (kts..kte-1), `rhodz` evaluated per k as
  rho*dz8w/(1.+qv) (same expression), accumulated in scalar acc_s, assigned after the loop (same order as the functions).
- MAXVAL(cldfrac3d(i,kts:kte-1,j)) -> seq loop with MAX from -HUGE. ghi_accum updated in the same kernel.
- `loop seq` is REQUIRED: without it NVHPC turned the k sums into reductions (first compile showed
  "implicit reduction(+:acc_s)"), changing summation order.
- Original Integrate_* functions left in the module (host, unused). sza keeps ACOS (device acosf: <=1 ULP unverified).
- Uninitialised locals: none read before written (outputs not written when branches are off, same as before).
- cc: rc=0, warnings 0 (base 0), severe 0, implicit_copy 0. scan_byref --loose: 0 candidates.
## Task B MYNN selector
Condition changed: dropped `.NOT. bl_mynn_tkeadvect`; `bl_mynn_edmf == 1` -> `(edmf==0 .OR. edmf==1)`.
Verified in module_bl_mynnedmf_gpu.F vs orig (MYNN/orig):
- edmf>0 gates: orig mynnedmf 765 -> gen 1422, driver 381/632 -> gen 7885/8112; edmf==1 / >1 sites in mynnedmf,
  mym_predict, mynn_tendencies match one to one (gen 19 vs orig 23; the 4 missing are mynn_mix_chem 5660/5694 and
  mynn_mix_scalars 5809/5823, dead blocks).
- edmf=0: DMP_mf not called; every array DMP_mf would have filled and later code reads (edmf_*1, sub_*, det_*, s_aw*, TKEprod_up)
  is zeroed at mynnedmf entry (gen 1140-1200 zeroing block, same as orig); driver zeroes maxwidth1/maxmf1/... and scatter
  of those is under edmf>0 as in orig. v4 PROOF.md only covers edmf=1; plume arrays (upw...) are read only inside DMP_mf.
- tkeadvect=.true.: gen 1048 `qke1=qke_adv1` runtime branch present; gen driver gathers qke_adv under tkeadvect (7933)
  else qke, scatters qke_adv every call (8106); qke_adv1=qke1 at 1611. The initflag>0/restart init block (orig 562-570) is
  removed, but initflag==1 runs on the host so qke_adv is initialised there. No host loop touches qke_adv on the GPU path
  (only perturbation add/remove, excluded by selector, and windfarm CASEs which are before the MYNN call and host/managed).
- icloud_bl: used only in module_radiation_driver (1617) and check_a_mundo; not in MYNN/driver/pbl driver. No GPU effect.
=> all checks passed; selector widened. cc: rc=0 warnings 0 severe 0 implicit_copy 28 (base 28).
## Run-time checks
solar_diagnostics=1 vs host (25 outputs, sza <=1 ULP); prognostics identical solar_diagnostics 0/1; MYNN with edmf=0 and tkeadvect=T
vs host MYNN oracle (module_mynn_oracle.F), P-H exact; repeat identity; t2_batch audit for QKE_ADV (plan stage 1) still open.
