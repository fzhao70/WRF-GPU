!-----------------------------------------------------------------------
!
      MODULE MODULE_BL_MYJPBL
!
!-----------------------------------------------------------------------
!
      USE MODULE_MODEL_CONSTANTS
!
!-----------------------------------------------------------------------
!
! REFERENCES:  Janjic (2002), NCEP Office Note 437
!              Mellor and Yamada (1982), Rev. Geophys. Space Phys.
!
! ABSTRACT:
!     MYJ UPDATES THE TURBULENT KINETIC ENERGY WITH THE PRODUCTION/
!     DISSIPATION TERM AND THE VERTICAL DIFFUSION TERM
!     (USING AN IMPLICIT FORMULATION) FROM MELLOR-YAMADA
!     LEVEL 2.5 AS EXTENDED BY JANJIC.  EXCHANGE COEFFICIENTS FOR
!     THE SURFACE AND FOR ALL LAYER INTERFACES ARE COMPUTED FROM
!     MONIN-OBUKHOV THEORY.
!     THE TURBULENT VERTICAL EXCHANGE IS THEN EXECUTED.
!
!-----------------------------------------------------------------------
!
      INTEGER,PARAMETER :: ITRMX=5 ! Iteration count for mixing length computation (phase 44: PARAMETER)
!
!     REAL,PARAMETER :: G=9.81,PI=3.1415926,R_D=287.04,R_V=461.6        &
!    &                 ,VKARMAN=0.4
      REAL,PARAMETER :: PI=3.1415926,VKARMAN=0.4
!     REAL,PARAMETER :: CP=7.*R_D/2.
      REAL,PARAMETER :: CAPA=R_D/CP
      REAL,PARAMETER :: RLIVWV=XLS/XLV,ELOCP=2.72E6/CP
      REAL,PARAMETER :: EPS1=1.E-12,EPS2=0.
      REAL,PARAMETER :: EPSL=0.32,EPSRU=1.E-7,EPSRS=1.E-7               &
     &                 ,EPSTRB=1.E-24
      REAL,PARAMETER :: EPSA=1.E-8,EPSIT=1.E-4,EPSU2=1.E-4,EPSUST=0.07  &
     &                 ,FH=1.01 
      REAL,PARAMETER :: ALPH=0.30,BETA=1./273.,EL0MAX=1000.,EL0MIN=1.   &
     &                 ,ELFC=0.23*0.5,GAM1=0.2222222222222222222        &
     &                 ,PRT=1.
      REAL,PARAMETER :: A1=0.659888514560862645                         &
     &                 ,A2x=0.6574209922667784586                       &
     &                 ,B1=11.87799326209552761                         &
     &                 ,B2=7.226971804046074028                         &
     &                 ,C1=0.000830955950095854396
      REAL,PARAMETER :: A2S=17.2693882,A3S=273.16,A4S=35.86
      REAL,PARAMETER :: ELZ0=0.,ESQ=5.0,EXCM=0.001                      &
     &                 ,FHNEU=0.8,GLKBR=10.,GLKBS=30.                   &
     &                 ,QVISC=2.1E-5,RFC=0.191,RIC=0.505,SMALL=0.35     &
     &                 ,SQPR=0.84,SQSC=0.84,SQVISC=258.2,TVISC=2.1E-5   &
     &                 ,USTC=0.7,USTR=0.225,VISC=1.5E-5                 &
     &                 ,WOLD=0.15,WWST=1.2,ZTMAX=1.,ZTFC=1.,ZTMIN=-5.
!
      REAL,PARAMETER :: SEAFC=0.98,PQ0SEA=PQ0*SEAFC
!
      REAL,PARAMETER :: BTG=BETA*G,CZIV=SMALL*GLKBS                     &
!    &                 ,EP_1=R_V/R_D-1.,ESQHF=0.5*5.0,GRRS=GLKBR/GLKBS  &
     &                 ,ESQHF=0.5*5.0,GRRS=GLKBR/GLKBS                  &
     &                 ,RB1=1./B1,RTVISC=1./TVISC,RVISC=1./VISC         &
     &                 ,ZQRZT=SQSC/SQPR
!
      REAL,PARAMETER :: ADNH= 9.*A1*A2x*A2x*(12.*A1+3.*B2)*BTG*BTG      &                  
     &                 ,ADNM=18.*A1*A1*A2x*(B2-3.*A2x)*BTG              & 
     &                 ,ANMH=-9.*A1*A2x*A2x*BTG*BTG                     &
     &                 ,ANMM=-3.*A1*A2x*(3.*A2x+3.*B2*C1+18.*A1*C1-B2)  &
     &                                *BTG                              &   
     &                 ,BDNH= 3.*A2x*(7.*A1+B2)*BTG                     &
     &                 ,BDNM= 6.*A1*A1                                  &
     &                 ,BEQH= A2x*B1*BTG+3.*A2x*(7.*A1+B2)*BTG          &
     &                 ,BEQM=-A1*B1*(1.-3.*C1)+6.*A1*A1                 &
     &                 ,BNMH=-A2x*BTG                                   &     
     &                 ,BNMM=A1*(1.-3.*C1)                              &
     &                 ,BSHH=9.*A1*A2x*A2x*BTG                          &
     &                 ,BSHM=18.*A1*A1*A2x*C1                           &
     &                 ,BSMH=-3.*A1*A2x*(3.*A2x+3.*B2*C1+12.*A1*C1-B2)  &
     &                                *BTG                              &
     &                 ,CESH=A2x                                        &
     &                 ,CESM=A1*(1.-3.*C1)                              &
     &                 ,CNV=EP_1*G/BTG                                  &
     &                 ,ELFCS=VKARMAN*BTG                               &
     &                 ,FZQ1=RTVISC*QVISC*ZQRZT                         &
     &                 ,FZQ2=RTVISC*QVISC*ZQRZT                         &
     &                 ,FZT1=RVISC *TVISC*SQPR                          &
     &                 ,FZT2=CZIV*GRRS*TVISC*SQPR                       &
     &                 ,FZU1=CZIV*VISC                                  &
     &                 ,PIHF=0.5*PI                                     &
     &                 ,RFAC=RIC/(FHNEU*RFC*RFC)                        &
     &                 ,RQVISC=1./QVISC                                 &
     &                 ,RRIC=1./RIC                                     &
     &                 ,USTFC=0.018/G                                   &
     &                 ,WNEW=1.-WOLD                                    &
     &                 ,WWST2=WWST*WWST
!
!-----------------------------------------------------------------------
!***  FREE TERM IN THE EQUILIBRIUM EQUATION FOR (L/Q)**2
!-----------------------------------------------------------------------
!
      REAL,PARAMETER :: AEQH=9.*A1*A2x*A2x*B1*BTG*BTG                   &
     &                      +9.*A1*A2x*A2x*(12.*A1+3.*B2)*BTG*BTG       &
     &                 ,AEQM=3.*A1*A2x*B1*(3.*A2x+3.*B2*C1+18.*A1*C1-B2)&
     &                      *BTG+18.*A1*A1*A2x*(B2-3.*A2x)*BTG
!
!-----------------------------------------------------------------------
!***  FORBIDDEN TURBULENCE AREA
!-----------------------------------------------------------------------
!
      REAL,PARAMETER :: REQU=-AEQH/AEQM                                 &
     &                 ,EPSGH=1.E-9,EPSGM=REQU*EPSGH
!
!-----------------------------------------------------------------------
!***  NEAR ISOTROPY FOR SHEAR TURBULENCE, WW/Q2 LOWER LIMIT
!-----------------------------------------------------------------------
! 
      REAL,PARAMETER :: UBRYL=(18.*REQU*A1*A1*A2x*B2*C1*BTG             &
     &                         +9.*A1*A2x*A2x*B2*BTG*BTG)               &
     &                        /(REQU*ADNM+ADNH)                         &
     &                 ,UBRY=(1.+EPSRS)*UBRYL,UBRY3=3.*UBRY
!
      REAL,PARAMETER :: AUBH=27.*A1*A2x*A2x*B2*BTG*BTG-ADNH*UBRY3       &
     &                 ,AUBM=54.*A1*A1*A2x*B2*C1*BTG -ADNM*UBRY3        &
     &                 ,BUBH=(9.*A1*A2x+3.*A2x*B2)*BTG-BDNH*UBRY3       &
     &                 ,BUBM=18.*A1*A1*C1           -BDNM*UBRY3         &
     &                 ,CUBR=1.                     -     UBRY3         &
     &                 ,RCUBR=1./CUBR
!
!-----------------------------------------------------------------------
!
!
!-----------------------------------------------------------------------
!***  Phase 44 GPU port (2026-10-19): MYJPBL runs one device kernel over
!***  the tile columns (batches of whole rows, at most MYJ_NSLOT_MAX
!***  columns), MIXLEN/PRODQ2/DIFCOF/VDIFQ/VDIFH/VDIFV are routine seq.
!***  All per-column work vectors of the host version (automatic arrays,
!***  tile arrays APE/THE/CWM/AKH/AKM/ZINT/RHOK and the routine locals)
!***  live in this persistent slot-first pool: first index = column slot
!***  (adjacent threads -> adjacent addresses), allocated on the host,
!***  mirrored on the device by declare create, grown on demand.
!***  No device malloc; arithmetic unchanged (pool renaming only).
!-----------------------------------------------------------------------
      INTEGER,PARAMETER :: MYJ_NSPECS=1,MYJ_NSPECE=7
      INTEGER,PARAMETER :: MYJ_NSLOT_MAX=131072
      INTEGER,SAVE :: MYJ_WS_NSLOT=0,MYJ_WS_KTS=0,MYJ_WS_KTE=-1
!
!***  MYJPBL (column vectors and former tile arrays)
      REAL,ALLOCATABLE,DIMENSION(:,:) :: MYJP_TK,MYJP_THEK,MYJP_QK      &
     &       ,MYJP_CWMK,MYJP_UK,MYJP_VK,MYJP_Q2K,MYJP_QCWK,MYJP_QCIK     &
     &       ,MYJP_ZHK,MYJP_GM,MYJP_GH,MYJP_EL,MYJP_AKMK,MYJP_AKHK       &
     &       ,MYJP_APE,MYJP_THE,MYJP_CWM,MYJP_AKH,MYJP_AKM,MYJP_ZINT     &
     &       ,MYJP_RHOK,MYJP_CLOW,MYJP_CTS,MYJP_SZ0
      REAL,ALLOCATABLE,DIMENSION(:,:,:) :: MYJP_SPECIES
!***  MIXLEN locals
      REAL,ALLOCATABLE,DIMENSION(:,:) :: MYJL_Q1,MYJL_DTH,MYJL_ELM,MYJL_REL
!***  VDIFQ locals
      REAL,ALLOCATABLE,DIMENSION(:,:) :: MYJQ_AKQ,MYJQ_CM,MYJQ_CR       &
     &       ,MYJQ_DTOZ,MYJQ_RSQ2
!***  VDIFH locals
      REAL,ALLOCATABLE,DIMENSION(:,:) :: MYJH_CM,MYJH_CR,MYJH_DTOZ
      REAL,ALLOCATABLE,DIMENSION(:,:,:) :: MYJH_RKCT,MYJH_RSS
!***  VDIFV locals
      REAL,ALLOCATABLE,DIMENSION(:,:) :: MYJV_CM,MYJV_CR,MYJV_DTOZ      &
     &       ,MYJV_RSU,MYJV_RSV
!
!$acc declare create(MYJP_TK,MYJP_THEK,MYJP_QK,MYJP_CWMK,MYJP_UK      &
!$acc&      ,MYJP_VK,MYJP_Q2K,MYJP_QCWK,MYJP_QCIK,MYJP_ZHK,MYJP_GM       &
!$acc&      ,MYJP_GH,MYJP_EL,MYJP_AKMK,MYJP_AKHK,MYJP_APE,MYJP_THE       &
!$acc&      ,MYJP_CWM,MYJP_AKH,MYJP_AKM,MYJP_ZINT,MYJP_RHOK,MYJP_CLOW    &
!$acc&      ,MYJP_CTS,MYJP_SZ0,MYJP_SPECIES                              &
!$acc&      ,MYJL_Q1,MYJL_DTH,MYJL_ELM,MYJL_REL                          &
!$acc&      ,MYJQ_AKQ,MYJQ_CM,MYJQ_CR,MYJQ_DTOZ,MYJQ_RSQ2                &
!$acc&      ,MYJH_CM,MYJH_CR,MYJH_DTOZ,MYJH_RKCT,MYJH_RSS                &
!$acc&      ,MYJV_CM,MYJV_CR,MYJV_DTOZ,MYJV_RSU,MYJV_RSV)
!
      CONTAINS
