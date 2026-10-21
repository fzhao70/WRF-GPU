# SMAG3 (km_opt=3 smag_km GPU port)
File: dyn_em/module_diffusion_em.F, routine smag_km only (patch: SMAG3.patch).
- 6 nests -> 6 `parallel loop gang vector collapse(3) async(1)` kernels, same statements/order/literals (`**0.5`, `**0.33333333` unchanged: libm question applies); `!$acc wait(1)` at routine exit (as smag2d_km).
- Automatic `def2` replaced by existing module scratch `smg_def2` (same bounds its:ite,kts:kte,jts:jte; same realloc/enter-data block copied from smag2d_km). No new scratch. km_opt 3 and 4 never run together.
- Private: tmp / mlen_h,mlen_v / deltas. config_flags not used in kernels; isotropic branch selected on host. No grid%.
- Host: nothing left. calculate_km_kh has no km_opt=3-only host loops; N2 before, cal_dampkm (damp_opt=1) after; wait(1) at exit covers any host reader.
- def2 only read inside the written range: no uninitialised reads. No transcendentals moved from host selectively (all of sqrt/pow now device for km_opt=3 only).
- km_opt=2/4 untouched (diff confined to smag_km).
- Compile: rc=0 warn=0 severe=0 (base: rc=0 warn=0 sev=0). implicit_copy count 431 vs 415 base: the added are `[if not already present]` implicit copyin/copy on 2-D/3-D dummies of smag_km, same as smag2d_km (managed arrays, no explicit present table; no whole-TYPE copies).
- Scanner scan_byref --loose: see cc_SMAG3/scan.tsv.
- Run-time test: em_les km_opt=3 (+sfs_opt=1), isotropic 0 and 1, GPU vs CPU/ host-base; compare xkmh/xkmv/xkhh/xkhv (wrfout via TKE-less diag) and u,w,theta; check no managed faults in smag_km.
