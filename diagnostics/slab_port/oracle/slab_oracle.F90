! =====================================================================================
! SLAB DIRECT ORACLE
!
! Drives the pre-port SLAB (renamed SLAB_REF, byte-identical to git HEAD apart from the
! module/procedure names) and the ported SLAB over the SAME pinned inputs and compares
! every INOUT field bit-for-bit.
!
! Built twice from one source:
!   slab_oracle_gpu    ported SLAB takes its collapse(2) branch (compiled without -acc on
!                      the login node it is plain host code, which is the point: it proves
!                      the code the KERNEL runs is a faithful transcription)
!   slab_oracle_host   ported SLAB compiled -DSLAB_HOST_ONLY, i.e. SLAB1D -> SLAB_COL
!
! Coverage the fixture cannot reach on its own is forced here:
!   - rows that are entirely water (the pre-port whole-row XLDCOL early exit), rows that
!     are entirely land, and mixed rows
!   - DELTSM large enough that NSOIL > 1, which is the only way to reach the ITSOIL>1
!     branch where HFX/QFX accumulate across soil sub-timesteps
!   - IFSNOW = 0 and 1, with SNOWC > 0 and sub-freezing / above-freezing soil
!   - radiation = .true. and .false.
!   - FLQC == 0 columns (the QSFC else branch)
! =====================================================================================
PROGRAM slab_oracle

   USE module_sf_slab_ref, ONLY : SLAB_REF
   USE module_sf_slab,     ONLY : SLAB

   IMPLICIT NONE

   INTEGER, PARAMETER :: ids=1, ide=18, jds=1, jde=7, kds=1, kde=6
   INTEGER, PARAMETER :: ims=-2, ime=21, jms=-2, jme=10, kms=1, kme=6
   INTEGER, PARAMETER :: its=1, ite=17, jts=1, jte=6, kts=1, kte=5
   INTEGER, PARAMETER :: nsl=5

   REAL, DIMENSION(ims:ime,kms:kme,jms:jme) :: T3D,QV3D,P3D
   REAL, DIMENSION(ims:ime,jms:jme) :: PSFC,XLAND,TMN,GSW,GLW,THC,SNOWC,EMISS,MAVAIL
   REAL, DIMENSION(ims:ime,jms:jme) :: FLHC0,FLQC0,HFX0,QFX0,LH0,TSK0,QSFC0,CHKLOWQ0,CAPG0
   REAL, DIMENSION(ims:ime,jms:jme) :: FLHCa,FLQCa,HFXa,QFXa,LHa,TSKa,QSFCa,CHKLOWQa,CAPGa
   REAL, DIMENSION(ims:ime,jms:jme) :: FLHCb,FLQCb,HFXb,QFXb,LHb,TSKb,QSFCb,CHKLOWQb,CAPGb
   REAL, DIMENSION(ims:ime,1:nsl,jms:jme) :: TSLB0,TSLBa,TSLBb
   REAL, DIMENSION(nsl) :: ZS,DZS

   REAL    :: ROVCP,XLV,DTMIN,SVP1,SVP2,SVP3,SVPT0,EP2,KARMAN,EOMEG,STBOLT,P1000mb
   REAL    :: DELTSM
   INTEGER :: IFSNOW
   LOGICAL :: radiation

   INTEGER :: icase, i, j, l, seed, nsoil_expected, nfail, nfail_total
   CHARACTER(LEN=64) :: cname

   ! Global (over all cases) per-field bookkeeping, so the harness can gate on an
   ! envelope instead of on exactness -- see SLAB_PORT_RESULTS.md 3.2 for why exactness
   ! across the host/device boundary is not achievable for this scheme.
   INTEGER, PARAMETER :: nfld = 10
   CHARACTER(LEN=8) :: fname(nfld)
   INTEGER :: gcnt(nfld), gulp(nfld)
   REAL    :: grel(nfld), gabs(nfld)
   INTEGER :: ifld

   ROVCP   = 287.0/1004.5
   XLV     = 2.5e6
   DTMIN   = 1.0
   SVP1    = 0.6112
   SVP2    = 17.67
   SVP3    = 29.65
   SVPT0   = 273.15
   EP2     = 0.622
   KARMAN  = 0.4
   EOMEG   = 7.2921e-5
   STBOLT  = 5.67051e-8
   P1000mb = 100000.

   ! init_soil_depth_1: dzs(1)=.01, doubling; zs = running midpoint depth
   DZS(1) = 0.01
   ZS(1)  = 0.5*DZS(1)
   DO l = 2, nsl
      DZS(l) = 2.0*DZS(l-1)
      ZS(l)  = ZS(l-1) + 0.5*DZS(l-1) + 0.5*DZS(l)
   ENDDO

   fname = (/ 'HFX     ','QFX     ','LH      ','TSK     ','QSFC    ', &
              'CHKLOWQ ','CAPG    ','FLHC    ','FLQC    ','TSLB    ' /)
   gcnt = 0; gulp = 0; grel = 0.0; gabs = 0.0

   nfail_total = 0

   DO icase = 1, 8

      SELECT CASE (icase)
      CASE (1); cname='dt=1  nosnow norad';   DELTSM=1.0;   IFSNOW=0; radiation=.false.
      CASE (2); cname='dt=1  nosnow rad';     DELTSM=1.0;   IFSNOW=0; radiation=.true.
      CASE (3); cname='dt=1  snow   rad';     DELTSM=1.0;   IFSNOW=1; radiation=.true.
      CASE (4); cname='dt=200 nosnow rad';    DELTSM=200.0; IFSNOW=0; radiation=.true.
      CASE (5); cname='dt=200 snow   rad';    DELTSM=200.0; IFSNOW=1; radiation=.true.
      CASE (6); cname='dt=200 snow   norad';  DELTSM=200.0; IFSNOW=1; radiation=.false.
      CASE (7); cname='dt=40  snow   rad';    DELTSM=40.0;  IFSNOW=1; radiation=.true.
      CASE (8); cname='dt=1000 snow  rad';    DELTSM=1000.0;IFSNOW=1; radiation=.true.
      END SELECT

      nsoil_expected = 1 + INT(1.25*4.0*5.e-7/DZS(1)*DELTSM/DZS(1))

      seed = 12345 + 977*icase
      CALL fill_state(seed)

      FLHCa=FLHC0; FLQCa=FLQC0; HFXa=HFX0; QFXa=QFX0; LHa=LH0
      TSKa=TSK0; QSFCa=QSFC0; CHKLOWQa=CHKLOWQ0; CAPGa=CAPG0; TSLBa=TSLB0
      FLHCb=FLHC0; FLQCb=FLQC0; HFXb=HFX0; QFXb=QFX0; LHb=LH0
      TSKb=TSK0; QSFCb=QSFC0; CHKLOWQb=CHKLOWQ0; CAPGb=CAPG0; TSLBb=TSLB0

      CALL SLAB_REF(T3D,QV3D,P3D,FLHCa,FLQCa,                        &
                    PSFC,XLAND,TMN,HFXa,QFXa,LHa,TSKa,QSFCa,CHKLOWQa,&
                    GSW,GLW,CAPGa,THC,SNOWC,EMISS,MAVAIL,            &
                    DELTSM,ROVCP,XLV,DTMIN,IFSNOW,                   &
                    SVP1,SVP2,SVP3,SVPT0,EP2,                        &
                    KARMAN,EOMEG,STBOLT,                             &
                    TSLBa,ZS,DZS,nsl,radiation,                      &
                    P1000mb,                                         &
                    ids,ide, jds,jde, kds,kde,                       &
                    ims,ime, jms,jme, kms,kme,                       &
                    its,ite, jts,jte, kts,kte                        )

      CALL SLAB    (T3D,QV3D,P3D,FLHCb,FLQCb,                        &
                    PSFC,XLAND,TMN,HFXb,QFXb,LHb,TSKb,QSFCb,CHKLOWQb,&
                    GSW,GLW,CAPGb,THC,SNOWC,EMISS,MAVAIL,            &
                    DELTSM,ROVCP,XLV,DTMIN,IFSNOW,                   &
                    SVP1,SVP2,SVP3,SVPT0,EP2,                        &
                    KARMAN,EOMEG,STBOLT,                             &
                    TSLBb,ZS,DZS,nsl,radiation,                      &
                    P1000mb,                                         &
                    ids,ide, jds,jde, kds,kde,                       &
                    ims,ime, jms,jme, kms,kme,                       &
                    its,ite, jts,jte, kts,kte                        )

      nfail = 0
      CALL cmp2d(1 ,HFXa,HFXb,nfail)
      CALL cmp2d(2 ,QFXa,QFXb,nfail)
      CALL cmp2d(3 ,LHa,LHb,nfail)
      CALL cmp2d(4 ,TSKa,TSKb,nfail)
      CALL cmp2d(5 ,QSFCa,QSFCb,nfail)
      CALL cmp2d(6 ,CHKLOWQa,CHKLOWQb,nfail)
      CALL cmp2d(7 ,CAPGa,CAPGb,nfail)
      CALL cmp2d(8 ,FLHCa,FLHCb,nfail)
      CALL cmp2d(9 ,FLQCa,FLQCb,nfail)
      CALL cmp3d(10,TSLBa,TSLBb,nfail)

      WRITE(*,'(A,I2,1X,A22,A,I3,A,I4,A)') 'case ',icase,TRIM(cname), &
           '  NSOIL=',nsoil_expected,'  differing values=',nfail,''
      nfail_total = nfail_total + nfail

      ! Prove the case actually did something: at least one land column must have moved.
      IF ( MAXVAL(ABS(TSKb(its:ite,jts:jte)-TSK0(its:ite,jts:jte))) .LE. 0.0 ) THEN
         WRITE(*,'(A,I2)') 'ORACLE ABORT: TSK did not move in case ',icase
         STOP 2
      ENDIF
      IF ( MAXVAL(ABS(TSLBb(its:ite,1,jts:jte)-TSLB0(its:ite,1,jts:jte))) .LE. 0.0 ) THEN
         WRITE(*,'(A,I2)') 'ORACLE ABORT: TSLB layer 1 did not move in case ',icase
         STOP 2
      ENDIF
      IF ( MAXVAL(ABS(HFXb(its:ite,jts:jte))) .LE. 0.0 ) THEN
         WRITE(*,'(A,I2)') 'ORACLE ABORT: HFX is identically zero in case ',icase
         STOP 2
      ENDIF

   ENDDO

   WRITE(*,'(A)') 'ENVELOPE (all 8 cases, vs the pre-port scheme)'
   DO ifld = 1, nfld
      WRITE(*,'(A,A8,A,I7,A,I9,A,ES11.4,A,ES11.4)') 'FIELD ',fname(ifld), &
           ' differing=',gcnt(ifld),' max_ulp=',gulp(ifld), &
           ' max_rel=',grel(ifld),' max_abs=',gabs(ifld)
   ENDDO
   WRITE(*,'(A,I8)') 'TOTAL_DIFFERING ',nfail_total

   IF (nfail_total .EQ. 0) THEN
      WRITE(*,'(A)') 'SLAB_ORACLE: EXACT  (every output bit-identical to the pre-port scheme)'
   ELSE
      WRITE(*,'(A,I8)') 'SLAB_ORACLE: DIFFERS  values=',nfail_total
   ENDIF