!
!----------------------------------------------------------------------
!***  Phase 44: grow-on-demand allocation of the MYJPBL column pool
!***  (host; declare create mirrors every ALLOCATE/DEALLOCATE on the device).
!----------------------------------------------------------------------
      SUBROUTINE MYJ_WS_ALLOC(KTS,KTE,NSLOT)
      IMPLICIT NONE
      INTEGER,INTENT(IN) :: KTS,KTE,NSLOT
      IF(MYJ_WS_NSLOT>0.AND.KTS==MYJ_WS_KTS.AND.KTE==MYJ_WS_KTE        &
     &   .AND.NSLOT<=MYJ_WS_NSLOT)RETURN
      IF(ALLOCATED(MYJP_TK))THEN
        DEALLOCATE(MYJP_TK,MYJP_THEK,MYJP_QK,MYJP_CWMK,MYJP_UK,MYJP_VK  &
     &            ,MYJP_Q2K,MYJP_QCWK,MYJP_QCIK,MYJP_ZHK,MYJP_GM         &
     &            ,MYJP_GH,MYJP_EL,MYJP_AKMK,MYJP_AKHK,MYJP_APE          &
     &            ,MYJP_THE,MYJP_CWM,MYJP_AKH,MYJP_AKM,MYJP_ZINT         &
     &            ,MYJP_RHOK,MYJP_CLOW,MYJP_CTS,MYJP_SZ0,MYJP_SPECIES    &
     &            ,MYJL_Q1,MYJL_DTH,MYJL_ELM,MYJL_REL                    &
     &            ,MYJQ_AKQ,MYJQ_CM,MYJQ_CR,MYJQ_DTOZ,MYJQ_RSQ2          &
     &            ,MYJH_CM,MYJH_CR,MYJH_DTOZ,MYJH_RKCT,MYJH_RSS          &
     &            ,MYJV_CM,MYJV_CR,MYJV_DTOZ,MYJV_RSU,MYJV_RSV)
      ENDIF
!***  (NSLOT,KTS:KTE)
      ALLOCATE(MYJP_TK(NSLOT,KTS:KTE),MYJP_THEK(NSLOT,KTS:KTE)         &
     &        ,MYJP_QK(NSLOT,KTS:KTE),MYJP_CWMK(NSLOT,KTS:KTE)         &
     &        ,MYJP_UK(NSLOT,KTS:KTE),MYJP_VK(NSLOT,KTS:KTE)           &
     &        ,MYJP_Q2K(NSLOT,KTS:KTE),MYJP_QCWK(NSLOT,KTS:KTE)        &
     &        ,MYJP_QCIK(NSLOT,KTS:KTE),MYJP_APE(NSLOT,KTS:KTE)        &
     &        ,MYJP_THE(NSLOT,KTS:KTE),MYJP_CWM(NSLOT,KTS:KTE)         &
     &        ,MYJP_RHOK(NSLOT,KTS:KTE),MYJL_Q1(NSLOT,KTS:KTE))
!***  (NSLOT,KTS:KTE+1)
      ALLOCATE(MYJP_ZHK(NSLOT,KTS:KTE+1),MYJP_ZINT(NSLOT,KTS:KTE+1))
!***  (NSLOT,KTS:KTE-1)
      ALLOCATE(MYJP_GM(NSLOT,KTS:KTE-1),MYJP_GH(NSLOT,KTS:KTE-1)       &
     &        ,MYJP_EL(NSLOT,KTS:KTE-1),MYJP_AKMK(NSLOT,KTS:KTE-1)     &
     &        ,MYJP_AKHK(NSLOT,KTS:KTE-1),MYJP_AKH(NSLOT,KTS:KTE-1)    &
     &        ,MYJP_AKM(NSLOT,KTS:KTE-1),MYJL_DTH(NSLOT,KTS:KTE-1)     &
     &        ,MYJL_ELM(NSLOT,KTS:KTE-1),MYJL_REL(NSLOT,KTS:KTE-1)     &
     &        ,MYJH_CM(NSLOT,KTS:KTE-1),MYJH_CR(NSLOT,KTS:KTE-1)       &
     &        ,MYJH_DTOZ(NSLOT,KTS:KTE-1),MYJV_CM(NSLOT,KTS:KTE-1)     &
     &        ,MYJV_CR(NSLOT,KTS:KTE-1),MYJV_DTOZ(NSLOT,KTS:KTE-1)     &
     &        ,MYJV_RSU(NSLOT,KTS:KTE-1),MYJV_RSV(NSLOT,KTS:KTE-1))
!***  (NSLOT,KTS:KTE-2)
      ALLOCATE(MYJQ_AKQ(NSLOT,KTS:KTE-2),MYJQ_CM(NSLOT,KTS:KTE-2)      &
     &        ,MYJQ_CR(NSLOT,KTS:KTE-2),MYJQ_DTOZ(NSLOT,KTS:KTE-2)     &
     &        ,MYJQ_RSQ2(NSLOT,KTS:KTE-2))
!***  species
      ALLOCATE(MYJP_CLOW(NSLOT,MYJ_NSPECS:MYJ_NSPECE)                  &
     &        ,MYJP_CTS(NSLOT,MYJ_NSPECS:MYJ_NSPECE)                   &
     &        ,MYJP_SZ0(NSLOT,MYJ_NSPECS:MYJ_NSPECE)                   &
     &        ,MYJP_SPECIES(NSLOT,MYJ_NSPECS:MYJ_NSPECE,KTS:KTE)       &
     &        ,MYJH_RKCT(NSLOT,MYJ_NSPECS:MYJ_NSPECE,KTS:KTE-1)        &
     &        ,MYJH_RSS(NSLOT,MYJ_NSPECS:MYJ_NSPECE,KTS:KTE-1))
      MYJ_WS_NSLOT=NSLOT
      MYJ_WS_KTS=KTS
      MYJ_WS_KTE=KTE
      END SUBROUTINE MYJ_WS_ALLOC
!
!
!----------------------------------------------------------------------
      SUBROUTINE MYJPBL(DT,STEPBL,HT,DZ                                &
     &                 ,PMID,PINT,TH,T,EXNER,QV,QCW,QCI,QCS,QCR,QCG    & !BSF
     &                 ,U,V,RHO,TSK,QSFC,CHKLOWQ,THZ0,QZ0,UZ0,VZ0      & !BSF
     &                 ,LOWLYR,XLAND,SICE,SNOW                         &
     &                 ,TKE_MYJ,EXCH_H,USTAR,ZNT,EL_MYJ,PBLH,KPBL,CT   &
     &                 ,AKHS,AKMS,ELFLX,MIXHT                          &   !PLee (3/07)
     &                 ,RUBLTEN,RVBLTEN,RTHBLTEN,RQVBLTEN,RQCBLTEN     &
     &                 ,RQIBLTEN,RQSBLTEN,RQRBLTEN,RQGBLTEN            & !BSF
     &                 ,IDS,IDE,JDS,JDE,KDS,KDE                        &
     &                 ,IMS,IME,JMS,JME,KMS,KME                        &
     &                 ,ITS,ITE,JTS,JTE,KTS,KTE)
!----------------------------------------------------------------------
!
      IMPLICIT NONE
!
!----------------------------------------------------------------------
      INTEGER,INTENT(IN) :: IDS,IDE,JDS,JDE,KDS,KDE                    &
     &                     ,IMS,IME,JMS,JME,KMS,KME                    &
     &                     ,ITS,ITE,JTS,JTE,KTS,KTE
!
      INTEGER,INTENT(IN) :: STEPBL

      INTEGER,DIMENSION(IMS:IME,JMS:JME),INTENT(IN) :: LOWLYR
!
      INTEGER,DIMENSION(IMS:IME,JMS:JME),INTENT(OUT) :: KPBL
!
      REAL,INTENT(IN) :: DT
!
      REAL,DIMENSION(IMS:IME,JMS:JME),INTENT(IN) :: HT,SICE,SNOW       &
     &                                             ,TSK,XLAND
!
      REAL,DIMENSION(IMS:IME,KMS:KME,JMS:JME),INTENT(IN) :: DZ,EXNER   &  !BSF
     &                                                     ,PMID,PINT  &
     &                                                     ,RHO        &  !BSF
     &                                                     ,T,TH,U,V
!
      REAL,OPTIONAL,INTENT(IN),DIMENSION(IMS:IME,KMS:KME,JMS:JME)::    &  !BSF
                                                QV,QCW,QCI,QCS,QCR,QCG    !BSF
!
      REAL,DIMENSION(IMS:IME,JMS:JME),INTENT(OUT) :: PBLH,MIXHT            !PLee (3/07)
!
      REAL,DIMENSION(IMS:IME,JMS:JME),INTENT(INOUT) :: AKHS,AKMS
!
      REAL, INTENT(OUT), DIMENSION(IMS:IME,KMS:KME,JMS:JME) ::         &   !BSF
     &                                         EL_MYJ,RTHBLTEN         &   !BSF
     &                                        ,RUBLTEN,RVBLTEN        
!
      REAL,OPTIONAL,INTENT(OUT),DIMENSION(IMS:IME,KMS:KME,JMS:JME)::   &   !BSF
     &                                             RQCBLTEN,RQVBLTEN   &   !BSF
     &                                            ,RQIBLTEN,RQSBLTEN   &   !BSF
     &                                            ,RQRBLTEN,RQGBLTEN       !BSF
!
      REAL,DIMENSION(IMS:IME,JMS:JME),INTENT(INOUT) :: CT,QSFC,QZ0     &
     &                                                ,THZ0,USTAR      &
     &                                                ,UZ0,VZ0,ZNT
!
      REAL,DIMENSION(IMS:IME,KMS:KME,JMS:JME)                          &
     &    ,INTENT(INOUT) ::                    EXCH_H,TKE_MYJ
!
      REAL,DIMENSION(IMS:IME,JMS:JME),INTENT(IN) :: CHKLOWQ,ELFLX
!
!----------------------------------------------------------------------
!***
!***  LOCAL VARIABLES
!***
!
!-- NSPECE is the number of mass SPECies to be vertically mixed
!   (NSPECS - starting number, NSPECE - ending number)
!   => Up to 7 species are possible (T,Q,QCW,QCI,QCS,QCR,QCG)
!
!-- Logic behind the order of QCW,QCI,QCS,QCR,QCG is based on
!   increasing terminal fall speed of hydrometeors from cloud
!   droplets with very low fall speeds (QCW) to fast falling
!   graupel (QCG)
!
      INTEGER, PARAMETER :: NSPECS=MYJ_NSPECS, NSPECE=MYJ_NSPECE  !BSF
!
!-- flQI,flQS,flQR,flQG controls what hydrometeors are present
!   that contribute to total condensate, CWM.  These flags may also be
!   used in future high resolution runs where all condensate fields
!   could be vertically mixed (to be determined).  It is assumed
!   that cloud water is always being passed into the scheme.
!
!-- Phase 44 GPU port: PRESENT(QCI) is evaluated here on the host and
!   passed to the column kernel MYJPBL_COLS as the logical flQI.  When
!   QCI is absent, QCW and RQCBLTEN stand in for the (then never
!   referenced) QCI and RQIBLTEN dummies of MYJPBL_COLS.
!
      LOGICAL :: flQI  !BSF
!
      INTEGER :: NSPEC   !BSF
!
      REAL :: DTDIF,DTTURBL,RDTTURBL,RG
!
!----------------------------------------------------------------------
!**********************************************************************
!----------------------------------------------------------------------
!
!***  MAKE PREPARATIONS
!
!----------------------------------------------------------------------
!BSF  Begin:
      NSPEC=3   !-- T, Q, Cloud water
      flQI=.FALSE.
!
      IF (PRESENT(QCI)) THEN
        flQI=.TRUE.
        NSPEC=NSPEC+1
      ENDIF
