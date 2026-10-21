# FIX46A (candidate 1: phy_prep_part2 shcu tendency coupling)
File: dyn_em/module_big_step_utilities_em.F (OPT tree only). Patch: FIX46A.patch (vs PORT).
- Ported the 7 triple loops in `IF (config_flags%shcu_physics .gt. 0)` (RU/RV/RTH, RQV, RQC, RQR, RQI, RQS, RQG SHTEN)
  with `!$acc parallel loop collapse(3) async(1)` exactly like the RQ*CUTEN block; one `!$acc wait(1)` before the closing ENDIF.
  Statements, order, literals unchanged. Selector unchanged: shcu_physics=0 never enters the block (production unchanged).
- calculate_phy_tend lives in dyn_em/module_em.F (not my file); its R*SHTEN kernels (2453/2464/2475) already exist on device,
  their refaults were caused by the host loop here. No other R*SHTEN host loop in this file (grep).
- FMA: the only contractable expression is x/(c1h(k)*MUT(I,J)+c2h(k)) -> fma(c1h,MUT,c2h) on device (host -O2 without FMA
  would round the product). Divide itself is not contracted. So shcu=5 output may differ by <=1 ULP in R*SHTEN vs PORT.
  (The cu block above has the same expression.)
- Compile check: rc=0, warnings=0, severe=0 (base same). implicit_copy 409 -> 425: 16 new lines, same implicit
  copy/copyin [if not already present] style as the cu block (arrays managed, present at runtime = no copy).
- Scanner scan_byref --loose: 0 candidates.
- Run test: shcu_physics=5 case (PORT vs OPT same decomposition): compare wrfout RTHSHTEN-driven fields (T, QVAPOR, QCLOUD, U, V),
  expect byte identical or <=1 ULP; expect CPU faults in phy_prep_part2 (669/step) and the calculate_phy_tend RQI/RQS/RQGSHTEN
  fault stalls to vanish. Also a shcu=0 arm must be byte identical.
