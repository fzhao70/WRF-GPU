#!/usr/bin/env python3
"""Phase-17 candidate definitions.  Data only; make_candidate.py does the work.

A candidate is a name -> list of hunks.  Each hunk is

    (label, path, kind, anchor, replacement)

`anchor` must occur EXACTLY ONCE in `git show HEAD:<path>`; it is replaced by `replacement`.
`kind` is either

  'acc'  the replacement differs from the anchor only by added `!$acc` lines.  The generator
         proves this by stripping every `!$acc` line from both and requiring byte equality, so
         the hunk cannot change an executable statement, a bound, a guard or an expression.

  'stmt' the replacement changes executable statements.  The generator prints the exact diff
         and records its sha256; bit-identity then has to be MEASURED, not assumed.

Candidates never touch the repository working tree.  Sources are regenerated from HEAD.
"""

SD  = 'phys/module_surface_driver.F'
IRR = 'phys/module_irrigation.F'
P1  = 'dyn_em/module_first_rk_step_part1.F'
RAD = 'phys/module_radiation_driver.F'
LW  = 'phys/module_ra_rrtmg_lw.F'
SW  = 'phys/module_ra_rrtmg_sw.F'
NMP = 'phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90'

ACC2 = '!$acc parallel loop gang vector collapse(2)'

# --------------------------------------------------------------------------- cu
# Guard the cumulus_driver call when no cumulus scheme is selected.
#
# module_cumulus_driver.F:799 is `IF (cu_physics .eq. 0) return`, but everything the routine
# executes before reaching it writes only to LOCALS: pattern_spp_conv=0. and field_conv=0.
# (two full ims:ime,kms:kme,jms:jme automatics, zeroed on the host every step), spp_conv,
# l_flux, curr_secs_pass, cudt_pass, cudtacttime_pass, adapt_step_flag_pass, tmppratec
# (=pratec, a 2-D copy), trigger_kf and dx_factor_nsas.  None is an actual argument, so
# skipping the call writes nothing that the baseline wrote.  That makes bit-identity a
# prediction from reading the callee -- the A/B is what tests it.
#
# Measured: cu_driver_tim = 0.00560 s/step, 100% host, 0 kernels, 0 launches.
CU = [
 ('guard the cumulus_driver call on cu_physics /= 0', P1, 'stmt',
  "BENCH_START(cu_driver_tim)\n"
  "      CALL cumulus_driver(grid                                             &\n",
  "BENCH_START(cu_driver_tim)\n"
  "      IF ( config_flags%cu_physics /= 0 ) THEN\n"
  "      CALL cumulus_driver(grid                                             &\n"),
 ('close the cu_physics guard', P1, 'stmt',
  "                   ,aerovar=grid%aerovar,EFCS=grid%EFCS,EFIS=grid%EFIS,EFSS=grid%EFSS)\n"
  "BENCH_END(cu_driver_tim)\n",
  "                   ,aerovar=grid%aerovar,EFCS=grid%EFCS,EFIS=grid%EFIS,EFSS=grid%EFSS)\n"
  "      ENDIF\n"
  "BENCH_END(cu_driver_tim)\n"),
]