!BSF  End:

      DTTURBL=DT*STEPBL
      RDTTURBL=1./DTTURBL
      DTDIF=DTTURBL
      RG=1./G
!
      IF (flQI) THEN
        CALL MYJPBL_COLS(DTTURBL,RDTTURBL,DTDIF,NSPEC,flQI,HT,DZ        &
     &                 ,PMID,PINT,TH,T,EXNER,QV,QCW,QCI                &
     &                 ,U,V,TSK,QSFC,CHKLOWQ,THZ0,QZ0,UZ0,VZ0          &
     &                 ,LOWLYR,XLAND,SICE,SNOW                         &
     &                 ,TKE_MYJ,EXCH_H,USTAR,EL_MYJ,PBLH,KPBL,CT       &
     &                 ,AKHS,AKMS,ELFLX,MIXHT                          &
     &                 ,RUBLTEN,RVBLTEN,RTHBLTEN,RQVBLTEN,RQCBLTEN     &
     &                 ,RQIBLTEN                                       &
     &                 ,IDS,IDE,JDS,JDE,KDS,KDE                        &
     &                 ,IMS,IME,JMS,JME,KMS,KME                        &
     &                 ,ITS,ITE,JTS,JTE,KTS,KTE)
      ELSE
        CALL MYJPBL_COLS(DTTURBL,RDTTURBL,DTDIF,NSPEC,flQI,HT,DZ        &
     &                 ,PMID,PINT,TH,T,EXNER,QV,QCW,QCW                &
     &                 ,U,V,TSK,QSFC,CHKLOWQ,THZ0,QZ0,UZ0,VZ0          &
     &                 ,LOWLYR,XLAND,SICE,SNOW                         &
     &                 ,TKE_MYJ,EXCH_H,USTAR,EL_MYJ,PBLH,KPBL,CT       &
     &                 ,AKHS,AKMS,ELFLX,MIXHT                          &
     &                 ,RUBLTEN,RVBLTEN,RTHBLTEN,RQVBLTEN,RQCBLTEN     &
     &                 ,RQCBLTEN                                       &
     &                 ,IDS,IDE,JDS,JDE,KDS,KDE                        &
     &                 ,IMS,IME,JMS,JME,KMS,KME                        &
     &                 ,ITS,ITE,JTS,JTE,KTS,KTE)
      ENDIF
!
      END SUBROUTINE MYJPBL
!
!----------------------------------------------------------------------
!***  Phase 44: the column part of MYJPBL (host version: the loops
!***  setup_integration, THSK and main_integration over the tile).  Every
!***  column only reads and writes its own (I,J) data, so the three tile
!***  loops are fused into one kernel per batch of rows with the original
!***  statement order inside each column.  Tile arrays become pool vectors
!***  of the column slot ISLOT; LPBL(I,J) and THSK(I,J) become scalars.
!***  The second I loop of main_integration used the LMH left over from the
!***  last column of the first loop; LMH depends on LOWLYR only, which
!***  MYJSFCINIT sets to 1 everywhere, so the column's own LMH is the same.
!----------------------------------------------------------------------
      SUBROUTINE MYJPBL_COLS(DTTURBL,RDTTURBL,DTDIF,NSPEC,flQI,HT,DZ     &
     &                 ,PMID,PINT,TH,T,EXNER,QV,QCW,QCI                &
     &                 ,U,V,TSK,QSFC,CHKLOWQ,THZ0,QZ0,UZ0,VZ0          &
     &                 ,LOWLYR,XLAND,SICE,SNOW                         &
     &                 ,TKE_MYJ,EXCH_H,USTAR,EL_MYJ,PBLH,KPBL,CT       &
     &                 ,AKHS,AKMS,ELFLX,MIXHT                          &
     &                 ,RUBLTEN,RVBLTEN,RTHBLTEN,RQVBLTEN,RQCBLTEN     &
     &                 ,RQIBLTEN                                       &
     &                 ,IDS,IDE,JDS,JDE,KDS,KDE                        &
     &                 ,IMS,IME,JMS,JME,KMS,KME                        &
     &                 ,ITS,ITE,JTS,JTE,KTS,KTE)
!----------------------------------------------------------------------
!
      IMPLICIT NONE
!
!----------------------------------------------------------------------
      INTEGER,INTENT(IN) :: IDS,IDE,JDS,JDE,KDS,KDE                    &
     &                     ,IMS,IME,JMS,JME,KMS,KME                    &
     &                     ,ITS,ITE,JTS,JTE,KTS,KTE
!
      INTEGER,INTENT(IN) :: NSPEC
      LOGICAL,INTENT(IN) :: flQI
      REAL,INTENT(IN) :: DTTURBL,RDTTURBL,DTDIF
!
      INTEGER,DIMENSION(IMS:IME,JMS:JME),INTENT(IN) :: LOWLYR
!
      INTEGER,DIMENSION(IMS:IME,JMS:JME),INTENT(OUT) :: KPBL
!
      REAL,DIMENSION(IMS:IME,JMS:JME),INTENT(IN) :: HT,SICE,SNOW       &
     &                                             ,TSK,XLAND
!
      REAL,DIMENSION(IMS:IME,KMS:KME,JMS:JME),INTENT(IN) :: DZ,EXNER   &
     &                                                     ,PMID,PINT  &
     &                                                     ,T,TH,U,V
!
      REAL,INTENT(IN),DIMENSION(IMS:IME,KMS:KME,JMS:JME) :: QV,QCW,QCI
!
      REAL,DIMENSION(IMS:IME,JMS:JME),INTENT(OUT) :: PBLH,MIXHT
!
      REAL,DIMENSION(IMS:IME,JMS:JME),INTENT(INOUT) :: AKHS,AKMS
!
      REAL, INTENT(OUT), DIMENSION(IMS:IME,KMS:KME,JMS:JME) ::         &
     &                                         EL_MYJ,RTHBLTEN         &
     &                                        ,RUBLTEN,RVBLTEN
!
      REAL,INTENT(INOUT),DIMENSION(IMS:IME,KMS:KME,JMS:JME)::          &
     &                                             RQCBLTEN,RQVBLTEN   &
     &                                            ,RQIBLTEN
!
      REAL,DIMENSION(IMS:IME,JMS:JME),INTENT(INOUT) :: CT,QSFC,QZ0     &
     &                                                ,THZ0,USTAR      &
     &                                                ,UZ0,VZ0
!
      REAL,DIMENSION(IMS:IME,KMS:KME,JMS:JME)                          &
     &    ,INTENT(INOUT) ::                    EXCH_H,TKE_MYJ
!
      REAL,DIMENSION(IMS:IME,JMS:JME),INTENT(IN) :: CHKLOWQ,ELFLX
!
!----------------------------------------------------------------------
!***
!***  LOCAL VARIABLES
!***
      INTEGER, PARAMETER :: NSPECS=MYJ_NSPECS, NSPECE=MYJ_NSPECE
!
      INTEGER :: I,J,K,KFLIP,LLOW,LMH,LMXL,NUMS,NSP,LPBL_L             &
     &          ,IM,NRB,JB0,JB1,ISLOT,NSLOT_A,PRINT_DIAG
!
      REAL :: AKHS_DENS,AKMS_DENS,APEX,DELTAZ,DQDT,DTDT                &
     &       ,DUDT,DVDT,EXNSFC,PSFC,PTOP,QFC1,QLOW,QOLD                &
     &       ,RATIOMX,SEAMASK,THNEW,THOLD,TX,THSK_L
!
!----------------------------------------------------------------------
!**********************************************************************
!----------------------------------------------------------------------
!
      PRINT_DIAG=0
      IM=ITE-ITS+1
      NRB=MAX(1,MYJ_NSLOT_MAX/IM)
      NRB=MIN(NRB,JTE-JTS+1)
      CALL MYJ_WS_ALLOC(KTS,KTE,NRB*IM)
      NSLOT_A=MYJ_WS_NSLOT
!
      DO JB0=JTS,JTE,NRB
        JB1=MIN(JTE,JB0+NRB-1)
!
!$acc parallel loop gang vector collapse(2)                            &
!$acc& private(ISLOT,K,KFLIP,LLOW,LMH,LMXL,NUMS,NSP,LPBL_L             &
!$acc&        ,AKHS_DENS,AKMS_DENS,APEX,DELTAZ,DQDT,DTDT               &
!$acc&        ,DUDT,DVDT,EXNSFC,PSFC,PTOP,QFC1,QLOW,QOLD               &
!$acc&        ,RATIOMX,SEAMASK,THNEW,THOLD,TX,THSK_L)
      DO J=JB0,JB1
      DO I=ITS,ITE
        ISLOT=(J-JB0)*IM+(I-ITS)+1
!
        DO K=KTS,KTE-1
          MYJP_AKM(ISLOT,K)=0.
        ENDDO
!
        DO K=KTS,KTE+1
          MYJP_ZINT(ISLOT,K)=0.
        ENDDO
!
        MYJP_ZINT(ISLOT,KTE+1)=HT(I,J)     ! Z at bottom of lowest sigma layer
!
        DO K=KTE,KTS,-1
          KFLIP=KTE+1-K
          MYJP_ZINT(ISLOT,K)=MYJP_ZINT(ISLOT,K+1)+DZ(I,KFLIP,J)
          APEX=1./EXNER(I,K,J)
          MYJP_APE(ISLOT,K)=APEX
          TX=T(I,K,J)
          MYJP_CWM(ISLOT,K)=QCW(I,K,J)                          !BSF
          IF (flQI) MYJP_CWM(ISLOT,K)=MYJP_CWM(ISLOT,K)+QCI(I,K,J)     !BSF
          MYJP_THE(ISLOT,K)=(MYJP_CWM(ISLOT,K)*(-ELOCP/TX)+1.)*TH(I,K,J)
        ENDDO
!
        DO K=KMS,KME
          EL_MYJ(I,K,J)=0.
        ENDDO
!
!----------------------------------------------------------------------
!***  setup_integration (column I,J)
!----------------------------------------------------------------------
!
!***  LOWEST LAYER ABOVE GROUND MUST BE FLIPPED
!
          LMH=KTE-LOWLYR(I,J)+1
!
          PTOP=PINT(I,KTE+1,J)      ! KTE+1=KME
          PSFC=PINT(I,LOWLYR(I,J),J)
!
!***  CONVERT LAND MASK (1 FOR SEA; 0 FOR LAND)
!
          SEAMASK=XLAND(I,J)-1.
!
!***  FILL 1-D VERTICAL ARRAYS
!***  AND FLIP DIRECTION SINCE MYJ SCHEME
!***  COUNTS DOWNWARD FROM THE DOMAIN'S TOP
!
          DO K=KTE,KTS,-1
            KFLIP=KTE+1-K
            MYJP_TK(ISLOT,K)=T(I,KFLIP,J)
            MYJP_THEK(ISLOT,K)=MYJP_THE(ISLOT,KFLIP)
            RATIOMX=QV(I,KFLIP,J)
            MYJP_QK(ISLOT,K)=RATIOMX/(1.+RATIOMX)
            MYJP_CWMK(ISLOT,K)=MYJP_CWM(ISLOT,KFLIP)
            MYJP_UK(ISLOT,K)=U(I,KFLIP,J)
            MYJP_VK(ISLOT,K)=V(I,KFLIP,J)
!
!***  TKE=0.5*(q**2) ==> q**2=2.*TKE
!
            MYJP_Q2K(ISLOT,K)=2.*TKE_MYJ(I,KFLIP,J)
!
!***  COMPUTE THE HEIGHTS OF THE LAYER INTERFACES
!
            MYJP_ZHK(ISLOT,K)=MYJP_ZINT(ISLOT,K)
!
          ENDDO
          MYJP_ZHK(ISLOT,KTE+1)=HT(I,J)          ! Z at bottom of lowest sigma layer
!
!----------------------------------------------------------------------
!***
!***  FIND THE MIXING LENGTH
!***
          CALL MIXLEN(LMH,MYJP_UK,MYJP_VK,MYJP_TK,MYJP_THEK,MYJP_QK,MYJP_CWMK &
     &               ,MYJP_Q2K,MYJP_ZHK,MYJP_GM,MYJP_GH,MYJP_EL         &
     &               ,PBLH(I,J),LPBL_L,LMXL,CT(I,J),MIXHT(I,J)         &    !PLee (3/07)
     &               ,IDS,IDE,JDS,JDE,KDS,KDE                          &
     &               ,IMS,IME,JMS,JME,KMS,KME                          &
     &               ,ITS,ITE,JTS,JTE,KTS,KTE,NSLOT_A,ISLOT)
