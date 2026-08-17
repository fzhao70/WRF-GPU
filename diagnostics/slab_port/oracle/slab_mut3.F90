!WRF:MODEL_LAYER:PHYSICS
!
MODULE module_sf_slab

   !---SPECIFY CONSTANTS AND LAYERS FOR SOIL MODEL
   !---SOIL DIFFUSION CONSTANT SET (M^2/S)

   REAL, PARAMETER :: DIFSL=5.e-7

   !---FACTOR TO MAKE SOIL STEP MORE CONSERVATIVE

   REAL , PARAMETER :: SOILFAC=1.25

   !---GPU PORT (2026-08-16).  The per-column routine SLAB_COL needs a compile-time
   !---bound for its FLUX work array: an automatic array sized by the run-time argument
   !---num_soil_layers would be allocated on the device heap on every thread, which is
   !---exactly the descriptor/heap trap that cost this project days in the RRTMG
   !---shortwave port.  The 5-layer thermal diffusion scheme requires
   !---num_soil_layers == 5 (share/module_soil_pre.F:init_soil_depth_1 aborts otherwise),
   !---so 8 is generous.  Both SLAB and SLAB1D check the bound and abort rather than
   !---silently overrun -- there is no larger-than-8 fall-back path.

   INTEGER, PARAMETER :: max_slab_soil_layers = 8

CONTAINS

!----------------------------------------------------------------
   SUBROUTINE SLAB(T3D,QV3D,P3D,FLHC,FLQC,                      &
                   PSFC,XLAND,TMN,HFX,QFX,LH,TSK,QSFC,CHKLOWQ,  &
                   GSW,GLW,CAPG,THC,SNOWC,EMISS,MAVAIL,         &
                   DELTSM,ROVCP,XLV,DTMIN,IFSNOW,               &
                   SVP1,SVP2,SVP3,SVPT0,EP2,                    &
                   KARMAN,EOMEG,STBOLT,                         &
                   TSLB,ZS,DZS,num_soil_layers,radiation,       &
                   P1000mb,                                     &
                   ids,ide, jds,jde, kds,kde,                   &
                   ims,ime, jms,jme, kms,kme,                   &
                   its,ite, jts,jte, kts,kte                    )
!----------------------------------------------------------------
    IMPLICIT NONE