# --------------------------------------------------------------------------- A
# Every live host tile loop in surface_driver that can be ported without a restructure,
# in one candidate.  Line numbers are HEAD 162a6d212/6f29cbd67 (the model source is identical
# between them) and are comments only -- the anchors carry the code.
#
# THE RULE THIS CANDIDATE OBEYS: no PRESENT() inside a kernel.  The file already records why
# (module_surface_driver.F:3386) -- "present() cannot be evaluated inside a kernel and an
# absent argument cannot be referenced there at all ... since the compiler still builds a data
# clause for it".  Loops whose body contains a PRESENT() are either split (3782, below, which
# copies the already-validated Noah-LSM pattern at 3393-3422) or left out (1652, below).
A = [
 # 2471.  ch=chs.  The block appears once per surface-layer CASE arm; only the SFCLAYREVSCHEME
 # one runs here, and the only text that tells the arms apart is the tail of the CALL above it.
 ('2471 ch=chs, SFCLAYREVSCHEME arm', SD, 'acc',
  "               scm_force_flux,errmsg,errflg                        ) \n"
  "#if ( EM_CORE==1)\n"
  "           DO j = j_start(ij),j_end(ij)\n"
  "           DO i = i_start(ij),i_end(ij)\n"
  "             ch(i,j) = chs (i,j)\n",
  "               scm_force_flux,errmsg,errflg                        ) \n"
  "#if ( EM_CORE==1)\n"
  "           " + ACC2 + "\n"
  "           DO j = j_start(ij),j_end(ij)\n"
  "           DO i = i_start(ij),i_end(ij)\n"
  "             ch(i,j) = chs (i,j)\n"),

 # 2859.  vdfg=0, the grav_settling==0 path.
 ('2859 vdfg=0, fog block', SD, 'acc',
  "        DO j=j_start(ij),j_end(ij)\n"
  "        DO i=i_start(ij),i_end(ij)\n"
  "           vdfg(i,j)=0.\n",
  "        " + ACC2 + "\n"
  "        DO j=j_start(ij),j_end(ij)\n"
  "        DO i=i_start(ij),i_end(ij)\n"
  "           vdfg(i,j)=0.\n"),

 # 3892.  Aerodynamic resistance for WRF/Noah-CMAQ.  Already behind a host-side PRESENT(RA).
 # The identical block also exists in the (dead) Noah-LSM arm at 3047, so the anchor reaches
 # back to the urban ENDDOs that only the Noah-MP arm has.
 ('3892 RA = WSPD/UST**2, NOAHMPSCHEME arm', SD, 'acc',
  "               END IF                                             !urban\n"
  "             ENDDO                                                !urban\n"
  "           ENDDO                                                  !urban\n"
  "         ENDIF\n"
  "\n"
  "! added RA population for WRF/Noah-CMAQ RS Consistency\n"
  "! following Garland et al. (1977) and Nemitz et al., 2009\n"
  "         IF ( PRESENT(RA) ) THEN\n"
  "         DO j=j_start(ij),j_end(ij)\n"
  "         DO i=i_start(ij),i_end(ij)\n"
  "            RA(I,J) = WSPD(I,J)/UST(I,J)**2.0\n",
  "               END IF                                             !urban\n"
  "             ENDDO                                                !urban\n"
  "           ENDDO                                                  !urban\n"
  "         ENDIF\n"
  "\n"
  "! added RA population for WRF/Noah-CMAQ RS Consistency\n"
  "! following Garland et al. (1977) and Nemitz et al., 2009\n"
  "         IF ( PRESENT(RA) ) THEN\n"
  "         " + ACC2 + "\n"
  "         DO j=j_start(ij),j_end(ij)\n"
  "         DO i=i_start(ij),i_end(ij)\n"
  "            RA(I,J) = WSPD(I,J)/UST(I,J)**2.0\n"),

 # 4914.  RAINBL reset between PBL calls.  Already behind a host-side PRESENT(rainbl).
 ('4914 RAINBL=0 reset', SD, 'acc',
  "         DO j=j_start(ij),j_end(ij)\n"
  "         DO i=i_start(ij),i_end(ij)\n"
  "            RAINBL(i,j) = 0.\n",
  "         " + ACC2 + "\n"
  "         DO j=j_start(ij),j_end(ij)\n"
  "         DO i=i_start(ij),i_end(ij)\n"
  "            RAINBL(i,j) = 0.\n"),

 # 4930.  Q2 capped against the lowest model level.  Reads QV_CURR(i,1,j) from a 3-D array
 # with a LITERAL k index, so the whole-array implicit-copyin trap should not fire -- confirm
 # in the -Minfo output, not here.
 ('4930 Q2 cap against the lowest model level', SD, 'acc',
  "         DO j=j_start(ij),j_end(ij)\n"
  "         DO i=i_start(ij),i_end(ij)\n"
  "            IF (XLAND(I,J).LT.1.5) THEN\n"
  "            Q2(i,j) = MIN(Q2(i,j),1.05*QV_CURR(i,1,j))\n",
  "         " + ACC2 + "\n"
  "         DO j=j_start(ij),j_end(ij)\n"
  "         DO i=i_start(ij),i_end(ij)\n"
  "            IF (XLAND(I,J).LT.1.5) THEN\n"
  "            Q2(i,j) = MIN(Q2(i,j),1.05*QV_CURR(i,1,j))\n"),
]

# 3782.  Noah-MP post-call accumulators and the -1.E36 initialisation of the 2 m diagnostics.
# Runs unconditionally: the IF(FRACTIONAL_SEAICE==1) above it closes at 3781.  Its body holds
# three PRESENT() tests, so it is SPLIT exactly the way the Noah-LSM arm at 3393-3422 already
# is: one kernel for the unconditional statements, one per optional behind a host-side test.
# The statements are independent of one another, so per-point results are unchanged -- but
# this is a statement change, so bit-identity is measured, not asserted.
_A3782_OLD = (
  "                        tsk(i,j) = ( tsk(i,j) * XICE(i,j) ) + ( (1.0-XICE(i,j)) * tsk_sea(i,j) )\n"
  "                     ENDIF\n"
  "                  ENDDO\n"
  "               ENDDO\n"
  "            ENDIF\n"
  "         ENDIF\n"
  "           DO j=j_start(ij),j_end(ij)\n"
  "           DO i=i_start(ij),i_end(ij)\n"
  "              CHKLOWQ(I,J)= 1.0\n"
  "               SFCEVP(I,J)= SFCEVP(I,J) + QFX(I,J)*DTBL\n"
  "               SFCEXC(I,J)= CHS(I,J)\n"
  "               IF(PRESENT(ACHFX))ACHFX(I,J)=ACHFX(I,J) + HFX(I,J)*DT\n"
  "               IF(PRESENT(ACLHF))ACLHF(I,J)=ACLHF(I,J) + LH(I,J)*DT\n"
  "               IF(PRESENT(ACGRDFLX))ACGRDFLX(I,J)=ACGRDFLX(I,J) + GRDFLX(I,J)*DT\n"
  "\n"
  "               ! Check that SFCDIAGS can declare these as intent(out)\n"
  "               T2(I,J)  = -1.E36\n"
  "               TH2(I,J) = -1.E36\n"
  "               Q2(I,J)  = -1.E36\n"
  "           ENDDO\n"
  "           ENDDO\n")