!
!----------------------------------------------------------------------
!***
!***  SOLVE FOR THE PRODUCTION/DISSIPATION OF
!***  THE TURBULENT KINETIC ENERGY
!***
!
          CALL PRODQ2(LMH,DTTURBL,USTAR(I,J),MYJP_GM,MYJP_GH,MYJP_EL,MYJP_Q2K &
     &               ,IDS,IDE,JDS,JDE,KDS,KDE                          &
     &               ,IMS,IME,JMS,JME,KMS,KME                          &
     &               ,ITS,ITE,JTS,JTE,KTS,KTE,NSLOT_A,ISLOT)
!
!----------------------------------------------------------------------
!*** THE MODEL LAYER (COUNTING UPWARD) CONTAINING THE TOP OF THE PBL
!----------------------------------------------------------------------
!
          KPBL(I,J)=KTE-LPBL_L+1
!
!----------------------------------------------------------------------
!***
!***  FIND THE EXCHANGE COEFFICIENTS IN THE FREE ATMOSPHERE
!***
          CALL DIFCOF(LMH,LMXL,MYJP_GM,MYJP_GH,MYJP_EL,MYJP_TK,MYJP_Q2K,MYJP_ZHK &
     &               ,MYJP_AKMK,MYJP_AKHK                              &
     &               ,IDS,IDE,JDS,JDE,KDS,KDE                          &
     &               ,IMS,IME,JMS,JME,KMS,KME                          &
     &               ,ITS,ITE,JTS,JTE,KTS,KTE,PRINT_DIAG,NSLOT_A,ISLOT)   ! debug
!
!***  COUNTING DOWNWARD FROM THE TOP, THE EXCHANGE COEFFICIENTS AKH
!***  ARE DEFINED ON THE BOTTOMS OF THE LAYERS KTS TO KTE-1.
!***  COUNTING UPWARD FROM THE BOTTOM, THOSE SAME COEFFICIENTS AS
!***  EXCH_H ARE DEFINED ON THE BOTTOMS OF THE LAYERS KTS TO KTE-1
!***  THUS EXCH_H INDICES INCREASE UPWARD WITH K=KTS AT THE GROUND.
!
          DO K=KTS,KTE-1
            KFLIP=KTE-K
            MYJP_AKH(ISLOT,K)=MYJP_AKHK(ISLOT,K)
            MYJP_AKM(ISLOT,K)=MYJP_AKMK(ISLOT,K)
            DELTAZ=0.5*(MYJP_ZHK(ISLOT,KFLIP)-MYJP_ZHK(ISLOT,KFLIP+2))
            EXCH_H(I,K,J)=MYJP_AKHK(ISLOT,KFLIP)*DELTAZ
          ENDDO
!
!----------------------------------------------------------------------
!***
!***  CARRY OUT THE VERTICAL DIFFUSION OF
!***  TURBULENT KINETIC ENERGY
!***
!
          CALL VDIFQ(LMH,DTDIF,MYJP_Q2K,MYJP_EL,MYJP_ZHK                &
     &              ,IDS,IDE,JDS,JDE,KDS,KDE                           &
     &              ,IMS,IME,JMS,JME,KMS,KME                           &
     &              ,ITS,ITE,JTS,JTE,KTS,KTE,NSLOT_A,ISLOT)
!
!***  SAVE THE NEW TKE AND MIXING LENGTH.
!
          DO K=KTS,KTE
            KFLIP=KTE+1-K
            MYJP_Q2K(ISLOT,KFLIP)=AMAX1(MYJP_Q2K(ISLOT,KFLIP),EPSQ2)
            TKE_MYJ(I,K,J)=0.5*MYJP_Q2K(ISLOT,KFLIP)
            IF(KFLIP<KTE)EL_MYJ(I,K,J)=MYJP_EL(ISLOT,KFLIP)   ! EL IS NOT DEFINED AT KTE (ground surface)
          ENDDO
!
!----------------------------------------------------------------------
!***  CONVERT SURFACE SENSIBLE TEMPERATURE TO POTENTIAL TEMPERATURE.
!----------------------------------------------------------------------
!
        PSFC=PINT(I,LOWLYR(I,J),J)
        THSK_L=TSK(I,J)*(1.E5/PSFC)**CAPA
!
!----------------------------------------------------------------------
!***  main_integration, first I loop (column I,J)
!----------------------------------------------------------------------
!
!***  FILL 1-D VERTICAL ARRAYS
!***  AND FLIP DIRECTION SINCE MYJ SCHEME
!***  COUNTS DOWNWARD FROM THE DOMAIN'S TOP
!
          DO K=KTE,KTS,-1
            KFLIP=KTE+1-K
            MYJP_THEK(ISLOT,K)=MYJP_THE(ISLOT,KFLIP)
            RATIOMX=QV(I,KFLIP,J)
            MYJP_QK(ISLOT,K)=RATIOMX/(1.+RATIOMX)
            MYJP_CWMK(ISLOT,K)=MYJP_CWM(ISLOT,KFLIP)
            MYJP_QCWK(ISLOT,K)=QCW(I,KFLIP,J)
!BSF  Begin:
            MYJP_SPECIES(ISLOT,1,K)=MYJP_THEK(ISLOT,K)
            MYJP_SPECIES(ISLOT,2,K)=MYJP_QK(ISLOT,K)
            MYJP_SPECIES(ISLOT,3,K)=MYJP_QCWK(ISLOT,K)
            NSP=3
            IF (flQI) THEN
              NSP=NSP+1
              MYJP_QCIK(ISLOT,K)=QCI(I,KFLIP,J)
              MYJP_SPECIES(ISLOT,NSP,K)=MYJP_QCIK(ISLOT,K)
            ENDIF
!BSF  End:
            MYJP_ZHK(ISLOT,K)=MYJP_ZINT(ISLOT,K)
            MYJP_RHOK(ISLOT,K)=PMID(I,KFLIP,J)/(R_D*T(I,KFLIP,J)*      &
     &                                (1.+P608*MYJP_QK(ISLOT,K)-MYJP_CWMK(ISLOT,K)))
          ENDDO
!
!***  COUNTING DOWNWARD FROM THE TOP, THE EXCHANGE COEFFICIENTS AKH
!***  ARE DEFINED ON THE BOTTOMS OF THE LAYERS KTS TO KTE-1.  THESE COEFFICIENTS
!***  ARE ALSO MULTIPLIED BY THE DENSITY AT THE BOTTOM INTERFACE LEVEL.
!
          DO K=KTS,KTE-1
            MYJP_AKHK(ISLOT,K)=MYJP_AKH(ISLOT,K)*0.5*(MYJP_RHOK(ISLOT,K)+MYJP_RHOK(ISLOT,K+1))
          ENDDO
!
          MYJP_ZHK(ISLOT,KTE+1)=MYJP_ZINT(ISLOT,KTE+1)
!
          SEAMASK=XLAND(I,J)-1.
          THZ0(I,J)=(1.-SEAMASK)*THSK_L+SEAMASK*THZ0(I,J)
!
          LLOW=LOWLYR(I,J)
          AKHS_DENS=AKHS(I,J)*MYJP_RHOK(ISLOT,KTE+1-LLOW)
!
          IF(SEAMASK<0.5)THEN
            QFC1=XLV*CHKLOWQ(I,J)*AKHS_DENS
!
            IF(SNOW(I,J)>0..OR.SICE(I,J)>0.5)THEN
              QFC1=QFC1*RLIVWV
            ENDIF
!
            IF(QFC1>0.)THEN
              QLOW=MYJP_QK(ISLOT,KTE+1-LLOW)
              QSFC(I,J)=QLOW+ELFLX(I,J)/QFC1
            ENDIF
!
          ELSE
            PSFC=PINT(I,LOWLYR(I,J),J)
            EXNSFC=(1.E5/PSFC)**CAPA
            QSFC(I,J)=PQ0SEA/PSFC                                      &
     &         *EXP(A2*(THSK_L-A3*EXNSFC)/(THSK_L-A4*EXNSFC))
          ENDIF
!
          QZ0 (I,J)=(1.-SEAMASK)*QSFC(I,J)+SEAMASK*QZ0 (I,J)
!
! BSF: Begin
          MYJP_SZ0(ISLOT,1)=THZ0(I,J)
          MYJP_SZ0(ISLOT,2)=QZ0 (I,J)
          DO NUMS=3,NSPECE
            MYJP_SZ0(ISLOT,NUMS)=0.
          ENDDO
!
          MYJP_CLOW(ISLOT,1)=1.
          MYJP_CLOW(ISLOT,2)=CHKLOWQ(I,J)
          DO NUMS=3,NSPECE
            MYJP_CLOW(ISLOT,NUMS)=0.
          ENDDO
!
          MYJP_CTS(ISLOT,1)=CT(I,J)
          DO NUMS=2,NSPECE
            MYJP_CTS(ISLOT,NUMS)=0.
          ENDDO
! BSF: End
!
!***  LOWEST LAYER ABOVE GROUND MUST BE FLIPPED
!
          LMH=KTE-LOWLYR(I,J)+1
!
!----------------------------------------------------------------------
!***  CARRY OUT THE VERTICAL DIFFUSION OF
!***  TEMPERATURE AND WATER VAPOR
!----------------------------------------------------------------------
!
          CALL VDIFH(DTDIF,LMH,NSPECS,NSPECE,LPBL_L,MYJP_SZ0            &  !BSF
     &              ,AKHS_DENS,MYJP_CLOW,MYJP_CTS                      &  !BSF
     &              ,MYJP_SPECIES,NSPEC,MYJP_AKHK,MYJP_ZHK,MYJP_RHOK   &  !BSF
     &              ,IDS,IDE,JDS,JDE,KDS,KDE                           &
     &              ,IMS,IME,JMS,JME,KMS,KME                           &
     &              ,ITS,ITE,JTS,JTE,KTS,KTE,I,J,NSLOT_A,ISLOT)
!----------------------------------------------------------------------
!***
!***  COMPUTE PRIMARY VARIABLE TENDENCIES
!***
!BSF Begin:
          DO K=KTS,KTE
            MYJP_THEK(ISLOT,K)=MYJP_SPECIES(ISLOT,1,K)
            MYJP_QK  (ISLOT,K)=MYJP_SPECIES(ISLOT,2,K)
            MYJP_QCWK(ISLOT,K)=MYJP_SPECIES(ISLOT,3,K)
            MYJP_CWMK(ISLOT,K)=MYJP_QCWK(ISLOT,K)
            NSP=3
            IF (flQI) THEN
              NSP=NSP+1
              MYJP_QCIK(ISLOT,K)=MYJP_SPECIES(ISLOT,NSP,K)
              MYJP_CWMK(ISLOT,K)=MYJP_CWMK(ISLOT,K)+MYJP_QCIK(ISLOT,K)
            ENDIF
          ENDDO
!BSF End:
!
          DO K=KTS,KTE
            KFLIP=KTE+1-K
            THOLD=TH(I,K,J)
            THNEW=MYJP_THEK(ISLOT,KFLIP)+MYJP_CWMK(ISLOT,KFLIP)*ELOCP*MYJP_APE(ISLOT,K)
            DTDT=(THNEW-THOLD)*RDTTURBL
            QOLD=QV(I,K,J)/(1.+QV(I,K,J))
            DQDT=(MYJP_QK(ISLOT,KFLIP)-QOLD)*RDTTURBL
            RTHBLTEN(I,K,J)=DTDT
            RQVBLTEN(I,K,J)=DQDT/(1.-MYJP_QK(ISLOT,KFLIP))**2
!BSF Begin:
            RQCBLTEN(I,K,J)=(MYJP_QCWK(ISLOT,KFLIP)-QCW(I,K,J))*RDTTURBL
            IF (flQI) RQIBLTEN(I,K,J)=(MYJP_QCIK(ISLOT,KFLIP)-QCI(I,K,J))*RDTTURBL
!BSF End:
          ENDDO