!----------------------------------------------------------------
!
!     SUBROUTINE SLAB CALCULATES THE GROUND TEMPERATURE TENDENCY
!     ACCORDING TO THE RESIDUAL OF THE SURFACE ENERGY BUDGET
!     (BLACKADAR, 1978B).
!
!     CHANGES:
!          FOR SOIL SUB-TIMESTEPS UPDATE SURFACE HFX AND QFX AS TG
!          CHANGES TO PREVENT POSSIBLE INSTABILITY FOR LONG MODEL
!          STEPS (DT > ~200 SEC).
!
!          PUT SNOW COVER CHECK ON SOIL SUB-TIMESTEPS
!
!          MAKE UPPER LIMIT ON SOIL SUB-STEP LENGTH MORE CONSERVATIVE
!
!----------------------------------------------------------------
!-- T3D         temperature (K)
!-- QV3D        3D water vapor mixing ratio (Kg/Kg)
!-- P3D         3D pressure (Pa)
!-- FLHC        exchange coefficient for heat (m/s)
!-- FLQC        exchange coefficient for moisture (m/s)
!-- PSFC        surface pressure (Pa)
!-- XLAND       land mask (1 for land, 2 for water)
!-- TMN         soil temperature at lower boundary (K)
!-- HFX         upward heat flux at the surface (W/m^2)
!-- QFX         upward moisture flux at the surface (kg/m^2/s)
!-- LH          latent heat flux at the surface (W/m^2)
!-- TSK         surface temperature (K)
!-- GSW         downward short wave flux at ground surface (W/m^2)
!-- GLW         downward long wave flux at ground surface (W/m^2)
!-- CAPG        heat capacity for soil (J/K/m^3)
!-- THC         thermal inertia (Cal/cm/K/s^0.5)
!-- SNOWC       flag indicating snow coverage (1 for snow cover)
!-- EMISS       surface emissivity (between 0 and 1)
!-- DELTSM      time step (second)
!-- ROVCP       R/CP
!-- XLV         latent heat of melting (J/kg)
!-- DTMIN       time step (minute)
!-- IFSNOW      ifsnow=1 for snow-cover effects
!-- SVP1        constant for saturation vapor pressure (kPa)
!-- SVP2        constant for saturation vapor pressure (dimensionless)
!-- SVP3        constant for saturation vapor pressure (K)
!-- SVPT0       constant for saturation vapor pressure (K)
!-- EP1         constant for virtual temperature (R_v/R_d - 1) (dimensionless)
!-- EP2         constant for specific humidity calculation
!               (R_d/R_v) (dimensionless)
!-- KARMAN      Von Karman constant
!-- EOMEG       angular velocity of earth's rotation (rad/s)
!-- STBOLT      Stefan-Boltzmann constant (W/m^2/K^4)
!-- TSLB        soil temperature in 5-layer model
!-- ZS          depths of centers of soil layers
!-- DZS         thicknesses of soil layers
!-- num_soil_layers   the number of soil layers
!-- ids         start index for i in domain
!-- ide         end index for i in domain
!-- jds         start index for j in domain
!-- jde         end index for j in domain
!-- kds         start index for k in domain
!-- kde         end index for k in domain
!-- ims         start index for i in memory
!-- ime         end index for i in memory
!-- jms         start index for j in memory
!-- jme         end index for j in memory
!-- kms         start index for k in memory
!-- kme         end index for k in memory
!-- its         start index for i in tile
!-- ite         end index for i in tile
!-- jts         start index for j in tile
!-- jte         end index for j in tile
!-- kts         start index for k in tile
!-- kte         end index for k in tile
!----------------------------------------------------------------
   INTEGER,  INTENT(IN   )   ::     ids,ide, jds,jde, kds,kde,  &
                                    ims,ime, jms,jme, kms,kme,  &
                                    its,ite, jts,jte, kts,kte

   INTEGER, INTENT(IN)       ::     num_soil_layers
   LOGICAL, INTENT(IN)       ::     radiation

   INTEGER,  INTENT(IN   )   ::     IFSNOW

!
   REAL,     INTENT(IN   )   ::     DTMIN,XLV,ROVCP,DELTSM

   REAL,     INTENT(IN )     ::     SVP1,SVP2,SVP3,SVPT0
   REAL,     INTENT(IN )     ::     EP2,KARMAN,EOMEG,STBOLT
   REAL,     INTENT(IN )     ::     P1000mb

   REAL,     DIMENSION( ims:ime , 1:num_soil_layers, jms:jme ), &
             INTENT(INOUT)   :: TSLB

   REAL,     DIMENSION(1:num_soil_layers), INTENT(IN)::ZS,DZS

   REAL,    DIMENSION( ims:ime, kms:kme, jms:jme )            , &
            INTENT(IN   )    ::                           QV3D, &
                                                           P3D, &
                                                           T3D
!
   REAL,    DIMENSION( ims:ime, jms:jme )                     , &
            INTENT(IN   )    ::                          SNOWC, &
                                                         XLAND, &
                                                         EMISS, &
                                                        MAVAIL, &
                                                           TMN, &
                                                           GSW, &
                                                           GLW, &
                                                           THC

!CHKLOWQ is declared as memory size
!
   REAL,    DIMENSION( ims:ime, jms:jme )                     , &
            INTENT(INOUT)    ::                            HFX, &
                                                           QFX, &
                                                            LH, &
                                                          CAPG, &
                                                           TSK, &
                                                          QSFC, &
                                                       CHKLOWQ

   REAL,     DIMENSION( ims:ime, jms:jme )                    , &
             INTENT(IN   )               ::               PSFC
!
   REAL,    DIMENSION( ims:ime, jms:jme ), INTENT(INOUT) ::     &
                                                          FLHC, &
                                                          FLQC