_A3782_NEW = (
  "                        tsk(i,j) = ( tsk(i,j) * XICE(i,j) ) + ( (1.0-XICE(i,j)) * tsk_sea(i,j) )\n"
  "                     ENDIF\n"
  "                  ENDDO\n"
  "               ENDDO\n"
  "            ENDIF\n"
  "         ENDIF\n"
  "           " + ACC2 + "\n"
  "           DO j=j_start(ij),j_end(ij)\n"
  "           DO i=i_start(ij),i_end(ij)\n"
  "              CHKLOWQ(I,J)= 1.0\n"
  "               SFCEVP(I,J)= SFCEVP(I,J) + QFX(I,J)*DTBL\n"
  "               SFCEXC(I,J)= CHS(I,J)\n"
  "\n"
  "               ! Check that SFCDIAGS can declare these as intent(out)\n"
  "               T2(I,J)  = -1.E36\n"
  "               TH2(I,J) = -1.E36\n"
  "               Q2(I,J)  = -1.E36\n"
  "           ENDDO\n"
  "           ENDDO\n"
  "\n"
  "           IF(PRESENT(ACHFX))THEN\n"
  "             " + ACC2 + "\n"
  "             DO j=j_start(ij),j_end(ij)\n"
  "             DO i=i_start(ij),i_end(ij)\n"
  "                ACHFX(I,J)=ACHFX(I,J) + HFX(I,J)*DT\n"
  "             ENDDO\n"
  "             ENDDO\n"
  "           ENDIF\n"
  "\n"
  "           IF(PRESENT(ACLHF))THEN\n"
  "             " + ACC2 + "\n"
  "             DO j=j_start(ij),j_end(ij)\n"
  "             DO i=i_start(ij),i_end(ij)\n"
  "                ACLHF(I,J)=ACLHF(I,J) + LH(I,J)*DT\n"
  "             ENDDO\n"
  "             ENDDO\n"
  "           ENDIF\n"
  "\n"
  "           IF(PRESENT(ACGRDFLX))THEN\n"
  "             " + ACC2 + "\n"
  "             DO j=j_start(ij),j_end(ij)\n"
  "             DO i=i_start(ij),i_end(ij)\n"
  "                ACGRDFLX(I,J)=ACGRDFLX(I,J) + GRDFLX(I,J)*DT\n"
  "             ENDDO\n"
  "             ENDDO\n"
  "           ENDIF\n")

A.append(('3782 Noah-MP accumulators + 2 m init, split around the three optionals',
          SD, 'stmt', _A3782_OLD, _A3782_NEW))

# NOT IN THIS CANDIDATE, and why:
#
#  1652  RAINBL accumulation.  Its body holds IF(PRESENT(rainshv)) -- the same trap as 3782 --
#        AND a SELECT CASE calling drip_irrigation / channel_irrigation, which would need
#        `!$acc routine seq` in phys/module_irrigation.F.  Splitting it is not free either:
#        RAINBL = MAX(RAINBL,0.) must follow the rainshv add, so the split has an ordering
#        constraint the 3782 split does not.  Separate candidate.
#
#  3799  the 2 m diagnostics.  Its ELSEIF reads eleven components of NoahmpIOdom(inest), and
#        NoahmpIOVarType.F90:1133 declares `type(NoahmpIO_type) :: NoahmpIOdom(5)` -- STATIC
#        module data, which -gpu=mem:managed does not manage.  A directive alone would read
#        garbage on the device rather than fail to compile.  It needs eleven scalars hoisted
#        into new locals first.  Separate candidate.

# A5 = A without the Q2 cap at 4930, the only hunk that introduced a new whole-array clause
# (compile.A.log:522, `implicit copyin(...,qv_curr(:,:,:),...)`; qv_curr is an OPTIONAL 3-D
# dummy so the compiler cannot bound the slice).  A - A5 isolates that hunk's effect.
A5 = [h for h in A if not h[0].startswith('4930')]