!
!----------------------------------------------------------------------
!***  main_integration, second I loop (column I,J)
!----------------------------------------------------------------------
!
!***  COUNTING DOWNWARD FROM THE TOP, THE EXCHANGE COEFFICIENTS AKM
!***  ARE DEFINED ON THE BOTTOMS OF THE LAYERS KTS TO KTE-1.  THESE COEFFICIENTS
!***  ARE ALSO MULTIPLIED BY THE DENSITY AT THE BOTTOM INTERFACE LEVEL.
!
          DO K=KTS,KTE-1
            MYJP_AKMK(ISLOT,K)=MYJP_AKM(ISLOT,K)
            MYJP_AKMK(ISLOT,K)=MYJP_AKMK(ISLOT,K)*(MYJP_RHOK(ISLOT,K)+MYJP_RHOK(ISLOT,K+1))*0.5
          ENDDO
!
          LLOW=LOWLYR(I,J)
          AKMS_DENS=AKMS(I,J)*MYJP_RHOK(ISLOT,KTE+1-LLOW)
!
          DO K=KTE,KTS,-1
            KFLIP=KTE+1-K
            MYJP_UK(ISLOT,K)=U(I,KFLIP,J)
            MYJP_VK(ISLOT,K)=V(I,KFLIP,J)
            MYJP_ZHK(ISLOT,K)=MYJP_ZINT(ISLOT,K)
          ENDDO
          MYJP_ZHK(ISLOT,KTE+1)=MYJP_ZINT(ISLOT,KTE+1)
!
!----------------------------------------------------------------------
!***  CARRY OUT THE VERTICAL DIFFUSION OF
!***  VELOCITY COMPONENTS
!----------------------------------------------------------------------
!
          CALL VDIFV(LMH,DTDIF,UZ0(I,J),VZ0(I,J)                       &
     &              ,AKMS_DENS,MYJP_UK,MYJP_VK,MYJP_AKMK,MYJP_ZHK,MYJP_RHOK &
     &              ,IDS,IDE,JDS,JDE,KDS,KDE                           &
     &              ,IMS,IME,JMS,JME,KMS,KME                           &
     &              ,ITS,ITE,JTS,JTE,KTS,KTE,I,J,NSLOT_A,ISLOT)
!
!----------------------------------------------------------------------
!***
!***  COMPUTE PRIMARY VARIABLE TENDENCIES
!***
          DO K=KTS,KTE
            KFLIP=KTE+1-K
            DUDT=(MYJP_UK(ISLOT,KFLIP)-U(I,K,J))*RDTTURBL
            DVDT=(MYJP_VK(ISLOT,KFLIP)-V(I,K,J))*RDTTURBL
            RUBLTEN(I,K,J)=DUDT
            RVBLTEN(I,K,J)=DVDT
          ENDDO
!
      ENDDO
      ENDDO
!
      ENDDO   ! JB0
!----------------------------------------------------------------------
!
      END SUBROUTINE MYJPBL_COLS
!
!----------------------------------------------------------------------
!XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX
!----------------------------------------------------------------------
                          SUBROUTINE MIXLEN                            &
!----------------------------------------------------------------------
!   ******************************************************************
!   *                                                                *
!   *                   LEVEL 2.5 MIXING LENGTH                      *
!   *                                                                *
!   ******************************************************************
!
     &(LMH,U,V,T,THE,Q,CWM,Q2,Z,GM,GH,EL,PBLH,LPBL,LMXL,CT,MIXHT       &    !PLee(3/07)
     &,IDS,IDE,JDS,JDE,KDS,KDE                                         &
     &,IMS,IME,JMS,JME,KMS,KME                                         &
     &,ITS,ITE,JTS,JTE,KTS,KTE,NSL,ISL)
!----------------------------------------------------------------------
!
!$acc routine seq
      IMPLICIT NONE
      INTEGER,INTENT(IN) :: NSL,ISL
!
!----------------------------------------------------------------------
      INTEGER,INTENT(IN) :: IDS,IDE,JDS,JDE,KDS,KDE                    &
     &                     ,IMS,IME,JMS,JME,KMS,KME                    &
     &                     ,ITS,ITE,JTS,JTE,KTS,KTE
!
      INTEGER,INTENT(IN) :: LMH
!
      INTEGER,INTENT(OUT) :: LMXL,LPBL
!
      REAL,DIMENSION(NSL,KTS:KTE),INTENT(IN) :: CWM,Q,Q2,T,THE,U,V
!
      REAL,DIMENSION(NSL,KTS:KTE+1),INTENT(IN) :: Z
!
      REAL,INTENT(OUT) :: PBLH,MIXHT                                         !PLee (3/07)
!
      REAL,DIMENSION(NSL,KTS:KTE-1),INTENT(OUT) :: EL,GH,GM
!
      REAL,INTENT(INOUT) :: CT
!----------------------------------------------------------------------
!***
!***  LOCAL VARIABLES
!***
      INTEGER :: K,LPBLM
!
      REAL :: A,ADEN,B,BDEN,AUBR,BUBR,BLMX,EL0,ELOQ2X,GHL,GML           &
     &       ,QOL2ST,QOL2UN,QDZL,RDZ,SQ,SREL,SZQ,TEM,THM,VKRMZ
!
!
!
!----------------------------------------------------------------------
!**********************************************************************
!--------------FIND THE HEIGHT OF THE PBL-------------------------------
      LPBL=LMH
!
      DO K=LMH-1,1,-1
        IF(Q2(ISL,K)<=EPSQ2*FH)THEN
          LPBL=K
          GO TO 110
        ENDIF
      ENDDO
!
      LPBL=1
!
!--------------THE HEIGHT OF THE PBL------------------------------------
!
 110  PBLH=Z(ISL,LPBL+1)-Z(ISL,LMH+1)
!
!-----------------------------------------------------------------------
      DO K=KTS,LMH
        MYJL_Q1(ISL,K)=0.
      ENDDO
!
      DO K=1,LMH-1
        MYJL_DTH(ISL,K)=THE(ISL,K)-THE(ISL,K+1)
      ENDDO
!
      DO K=LMH-2,1,-1
        IF(MYJL_DTH(ISL,K)>0..AND.MYJL_DTH(ISL,K+1)<=0.)THEN
          MYJL_DTH(ISL,K)=MYJL_DTH(ISL,K)+CT
          EXIT
        ENDIF
      ENDDO
!
      CT=0.
!----------------------------------------------------------------------
      DO K=KTS,LMH-1
        RDZ=2./(Z(ISL,K)-Z(ISL,K+2))
        GML=((U(ISL,K)-U(ISL,K+1))**2+(V(ISL,K)-V(ISL,K+1))**2)*RDZ*RDZ
        GM(ISL,K)=MAX(GML,EPSGM)
!
        TEM=(T(ISL,K)+T(ISL,K+1))*0.5
        THM=(THE(ISL,K)+THE(ISL,K+1))*0.5
!
        A=THM*P608
        B=(ELOCP/TEM-1.-P608)*THM
!
        GHL=(MYJL_DTH(ISL,K)*((Q(ISL,K)+Q(ISL,K+1)+CWM(ISL,K)+CWM(ISL,K+1))*(0.5*P608)+1.)      &
     &     +(Q(ISL,K)-Q(ISL,K+1)+CWM(ISL,K)-CWM(ISL,K+1))*A                            &
     &     +(CWM(ISL,K)-CWM(ISL,K+1))*B)*RDZ
!
        IF(ABS(GHL)<=EPSGH)GHL=EPSGH
!
        GH(ISL,K)=GHL
      ENDDO
!
!----------------------------------------------------------------------
!***  FIND MAXIMUM MIXING LENGTHS AND THE LEVEL OF THE PBL TOP
!----------------------------------------------------------------------
!
      LMXL=LMH
!
      DO K=KTS,LMH-1
        GML=GM(ISL,K)
        GHL=GH(ISL,K)
!
        IF(GHL>=EPSGH)THEN
          IF(GML/GHL<=REQU)THEN
            MYJL_ELM(ISL,K)=EPSL
            LMXL=K
          ELSE
            AUBR=(AUBM*GML+AUBH*GHL)*GHL
            BUBR= BUBM*GML+BUBH*GHL
            QOL2ST=(-0.5*BUBR+SQRT(BUBR*BUBR*0.25-AUBR*CUBR))*RCUBR
            ELOQ2X=1./QOL2ST
            MYJL_ELM(ISL,K)=MAX(SQRT(ELOQ2X*Q2(ISL,K)),EPSL)
          ENDIF
        ELSE
          ADEN=(ADNM*GML+ADNH*GHL)*GHL
          BDEN= BDNM*GML+BDNH*GHL
          QOL2UN=-0.5*BDEN+SQRT(BDEN*BDEN*0.25-ADEN)
          ELOQ2X=1./(QOL2UN+EPSRU)       ! repsr1/qol2un
          MYJL_ELM(ISL,K)=MAX(SQRT(ELOQ2X*Q2(ISL,K)),EPSL)
        ENDIF
      ENDDO
!
      IF(MYJL_ELM(ISL,LMH-1)==EPSL)LMXL=LMH
!
!----------------------------------------------------------------------
!***  THE HEIGHT OF THE MIXED LAYER
!----------------------------------------------------------------------
!
      BLMX=Z(ISL,LMXL)-Z(ISL,LMH+1)
      MIXHT=BLMX              !PLee (3/07)
!
!----------------------------------------------------------------------
      DO K=LPBL,LMH
        MYJL_Q1(ISL,K)=SQRT(Q2(ISL,K))
      ENDDO
!----------------------------------------------------------------------
      SZQ=0.
      SQ =0.
!
      DO K=KTS,LMH-1
        QDZL=(MYJL_Q1(ISL,K)+MYJL_Q1(ISL,K+1))*(Z(ISL,K+1)-Z(ISL,K+2))
        SZQ=(Z(ISL,K+1)+Z(ISL,K+2)-Z(ISL,LMH+1)-Z(ISL,LMH+1))*QDZL+SZQ
        SQ=QDZL+SQ
      ENDDO
!
!----------------------------------------------------------------------
!***  COMPUTATION OF ASYMPTOTIC L IN BLACKADAR FORMULA
!----------------------------------------------------------------------
!
      EL0=MIN(ALPH*SZQ*0.5/SQ,EL0MAX)
      EL0=MAX(EL0            ,EL0MIN)
!
!----------------------------------------------------------------------
!***  ABOVE THE PBL TOP
!----------------------------------------------------------------------
!
      LPBLM=MAX(LPBL-1,1)
!
      DO K=KTS,LPBLM
        EL(ISL,K)=MIN((Z(ISL,K)-Z(ISL,K+2))*ELFC,MYJL_ELM(ISL,K))
        MYJL_REL(ISL,K)=EL(ISL,K)/MYJL_ELM(ISL,K)
      ENDDO
!
!----------------------------------------------------------------------
!***  INSIDE THE PBL
!----------------------------------------------------------------------
!
      IF(LPBL<LMH)THEN
        DO K=LPBL,LMH-1
          VKRMZ=(Z(ISL,K+1)-Z(ISL,LMH+1))*VKARMAN
          EL(ISL,K)=MIN(VKRMZ/(VKRMZ/EL0+1.),MYJL_ELM(ISL,K))
          MYJL_REL(ISL,K)=EL(ISL,K)/MYJL_ELM(ISL,K)
        ENDDO
      ENDIF
!
      DO K=LPBL+1,LMH-2
        SREL=MIN(((MYJL_REL(ISL,K-1)+MYJL_REL(ISL,K+1))*0.5+MYJL_REL(ISL,K))*0.5,MYJL_REL(ISL,K))
        EL(ISL,K)=MAX(SREL*MYJL_ELM(ISL,K),EPSL)
      ENDDO
!
!----------------------------------------------------------------------
      END SUBROUTINE MIXLEN
!----------------------------------------------------------------------
!XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX
!----------------------------------------------------------------------
                          SUBROUTINE PRODQ2                            &
!----------------------------------------------------------------------
!   ******************************************************************
!   *                                                                *
!   *            LEVEL 2.5 Q2 PRODUCTION/DISSIPATION                 *
!   *                                                                *
!   ******************************************************************
!
     &(LMH,DTTURBL,USTAR,GM,GH,EL,Q2                                   &
     &,IDS,IDE,JDS,JDE,KDS,KDE                                         &
     &,IMS,IME,JMS,JME,KMS,KME                                         &
     &,ITS,ITE,JTS,JTE,KTS,KTE,NSL,ISL)