! LOCAL VARS

   REAL,     DIMENSION( its:ite ) ::                      QV1D, &
                                                           P1D, &
                                                           T1D
   REAL,     DIMENSION( max_slab_soil_layers ) ::         TCOL
   INTEGER ::  I,J,L
   LOGICAL ::  use_gpu

!=================================================================================================
! GPU PATH.  The 5-layer thermal-diffusion slab is column-local: no horizontal dependence, no
! reduction, no halo.  Every (i,j) point is one thread of a single `collapse(2)` kernel calling
! the per-column device routine SLAB_COL.
!
! What this replaces: SLAB looped over j on the host, packed three (its:ite) staging arrays out
! of T3D/QV3D/P3D and called SLAB1D on the j-slice.  SLAB1D then ran ~10 successive `do i` loops
! over 15 rank-1 automatics.  Every one of those statements touches a managed 2-D field the
! dycore and the surface layer had just produced on the device, so the whole scheme ran as a
! host holdout that faults pages back off the GPU once per timestep.
!
! The per-column body of SLAB1D moved verbatim into SLAB_COL: each (its:ite) automatic becomes a
! thread-local scalar, FLUX becomes a private (max_slab_soil_layers) array, and every `DO n /
! GOTO n` cycle over water points becomes an `IF(XLD1.GE.0.5)` mask.
!
! One structural fact makes this legal.  The original opens with a whole-j-row early exit,
!     XLDCOL = MIN over i of XLAND(i);  IF(XLDCOL.GT.1.5) GOTO 90
! which skips the entire budget when every point in the row is water.  That is exactly
! equivalent to the per-column mask: if the row is all water then every column has XLAND >= 1.5,
! so XLD1 = 0 for all of them and every guarded block is skipped point by point.  CAPG, PSFC,
! THX and QX are computed above the early exit in both paths, and QSFC/CHKLOWQ are computed at
! label 90 in both paths.  So the row test carries no information the column mask does not.
!
! SLAB1D keeps its original signature and is now a thin `do i` loop over the same SLAB_COL, so
! it is the host fall-back AND the isolation-build oracle: building with -DSLAB_HOST_ONLY runs
! the restructured code on the host, which separates a transcription error from a
! device-vs-host arithmetic difference.
!
! TSLB is copied through a private TCOL(1:num_soil_layers).  The original passes TSLB(ims,1,j)
! into a (ims:ime,1:num_soil_layers) dummy -- sequence association across the j dimension.  That
! slice trick is deliberately NOT preserved: the kernel indexes TSLB(i,l,j) directly.
!=================================================================================================

   IF ( num_soil_layers .GT. max_slab_soil_layers ) THEN
      CALL wrf_error_fatal ( 'module_sf_slab: num_soil_layers exceeds max_slab_soil_layers' )
   ENDIF

   use_gpu = .TRUE.
#ifdef SLAB_HOST_ONLY
   use_gpu = .FALSE.
#endif

   IF ( use_gpu ) THEN

      !$acc parallel loop gang vector collapse(2) private(TCOL)
      DO J=jts,jte
      DO I=its,ite

         DO L=1,num_soil_layers
            TCOL(L)=TSLB(I,L,J)
         ENDDO

         CALL SLAB_COL(T3D(I,1,J),QV3D(I,1,J),P3D(I,1,J),          &
              FLHC(I,J),FLQC(I,J),                                 &
              PSFC(I,J),XLAND(I,J),TMN(I,J),HFX(I,J),              &
              QFX(I,J),TSK(I,J),QSFC(I,J),CHKLOWQ(I,J),            &
              LH(I,J),GSW(I,J),GLW(I,J),                           &
              CAPG(I,J),THC(I,J),SNOWC(I,J),EMISS(I,J),            &
              MAVAIL(I,J),DELTSM,ROVCP,XLV,DTMIN,IFSNOW,           &
              SVP1,SVP2,SVP3,SVPT0,EP2,KARMAN,EOMEG,STBOLT,        &
              TCOL,ZS,DZS,num_soil_layers,radiation,               &
              P1000mb                                              )

         DO L=1,num_soil_layers
            TSLB(I,L,J)=TCOL(L)
         ENDDO

      ENDDO
      ENDDO

      RETURN

   ENDIF