# --------------------------------------------------------------------------- R
# module_radiation_driver.F's own live host tile loops.  Generated from HEAD, anchors verified
# unique.  The file's convention is `if(residency_supported)` (the guard is set at :1191 and is
# true for this configuration); calc_coszen is a separate SUBROUTINE so the guard is not in
# scope there and its directive is unconditional.
R = [
  ('2318 RTHRATENLW, split around the PRESENT(OLR) test', RAD, 'stmt',
   '     IF (lw_physics .gt. 0 .and. .not.gfdl_lw .and. .not.flg_lw) THEN\n        DO j=jts,jte\n        DO k=kts,kte\n        DO i=its,ite\n           RTHRATENLW(I,K,J)=RTHRATEN(I,K,J)\n! OLR ALSO WILL CONTAIN OUTGOING LONGWAVE FOR RRTM \n           IF(PRESENT(OLR) .AND. K .EQ. 1)OLR(I,J)=RLWTOA(I,J)\n        ENDDO\n        ENDDO\n        ENDDO\n     ENDIF\n',
   '     IF (lw_physics .gt. 0 .and. .not.gfdl_lw .and. .not.flg_lw) THEN\n        !$acc parallel loop gang vector collapse(3) if(residency_supported)\n        DO j=jts,jte\n        DO k=kts,kte\n        DO i=its,ite\n           RTHRATENLW(I,K,J)=RTHRATEN(I,K,J)\n        ENDDO\n        ENDDO\n        ENDDO\n! OLR ALSO WILL CONTAIN OUTGOING LONGWAVE FOR RRTM \n        IF(PRESENT(OLR) .AND. kts .LE. 1 .AND. kte .GE. 1)THEN\n        !$acc parallel loop gang vector collapse(2) if(residency_supported)\n        DO j=jts,jte\n        DO i=its,ite\n           OLR(I,J)=RLWTOA(I,J)\n        ENDDO\n        ENDDO\n        ENDIF\n     ENDIF\n'),
  ('2934 RTHRATENSW = RTHRATEN - RTHRATENLW', RAD, 'acc',
   '        DO j=jts,jte\n        DO k=kts,kte\n        DO i=its,ite\n           RTHRATENSW(I,K,J)=RTHRATEN(I,K,J)-RTHRATENLW(I,K,J)\n        ENDDO\n        ENDDO\n        ENDDO\n',
   '        !$acc parallel loop gang vector collapse(3) if(residency_supported)\n        DO j=jts,jte\n        DO k=kts,kte\n        DO i=its,ite\n           RTHRATENSW(I,K,J)=RTHRATEN(I,K,J)-RTHRATENLW(I,K,J)\n        ENDDO\n        ENDDO\n        ENDDO\n'),
  ('2942 SWDOWN = GSW/(1-ALBEDO)', RAD, 'acc',
   '        DO j=jts,jte\n        DO i=its,ite\n           SWDOWN(I,J)=GSW(I,J)/(1.-ALBEDO(I,J))\n        ENDDO\n        ENDDO\n',
   '        !$acc parallel loop gang vector collapse(2) if(residency_supported)\n        DO j=jts,jte\n        DO i=its,ite\n           SWDOWN(I,J)=GSW(I,J)/(1.-ALBEDO(I,J))\n        ENDDO\n        ENDDO\n'),
  ('2985 diffuse_frac = swddif/swdown', RAD, 'acc',
   '     IF ( PRESENT( diffuse_frac ) ) THEN \n         DO j=jts,jte\n         DO i=its,ite\n           if (swdown(i,j).gt.0.001) then\n              diffuse_frac(i,j) = swddif(i,j)/swdown(i,j)\n              diffuse_frac(i,j) = min(diffuse_frac(i,j),1.0)\n           else\n              diffuse_frac(i,j) = 0.\n           endif\n         ENDDO\n         ENDDO\n     ENDIF\n',
   '     IF ( PRESENT( diffuse_frac ) ) THEN \n         !$acc parallel loop gang vector collapse(2) if(residency_supported)\n         DO j=jts,jte\n         DO i=its,ite\n           if (swdown(i,j).gt.0.001) then\n              diffuse_frac(i,j) = swddif(i,j)/swdown(i,j)\n              diffuse_frac(i,j) = min(diffuse_frac(i,j),1.0)\n           else\n              diffuse_frac(i,j) = 0.\n           endif\n         ENDDO\n         ENDDO\n     ENDIF\n'),
  ('3603 calc_coszen', RAD, 'acc',
   '       do j=jts,jte\n          do i=its,ite\n             tloctm=gmt+xt24/60.+xlon(i,j)/15.\n             hrang(i,j)=15.*(tloctm-12.)*degrad\n             xxlat=xlat(i,j)*degrad\n             coszen(i,j)=sin(xxlat)*sin(declin) &\n                        +cos(xxlat)*cos(declin) *cos(hrang(i,j))\n             coszen(i, j) = min (max (coszen(i, j), -1.0), 1.0)\n          enddo\n       enddo\n',
   '       !$acc parallel loop gang vector collapse(2) private(tloctm,xxlat)\n       do j=jts,jte\n          do i=its,ite\n             tloctm=gmt+xt24/60.+xlon(i,j)/15.\n             hrang(i,j)=15.*(tloctm-12.)*degrad\n             xxlat=xlat(i,j)*degrad\n             coszen(i,j)=sin(xxlat)*sin(declin) &\n                        +cos(xxlat)*cos(declin) *cos(hrang(i,j))\n             coszen(i, j) = min (max (coszen(i, j), -1.0), 1.0)\n          enddo\n       enddo\n'),
]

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

# R4 = R without calc_coszen.  R measured -0.420% on the mean step but was NOT bit identical:
# 58 of 279 wrfout variables differ, the shortwave family (SWDOWN/SWUPT/SWDNB) at ~5e-3 relative.
# calc_coszen is the only hunk that puts a transcendental on the device (sin/cos), and device
# libm differs from host libm in the last ULP -- the same floor the slab-LSM port hit with EXP.
# A 1-ULP seed in coszen feeds the SW solver and WRF's chaos does the rest.  R4 tests that
# attribution: if bit identity returns, calc_coszen is the cause and is not portable under the
# bit-identity gate.
R4 = [h for h in R if not h[0].startswith('3603')]

# The shippable set, if both halves pass: cal_cldfra1 plus the four arithmetic-only driver loops.
RCR4 = R4 + RC