!----------------------------------------------------------------------
!
!$acc routine seq
      IMPLICIT NONE
      INTEGER,INTENT(IN) :: NSL,ISL
!
!----------------------------------------------------------------------
      INTEGER,INTENT(IN) :: IDS,IDE,JDS,JDE,KDS,KDE                    &
     &                     ,IMS,IME,JMS,JME,KMS,KME                    &
     &                     ,ITS,ITE,JTS,JTE,KTS,KTE
!
      INTEGER,INTENT(IN) :: LMH
!
      REAL,INTENT(IN) :: DTTURBL,USTAR
!
      REAL,DIMENSION(NSL,KTS:KTE-1),INTENT(IN) :: GH,GM
      REAL,DIMENSION(NSL,KTS:KTE-1),INTENT(INOUT) :: EL
!
      REAL,DIMENSION(NSL,KTS:KTE),INTENT(INOUT) :: Q2
!----------------------------------------------------------------------
!***
!***  LOCAL VARIABLES
!***
      INTEGER :: K
!
      REAL :: ADEN,AEQU,ANUM,ARHS,BDEN,BEQU,BNUM,BRHS,CDEN,CRHS        &
     &       ,DLOQ1,ELOQ11,ELOQ12,ELOQ13,ELOQ21,ELOQ22,ELOQ31,ELOQ32   &
     &       ,ELOQ41,ELOQ42,ELOQ51,ELOQ52,ELOQN,EQOL2,GHL,GML          &
     &       ,RDEN1,RDEN2,RHS2,RHSP1,RHSP2,RHST2
!
!----------------------------------------------------------------------
!**********************************************************************
!----------------------------------------------------------------------
!
      main_integration: DO K=1,LMH-1
        GML=GM(ISL,K)
        GHL=GH(ISL,K)
!
!----------------------------------------------------------------------
!***  COEFFICIENTS OF THE EQUILIBRIUM EQUATION
!----------------------------------------------------------------------
!
        AEQU=(AEQM*GML+AEQH*GHL)*GHL
        BEQU= BEQM*GML+BEQH*GHL
!
!----------------------------------------------------------------------
!***  EQUILIBRIUM SOLUTION FOR L/Q
!----------------------------------------------------------------------
!
        EQOL2=-0.5*BEQU+SQRT(BEQU*BEQU*0.25-AEQU)
!
!----------------------------------------------------------------------
!***  IS THERE PRODUCTION/DISSIPATION ?
!----------------------------------------------------------------------
!
        IF((GML+GHL*GHL<=EPSTRB)                                       &
     &   .OR.(GHL>=EPSGH.AND.GML/GHL<=REQU)                            &
     &   .OR.(EQOL2<=EPS2))THEN
!
!----------------------------------------------------------------------
!***  NO TURBULENCE
!----------------------------------------------------------------------
!
          Q2(ISL,K)=EPSQ2
          EL(ISL,K)=EPSL
!----------------------------------------------------------------------
!
        ELSE
!
!----------------------------------------------------------------------
!***  TURBULENCE
!----------------------------------------------------------------------
!----------------------------------------------------------------------
!***  COEFFICIENTS OF THE TERMS IN THE NUMERATOR
!----------------------------------------------------------------------
!
          ANUM=(ANMM*GML+ANMH*GHL)*GHL
          BNUM= BNMM*GML+BNMH*GHL
!
!----------------------------------------------------------------------
!***  COEFFICIENTS OF THE TERMS IN THE DENOMINATOR
!----------------------------------------------------------------------
!
          ADEN=(ADNM*GML+ADNH*GHL)*GHL
          BDEN= BDNM*GML+BDNH*GHL
          CDEN= 1.
!
!----------------------------------------------------------------------
!***  COEFFICIENTS OF THE NUMERATOR OF THE LINEARIZED EQ.
!----------------------------------------------------------------------
!
          ARHS=-(ANUM*BDEN-BNUM*ADEN)*2.
          BRHS=- ANUM*4.
          CRHS=- BNUM*2.
!
!----------------------------------------------------------------------
!***  INITIAL VALUE OF L/Q
!----------------------------------------------------------------------
!
          DLOQ1=EL(ISL,K)/SQRT(Q2(ISL,K))
!
!----------------------------------------------------------------------
!***  FIRST ITERATION FOR L/Q, RHS=0
!----------------------------------------------------------------------
!
          ELOQ21=1./EQOL2
          ELOQ11=SQRT(ELOQ21)
          ELOQ31=ELOQ21*ELOQ11
          ELOQ41=ELOQ21*ELOQ21
          ELOQ51=ELOQ21*ELOQ31
!
!----------------------------------------------------------------------
!***  1./DENOMINATOR
!----------------------------------------------------------------------
!
          RDEN1=1./(ADEN*ELOQ41+BDEN*ELOQ21+CDEN)
!
!----------------------------------------------------------------------
!***  D(RHS)/D(L/Q)
!----------------------------------------------------------------------
!
          RHSP1=(ARHS*ELOQ51+BRHS*ELOQ31+CRHS*ELOQ11)*RDEN1*RDEN1
!
!----------------------------------------------------------------------
!***  FIRST-GUESS SOLUTION
!----------------------------------------------------------------------
!
          ELOQ12=ELOQ11+(DLOQ1-ELOQ11)*EXP(RHSP1*DTTURBL)
          ELOQ12=MAX(ELOQ12,EPS1)
!
!----------------------------------------------------------------------
!***  SECOND ITERATION FOR L/Q
!----------------------------------------------------------------------
!
          ELOQ22=ELOQ12*ELOQ12
          ELOQ32=ELOQ22*ELOQ12
          ELOQ42=ELOQ22*ELOQ22
          ELOQ52=ELOQ22*ELOQ32
!
!----------------------------------------------------------------------
!***  1./DENOMINATOR
!----------------------------------------------------------------------
!
          RDEN2=1./(ADEN*ELOQ42+BDEN*ELOQ22+CDEN)
          RHS2 =-(ANUM*ELOQ42+BNUM*ELOQ22)*RDEN2+RB1
          RHSP2= (ARHS*ELOQ52+BRHS*ELOQ32+CRHS*ELOQ12)*RDEN2*RDEN2
          RHST2=RHS2/RHSP2
!
!----------------------------------------------------------------------
!***  CORRECTED SOLUTION
!----------------------------------------------------------------------
!
          ELOQ13=ELOQ12-RHST2+(RHST2+DLOQ1-ELOQ12)*EXP(RHSP2*DTTURBL)
          ELOQ13=AMAX1(ELOQ13,EPS1)
!
!----------------------------------------------------------------------
!***  TWO ITERATIONS IS ENOUGH IN MOST CASES ...
!----------------------------------------------------------------------
!
          ELOQN=ELOQ13
!
          IF(ELOQN>EPS1)THEN
            Q2(ISL,K)=EL(ISL,K)*EL(ISL,K)/(ELOQN*ELOQN)
            Q2(ISL,K)=AMAX1(Q2(ISL,K),EPSQ2)
            IF(Q2(ISL,K)==EPSQ2)THEN
              EL(ISL,K)=EPSL
            ENDIF
          ELSE
            Q2(ISL,K)=EPSQ2
            EL(ISL,K)=EPSL
          ENDIF
!
!----------------------------------------------------------------------
!***  END OF TURBULENT BRANCH
!----------------------------------------------------------------------
!
        ENDIF
!----------------------------------------------------------------------
!***  END OF PRODUCTION/DISSIPATION LOOP
!----------------------------------------------------------------------
!
      ENDDO main_integration
!
!----------------------------------------------------------------------
!***  LOWER BOUNDARY CONDITION FOR Q2
!----------------------------------------------------------------------
!
      Q2(ISL,LMH)=AMAX1(B1**(2./3.)*USTAR*USTAR,EPSQ2)
!----------------------------------------------------------------------
!
      END SUBROUTINE PRODQ2
!
!----------------------------------------------------------------------
!XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX
!----------------------------------------------------------------------
                           SUBROUTINE DIFCOF                           &
!   ******************************************************************
!   *                                                                *
!   *                LEVEL 2.5 DIFFUSION COEFFICIENTS                *
!   *                                                                *
!   ******************************************************************
     &(LMH,LMXL,GM,GH,EL,T,Q2,Z,AKM,AKH                                &
     &,IDS,IDE,JDS,JDE,KDS,KDE                                         &
     &,IMS,IME,JMS,JME,KMS,KME                                         &
     &,ITS,ITE,JTS,JTE,KTS,KTE,PRINT_DIAG,NSL,ISL)   ! debug
!----------------------------------------------------------------------
!
!$acc routine seq
      IMPLICIT NONE
      INTEGER,INTENT(IN) :: NSL,ISL
!
!----------------------------------------------------------------------
      INTEGER,INTENT(IN) :: IDS,IDE,JDS,JDE,KDS,KDE                    &
     &                     ,IMS,IME,JMS,JME,KMS,KME                    &
     &                     ,ITS,ITE,JTS,JTE,KTS,KTE
!
      INTEGER,INTENT(IN) :: LMH,LMXL
!
      REAL,DIMENSION(NSL,KTS:KTE),INTENT(IN) :: Q2,T
      REAL,DIMENSION(NSL,KTS:KTE-1),INTENT(IN) :: EL,GH,GM
      REAL,DIMENSION(NSL,KTS:KTE+1),INTENT(IN) :: Z
!
      REAL,DIMENSION(NSL,KTS:KTE-1),INTENT(OUT) :: AKH,AKM
!----------------------------------------------------------------------
!***
!***  LOCAL VARIABLES
!***
      INTEGER :: K,KINV
!
      REAL :: ADEN,AKMIN,BDEN,BESH,BESM,CDEN,D2T,ELL,ELOQ2,ELOQ4,ELQDZ &
     &       ,ESH,ESM,GHL,GML,Q1L,RDEN,RDZ
!
!*** Begin debugging
      INTEGER,INTENT(IN) :: PRINT_DIAG
!     REAL :: D2Tmin
!*** End debugging
!
!----------------------------------------------------------------------
!**********************************************************************
!----------------------------------------------------------------------
!
      DO K=1,LMH-1
        ELL=EL(ISL,K)
!
        ELOQ2=ELL*ELL/Q2(ISL,K)
        ELOQ4=ELOQ2*ELOQ2
!
        GML=GM(ISL,K)
        GHL=GH(ISL,K)
!
!----------------------------------------------------------------------
!***  COEFFICIENTS OF THE TERMS IN THE DENOMINATOR
!----------------------------------------------------------------------
!
        ADEN=(ADNM*GML+ADNH*GHL)*GHL
        BDEN= BDNM*GML+BDNH*GHL
        CDEN= 1.
!
!----------------------------------------------------------------------
!***  COEFFICIENTS FOR THE SM DETERMINANT
!----------------------------------------------------------------------
!
        BESM=BSMH*GHL
!
!----------------------------------------------------------------------
!***  COEFFICIENTS FOR THE SH DETERMINANT
!----------------------------------------------------------------------
!
        BESH=BSHM*GML+BSHH*GHL
!
!----------------------------------------------------------------------
!***  1./DENOMINATOR
!----------------------------------------------------------------------
!
        RDEN=1./(ADEN*ELOQ4+BDEN*ELOQ2+CDEN)
!
!----------------------------------------------------------------------
!***  SM AND SH
!----------------------------------------------------------------------
!
        ESM=(BESM*ELOQ2+CESM)*RDEN
        ESH=(BESH*ELOQ2+CESH)*RDEN
!
!----------------------------------------------------------------------
!***  DIFFUSION COEFFICIENTS
!----------------------------------------------------------------------
!
        RDZ=2./(Z(ISL,K)-Z(ISL,K+2))
        Q1L=SQRT(Q2(ISL,K))
        ELQDZ=ELL*Q1L*RDZ
        AKM(ISL,K)=ELQDZ*ESM
        AKH(ISL,K)=ELQDZ*ESH
!----------------------------------------------------------------------
      ENDDO