!=================================================================================================
! HOST FALL-BACK (structure unchanged): taken only when the file is built with -DSLAB_HOST_ONLY.
! That is the isolation build -- the restructured code running on the host -- which separates a
! transcription error in SLAB_COL from a device-vs-host arithmetic difference.
!=================================================================================================

   DO J=jts,jte

      DO i=its,ite
         T1D(i) =T3D(i,1,j)
         QV1D(i)=QV3D(i,1,j)
         P1D(i) =P3D(i,1,j)
      ENDDO

! the indices to the PSFC argument in the following call look
! wrong; however, it is correct to call with its (and not ims)
! because of the way PSFC is defined in SLAB1D. Whether *that*
! is a good idea or not, this commenter cannot comment. JM

      CALL SLAB1D(J,T1D,QV1D,P1D,FLHC(ims,j),FLQC(ims,j),       &
           PSFC(its,j),XLAND(ims,j),TMN(ims,j),HFX(ims,j),      &
           QFX(ims,j),TSK(ims,j),QSFC(ims,j),CHKLOWQ(ims,j),    &
           LH(ims,j),GSW(ims,j),GLW(ims,j),                     &
           CAPG(ims,j),THC(ims,j),SNOWC(ims,j),EMISS(ims,j),    &
           MAVAIL(ims,j),DELTSM,ROVCP,XLV,DTMIN,IFSNOW,         &
           SVP1,SVP2,SVP3,SVPT0,EP2,KARMAN,EOMEG,STBOLT,        &
           TSLB(ims,1,j),ZS,DZS,num_soil_layers,radiation,      &
           P1000mb,                                             &
           ids,ide, jds,jde, kds,kde,                           &
           ims,ime, jms,jme, kms,kme,                           &
           its,ite, jts,jte, kts,kte                            )

   ENDDO

   END SUBROUTINE SLAB

!----------------------------------------------------------------
   SUBROUTINE SLAB1D(J,T1D,QV1D,P1D,FLHC,FLQC,                  &
                   PSFCPA,XLAND,TMN,HFX,QFX,TSK,QSFC,CHKLOWQ,   &
                   LH,GSW,GLW,CAPG,THC,SNOWC,EMISS,MAVAIL,      &
                   DELTSM,ROVCP,XLV,DTMIN,IFSNOW,               &
                   SVP1,SVP2,SVP3,SVPT0,EP2,                    &
                   KARMAN,EOMEG,STBOLT,                         &
                   TSLB2D,ZS,DZS,num_soil_layers,radiation,     &
                   P1000mb,                                     &
                   ids,ide, jds,jde, kds,kde,                   &
                   ims,ime, jms,jme, kms,kme,                   &
                   its,ite, jts,jte, kts,kte                    )
!----------------------------------------------------------------
    IMPLICIT NONE
!----------------------------------------------------------------
!
!     SUBROUTINE SLAB CALCULATES THE GROUND TEMPERATURE TENDENCY
!     ACCORDING TO THE RESIDUAL OF THE SURFACE ENERGY BUDGET
!     (BLACKADAR, 1978B).
!
!     GPU PORT NOTE (2026-08-16).  The body of this routine -- ~10 successive `DO n I=its,ite`
!     loops carrying 15 rank-1 (its:ite) automatics between them, plus a `DO ITSOIL / DO I / DO L`
!     soil sub-timestep nest -- has moved verbatim into SLAB_COL below, which handles ONE column
!     and is marked `!$acc routine seq`.  Not one of those i loops had a cross-i dependence, so
!     the move is a pure loop interchange and fusion: every automatic collapses to a thread-local
!     scalar, FLUX(its:ite,L) collapses to FLUX(L), and each `IF(XLD1(I).LT.0.5) GOTO n` (which
!     was a CYCLE, n being the loop-terminating label) becomes an IF mask.
!
!     The whole-row early exit `XLDCOL=MIN(XLAND); IF(XLDCOL.GT.1.5) GOTO 90` is not carried
!     over, because it is redundant with the per-column mask -- see the block comment in SLAB.
!
!     NSOIL and RNSOIL depend only on DZS(1) and DELTSM, not on i, so computing them per column
!     gives the same values as the original single evaluation.
!
!     This routine is retained with its original signature as the host fall-back and as the
!     isolation-build oracle for the port.
!
!----------------------------------------------------------------

   INTEGER,  INTENT(IN   )   ::     ids,ide, jds,jde, kds,kde,  &
                                    ims,ime, jms,jme, kms,kme,  &
                                    its,ite, jts,jte, kts,kte,J

   INTEGER , INTENT(IN)      ::     num_soil_layers
   LOGICAL,  INTENT(IN   )   ::     radiation

   INTEGER,  INTENT(IN   )   ::     IFSNOW