# --------------------------------------------------------------------------- M1
# The McICA wrappers.  mcica_subcol_lw is 19.14 pct of all CPU page faults on the baseline and
# mcica_subcol_sw is 5.06 pct -- together the second-largest host-fault source in the model after
# the Noah-MP wrapper -- and BOTH carry zero !$acc directives.
#
# Their whole executable body is four whole-array assignments over (ncol,nlay).  rei/rel/res and
# play are written by the RRTMG driver's device kernels, and reicmcl/relqmcl/resnmcl are read by
# the LW/SW solvers' device kernels, so every one of these copies is a host round trip of
# device-resident data.  `pmid` is an automatic array, managed under -gpu=mem:managed.
#
# `!$acc kernels` is what makes this directives-only: it parallelises Fortran array syntax in
# place, so the array statements do not have to be rewritten as explicit nested loops.
#
# NOT included, deliberately: `decorr_len`, the fifth assignment.  It is 1-D (ncol) and therefore
# trivial, and under idcor=1 it evaluates exp().  Putting a transcendental on the device is what
# cost candidate R its bit identity -- see device-libm-sincos-breaks-identity.  Leaving it on the
# host removes that risk for nothing.
#
# The stochastic generators are a SEPARATE step.  generate_stochastic_clouds already carries 9
# directives and its main (ncol x nsubcol x nlay) kernel with the KISS jump-ahead is on the
# device; only 4.00 pct (LW) and 1.50 pct (SW) of faults remain there, in the loops around it.
M1 = [
 ('mcica_subcol_lw: the four whole-array copies', LW, 'acc',
  '\n      reicmcl(:ncol,:nlay) = rei(:ncol,:nlay)\n      relqmcl(:ncol,:nlay) = rel(:ncol,:nlay)\n      resnmcl(:ncol,:nlay) = res(:ncol,:nlay)\n      pmid(:ncol,:nlay) = play(:ncol,:nlay)*1.e2_rb\n',
  '\n!$acc kernels\n      reicmcl(:ncol,:nlay) = rei(:ncol,:nlay)\n      relqmcl(:ncol,:nlay) = rel(:ncol,:nlay)\n      resnmcl(:ncol,:nlay) = res(:ncol,:nlay)\n      pmid(:ncol,:nlay) = play(:ncol,:nlay)*1.e2_rb\n!$acc end kernels\n'),
 ('mcica_subcol_sw: the four whole-array copies', SW, 'acc',
  '\n      reicmcl(:ncol,:nlay) = rei(:ncol,:nlay)\n      relqmcl(:ncol,:nlay) = rel(:ncol,:nlay)\n      resnmcl(:ncol,:nlay) = res(:ncol,:nlay)\n      pmid(:ncol,:nlay) = play(:ncol,:nlay)*1.e2_rb\n',
  '\n!$acc kernels\n      reicmcl(:ncol,:nlay) = rei(:ncol,:nlay)\n      relqmcl(:ncol,:nlay) = rel(:ncol,:nlay)\n      resnmcl(:ncol,:nlay) = res(:ncol,:nlay)\n      pmid(:ncol,:nlay) = play(:ncol,:nlay)*1.e2_rb\n!$acc end kernels\n'),
]

# --------------------------------------------------------------------------- NM
# The Noah-MP output map.  `noahmpwrfmain` is the ONLY routine in the model that is large on both
# metrics -- 23.31 pct of CPU page faults AND 5.6 pct of CPU samples (4.6 pct as a leaf, the
# largest non-driver leaf in the profile).  Every other candidate this phase was large in one and
# invisible in the other.  See fault-count-and-cpu-samples-measure-different-things.
#
# The block at NoahmpWRFmainMod.F90:783-986 is 189 assignments, ZERO PRESENT() tests and zero
# calls, guarded only by two integer-flag tests on scalar components of NoahmpIO.  That is a far
# cleaner shape than surface_driver's loops, which needed a split around three optionals.
#
# Why it should pay, by the phase-12 rule: move a copy to the device only when a DEVICE KERNEL
# LAST WROTE the data.  NoahmpGpuRun finalizes residency to the host only on the replay path
# (NoahmpGpuDriverMod.F90:1918), so on the normal path the NoahmpIO outputs are device-resident
# when this loop reads them on the host.  That makes it A1-shaped (-18.7 pct) rather than
# A2-shaped (+1.6 pct regression) -- but the rule has been wrong before and the A/B decides.
#
# `if(inputs_on_device)` reuses the flag the A1 forcing-map port already established at :559;
# when it is false the loop runs on the host exactly as now.
#
# THE BASELINE FOR THIS FILE IS NOT IN GIT.  phys/noahmp is a recorded-but-not-checked-out
# submodule (`git submodule status` prints "-5da0b241..."), so the 385-file port exists only on
# disk and in patches/noahmp_gpu_port/.  make_candidate.py takes the baseline from
# patches/phase17_candidates/baseline/ and gates on its pinned sha256 instead of on git.
NM = [
 ('output map: open the device region', NMP, 'acc',
  '\n    !--------- Output variable mapping start ---------\n    do J = jts, jte\n    do I = its, ite\n\n',
  '\n    !--------- Output variable mapping start ---------\n    !$acc parallel loop collapse(2) gang vector present(NoahmpIO) if(inputs_on_device) &\n    !$acc& firstprivate(its, ite, jts, jte)\n    do J = jts, jte\n    do I = its, ite\n\n'),
 ('output map: close the device region', NMP, 'acc',
  '\n    enddo ! I\n    enddo ! J\n\n    !--------- Output variable mapping end ---------\n\n',
  '\n    enddo ! I\n    enddo ! J\n    !$acc end parallel loop\n\n    !--------- Output variable mapping end ---------\n\n'),
]

