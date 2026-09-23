
# -------------------------------------------------------------------------- RC
# cal_cldfra1 (module_radiation_driver.F:3833-4058), measured at 4.38% of all CPU page faults
# on the baseline -- the 7th largest host-fault source in the model, and the largest single
# un-ported live item in radiation.  icloud=1 selects it; it runs once per radiation call.
#
# NOT directives-only.  Its body holds PRESENT(F_QI/F_QC/F_QS) and PRESENT(F_ICE_PHY), which
# module_surface_driver.F:3386 already records cannot be evaluated inside a kernel.  They are
# hoisted into four locals set immediately before the nest -- the transformation the file's own
# stub comment at :4060 ("Residency WSM6 specialization; caller resolves all optional flags on
# the host") was written for and never implemented.
#
# CAVEAT, recorded because it is configuration-dependent: `weight` and `QCLD` are carried in a
# scalar that the host loop reuses across iterations.  With private() each thread starts them
# undefined.  Under mp_physics=6 every iteration takes the (F_QI .and. F_QC .and. F_QS) branch,
# which sets both before the tail reads them, so the two are equivalent HERE.  A configuration
# that fell through to the ELSE would read a carried-over value on the host and an undefined one
# on the device -- the host behaviour being a latent bug rather than intent.
RC = [
  ('cldfra1: declare the four hoisted presence flags', RAD, 'stmt',
   '   REAL    :: RHUM, tc, esw, esi, weight, qvsw, qvsi, qvs_weight, QIMID, QWMID, QCLD, DENOM, ARG, SUBSAT\n\n   REAL    ,PARAMETER :: ALPHA0=100., GAMMA=0.49, QCLDMIN=1.E-12,    &\n',
   '   REAL    :: RHUM, tc, esw, esi, weight, qvsw, qvsi, qvs_weight, QIMID, QWMID, QCLD, DENOM, ARG, SUBSAT\n   LOGICAL :: hasqi, hasqc, hasqs, hasfice\n\n   REAL    ,PARAMETER :: ALPHA0=100., GAMMA=0.49, QCLDMIN=1.E-12,    &\n'),
  ('cldfra1: hoist the PRESENT tests and put the nest on the device', RAD, 'stmt',
   '\n    DO j = jts,jte\n    DO k = kts,kte\n    DO i = its,ite\n      tc         = t_phy(i,k,j) - SVPT0\n      esw     = 1000.0 * SVP1 * EXP( SVP2  * tc / ( t_phy(i,k,j) - SVP3  ) )\n      esi     = 1000.0 * SVP1 * EXP( SVPI2 * tc / ( t_phy(i,k,j) - SVPI3 ) )\n      QVSW = EP_2 * esw / ( p_phy(i,k,j) - esw )\n',
   '\n    hasqi   = PRESENT(F_QI)\n    hasqc   = PRESENT(F_QC)\n    hasqs   = PRESENT(F_QS)\n    hasfice = PRESENT(F_ICE_PHY)\n!$acc parallel loop gang vector collapse(3) &\n!$acc private(RHUM,tc,esw,esi,weight,qvsw,qvsi,qvs_weight,QIMID,QWMID,QCLD,DENOM,ARG,SUBSAT)\n    DO j = jts,jte\n    DO k = kts,kte\n    DO i = its,ite\n      tc         = t_phy(i,k,j) - SVPT0\n      esw     = 1000.0 * SVP1 * EXP( SVP2  * tc / ( t_phy(i,k,j) - SVP3  ) )\n      esi     = 1000.0 * SVP1 * EXP( SVPI2 * tc / ( t_phy(i,k,j) - SVPI3 ) )\n      QVSW = EP_2 * esw / ( p_phy(i,k,j) - esw )\n'),
  ('cldfra1: ifouter uses the hoisted flags', RAD, 'stmt',
   '      ifouter: IF ( PRESENT(F_QI) .and. PRESENT(F_QC) .and. PRESENT(F_QS) ) THEN\n',
   '      ifouter: IF ( hasqi .and. hasqc .and. hasqs ) THEN\n'),
  ('cldfra1: F_ICE_PHY presence uses the hoisted flag', RAD, 'stmt',
   '         IF ( F_QC .and. .not. F_QI .and. F_QS .and. PRESENT(F_ICE_PHY) ) THEN\n',
   '         IF ( F_QC .and. .not. F_QI .and. F_QS .and. hasfice ) THEN\n'),
]