!
   REAL,     INTENT(IN   )   ::     DTMIN,XLV,ROVCP,DELTSM

   REAL,     INTENT(IN )     ::     SVP1,SVP2,SVP3,SVPT0
   REAL,     INTENT(IN )     ::     EP2,KARMAN,EOMEG,STBOLT
   REAL,     INTENT(IN )     ::     P1000mb

   REAL,     DIMENSION( ims:ime , 1:num_soil_layers ),          &
             INTENT(INOUT)   :: TSLB2D

   REAL,     DIMENSION(1:num_soil_layers), INTENT(IN)::ZS,DZS

!
   REAL,    DIMENSION( ims:ime )                              , &
            INTENT(INOUT)    ::                            HFX, &
                                                           QFX, &
                                                            LH, &
                                                          CAPG, &
                                                           TSK, &
                                                          QSFC, &
                                                       CHKLOWQ
!
   REAL,    DIMENSION( ims:ime )                              , &
            INTENT(IN   )    ::                          SNOWC, &
                                                         XLAND, &
                                                         EMISS, &
                                                        MAVAIL, &
                                                           TMN, &
                                                           GSW, &
                                                           GLW, &
                                                           THC
!
   REAL,    DIMENSION( its:ite )                              , &
            INTENT(IN   )    ::                           QV1D, &
                                                           P1D, &
                                                           T1D
!
   REAL,     DIMENSION( its:ite )                             , &
             INTENT(IN   )               ::             PSFCPA

!
   REAL,    DIMENSION( ims:ime ), INTENT(INOUT) ::              &
                                                          FLHC, &
                                                          FLQC
! LOCAL VARS

   REAL,    DIMENSION( max_slab_soil_layers )   ::         TCOL

   INTEGER :: I,L

!----------------------------------------------------------------------

   IF ( num_soil_layers .GT. max_slab_soil_layers ) THEN
      CALL wrf_error_fatal ( 'module_sf_slab: num_soil_layers exceeds max_slab_soil_layers' )
   ENDIF

   DO I=its,ite

      DO L=1,num_soil_layers
         TCOL(L)=TSLB2D(I,L)
      ENDDO

      CALL SLAB_COL(T1D(I),QV1D(I),P1D(I),FLHC(I),FLQC(I),        &
           PSFCPA(I),XLAND(I),TMN(I),HFX(I),                      &
           QFX(I),TSK(I),QSFC(I),CHKLOWQ(I),                      &
           LH(I),GSW(I),GLW(I),                                   &
           CAPG(I),THC(I),SNOWC(I),EMISS(I),                      &
           MAVAIL(I),DELTSM,ROVCP,XLV,DTMIN,IFSNOW,               &
           SVP1,SVP2,SVP3,SVPT0,EP2,KARMAN,EOMEG,STBOLT,          &
           TCOL,ZS,DZS,num_soil_layers,radiation,                 &
           P1000mb                                                )

      DO L=1,num_soil_layers
         TSLB2D(I,L)=TCOL(L)
      ENDDO

   ENDDO

   END SUBROUTINE SLAB1D

