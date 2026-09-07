! =====================================================================================
! UNIFIED NOAH DIRECT ORACLE  (UNIVERSAL_PORT_GATE G1)
!
! Drives the pre-port SFLX (in module_sf_noahlsm_ref, byte-identical to the pinned commit
! apart from the module name and the constants/fatal substitution -- see
! oracle_provenance.txt) and the ported SFLX (module_sf_noahlsm_new) over the SAME pinned
! inputs, in ONE process, and compares every output bit-for-bit.
!
! Built from one source with three codegens:
!   host_normal / host_strict : compiled -DNOAH_ORACLE_HOST, so the ported SFLX runs as plain
!                               host code.  These are the TRANSCRIPTION arms and must be EXACT.
!   gpu_normal  / gpu_strict  : the ported SFLX is called from inside an `acc parallel loop`,
!                               so it runs on the V100 through the same `acc routine seq` call
!                               tree the model uses.  Reported against an envelope, not gated
!                               on exactness -- Noah is dense in EXP/LOG/**.
!
! WHAT THE WHOLE-MODEL FIXTURE CANNOT REACH, AND IS FORCED HERE
!   - frozen soil with FRH2O's Newton iteration actually iterating (STC < 273.15 with
!     SH2O < SMC), and the KCOUNT == 0 Flerchinger fall-back
!   - a snowpack: SNOPAC, SNOWPACK, SNFRAC, SNOWZ0, SNOW_NEW, and snowmelt
!   - freezing rain (SFCTMP > 273.15 with T1 < 273.15) -> the FRZGRA branch
!   - precipitation: canopy interception, DRIP, PCPDRP > 0, surface and subsurface runoff
!   - soil moisture spanning DRY < WLT < REF < MAX, so DEVAP, TRANSP and RCSOIL are each
!     driven in their stressed and unstressed regimes
!   - all three REDPRM SHDFAC branches (>= SHDMAX, <= SHDMIN, and the INTERP_FRACTION one)
!   - VEGTYP == BARE, which is the only way to reach REDPRM's SHDFAC = 0 override
!   - NSOIL = 2, 4 and 6, so every soil loop runs at more than one length
!   - UA_PHYS true and false
!   - night (SOLDN = 0) and day, for CANRES's RCS branch
!
! NEGATIVE CONTROLS are the point of the exercise: three mutants of the ported core, each
! changing a different KIND of thing, each of which must be caught.  A validator that has
! never failed is not known to be a validator.
! =====================================================================================
MODULE noah_oracle_state
!  Every variable the oracle drives lives here rather than in the program unit.  That is
!  not tidiness: the device arm names these variables in OpenACC data clauses from inside
!  a procedure, and host association across a data clause is not something to rely on.
   IMPLICIT NONE
   PUBLIC


   INTEGER, PARAMETER :: NSOLD_ORACLE = 20
   INTEGER, PARAMETER :: NCASE = 24

!  ---- per-case configuration -------------------------------------------------------
   INTEGER :: icase, k, nfail, nfail_total, nsoil
   INTEGER :: vegtyp, soiltyp, slopetyp, isurban, nroot_r, nroot_n
   LOGICAL :: local, rdlai2d, usemonalb, ua_phys
   INTEGER :: opt_thcnd, fasdas

!  ---- inputs (identical for both sides) --------------------------------------------
   REAL :: ffrozp, dt, zlvl, lwdn, soldn, solnet, sfcprs, prcp, sfctmp, q2, sfcspd
   REAL :: th2, q2sat, dqsdt2, shdmin_c, shdmax_c, tbot, aoasis
   REAL :: sldpth(NSOLD_ORACLE)
   CHARACTER(LEN=256) :: llanduse, lsoil

!  ---- state: one pristine copy, then one working copy per side ---------------------
   REAL :: shdfac0, alb0, snoalb0, z0brd0, z00, emissi0, cmc0, t10, snowh0, sneqv0
   REAL :: albedo0, ch0, cm0, xlai0, sncovr0, snotime10, ribb0, cosz0, soldir0
   REAL :: stc0(NSOLD_ORACLE), smc0(NSOLD_ORACLE), sh2o0(NSOLD_ORACLE)

   REAL :: shdfac_r, alb_r, snoalb_r, z0brd_r, z0_r, emissi_r, cmc_r, t1_r, snowh_r, sneqv_r
   REAL :: albedo_r, ch_r, cm_r, xlai_r, sncovr_r, snotime1_r, ribb_r, cosz_r, soldir_r
   REAL :: stc_r(NSOLD_ORACLE), smc_r(NSOLD_ORACLE), sh2o_r(NSOLD_ORACLE)
   REAL :: embrd_r, eta_r, sheat_r, etak_r, fdown_r, ec_r, edir_r, ett_r, esnow_r
   REAL :: drip_r, dew_r, beta_r, etp_r, ssoil_r, flx1_r, flx2_r, flx3_r
   REAL :: flx4_r, fvb_r, fbur_r, fgsn_r, snomlt_r
   REAL :: ro1_r, ro2_r, ro3_r, rc_r, pc_r, rsmin_r, rcs_r, rct_r, rcq_r, rcsoil_r
   REAL :: soilw_r, soilm_r, q1_r, smcwlt_r, smcdry_r, smcref_r, smcmax_r
   REAL :: et_r(NSOLD_ORACLE), smav_r(NSOLD_ORACLE)
   REAL :: sfh_r, infx_r, etpnd_r, xsda_r, hfxp_r, qfxp_r, xqn_r, hcpct_r

   REAL :: shdfac_n, alb_n, snoalb_n, z0brd_n, z0_n, emissi_n, cmc_n, t1_n, snowh_n, sneqv_n
   REAL :: albedo_n, ch_n, cm_n, xlai_n, sncovr_n, snotime1_n, ribb_n, cosz_n, soldir_n
   REAL :: stc_n(NSOLD_ORACLE), smc_n(NSOLD_ORACLE), sh2o_n(NSOLD_ORACLE)
   REAL :: embrd_n, eta_n, sheat_n, etak_n, fdown_n, ec_n, edir_n, ett_n, esnow_n
   REAL :: drip_n, dew_n, beta_n, etp_n, ssoil_n, flx1_n, flx2_n, flx3_n
   REAL :: flx4_n, fvb_n, fbur_n, fgsn_n, snomlt_n
   REAL :: ro1_n, ro2_n, ro3_n, rc_n, pc_n, rsmin_n, rcs_n, rct_n, rcq_n, rcsoil_n
   REAL :: soilw_n, soilm_n, q1_n, smcwlt_n, smcdry_n, smcref_n, smcmax_n
   REAL :: et_n(NSOLD_ORACLE), smav_n(NSOLD_ORACLE)
   REAL :: sfh_n, infx_n, etpnd_n, xsda_n, hfxp_n, qfxp_n, xqn_n, hcpct_n
   INTEGER :: ierr_n

!  ---- envelope accumulators, one row per compared field ----------------------------
   INTEGER, PARAMETER :: NF = 46
   CHARACTER(LEN=12) :: fname(NF)
   INTEGER           :: fcount(NF)
   INTEGER           :: fulp(NF)
   REAL              :: fabs(NF), frel(NF)
   CHARACTER(LEN=64) :: cdesc

!  ---- branch-coverage counters ------------------------------------------------------
!  A comparison that reports "0 differing" proves nothing unless the code RAN.  These count
!  how many cases actually reached each hard-to-reach branch, and the job fails if any of
!  them is zero.  Every one is read off the reference side's OUTPUTS, so it is evidence about
!  the physics, not about the harness.
   INTEGER :: cov_snowmelt, cov_runoff1, cov_runoff2, cov_drip, cov_dew, cov_esnow
   INTEGER :: cov_frzgra, cov_soilice, cov_negetp, cov_transp, cov_edir, cov_flx1
   INTEGER :: cov_flerch, cov_snowdepth


CONTAINS


   SUBROUTINE field_names()
   fname( 1)='T1'        ; fname( 2)='CMC'      ; fname( 3)='SNOWH'   ; fname( 4)='SNEQV'
   fname( 5)='SNCOVR'    ; fname( 6)='ALBEDO'   ; fname( 7)='ALB'     ; fname( 8)='EMISSI'
   fname( 9)='EMBRD'     ; fname(10)='Z0BRD'    ; fname(11)='Z0'      ; fname(12)='XLAI'
   fname(13)='SHDFAC'    ; fname(14)='SNOTIME1' ; fname(15)='RIBB'    ; fname(16)='ETA'
   fname(17)='SHEAT'     ; fname(18)='ETAKIN'   ; fname(19)='FDOWN'   ; fname(20)='EC'
   fname(21)='EDIR'      ; fname(22)='ETT'      ; fname(23)='ESNOW'   ; fname(24)='DRIP'
   fname(25)='DEW'       ; fname(26)='BETA'     ; fname(27)='ETP'     ; fname(28)='SSOIL'
   fname(29)='FLX1'      ; fname(30)='FLX2'     ; fname(31)='FLX3'    ; fname(32)='SNOMLT'
   fname(33)='RUNOFF1'   ; fname(34)='RUNOFF2'  ; fname(35)='RUNOFF3' ; fname(36)='RC'
   fname(37)='PC'        ; fname(38)='RCSOIL'   ; fname(39)='SOILW'   ; fname(40)='SOILM'
   fname(41)='Q1'        ; fname(42)='STC'      ; fname(43)='SMC'     ; fname(44)='SH2O'
   fname(45)='ET'        ; fname(46)='SMAV'
   END SUBROUTINE field_names

!  ------------------------------------------------------------------------------------
!  Bitwise comparison.  ULP distance is computed on the IEEE bit pattern via TRANSFER,
!  which is exact; max_rel is reported for context but NEVER used as the gate, because
!  several of these fields legitimately cross zero.
!  ------------------------------------------------------------------------------------
   SUBROUTINE cmp_s ( idx, a, b )
   INTEGER, INTENT(IN) :: idx
   REAL,    INTENT(IN) :: a, b
   INTEGER :: ia, ib, u
   REAL    :: d
   IF ( a == b ) THEN
      ! a == b is not the same test as identical bits for +0/-0, so check the bits too
      ia = TRANSFER(a, ia) ; ib = TRANSFER(b, ib)
      IF ( ia == ib ) RETURN
   END IF
   ia = TRANSFER(a, ia) ; ib = TRANSFER(b, ib)
   IF ( ia < 0 ) ia = -2147483647 - 1 - ia
   IF ( ib < 0 ) ib = -2147483647 - 1 - ib
   u  = ABS(ia - ib)
   d  = ABS(a - b)
   fcount(idx) = fcount(idx) + 1
   fulp(idx)   = MAX(fulp(idx), u)
   fabs(idx)   = MAX(fabs(idx), d)
   IF ( ABS(a) > 0.0 ) frel(idx) = MAX(frel(idx), d/ABS(a))
   nfail = nfail + 1
   END SUBROUTINE cmp_s

   SUBROUTINE cmp_a ( idx, a, b, n )
   INTEGER, INTENT(IN) :: idx, n
   REAL,    INTENT(IN) :: a(:), b(:)
   INTEGER :: i
   DO i = 1, n
      CALL cmp_s( idx, a(i), b(i) )
   END DO
   END SUBROUTINE cmp_a

!  ------------------------------------------------------------------------------------
!  Table setters.  The SAME generated include file is used for both modules, so the
!  reference and the ported core cannot be reading different parameter tables.
!  ------------------------------------------------------------------------------------
   SUBROUTINE set_tables_ref()
   USE module_sf_noahlsm_ref
   IMPLICIT NONE
   INCLUDE 'noah_tables.inc'
   END SUBROUTINE set_tables_ref

   SUBROUTINE set_tables_new()
   USE module_sf_noahlsm_new
   IMPLICIT NONE
   INCLUDE 'noah_tables.inc'
!  The device gets its own image of the tables, and this is the ONLY place it is filled.
   CALL NOAHLSM_TABLES_TO_DEVICE()
   END SUBROUTINE set_tables_new

!  ------------------------------------------------------------------------------------
!  POSITIVE CONTROL ON THE DEVICE TABLE COPY (PHASE_LSM_PLAN.md B3).
!
!  Corrupt the HOST copy of four tables AFTER the update device, and do not update again.
!  If the kernel really reads its own device image, the device arm's answer must not move by
!  a single bit.  If it does move, declare-create plus update-device is decoration and the
!  kernel has been reading host memory all along -- which under managed memory is exactly the
!  failure that would otherwise go unnoticed.
!
!  The same corruption is applied in the HOST arm, where it MUST change the answer.  A
!  control that cannot change anything proves nothing, so the job requires both directions.
!
!  This runs AFTER check_tables_agree: that check exists to prove the reference and ported
!  modules start from identical tables, and this deliberately breaks that, so the order
!  matters.
!  ------------------------------------------------------------------------------------
   SUBROUTINE corrupt_host_tables()
   USE module_sf_noahlsm_new
   IMPLICIT NONE
   BB(8)      = BB(8)      * 1.10
   MAXSMC(8)  = MAXSMC(8)  * 0.90
   NROTBL(18) = 4
   CSOIL_DATA = CSOIL_DATA * 1.05
   WRITE(*,'(A)') 'TABLE_CORRUPTION: applied to the HOST copy after update device'
   END SUBROUTINE corrupt_host_tables

!  A positive control on the table copy is NOT possible here (both modules are read from
!  the host in the host arms), so it is done separately in the mutate-a-table job below.
   SUBROUTINE check_tables_agree()
   USE module_sf_noahlsm_ref, ONLY : BB_R=>BB, MAXSMC_R=>MAXSMC, NROTBL_R=>NROTBL,     &
        SLOPE_DATA_R=>SLOPE_DATA, CSOIL_DATA_R=>CSOIL_DATA, LUCATS_R=>LUCATS,          &
        SLCATS_R=>SLCATS, SLPCATS_R=>SLPCATS, BARE_R=>BARE
   USE module_sf_noahlsm_new, ONLY : BB_N=>BB, MAXSMC_N=>MAXSMC, NROTBL_N=>NROTBL,     &
        SLOPE_DATA_N=>SLOPE_DATA, CSOIL_DATA_N=>CSOIL_DATA, LUCATS_N=>LUCATS,          &
        SLCATS_N=>SLCATS, SLPCATS_N=>SLPCATS, BARE_N=>BARE
   IMPLICIT NONE
   IF ( ANY(BB_R /= BB_N) .OR. ANY(MAXSMC_R /= MAXSMC_N) .OR. ANY(NROTBL_R /= NROTBL_N) &
        .OR. ANY(SLOPE_DATA_R /= SLOPE_DATA_N) .OR. CSOIL_DATA_R /= CSOIL_DATA_N        &
        .OR. LUCATS_R /= LUCATS_N .OR. SLCATS_R /= SLCATS_N .OR. SLPCATS_R /= SLPCATS_N &
        .OR. BARE_R /= BARE_N ) THEN
      WRITE(*,'(A)') 'ORACLE ABORT: the two modules do not hold identical tables'
      STOP 8
   END IF
   WRITE(*,'(A,3(A,I0))') 'tables agree', '  LUCATS=', LUCATS_N, '  SLCATS=', SLCATS_N, &
        '  SLPCATS=', SLPCATS_N
   END SUBROUTINE check_tables_agree

!  ------------------------------------------------------------------------------------
!  The case matrix.  Everything is a fixed literal or a deterministic function of icase;
!  no random numbers, so a rerun on any machine drives exactly the same inputs.
!  ------------------------------------------------------------------------------------
   SUBROUTINE make_case ( ic )
   INTEGER, INTENT(IN) :: ic
   INTEGER :: i
   REAL    :: smfrac

   ! ---- defaults: a warm, moist, vegetated land column, no snow, no precip, daytime ----
   nsoil    = 4
   sldpth(1:4) = (/ 0.1, 0.3, 0.6, 1.0 /)
   dt       = 1.0
   zlvl     = 10.0
   sfcprs   = 96000.0
   sfctmp   = 290.0
   th2      = 290.5
   q2       = 0.010
   q2sat    = 0.0125
   dqsdt2   = 7.5E-4
   sfcspd   = 4.0
   lwdn     = 330.0
   soldn    = 500.0
   solnet   = 400.0
   prcp     = 0.0
   ffrozp   = 0.0
   tbot     = 289.5
   vegtyp   = 18
   soiltyp  = 8
   slopetyp = 1
   isurban  = 1
   shdmin_c = 0.0
   shdmax_c = 1.0
   shdfac0  = 0.50
   alb0     = 0.18
   snoalb0  = 0.70
   z0brd0   = 0.40
   z00      = 0.40
   emissi0  = 0.95
   albedo0  = 0.18
   cmc0     = 0.0
   t10      = 291.0
   snowh0   = 0.0
   sneqv0   = 0.0
   sncovr0  = 0.0
   ch0      = 0.02
   cm0      = 0.02
   xlai0    = 3.0
   snotime10 = 0.0
   ribb0    = 0.0
   cosz0    = 0.7
   soldir0  = 0.0
   local     = .FALSE.
   rdlai2d   = .FALSE.
   usemonalb = .FALSE.
   ua_phys   = .FALSE.
   opt_thcnd = 1
   fasdas    = 0
   aoasis    = 1.0
   llanduse  = 'USGS'
   lsoil     = 'STAS'
   smfrac    = 0.30
   DO i = 1, NSOLD_ORACLE
      stc0(i)  = 290.0
      smc0(i)  = smfrac
      sh2o0(i) = smfrac
   END DO
   cdesc = 'warm moist land, no snow, no precip, day'

   SELECT CASE ( ic )
   CASE ( 1 )
      ! the default
   CASE ( 2 )
      ! dry soil: below the wilting point of soil type 8 (WLTSMC = 0.120), so DEVAP and
      ! TRANSP are fully stressed and RCSOIL saturates
      smc0(1:NSOLD_ORACLE) = 0.10 ; sh2o0(1:NSOLD_ORACLE) = 0.10
      cdesc = 'dry soil below wilting point'
   CASE ( 3 )
      ! saturated soil: above porosity-limited REFSMC, so SRT/SSTEP produce runoff
      smc0(1:NSOLD_ORACLE) = 0.46 ; sh2o0(1:NSOLD_ORACLE) = 0.46
      cdesc = 'near-saturated soil'
   CASE ( 4 )
      ! DT = 1800 s, not the LES's 1 s: at dt=1 s the canopy intercepts ~2.5e-6 m against a
      ! CMCMAX of SHDFAC*CMCMAX_DATA = 2.5e-4 m, so DRIP is unreachable.  1800 s is inside
      ! Noah's documented DT <= 3600 s limit.
      prcp = 5.0E-3 ; dt = 1800.0
      cdesc = 'heavy rain, dt=1800s: interception, DRIP, PCPDRP, runoff'
   CASE ( 5 )
      prcp = 5.0E-3 ; cmc0 = 2.4E-4 ; dt = 1800.0
      cdesc = 'rain onto an already-wet canopy (CMC near CMCMAX)'
   CASE ( 6 )
      ! snow on the ground, cold: SNOPAC, SNFRAC, SNOWZ0, SNOWPACK, CSNOW
      sneqv0 = 0.020 ; snowh0 = 0.10 ; sncovr0 = 1.0
      t10 = 268.0 ; sfctmp = 267.0 ; th2 = 267.5 ; tbot = 272.0
      stc0(1:NSOLD_ORACLE) = 270.0
      sh2o0(1:NSOLD_ORACLE) = 0.10           ! SMC - SH2O is real soil ice
      q2 = 0.0020 ; q2sat = 0.0025 ; dqsdt2 = 1.8E-4
      ffrozp = 1.0
      cdesc = 'cold snowpack, frozen soil'
   CASE ( 7 )
      ! snowing onto a snowpack: SNOW_NEW plus the melt path
      sneqv0 = 0.020 ; snowh0 = 0.10 ; sncovr0 = 1.0
      t10 = 271.0 ; sfctmp = 271.5 ; th2 = 272.0 ; tbot = 272.0
      stc0(1:NSOLD_ORACLE) = 272.0 ; sh2o0(1:NSOLD_ORACLE) = 0.20
      prcp = 3.0E-3 ; ffrozp = 1.0
      q2 = 0.0030 ; q2sat = 0.0035 ; dqsdt2 = 2.4E-4
      cdesc = 'snowing onto a snowpack, near melting'
   CASE ( 8 )
      ! FREEZING RAIN: air above freezing, ground below.  FRZGRA is unreachable otherwise.
      t10 = 271.0 ; sfctmp = 275.0 ; th2 = 275.5 ; tbot = 272.0
      stc0(1:NSOLD_ORACLE) = 271.5 ; sh2o0(1:NSOLD_ORACLE) = 0.15
      prcp = 2.0E-3 ; ffrozp = 0.0
      cdesc = 'freezing rain (FRZGRA)'
   CASE ( 9 )
      ! deeply frozen soil: FRH2O's Newton iteration, SNKSRC, TMPAVG, TBND
      t10 = 260.0 ; sfctmp = 258.0 ; th2 = 258.5 ; tbot = 270.0
      stc0(1:NSOLD_ORACLE) = 262.0 ; sh2o0(1:NSOLD_ORACLE) = 0.05
      q2 = 0.0008 ; q2sat = 0.0011 ; dqsdt2 = 9.0E-5
      cdesc = 'deeply frozen soil, no snow (FRH2O Newton)'
   CASE ( 10 )
      ! a temperature only just below freezing, where FRH2O's iteration is hardest and the
      ! Flerchinger fall-back (KCOUNT == 0, upstream a PRINT) becomes reachable
      t10 = 273.10 ; sfctmp = 273.05 ; th2 = 273.10 ; tbot = 273.0
      stc0(1:NSOLD_ORACLE) = 273.14 ; sh2o0(1:NSOLD_ORACLE) = 0.29
      cdesc = 'soil just below 273.15 (FRH2O convergence edge)'
   CASE ( 11 )
      soldn = 0.0 ; solnet = 0.0 ; cosz0 = 0.0
      cdesc = 'night (SOLDN = 0), CANRES RCS branch'
   CASE ( 12 )
      shdfac0 = 1.0 ; shdmax_c = 1.0 ; shdmin_c = 0.0
      cdesc = 'SHDFAC >= SHDMAX branch'
   CASE ( 13 )
      shdfac0 = 0.0 ; shdmax_c = 1.0 ; shdmin_c = 0.0
      cdesc = 'SHDFAC <= SHDMIN branch'
   CASE ( 14 )
      shdmin_c = 0.30 ; shdmax_c = 0.30 ; shdfac0 = 0.30
      cdesc = 'SHDMAX == SHDMIN (the 0.5/0.5 average branch)'
   CASE ( 15 )
      vegtyp = 19               ! BARE in VEGPARM.TBL -> REDPRM forces SHDFAC = 0
      cdesc = 'VEGTYP == BARE'
   CASE ( 16 )
      vegtyp = 1 ; isurban = 1  ! urban: SFLX overrides SHDFAC/RSMIN/SMC* wholesale
      cdesc = 'VEGTYP == ISURBAN override'
   CASE ( 17 )
      nsoil = 2 ; sldpth(1:2) = (/ 0.1, 0.3 /)
      cdesc = 'NSOIL = 2'
   CASE ( 18 )
      nsoil = 6 ; sldpth(1:6) = (/ 0.1, 0.3, 0.6, 1.0, 1.0, 1.0 /)
      cdesc = 'NSOIL = 6'
   CASE ( 19 )
      soiltyp = 1               ! SAND: high SATDK, low WLTSMC
      smc0(1:NSOLD_ORACLE) = 0.20 ; sh2o0(1:NSOLD_ORACLE) = 0.20
      cdesc = 'soil type 1 (SAND)'
   CASE ( 20 )
      soiltyp = 12              ! CLAY: low SATDK, high WLTSMC
      smc0(1:NSOLD_ORACLE) = 0.40 ; sh2o0(1:NSOLD_ORACLE) = 0.40
      cdesc = 'soil type 12 (CLAY)'
   CASE ( 21 )
      ua_phys = .TRUE.          ! the FLX4/FVB/FBUR/FGSN path
      sneqv0 = 0.010 ; snowh0 = 0.05 ; sncovr0 = 0.6
      t10 = 271.0 ; sfctmp = 270.0 ; th2 = 270.5 ; tbot = 272.0
      stc0(1:NSOLD_ORACLE) = 271.0 ; sh2o0(1:NSOLD_ORACLE) = 0.20
      cdesc = 'UA_PHYS = .TRUE. with a partial snowpack'
   CASE ( 22 )
      opt_thcnd = 2             ! the second thermal-conductivity option in TDFCND
      cdesc = 'OPT_THCND = 2'
   CASE ( 23 )
      ! a thin snowpack over warm soil: SNCOVR < 1, the melt-through path
      sneqv0 = 0.002 ; snowh0 = 0.01 ; sncovr0 = 0.2
      t10 = 274.0 ; sfctmp = 276.0 ; th2 = 276.5
      stc0(1:NSOLD_ORACLE) = 275.0
      cdesc = 'thin melting snowpack over warm soil'
   CASE ( 24 )
      ! DEWFALL.  ETP < 0 needs the air to be wetter than saturation at the SURFACE, so the
      ! ground is cold and the air is humid: Q2 well above Q2SAT.  This is the only route to
      ! the DEW branch and to EDIR/EC/ETT being bypassed entirely.
      q2 = 0.0200 ; q2sat = 0.0060 ; dqsdt2 = 4.0E-4
      sfctmp = 280.0 ; th2 = 280.5 ; t10 = 278.0 ; tbot = 279.0
      stc0(1:NSOLD_ORACLE) = 278.5
      lwdn = 250.0 ; soldn = 0.0 ; solnet = 0.0 ; cosz0 = 0.0
      cdesc = 'dewfall (ETP < 0, DEW branch)'
   END SELECT

   ! Perturb every column slightly per case so no two cases are the same point, and so a
   ! constant-folding compiler cannot collapse them.
   DO i = 1, nsoil
      stc0(i)  = stc0(i)  + 0.01 * REAL(i) + 0.001 * REAL(ic)
      smc0(i)  = smc0(i)  + 0.002 * REAL(i)
      sh2o0(i) = MIN( sh2o0(i) + 0.002 * REAL(i), smc0(i) )
   END DO
   END SUBROUTINE make_case

   SUBROUTINE load_state_ref()
   INTEGER :: i
   shdfac_r=shdfac0 ; alb_r=alb0 ; snoalb_r=snoalb0 ; z0brd_r=z0brd0 ; z0_r=z00
   emissi_r=emissi0 ; cmc_r=cmc0 ; t1_r=t10 ; snowh_r=snowh0 ; sneqv_r=sneqv0
   albedo_r=albedo0 ; ch_r=ch0 ; cm_r=cm0 ; xlai_r=xlai0 ; sncovr_r=sncovr0
   snotime1_r=snotime10 ; ribb_r=ribb0 ; cosz_r=cosz0 ; soldir_r=soldir0
   sfh_r=0.0 ; infx_r=0.0 ; etpnd_r=0.0
   xsda_r=0.0 ; hfxp_r=0.0 ; qfxp_r=0.0 ; xqn_r=0.0 ; hcpct_r=0.0
   DO i = 1, NSOLD_ORACLE
      stc_r(i)=stc0(i) ; smc_r(i)=smc0(i) ; sh2o_r(i)=sh2o0(i)
      et_r(i)=0.0 ; smav_r(i)=0.0
   END DO
   END SUBROUTINE load_state_ref

   SUBROUTINE load_state_new()
   INTEGER :: i
   shdfac_n=shdfac0 ; alb_n=alb0 ; snoalb_n=snoalb0 ; z0brd_n=z0brd0 ; z0_n=z00
   emissi_n=emissi0 ; cmc_n=cmc0 ; t1_n=t10 ; snowh_n=snowh0 ; sneqv_n=sneqv0
   albedo_n=albedo0 ; ch_n=ch0 ; cm_n=cm0 ; xlai_n=xlai0 ; sncovr_n=sncovr0
   snotime1_n=snotime10 ; ribb_n=ribb0 ; cosz_n=cosz0 ; soldir_n=soldir0
   sfh_n=0.0 ; infx_n=0.0 ; etpnd_n=0.0
   xsda_n=0.0 ; hfxp_n=0.0 ; qfxp_n=0.0 ; xqn_n=0.0 ; hcpct_n=0.0
   ierr_n = 0
   DO i = 1, NSOLD_ORACLE
      stc_n(i)=stc0(i) ; smc_n(i)=smc0(i) ; sh2o_n(i)=sh2o0(i)
      et_n(i)=0.0 ; smav_n(i)=0.0
   END DO
   END SUBROUTINE load_state_new

!  ------------------------------------------------------------------------------------
!  The reference call: pre-port SFLX, always on the host.
!  ------------------------------------------------------------------------------------
   SUBROUTINE call_ref()
   USE module_sf_noahlsm_ref, ONLY : SFLX_REF => SFLX
   IMPLICIT NONE
   REAL :: dumr
   dumr = sfcspd
   CALL SFLX_REF ( 1, 1, ffrozp, isurban, dt, zlvl, nsoil, sldpth,   &
        local, llanduse, lsoil,                                               &
        lwdn, soldn, solnet, sfcprs, prcp, sfctmp, q2, dumr,                  &
        cosz_r, dumr, soldir_r,                                               &
        th2, q2sat, dqsdt2,                                                   &
        vegtyp, soiltyp, slopetyp, shdfac_r, shdmin_c, shdmax_c,              &
        alb_r, snoalb_r, tbot, z0brd_r, z0_r, emissi_r, embrd_r,              &
        cmc_r, t1_r, stc_r, smc_r, sh2o_r,         &
        snowh_r, sneqv_r, albedo_r, ch_r, cm_r,                               &
        eta_r, sheat_r, etak_r, fdown_r,                                      &
        ec_r, edir_r, et_r, ett_r, esnow_r, drip_r, dew_r,           &
        beta_r, etp_r, ssoil_r,                                               &
        flx1_r, flx2_r, flx3_r,                                               &
        flx4_r, fvb_r, fbur_r, fgsn_r, ua_phys,                               &
        snomlt_r, sncovr_r,                                                   &
        ro1_r, ro2_r, ro3_r,                                                  &
        rc_r, pc_r, rsmin_r, xlai_r, rcs_r, rct_r, rcq_r, rcsoil_r,           &
        soilw_r, soilm_r, q1_r, smav_r,                              &
        rdlai2d, usemonalb,                                                   &
        snotime1_r,                                                           &
        ribb_r,                                                               &
        smcwlt_r, smcdry_r, smcref_r, smcmax_r, nroot_r,                      &
        sfh_r, infx_r, etpnd_r, opt_thcnd, aoasis,                            &
        xsda_r, hfxp_r, qfxp_r, xqn_r, fasdas, hcpct_r )
   END SUBROUTINE call_ref

!  ------------------------------------------------------------------------------------
!  The ported call.  With -DNOAH_ORACLE_HOST it is a plain host call; otherwise it is made
!  from inside an `acc parallel` region, so the WHOLE `acc routine seq` call tree executes
!  on the V100 -- the same code path the model's kernel takes.
!  ------------------------------------------------------------------------------------
   SUBROUTINE call_new()
   USE module_sf_noahlsm_new, ONLY : SFLX
   IMPLICIT NONE
   REAL :: dumn
   dumn = sfcspd
#ifndef NOAH_ORACLE_HOST
!$acc parallel num_gangs(1) num_workers(1) vector_length(1) &
!$acc   copy(shdfac_n,alb_n,snoalb_n,z0brd_n,z0_n,emissi_n,cmc_n,t1_n,snowh_n,sneqv_n) &
!$acc   copy(albedo_n,ch_n,cm_n,xlai_n,sncovr_n,snotime1_n,ribb_n,cosz_n,soldir_n) &
!$acc   copy(stc_n,smc_n,sh2o_n,et_n,smav_n,dumn) &
!$acc   copy(embrd_n,eta_n,sheat_n,etak_n,fdown_n,ec_n,edir_n,ett_n,esnow_n) &
!$acc   copy(drip_n,dew_n,beta_n,etp_n,ssoil_n,flx1_n,flx2_n,flx3_n) &
!$acc   copy(flx4_n,fvb_n,fbur_n,fgsn_n,snomlt_n,ro1_n,ro2_n,ro3_n) &
!$acc   copy(rc_n,pc_n,rsmin_n,rcs_n,rct_n,rcq_n,rcsoil_n,soilw_n,soilm_n,q1_n) &
!$acc   copy(smcwlt_n,smcdry_n,smcref_n,smcmax_n,nroot_n,ierr_n) &
!$acc   copy(sfh_n,infx_n,etpnd_n,xsda_n,hfxp_n,qfxp_n,xqn_n,hcpct_n) &
!$acc   copyin(sldpth,llanduse,lsoil)
#endif
   CALL SFLX ( 1, 1, ffrozp, isurban, dt, zlvl, nsoil, sldpth,       &
        local, llanduse, lsoil,                                               &
        lwdn, soldn, solnet, sfcprs, prcp, sfctmp, q2, dumn,                  &
        cosz_n, dumn, soldir_n,                                               &
        th2, q2sat, dqsdt2,                                                   &
        vegtyp, soiltyp, slopetyp, shdfac_n, shdmin_c, shdmax_c,              &
        alb_n, snoalb_n, tbot, z0brd_n, z0_n, emissi_n, embrd_n,              &
        cmc_n, t1_n, stc_n, smc_n, sh2o_n,         &
        snowh_n, sneqv_n, albedo_n, ch_n, cm_n,                               &
        eta_n, sheat_n, etak_n, fdown_n,                                      &
        ec_n, edir_n, et_n, ett_n, esnow_n, drip_n, dew_n,           &
        beta_n, etp_n, ssoil_n,                                               &
        flx1_n, flx2_n, flx3_n,                                               &
        flx4_n, fvb_n, fbur_n, fgsn_n, ua_phys,                               &
        snomlt_n, sncovr_n,                                                   &
        ro1_n, ro2_n, ro3_n,                                                  &
        rc_n, pc_n, rsmin_n, xlai_n, rcs_n, rct_n, rcq_n, rcsoil_n,           &
        soilw_n, soilm_n, q1_n, smav_n,                              &
        rdlai2d, usemonalb,                                                   &
        snotime1_n,                                                           &
        ribb_n,                                                               &
        smcwlt_n, smcdry_n, smcref_n, smcmax_n, nroot_n,                      &
        sfh_n, infx_n, etpnd_n, opt_thcnd, aoasis,                            &
        xsda_n, hfxp_n, qfxp_n, xqn_n, fasdas, hcpct_n, ierr_n )
#ifndef NOAH_ORACLE_HOST
!$acc end parallel
#endif
   END SUBROUTINE call_new

END MODULE noah_oracle_state

PROGRAM noah_oracle
   USE noah_oracle_state
   IMPLICIT NONE
   CALL set_tables_ref()
   CALL set_tables_new()
   CALL check_tables_agree()
#ifdef NOAH_ORACLE_CORRUPT_TABLES
   CALL corrupt_host_tables()
#endif

   CALL field_names()
   fcount = 0 ; fulp = 0 ; fabs = 0.0 ; frel = 0.0
   nfail_total = 0
   cov_snowmelt=0 ; cov_runoff1=0 ; cov_runoff2=0 ; cov_drip=0 ; cov_dew=0 ; cov_esnow=0
   cov_frzgra=0 ; cov_soilice=0 ; cov_negetp=0 ; cov_transp=0 ; cov_edir=0 ; cov_flx1=0
   cov_flerch=0 ; cov_snowdepth=0

   DO icase = 1, NCASE

      CALL make_case( icase )

      ! ---- reference side: pristine state -> pre-port SFLX, on the host --------------
      CALL load_state_ref()
      CALL call_ref()

      ! ---- ported side: the SAME pristine state -> ported SFLX ----------------------
      CALL load_state_new()
      CALL call_new()

      nfail = 0
      CALL cmp_s( 1, t1_r,       t1_n)
      CALL cmp_s( 2, cmc_r,      cmc_n)
      CALL cmp_s( 3, snowh_r,    snowh_n)
      CALL cmp_s( 4, sneqv_r,    sneqv_n)
      CALL cmp_s( 5, sncovr_r,   sncovr_n)
      CALL cmp_s( 6, albedo_r,   albedo_n)
      CALL cmp_s( 7, alb_r,      alb_n)
      CALL cmp_s( 8, emissi_r,   emissi_n)
      CALL cmp_s( 9, embrd_r,    embrd_n)
      CALL cmp_s(10, z0brd_r,    z0brd_n)
      CALL cmp_s(11, z0_r,       z0_n)
      CALL cmp_s(12, xlai_r,     xlai_n)
      CALL cmp_s(13, shdfac_r,   shdfac_n)
      CALL cmp_s(14, snotime1_r, snotime1_n)
      CALL cmp_s(15, ribb_r,     ribb_n)
      CALL cmp_s(16, eta_r,      eta_n)
      CALL cmp_s(17, sheat_r,    sheat_n)
      CALL cmp_s(18, etak_r,     etak_n)
      CALL cmp_s(19, fdown_r,    fdown_n)
      CALL cmp_s(20, ec_r,       ec_n)
      CALL cmp_s(21, edir_r,     edir_n)
      CALL cmp_s(22, ett_r,      ett_n)
      CALL cmp_s(23, esnow_r,    esnow_n)
      CALL cmp_s(24, drip_r,     drip_n)
      CALL cmp_s(25, dew_r,      dew_n)
      CALL cmp_s(26, beta_r,     beta_n)
      CALL cmp_s(27, etp_r,      etp_n)
      CALL cmp_s(28, ssoil_r,    ssoil_n)
      CALL cmp_s(29, flx1_r,     flx1_n)
      CALL cmp_s(30, flx2_r,     flx2_n)
      CALL cmp_s(31, flx3_r,     flx3_n)
      CALL cmp_s(32, snomlt_r,   snomlt_n)
      CALL cmp_s(33, ro1_r,      ro1_n)
      CALL cmp_s(34, ro2_r,      ro2_n)
      CALL cmp_s(35, ro3_r,      ro3_n)
      CALL cmp_s(36, rc_r,       rc_n)
      CALL cmp_s(37, pc_r,       pc_n)
      CALL cmp_s(38, rcsoil_r,   rcsoil_n)
      CALL cmp_s(39, soilw_r,    soilw_n)
      CALL cmp_s(40, soilm_r,    soilm_n)
      CALL cmp_s(41, q1_r,       q1_n)
      CALL cmp_a(42, stc_r,      stc_n,  nsoil)
      CALL cmp_a(43, smc_r,      smc_n,  nsoil)
      CALL cmp_a(44, sh2o_r,     sh2o_n, nsoil)
      CALL cmp_a(45, et_r,       et_n,   nsoil)
      CALL cmp_a(46, smav_r,     smav_n, nsoil)

      IF ( nroot_r /= nroot_n ) THEN
         WRITE(*,'(A,I3,A,I0,A,I0)') 'CASE ',icase,' NROOT differs: ref=',nroot_r,' port=',nroot_n
         nfail = nfail + 1
      END IF
      IF ( ierr_n /= 0 .AND. ierr_n /= 64 ) THEN
         WRITE(*,'(A,I3,A,I0)') 'CASE ',icase,' ported SFLX raised a fatal NOAH_IERR mask ',ierr_n
         nfail = nfail + 1
      END IF

      ! ---- branch coverage, read off the reference side's outputs -------------------
      IF ( snomlt_r  >  0.0 ) cov_snowmelt  = cov_snowmelt  + 1
      IF ( ro1_r     >  0.0 ) cov_runoff1   = cov_runoff1   + 1
      IF ( ro2_r     >  0.0 ) cov_runoff2   = cov_runoff2   + 1
      IF ( drip_r    >  0.0 ) cov_drip      = cov_drip      + 1
      IF ( dew_r     >  0.0 ) cov_dew       = cov_dew       + 1
      IF ( esnow_r   /= 0.0 ) cov_esnow     = cov_esnow     + 1
      IF ( flx2_r    /= 0.0 ) cov_frzgra    = cov_frzgra    + 1
      IF ( flx1_r    /= 0.0 ) cov_flx1      = cov_flx1      + 1
      IF ( etp_r     <  0.0 ) cov_negetp    = cov_negetp    + 1
      IF ( ett_r     >  0.0 ) cov_transp    = cov_transp    + 1
      IF ( edir_r    >  0.0 ) cov_edir      = cov_edir      + 1
      IF ( sneqv_r   >  0.0 ) cov_snowdepth = cov_snowdepth + 1
      IF ( ANY( smc_r(1:nsoil) - sh2o_r(1:nsoil) > 1.0E-6 ) ) cov_soilice = cov_soilice + 1
      IF ( IAND(ierr_n,64) /= 0 ) cov_flerch = cov_flerch + 1

      WRITE(*,'(A,I3,2X,A40,2X,A,I0)') 'CASE ',icase, cdesc, 'ierr=', ierr_n
      WRITE(*,'(A,6(1X,A,ES11.4))') '     ', 'ETP=',etp_r, 'SHEAT=',sheat_r, &
           'ETA=',eta_r, 'SSOIL=',ssoil_r, 'T1=',t1_r, 'STC1=',stc_r(1)
      WRITE(*,'(A,6(1X,A,ES11.4))') '     ', 'EDIR=',edir_r, 'ETT=',ett_r, 'EC=',ec_r, &
           'SNOMLT=',snomlt_r, 'RUNOFF1=',ro1_r, 'RUNOFF2=',ro2_r
      WRITE(*,'(A,6(1X,A,ES11.4))') '     ', 'DRIP=',drip_r, 'DEW=',dew_r, &
           'ESNOW=',esnow_r, 'FLX1=',flx1_r, 'FLX2=',flx2_r, 'FLX3=',flx3_r
      nfail_total = nfail_total + nfail
   END DO

   ! ---- the envelope, one line per field --------------------------------------------
   WRITE(*,'(A)') ''
   WRITE(*,'(A)') 'ENVELOPE (reference host vs ported, all cases)'
   DO k = 1, NF
      WRITE(*,'(A,1X,A12,1X,A,I0,1X,A,I0,1X,A,ES12.5,1X,A,ES12.5)') &
        'FIELD', fname(k), 'differing=', fcount(k), 'max_ulp=', fulp(k), &
        'max_abs=', fabs(k), 'max_rel=', frel(k)
   END DO
   WRITE(*,'(A,I0)') 'TOTAL_DIFFERING ', SUM(fcount)
   WRITE(*,'(A,I0)') 'CASE_FAILURES ', nfail_total

   WRITE(*,'(A)') ''
   WRITE(*,'(A)') 'BRANCH COVERAGE (cases out of NCASE that reached each branch)'
   WRITE(*,'(A,I0)') 'COV snowpack_present      ', cov_snowdepth
   WRITE(*,'(A,I0)') 'COV snowmelt              ', cov_snowmelt
   WRITE(*,'(A,I0)') 'COV sublimation_ESNOW     ', cov_esnow
   WRITE(*,'(A,I0)') 'COV precip_snow_flux_FLX1 ', cov_flx1
   WRITE(*,'(A,I0)') 'COV freezing_rain_FLX2    ', cov_frzgra
   WRITE(*,'(A,I0)') 'COV soil_ice_present      ', cov_soilice
   WRITE(*,'(A,I0)') 'COV surface_runoff        ', cov_runoff1
   WRITE(*,'(A,I0)') 'COV baseflow_runoff       ', cov_runoff2
   WRITE(*,'(A,I0)') 'COV canopy_DRIP           ', cov_drip
   WRITE(*,'(A,I0)') 'COV dewfall               ', cov_dew
   WRITE(*,'(A,I0)') 'COV negative_ETP          ', cov_negetp
   WRITE(*,'(A,I0)') 'COV transpiration         ', cov_transp
   WRITE(*,'(A,I0)') 'COV direct_evaporation    ', cov_edir
   WRITE(*,'(A,I0)') 'COV FRH2O_flerchinger     ', cov_flerch
!  cov_flerch is REPORTED, NOT REQUIRED.  It counts FRH2O's Newton solve failing to converge
!  in 10 iterations, which upstream signalled with a PRINT and carried on.  Forcing it would
!  mean choosing inputs for which UPSTREAM does not converge either, and there is no honest
!  way to call that a regime the model runs in.  Every other branch below is mandatory.
   IF ( cov_snowdepth == 0 .OR. cov_snowmelt == 0 .OR. cov_esnow == 0 .OR. cov_flx1 == 0 &
        .OR. cov_frzgra == 0 .OR. cov_soilice == 0 .OR. cov_runoff1 == 0                 &
        .OR. cov_runoff2 == 0 .OR. cov_drip == 0 .OR. cov_negetp == 0                    &
        .OR. cov_dew == 0 .OR. cov_transp == 0 .OR. cov_edir == 0 ) THEN
      WRITE(*,'(A)') 'COVERAGE: FAIL -- a branch the case matrix claims to reach was never taken'
   ELSE
      WRITE(*,'(A)') 'COVERAGE: PASS'
   END IF

END PROGRAM noah_oracle