# --------------------------------------------------------------------------- PF
# Bulk prefetch for the A1 forcing map (NoahmpWRFmainMod.F90, the kernel at :566).
#
# Measured cause, job 7552399: that kernel costs 5.70 ms/step of DEVICE time and reports ZERO
# data transfers -- the clauses are no-ops under mem:managed and every page arrives by demand
# fault, serialised inside the kernel.  This is the ONE region of the two that is already
# installed on the live baseline, so a win here is a win on what is running today.
#
# NOT directives-only: it adds an ISO_C_BINDING interface to cudaMemPrefetchAsync (libcudart is
# already linked), one helper, two integers and eleven calls.  Nothing existing is edited.
PF = [
 ('prefetch: interface + helper at the module CONTAINS', NMP, 'stmt',
  '! Coder: Cenlin He (NCAR), December 2025\n! -------------------------------------------------------------\n\ncontains\n',
  '! Coder: Cenlin He (NCAR), December 2025\n! -------------------------------------------------------------\n\n! PHASE 17 PF: bulk prefetch instead of demand paging.\n! NVCOMPILER_ACC_TIME (job 7552399) measured the forcing-map kernel below at 5.70 ms/step of\n! device time to copy fifteen fields, with ZERO data transfers reported -- under -gpu=mem:managed\n! the copyin clauses are no-ops and every page arrives by demand fault, serialised inside the\n! kernel.  23.6 MB of traffic that A100 HBM would move in ~16 us takes thousands of us.\n!\n! The 3-D forcing arrays are read at k=1 only, but the k=1 plane is 540 B of every 33.5 KB, which\n! is finer than the managed-memory page granularity -- so demand paging already pulls in\n! essentially the whole array.  Prefetching it is therefore not extra traffic, it is the same\n! traffic as one bulk transfer instead of ~70 fault stalls.\n!\n! libcudart is already linked into wrf.exe (ldd: libcudart.so.12), so this needs no new library\n! and no new compile flag.  acc_get_cuda_stream returns integer(c_intptr_t) in this NVHPC, and\n! cudaStream_t is a pointer, so the stream argument is declared to match by value.\n  use iso_c_binding, only : c_ptr, c_size_t, c_int, c_intptr_t, c_loc\n  implicit none\n  interface\n     integer(c_int) function NoahmpCudaMemPrefetchAsync(devPtr, count, dstDevice, stream) &\n          bind(C, name="cudaMemPrefetchAsync")\n       import :: c_ptr, c_size_t, c_int, c_intptr_t\n       type(c_ptr),        value :: devPtr\n       integer(c_size_t),  value :: count\n       integer(c_int),     value :: dstDevice\n       integer(c_intptr_t),value :: stream\n     end function NoahmpCudaMemPrefetchAsync\n  end interface\n\ncontains\n\n  ! Prefetch n REAL(4) elements starting at a(1) to the current device on the OpenACC sync\n  ! stream.  TARGET is on the DUMMY, so callers need no declaration change.  The return code is\n  ! deliberately ignored: cudaMemPrefetchAsync fails with cudaErrorInvalidValue on memory that is\n  ! not managed, and the correct response to that is to leave the page where it is, not to abort.\n  subroutine NoahmpPrefetchR4(a, n)\n    use openacc, only : acc_get_cuda_stream, acc_async_sync, acc_get_device_num, acc_device_nvidia\n    real,    target, intent(in) :: a(*)\n    integer,         intent(in) :: n\n    integer(c_int) :: rc\n    if (n <= 0) return\n    rc = NoahmpCudaMemPrefetchAsync(c_loc(a(1)), int(n, c_size_t) * 4_c_size_t, &\n                                    int(acc_get_device_num(acc_device_nvidia), c_int), &\n                                    acc_get_cuda_stream(acc_async_sync))\n  end subroutine NoahmpPrefetchR4\n'),
 ('prefetch: two element counters', NMP, 'stmt',
  '    INTEGER :: I, J, forcing_kts\n',
  '    INTEGER :: I, J, forcing_kts\n    INTEGER :: nprefetch2d, nprefetch3d\n'),
 ('prefetch: eleven bulk moves before the forcing kernel', NMP, 'stmt',
  '    call NoahmpDriverInputMapInit(NoahmpIO, inputs_on_device)\n    forcing_kts = NoahmpIO%KTS\n',
  '    call NoahmpDriverInputMapInit(NoahmpIO, inputs_on_device)\n    forcing_kts = NoahmpIO%KTS\n    ! PHASE 17 PF: move the pages the kernel below is about to fault on, in bulk, first.\n    if (inputs_on_device) then\n      nprefetch2d = (ime-ims+1) * (jme-jms+1)\n      nprefetch3d = nprefetch2d * (kme-kms+1)\n      call NoahmpPrefetchR4(COSZIN,    nprefetch2d)\n      call NoahmpPrefetchR4(SWDOWN,    nprefetch2d)\n      call NoahmpPrefetchR4(GLW,       nprefetch2d)\n      call NoahmpPrefetchR4(PRECIP_IN, nprefetch2d)\n      call NoahmpPrefetchR4(SR,        nprefetch2d)\n      call NoahmpPrefetchR4(DZ8W,      nprefetch3d)\n      call NoahmpPrefetchR4(T3D,       nprefetch3d)\n      call NoahmpPrefetchR4(QV3D,      nprefetch3d)\n      call NoahmpPrefetchR4(U_PHY,     nprefetch3d)\n      call NoahmpPrefetchR4(V_PHY,     nprefetch3d)\n      call NoahmpPrefetchR4(P8W3D,     nprefetch3d)\n    end if\n'),
]