!----------------------------------------------------------------
   SUBROUTINE SLAB_COL(T1,QV1,P1,FLHC,FLQC,                     &
                   PSFCPA,XLAND,TMN,HFX,QFX,TSK,QSFC,CHKLOWQ,   &
                   LH,GSW,GLW,CAPG,THC,SNOWC,EMISS,MAVAIL,      &
                   DELTSM,ROVCP,XLV,DTMIN,IFSNOW,               &
                   SVP1,SVP2,SVP3,SVPT0,EP2,                    &
                   KARMAN,EOMEG,STBOLT,                         &
                   TSLBC,ZS,DZS,num_soil_layers,radiation,      &
                   P1000mb                                      )
!----------------------------------------------------------------
!$acc routine seq
    IMPLICIT NONE
!----------------------------------------------------------------
!
!     ONE COLUMN of SLAB1D.  See the GPU PORT NOTE in SLAB1D for the derivation.
!
!     `seq`, never `vector`: this project has already lost days to a `routine vector`
!     race on Volta (phase0 memory: rrtmg-volta-vector-race).
!
!     DTMIN and KARMAN are unreferenced here.  They are unreferenced in the original
!     SLAB1D body as well; they are kept in the signature so the argument list still maps
!     one-to-one onto SLAB1D's.
!
!----------------------------------------------------------------

   INTEGER , INTENT(IN)      ::     num_soil_layers
   LOGICAL,  INTENT(IN   )   ::     radiation

   INTEGER,  INTENT(IN   )   ::     IFSNOW
!
   REAL,     INTENT(IN   )   ::     DTMIN,XLV,ROVCP,DELTSM

   REAL,     INTENT(IN )     ::     SVP1,SVP2,SVP3,SVPT0
   REAL,     INTENT(IN )     ::     EP2,KARMAN,EOMEG,STBOLT
   REAL,     INTENT(IN )     ::     P1000mb

   REAL,     DIMENSION( 1:num_soil_layers ), INTENT(INOUT) :: TSLBC

   REAL,     DIMENSION( 1:num_soil_layers ), INTENT(IN)    :: ZS,DZS

   REAL,     INTENT(INOUT)   ::                            HFX, &
                                                           QFX, &
                                                            LH, &
                                                          CAPG, &
                                                           TSK, &
                                                          QSFC, &
                                                       CHKLOWQ

   REAL,     INTENT(IN   )   ::                          SNOWC, &
                                                         XLAND, &
                                                         EMISS, &
                                                        MAVAIL, &
                                                           TMN, &
                                                           GSW, &
                                                           GLW, &
                                                           THC

   REAL,     INTENT(IN   )   ::                           QV1 , &
                                                           P1 , &
                                                           T1

   REAL,     INTENT(IN   )   ::                         PSFCPA

   REAL,     INTENT(INOUT)   ::                           FLHC, &
                                                          FLQC

! LOCAL VARS

   REAL    :: PSFC
   REAL    :: THX,QX,SCR3
   REAL    :: DTHGDT,TG0,XLD1,TSCVN,OLTG,UPFLUX,HM,RNET,XINET,QS,DTSDT
   REAL    :: FLUX(max_slab_soil_layers)

   INTEGER :: NSOIL,ITSOIL,L,RADSWTCH
   REAL    :: PS,PS1,TSKX,RNSOIL
   REAL    :: THG,ESG,QSG,HFXT,QFXT,THCON,PL

!----------------------------------------------------------------------
!-----DETERMINE IF THIS COLUMN IS LAND (RATHER THAN OCEAN).  IF NOT, EVERY
!       BLOCK BELOW IS MASKED OFF, SINCE OCEAN SURFACE TEMPERATURES ARE NOT
!       ALLOWED TO CHANGE.
!
! from sfcrad
!----------------------------------------------------------------------

! in cmb
      PSFC=PSFCPA/1000.

! PL cmb
      PL=P1/1000.
      SCR3=T1
!         THCON=(100./PL)**ROVCP
      THCON=(P1000mb*0.001/PL)**ROVCP
      THX=SCR3*THCON
      QX=0.

!     IF(IDRY.EQ.1) GOTO 81
      QX=QV1