!----------------------------------------------------------------------
!
!----------------------------------------------------------------------
!***  INVERSIONS
!----------------------------------------------------------------------
!
!     IF(LMXL==LMH)THEN
!       KINV=LMH
!       D2Tmin=0.
!
!       DO K=LMH/2,LMH-1
!         D2T=T(K-1)-2.*T(K)+T(K+1)
!         IF(D2T<D2Tmin)THEN
!           D2Tmin=D2T
!           IF(D2T<0)KINV=K
!         ENDIF
!       ENDDO
!
!       IF(KINV<LMH)THEN
!         DO K=KINV-1,LMH-1
!           RDZ=2./(Z(K)-Z(K+2))
!           AKMIN=0.5*RDZ
!           AKM(K)=MAX(AKM(K),AKMIN)
!           AKH(K)=MAX(AKH(K),AKMIN)
!         ENDDO
!
!*** Begin debugging
!         IF(PRINT_DIAG>0)THEN
!           write(6,"(a,3i3)") '{turb1 lmxl,lmh,kinv=',lmxl,lmh,kinv
!           write(6,"(a,3i3)") '}turb1 lmxl,lmh,kinv=',lmxl,lmh,kinv
!           IF(PRINT_DIAG==1)THEN
!             write(6,"(a)") &
!               '{turb3 k, t, d2t, rdz, z(k), z(k+2), akmin, akh '
!           ELSE
!             write(6,"(a)") &
!               '}turb3 k, t, d2t, rdz, z(k), z(k+2), akmin, akh '
!           ENDIF
!           DO K=LMH-1,KINV-1,-1
!             D2T=T(K-1)-2.*T(K)+T(K+1)
!             RDZ=2./(Z(K)-Z(K+2))
!             AKMIN=0.5*RDZ
!             IF(PRINT_DIAG==1)THEN
!               write(6,"(a,i3,f8.3,2e12.5,2f9.2,2e12.5)") '{turb3 ' &
!               ,k,t(k)-273.15,d2t,rdz,z(k),z(k+2),akmin,akh(k)
!             ELSE
!               write(6,"(a,i3,f8.3,2e12.5,2f9.2,2e12.5)") '}turb3 ' &
!               ,k,t(k)-273.15,d2t,rdz,z(k),z(k+2),akmin,akh(k)
!             ENDIF
!           ENDDO
!         ENDIF     !- IF (print_diag > 0) THEN
!       ENDIF       !- IF(KINV<LMH)THEN
!*** End debugging
!
!     ENDIF
!----------------------------------------------------------------------
!
      END SUBROUTINE DIFCOF
!
!----------------------------------------------------------------------
!XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX
!----------------------------------------------------------------------
                           SUBROUTINE VDIFQ                            &
!   ******************************************************************
!   *                                                                *
!   *               VERTICAL DIFFUSION OF Q2 (TKE)                   *
!   *                                                                *
!   ******************************************************************
     &(LMH,DTDIF,Q2,EL,Z                                               &
     &,IDS,IDE,JDS,JDE,KDS,KDE                                         &
     &,IMS,IME,JMS,JME,KMS,KME                                         &
     &,ITS,ITE,JTS,JTE,KTS,KTE,NSL,ISL)
!----------------------------------------------------------------------
!
!$acc routine seq
      IMPLICIT NONE
      INTEGER,INTENT(IN) :: NSL,ISL
!
!----------------------------------------------------------------------
      INTEGER,INTENT(IN) :: IDS,IDE,JDS,JDE,KDS,KDE                    &
     &                     ,IMS,IME,JMS,JME,KMS,KME                    &
     &                     ,ITS,ITE,JTS,JTE,KTS,KTE
!
      INTEGER,INTENT(IN) :: LMH
!
      REAL,INTENT(IN) :: DTDIF
!
      REAL,DIMENSION(NSL,KTS:KTE-1),INTENT(IN) :: EL
      REAL,DIMENSION(NSL,KTS:KTE+1),INTENT(IN) :: Z
!
      REAL,DIMENSION(NSL,KTS:KTE),INTENT(INOUT) :: Q2
!----------------------------------------------------------------------
!***
!***  LOCAL VARIABLES
!***
      INTEGER :: K
!
      REAL :: ADEN,AKQS,BDEN,BESH,BESM,CDEN,CF,DTOZS,ELL,ELOQ2,ELOQ4   &
     &       ,ELQDZ,ESH,ESM,ESQHF,GHL,GML,Q1L,RDEN,RDZ
!
!----------------------------------------------------------------------
!**********************************************************************
!----------------------------------------------------------------------
!***
!***  VERTICAL TURBULENT DIFFUSION
!***
!----------------------------------------------------------------------
      ESQHF=0.5*ESQ
!
      DO K=KTS,LMH-2
        MYJQ_DTOZ(ISL,K)=(DTDIF+DTDIF)/(Z(ISL,K)-Z(ISL,K+2))
        MYJQ_AKQ(ISL,K)=SQRT((Q2(ISL,K)+Q2(ISL,K+1))*0.5)*(EL(ISL,K)+EL(ISL,K+1))*ESQHF         &
     &        /(Z(ISL,K+1)-Z(ISL,K+2))
        MYJQ_CR(ISL,K)=-MYJQ_DTOZ(ISL,K)*MYJQ_AKQ(ISL,K)
      ENDDO
!
      MYJQ_CM(ISL,1)=MYJQ_DTOZ(ISL,1)*MYJQ_AKQ(ISL,1)+1.
      MYJQ_RSQ2(ISL,1)=Q2(ISL,1)
!
      DO K=KTS+1,LMH-2
        CF=-MYJQ_DTOZ(ISL,K)*MYJQ_AKQ(ISL,K-1)/MYJQ_CM(ISL,K-1)
        MYJQ_CM(ISL,K)=-MYJQ_CR(ISL,K-1)*CF+(MYJQ_AKQ(ISL,K-1)+MYJQ_AKQ(ISL,K))*MYJQ_DTOZ(ISL,K)+1.
        MYJQ_RSQ2(ISL,K)=-MYJQ_RSQ2(ISL,K-1)*CF+Q2(ISL,K)
      ENDDO
!
      DTOZS=(DTDIF+DTDIF)/(Z(ISL,LMH-1)-Z(ISL,LMH+1))
      AKQS=SQRT((Q2(ISL,LMH-1)+Q2(ISL,LMH))*0.5)*(EL(ISL,LMH-1)+ELZ0)*ESQHF        &
     &    /(Z(ISL,LMH)-Z(ISL,LMH+1))
!
      CF=-DTOZS*MYJQ_AKQ(ISL,LMH-2)/MYJQ_CM(ISL,LMH-2)
!
      Q2(ISL,LMH-1)=(DTOZS*AKQS*Q2(ISL,LMH)-MYJQ_RSQ2(ISL,LMH-2)*CF+Q2(ISL,LMH-1))          &
     &        /((MYJQ_AKQ(ISL,LMH-2)+AKQS)*DTOZS-MYJQ_CR(ISL,LMH-2)*CF+1.)
!
      DO K=LMH-2,KTS,-1
        Q2(ISL,K)=(-MYJQ_CR(ISL,K)*Q2(ISL,K+1)+MYJQ_RSQ2(ISL,K))/MYJQ_CM(ISL,K)
      ENDDO
!----------------------------------------------------------------------
!
      END SUBROUTINE VDIFQ
!
!----------------------------------------------------------------------
!XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX
!---------------------------------------------------------------------
      SUBROUTINE VDIFH(DTDIF,LMH,MSS,MSE,LPBL,SZ0                     &
     &                ,RKHS,CLOW,CTS                                  &
     &                ,SPECIES,NSPEC,RKH,ZHK,RHO                      &
     &                ,IDS,IDE,JDS,JDE,KDS,KDE                        &
     &                ,IMS,IME,JMS,JME,KMS,KME                        &
     &                ,ITS,ITE,JTS,JTE,KTS,KTE,I,J,NSL,ISL)
!     ***************************************************************
!     *                                                             *
!     *         VERTICAL DIFFUSION OF MASS VARIABLES                *
!     *                                                             *
!     * Z. JANJIC MODIFIED TO WORK WITH ARBITRARY NUMBER OF SPECIES *
!     * ON 05/17/2008                                               *
!     *                                                             *
!     ***************************************************************
!---------------------------------------------------------------------
!
!$acc routine seq
      IMPLICIT NONE
      INTEGER,INTENT(IN) :: NSL,ISL
!
!---------------------------------------------------------------------
      INTEGER,INTENT(IN) :: IDS,IDE,JDS,JDE,KDS,KDE                    &
     &                     ,IMS,IME,JMS,JME,KMS,KME                    &
     &                     ,ITS,ITE,JTS,JTE,KTS,KTE,I,J
!
      INTEGER,INTENT(IN):: LMH,LPBL,MSS,MSE,NSPEC   !BSF
!
!     REAL,INTENT(IN) :: CHKLOWQ,CT,DTDIF,QZ0,RKHS,THZ0
!
      REAL,INTENT(IN):: DTDIF,RKHS
!
      REAL,DIMENSION(NSL,MSS:MSE),INTENT(IN):: CLOW,CTS,SZ0
!
      REAL,DIMENSION(NSL,KTS:KTE-1),INTENT(IN):: RKH
!
      REAL,DIMENSION(NSL,KTS:KTE  ),INTENT(IN):: RHO
!
      REAL,DIMENSION(NSL,KTS:KTE+1),INTENT(IN):: ZHK
!
      REAL,DIMENSION(NSL,MSS:MSE,KTS:KTE),INTENT(INOUT):: SPECIES

!----------------------------------------------------------------------
!***
!***  LOCAL VARIABLES
!***
      INTEGER:: K,M
!
      REAL:: CF,CMB,CMSB,DTOZL,DTOZS,RCML,RHOK,RKHH,RKHZ,RKSS,RSSB
!
!
!
!----------------------------------------------------------------------
!**********************************************************************
!---PREPARATIONS-------------------------------------------------------
      DO K=KTS,LMH-1
        MYJH_DTOZ(ISL,K)=DTDIF/(ZHK(ISL,K)-ZHK(ISL,K+1))
        MYJH_CR(ISL,K)=-MYJH_DTOZ(ISL,K)*RKH(ISL,K)
        IF(K.LT.LPBL) THEN
          DO M=MSS,NSPEC
            MYJH_RKCT(ISL,M,K)=0.
          ENDDO
        ELSE
          RKHZ=RKH(ISL,K)*(ZHK(ISL,K)-ZHK(ISL,K+2))
          DO M=MSS,NSPEC
            MYJH_RKCT(ISL,M,K)=RKHZ*CTS(ISL,M)*0.5
          ENDDO
        ENDIF
      ENDDO
!---TOP LEVEL----------------------------------------------------------
      RHOK=RHO(ISL,KTS)
      MYJH_CM(ISL,KTS)=MYJH_DTOZ(ISL,KTS)*RKH(ISL,KTS)+RHOK
      DO M=MSS,NSPEC
        MYJH_RSS(ISL,M,KTS)=-MYJH_RKCT(ISL,M,KTS)*MYJH_DTOZ(ISL,KTS)+SPECIES(ISL,M,KTS)*RHOK
      ENDDO
!---INTERMEDIATE LEVELS------------------------------------------------
      DO K=KTS+1,LMH-1
        DTOZL=MYJH_DTOZ(ISL,K)
        CF=-DTOZL*RKH(ISL,K-1)/MYJH_CM(ISL,K-1)
        RHOK=RHO(ISL,K)
        MYJH_CM(ISL,K)=-MYJH_CR(ISL,K-1)*CF+(RKH(ISL,K-1)+RKH(ISL,K))*DTOZL+RHOK
        DO M=MSS,NSPEC
          MYJH_RSS(ISL,M,K)=-MYJH_RSS(ISL,M,K-1)*CF &
                   +(MYJH_RKCT(ISL,M,K-1)-MYJH_RKCT(ISL,M,K))*DTOZL+SPECIES(ISL,M,K)*RHOK
        ENDDO
      ENDDO
!---BOTTOM LEVEL-------------------------------------------------------
      DTOZS=DTDIF/(ZHK(ISL,LMH)-ZHK(ISL,LMH+1))
      RKHH=RKH(ISL,LMH-1)
!
      CF=-DTOZS*RKHH/MYJH_CM(ISL,LMH-1)
      CMB=MYJH_CR(ISL,LMH-1)*CF
      RHOK=RHO(ISL,LMH)