# -------------------------------------------------------------------------- NMC
# NM plus the consumers of what it writes.
#
# NM alone measured +0.902 pct (job 7552277): the output map's ~90 destinations are WRF fields
# whose next readers are HOST code, so moving the write to the device relocated the migration
# instead of removing it.  That closure was a JUDGMENT, not a measurement - "even odds" was an
# estimate.  This candidate measures it.
#
# The immediate consumers, all in surface_driver right after NoahmpWRFmain returns:
#   3782  accumulators + the -1.E36 2 m init: reads QFX, CHS, HFX, LH, GRDFLX  (A's split hunk)
#   3799  the 2 m diagnostics: reads QSFC, QFX, PSFC, TSK, CQS2, CHS2, HFX, FVEGXY, T2M*XY, Q2M*XY
#   3892  RA = WSPD/UST**2
# 3799 was left out of candidate A because its ELSEIF reads eleven components of NoahmpIOdom,
# which NoahmpIOVarType.F90:1133 declares as STATIC module data that -gpu=mem:managed does not
# manage; a directive alone would read garbage on the device rather than fail to compile.  The
# eleven codes are loop-invariant, so hoisting them into locals changes no arithmetic.
#
# Downstream consumers (pbl_driver and the rest of the step) stay on the host.  If porting only
# the immediate ones flips NM's sign, the thesis holds and it is worth extending; if not, the
# track is closed by measurement.
NMC = NM + [h for h in A if h[0].startswith(('3782','3892'))] + [
 ('3799 2 m diagnostics: hoist the eleven LCZ codes, then put the nest on the device',
  SD, 'stmt',
  '           \n!jref: sfc diagnostics\n           DO j=j_start(ij),j_end(ij)\n           DO i=i_start(ij),i_end(ij)\n!             IF (IVGTYP(I,J) == ISWATER .OR. XICE(I,J) .GE. XICE_THRESHOLD) THEN\n              IF (IVGTYP(I,J) == ISWATER .OR. (IVGTYP(I,J) == ISICE .AND. XICE(I,J) .GE. XICE_THRESHOLD)) THEN\n                 IF(CQS2(I,J).lt.1.E-5) then\n                   Q2(I,J)=QSFC(I,J)\n                 ELSE\n                   Q2(I,J) = QSFC(I,J) - QFX(I,J)/(PSFC(I,J)/(R_d * TSK(I,J))*CQS2(I,J))\n                 ENDIF\n                 IF(CHS2(I,J).lt.1.E-5) then\n                   T2(I,J) = TSK(I,J) \n                 ELSE\n                   T2(I,J) = TSK(I,J) - HFX(I,J)/(PSFC(I,J)/(R_d * TSK(I,J))*CP*CHS2(I,J))\n                 ENDIF\n                   TH2(I,J) = T2(I,J)*(1.E5/PSFC(I,J))**RCP\n!             ELSEIF (IVGTYP(I,J) == ISURBAN .OR. IVGTYP(I,J) == ISICE .OR. FVEGXY(I,J) == 0.0 ) THEN\n              ELSEIF (IVGTYP(I,J) == ISURBAN .or. IVGTYP(I,J) == NoahmpIOdom(inest)%LCZ_1_TABLE              .or. &\n                      IVGTYP(I,J) == NoahmpIOdom(inest)%LCZ_2_TABLE .or. IVGTYP(I,J) == NoahmpIOdom(inest)%LCZ_3_TABLE .or. &\n                      IVGTYP(I,J) == NoahmpIOdom(inest)%LCZ_4_TABLE .or. IVGTYP(I,J) == NoahmpIOdom(inest)%LCZ_5_TABLE .or. &\n                      IVGTYP(I,J) == NoahmpIOdom(inest)%LCZ_6_TABLE .or. IVGTYP(I,J) == NoahmpIOdom(inest)%LCZ_7_TABLE .or. &\n                      IVGTYP(I,J) == NoahmpIOdom(inest)%LCZ_8_TABLE .or. IVGTYP(I,J) == NoahmpIOdom(inest)%LCZ_9_TABLE .or. &\n                      IVGTYP(I,J) == NoahmpIOdom(inest)%LCZ_10_TABLE .or. IVGTYP(I,J) == NoahmpIOdom(inest)%LCZ_11_TABLE .or. &\n                      (IVGTYP(I,J) == ISICE .AND. XICE(I,J) .LT. XICE_THRESHOLD)) THEN\n\n                   Q2(I,J)  = Q2MBXY(I,J)\n                   T2(I,J)  = T2MBXY(I,J)\n                   TH2(I,J) = T2(i,j)*(1.E5/PSFC(i,j))**RCP\n              ELSE\n                 T2(I,J)  = FVEGXY(I,J)*T2MVXY(I,J) + (1.-FVEGXY(I,J))*T2MBXY(I,J)\n                 Q2(I,J)  = FVEGXY(I,J)*Q2MVXY(I,J) + (1.-FVEGXY(I,J))*Q2MBXY(I,J)\n                 TH2(I,J) = T2(i,j)*(1.E5/PSFC(i,j))**RCP\n              ENDIF\n           ENDDO\n           ENDDO\n',
  '           \n!jref: sfc diagnostics\n! PHASE 17 NMC: NoahmpIOdom is `type(NoahmpIO_type) :: NoahmpIOdom(5)` at NoahmpIOVarType.F90:1133 --\n! STATIC module data, which -gpu=mem:managed does not manage.  Referencing its components inside a\n! kernel would read garbage on the device rather than fail to compile, so the eleven land-use codes\n! are hoisted into locals first.  They are loop-invariant, so this changes no arithmetic.\n           sd_lcz1 = NoahmpIOdom(inest)%LCZ_1_TABLE\n           sd_lcz2 = NoahmpIOdom(inest)%LCZ_2_TABLE\n           sd_lcz3 = NoahmpIOdom(inest)%LCZ_3_TABLE\n           sd_lcz4 = NoahmpIOdom(inest)%LCZ_4_TABLE\n           sd_lcz5 = NoahmpIOdom(inest)%LCZ_5_TABLE\n           sd_lcz6 = NoahmpIOdom(inest)%LCZ_6_TABLE\n           sd_lcz7 = NoahmpIOdom(inest)%LCZ_7_TABLE\n           sd_lcz8 = NoahmpIOdom(inest)%LCZ_8_TABLE\n           sd_lcz9 = NoahmpIOdom(inest)%LCZ_9_TABLE\n           sd_lcz10 = NoahmpIOdom(inest)%LCZ_10_TABLE\n           sd_lcz11 = NoahmpIOdom(inest)%LCZ_11_TABLE\n           !$acc parallel loop gang vector collapse(2)\n           DO j=j_start(ij),j_end(ij)\n           DO i=i_start(ij),i_end(ij)\n!             IF (IVGTYP(I,J) == ISWATER .OR. XICE(I,J) .GE. XICE_THRESHOLD) THEN\n              IF (IVGTYP(I,J) == ISWATER .OR. (IVGTYP(I,J) == ISICE .AND. XICE(I,J) .GE. XICE_THRESHOLD)) THEN\n                 IF(CQS2(I,J).lt.1.E-5) then\n                   Q2(I,J)=QSFC(I,J)\n                 ELSE\n                   Q2(I,J) = QSFC(I,J) - QFX(I,J)/(PSFC(I,J)/(R_d * TSK(I,J))*CQS2(I,J))\n                 ENDIF\n                 IF(CHS2(I,J).lt.1.E-5) then\n                   T2(I,J) = TSK(I,J) \n                 ELSE\n                   T2(I,J) = TSK(I,J) - HFX(I,J)/(PSFC(I,J)/(R_d * TSK(I,J))*CP*CHS2(I,J))\n                 ENDIF\n                   TH2(I,J) = T2(I,J)*(1.E5/PSFC(I,J))**RCP\n!             ELSEIF (IVGTYP(I,J) == ISURBAN .OR. IVGTYP(I,J) == ISICE .OR. FVEGXY(I,J) == 0.0 ) THEN\n              ELSEIF (IVGTYP(I,J) == ISURBAN .or. IVGTYP(I,J) == sd_lcz1              .or. &\n                      IVGTYP(I,J) == sd_lcz2 .or. IVGTYP(I,J) == sd_lcz3 .or. &\n                      IVGTYP(I,J) == sd_lcz4 .or. IVGTYP(I,J) == sd_lcz5 .or. &\n                      IVGTYP(I,J) == sd_lcz6 .or. IVGTYP(I,J) == sd_lcz7 .or. &\n                      IVGTYP(I,J) == sd_lcz8 .or. IVGTYP(I,J) == sd_lcz9 .or. &\n                      IVGTYP(I,J) == sd_lcz10 .or. IVGTYP(I,J) == sd_lcz11 .or. &\n                      (IVGTYP(I,J) == ISICE .AND. XICE(I,J) .LT. XICE_THRESHOLD)) THEN\n\n                   Q2(I,J)  = Q2MBXY(I,J)\n                   T2(I,J)  = T2MBXY(I,J)\n                   TH2(I,J) = T2(i,j)*(1.E5/PSFC(i,j))**RCP\n              ELSE\n                 T2(I,J)  = FVEGXY(I,J)*T2MVXY(I,J) + (1.-FVEGXY(I,J))*T2MBXY(I,J)\n                 Q2(I,J)  = FVEGXY(I,J)*Q2MVXY(I,J) + (1.-FVEGXY(I,J))*Q2MBXY(I,J)\n                 TH2(I,J) = T2(i,j)*(1.E5/PSFC(i,j))**RCP\n              ENDIF\n           ENDDO\n           ENDDO\n'),
 ('3799: declare the eleven hoisted codes', SD, 'stmt',
  '   INTEGER :: nbadalbsi\n',
  '   INTEGER :: nbadalbsi\n   INTEGER :: sd_lcz1, sd_lcz2, sd_lcz3, sd_lcz4, sd_lcz5, sd_lcz6\n   INTEGER :: sd_lcz7, sd_lcz8, sd_lcz9, sd_lcz10, sd_lcz11\n'),
]

# S = the shippable stack: everything measured REAL and bit identical.
#   cu   -2.31% mean  (guard the cumulus call)          dyn_em/module_first_rk_step_part1.F
#   RCR4 -2.06% mean  (cal_cldfra1 + 4 driver loops)    phys/module_radiation_driver.F
# Two files, no overlap.  Measured separately; the combined number needs its own A/B because
# these effects are not required to add.
S  = CU + RCR4

# S2 = the full measured stack: cumulus guard + radiation driver + the two McICA wrappers.
# Four files, no overlap.  cu -2.31, RCR4 -2.06, M1 -3.19 on the mean step, each bit identical.
S2 = CU + RCR4 + M1

CANDIDATES = {'cu': CU, 'A': A, 'A5': A5, 'R': R, 'RC': RC, 'R4': R4, 'RCR4': RCR4, 'S': S, 'M1': M1, 'S2': S2, 'NM': NM, 'PF': PF, 'NMC': NMC}