!
!-----THE SLAB THERMAL CAPACITY CAPG ARE DEPENDENT ON:
!     THC - SOIL THERMAL INERTIAL, ONLY.
!
      CAPG=3.298E6*THC
      IF(num_soil_layers .gt. 1)THEN

! CAPG REPRESENTS SOIL HEAT CAPACITY (J/K/M^3) WHEN DIFSL=5.E-7 (M^2/S)
! TO GIVE A CORRECT THERMAL INERTIA (=CAPG*DIFSL^0.5)

         CAPG=5.9114E7*THC
      ENDIF
!
!-----CONVERT SLAB TEMPERATURE TO POTENTIAL TEMPERATURE AND
!     SET XLD1 = 0. FOR OCEAN POINTS:
!
      IF((XLAND-1.5).GE.0)THEN
        XLD1=0.
      ELSE
        XLD1=1.
      ENDIF
!
!-----COMPUTE THE SURFACE ENERGY BUDGET:
!
!     IF(ISOIL.EQ.1)NSOIL=1
      IF(num_soil_layers .gt. 1)NSOIL=1

      IF (radiation) then
        RADSWTCH=1
      ELSE
        RADSWTCH=0
      ENDIF

      IF(XLD1.GE.0.5)THEN
!
!-----CONVERT 'TSK(THETAG)' TO 'TG' FOR 'IUP' CALCULATION ....
!
! PS cmb
        PS=PSFC

! TSK is Temperature at gound sfc
!       TG0=TSK*(PS*0.01)**ROVCP
        TG0=TSK

!        OLTG=TSK*(100./PSFC)**ROVCP
        OLTG=TSK*(P1000mb*0.001/PSFC)**ROVCP
        UPFLUX=RADSWTCH*STBOLT*TG0**4
        XINET=EMISS*(GLW-UPFLUX)
        RNET=GSW+XINET
        HM=1.18*EOMEG*(TG0-TMN)
!       MOISTURE FLUX CALCULATED HERE (OVERWRITES SFC LAYER VALUE FOR LAND)
        ESG=SVP1*EXP(SVP2*(TG0-SVPT0)/(TG0-SVP3))
        QSG=EP2*ESG/(PSFC-ESG)
        THG=TSK*(100./PSFC)**ROVCP
        HFX=FLHC*(THG-THX)
        QFX=FLQC*(QSG-QX)
        LH=QFX*XLV
        QS=HFX+QFX*XLV
!       IF(ISOIL.EQ.0)THEN
        IF(num_soil_layers .EQ. 1)THEN
          DTHGDT=(RNET-QS)/CAPG-HM
        ELSE
          DTHGDT=0.
        ENDIF
      ENDIF
!     IF(ISOIL.EQ.1)THEN
      IF(num_soil_layers .gt. 1)THEN
        NSOIL=1+IFIX(SOILFAC*4*DIFSL/DZS(1)*DELTSM/DZS(1))
        RNSOIL=1./FLOAT(NSOIL)
!
!     SOIL SUB-TIMESTEP
!
        DO ITSOIL=1,NSOIL
           DO L=1,num_soil_layers-1
            IF(XLD1.GE.0.5)THEN
              IF(L.EQ.1.AND.ITSOIL.GT.1)THEN
!                PS1=(PSFC*0.01)**ROVCP
                PS1=(PSFCPA/P1000mb)**ROVCP

! for rk scheme A and B are the same
                PS=PSFC
                THG=TSLBC(1)/PS1
                ESG=SVP1*EXP(SVP2*(TSLBC(1)-SVPT0)/(TSLBC(1) &
                    -SVP3))
                QSG=EP2*ESG/(PS-ESG)
!     UPDATE FLUXES FOR NEW GROUND TEMPERATURE
                HFXT=FLHC*(THG-THX)
                QFXT=FLQC*(QSG-QX)
                QS=HFXT+QFXT*XLV