!
      DO M=MSS,NSPEC
        RKSS=RKHS*CLOW(ISL,M)
        CMSB=-CMB+(RKHH+RKSS)*DTOZS+RHOK
        RSSB=-MYJH_RSS(ISL,M,LMH-1)*CF+MYJH_RKCT(ISL,M,LMH-1)*DTOZS+SPECIES(ISL,M,LMH)*RHOK
        SPECIES(ISL,M,LMH)=(DTOZS*RKSS*SZ0(ISL,M)+RSSB)/CMSB
      ENDDO
!---BACKSUBSTITUTION---------------------------------------------------
      DO K=LMH-1,KTS,-1
        RCML=1./MYJH_CM(ISL,K)
        DO M=MSS,NSPEC
          SPECIES(ISL,M,K)=(-MYJH_CR(ISL,K)*SPECIES(ISL,M,K+1)+MYJH_RSS(ISL,M,K))*RCML
        ENDDO
      ENDDO
!----------------------------------------------------------------------
!
      END SUBROUTINE VDIFH
!
!----------------------------------------------------------------------
!XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX
!---------------------------------------------------------------------
      SUBROUTINE VDIFX(DTDIF,LMH,RKHS,CT                              &
                      ,DUST1,DUST2,RKH,Z,RHO                          &
                      ,IDS,IDE,JDS,JDE,KDS,KDE                        &
                      ,IMS,IME,JMS,JME,KMS,KME                        &
                      ,ITS,ITE,JTS,JTE,KTS,KTE)
!     ***************************************************************
!     *                                                             *
!     *         VERTICAL DIFFUSION OF MASS VARIABLES                *
!     *                                                             *
!     ***************************************************************
!---------------------------------------------------------------------
!
      IMPLICIT NONE
!
!---------------------------------------------------------------------
      INTEGER,INTENT(IN) :: IDS,IDE,JDS,JDE,KDS,KDE                    &
                           ,IMS,IME,JMS,JME,KMS,KME                    &
                           ,ITS,ITE,JTS,JTE,KTS,KTE
!
      INTEGER,INTENT(IN) :: LMH
!
      REAL,INTENT(IN) :: CT,DTDIF,RKHS
!
      REAL,DIMENSION(KTS:KTE-1),INTENT(IN) :: RKH
      REAL,DIMENSION(KTS:KTE),INTENT(IN) :: RHO
      REAL,DIMENSION(KTS:KTE+1),INTENT(IN) :: Z
      REAL,DIMENSION(KTS:KTE),INTENT(INOUT) :: DUST1,DUST2
! 
!----------------------------------------------------------------------
!***
!***  LOCAL VARIABLES
!***
      INTEGER :: K
!
      REAL :: CF,CMB,CMDB,CTHF,DTOZL,DTOZS                            &
             ,RCML,RKHH,RSD1B,RSD2B
!
      REAL,DIMENSION(KTS:KTE-1) :: CM,CR,DTOZ,RKCT,RSD1,RSD2
!
!----------------------------------------------------------------------
!**********************************************************************
!----------------------------------------------------------------------
      CTHF=0.5*CT
!
      DO K=KTS,LMH-1
        DTOZ(K)=DTDIF/(Z(K)-Z(K+1))
        CR(K)=-DTOZ(K)*RKH(K)
        RKCT(K)=RKH(K)*(Z(K)-Z(K+2))*CTHF
      ENDDO
!
      CM(KTS)=DTOZ(KTS)*RKH(KTS)+RHO(KTS)
!----------------------------------------------------------------------
      RSD1(KTS)=DUST1(KTS)*RHO(KTS)
      RSD2(KTS)=DUST2(KTS)*RHO(KTS)
!----------------------------------------------------------------------
      DO K=KTS+1,LMH-1
        DTOZL=DTOZ(K)
        CF=-DTOZL*RKH(K-1)/CM(K-1)
        CM(K)=-CR(K-1)*CF+(RKH(K-1)+RKH(K))*DTOZL+RHO(K)
        RSD1(K)=-RSD1(K-1)*CF+DUST1(K)*RHO(K)
        RSD2(K)=-RSD2(K-1)*CF+DUST2(K)*RHO(K)
      ENDDO
!
      DTOZS=DTDIF/(Z(LMH)-Z(LMH+1))
      RKHH=RKH(LMH-1)
!
      CF=-DTOZS*RKHH/CM(LMH-1)
!
      CMB=CR(LMH-1)*CF
      CMDB=-CMB+RKHH*DTOZS+RHO(LMH)
!
      RSD1B=-RSD1(LMH-1)*CF+DUST1(LMH)*RHO(LMH)
      RSD2B=-RSD2(LMH-1)*CF+DUST2(LMH)*RHO(LMH)
!----------------------------------------------------------------------
      DUST1(LMH)=RSD1B/CMDB
      DUST2(LMH)=RSD2B/CMDB
!----------------------------------------------------------------------
      DO K=LMH-1,KTS,-1
        RCML=1./CM(K)
        DUST1(K)=(-CR(K)*DUST1(K+1)+RSD1(K))*RCML
        DUST2(K)=(-CR(K)*DUST2(K+1)+RSD2(K))*RCML
      ENDDO
!----------------------------------------------------------------------
!
      END SUBROUTINE VDIFX

!---------------------------------------------------------------------
!XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX
!---------------------------------------------------------------------
      SUBROUTINE VDIFV(LMH,DTDIF,UZ0,VZ0,RKMS,U,V,RKM,Z,RHO           &
     &                ,IDS,IDE,JDS,JDE,KDS,KDE                        &
     &                ,IMS,IME,JMS,JME,KMS,KME                        &
                      ,ITS,ITE,JTS,JTE,KTS,KTE,I,J,NSL,ISL)
!     ***************************************************************
!     *                                                             *
!     *        VERTICAL DIFFUSION OF VELOCITY COMPONENTS            *
!     *                                                             *
!     ***************************************************************
!---------------------------------------------------------------------
!
!$acc routine seq
      IMPLICIT NONE
      INTEGER,INTENT(IN) :: NSL,ISL
!
!---------------------------------------------------------------------
      INTEGER,INTENT(IN) :: IDS,IDE,JDS,JDE,KDS,KDE                   &
     &                     ,IMS,IME,JMS,JME,KMS,KME                   &
     &                     ,ITS,ITE,JTS,JTE,KTS,KTE,I,J
!
      INTEGER,INTENT(IN) :: LMH
!
      REAL,INTENT(IN) :: RKMS,DTDIF,UZ0,VZ0
!
      REAL,DIMENSION(NSL,KTS:KTE-1),INTENT(IN) :: RKM
      REAL,DIMENSION(NSL,KTS:KTE),INTENT(IN) :: RHO
      REAL,DIMENSION(NSL,KTS:KTE+1),INTENT(IN) :: Z
!
      REAL,DIMENSION(NSL,KTS:KTE),INTENT(INOUT) :: U,V
!----------------------------------------------------------------------
!***
!***  LOCAL VARIABLES
!***
      INTEGER :: K
!
      REAL :: CF,DTOZAK,DTOZL,DTOZS,RCML,RCMVB,RHOK,RKMH
!
!----------------------------------------------------------------------
!**********************************************************************
!----------------------------------------------------------------------
      DO K=1,LMH-1
        MYJV_DTOZ(ISL,K)=DTDIF/(Z(ISL,K)-Z(ISL,K+1))
        MYJV_CR(ISL,K)=-MYJV_DTOZ(ISL,K)*RKM(ISL,K)
      ENDDO
!
      RHOK=RHO(ISL,1)
      MYJV_CM(ISL,1)=MYJV_DTOZ(ISL,1)*RKM(ISL,1)+RHOK
      MYJV_RSU(ISL,1)=U(ISL,1)*RHOK
      MYJV_RSV(ISL,1)=V(ISL,1)*RHOK
!----------------------------------------------------------------------
      DO K=2,LMH-1
        DTOZL=MYJV_DTOZ(ISL,K)
        CF=-DTOZL*RKM(ISL,K-1)/MYJV_CM(ISL,K-1)
        RHOK=RHO(ISL,K)
        MYJV_CM(ISL,K)=-MYJV_CR(ISL,K-1)*CF+(RKM(ISL,K-1)+RKM(ISL,K))*DTOZL+RHOK
        MYJV_RSU(ISL,K)=-MYJV_RSU(ISL,K-1)*CF+U(ISL,K)*RHOK
        MYJV_RSV(ISL,K)=-MYJV_RSV(ISL,K-1)*CF+V(ISL,K)*RHOK
      ENDDO
!----------------------------------------------------------------------
      DTOZS=DTDIF/(Z(ISL,LMH)-Z(ISL,LMH+1))
      RKMH=RKM(ISL,LMH-1)
!
      CF=-DTOZS*RKMH/MYJV_CM(ISL,LMH-1)
      RHOK=RHO(ISL,LMH)
      RCMVB=1./((RKMH+RKMS)*DTOZS-MYJV_CR(ISL,LMH-1)*CF+RHOK)
      DTOZAK=DTOZS*RKMS
!----------------------------------------------------------------------
      U(ISL,LMH)=(DTOZAK*UZ0-MYJV_RSU(ISL,LMH-1)*CF+U(ISL,LMH)*RHOK)*RCMVB
      V(ISL,LMH)=(DTOZAK*VZ0-MYJV_RSV(ISL,LMH-1)*CF+V(ISL,LMH)*RHOK)*RCMVB
!----------------------------------------------------------------------
      DO K=LMH-1,1,-1
        RCML=1./MYJV_CM(ISL,K)
        U(ISL,K)=(-MYJV_CR(ISL,K)*U(ISL,K+1)+MYJV_RSU(ISL,K))*RCML
        V(ISL,K)=(-MYJV_CR(ISL,K)*V(ISL,K+1)+MYJV_RSV(ISL,K))*RCML
      ENDDO
!----------------------------------------------------------------------
!
      END SUBROUTINE VDIFV
!
!-----------------------------------------------------------------------
!
!=======================================================================
      SUBROUTINE MYJPBLINIT(RUBLTEN,RVBLTEN,RTHBLTEN,RQVBLTEN,          &
     &                      TKE_MYJ,EXCH_H,RESTART,ALLOWED_TO_READ,     &
     &                      IDS,IDE,JDS,JDE,KDS,KDE,                    &
     &                      IMS,IME,JMS,JME,KMS,KME,                    &
     &                      ITS,ITE,JTS,JTE,KTS,KTE                 )
!-----------------------------------------------------------------------
      IMPLICIT NONE
!-----------------------------------------------------------------------
      LOGICAL,INTENT(IN) :: ALLOWED_TO_READ,RESTART
      INTEGER,INTENT(IN) :: IDS,IDE,JDS,JDE,KDS,KDE,                    &
     &                      IMS,IME,JMS,JME,KMS,KME,                    &
     &                      ITS,ITE,JTS,JTE,KTS,KTE

      REAL,DIMENSION(IMS:IME,KMS:KME,JMS:JME),INTENT(OUT) ::    EXCH_H, &
     &                                                         RUBLTEN, &
     &                                                         RVBLTEN, &
     &                                                        RTHBLTEN, &
     &                                                        RQVBLTEN, &
     &                                                         TKE_MYJ
      INTEGER :: I,J,K,ITF,JTF,KTF
!-----------------------------------------------------------------------
!-----------------------------------------------------------------------

      JTF=MIN0(JTE,JDE-1)
      KTF=MIN0(KTE,KDE-1)
      ITF=MIN0(ITE,IDE-1)

      IF(.NOT.RESTART)THEN
        DO J=JTS,JTF
        DO K=KTS,KTF
        DO I=ITS,ITF
          TKE_MYJ(I,K,J)=EPSQ2
          RUBLTEN(I,K,J)=0.
          RVBLTEN(I,K,J)=0.
          RTHBLTEN(I,K,J)=0.
          RQVBLTEN(I,K,J)=0.
          EXCH_H(I,K,J)=0.
        ENDDO
        ENDDO
        ENDDO
      ENDIF

      END SUBROUTINE MYJPBLINIT
!-----------------------------------------------------------------------
!
      END MODULE MODULE_BL_MYJPBL
!
!-----------------------------------------------------------------------