CONTAINS

   ! Deterministic LCG in [0,1)
   REAL FUNCTION rnd(s)
      INTEGER, INTENT(INOUT) :: s
      s = MOD(1103515245*s + 12345, 2147483647)
      IF (s .LT. 0) s = s + 2147483647
      rnd = REAL(s)/2147483647.0
   END FUNCTION rnd

   SUBROUTINE fill_state(s0)
      INTEGER, INTENT(IN) :: s0
      INTEGER :: s
      s = s0

      ! Halo cells get a poison value: nothing the scheme reads may come from outside
      ! the tile, and nothing it writes may land outside it.
      T3D=-9.99e9; QV3D=-9.99e9; P3D=-9.99e9
      PSFC=-9.99e9; XLAND=-9.99e9; TMN=-9.99e9; GSW=-9.99e9; GLW=-9.99e9
      THC=-9.99e9; SNOWC=-9.99e9; EMISS=-9.99e9; MAVAIL=-9.99e9
      FLHC0=-9.99e9; FLQC0=-9.99e9; HFX0=-9.99e9; QFX0=-9.99e9; LH0=-9.99e9
      TSK0=-9.99e9; QSFC0=-9.99e9; CHKLOWQ0=-9.99e9; CAPG0=-9.99e9; TSLB0=-9.99e9

      DO j = jts, jte
      DO i = its, ite
         ! land mask: row jts is all water (forces the pre-port whole-row early exit),
         ! row jts+1 is all land, the rest are mixed.
         IF      (j .EQ. jts)   THEN ; XLAND(i,j) = 2.0
         ELSE IF (j .EQ. jts+1) THEN ; XLAND(i,j) = 1.0
         ELSE IF (MOD(i+j,3) .EQ. 0) THEN ; XLAND(i,j) = 2.0
         ELSE                            ; XLAND(i,j) = 1.0
         ENDIF

         PSFC(i,j)   = 95000.0 + 8000.0*rnd(s)
         TSK0(i,j)   = 262.0 + 30.0*rnd(s)              ! spans 273.16 both ways
         TMN(i,j)    = TSK0(i,j) - 0.5 - 2.0*rnd(s)
         THC(i,j)    = 0.03 + 0.05*rnd(s)
         EMISS(i,j)  = 0.85 + 0.13*rnd(s)
         MAVAIL(i,j) = 0.2  + 0.7*rnd(s)
         GSW(i,j)    = 400.0*rnd(s)
         GLW(i,j)    = 250.0 + 120.0*rnd(s)
         ! snow on a third of the points
         IF (MOD(i,3) .EQ. 0) THEN ; SNOWC(i,j) = 1.0 ; ELSE ; SNOWC(i,j) = 0.0 ; ENDIF

         FLHC0(i,j)  = 5.0 + 40.0*rnd(s)
         ! every fifth column has FLQC == 0 exactly, to reach the QSFC else branch
         IF (MOD(i,5) .EQ. 0) THEN ; FLQC0(i,j) = 0.0
         ELSE                      ; FLQC0(i,j) = 1.0e-3 + 0.03*rnd(s)
         ENDIF
         HFX0(i,j)     = 20.0*rnd(s)
         QFX0(i,j)     = 1.0e-5*rnd(s)
         LH0(i,j)      = 10.0*rnd(s)
         QSFC0(i,j)    = 1.0e-3*rnd(s)
         CHKLOWQ0(i,j) = rnd(s)
         CAPG0(i,j)    = 1.0e6*rnd(s)

         DO l = 1, nsl
            ! monotone between TSK and TMN, plus a perturbation
            TSLB0(i,l,j) = ( TSK0(i,j)*(ZS(nsl)-ZS(l)) + TMN(i,j)*(ZS(l)-ZS(1)) ) &
                           / ( ZS(nsl)-ZS(1) ) + 0.5*(rnd(s)-0.5)
         ENDDO

         DO l = kts, kte
            T3D(i,l,j)  = 285.0 + 15.0*rnd(s)
            QV3D(i,l,j) = 1.0e-3 + 1.4e-2*rnd(s)
            P3D(i,l,j)  = 94000.0 - 1000.0*(l-1) + 500.0*rnd(s)
         ENDDO
      ENDDO
      ENDDO
   END SUBROUTINE fill_state

   SUBROUTINE cmp2d(k,a,b,n)
      INTEGER, INTENT(IN) :: k
      REAL, DIMENSION(ims:ime,jms:jme), INTENT(IN) :: a,b
      INTEGER, INTENT(INOUT) :: n
      INTEGER :: ii,jj, nloc, ulp, maxulp
      REAL    :: mabs, mrel, d
      nloc = 0; maxulp = 0; mabs = 0.0; mrel = 0.0
      DO jj = jms, jme
      DO ii = ims, ime
         IF (a(ii,jj) .NE. b(ii,jj)) THEN
            nloc = nloc + 1
            d = ABS(a(ii,jj)-b(ii,jj))
            IF (d .GT. mabs) mabs = d
            IF (a(ii,jj) .NE. 0.0) THEN
               IF (d/ABS(a(ii,jj)) .GT. mrel) mrel = d/ABS(a(ii,jj))
            ENDIF
            ulp = ulpdiff(a(ii,jj),b(ii,jj))
            IF (ulp .GT. maxulp) maxulp = ulp
         ENDIF
      ENDDO
      ENDDO
      CALL accum(k,nloc,maxulp,mrel,mabs)
      n = n + nloc
   END SUBROUTINE cmp2d

   SUBROUTINE cmp3d(k,a,b,n)
      INTEGER, INTENT(IN) :: k
      REAL, DIMENSION(ims:ime,1:nsl,jms:jme), INTENT(IN) :: a,b
      INTEGER, INTENT(INOUT) :: n
      INTEGER :: ii,jj,ll, nloc, ulp, maxulp
      REAL    :: mabs, mrel, d
      nloc = 0; maxulp = 0; mabs = 0.0; mrel = 0.0
      DO jj = jms, jme
      DO ll = 1, nsl
      DO ii = ims, ime
         IF (a(ii,ll,jj) .NE. b(ii,ll,jj)) THEN
            nloc = nloc + 1
            d = ABS(a(ii,ll,jj)-b(ii,ll,jj))
            IF (d .GT. mabs) mabs = d
            IF (a(ii,ll,jj) .NE. 0.0) THEN
               IF (d/ABS(a(ii,ll,jj)) .GT. mrel) mrel = d/ABS(a(ii,ll,jj))
            ENDIF
            ulp = ulpdiff(a(ii,ll,jj),b(ii,ll,jj))
            IF (ulp .GT. maxulp) maxulp = ulp
         ENDIF
      ENDDO
      ENDDO
      ENDDO
      CALL accum(k,nloc,maxulp,mrel,mabs)
      n = n + nloc
   END SUBROUTINE cmp3d

   SUBROUTINE accum(k,nloc,maxulp,mrel,mabs)
      INTEGER, INTENT(IN) :: k, nloc, maxulp
      REAL,    INTENT(IN) :: mrel, mabs
      IF (nloc .GT. 0) WRITE(*,'(4X,A,A,I6,A,ES11.4,A,ES11.4,A,I8)') fname(k), &
           ' differs values=',nloc,' max_abs=',mabs,' max_rel=',mrel,' max_ulp=',maxulp
      gcnt(k) = gcnt(k) + nloc
      IF (maxulp .GT. gulp(k)) gulp(k) = maxulp
      IF (mrel   .GT. grel(k)) grel(k) = mrel
      IF (mabs   .GT. gabs(k)) gabs(k) = mabs
   END SUBROUTINE accum

   INTEGER FUNCTION ulpdiff(x,y)
      REAL, INTENT(IN) :: x,y
      INTEGER :: ix,iy
      ix = TRANSFER(x,ix); iy = TRANSFER(y,iy)
      IF (ix .LT. 0) ix = -2147483647 - 1 - ix
      IF (iy .LT. 0) iy = -2147483647 - 1 - iy
      ulpdiff = ABS(ix-iy)
   END FUNCTION ulpdiff

END PROGRAM slab_oracle

SUBROUTINE wrf_error_fatal(msg)
   CHARACTER(LEN=*), INTENT(IN) :: msg
   WRITE(*,'(A)') 'wrf_error_fatal: '//TRIM(msg)
   STOP 3
END SUBROUTINE wrf_error_fatal