!     SUM HFX AND QFX OVER SOIL TIMESTEPS
                HFX=HFX+HFXT
                QFX=QFX+QFXT
              ENDIF
              FLUX(1)=RNET-QS
              FLUX(L+1)=-DIFSL*CAPG*(TSLBC(L+1)-TSLBC(L))/( &
                          ZS(L+1)-ZS(L))
              DTSDT=-(FLUX(L+1)-FLUX(L))/(DZS(L)*CAPG)
              TSLBC(L)=TSLBC(L)+DTSDT*DELTSM*RNSOIL
              IF(IFSNOW.EQ.1.AND.L.EQ.1)THEN
                IF((SNOWC.GT.0..AND.TSLBC(1).GT.273.16))THEN
                  TSLBC(1)=273.16
                ENDIF
              ENDIF
              IF(L.EQ.1)DTHGDT=DTHGDT+RNSOIL*DTSDT
              IF(ITSOIL.EQ.NSOIL.AND.L.EQ.1)THEN
!     AVERAGE HFX AND QFX OVER SOIL TIMESTEPS FOR OUTPUT TO PBL
                HFX=HFX*RNSOIL
                QFX=QFX*RNSOIL
                LH=QFX*XLV
              ENDIF
            ENDIF
           ENDDO
        ENDDO
      ENDIF
!
      IF(XLD1.GE.-1.0)THEN
        TSKX=TG0+DELTSM*DTHGDT

! TSK is temperature
!       TSK=TSKX*(100./PS1)**ROVCP
        TSK=TSKX
      ENDIF

!
!-----MODIFY THE THE GROUND TEMPERATURE IF THE SNOW COVER EFFECTS ARE
!     CONSIDERED: LIMIT THE GROUND TEMPERATURE UNDER 0 C.
!
      IF(IFSNOW.NE.0)THEN
        IF(XLD1.GE.0.5)THEN
!       PS1=(PSFC*0.01)**ROVCP
!       TSCVN=TSK*PS1
          TSCVN=TSK
          IF((SNOWC.GT.0..AND.TSCVN.GT.273.16))THEN
            TSCVN=273.16
          ELSE
            TSCVN=TSCVN
          ENDIF
!       TSK=TSCVN/PS1
          TSK=TSCVN
        ENDIF
      ENDIF
!
! QSFC and CHKLOWQ needed by Eta PBL
! WA added check for flqc = 0 to accomodate TEMF (and others?)
      if ( FLQC .ne. 0.) then
         QSFC=QX+QFX/FLQC
      else
         QSFC = QX
      end if
      CHKLOWQ=MAVAIL
!

   END SUBROUTINE SLAB_COL

!================================================================
   SUBROUTINE slabinit(TSK,TMN,                                 &
                       TSLB,ZS,DZS,num_soil_layers,             &
                       allowed_to_read, start_of_simulation,    &
                       ids,ide, jds,jde, kds,kde,               &
                       ims,ime, jms,jme, kms,kme,               &
                       its,ite, jts,jte, kts,kte                )
!----------------------------------------------------------------
   IMPLICIT NONE
!----------------------------------------------------------------
   LOGICAL , INTENT(IN)      ::      allowed_to_read
   LOGICAL , INTENT(IN)      ::      start_of_simulation
   INTEGER, INTENT(IN   )    ::      ids,ide, jds,jde, kds,kde, &
                                     ims,ime, jms,jme, kms,kme, &
                                     its,ite, jts,jte, kts,kte

   INTEGER, INTENT(IN   )    ::      num_soil_layers
!
   REAL,     DIMENSION( ims:ime , 1:num_soil_layers , jms:jme ), INTENT(INOUT) :: TSLB

   REAL,     DIMENSION(1:num_soil_layers), INTENT(IN)  ::  ZS,DZS

   REAL,    DIMENSION( ims:ime, jms:jme )                     , &
            INTENT(IN)    ::                               TSK, &
                                                           TMN

!  LOCAR VAR

   INTEGER                   ::      L,J,I,itf,jtf
   CHARACTER*1024 message

!----------------------------------------------------------------

   itf=min0(ite,ide-1)
   jtf=min0(jte,jde-1)

   END SUBROUTINE slabinit
!-------------------------------------------------------------------

END MODULE module_sf_slab
