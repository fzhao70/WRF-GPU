!WRF:MODEL_LAYER:PHYSICS
!

! THIS MODULE CONTAINS THE TWO-MOMENT MICROPHYSICS CODE DESCRIBED BY
!     MORRISON ET AL. (2009, MWR)

! CHANGES FOR V3.2, RELATIVE TO MOST RECENT (BUG-FIX) CODE FOR V3.1

! 1) ADDED ACCELERATED MELTING OF GRAUPEL/SNOW DUE TO COLLISION WITH RAIN, FOLLOWING LIN ET AL. (1983)
! 2) INCREASED MINIMUM LAMBDA FOR RAIN, AND ADDED RAIN DROP BREAKUP FOLLOWING MODIFIED VERSION
!     OF VERLINDE AND COTTON (1993)
! 3) CHANGE MINIMUM ALLOWED MIXING RATIOS IN DRY CONDITIONS (RH < 90%), THIS IMPROVES RADAR REFLECTIIVITY
!     IN LOW REFLECTIVITY REGIONS
! 4) BUG FIX TO MAXIMUM ALLOWED PARTICLE FALLSPEEDS AS A FUNCTION OF AIR DENSITY
! 5) BUG FIX TO CALCULATION OF LIQUID WATER SATURATION VAPOR PRESSURE (CHANGE IS VERY MINOR)
! 6) INCLUDE WRF CONSTANTS PER SUGGESTION OF JIMY

! bug fix, 5/12/10
! 7) bug fix for saturation vapor pressure in low pressure, to avoid division by zero
! 8) include 'EP2' WRF constant for saturation mixing ratio calculation, instead of hardwire constant

! CHANGES FOR V3.3
! 1) MODIFICATION FOR COUPLING WITH WRF-CHEM (PREDICTED DROPLET NUMBER CONCENTRATION) AS AN OPTION
! 2) MODIFY FALLSPEED BELOW THE LOWEST LEVEL OF PRECIPITATION, WHICH PREVENTS
!      POTENTIAL FOR SPURIOUS ACCUMULATION OF PRECIPITATION DURING SUB-STEPPING FOR SEDIMENTATION
! 3) BUG FIX TO LATENT HEAT RELEASE DUE TO COLLISIONS OF CLOUD ICE WITH RAIN
! 4) CLEAN UP OF COMMENTS IN THE CODE
    
! additional minor bug fixes and small changes, 5/30/2011
! minor revisions by A. Ackerman April 2011:
! 1) replaced kinematic with dynamic viscosity 
! 2) replaced scaling by air density for cloud droplet sedimentation
!    with viscosity-dependent Stokes expression
! 3) use Ikawa and Saito (1991) air-density scaling for cloud ice
! 4) corrected typo in 2nd digit of ventilation constant F2R

! additional fixes:
! 5) TEMPERATURE FOR ACCELERATED MELTING DUE TO COLLIIONS OF SNOW AND GRAUPEL
!    WITH RAIN SHOULD USE CELSIUS, NOT KELVIN (BUG REPORTED BY K. VAN WEVERBERG)
! 6) NPRACS IS NOT SUBTRACTED FROM SNOW NUMBER CONCENTRATION, SINCE
!    DECREASE IN SNOW NUMBER IS ALREADY ACCOUNTED FOR BY NSMLTS 
! 7) fix for switch for running w/o graupel/hail (cloud ice and snow only)

! hm bug fix 3/16/12

! 1) very minor change to limits on autoconversion source of rain number when cloud water is depleted

! WRFV3.5
! hm/A. Ackerman bug fix 11/08/12

! 1) for accelerated melting from collisions, should use rain mass collected by snow, not snow mass 
!    collected by rain
! 2) minor changes to some comments
! 3) reduction of maximum-allowed ice concentration from 10 cm-3 to 0.3
!    cm-3. This was done to address the problem of excessive and persistent
!    anvil cirrus produced by the scheme.

! CHANGES FOR WRFV3.5.1
! 1) added output for snow+cloud ice and graupel time step and accumulated
!    surface precipitation
! 2) bug fix to option w/o graupel/hail (IGRAUP = 1), include PRACI, PGSACW,
!    and PGRACS as sources for snow instead of graupel/hail, bug reported by
!    Hailong Wang (PNNL)
! 3) very minor fix to immersion freezing rate formulation (negligible impact)
! 4) clarifications to code comments
! 5) minor change to shedding of rain, remove limit so that the number of 
!    collected drops can smaller than number of shed drops
! 6) change of specific heat of liquid water from 4218 to 4187 J/kg/K

! CHANGES FOR WRFV3.6.1
! 1) minor bug fix to melting of snow and graupel, an extra factor of air density (RHO) was removed
!    from the calculation of PSMLT and PGMLT
! 2) redundant initialization of PSMLT (non answer-changing)

! CHANGES FOR WRFV3.8.1
! 1) changes and cleanup of code comments
! 2) correction to universal gas constant (very small change)

! CHANGES FOR WRFV4.3
! 1) fix to saturation vapor pressure polysvp to work at T < -80 C
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!

! THIS SCHEME IS A BULK DOUBLE-MOMENT SCHEME THAT PREDICTS MIXING
! RATIOS AND NUMBER CONCENTRATIONS OF FIVE HYDROMETEOR SPECIES:
! CLOUD DROPLETS, CLOUD (SMALL) ICE, RAIN, SNOW, AND GRAUPEL/HAIL.

MODULE MODULE_MP_MORR_TWO_MOMENT
   USE     module_wrf_error
   USE module_mp_radar

!  USE WRF PHYSICS CONSTANTS
  use module_model_constants, ONLY: CP, G, R => r_d, RV => r_v, EP_2

!  USE module_state_description

   IMPLICIT NONE

   REAL, PARAMETER :: PI = 3.1415926535897932384626434
   REAL, PARAMETER :: xxx = 0.9189385332046727417803297

   PUBLIC  ::  MP_MORR_TWO_MOMENT
   PUBLIC  ::  POLYSVP

   PRIVATE :: GAMMA, DERF1
   PRIVATE :: PI, xxx
   PRIVATE :: MORR_TWO_MOMENT_MICRO
   PRIVATE :: MORR_TWO_MOMENT_MICRO_DEV
   PRIVATE :: morr_ws_alloc

!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
! SWITCHES FOR MICROPHYSICS SCHEME
! IACT = 1, USE POWER-LAW CCN SPECTRA, NCCN = CS^K
! IACT = 2, USE LOGNORMAL AEROSOL SIZE DIST TO DERIVE CCN SPECTRA
! IACT = 3, ACTIVATION CALCULATED IN MODULE_MIXACTIVATE

     INTEGER, PRIVATE ::  IACT

! INUM = 0, PREDICT DROPLET CONCENTRATION
! INUM = 1, ASSUME CONSTANT DROPLET CONCENTRATION   
! !!!NOTE: PREDICTED DROPLET CONCENTRATION NOT AVAILABLE IN THIS VERSION
! CONTACT HUGH MORRISON (morrison@ucar.edu) FOR FURTHER INFORMATION

     INTEGER, PRIVATE ::  INUM

! FOR INUM = 1, SET CONSTANT DROPLET CONCENTRATION (CM-3)
     REAL, PRIVATE ::      NDCNST

! SWITCH FOR LIQUID-ONLY RUN
! ILIQ = 0, INCLUDE ICE
! ILIQ = 1, LIQUID ONLY, NO ICE

     INTEGER, PRIVATE ::  ILIQ

! SWITCH FOR ICE NUCLEATION
! INUC = 0, USE FORMULA FROM RASMUSSEN ET AL. 2002 (MID-LATITUDE)
!      = 1, USE MPACE OBSERVATIONS

     INTEGER, PRIVATE ::  INUC

! IBASE = 1, NEGLECT DROPLET ACTIVATION AT LATERAL CLOUD EDGES DUE TO 
!             UNRESOLVED ENTRAINMENT AND MIXING, ACTIVATE
!             AT CLOUD BASE OR IN REGION WITH LITTLE CLOUD WATER USING 
!             NON-EQULIBRIUM SUPERSATURATION, 
!             IN CLOUD INTERIOR ACTIVATE USING EQUILIBRIUM SUPERSATURATION
! IBASE = 2, ASSUME DROPLET ACTIVATION AT LATERAL CLOUD EDGES DUE TO 
!             UNRESOLVED ENTRAINMENT AND MIXING DOMINATES,
!             ACTIVATE DROPLETS EVERYWHERE IN THE CLOUD USING NON-EQUILIBRIUM
!             SUPERSATURATION, BASED ON THE 
!             LOCAL SUB-GRID AND/OR GRID-SCALE VERTICAL VELOCITY 
!             AT THE GRID POINT

! NOTE: ONLY USED FOR PREDICTED DROPLET CONCENTRATION (INUM = 0) IN NON-WRF-CHEM VERSION OF CODE

     INTEGER, PRIVATE ::  IBASE

! INCLUDE SUB-GRID VERTICAL VELOCITY IN DROPLET ACTIVATION
! ISUB = 0, INCLUDE SUB-GRID W (RECOMMENDED FOR LOWER RESOLUTION)
! ISUB = 1, EXCLUDE SUB-GRID W, ONLY USE GRID-SCALE W

! NOTE: ONLY USED FOR PREDICTED DROPLET CONCENTRATION (INUM = 0) IN NON-WRF-CHEM VERSION OF CODE

     INTEGER, PRIVATE ::  ISUB      

! SWITCH FOR GRAUPEL/NO GRAUPEL
! IGRAUP = 0, INCLUDE GRAUPEL
! IGRAUP = 1, NO GRAUPEL

     INTEGER, PRIVATE ::  IGRAUP

! HM ADDED NEW OPTION FOR HAIL
! SWITCH FOR HAIL/GRAUPEL
! IHAIL = 0, DENSE PRECIPITATING ICE IS GRAUPEL
! IHAIL = 1, DENSE PRECIPITATING GICE IS HAIL

     INTEGER, PRIVATE ::  IHAIL

! CLOUD MICROPHYSICS CONSTANTS

     REAL, PRIVATE ::      AI,AC,AS,AR,AG ! 'A' PARAMETER IN FALLSPEED-DIAM RELATIONSHIP
     REAL, PRIVATE ::      BI,BC,BS,BR,BG ! 'B' PARAMETER IN FALLSPEED-DIAM RELATIONSHIP
!     REAL, PRIVATE ::      R           ! GAS CONSTANT FOR AIR
!     REAL, PRIVATE ::      RV          ! GAS CONSTANT FOR WATER VAPOR
!     REAL, PRIVATE ::      CP          ! SPECIFIC HEAT AT CONSTANT PRESSURE FOR DRY AIR
     REAL, PRIVATE ::      RHOSU       ! STANDARD AIR DENSITY AT 850 MB
     REAL, PRIVATE ::      RHOW        ! DENSITY OF LIQUID WATER
     REAL, PRIVATE ::      RHOI        ! BULK DENSITY OF CLOUD ICE
     REAL, PRIVATE ::      RHOSN       ! BULK DENSITY OF SNOW
     REAL, PRIVATE ::      RHOG        ! BULK DENSITY OF GRAUPEL
     REAL, PRIVATE ::      AIMM        ! PARAMETER IN BIGG IMMERSION FREEZING
     REAL, PRIVATE ::      BIMM        ! PARAMETER IN BIGG IMMERSION FREEZING
     REAL, PRIVATE ::      ECR         ! COLLECTION EFFICIENCY BETWEEN DROPLETS/RAIN AND SNOW/RAIN
     REAL, PRIVATE ::      DCS         ! THRESHOLD SIZE FOR CLOUD ICE AUTOCONVERSION
     REAL, PRIVATE ::      MI0         ! INITIAL SIZE OF NUCLEATED CRYSTAL
     REAL, PRIVATE ::      MG0         ! MASS OF EMBRYO GRAUPEL
     REAL, PRIVATE ::      F1S         ! VENTILATION PARAMETER FOR SNOW
     REAL, PRIVATE ::      F2S         ! VENTILATION PARAMETER FOR SNOW
     REAL, PRIVATE ::      F1R         ! VENTILATION PARAMETER FOR RAIN
     REAL, PRIVATE ::      F2R         ! VENTILATION PARAMETER FOR RAIN
!     REAL, PRIVATE ::      G           ! GRAVITATIONAL ACCELERATION
     REAL, PRIVATE ::      QSMALL      ! SMALLEST ALLOWED HYDROMETEOR MIXING RATIO
     REAL, PRIVATE ::      CI,DI,CS,DS,CG,DG ! SIZE DISTRIBUTION PARAMETERS FOR CLOUD ICE, SNOW, GRAUPEL
     REAL, PRIVATE ::      EII         ! COLLECTION EFFICIENCY, ICE-ICE COLLISIONS
     REAL, PRIVATE ::      ECI         ! COLLECTION EFFICIENCY, ICE-DROPLET COLLISIONS
     REAL, PRIVATE ::      RIN     ! RADIUS OF CONTACT NUCLEI (M)
! hm, add for V3.2
     REAL, PRIVATE ::      CPW     ! SPECIFIC HEAT OF LIQUID WATER

! CCN SPECTRA FOR IACT = 1

     REAL, PRIVATE ::      C1     ! 'C' IN NCCN = CS^K (CM-3)
     REAL, PRIVATE ::      K1     ! 'K' IN NCCN = CS^K

! AEROSOL PARAMETERS FOR IACT = 2

     REAL, PRIVATE ::      MW      ! MOLECULAR WEIGHT WATER (KG/MOL)
     REAL, PRIVATE ::      OSM     ! OSMOTIC COEFFICIENT
     REAL, PRIVATE ::      VI      ! NUMBER OF ION DISSOCIATED IN SOLUTION
     REAL, PRIVATE ::      EPSM    ! AEROSOL SOLUBLE FRACTION
     REAL, PRIVATE ::      RHOA    ! AEROSOL BULK DENSITY (KG/M3)
     REAL, PRIVATE ::      MAP     ! MOLECULAR WEIGHT AEROSOL (KG/MOL)
     REAL, PRIVATE ::      MA      ! MOLECULAR WEIGHT OF 'AIR' (KG/MOL)
     REAL, PRIVATE ::      RR      ! UNIVERSAL GAS CONSTANT
     REAL, PRIVATE ::      BACT    ! ACTIVATION PARAMETER
     REAL, PRIVATE ::      RM1     ! GEOMETRIC MEAN RADIUS, MODE 1 (M)
     REAL, PRIVATE ::      RM2     ! GEOMETRIC MEAN RADIUS, MODE 2 (M)
     REAL, PRIVATE ::      NANEW1  ! TOTAL AEROSOL CONCENTRATION, MODE 1 (M^-3)
     REAL, PRIVATE ::      NANEW2  ! TOTAL AEROSOL CONCENTRATION, MODE 2 (M^-3)
     REAL, PRIVATE ::      SIG1    ! STANDARD DEVIATION OF AEROSOL S.D., MODE 1
     REAL, PRIVATE ::      SIG2    ! STANDARD DEVIATION OF AEROSOL S.D., MODE 2
     REAL, PRIVATE ::      F11     ! CORRECTION FACTOR FOR ACTIVATION, MODE 1
     REAL, PRIVATE ::      F12     ! CORRECTION FACTOR FOR ACTIVATION, MODE 1
     REAL, PRIVATE ::      F21     ! CORRECTION FACTOR FOR ACTIVATION, MODE 2
     REAL, PRIVATE ::      F22     ! CORRECTION FACTOR FOR ACTIVATION, MODE 2     
     REAL, PRIVATE ::      MMULT   ! MASS OF SPLINTERED ICE PARTICLE
     REAL, PRIVATE ::      LAMMAXI,LAMMINI,LAMMAXR,LAMMINR,LAMMAXS,LAMMINS,LAMMAXG,LAMMING

! CONSTANTS TO IMPROVE EFFICIENCY

     REAL, PRIVATE :: CONS1,CONS2,CONS3,CONS4,CONS5,CONS6,CONS7,CONS8,CONS9,CONS10
     REAL, PRIVATE :: CONS11,CONS12,CONS13,CONS14,CONS15,CONS16,CONS17,CONS18,CONS19,CONS20
     REAL, PRIVATE :: CONS21,CONS22,CONS23,CONS24,CONS25,CONS26,CONS27,CONS28,CONS29,CONS30
     REAL, PRIVATE :: CONS31,CONS32,CONS33,CONS34,CONS35,CONS36,CONS37,CONS38,CONS39,CONS40
     REAL, PRIVATE :: CONS41


!+---+-----------------------------------------------------------------+
! PER-COLUMN WORK POOL (PHASE 58). EVERY KTS:KTE ARRAY OF MORR_TWO_MOMENT_MICRO
! IS ROW ISLOT OF A MODULE ARRAY MW_<NAME>(NSLOT,KTS:KTE) (SLOT-FIRST LAYOUT);
! THE 1-D ARRAYS OF MP_MORR_TWO_MOMENT USE THE ROW OF THE ASSOCIATED MICRO DUMMY.
! MORR_NSLOT_MAX (CPP, DEFAULT 32768) IS THE SLOT LIMIT. THE FORTRAN NAME
! morr_nslot_max MUST STAY LOWER CASE: CPP WOULD REPLACE THE UPPER-CASE SPELLING.
#ifndef MORR_NSLOT_MAX
#define MORR_NSLOT_MAX 69120
#endif
     INTEGER, PARAMETER, PRIVATE :: morr_nslot_max = MORR_NSLOT_MAX
     INTEGER, PRIVATE, SAVE :: morr_ws_nslot = 0, morr_ws_kts = 0, morr_ws_kte = -1
! PHASE 58 TUNE PERM: COLUMN ORDER OF THE DEVICE PATH (HEAVY COLUMNS FIRST), AS THOMPSON thom_key/thom_perm
     INTEGER, ALLOCATABLE, PRIVATE, SAVE :: morr_key(:), morr_perm(:)
! THE ORDER IS RECOMPUTED EVERY morr_perm_every-TH CALL AND WHENEVER THE COLUMN COUNT CHANGES (morr_perm_n = COUNT
! THE STORED ORDER WAS MADE FOR). AN OLDER ORDER IS STILL A PERMUTATION OF 1..NCOL: ONLY THE SPEED DEPENDS ON IT.
     INTEGER, PRIVATE, SAVE :: morr_ncall = 0, morr_perm_n = -1
     INTEGER, PARAMETER, PRIVATE :: morr_perm_every = 8
!$acc declare create(morr_key, morr_perm)
! PHASE 58: WHAT THE DEVICE KERNELS OF ONE BATCH PASS TO EACH OTHER PER POOL SLOT (WRITTEN AND READ ON THE DEVICE
! ONLY, WITHIN THE SAME BATCH): morr_l1(SLOT,LEVEL) RESULT FLAGS OF THE FIRST K LOOP; morr_kt TOP LEVEL KTOP1;
! morr_ks(SLOT,SPECIES) FLUX TOPS; morr_ns NUMBER OF SUBSTEPS (0 NONE, -1 DONE IN THE PREPARATION CALL);
! morr_pf(SLOT,SUBSTEP,SPECIES) LOWEST-LEVEL MASS FLUX (FOR morr_ns = -1: THE FOUR PRECIPITATION SUMS IN (,1:4,1)).
! COLUMNS WITH MORE THAN morr_nsmax SUBSTEPS DO THEM IN THE PREPARATION CALL.
     INTEGER, PARAMETER, PRIVATE :: morr_nsmax = 48
     INTEGER, ALLOCATABLE, PRIVATE, SAVE :: morr_ns(:), morr_kt(:), morr_ks(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: morr_pf(:,:,:)
!$acc declare create(morr_ns, morr_kt, morr_ks, morr_pf)
     INTEGER, ALLOCATABLE, PRIVATE, SAVE :: morr_l1(:,:)
!$acc declare create(morr_l1)

! NOTE: ONE POOL PER PROCESS. MP_MORR_TWO_MOMENT IS NOT SAFE FOR CONCURRENT CALLS ON SEVERAL OPENMP TILES
! (THE BUILD HAS OPENMP OFF; THOMPSON USES THE SAME PATTERN).
! GROUP 1: MORR_TWO_MOMENT_MICRO DUMMY ARRAYS (SHARED WITH MP_MORR_TWO_MOMENT)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qc3dten(:,:)    ! CLOUD WATER MIXING RATIO TENDENCY (KG/KG/S)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qi3dten(:,:)    ! CLOUD ICE MIXING RATIO TENDENCY (KG/KG/S)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qni3dten(:,:)   ! SNOW MIXING RATIO TENDENCY (KG/KG/S)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qr3dten(:,:)    ! RAIN MIXING RATIO TENDENCY (KG/KG/S)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_ni3dten(:,:)    ! CLOUD ICE NUMBER CONCENTRATION (1/KG/S)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_ns3dten(:,:)    ! SNOW NUMBER CONCENTRATION (1/KG/S)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nr3dten(:,:)    ! RAIN NUMBER CONCENTRATION (1/KG/S)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qc3d(:,:)       ! CLOUD WATER MIXING RATIO (KG/KG)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qi3d(:,:)       ! CLOUD ICE MIXING RATIO (KG/KG)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qni3d(:,:)      ! SNOW MIXING RATIO (KG/KG)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qr3d(:,:)       ! RAIN MIXING RATIO (KG/KG)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_ni3d(:,:)       ! CLOUD ICE NUMBER CONCENTRATION (1/KG)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_ns3d(:,:)       ! SNOW NUMBER CONCENTRATION (1/KG)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nr3d(:,:)       ! RAIN NUMBER CONCENTRATION (1/KG)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_t3dten(:,:)     ! TEMPERATURE TENDENCY (K/S)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qv3dten(:,:)    ! WATER VAPOR MIXING RATIO TENDENCY (KG/KG/S)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_t3d(:,:)        ! TEMPERATURE (K)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qv3d(:,:)       ! WATER VAPOR MIXING RATIO (KG/KG)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_pres(:,:)       ! ATMOSPHERIC PRESSURE (PA)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_dzq(:,:)        ! DIFFERENCE IN HEIGHT ACROSS LEVEL (m)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_w3d(:,:)        ! GRID-SCALE VERTICAL VELOCITY (M/S)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_wvar(:,:)       ! SUB-GRID VERTICAL VELOCITY (M/S)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_effc(:,:)       ! DROPLET EFFECTIVE RADIUS (MICRON)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_effi(:,:)       ! CLOUD ICE EFFECTIVE RADIUS (MICRON)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_effs(:,:)       ! SNOW EFFECTIVE RADIUS (MICRON)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_effr(:,:)       ! RAIN EFFECTIVE RADIUS (MICRON)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qg3dten(:,:)    ! GRAUPEL MIX RATIO TENDENCY (KG/KG/S)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_ng3dten(:,:)    ! GRAUPEL NUMB CONC TENDENCY (1/KG/S)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qg3d(:,:)       ! GRAUPEL MIX RATIO (KG/KG)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_ng3d(:,:)       ! GRAUPEL NUMBER CONC (1/KG)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_effg(:,:)       ! GRAUPEL EFFECTIVE RADIUS (MICRON)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qrcu1d(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qscu1d(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qicu1d(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qgsten(:,:)     ! GRAUPEL SED TEND (KG/KG/S)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qrsten(:,:)     ! RAIN SED TEND (KG/KG/S)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qisten(:,:)     ! CLOUD ICE SED TEND (KG/KG/S)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qnisten(:,:)    ! SNOW SED TEND (KG/KG/S)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qcsten(:,:)     ! CLOUD WAT SED TEND (KG/KG/S)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nc3d(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nc3dten(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_c2prec(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_csed(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_ised(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_ssed(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_gsed(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_rsed(:,:)
!$acc declare create( &
!$acc& mw_qc3dten, mw_qi3dten, mw_qni3dten, mw_qr3dten, mw_ni3dten, mw_ns3dten, mw_nr3dten, mw_qc3d, mw_qi3d, &
!$acc& mw_qni3d, mw_qr3d, mw_ni3d, mw_ns3d, mw_nr3d, mw_t3dten, mw_qv3dten, mw_t3d, mw_qv3d, mw_pres, mw_dzq, &
!$acc& mw_w3d, mw_wvar, mw_effc, mw_effi, mw_effs, mw_effr, mw_qg3dten, mw_ng3dten, mw_qg3d, mw_ng3d, mw_effg, &
!$acc& mw_qrcu1d, mw_qscu1d, mw_qicu1d, mw_qgsten, mw_qrsten, mw_qisten, mw_qnisten, mw_qcsten, mw_nc3d, mw_nc3dten, &
!$acc& mw_c2prec, mw_csed, mw_ised, mw_ssed, mw_gsed, mw_rsed)

! GROUP 2: MORR_TWO_MOMENT_MICRO LOCAL WORK ARRAYS
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_lamc(:,:)       ! SLOPE PARAMETER FOR DROPLETS (M-1)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_lami(:,:)       ! SLOPE PARAMETER FOR CLOUD ICE (M-1)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_lams(:,:)       ! SLOPE PARAMETER FOR SNOW (M-1)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_lamr(:,:)       ! SLOPE PARAMETER FOR RAIN (M-1)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_lamg(:,:)       ! SLOPE PARAMETER FOR GRAUPEL (M-1)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_cdist1(:,:)     ! PSD PARAMETER FOR DROPLETS
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_n0i(:,:)        ! INTERCEPT PARAMETER FOR CLOUD ICE (KG-1 M-1)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_n0s(:,:)        ! INTERCEPT PARAMETER FOR SNOW (KG-1 M-1)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_n0rr(:,:)       ! INTERCEPT PARAMETER FOR RAIN (KG-1 M-1)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_n0g(:,:)        ! INTERCEPT PARAMETER FOR GRAUPEL (KG-1 M-1)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_pgam(:,:)       ! SPECTRAL SHAPE PARAMETER FOR DROPLETS
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nsubc(:,:)      ! LOSS OF NC DURING EVAP
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nsubi(:,:)      ! LOSS OF NI DURING SUB.
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nsubs(:,:)      ! LOSS OF NS DURING SUB.
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nsubr(:,:)      ! LOSS OF NR DURING EVAP
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_prd(:,:)        ! DEP CLOUD ICE
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_pre(:,:)        ! EVAP OF RAIN
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_prds(:,:)       ! DEP SNOW
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nnuccc(:,:)     ! CHANGE N DUE TO CONTACT FREEZ DROPLETS
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_mnuccc(:,:)     ! CHANGE Q DUE TO CONTACT FREEZ DROPLETS
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_pra(:,:)        ! ACCRETION DROPLETS BY RAIN
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_prc(:,:)        ! AUTOCONVERSION DROPLETS
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_pcc(:,:)        ! COND/EVAP DROPLETS
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nnuccd(:,:)     ! CHANGE N FREEZING AEROSOL (PRIM ICE NUCLEATION)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_mnuccd(:,:)     ! CHANGE Q FREEZING AEROSOL (PRIM ICE NUCLEATION)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_mnuccr(:,:)     ! CHANGE Q DUE TO CONTACT FREEZ RAIN
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nnuccr(:,:)     ! CHANGE N DUE TO CONTACT FREEZ RAIN
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_npra(:,:)       ! CHANGE IN N DUE TO DROPLET ACC BY RAIN
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nragg(:,:)      ! SELF-COLLECTION/BREAKUP OF RAIN
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nsagg(:,:)      ! SELF-COLLECTION OF SNOW
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nprc(:,:)       ! CHANGE NC AUTOCONVERSION DROPLETS
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nprc1(:,:)      ! CHANGE NR AUTOCONVERSION DROPLETS
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_prai(:,:)       ! CHANGE Q ACCRETION CLOUD ICE BY SNOW
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_prci(:,:)       ! CHANGE Q AUTOCONVERSIN CLOUD ICE TO SNOW
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_psacws(:,:)     ! CHANGE Q DROPLET ACCRETION BY SNOW
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_npsacws(:,:)    ! CHANGE N DROPLET ACCRETION BY SNOW
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_psacwi(:,:)     ! CHANGE Q DROPLET ACCRETION BY CLOUD ICE
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_npsacwi(:,:)    ! CHANGE N DROPLET ACCRETION BY CLOUD ICE
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nprci(:,:)      ! CHANGE N AUTOCONVERSION CLOUD ICE BY SNOW
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nprai(:,:)      ! CHANGE N ACCRETION CLOUD ICE
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nmults(:,:)     ! ICE MULT DUE TO RIMING DROPLETS BY SNOW
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nmultr(:,:)     ! ICE MULT DUE TO RIMING RAIN BY SNOW
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qmults(:,:)     ! CHANGE Q DUE TO ICE MULT DROPLETS/SNOW
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qmultr(:,:)     ! CHANGE Q DUE TO ICE RAIN/SNOW
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_pracs(:,:)      ! CHANGE Q RAIN-SNOW COLLECTION
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_npracs(:,:)     ! CHANGE N RAIN-SNOW COLLECTION
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_pccn(:,:)       ! CHANGE Q DROPLET ACTIVATION
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_psmlt(:,:)      ! CHANGE Q MELTING SNOW TO RAIN
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_evpms(:,:)      ! CHNAGE Q MELTING SNOW EVAPORATING
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nsmlts(:,:)     ! CHANGE N MELTING SNOW
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nsmltr(:,:)     ! CHANGE N MELTING SNOW TO RAIN
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_piacr(:,:)      ! CHANGE QR, ICE-RAIN COLLECTION
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_niacr(:,:)      ! CHANGE N, ICE-RAIN COLLECTION
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_praci(:,:)      ! CHANGE QI, ICE-RAIN COLLECTION
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_piacrs(:,:)     ! CHANGE QR, ICE RAIN COLLISION, ADDED TO SNOW
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_niacrs(:,:)     ! CHANGE N, ICE RAIN COLLISION, ADDED TO SNOW
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_pracis(:,:)     ! CHANGE QI, ICE RAIN COLLISION, ADDED TO SNOW
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_eprd(:,:)       ! SUBLIMATION CLOUD ICE
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_eprds(:,:)      ! SUBLIMATION SNOW
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_pracg(:,:)      ! CHANGE IN Q COLLECTION RAIN BY GRAUPEL
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_psacwg(:,:)     ! CHANGE IN Q COLLECTION DROPLETS BY GRAUPEL
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_pgsacw(:,:)     ! CONVERSION Q TO GRAUPEL DUE TO COLLECTION DROPLETS BY SNOW
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_pgracs(:,:)     ! CONVERSION Q TO GRAUPEL DUE TO COLLECTION RAIN BY SNOW
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_prdg(:,:)       ! DEP OF GRAUPEL
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_eprdg(:,:)      ! SUB OF GRAUPEL
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_evpmg(:,:)      ! CHANGE Q MELTING OF GRAUPEL AND EVAPORATION
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_pgmlt(:,:)      ! CHANGE Q MELTING OF GRAUPEL
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_npracg(:,:)     ! CHANGE N COLLECTION RAIN BY GRAUPEL
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_npsacwg(:,:)    ! CHANGE N COLLECTION DROPLETS BY GRAUPEL
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nscng(:,:)      ! CHANGE N CONVERSION TO GRAUPEL DUE TO COLLECTION DROPLETS BY SNOW
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_ngracs(:,:)     ! CHANGE N CONVERSION TO GRAUPEL DUE TO COLLECTION RAIN BY SNOW
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_ngmltg(:,:)     ! CHANGE N MELTING GRAUPEL
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_ngmltr(:,:)     ! CHANGE N MELTING GRAUPEL TO RAIN
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nsubg(:,:)      ! CHANGE N SUB/DEP OF GRAUPEL
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_psacr(:,:)      ! CONVERSION DUE TO COLL OF SNOW BY RAIN
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nmultg(:,:)     ! ICE MULT DUE TO ACC DROPLETS BY GRAUPEL
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_nmultrg(:,:)    ! ICE MULT DUE TO ACC RAIN BY GRAUPEL
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qmultg(:,:)     ! CHANGE Q DUE TO ICE MULT DROPLETS/GRAUPEL
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qmultrg(:,:)    ! CHANGE Q DUE TO ICE MULT RAIN/GRAUPEL
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_kap(:,:)        ! THERMAL CONDUCTIVITY OF AIR
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_evs(:,:)        ! SATURATION VAPOR PRESSURE
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_eis(:,:)        ! ICE SATURATION VAPOR PRESSURE
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qvs(:,:)        ! SATURATION MIXING RATIO
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qvi(:,:)        ! ICE SATURATION MIXING RATIO
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qvqvs(:,:)      ! SAUTRATION RATIO
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_qvqvsi(:,:)     ! ICE SATURAION RATIO
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_dv(:,:)         ! DIFFUSIVITY OF WATER VAPOR IN AIR
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_xxls(:,:)       ! LATENT HEAT OF SUBLIMATION
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_xxlv(:,:)       ! LATENT HEAT OF VAPORIZATION
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_cpm(:,:)        ! SPECIFIC HEAT AT CONST PRESSURE FOR MOIST AIR
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_mu(:,:)         ! VISCOCITY OF AIR
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_sc(:,:)         ! SCHMIDT NUMBER
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_xlf(:,:)        ! LATENT HEAT OF FREEZING
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_rho(:,:)        ! AIR DENSITY
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_ab(:,:)         ! CORRECTION TO CONDENSATION RATE DUE TO LATENT HEATING
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_abi(:,:)        ! CORRECTION TO DEPOSITION RATE DUE TO LATENT HEATING
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_dap(:,:)        ! DIFFUSIVITY OF AEROSOL
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_dumi(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_dumr(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_dumfni(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_dumg(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_dumfng(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_fr(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_fi(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_fni(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_fg(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_fng(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_faloutr(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_falouti(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_faloutni(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_dumqs(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_dumfns(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_fs(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_fns(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_falouts(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_faloutns(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_faloutg(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_faloutng(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_dumc(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_dumfnc(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_fc(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_faloutc(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_faloutnc(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_fnc(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_dumfnr(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_faloutnr(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_fnr(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_ain(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_arn(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_asn(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_acn(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_agn(:,:)
!$acc declare create( &
!$acc& mw_lamc, mw_lami, mw_lams, mw_lamr, mw_lamg, mw_cdist1, mw_n0i, mw_n0s, mw_n0rr, mw_n0g, mw_pgam, mw_nsubc, &
!$acc& mw_nsubi, mw_nsubs, mw_nsubr, mw_prd, mw_pre, mw_prds, mw_nnuccc, mw_mnuccc, mw_pra, mw_prc, mw_pcc, &
!$acc& mw_nnuccd, mw_mnuccd, mw_mnuccr, mw_nnuccr, mw_npra, mw_nragg, mw_nsagg, mw_nprc, mw_nprc1, mw_prai, mw_prci, &
!$acc& mw_psacws, mw_npsacws, mw_psacwi, mw_npsacwi, mw_nprci, mw_nprai, mw_nmults, mw_nmultr, mw_qmults, mw_qmultr, &
!$acc& mw_pracs, mw_npracs, mw_pccn, mw_psmlt, mw_evpms, mw_nsmlts, mw_nsmltr, mw_piacr, mw_niacr, mw_praci, &
!$acc& mw_piacrs, mw_niacrs, mw_pracis, mw_eprd, mw_eprds, mw_pracg, mw_psacwg, mw_pgsacw, mw_pgracs, mw_prdg, &
!$acc& mw_eprdg, mw_evpmg, mw_pgmlt, mw_npracg, mw_npsacwg, mw_nscng, mw_ngracs, mw_ngmltg, mw_ngmltr, mw_nsubg, &
!$acc& mw_psacr, mw_nmultg, mw_nmultrg, mw_qmultg, mw_qmultrg, mw_kap, mw_evs, mw_eis, mw_qvs, mw_qvi, mw_qvqvs, &
!$acc& mw_qvqvsi, mw_dv, mw_xxls, mw_xxlv, mw_cpm, mw_mu, mw_sc, mw_xlf, mw_rho, mw_ab, mw_abi, mw_dap, mw_dumi, &
!$acc& mw_dumr, mw_dumfni, mw_dumg, mw_dumfng, mw_fr, mw_fi, mw_fni, mw_fg, mw_fng, mw_faloutr, mw_falouti, &
!$acc& mw_faloutni, mw_dumqs, mw_dumfns, mw_fs, mw_fns, mw_falouts, mw_faloutns, mw_faloutg, mw_faloutng, mw_dumc, &
!$acc& mw_dumfnc, mw_fc, mw_faloutc, mw_faloutnc, mw_fnc, mw_dumfnr, mw_faloutnr, mw_fnr, mw_ain, mw_arn, mw_asn, &
!$acc& mw_acn, mw_agn)

! GROUP 3: WRF-CHEM ONLY
#if (WRF_CHEM == 1)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_rainprod(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_evapprod(:,:)
     REAL, ALLOCATABLE, PRIVATE, SAVE :: mw_tqimelt(:,:)    ! melting of cloud ice (tendency)
!$acc declare create( &
!$acc& mw_rainprod, mw_evapprod, mw_tqimelt)
#endif
! MODULE CONSTANTS READ BY THE DEVICE ROUTINES (MICRO, POLYSVP, GAMMA); SET IN MORR_TWO_MOMENT_INIT,
! WHICH PUBLISHES THEM TO THE DEVICE AT ITS END.
!$acc declare create( &
!$acc& IACT, NDCNST, ILIQ, INUC, IGRAUP, AI, AS, AR, AG, BI, BC, BS, BR, BG, RHOSU, RHOW, RHOSN, RHOG, AIMM, BIMM, &
!$acc& DCS, MI0, MG0, F1S, F2S, F1R, F2R, QSMALL, CI, DI, DS, DG, RIN, CPW, NANEW1, NANEW2, MMULT, LAMMAXI, LAMMINI, &
!$acc& LAMMAXR, LAMMINR, LAMMAXS, LAMMINS, LAMMAXG, LAMMING, CONS1, CONS2, CONS3, CONS4, CONS5, CONS6, CONS7, CONS8, &
!$acc& CONS9, CONS10, CONS11, CONS12, CONS13, CONS14, CONS15, CONS16, CONS17, CONS18, CONS19, CONS20, CONS21, &
!$acc& CONS22, CONS23, CONS24, CONS25, CONS26, CONS27, CONS28, CONS29, CONS31, CONS32, CONS34, CONS35, CONS36, &
!$acc& CONS37, CONS38, CONS39, CONS40, CONS41)
!+---+-----------------------------------------------------------------+

CONTAINS

!+---+-----------------------------------------------------------------+
! GROW-ON-DEMAND ALLOCATION OF THE PER-COLUMN POOL (NO-OP WHEN THE SIZE IS UNCHANGED)
      SUBROUTINE morr_ws_alloc(kts, kte, nslot)
      IMPLICIT NONE
      INTEGER, INTENT(IN) :: kts, kte, nslot

      IF (ALLOCATED(mw_qc3dten)) THEN
         IF (morr_ws_kts == kts .AND. morr_ws_kte == kte .AND. morr_ws_nslot >= nslot) RETURN
      ENDIF
      IF (ALLOCATED(mw_qc3dten)) DEALLOCATE(mw_qc3dten)
      IF (ALLOCATED(mw_qi3dten)) DEALLOCATE(mw_qi3dten)
      IF (ALLOCATED(mw_qni3dten)) DEALLOCATE(mw_qni3dten)
      IF (ALLOCATED(mw_qr3dten)) DEALLOCATE(mw_qr3dten)
      IF (ALLOCATED(mw_ni3dten)) DEALLOCATE(mw_ni3dten)
      IF (ALLOCATED(mw_ns3dten)) DEALLOCATE(mw_ns3dten)
      IF (ALLOCATED(mw_nr3dten)) DEALLOCATE(mw_nr3dten)
      IF (ALLOCATED(mw_qc3d)) DEALLOCATE(mw_qc3d)
      IF (ALLOCATED(mw_qi3d)) DEALLOCATE(mw_qi3d)
      IF (ALLOCATED(mw_qni3d)) DEALLOCATE(mw_qni3d)
      IF (ALLOCATED(mw_qr3d)) DEALLOCATE(mw_qr3d)
      IF (ALLOCATED(mw_ni3d)) DEALLOCATE(mw_ni3d)
      IF (ALLOCATED(mw_ns3d)) DEALLOCATE(mw_ns3d)
      IF (ALLOCATED(mw_nr3d)) DEALLOCATE(mw_nr3d)
      IF (ALLOCATED(mw_t3dten)) DEALLOCATE(mw_t3dten)
      IF (ALLOCATED(mw_qv3dten)) DEALLOCATE(mw_qv3dten)
      IF (ALLOCATED(mw_t3d)) DEALLOCATE(mw_t3d)
      IF (ALLOCATED(mw_qv3d)) DEALLOCATE(mw_qv3d)
      IF (ALLOCATED(mw_pres)) DEALLOCATE(mw_pres)
      IF (ALLOCATED(mw_dzq)) DEALLOCATE(mw_dzq)
      IF (ALLOCATED(mw_w3d)) DEALLOCATE(mw_w3d)
      IF (ALLOCATED(mw_wvar)) DEALLOCATE(mw_wvar)
      IF (ALLOCATED(mw_effc)) DEALLOCATE(mw_effc)
      IF (ALLOCATED(mw_effi)) DEALLOCATE(mw_effi)
      IF (ALLOCATED(mw_effs)) DEALLOCATE(mw_effs)
      IF (ALLOCATED(mw_effr)) DEALLOCATE(mw_effr)
      IF (ALLOCATED(mw_qg3dten)) DEALLOCATE(mw_qg3dten)
      IF (ALLOCATED(mw_ng3dten)) DEALLOCATE(mw_ng3dten)
      IF (ALLOCATED(mw_qg3d)) DEALLOCATE(mw_qg3d)
      IF (ALLOCATED(mw_ng3d)) DEALLOCATE(mw_ng3d)
      IF (ALLOCATED(mw_effg)) DEALLOCATE(mw_effg)
      IF (ALLOCATED(mw_qrcu1d)) DEALLOCATE(mw_qrcu1d)
      IF (ALLOCATED(mw_qscu1d)) DEALLOCATE(mw_qscu1d)
      IF (ALLOCATED(mw_qicu1d)) DEALLOCATE(mw_qicu1d)
      IF (ALLOCATED(mw_qgsten)) DEALLOCATE(mw_qgsten)
      IF (ALLOCATED(mw_qrsten)) DEALLOCATE(mw_qrsten)
      IF (ALLOCATED(mw_qisten)) DEALLOCATE(mw_qisten)
      IF (ALLOCATED(mw_qnisten)) DEALLOCATE(mw_qnisten)
      IF (ALLOCATED(mw_qcsten)) DEALLOCATE(mw_qcsten)
      IF (ALLOCATED(mw_nc3d)) DEALLOCATE(mw_nc3d)
      IF (ALLOCATED(mw_nc3dten)) DEALLOCATE(mw_nc3dten)
      IF (ALLOCATED(mw_c2prec)) DEALLOCATE(mw_c2prec)
      IF (ALLOCATED(mw_csed)) DEALLOCATE(mw_csed)
      IF (ALLOCATED(mw_ised)) DEALLOCATE(mw_ised)
      IF (ALLOCATED(mw_ssed)) DEALLOCATE(mw_ssed)
      IF (ALLOCATED(mw_gsed)) DEALLOCATE(mw_gsed)
      IF (ALLOCATED(mw_rsed)) DEALLOCATE(mw_rsed)
      IF (ALLOCATED(mw_lamc)) DEALLOCATE(mw_lamc)
      IF (ALLOCATED(mw_lami)) DEALLOCATE(mw_lami)
      IF (ALLOCATED(mw_lams)) DEALLOCATE(mw_lams)
      IF (ALLOCATED(mw_lamr)) DEALLOCATE(mw_lamr)
      IF (ALLOCATED(mw_lamg)) DEALLOCATE(mw_lamg)
      IF (ALLOCATED(mw_cdist1)) DEALLOCATE(mw_cdist1)
      IF (ALLOCATED(mw_n0i)) DEALLOCATE(mw_n0i)
      IF (ALLOCATED(mw_n0s)) DEALLOCATE(mw_n0s)
      IF (ALLOCATED(mw_n0rr)) DEALLOCATE(mw_n0rr)
      IF (ALLOCATED(mw_n0g)) DEALLOCATE(mw_n0g)
      IF (ALLOCATED(mw_pgam)) DEALLOCATE(mw_pgam)
      IF (ALLOCATED(mw_nsubc)) DEALLOCATE(mw_nsubc)
      IF (ALLOCATED(mw_nsubi)) DEALLOCATE(mw_nsubi)
      IF (ALLOCATED(mw_nsubs)) DEALLOCATE(mw_nsubs)
      IF (ALLOCATED(mw_nsubr)) DEALLOCATE(mw_nsubr)
      IF (ALLOCATED(mw_prd)) DEALLOCATE(mw_prd)
      IF (ALLOCATED(mw_pre)) DEALLOCATE(mw_pre)
      IF (ALLOCATED(mw_prds)) DEALLOCATE(mw_prds)
      IF (ALLOCATED(mw_nnuccc)) DEALLOCATE(mw_nnuccc)
      IF (ALLOCATED(mw_mnuccc)) DEALLOCATE(mw_mnuccc)
      IF (ALLOCATED(mw_pra)) DEALLOCATE(mw_pra)
      IF (ALLOCATED(mw_prc)) DEALLOCATE(mw_prc)
      IF (ALLOCATED(mw_pcc)) DEALLOCATE(mw_pcc)
      IF (ALLOCATED(mw_nnuccd)) DEALLOCATE(mw_nnuccd)
      IF (ALLOCATED(mw_mnuccd)) DEALLOCATE(mw_mnuccd)
      IF (ALLOCATED(mw_mnuccr)) DEALLOCATE(mw_mnuccr)
      IF (ALLOCATED(mw_nnuccr)) DEALLOCATE(mw_nnuccr)
      IF (ALLOCATED(mw_npra)) DEALLOCATE(mw_npra)
      IF (ALLOCATED(mw_nragg)) DEALLOCATE(mw_nragg)
      IF (ALLOCATED(mw_nsagg)) DEALLOCATE(mw_nsagg)
      IF (ALLOCATED(mw_nprc)) DEALLOCATE(mw_nprc)
      IF (ALLOCATED(mw_nprc1)) DEALLOCATE(mw_nprc1)
      IF (ALLOCATED(mw_prai)) DEALLOCATE(mw_prai)
      IF (ALLOCATED(mw_prci)) DEALLOCATE(mw_prci)
      IF (ALLOCATED(mw_psacws)) DEALLOCATE(mw_psacws)
      IF (ALLOCATED(mw_npsacws)) DEALLOCATE(mw_npsacws)
      IF (ALLOCATED(mw_psacwi)) DEALLOCATE(mw_psacwi)
      IF (ALLOCATED(mw_npsacwi)) DEALLOCATE(mw_npsacwi)
      IF (ALLOCATED(mw_nprci)) DEALLOCATE(mw_nprci)
      IF (ALLOCATED(mw_nprai)) DEALLOCATE(mw_nprai)
      IF (ALLOCATED(mw_nmults)) DEALLOCATE(mw_nmults)
      IF (ALLOCATED(mw_nmultr)) DEALLOCATE(mw_nmultr)
      IF (ALLOCATED(mw_qmults)) DEALLOCATE(mw_qmults)
      IF (ALLOCATED(mw_qmultr)) DEALLOCATE(mw_qmultr)
      IF (ALLOCATED(mw_pracs)) DEALLOCATE(mw_pracs)
      IF (ALLOCATED(mw_npracs)) DEALLOCATE(mw_npracs)
      IF (ALLOCATED(mw_pccn)) DEALLOCATE(mw_pccn)
      IF (ALLOCATED(mw_psmlt)) DEALLOCATE(mw_psmlt)
      IF (ALLOCATED(mw_evpms)) DEALLOCATE(mw_evpms)
      IF (ALLOCATED(mw_nsmlts)) DEALLOCATE(mw_nsmlts)
      IF (ALLOCATED(mw_nsmltr)) DEALLOCATE(mw_nsmltr)
      IF (ALLOCATED(mw_piacr)) DEALLOCATE(mw_piacr)
      IF (ALLOCATED(mw_niacr)) DEALLOCATE(mw_niacr)
      IF (ALLOCATED(mw_praci)) DEALLOCATE(mw_praci)
      IF (ALLOCATED(mw_piacrs)) DEALLOCATE(mw_piacrs)
      IF (ALLOCATED(mw_niacrs)) DEALLOCATE(mw_niacrs)
      IF (ALLOCATED(mw_pracis)) DEALLOCATE(mw_pracis)
      IF (ALLOCATED(mw_eprd)) DEALLOCATE(mw_eprd)
      IF (ALLOCATED(mw_eprds)) DEALLOCATE(mw_eprds)
      IF (ALLOCATED(mw_pracg)) DEALLOCATE(mw_pracg)
      IF (ALLOCATED(mw_psacwg)) DEALLOCATE(mw_psacwg)
      IF (ALLOCATED(mw_pgsacw)) DEALLOCATE(mw_pgsacw)
      IF (ALLOCATED(mw_pgracs)) DEALLOCATE(mw_pgracs)
      IF (ALLOCATED(mw_prdg)) DEALLOCATE(mw_prdg)
      IF (ALLOCATED(mw_eprdg)) DEALLOCATE(mw_eprdg)
      IF (ALLOCATED(mw_evpmg)) DEALLOCATE(mw_evpmg)
      IF (ALLOCATED(mw_pgmlt)) DEALLOCATE(mw_pgmlt)
      IF (ALLOCATED(mw_npracg)) DEALLOCATE(mw_npracg)
      IF (ALLOCATED(mw_npsacwg)) DEALLOCATE(mw_npsacwg)
      IF (ALLOCATED(mw_nscng)) DEALLOCATE(mw_nscng)
      IF (ALLOCATED(mw_ngracs)) DEALLOCATE(mw_ngracs)
      IF (ALLOCATED(mw_ngmltg)) DEALLOCATE(mw_ngmltg)
      IF (ALLOCATED(mw_ngmltr)) DEALLOCATE(mw_ngmltr)
      IF (ALLOCATED(mw_nsubg)) DEALLOCATE(mw_nsubg)
      IF (ALLOCATED(mw_psacr)) DEALLOCATE(mw_psacr)
      IF (ALLOCATED(mw_nmultg)) DEALLOCATE(mw_nmultg)
      IF (ALLOCATED(mw_nmultrg)) DEALLOCATE(mw_nmultrg)
      IF (ALLOCATED(mw_qmultg)) DEALLOCATE(mw_qmultg)
      IF (ALLOCATED(mw_qmultrg)) DEALLOCATE(mw_qmultrg)
      IF (ALLOCATED(mw_kap)) DEALLOCATE(mw_kap)
      IF (ALLOCATED(mw_evs)) DEALLOCATE(mw_evs)
      IF (ALLOCATED(mw_eis)) DEALLOCATE(mw_eis)
      IF (ALLOCATED(mw_qvs)) DEALLOCATE(mw_qvs)
      IF (ALLOCATED(mw_qvi)) DEALLOCATE(mw_qvi)
      IF (ALLOCATED(mw_qvqvs)) DEALLOCATE(mw_qvqvs)
      IF (ALLOCATED(mw_qvqvsi)) DEALLOCATE(mw_qvqvsi)
      IF (ALLOCATED(mw_dv)) DEALLOCATE(mw_dv)
      IF (ALLOCATED(mw_xxls)) DEALLOCATE(mw_xxls)
      IF (ALLOCATED(mw_xxlv)) DEALLOCATE(mw_xxlv)
      IF (ALLOCATED(mw_cpm)) DEALLOCATE(mw_cpm)
      IF (ALLOCATED(mw_mu)) DEALLOCATE(mw_mu)
      IF (ALLOCATED(mw_sc)) DEALLOCATE(mw_sc)
      IF (ALLOCATED(mw_xlf)) DEALLOCATE(mw_xlf)
      IF (ALLOCATED(mw_rho)) DEALLOCATE(mw_rho)
      IF (ALLOCATED(mw_ab)) DEALLOCATE(mw_ab)
      IF (ALLOCATED(mw_abi)) DEALLOCATE(mw_abi)
      IF (ALLOCATED(mw_dap)) DEALLOCATE(mw_dap)
      IF (ALLOCATED(mw_dumi)) DEALLOCATE(mw_dumi)
      IF (ALLOCATED(mw_dumr)) DEALLOCATE(mw_dumr)
      IF (ALLOCATED(mw_dumfni)) DEALLOCATE(mw_dumfni)
      IF (ALLOCATED(mw_dumg)) DEALLOCATE(mw_dumg)
      IF (ALLOCATED(mw_dumfng)) DEALLOCATE(mw_dumfng)
      IF (ALLOCATED(mw_fr)) DEALLOCATE(mw_fr)
      IF (ALLOCATED(mw_fi)) DEALLOCATE(mw_fi)
      IF (ALLOCATED(mw_fni)) DEALLOCATE(mw_fni)
      IF (ALLOCATED(mw_fg)) DEALLOCATE(mw_fg)
      IF (ALLOCATED(mw_fng)) DEALLOCATE(mw_fng)
      IF (ALLOCATED(mw_faloutr)) DEALLOCATE(mw_faloutr)
      IF (ALLOCATED(mw_falouti)) DEALLOCATE(mw_falouti)
      IF (ALLOCATED(mw_faloutni)) DEALLOCATE(mw_faloutni)
      IF (ALLOCATED(mw_dumqs)) DEALLOCATE(mw_dumqs)
      IF (ALLOCATED(mw_dumfns)) DEALLOCATE(mw_dumfns)
      IF (ALLOCATED(mw_fs)) DEALLOCATE(mw_fs)
      IF (ALLOCATED(mw_fns)) DEALLOCATE(mw_fns)
      IF (ALLOCATED(mw_falouts)) DEALLOCATE(mw_falouts)
      IF (ALLOCATED(mw_faloutns)) DEALLOCATE(mw_faloutns)
      IF (ALLOCATED(mw_faloutg)) DEALLOCATE(mw_faloutg)
      IF (ALLOCATED(mw_faloutng)) DEALLOCATE(mw_faloutng)
      IF (ALLOCATED(mw_dumc)) DEALLOCATE(mw_dumc)
      IF (ALLOCATED(mw_dumfnc)) DEALLOCATE(mw_dumfnc)
      IF (ALLOCATED(mw_fc)) DEALLOCATE(mw_fc)
      IF (ALLOCATED(mw_faloutc)) DEALLOCATE(mw_faloutc)
      IF (ALLOCATED(mw_faloutnc)) DEALLOCATE(mw_faloutnc)
      IF (ALLOCATED(mw_fnc)) DEALLOCATE(mw_fnc)
      IF (ALLOCATED(mw_dumfnr)) DEALLOCATE(mw_dumfnr)
      IF (ALLOCATED(mw_faloutnr)) DEALLOCATE(mw_faloutnr)
      IF (ALLOCATED(mw_fnr)) DEALLOCATE(mw_fnr)
      IF (ALLOCATED(mw_ain)) DEALLOCATE(mw_ain)
      IF (ALLOCATED(mw_arn)) DEALLOCATE(mw_arn)
      IF (ALLOCATED(mw_asn)) DEALLOCATE(mw_asn)
      IF (ALLOCATED(mw_acn)) DEALLOCATE(mw_acn)
      IF (ALLOCATED(mw_agn)) DEALLOCATE(mw_agn)
#if (WRF_CHEM == 1)
      IF (ALLOCATED(mw_rainprod)) DEALLOCATE(mw_rainprod)
      IF (ALLOCATED(mw_evapprod)) DEALLOCATE(mw_evapprod)
      IF (ALLOCATED(mw_tqimelt)) DEALLOCATE(mw_tqimelt)
#endif
      ALLOCATE(mw_qc3dten(nslot,kts:kte))
      ALLOCATE(mw_qi3dten(nslot,kts:kte))
      ALLOCATE(mw_qni3dten(nslot,kts:kte))
      ALLOCATE(mw_qr3dten(nslot,kts:kte))
      ALLOCATE(mw_ni3dten(nslot,kts:kte))
      ALLOCATE(mw_ns3dten(nslot,kts:kte))
      ALLOCATE(mw_nr3dten(nslot,kts:kte))
      ALLOCATE(mw_qc3d(nslot,kts:kte))
      ALLOCATE(mw_qi3d(nslot,kts:kte))
      ALLOCATE(mw_qni3d(nslot,kts:kte))
      ALLOCATE(mw_qr3d(nslot,kts:kte))
      ALLOCATE(mw_ni3d(nslot,kts:kte))
      ALLOCATE(mw_ns3d(nslot,kts:kte))
      ALLOCATE(mw_nr3d(nslot,kts:kte))
      ALLOCATE(mw_t3dten(nslot,kts:kte))
      ALLOCATE(mw_qv3dten(nslot,kts:kte))
      ALLOCATE(mw_t3d(nslot,kts:kte))
      ALLOCATE(mw_qv3d(nslot,kts:kte))
      ALLOCATE(mw_pres(nslot,kts:kte))
      ALLOCATE(mw_dzq(nslot,kts:kte))
      ALLOCATE(mw_w3d(nslot,kts:kte))
      ALLOCATE(mw_wvar(nslot,kts:kte))
      ALLOCATE(mw_effc(nslot,kts:kte))
      ALLOCATE(mw_effi(nslot,kts:kte))
      ALLOCATE(mw_effs(nslot,kts:kte))
      ALLOCATE(mw_effr(nslot,kts:kte))
      ALLOCATE(mw_qg3dten(nslot,kts:kte))
      ALLOCATE(mw_ng3dten(nslot,kts:kte))
      ALLOCATE(mw_qg3d(nslot,kts:kte))
      ALLOCATE(mw_ng3d(nslot,kts:kte))
      ALLOCATE(mw_effg(nslot,kts:kte))
      ALLOCATE(mw_qrcu1d(nslot,kts:kte))
      ALLOCATE(mw_qscu1d(nslot,kts:kte))
      ALLOCATE(mw_qicu1d(nslot,kts:kte))
      ALLOCATE(mw_qgsten(nslot,kts:kte))
      ALLOCATE(mw_qrsten(nslot,kts:kte))
      ALLOCATE(mw_qisten(nslot,kts:kte))
      ALLOCATE(mw_qnisten(nslot,kts:kte))
      ALLOCATE(mw_qcsten(nslot,kts:kte))
      ALLOCATE(mw_nc3d(nslot,kts:kte))
      ALLOCATE(mw_nc3dten(nslot,kts:kte))
      ALLOCATE(mw_c2prec(nslot,kts:kte))
      ALLOCATE(mw_csed(nslot,kts:kte))
      ALLOCATE(mw_ised(nslot,kts:kte))
      ALLOCATE(mw_ssed(nslot,kts:kte))
      ALLOCATE(mw_gsed(nslot,kts:kte))
      ALLOCATE(mw_rsed(nslot,kts:kte))
      ALLOCATE(mw_lamc(nslot,kts:kte))
      ALLOCATE(mw_lami(nslot,kts:kte))
      ALLOCATE(mw_lams(nslot,kts:kte))
      ALLOCATE(mw_lamr(nslot,kts:kte))
      ALLOCATE(mw_lamg(nslot,kts:kte))
      ALLOCATE(mw_cdist1(nslot,kts:kte))
      ALLOCATE(mw_n0i(nslot,kts:kte))
      ALLOCATE(mw_n0s(nslot,kts:kte))
      ALLOCATE(mw_n0rr(nslot,kts:kte))
      ALLOCATE(mw_n0g(nslot,kts:kte))
      ALLOCATE(mw_pgam(nslot,kts:kte))
      ALLOCATE(mw_nsubc(nslot,kts:kte))
      ALLOCATE(mw_nsubi(nslot,kts:kte))
      ALLOCATE(mw_nsubs(nslot,kts:kte))
      ALLOCATE(mw_nsubr(nslot,kts:kte))
      ALLOCATE(mw_prd(nslot,kts:kte))
      ALLOCATE(mw_pre(nslot,kts:kte))
      ALLOCATE(mw_prds(nslot,kts:kte))
      ALLOCATE(mw_nnuccc(nslot,kts:kte))
      ALLOCATE(mw_mnuccc(nslot,kts:kte))
      ALLOCATE(mw_pra(nslot,kts:kte))
      ALLOCATE(mw_prc(nslot,kts:kte))
      ALLOCATE(mw_pcc(nslot,kts:kte))
      ALLOCATE(mw_nnuccd(nslot,kts:kte))
      ALLOCATE(mw_mnuccd(nslot,kts:kte))
      ALLOCATE(mw_mnuccr(nslot,kts:kte))
      ALLOCATE(mw_nnuccr(nslot,kts:kte))
      ALLOCATE(mw_npra(nslot,kts:kte))
      ALLOCATE(mw_nragg(nslot,kts:kte))
      ALLOCATE(mw_nsagg(nslot,kts:kte))
      ALLOCATE(mw_nprc(nslot,kts:kte))
      ALLOCATE(mw_nprc1(nslot,kts:kte))
      ALLOCATE(mw_prai(nslot,kts:kte))
      ALLOCATE(mw_prci(nslot,kts:kte))
      ALLOCATE(mw_psacws(nslot,kts:kte))
      ALLOCATE(mw_npsacws(nslot,kts:kte))
      ALLOCATE(mw_psacwi(nslot,kts:kte))
      ALLOCATE(mw_npsacwi(nslot,kts:kte))
      ALLOCATE(mw_nprci(nslot,kts:kte))
      ALLOCATE(mw_nprai(nslot,kts:kte))
      ALLOCATE(mw_nmults(nslot,kts:kte))
      ALLOCATE(mw_nmultr(nslot,kts:kte))
      ALLOCATE(mw_qmults(nslot,kts:kte))
      ALLOCATE(mw_qmultr(nslot,kts:kte))
      ALLOCATE(mw_pracs(nslot,kts:kte))
      ALLOCATE(mw_npracs(nslot,kts:kte))
      ALLOCATE(mw_pccn(nslot,kts:kte))
      ALLOCATE(mw_psmlt(nslot,kts:kte))
      ALLOCATE(mw_evpms(nslot,kts:kte))
      ALLOCATE(mw_nsmlts(nslot,kts:kte))
      ALLOCATE(mw_nsmltr(nslot,kts:kte))
      ALLOCATE(mw_piacr(nslot,kts:kte))
      ALLOCATE(mw_niacr(nslot,kts:kte))
      ALLOCATE(mw_praci(nslot,kts:kte))
      ALLOCATE(mw_piacrs(nslot,kts:kte))
      ALLOCATE(mw_niacrs(nslot,kts:kte))
      ALLOCATE(mw_pracis(nslot,kts:kte))
      ALLOCATE(mw_eprd(nslot,kts:kte))
      ALLOCATE(mw_eprds(nslot,kts:kte))
      ALLOCATE(mw_pracg(nslot,kts:kte))
      ALLOCATE(mw_psacwg(nslot,kts:kte))
      ALLOCATE(mw_pgsacw(nslot,kts:kte))
      ALLOCATE(mw_pgracs(nslot,kts:kte))
      ALLOCATE(mw_prdg(nslot,kts:kte))
      ALLOCATE(mw_eprdg(nslot,kts:kte))
      ALLOCATE(mw_evpmg(nslot,kts:kte))
      ALLOCATE(mw_pgmlt(nslot,kts:kte))
      ALLOCATE(mw_npracg(nslot,kts:kte))
      ALLOCATE(mw_npsacwg(nslot,kts:kte))
      ALLOCATE(mw_nscng(nslot,kts:kte))
      ALLOCATE(mw_ngracs(nslot,kts:kte))
      ALLOCATE(mw_ngmltg(nslot,kts:kte))
      ALLOCATE(mw_ngmltr(nslot,kts:kte))
      ALLOCATE(mw_nsubg(nslot,kts:kte))
      ALLOCATE(mw_psacr(nslot,kts:kte))
      ALLOCATE(mw_nmultg(nslot,kts:kte))
      ALLOCATE(mw_nmultrg(nslot,kts:kte))
      ALLOCATE(mw_qmultg(nslot,kts:kte))
      ALLOCATE(mw_qmultrg(nslot,kts:kte))
      ALLOCATE(mw_kap(nslot,kts:kte))
      ALLOCATE(mw_evs(nslot,kts:kte))
      ALLOCATE(mw_eis(nslot,kts:kte))
      ALLOCATE(mw_qvs(nslot,kts:kte))
      ALLOCATE(mw_qvi(nslot,kts:kte))
      ALLOCATE(mw_qvqvs(nslot,kts:kte))
      ALLOCATE(mw_qvqvsi(nslot,kts:kte))
      ALLOCATE(mw_dv(nslot,kts:kte))
      ALLOCATE(mw_xxls(nslot,kts:kte))
      ALLOCATE(mw_xxlv(nslot,kts:kte))
      ALLOCATE(mw_cpm(nslot,kts:kte))
      ALLOCATE(mw_mu(nslot,kts:kte))
      ALLOCATE(mw_sc(nslot,kts:kte))
      ALLOCATE(mw_xlf(nslot,kts:kte))
      ALLOCATE(mw_rho(nslot,kts:kte))
      ALLOCATE(mw_ab(nslot,kts:kte))
      ALLOCATE(mw_abi(nslot,kts:kte))
      ALLOCATE(mw_dap(nslot,kts:kte))
      ALLOCATE(mw_dumi(nslot,kts:kte))
      ALLOCATE(mw_dumr(nslot,kts:kte))
      ALLOCATE(mw_dumfni(nslot,kts:kte))
      ALLOCATE(mw_dumg(nslot,kts:kte))
      ALLOCATE(mw_dumfng(nslot,kts:kte))
      ALLOCATE(mw_fr(nslot,kts:kte))
      ALLOCATE(mw_fi(nslot,kts:kte))
      ALLOCATE(mw_fni(nslot,kts:kte))
      ALLOCATE(mw_fg(nslot,kts:kte))
      ALLOCATE(mw_fng(nslot,kts:kte))
      ALLOCATE(mw_faloutr(nslot,kts:kte))
      ALLOCATE(mw_falouti(nslot,kts:kte))
      ALLOCATE(mw_faloutni(nslot,kts:kte))
      ALLOCATE(mw_dumqs(nslot,kts:kte))
      ALLOCATE(mw_dumfns(nslot,kts:kte))
      ALLOCATE(mw_fs(nslot,kts:kte))
      ALLOCATE(mw_fns(nslot,kts:kte))
      ALLOCATE(mw_falouts(nslot,kts:kte))
      ALLOCATE(mw_faloutns(nslot,kts:kte))
      ALLOCATE(mw_faloutg(nslot,kts:kte))
      ALLOCATE(mw_faloutng(nslot,kts:kte))
      ALLOCATE(mw_dumc(nslot,kts:kte))
      ALLOCATE(mw_dumfnc(nslot,kts:kte))
      ALLOCATE(mw_fc(nslot,kts:kte))
      ALLOCATE(mw_faloutc(nslot,kts:kte))
      ALLOCATE(mw_faloutnc(nslot,kts:kte))
      ALLOCATE(mw_fnc(nslot,kts:kte))
      ALLOCATE(mw_dumfnr(nslot,kts:kte))
      ALLOCATE(mw_faloutnr(nslot,kts:kte))
      ALLOCATE(mw_fnr(nslot,kts:kte))
      ALLOCATE(mw_ain(nslot,kts:kte))
      ALLOCATE(mw_arn(nslot,kts:kte))
      ALLOCATE(mw_asn(nslot,kts:kte))
      ALLOCATE(mw_acn(nslot,kts:kte))
      ALLOCATE(mw_agn(nslot,kts:kte))
#if (WRF_CHEM == 1)
      ALLOCATE(mw_rainprod(nslot,kts:kte))
      ALLOCATE(mw_evapprod(nslot,kts:kte))
      ALLOCATE(mw_tqimelt(nslot,kts:kte))
#endif
      morr_ws_nslot = nslot
      morr_ws_kts = kts
      morr_ws_kte = kte
      END SUBROUTINE morr_ws_alloc


!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
SUBROUTINE MORR_TWO_MOMENT_INIT(morr_rimed_ice) ! RAS  
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
! THIS SUBROUTINE INITIALIZES ALL PHYSICAL CONSTANTS AMND PARAMETERS 
! NEEDED BY THE MICROPHYSICS SCHEME.
! NEEDS TO BE CALLED AT FIRST TIME STEP, PRIOR TO CALL TO MAIN MICROPHYSICS INTERFACE
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!

      IMPLICIT NONE

      INTEGER, INTENT(IN):: morr_rimed_ice ! RAS  

      integer n,i

!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!

! THE FOLLOWING PARAMETERS ARE USER-DEFINED SWITCHES AND NEED TO BE
! SET PRIOR TO CODE COMPILATION

! INUM IS AUTOMATICALLY SET TO 0 FOR WRF-CHEM BELOW,
! ALLOWING PREDICTION OF DROPLET CONCENTRATION
! THUS, THIS PARAMETER SHOULD NOT BE CHANGED HERE
! AND SHOULD BE LEFT TO 1

      INUM = 1

! SET CONSTANT DROPLET CONCENTRATION (UNITS OF CM-3)
! IF NO COUPLING WITH WRF-CHEM

      NDCNST = 250.

!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
! NOTE, THE FOLLOWING OPTIONS RELATED TO DROPLET ACTIVATION 
! (IACT, IBASE, ISUB) ARE NOT AVAILABLE IN CURRENT VERSION
! FOR WRF-CHEM, DROPLET ACTIVATION IS PERFORMED 
! IN 'MIX_ACTIVATE', NOT IN MICROPHYSICS SCHEME


! IACT = 1, USE POWER-LAW CCN SPECTRA, NCCN = CS^K
! IACT = 2, USE LOGNORMAL AEROSOL SIZE DIST TO DERIVE CCN SPECTRA

      IACT = 2

! IBASE = 1, NEGLECT DROPLET ACTIVATION AT LATERAL CLOUD EDGES DUE TO 
!             UNRESOLVED ENTRAINMENT AND MIXING, ACTIVATE
!             AT CLOUD BASE OR IN REGION WITH LITTLE CLOUD WATER USING 
!             NON-EQULIBRIUM SUPERSATURATION ASSUMING NO INITIAL CLOUD WATER, 
!             IN CLOUD INTERIOR ACTIVATE USING EQUILIBRIUM SUPERSATURATION
! IBASE = 2, ASSUME DROPLET ACTIVATION AT LATERAL CLOUD EDGES DUE TO 
!             UNRESOLVED ENTRAINMENT AND MIXING DOMINATES,
!             ACTIVATE DROPLETS EVERYWHERE IN THE CLOUD USING NON-EQUILIBRIUM
!             SUPERSATURATION ASSUMING NO INITIAL CLOUD WATER, BASED ON THE 
!             LOCAL SUB-GRID AND/OR GRID-SCALE VERTICAL VELOCITY 
!             AT THE GRID POINT

! NOTE: ONLY USED FOR PREDICTED DROPLET CONCENTRATION (INUM = 0)
 
      IBASE = 2

! INCLUDE SUB-GRID VERTICAL VELOCITY (standard deviation of w) IN DROPLET ACTIVATION
! ISUB = 0, INCLUDE SUB-GRID W (RECOMMENDED FOR LOWER RESOLUTION)
! currently, sub-grid w is constant of 0.5 m/s (not coupled with PBL/turbulence scheme)
! ISUB = 1, EXCLUDE SUB-GRID W, ONLY USE GRID-SCALE W

! NOTE: ONLY USED FOR PREDICTED DROPLET CONCENTRATION (INUM = 0)

      ISUB = 0      
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!


! SWITCH FOR LIQUID-ONLY RUN
! ILIQ = 0, INCLUDE ICE
! ILIQ = 1, LIQUID ONLY, NO ICE

      ILIQ = 0

! SWITCH FOR ICE NUCLEATION
! INUC = 0, USE FORMULA FROM RASMUSSEN ET AL. 2002 (MID-LATITUDE)
!      = 1, USE MPACE OBSERVATIONS (ARCTIC ONLY)

      INUC = 0

! SWITCH FOR GRAUPEL/HAIL NO GRAUPEL/HAIL
! IGRAUP = 0, INCLUDE GRAUPEL/HAIL
! IGRAUP = 1, NO GRAUPEL/HAIL

      IGRAUP = 0

! HM ADDED 11/7/07
! SWITCH FOR HAIL/GRAUPEL
! IHAIL = 0, DENSE PRECIPITATING ICE IS GRAUPEL
! IHAIL = 1, DENSE PRECIPITATING ICE IS HAIL
! NOTE ---> RECOMMEND IHAIL = 1 FOR CONTINENTAL DEEP CONVECTION

      !IHAIL = 0 !changed to namelist option (morr_rimed_ice) by RAS
      ! Check if namelist option is feasible, otherwise default to graupel - RAS
      IF (morr_rimed_ice .eq. 1) THEN
         IHAIL = 1
      ELSE
         IHAIL = 0
      ENDIF

!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
! SET PHYSICAL CONSTANTS

! FALLSPEED PARAMETERS (V=AD^B)
         AI = 700.
         AC = 3.E7
         AS = 11.72
         AR = 841.99667
         BI = 1.
         BC = 2.
         BS = 0.41
         BR = 0.8
         IF (IHAIL.EQ.0) THEN
	 AG = 19.3
	 BG = 0.37
         ELSE ! (MATSUN AND HUGGINS 1980)
         AG = 114.5 
         BG = 0.5
         END IF

! CONSTANTS AND PARAMETERS
!         R = 287.15
!         RV = 461.5
!         CP = 1005.
         RHOSU = 85000./(287.15*273.15)
         RHOW = 997.
         RHOI = 500.
         RHOSN = 100.
         IF (IHAIL.EQ.0) THEN
	 RHOG = 400.
         ELSE
         RHOG = 900.
         END IF
         AIMM = 0.66
         BIMM = 100.
         ECR = 1.
         DCS = 125.E-6
         MI0 = 4./3.*PI*RHOI*(10.E-6)**3
	 MG0 = 1.6E-10
         F1S = 0.86
         F2S = 0.28
         F1R = 0.78
!         F2R = 0.32
! fix 053011
         F2R = 0.308
!         G = 9.806
         QSMALL = 1.E-14
         EII = 0.1
         ECI = 0.7
! HM, ADD FOR V3.2
! hm, 7/23/13
!         CPW = 4218.
         CPW = 4187.

! SIZE DISTRIBUTION PARAMETERS

         CI = RHOI*PI/6.
         DI = 3.
         CS = RHOSN*PI/6.
         DS = 3.
         CG = RHOG*PI/6.
         DG = 3.

! RADIUS OF CONTACT NUCLEI
         RIN = 0.1E-6

         MMULT = 4./3.*PI*RHOI*(5.E-6)**3

! SIZE LIMITS FOR LAMBDA

         LAMMAXI = 1./1.E-6
         LAMMINI = 1./(2.*DCS+100.E-6)
         LAMMAXR = 1./20.E-6
!         LAMMINR = 1./500.E-6
         LAMMINR = 1./2800.E-6

         LAMMAXS = 1./10.E-6
         LAMMINS = 1./2000.E-6
         LAMMAXG = 1./20.E-6
         LAMMING = 1./2000.E-6

!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
! note: these parameters only used by the non-wrf-chem version of the 
!       scheme with predicted droplet number

! CCN SPECTRA FOR IACT = 1

! MARITIME
! MODIFIED FROM RASMUSSEN ET AL. 2002
! NCCN = C*S^K, NCCN IS IN CM-3, S IS SUPERSATURATION RATIO IN %

              K1 = 0.4
              C1 = 120. 

! CONTINENTAL

!              K1 = 0.5
!              C1 = 1000. 

! AEROSOL ACTIVATION PARAMETERS FOR IACT = 2
! PARAMETERS CURRENTLY SET FOR AMMONIUM SULFATE

         MW = 0.018
         OSM = 1.
         VI = 3.
         EPSM = 0.7
         RHOA = 1777.
         MAP = 0.132
         MA = 0.0284
! hm fix 6/23/16
!         RR = 8.3187
         RR = 8.3145
         BACT = VI*OSM*EPSM*MW*RHOA/(MAP*RHOW)

! AEROSOL SIZE DISTRIBUTION PARAMETERS CURRENTLY SET FOR MPACE 
! (see morrison et al. 2007, JGR)
! MODE 1

         RM1 = 0.052E-6
         SIG1 = 2.04
         NANEW1 = 72.2E6
         F11 = 0.5*EXP(2.5*(LOG(SIG1))**2)
         F21 = 1.+0.25*LOG(SIG1)

! MODE 2

         RM2 = 1.3E-6
         SIG2 = 2.5
         NANEW2 = 1.8E6
         F12 = 0.5*EXP(2.5*(LOG(SIG2))**2)
         F22 = 1.+0.25*LOG(SIG2)
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!

! CONSTANTS FOR EFFICIENCY

         CONS1=GAMMA(1.+DS)*CS
         CONS2=GAMMA(1.+DG)*CG
         CONS3=GAMMA(4.+BS)/6.
         CONS4=GAMMA(4.+BR)/6.
         CONS5=GAMMA(1.+BS)
         CONS6=GAMMA(1.+BR)
         CONS7=GAMMA(4.+BG)/6.
         CONS8=GAMMA(1.+BG)
         CONS9=GAMMA(5./2.+BR/2.)
         CONS10=GAMMA(5./2.+BS/2.)
         CONS11=GAMMA(5./2.+BG/2.)
         CONS12=GAMMA(1.+DI)*CI
         CONS13=GAMMA(BS+3.)*PI/4.*ECI
         CONS14=GAMMA(BG+3.)*PI/4.*ECI
         CONS15=-1108.*EII*PI**((1.-BS)/3.)*RHOSN**((-2.-BS)/3.)/(4.*720.)
         CONS16=GAMMA(BI+3.)*PI/4.*ECI
         CONS17=4.*2.*3.*RHOSU*PI*ECI*ECI*GAMMA(2.*BS+2.)/(8.*(RHOG-RHOSN))
         CONS18=RHOSN*RHOSN
         CONS19=RHOW*RHOW
         CONS20=20.*PI*PI*RHOW*BIMM
         CONS21=4./(DCS*RHOI)
         CONS22=PI*RHOI*DCS**3/6.
         CONS23=PI/4.*EII*GAMMA(BS+3.)
         CONS24=PI/4.*ECR*GAMMA(BR+3.)
         CONS25=PI*PI/24.*RHOW*ECR*GAMMA(BR+6.)
         CONS26=PI/6.*RHOW
         CONS27=GAMMA(1.+BI)
         CONS28=GAMMA(4.+BI)/6.
         CONS29=4./3.*PI*RHOW*(25.E-6)**3
         CONS30=4./3.*PI*RHOW
         CONS31=PI*PI*ECR*RHOSN
         CONS32=PI/2.*ECR
         CONS33=PI*PI*ECR*RHOG
         CONS34=5./2.+BR/2.
         CONS35=5./2.+BS/2.
         CONS36=5./2.+BG/2.
         CONS37=4.*PI*1.38E-23/(6.*PI*RIN)
         CONS38=PI*PI/3.*RHOW
         CONS39=PI*PI/36.*RHOW*BIMM
         CONS40=PI/6.*BIMM
         CONS41=PI*PI*ECR*RHOW

!+---+-----------------------------------------------------------------+
!..Set these variables needed for computing radar reflectivity.  These
!.. get used within radar_init to create other variables used in the
!.. radar module.

         xam_r = PI*RHOW/6.
         xbm_r = 3.
         xmu_r = 0.
         xam_s = CS
         xbm_s = DS
         xmu_s = 0.
         xam_g = CG
         xbm_g = DG
         xmu_g = 0.

         call radar_init
!+---+-----------------------------------------------------------------+

! PUBLISH THE CONSTANTS TO THEIR DEVICE COPIES (EVERY INIT CALL; THE HOST VALUES ARE MODULE-WIDE)
!$acc update device( &
!$acc& IACT, NDCNST, ILIQ, INUC, IGRAUP, AI, AS, AR, AG, BI, BC, BS, BR, BG, RHOSU, RHOW, RHOSN, RHOG, AIMM, BIMM, &
!$acc& DCS, MI0, MG0, F1S, F2S, F1R, F2R, QSMALL, CI, DI, DS, DG, RIN, CPW, NANEW1, NANEW2, MMULT, LAMMAXI, LAMMINI, &
!$acc& LAMMAXR, LAMMINR, LAMMAXS, LAMMINS, LAMMAXG, LAMMING, CONS1, CONS2, CONS3, CONS4, CONS5, CONS6, CONS7, CONS8, &
!$acc& CONS9, CONS10, CONS11, CONS12, CONS13, CONS14, CONS15, CONS16, CONS17, CONS18, CONS19, CONS20, CONS21, &
!$acc& CONS22, CONS23, CONS24, CONS25, CONS26, CONS27, CONS28, CONS29, CONS31, CONS32, CONS34, CONS35, CONS36, &
!$acc& CONS37, CONS38, CONS39, CONS40, CONS41)


END SUBROUTINE MORR_TWO_MOMENT_INIT

!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
! THIS SUBROUTINE IS MAIN INTERFACE WITH THE TWO-MOMENT MICROPHYSICS SCHEME
! THIS INTERFACE TAKES IN 3D VARIABLES FROM DRIVER MODEL, CONVERTS TO 1D FOR
! CALL TO THE MAIN MICROPHYSICS SUBROUTINE (SUBROUTINE MORR_TWO_MOMENT_MICRO) 
! WHICH OPERATES ON 1D VERTICAL COLUMNS.
! 1D VARIABLES FROM THE MAIN MICROPHYSICS SUBROUTINE ARE THEN REASSIGNED BACK TO 3D FOR OUTPUT
! BACK TO DRIVER MODEL USING THIS INTERFACE.
! MICROPHYSICS TENDENCIES ARE ADDED TO VARIABLES HERE BEFORE BEING PASSED BACK TO DRIVER MODEL.

! THIS CODE WAS WRITTEN BY HUGH MORRISON (NCAR) AND SLAVA TATARSKII (GEORGIA TECH).

! FOR QUESTIONS, CONTACT: HUGH MORRISON, E-MAIL: MORRISON@UCAR.EDU, PHONE:303-497-8916

!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!

SUBROUTINE MP_MORR_TWO_MOMENT(ITIMESTEP,                       &
                TH, QV, QC, QR, QI, QS, QG, NI, NS, NR, NG, &
                RHO, PII, P, DT_IN, DZ, HT, W,          &
                RAINNC, RAINNCV, SR,                    &
		SNOWNC,SNOWNCV,GRAUPELNC,GRAUPELNCV,    & ! hm added 7/13/13
                refl_10cm, diagflag, do_radar_ref,      & ! GT added for reflectivity calcs
                qrcuten, qscuten, qicuten               & ! hm added
               ,F_QNDROP, qndrop                        & ! hm added, wrf-chem 
               ,IDS,IDE, JDS,JDE, KDS,KDE               & ! domain dims
               ,IMS,IME, JMS,JME, KMS,KME               & ! memory dims
               ,ITS,ITE, JTS,JTE, KTS,KTE               & ! tile   dims            )
!jdf		   ,C2PREC3D,CSED3D,ISED3D,SSED3D,GSED3D,RSED3D & ! HM ADD, WRF-CHEM
               ,wetscav_on, rainprod, evapprod                      &
		   ,QLSINK,PRECR,PRECI,PRECS,PRECG &        ! HM ADD, WRF-CHEM
                                            )
 
! QV - water vapor mixing ratio (kg/kg)
! QC - cloud water mixing ratio (kg/kg)
! QR - rain water mixing ratio (kg/kg)
! QI - cloud ice mixing ratio (kg/kg)
! QS - snow mixing ratio (kg/kg)
! QG - graupel mixing ratio (KG/KG)
! NI - cloud ice number concentration (1/kg)
! NS - Snow Number concentration (1/kg)
! NR - Rain Number concentration (1/kg)
! NG - Graupel number concentration (1/kg)
! NOTE: RHO AND HT NOT USED BY THIS SCHEME AND DO NOT NEED TO BE PASSED INTO SCHEME!!!!
! P - AIR PRESSURE (PA)
! W - VERTICAL AIR VELOCITY (M/S)
! TH - POTENTIAL TEMPERATURE (K)
! PII - exner function - used to convert potential temp to temp
! DZ - difference in height over interface (m)
! DT_IN - model time step (sec)
! ITIMESTEP - time step counter
! RAINNC - accumulated grid-scale precipitation (mm)
! RAINNCV - one time step grid scale precipitation (mm/time step)
! SNOWNC - accumulated grid-scale snow plus cloud ice (mm)
! SNOWNCV - one time step grid scale snow plus cloud ice (mm/time step)
! GRAUPELNC - accumulated grid-scale graupel (mm)
! GRAUPELNCV - one time step grid scale graupel (mm/time step)
! SR - one time step mass ratio of snow to total precip
! qrcuten, rain tendency from parameterized cumulus convection
! qscuten, snow tendency from parameterized cumulus convection
! qicuten, cloud ice tendency from parameterized cumulus convection

! variables below currently not in use, not coupled to PBL or radiation codes
! TKE - turbulence kinetic energy (m^2 s-2), NEEDED FOR DROPLET ACTIVATION (SEE CODE BELOW)
! NCTEND - droplet concentration tendency from pbl (kg-1 s-1)
! NCTEND - CLOUD ICE concentration tendency from pbl (kg-1 s-1)
! KZH - heat eddy diffusion coefficient from YSU scheme (M^2 S-1), NEEDED FOR DROPLET ACTIVATION (SEE CODE BELOW)
! EFFCS - CLOUD DROPLET EFFECTIVE RADIUS OUTPUT TO RADIATION CODE (micron)
! EFFIS - CLOUD DROPLET EFFECTIVE RADIUS OUTPUT TO RADIATION CODE (micron)
! HM, ADDED FOR WRF-CHEM COUPLING
! QLSINK - TENDENCY OF CLOUD WATER TO RAIN, SNOW, GRAUPEL (KG/KG/S)
! CSED,ISED,SSED,GSED,RSED - SEDIMENTATION FLUXES (KG/M^2/S) FOR CLOUD WATER, ICE, SNOW, GRAUPEL, RAIN
! PRECI,PRECS,PRECG,PRECR - SEDIMENTATION FLUXES (KG/M^2/S) FOR ICE, SNOW, GRAUPEL, RAIN

! rainprod - total tendency of conversion of cloud water/ice and graupel to rain (kg kg-1 s-1)
! evapprod - tendency of evaporation of rain (kg kg-1 s-1)

!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!

! reflectivity currently not included!!!!
! REFL_10CM - CALCULATED RADAR REFLECTIVITY AT 10 CM (DBZ)
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!

! EFFC - DROPLET EFFECTIVE RADIUS (MICRON)
! EFFR - RAIN EFFECTIVE RADIUS (MICRON)
! EFFS - SNOW EFFECTIVE RADIUS (MICRON)
! EFFI - CLOUD ICE EFFECTIVE RADIUS (MICRON)

! ADDITIONAL OUTPUT FROM MICRO - SEDIMENTATION TENDENCIES, NEEDED FOR LIQUID-ICE STATIC ENERGY

! QGSTEN - GRAUPEL SEDIMENTATION TEND (KG/KG/S)
! QRSTEN - RAIN SEDIMENTATION TEND (KG/KG/S)
! QISTEN - CLOUD ICE SEDIMENTATION TEND (KG/KG/S)
! QNISTEN - SNOW SEDIMENTATION TEND (KG/KG/S)
! QCSTEN - CLOUD WATER SEDIMENTATION TEND (KG/KG/S)

! WVAR - STANDARD DEVIATION OF SUB-GRID VERTICAL VELOCITY (M/S)

   IMPLICIT NONE

   INTEGER,      INTENT(IN   )    ::   ids, ide, jds, jde, kds, kde , &
                                       ims, ime, jms, jme, kms, kme , &
                                       its, ite, jts, jte, kts, kte
! Temporary changed from INOUT to IN

   REAL, DIMENSION(ims:ime, kms:kme, jms:jme), INTENT(INOUT):: &
                          qv, qc, qr, qi, qs, qg, ni, ns, nr, TH, NG   
!jdf                      qndrop ! hm added, wrf-chem
   REAL, DIMENSION(ims:ime, kms:kme, jms:jme), optional,INTENT(INOUT):: qndrop
!jdf  REAL, DIMENSION(ims:ime, kms:kme, jms:jme),INTENT(INOUT):: CSED3D, &
   REAL, DIMENSION(ims:ime, kms:kme, jms:jme), optional,INTENT(INOUT):: QLSINK, &
                          rainprod, evapprod, &
                          PRECI,PRECS,PRECG,PRECR ! HM, WRF-CHEM
!, effcs, effis

   REAL, DIMENSION(ims:ime, kms:kme, jms:jme), INTENT(IN):: &
                          pii, p, dz, rho, w !, tke, nctend, nitend,kzh
   REAL, INTENT(IN):: dt_in
   INTEGER, INTENT(IN):: ITIMESTEP

   REAL, DIMENSION(ims:ime, jms:jme), INTENT(INOUT):: &
                          RAINNC, RAINNCV, SR, &
! hm added 7/13/13
                          SNOWNC,SNOWNCV,GRAUPELNC,GRAUPELNCV

   REAL, DIMENSION(ims:ime, kms:kme, jms:jme), INTENT(INOUT)::       &  ! GT
                          refl_10cm

   REAL , DIMENSION( ims:ime , jms:jme ) , INTENT(IN) ::       ht

   LOGICAL, optional, INTENT(IN) :: wetscav_on

   ! LOCAL VARIABLES



   ! HM ADD GRAUPEL

! ADD SEDIMENTATION TENDENCIES (UNITS OF KG/KG/S)
! ADD CUMULUS TENDENCIES

! add cumulus tendencies

   REAL, DIMENSION(ims:ime, kms:kme, jms:jme), INTENT(IN):: &
      qrcuten, qscuten, qicuten

  LOGICAL, INTENT(IN), OPTIONAL ::                F_QNDROP  ! wrf-chem
  LOGICAL :: flag_qndrop  ! wrf-chem
  integer :: iinum ! wrf-chem

! wrf-chem
! HM add reflectivity      
   REAL, DIMENSION(kts:kte) :: dBZ
! host copies of pool rows for refl10cm_hm (the radar path stays on the host)
   REAL, DIMENSION(kts:kte) :: rqv1d, rqr1d, rnr1d, rqs1d, rns1d, rqg1d, rng1d, rt1d, rp1d
                          
   REAL PRECPRT1D, SNOWRT1D, SNOWPRT1D, GRPLPRT1D ! hm added 7/13/13

   INTEGER I,K,J
   INTEGER islot
   LOGICAL morr_gpu
   INTEGER ni_, ncol, c0, nb, ic, lin, isp, kl
   INTEGER, PARAMETER :: MORR_NBIN_MAX = 8192
   INTEGER kbt
   INTEGER :: binpos(0:MORR_NBIN_MAX), nbin, kb, ncnt, nk

   REAL DT

   LOGICAL, OPTIONAL, INTENT(IN) :: diagflag
   INTEGER, OPTIONAL, INTENT(IN) :: do_radar_ref

   LOGICAL :: has_wetscav

! below for wrf-chem
   flag_qndrop = .false.
   IF ( PRESENT ( f_qndrop ) ) flag_qndrop = f_qndrop
!!!!!!!!!!!!!!!!!!!!!!

   IF( PRESENT( wetscav_on ) ) THEN
     has_wetscav = wetscav_on
   ELSE
     has_wetscav = .false.
   ENDIF

   ! Initialize tendencies (all set to 0) and transfer
   ! array to local variables
   DT = DT_IN   


! NOTE: WVAR NOT CURRENTLY USED IN CODE !!!!!!!!!!
! currently assign wvar to 0.5 m/s (not coupled with PBL scheme)


! currently mixing of number concentrations also is neglected (not coupled with PBL schemes)


! PHASE 58: HOST PATH (STEP-1 COLUMN LOOP) FOR THE WRF-CHEM / QNDROP PATH, WHEN ANY WRF-CHEM OUTPUT
! (QLSINK, PRECR, PRECI, PRECS, PRECG) IS PRESENT, AND ON RADAR-REFLECTIVITY DIAGNOSTIC STEPS;
! OTHERWISE THE DEVICE PATH BELOW.
   morr_gpu = .NOT. flag_qndrop
   IF (PRESENT(QLSINK) .OR. PRESENT(PRECR) .OR. PRESENT(PRECI) .OR. PRESENT(PRECS) .OR. PRESENT(PRECG)) &
      morr_gpu = .false.
   IF (PRESENT(diagflag)) THEN
      IF (diagflag) THEN
         IF (PRESENT(do_radar_ref)) THEN
            IF (do_radar_ref == 1) morr_gpu = .false.
         ENDIF
      ENDIF
   ENDIF
#if (WRF_CHEM == 1)
   morr_gpu = .false.
#endif

   IF (.NOT. morr_gpu) THEN
   islot = 1
   CALL morr_ws_alloc(kts, kte, 1)

   do i=its,ite      ! i loop (east-west)
   do j=jts,jte      ! j loop (north-south)
   !
   ! Transfer 3D arrays into 1D for microphysical calculations
   !

! hm , initialize 1d tendency arrays to zero

      do k=kts,kte   ! k loop (vertical)

          mw_qc3dten(islot,k)  = 0.
          mw_qi3dten(islot,k)  = 0.
          mw_qni3dten(islot,k) = 0.
          mw_qr3dten(islot,k)  = 0.
          mw_ni3dten(islot,k)  = 0.
          mw_ns3dten(islot,k)  = 0.
          mw_nr3dten(islot,k)  = 0.
          mw_t3dten(islot,k)   = 0.
          mw_qv3dten(islot,k)  = 0.
          mw_nc3dten(islot,k) = 0. ! wrf-chem

          mw_qc3d(islot,k)       = QC(i,k,j)
          mw_qi3d(islot,k)       = QI(i,k,j)
          mw_qni3d(islot,k)       = QS(i,k,j)
          mw_qr3d(islot,k)       = QR(i,k,j)

          mw_ni3d(islot,k)       = NI(i,k,j)

          mw_ns3d(islot,k)       = NS(i,k,j)
          mw_nr3d(islot,k)       = NR(i,k,j)
! HM ADD GRAUPEL
          mw_qg3d(islot,K)       = QG(I,K,j)
          mw_ng3d(islot,K)       = NG(I,K,j)
          mw_qg3dten(islot,K)  = 0.
          mw_ng3dten(islot,K)  = 0.

          mw_t3d(islot,k) = TH(i,k,j)*PII(i,k,j)
          mw_qv3d(islot,k)       = QV(i,k,j)
          mw_pres(islot,k)        = P(i,k,j)
          mw_dzq(islot,k)       = DZ(i,k,j)
          mw_w3d(islot,k)        = W(i,k,j)
          mw_wvar(islot,k) = 0.5
! add cumulus tendencies, already decoupled
          mw_qrcu1d(islot,k)     = qrcuten(i,k,j)
          mw_qscu1d(islot,k)     = qscuten(i,k,j)
          mw_qicu1d(islot,k)     = qicuten(i,k,j)
      end do  !jdf added this
! below for wrf-chem
   IF (flag_qndrop .AND. PRESENT( qndrop )) THEN
      iact = 3
      DO k = kts, kte
         mw_nc3d(islot,k)=qndrop(i,k,j)
         iinum=0
      ENDDO
   ELSE
      DO k = kts, kte
         mw_nc3d(islot,k)=0. ! temporary placeholder, set to constant in microphysics subroutine
         iinum=1
      ENDDO
   ENDIF

!jdf  end do

      call MORR_TWO_MOMENT_MICRO(PRECPRT1D,SNOWRT1D,                                     &
       SNOWPRT1D,GRPLPRT1D,                 & ! hm added 7/13/13
       DT,                                                                               &
                                            IMS,IME, JMS,JME, KMS,KME,                   &
                                            ITS,ITE, JTS,JTE, KTS,KTE,                   &
                                  iinum, islot                                           & !wrf-chem
#if (WRF_CHEM == 1)
                                  ,has_wetscav & !wrf-chem
#endif
                       )

   !
   ! Transfer 1D arrays back into 3D arrays
   !
      do k=kts,kte

! hm, add tendencies to update global variables 
! HM, TENDENCIES FOR Q AND N NOW ADDED IN M2005MICRO, SO WE
! ONLY NEED TO TRANSFER 1D VARIABLES BACK TO 3D

          QC(i,k,j)        = mw_qc3d(islot,k)
          QI(i,k,j)        = mw_qi3d(islot,k)
          QS(i,k,j)        = mw_qni3d(islot,k)
          QR(i,k,j)        = mw_qr3d(islot,k)
          NI(i,k,j)        = mw_ni3d(islot,k)
          NS(i,k,j)        = mw_ns3d(islot,k)          
          NR(i,k,j)        = mw_nr3d(islot,k)
	  QG(I,K,j)        = mw_qg3d(islot,K)
          NG(I,K,j)        = mw_ng3d(islot,K)

          TH(I,K,J)        = mw_t3d(islot,k)/PII(i,k,j) ! CONVERT TEMP BACK TO POTENTIAL TEMP
          QV(i,k,j)        = mw_qv3d(islot,k)


! wrf-chem
          IF (flag_qndrop .AND. PRESENT( qndrop )) THEN
             qndrop(i,k,j) = mw_nc3d(islot,k)
!jdf         CSED3D(I,K,J) = CSED(K)
          END IF
          IF ( PRESENT( QLSINK ) ) THEN
             if(qc(i,k,j)>1.e-10) then
                QLSINK(I,K,J)  = mw_c2prec(islot,K)/QC(I,K,J)
             else
                QLSINK(I,K,J)  = 0.0
             endif
          END IF
          IF ( PRESENT( PRECR ) ) PRECR(I,K,J) = mw_rsed(islot,K)
          IF ( PRESENT( PRECI ) ) PRECI(I,K,J) = mw_ised(islot,K)
          IF ( PRESENT( PRECS ) ) PRECS(I,K,J) = mw_ssed(islot,K)
          IF ( PRESENT( PRECG ) ) PRECG(I,K,J) = mw_gsed(islot,K)
! EFFECTIVE RADIUS FOR RADIATION CODE (currently not coupled)
! HM, ADD LIMIT TO PREVENT BLOWING UP OPTICAL PROPERTIES, 8/18/07
!          EFFCS(I,K,J)     = MIN(EFFC(I,K,J),50.)
!          EFFCS(I,K,J)     = MAX(EFFCS(I,K,J),1.)
!          EFFIS(I,K,J)     = MIN(EFFI(I,K,J),130.)
!          EFFIS(I,K,J)     = MAX(EFFIS(I,K,J),13.)

#if ( WRF_CHEM == 1)
           IF ( has_wetscav ) THEN
             IF ( PRESENT( rainprod ) ) rainprod(i,k,j) = mw_rainprod(islot,k)
             IF ( PRESENT( evapprod ) ) evapprod(i,k,j) = mw_evapprod(islot,k)
           ENDIF
#endif

      end do

! hm modified so that m2005 precip variables correctly match wrf precip variables
      RAINNC(i,j) = RAINNC(I,J)+PRECPRT1D
      RAINNCV(i,j) = PRECPRT1D
! hm, added 7/13/13
      SNOWNC(i,j) = SNOWNC(I,J)+SNOWPRT1D
      SNOWNCV(i,j) = SNOWPRT1D
      GRAUPELNC(i,j) = GRAUPELNC(I,J)+GRPLPRT1D
      GRAUPELNCV(i,j) = GRPLPRT1D
      SR(i,j) = SNOWRT1D/(PRECPRT1D+1.E-12)

!+---+-----------------------------------------------------------------+
         IF ( PRESENT (diagflag) ) THEN
         if (diagflag .and. do_radar_ref == 1) then
          do k = kts, kte
             rqv1d(k) = mw_qv3d(islot,k)
             rqr1d(k) = mw_qr3d(islot,k)
             rnr1d(k) = mw_nr3d(islot,k)
             rqs1d(k) = mw_qni3d(islot,k)
             rns1d(k) = mw_ns3d(islot,k)
             rqg1d(k) = mw_qg3d(islot,k)
             rng1d(k) = mw_ng3d(islot,k)
             rt1d(k) = mw_t3d(islot,k)
             rp1d(k) = mw_pres(islot,k)
          enddo
          call refl10cm_hm (rqv1d, rqr1d, rnr1d, rqs1d, rns1d, rqg1d, rng1d,   &
                      rt1d, rp1d, dBZ, kts, kte, i, j)
          do k = kts, kte
             refl_10cm(i,k,j) = MAX(-35., dBZ(k))
          enddo
         endif
         ENDIF
!+---+-----------------------------------------------------------------+

   end do
   end do   
   ELSE
! DEVICE PATH: POOL SLOT ISLOT = INDEX OF THE COLUMN WITHIN A BATCH OF AT MOST morr_nslot_max COLUMNS. PER BATCH FIVE
! KERNELS RUN ONE AFTER THE OTHER: GATHER (ONE THREAD PER COLUMN), FIRST K LOOP (PER LEVEL AND COLUMN), SEDIMENTATION
! PREPARATION (PER COLUMN), FALLOUT SUBSTEPS (PER SPECIES AND COLUMN), PRECIPITATION SUMS + FINAL K LOOP + SCATTER
! (PER COLUMN). SEE iphase IN MORR_TWO_MOMENT_MICRO_DEV.
! COLUMNS. GATHER, MICRO, SCATTER AND PRECIPITATION ACCUMULATION ARE THE HOST STATEMENTS ABOVE (NO QNDROP,
! QLSINK, PREC* OR WRF-CHEM OUTPUTS ON THIS PATH).
   ni_ = ite-its+1
   ncol = ni_*(jte-jts+1)
   CALL morr_ws_alloc(kts, kte, MIN(ncol, morr_nslot_max))
   IF (ALLOCATED(morr_ns)) THEN
      IF (SIZE(morr_ns) < MIN(ncol, morr_nslot_max)) DEALLOCATE(morr_ns, morr_kt, morr_ks, morr_pf)
   ENDIF
   IF (.NOT. ALLOCATED(morr_ns)) ALLOCATE(morr_ns(MIN(ncol, morr_nslot_max)), morr_kt(MIN(ncol, morr_nslot_max)), &
      morr_ks(MIN(ncol, morr_nslot_max),5), morr_pf(MIN(ncol, morr_nslot_max),MAX(morr_nsmax,4),5))
   IF (ALLOCATED(morr_l1)) THEN
      IF (SIZE(morr_l1,1) < MIN(ncol, morr_nslot_max) .OR. LBOUND(morr_l1,2) /= kts .OR. &
          UBOUND(morr_l1,2) /= kte) DEALLOCATE(morr_l1)
   ENDIF
   IF (.NOT. ALLOCATED(morr_l1)) ALLOCATE(morr_l1(MIN(ncol, morr_nslot_max), kts:kte))
! PHASE 58 TUNE PERM: KEY = (HIGHEST, LOWEST) LEVEL WITH ANY HYDROMETEOR >= QSMALL, HIGHEST TOP FIRST, THEN LOWEST
! BOTTOM FIRST, SO THAT NEIGHBOURING THREADS LOOP OVER THE SAME LEVELS; COUNTING SORT (DESCENDING KEY, RASTER
! ORDER WITHIN A KEY) GIVES morr_perm; THREAD IC OF A BATCH DOES COLUMN morr_perm(C0+IC-1). EACH COLUMN
! ARITHMETIC IS UNCHANGED; ONLY WHICH THREAD (AND POOL SLOT) DOES IT.
   IF (ALLOCATED(morr_perm)) THEN
      IF (SIZE(morr_perm) < ncol) THEN
         DEALLOCATE(morr_key, morr_perm)
         morr_perm_n = -1
      ENDIF
   ENDIF
   IF (.NOT. ALLOCATED(morr_perm)) ALLOCATE(morr_key(ncol), morr_perm(ncol))
   nbin = (kte - kts + 1)*(kte - kts + 3)
   IF (MOD(morr_ncall, morr_perm_every) == 0 .OR. morr_perm_n /= ncol) THEN
   IF (nbin <= MORR_NBIN_MAX) THEN
!$acc parallel loop gang vector private(i, j, k, nk, kbt)
      DO lin = 1, ncol
         j = jts + (lin-1)/ni_
         i = its + MOD(lin-1, ni_)
         nk = 0
         kbt = 0
         DO k = kts, kte
            IF (QC(i,k,j).GE.QSMALL .OR. QI(i,k,j).GE.QSMALL .OR. QS(i,k,j).GE.QSMALL .OR.          &
                QR(i,k,j).GE.QSMALL .OR. QG(i,k,j).GE.QSMALL) THEN
               nk = k - kts + 1
               IF (kbt == 0) kbt = k - kts + 1
            ENDIF
         ENDDO
         IF (nk > 0) nk = nk*(kte-kts+2) + (kte-kts+2-kbt)
         morr_key(lin) = nk
      ENDDO
!$acc update self(morr_key(1:ncol))
      binpos(0:nbin) = 0
      DO lin = 1, ncol
         binpos(morr_key(lin)) = binpos(morr_key(lin)) + 1
      ENDDO
      nk = 1
      DO kb = nbin, 0, -1
         ncnt = binpos(kb)
         binpos(kb) = nk
         nk = nk + ncnt
      ENDDO
      DO lin = 1, ncol
         kb = morr_key(lin)
         morr_perm(binpos(kb)) = lin
         binpos(kb) = binpos(kb) + 1
      ENDDO
   ELSE
      DO lin = 1, ncol
         morr_perm(lin) = lin
      ENDDO
   ENDIF
!$acc update device(morr_perm(1:ncol))
   morr_perm_n = ncol
   ENDIF
   morr_ncall = morr_ncall + 1
   DO c0 = 1, ncol, morr_nslot_max
      nb = MIN(morr_nslot_max, ncol-c0+1)
! GATHER
!$acc parallel loop gang vector default(present) &
!$acc& private(i, j, k, islot, lin, iinum, PRECPRT1D, SNOWRT1D, SNOWPRT1D, GRPLPRT1D)
      DO ic = 1, nb
      islot = ic
      lin = morr_perm(c0 + ic - 1)
      j = jts + (lin-1)/ni_
      i = its + MOD(lin-1, ni_)
      do k=kts,kte   ! k loop (vertical)

          mw_qc3dten(islot,k)  = 0.
          mw_qi3dten(islot,k)  = 0.
          mw_qni3dten(islot,k) = 0.
          mw_qr3dten(islot,k)  = 0.
          mw_ni3dten(islot,k)  = 0.
          mw_ns3dten(islot,k)  = 0.
          mw_nr3dten(islot,k)  = 0.
          mw_t3dten(islot,k)   = 0.
          mw_qv3dten(islot,k)  = 0.
          mw_nc3dten(islot,k) = 0. ! wrf-chem

          mw_qc3d(islot,k)       = QC(i,k,j)
          mw_qi3d(islot,k)       = QI(i,k,j)
          mw_qni3d(islot,k)       = QS(i,k,j)
          mw_qr3d(islot,k)       = QR(i,k,j)

          mw_ni3d(islot,k)       = NI(i,k,j)

          mw_ns3d(islot,k)       = NS(i,k,j)
          mw_nr3d(islot,k)       = NR(i,k,j)
! HM ADD GRAUPEL
          mw_qg3d(islot,K)       = QG(I,K,j)
          mw_ng3d(islot,K)       = NG(I,K,j)
          mw_qg3dten(islot,K)  = 0.
          mw_ng3dten(islot,K)  = 0.

          mw_t3d(islot,k) = TH(i,k,j)*PII(i,k,j)
          mw_qv3d(islot,k)       = QV(i,k,j)
          mw_pres(islot,k)        = P(i,k,j)
          mw_dzq(islot,k)       = DZ(i,k,j)
! add cumulus tendencies, already decoupled
          mw_qrcu1d(islot,k)     = qrcuten(i,k,j)
          mw_qscu1d(islot,k)     = qscuten(i,k,j)
          mw_qicu1d(islot,k)     = qicuten(i,k,j)
      end do  !jdf added this
      DO k = kts, kte
         mw_nc3d(islot,k)=0. ! temporary placeholder, set to constant in microphysics subroutine
         iinum=1
      ENDDO
      ENDDO
! FIRST K LOOP: ONE THREAD PER LEVEL AND COLUMN (THE LOOP BODY ONLY USES LEVEL K OF THE POOL)
!$acc parallel loop gang vector collapse(2) default(present) &
!$acc& private(islot, iinum, PRECPRT1D, SNOWRT1D, SNOWPRT1D, GRPLPRT1D)
      DO kl = kts, kte
      DO ic = 1, nb
      islot = ic
      iinum = 1
      call MORR_TWO_MOMENT_MICRO_DEV(PRECPRT1D,SNOWRT1D,                                 &
       SNOWPRT1D,GRPLPRT1D,                 & ! hm added 7/13/13
       DT,                                                                               &
                                            IMS,IME, JMS,JME, KMS,KME,                   &
                                            ITS,ITE, JTS,JTE, KTS,KTE,                   &
                                  iinum, islot, 4, 0, kl                                  & !wrf-chem
#if (WRF_CHEM == 1)
                                  ,has_wetscav & !wrf-chem
#endif
                       )
      ENDDO
      ENDDO
! SEDIMENTATION PREPARATION (AND THE SUBSTEPS OF COLUMNS WITH MORE THAN morr_nsmax OF THEM)
!$acc parallel loop gang vector default(present) &
!$acc& private(islot, iinum, PRECPRT1D, SNOWRT1D, SNOWPRT1D, GRPLPRT1D)
      DO ic = 1, nb
      islot = ic
      iinum = 1
      call MORR_TWO_MOMENT_MICRO_DEV(PRECPRT1D,SNOWRT1D,                                 &
       SNOWPRT1D,GRPLPRT1D,                 & ! hm added 7/13/13
       DT,                                                                               &
                                            IMS,IME, JMS,JME, KMS,KME,                   &
                                            ITS,ITE, JTS,JTE, KTS,KTE,                   &
                                  iinum, islot, 5, 0, 0                                  & !wrf-chem
#if (WRF_CHEM == 1)
                                  ,has_wetscav & !wrf-chem
#endif
                       )
      ENDDO
! FALLOUT SUBSTEPS: ONE THREAD PER SPECIES AND COLUMN
!$acc parallel loop gang vector collapse(2) default(present) &
!$acc& private(islot, iinum, PRECPRT1D, SNOWRT1D, SNOWPRT1D, GRPLPRT1D)
      DO isp = 1, 5
      DO ic = 1, nb
      islot = ic
      iinum = 1
      call MORR_TWO_MOMENT_MICRO_DEV(PRECPRT1D,SNOWRT1D,                                 &
       SNOWPRT1D,GRPLPRT1D,                 & ! hm added 7/13/13
       DT,                                                                               &
                                            IMS,IME, JMS,JME, KMS,KME,                   &
                                            ITS,ITE, JTS,JTE, KTS,KTE,                   &
                                  iinum, islot, 2, isp, 0                                  & !wrf-chem
#if (WRF_CHEM == 1)
                                  ,has_wetscav & !wrf-chem
#endif
                       )
      ENDDO
      ENDDO
! PRECIPITATION SUMS, FINAL K LOOP, SCATTER
!$acc parallel loop gang vector default(present) &
!$acc& private(i, j, k, islot, lin, iinum, PRECPRT1D, SNOWRT1D, SNOWPRT1D, GRPLPRT1D)
      DO ic = 1, nb
      islot = ic
      lin = morr_perm(c0 + ic - 1)
      j = jts + (lin-1)/ni_
      i = its + MOD(lin-1, ni_)
      iinum = 1
      call MORR_TWO_MOMENT_MICRO_DEV(PRECPRT1D,SNOWRT1D,                                 &
       SNOWPRT1D,GRPLPRT1D,                 & ! hm added 7/13/13
       DT,                                                                               &
                                            IMS,IME, JMS,JME, KMS,KME,                   &
                                            ITS,ITE, JTS,JTE, KTS,KTE,                   &
                                  iinum, islot, 3, 0, 0                                  & !wrf-chem
#if (WRF_CHEM == 1)
                                  ,has_wetscav & !wrf-chem
#endif
                       )
      do k=kts,kte
          QC(i,k,j)        = mw_qc3d(islot,k)
          QI(i,k,j)        = mw_qi3d(islot,k)
          QS(i,k,j)        = mw_qni3d(islot,k)
          QR(i,k,j)        = mw_qr3d(islot,k)
          NI(i,k,j)        = mw_ni3d(islot,k)
          NS(i,k,j)        = mw_ns3d(islot,k)          
          NR(i,k,j)        = mw_nr3d(islot,k)
	  QG(I,K,j)        = mw_qg3d(islot,K)
          NG(I,K,j)        = mw_ng3d(islot,K)

          TH(I,K,J)        = mw_t3d(islot,k)/PII(i,k,j) ! CONVERT TEMP BACK TO POTENTIAL TEMP
          QV(i,k,j)        = mw_qv3d(islot,k)
      end do
! hm modified so that m2005 precip variables correctly match wrf precip variables
      RAINNC(i,j) = RAINNC(I,J)+PRECPRT1D
      RAINNCV(i,j) = PRECPRT1D
! hm, added 7/13/13
      SNOWNC(i,j) = SNOWNC(I,J)+SNOWPRT1D
      SNOWNCV(i,j) = SNOWPRT1D
      GRAUPELNC(i,j) = GRAUPELNC(I,J)+GRPLPRT1D
      GRAUPELNCV(i,j) = GRPLPRT1D
      SR(i,j) = SNOWRT1D/(PRECPRT1D+1.E-12)
      ENDDO
   ENDDO
   ENDIF

END SUBROUTINE MP_MORR_TWO_MOMENT

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
      SUBROUTINE MORR_TWO_MOMENT_MICRO(PRECRT,SNOWRT,            &
       SNOWPRT,GRPLPRT,                & ! hm added 7/13/13
       DT,                                                   &
                                            IMS,IME, JMS,JME, KMS,KME,           &
                                            ITS,ITE, JTS,JTE, KTS,KTE,           &
                        iinum, islot & ! wrf-chem
#if (WRF_CHEM == 1)
        ,has_wetscav &
#endif
                        )
!$acc routine seq

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
! THIS PROGRAM IS THE MAIN TWO-MOMENT MICROPHYSICS SUBROUTINE DESCRIBED BY
! MORRISON ET AL. 2005 JAS AND MORRISON ET AL. 2009 MWR

! THIS SCHEME IS A BULK DOUBLE-MOMENT SCHEME THAT PREDICTS MIXING
! RATIOS AND NUMBER CONCENTRATIONS OF FIVE HYDROMETEOR SPECIES:
! CLOUD DROPLETS, CLOUD (SMALL) ICE, RAIN, SNOW, AND GRAUPEL/HAIL.

! CODE STRUCTURE: MAIN SUBROUTINE IS 'MORR_TWO_MOMENT'. ALSO INCLUDED IN THIS FILE IS
! 'FUNCTION POLYSVP', 'FUNCTION DERF1', AND
! 'FUNCTION GAMMA'.

! NOTE: THIS SUBROUTINE USES 1D ARRAY IN VERTICAL (COLUMN), EVEN THOUGH VARIABLES ARE CALLED '3D'......

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC

! DECLARATIONS

      IMPLICIT NONE

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
! THESE VARIABLES BELOW MUST BE LINKED WITH THE MAIN MODEL.
! DEFINE ARRAY SIZES

! INPUT NUMBER OF GRID CELLS

! INPUT/OUTPUT PARAMETERS                                 ! DESCRIPTION (UNITS)
      INTEGER, INTENT( IN)  :: IMS,IME, JMS,JME, KMS,KME,          &
                               ITS,ITE, JTS,JTE, KTS,KTE
      INTEGER, INTENT(IN) :: islot          ! POOL SLOT (ROW) OF THIS COLUMN

! below for wrf-chem
      integer, intent(in) :: iinum

! HM ADDED GRAUPEL VARIABLES

! HM, ADD 1/16/07, SEDIMENTATION TENDENCIES FOR MIXING RATIO


! hm add cumulus tendencies for precip

! OUTPUT VARIABLES

        REAL PRECRT                ! TOTAL PRECIP PER TIME STEP (mm)
        REAL SNOWRT                ! SNOW PER TIME STEP (mm)
! hm added 7/13/13
        REAL SNOWPRT      ! TOTAL CLOUD ICE PLUS SNOW PER TIME STEP (mm)
	REAL GRPLPRT	  ! TOTAL GRAUPEL PER TIME STEP (mm)


! MODEL INPUT PARAMETERS (FORMERLY IN COMMON BLOCKS)

        REAL DT         ! MODEL TIME STEP (SEC)

#if (WRF_CHEM == 1)
      LOGICAL, INTENT(IN) :: has_wetscav
#endif


!.....................................................................................................
! LOCAL VARIABLES: ALL PARAMETERS BELOW ARE LOCAL TO SCHEME AND DON'T NEED TO COMMUNICATE WITH THE
! REST OF THE MODEL.

! SIZE PARAMETER VARIABLES


! MICROPHYSICAL PROCESSES

! HM ADDED 12/13/06
! HM ADDED GRAUPEL PROCESSES

! TIME-VARYING ATMOSPHERIC PARAMETERS


! TIME-VARYING MICROPHYSICS PARAMETERS

     REAL    NACNT                    ! NUMBER OF CONTACT IN
     REAL    FMULT                    ! TEMP.-DEP. PARAMETER FOR RIME-SPLINTERING
     REAL    COFFI                    ! ICE AUTOCONVERSION PARAMETER

! FALL SPEED WORKING VARIABLES (DEFINED IN CODE)

      REAL UNI, UMI,UMR
      REAL RGVM
      REAL FALTNDR,FALTNDI,FALTNDNI,RHO2
      REAL UMS,UNS
      REAL FALTNDS,FALTNDNS,UNR,FALTNDG,FALTNDNG
      REAL UNC,UMC,UNG,UMG
      REAL FALTNDC,FALTNDNC
      REAL FALTNDNR

! FALL-SPEED PARAMETER 'A' WITH AIR DENSITY CORRECTION


! EXTERNAL FUNCTION CALL RETURN VARIABLES

!      REAL GAMMA,      ! EULER GAMMA FUNCTION
!      REAL POLYSVP,    ! SAT. PRESSURE FUNCTION
!      REAL DERF1        ! ERROR FUNCTION

! DUMMY VARIABLES

     REAL DUM,DUM1,DUM2,DUMT,DUMQV,DUMQSS,DUMQSI,DUMS

! PROGNOSTIC SUPERSATURATION

     REAL DQSDT    ! CHANGE OF SAT. MIX. RAT. WITH TEMPERATURE
     REAL DQSIDT   ! CHANGE IN ICE SAT. MIXING RAT. WITH T
     REAL EPSI     ! 1/PHASE REL. TIME (SEE M2005), ICE
     REAL EPSS     ! 1/PHASE REL. TIME (SEE M2005), SNOW
     REAL EPSR     ! 1/PHASE REL. TIME (SEE M2005), RAIN
     REAL EPSG     ! 1/PHASE REL. TIME (SEE M2005), GRAUPEL

! NEW DROPLET ACTIVATION VARIABLES
     REAL TAUC     ! PHASE REL. TIME (SEE M2005), DROPLETS
     REAL TAUR     ! PHASE REL. TIME (SEE M2005), RAIN
     REAL TAUI     ! PHASE REL. TIME (SEE M2005), CLOUD ICE
     REAL TAUS     ! PHASE REL. TIME (SEE M2005), SNOW
     REAL TAUG     ! PHASE REL. TIME (SEE M2005), GRAUPEL
     REAL DUMACT,DUM3

! COUNTING/INDEX VARIABLES

     INTEGER K,NSTEP,N ! ,I

! LTRUE IS ONLY USED TO SPEED UP THE CODE !!
! LTRUE, SWITCH = 0, NO HYDROMETEORS IN COLUMN, 
!               = 1, HYDROMETEORS IN COLUMN

      INTEGER LTRUE

! DROPLET ACTIVATION/FREEZING AEROSOL


     REAL    CT      ! DROPLET ACTIVATION PARAMETER
     REAL    TEMP1   ! DUMMY TEMPERATURE
     REAL    SAT1    ! DUMMY SATURATION
     REAL    SIGVL   ! SURFACE TENSION LIQ/VAPOR
     REAL    KEL     ! KELVIN PARAMETER
     REAL    KC2     ! TOTAL ICE NUCLEATION RATE

       REAL CRY,KRY   ! AEROSOL ACTIVATION PARAMETERS

! MORE WORKING/DUMMY VARIABLES

     REAL DUMQI,DUMNI,DC0,DS0,DG0
     REAL DUMQC,DUMQR,RATIO,SUM_DEP,FUDGEF

! EFFECTIVE VERTICAL VELOCITY  (M/S)
     REAL WEF

! WORKING PARAMETERS FOR ICE NUCLEATION

      REAL ANUC,BNUC

! WORKING PARAMETERS FOR AEROSOL ACTIVATION

        REAL AACT,GAMM,GG,PSI,ETA1,ETA2,SM1,SM2,SMAX,UU1,UU2,ALPHA

! DUMMY SIZE DISTRIBUTION PARAMETERS

        REAL DLAMS,DLAMR,DLAMI,DLAMC,DLAMG,LAMMAX,LAMMIN

        INTEGER IDROP

! FOR WRF-CHEM
#if (WRF_CHEM == 1)
#endif

! comment lines for wrf-chem since these are intent(in) in that case
!       REAL, DIMENSION(KTS:KTE) ::  NC3DTEN            ! CLOUD DROPLET NUMBER CONCENTRATION (1/KG/S)
!       REAL, DIMENSION(KTS:KTE) ::  NC3D               ! CLOUD DROPLET NUMBER CONCENTRATION (1/KG)

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC

! SET LTRUE INITIALLY TO 0

         LTRUE = 0

! ATMOSPHERIC PARAMETERS THAT VARY IN TIME AND HEIGHT
         DO K = KTS,KTE

! NC3DTEN LOCAL ARRAY INITIALIZED
               mw_nc3dten(islot,K) = 0.
! INITIALIZE VARIABLES FOR WRF-CHEM OUTPUT TO ZERO

		mw_c2prec(islot,K)=0.
		mw_csed(islot,K)=0.
		mw_ised(islot,K)=0.
		mw_ssed(islot,K)=0.
		mw_gsed(islot,K)=0.
		mw_rsed(islot,K)=0.

#if (WRF_CHEM == 1)
         mw_rainprod(islot,K) = 0.
         mw_evapprod(islot,K) = 0.
         mw_tqimelt(islot,K)  = 0.
         mw_prc(islot,K)      = 0.
         mw_pra(islot,K)      = 0.
#endif

! LATENT HEAT OF VAPORATION

            mw_xxlv(islot,K) = 3.1484E6-2370.*mw_t3d(islot,K)

! LATENT HEAT OF SUBLIMATION

            mw_xxls(islot,K) = 3.15E6-2370.*mw_t3d(islot,K)+0.3337E6

            mw_cpm(islot,K) = CP*(1.+0.887*mw_qv3d(islot,K))

! SATURATION VAPOR PRESSURE AND MIXING RATIO

! hm, add fix for low pressure, 5/12/10

            mw_evs(islot,K) = min(0.99*mw_pres(islot,k),POLYSVP(mw_t3d(islot,K),0))   ! PA
            mw_eis(islot,K) = min(0.99*mw_pres(islot,k),POLYSVP(mw_t3d(islot,K),1))   ! PA

! MAKE SURE ICE SATURATION DOESN'T EXCEED WATER SAT. NEAR FREEZING

            IF (mw_eis(islot,K).GT.mw_evs(islot,K)) mw_eis(islot,K) = mw_evs(islot,K)

            mw_qvs(islot,K) = EP_2*mw_evs(islot,K)/(mw_pres(islot,K)-mw_evs(islot,K))
            mw_qvi(islot,K) = EP_2*mw_eis(islot,K)/(mw_pres(islot,K)-mw_eis(islot,K))

            mw_qvqvs(islot,K) = mw_qv3d(islot,K)/mw_qvs(islot,K)
            mw_qvqvsi(islot,K) = mw_qv3d(islot,K)/mw_qvi(islot,K)

! AIR DENSITY

            mw_rho(islot,K) = mw_pres(islot,K)/(R*mw_t3d(islot,K))

! ADD NUMBER CONCENTRATION DUE TO CUMULUS TENDENCY
! ASSUME N0 ASSOCIATED WITH CUMULUS PARAM RAIN IS 10^7 M^-4
! ASSUME N0 ASSOCIATED WITH CUMULUS PARAM SNOW IS 2 X 10^7 M^-4
! FOR DETRAINED CLOUD ICE, ASSUME MEAN VOLUME DIAM OF 80 MICRON

            IF (mw_qrcu1d(islot,K).GE.1.E-10) THEN
            DUM=1.8e5*(mw_qrcu1d(islot,K)*DT/(PI*RHOW*mw_rho(islot,K)**3))**0.25
            mw_nr3d(islot,K)=mw_nr3d(islot,K)+DUM
            END IF
            IF (mw_qscu1d(islot,K).GE.1.E-10) THEN
            DUM=3.e5*(mw_qscu1d(islot,K)*DT/(CONS1*mw_rho(islot,K)**3))**(1./(DS+1.))
            mw_ns3d(islot,K)=mw_ns3d(islot,K)+DUM
            END IF
            IF (mw_qicu1d(islot,K).GE.1.E-10) THEN
            DUM=mw_qicu1d(islot,K)*DT/(CI*(80.E-6)**DI)
            mw_ni3d(islot,K)=mw_ni3d(islot,K)+DUM
            END IF

! AT SUBSATURATION, REMOVE SMALL AMOUNTS OF CLOUD/PRECIP WATER
! hm modify 7/0/09 change limit to 1.e-8

             IF (mw_qvqvs(islot,K).LT.0.9) THEN
               IF (mw_qr3d(islot,K).LT.1.E-8) THEN
                  mw_qv3d(islot,K)=mw_qv3d(islot,K)+mw_qr3d(islot,K)
                  mw_t3d(islot,K)=mw_t3d(islot,K)-mw_qr3d(islot,K)*mw_xxlv(islot,K)/mw_cpm(islot,K)
                  mw_qr3d(islot,K)=0.
               END IF
               IF (mw_qc3d(islot,K).LT.1.E-8) THEN
                  mw_qv3d(islot,K)=mw_qv3d(islot,K)+mw_qc3d(islot,K)
                  mw_t3d(islot,K)=mw_t3d(islot,K)-mw_qc3d(islot,K)*mw_xxlv(islot,K)/mw_cpm(islot,K)
                  mw_qc3d(islot,K)=0.
               END IF
             END IF

             IF (mw_qvqvsi(islot,K).LT.0.9) THEN
               IF (mw_qi3d(islot,K).LT.1.E-8) THEN
                  mw_qv3d(islot,K)=mw_qv3d(islot,K)+mw_qi3d(islot,K)
                  mw_t3d(islot,K)=mw_t3d(islot,K)-mw_qi3d(islot,K)*mw_xxls(islot,K)/mw_cpm(islot,K)
                  mw_qi3d(islot,K)=0.
               END IF
               IF (mw_qni3d(islot,K).LT.1.E-8) THEN
                  mw_qv3d(islot,K)=mw_qv3d(islot,K)+mw_qni3d(islot,K)
                  mw_t3d(islot,K)=mw_t3d(islot,K)-mw_qni3d(islot,K)*mw_xxls(islot,K)/mw_cpm(islot,K)
                  mw_qni3d(islot,K)=0.
               END IF
               IF (mw_qg3d(islot,K).LT.1.E-8) THEN
                  mw_qv3d(islot,K)=mw_qv3d(islot,K)+mw_qg3d(islot,K)
                  mw_t3d(islot,K)=mw_t3d(islot,K)-mw_qg3d(islot,K)*mw_xxls(islot,K)/mw_cpm(islot,K)
                  mw_qg3d(islot,K)=0.
               END IF
             END IF

! HEAT OF FUSION

            mw_xlf(islot,K) = mw_xxls(islot,K)-mw_xxlv(islot,K)

!..................................................................
! IF MIXING RATIO < QSMALL SET MIXING RATIO AND NUMBER CONC TO ZERO

       IF (mw_qc3d(islot,K).LT.QSMALL) THEN
         mw_qc3d(islot,K) = 0.
         mw_nc3d(islot,K) = 0.
         mw_effc(islot,K) = 0.
       END IF
       IF (mw_qr3d(islot,K).LT.QSMALL) THEN
         mw_qr3d(islot,K) = 0.
         mw_nr3d(islot,K) = 0.
         mw_effr(islot,K) = 0.
       END IF
       IF (mw_qi3d(islot,K).LT.QSMALL) THEN
         mw_qi3d(islot,K) = 0.
         mw_ni3d(islot,K) = 0.
         mw_effi(islot,K) = 0.
       END IF
       IF (mw_qni3d(islot,K).LT.QSMALL) THEN
         mw_qni3d(islot,K) = 0.
         mw_ns3d(islot,K) = 0.
         mw_effs(islot,K) = 0.
       END IF
       IF (mw_qg3d(islot,K).LT.QSMALL) THEN
         mw_qg3d(islot,K) = 0.
         mw_ng3d(islot,K) = 0.
         mw_effg(islot,K) = 0.
       END IF

! INITIALIZE SEDIMENTATION TENDENCIES FOR MIXING RATIO

      mw_qrsten(islot,K) = 0.
      mw_qisten(islot,K) = 0.
      mw_qnisten(islot,K) = 0.
      mw_qcsten(islot,K) = 0.
      mw_qgsten(islot,K) = 0.

!..................................................................
! MICROPHYSICS PARAMETERS VARYING IN TIME/HEIGHT

! fix 053011
            mw_mu(islot,K) = 1.496E-6*mw_t3d(islot,K)**1.5/(mw_t3d(islot,K)+120.)

! FALL SPEED WITH DENSITY CORRECTION (HEYMSFIELD AND BENSSEMER 2006)

            DUM = (RHOSU/mw_rho(islot,K))**0.54

! fix 053011
!            AIN(K) = DUM*AI
! AA revision 4/1/11: Ikawa and Saito 1991 air-density correction 
            mw_ain(islot,K) = (RHOSU/mw_rho(islot,K))**0.35*AI
            mw_arn(islot,K) = DUM*AR
            mw_asn(islot,K) = DUM*AS
!            ACN(K) = DUM*AC
! AA revision 4/1/11: temperature-dependent Stokes fall speed
            mw_acn(islot,K) = G*RHOW/(18.*mw_mu(islot,K))
! HM ADD GRAUPEL 8/28/06
            mw_agn(islot,K) = DUM*AG

!hm 4/7/09 bug fix, initialize lami to prevent later division by zero
            mw_lami(islot,K)=0.

!..................................
! IF THERE IS NO CLOUD/PRECIP WATER, AND IF SUBSATURATED, THEN SKIP MICROPHYSICS
! FOR THIS LEVEL

            IF (mw_qc3d(islot,K).LT.QSMALL.AND.mw_qi3d(islot,K).LT.QSMALL.AND.mw_qni3d(islot,K).LT.QSMALL &
                 .AND.mw_qr3d(islot,K).LT.QSMALL.AND.mw_qg3d(islot,K).LT.QSMALL) THEN
                 IF (mw_t3d(islot,K).LT.273.15.AND.mw_qvqvsi(islot,K).LT.0.999) GOTO 200
                 IF (mw_t3d(islot,K).GE.273.15.AND.mw_qvqvs(islot,K).LT.0.999) GOTO 200
            END IF

! THERMAL CONDUCTIVITY FOR AIR

! fix 053011
            mw_kap(islot,K) = 1.414E3*mw_mu(islot,K)

! DIFFUSIVITY OF WATER VAPOR

            mw_dv(islot,K) = 8.794E-5*mw_t3d(islot,K)**1.81/mw_pres(islot,K)

! SCHMIT NUMBER

! fix 053011
            mw_sc(islot,K) = mw_mu(islot,K)/(mw_rho(islot,K)*mw_dv(islot,K))

! PSYCHOMETIC CORRECTIONS

! RATE OF CHANGE SAT. MIX. RATIO WITH TEMPERATURE

            DUM = (RV*mw_t3d(islot,K)**2)

            DQSDT = mw_xxlv(islot,K)*mw_qvs(islot,K)/DUM
            DQSIDT =  mw_xxls(islot,K)*mw_qvi(islot,K)/DUM

            mw_abi(islot,K) = 1.+DQSIDT*mw_xxls(islot,K)/mw_cpm(islot,K)
            mw_ab(islot,K) = 1.+DQSDT*mw_xxlv(islot,K)/mw_cpm(islot,K)

! 
!.....................................................................
!.....................................................................
! CASE FOR TEMPERATURE ABOVE FREEZING

            IF (mw_t3d(islot,K).GE.273.15) THEN

!......................................................................
!HM ADD, ALLOW FOR CONSTANT DROPLET NUMBER
! INUM = 0, PREDICT DROPLET NUMBER
! INUM = 1, SET CONSTANT DROPLET NUMBER

         IF (iinum.EQ.1) THEN
! CONVERT NDCNST FROM CM-3 TO KG-1
            mw_nc3d(islot,K)=NDCNST*1.E6/mw_rho(islot,K)
         END IF

! GET SIZE DISTRIBUTION PARAMETERS

! MELT VERY SMALL SNOW AND GRAUPEL MIXING RATIOS, ADD TO RAIN
       IF (mw_qni3d(islot,K).LT.1.E-6) THEN
          mw_qr3d(islot,K)=mw_qr3d(islot,K)+mw_qni3d(islot,K)
          mw_nr3d(islot,K)=mw_nr3d(islot,K)+mw_ns3d(islot,K)
          mw_t3d(islot,K)=mw_t3d(islot,K)-mw_qni3d(islot,K)*mw_xlf(islot,K)/mw_cpm(islot,K)
          mw_qni3d(islot,K) = 0.
          mw_ns3d(islot,K) = 0.
       END IF
       IF (mw_qg3d(islot,K).LT.1.E-6) THEN
          mw_qr3d(islot,K)=mw_qr3d(islot,K)+mw_qg3d(islot,K)
          mw_nr3d(islot,K)=mw_nr3d(islot,K)+mw_ng3d(islot,K)
          mw_t3d(islot,K)=mw_t3d(islot,K)-mw_qg3d(islot,K)*mw_xlf(islot,K)/mw_cpm(islot,K)
          mw_qg3d(islot,K) = 0.
          mw_ng3d(islot,K) = 0.
       END IF

       IF (mw_qc3d(islot,K).LT.QSMALL.AND.mw_qni3d(islot,K).LT.1.E-8.AND.mw_qr3d(islot,K).LT.QSMALL.AND. &
          mw_qg3d(islot,K).LT.1.E-8) GOTO 300

! MAKE SURE NUMBER CONCENTRATIONS AREN'T NEGATIVE

      mw_ns3d(islot,K) = MAX(0.,mw_ns3d(islot,K))
      mw_nc3d(islot,K) = MAX(0.,mw_nc3d(islot,K))
      mw_nr3d(islot,K) = MAX(0.,mw_nr3d(islot,K))
      mw_ng3d(islot,K) = MAX(0.,mw_ng3d(islot,K))

!......................................................................
! RAIN

      IF (mw_qr3d(islot,K).GE.QSMALL) THEN
      mw_lamr(islot,K) = (PI*RHOW*mw_nr3d(islot,K)/mw_qr3d(islot,K))**(1./3.)
      mw_n0rr(islot,K) = mw_nr3d(islot,K)*mw_lamr(islot,K)

! CHECK FOR SLOPE

! ADJUST VARS

      IF (mw_lamr(islot,K).LT.LAMMINR) THEN

      mw_lamr(islot,K) = LAMMINR

      mw_n0rr(islot,K) = mw_lamr(islot,K)**4*mw_qr3d(islot,K)/(PI*RHOW)

      mw_nr3d(islot,K) = mw_n0rr(islot,K)/mw_lamr(islot,K)
      ELSE IF (mw_lamr(islot,K).GT.LAMMAXR) THEN
      mw_lamr(islot,K) = LAMMAXR
      mw_n0rr(islot,K) = mw_lamr(islot,K)**4*mw_qr3d(islot,K)/(PI*RHOW)

      mw_nr3d(islot,K) = mw_n0rr(islot,K)/mw_lamr(islot,K)
      END IF
      END IF

!......................................................................
! CLOUD DROPLETS

! MARTIN ET AL. (1994) FORMULA FOR PGAM

      IF (mw_qc3d(islot,K).GE.QSMALL) THEN

         DUM = mw_pres(islot,K)/(287.15*mw_t3d(islot,K))
         mw_pgam(islot,K)=0.0005714*(mw_nc3d(islot,K)/1.E6*DUM)+0.2714
         mw_pgam(islot,K)=1./(mw_pgam(islot,K)**2)-1.
         mw_pgam(islot,K)=MAX(mw_pgam(islot,K),2.)
         mw_pgam(islot,K)=MIN(mw_pgam(islot,K),10.)

! CALCULATE LAMC

      mw_lamc(islot,K) = (CONS26*mw_nc3d(islot,K)*GAMMA(mw_pgam(islot,K)+4.)/   &
                 (mw_qc3d(islot,K)*GAMMA(mw_pgam(islot,K)+1.)))**(1./3.)

! LAMMIN, 60 MICRON DIAMETER
! LAMMAX, 1 MICRON

      LAMMIN = (mw_pgam(islot,K)+1.)/60.E-6
      LAMMAX = (mw_pgam(islot,K)+1.)/1.E-6

      IF (mw_lamc(islot,K).LT.LAMMIN) THEN
      mw_lamc(islot,K) = LAMMIN

      mw_nc3d(islot,K) = EXP(3.*LOG(mw_lamc(islot,K))+LOG(mw_qc3d(islot,K))+              &
                LOG(GAMMA(mw_pgam(islot,K)+1.))-LOG(GAMMA(mw_pgam(islot,K)+4.)))/CONS26
      ELSE IF (mw_lamc(islot,K).GT.LAMMAX) THEN
      mw_lamc(islot,K) = LAMMAX

      mw_nc3d(islot,K) = EXP(3.*LOG(mw_lamc(islot,K))+LOG(mw_qc3d(islot,K))+              &
                LOG(GAMMA(mw_pgam(islot,K)+1.))-LOG(GAMMA(mw_pgam(islot,K)+4.)))/CONS26

      END IF

      END IF

!......................................................................
! SNOW

      IF (mw_qni3d(islot,K).GE.QSMALL) THEN
      mw_lams(islot,K) = (CONS1*mw_ns3d(islot,K)/mw_qni3d(islot,K))**(1./DS)
      mw_n0s(islot,K) = mw_ns3d(islot,K)*mw_lams(islot,K)

! CHECK FOR SLOPE

! ADJUST VARS

      IF (mw_lams(islot,K).LT.LAMMINS) THEN
      mw_lams(islot,K) = LAMMINS
      mw_n0s(islot,K) = mw_lams(islot,K)**4*mw_qni3d(islot,K)/CONS1

      mw_ns3d(islot,K) = mw_n0s(islot,K)/mw_lams(islot,K)

      ELSE IF (mw_lams(islot,K).GT.LAMMAXS) THEN

      mw_lams(islot,K) = LAMMAXS
      mw_n0s(islot,K) = mw_lams(islot,K)**4*mw_qni3d(islot,K)/CONS1

      mw_ns3d(islot,K) = mw_n0s(islot,K)/mw_lams(islot,K)
      END IF
      END IF

!......................................................................
! GRAUPEL

      IF (mw_qg3d(islot,K).GE.QSMALL) THEN
      mw_lamg(islot,K) = (CONS2*mw_ng3d(islot,K)/mw_qg3d(islot,K))**(1./DG)
      mw_n0g(islot,K) = mw_ng3d(islot,K)*mw_lamg(islot,K)

! ADJUST VARS

      IF (mw_lamg(islot,K).LT.LAMMING) THEN
      mw_lamg(islot,K) = LAMMING
      mw_n0g(islot,K) = mw_lamg(islot,K)**4*mw_qg3d(islot,K)/CONS2

      mw_ng3d(islot,K) = mw_n0g(islot,K)/mw_lamg(islot,K)

      ELSE IF (mw_lamg(islot,K).GT.LAMMAXG) THEN

      mw_lamg(islot,K) = LAMMAXG
      mw_n0g(islot,K) = mw_lamg(islot,K)**4*mw_qg3d(islot,K)/CONS2

      mw_ng3d(islot,K) = mw_n0g(islot,K)/mw_lamg(islot,K)
      END IF
      END IF

!.....................................................................
! ZERO OUT PROCESS RATES

            mw_prc(islot,K) = 0.
            mw_nprc(islot,K) = 0.
            mw_nprc1(islot,K) = 0.
            mw_pra(islot,K) = 0.
            mw_npra(islot,K) = 0.
            mw_nragg(islot,K) = 0.
            mw_nsmlts(islot,K) = 0.
            mw_nsmltr(islot,K) = 0.
            mw_evpms(islot,K) = 0.
            mw_pcc(islot,K) = 0.
            mw_pre(islot,K) = 0.
            mw_nsubc(islot,K) = 0.
            mw_nsubr(islot,K) = 0.
            mw_pracg(islot,K) = 0.
            mw_npracg(islot,K) = 0.
            mw_psmlt(islot,K) = 0.
            mw_pgmlt(islot,K) = 0.
            mw_evpmg(islot,K) = 0.
            mw_pracs(islot,K) = 0.
            mw_npracs(islot,K) = 0.
            mw_ngmltg(islot,K) = 0.
            mw_ngmltr(islot,K) = 0.

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
! CALCULATION OF MICROPHYSICAL PROCESS RATES, T > 273.15 K

!.................................................................
!.......................................................................
! AUTOCONVERSION OF CLOUD LIQUID WATER TO RAIN
! FORMULA FROM BEHENG (1994)
! USING NUMERICAL SIMULATION OF STOCHASTIC COLLECTION EQUATION
! AND INITIAL CLOUD DROPLET SIZE DISTRIBUTION SPECIFIED
! AS A GAMMA DISTRIBUTION

! USE MINIMUM VALUE OF 1.E-6 TO PREVENT FLOATING POINT ERROR

         IF (mw_qc3d(islot,K).GE.1.E-6) THEN

! HM ADD 12/13/06, REPLACE WITH NEWER FORMULA
! FROM KHAIROUTDINOV AND KOGAN 2000, MWR

                mw_prc(islot,K)=1350.*mw_qc3d(islot,K)**2.47*  &
           (mw_nc3d(islot,K)/1.e6*mw_rho(islot,K))**(-1.79)

! note: nprc1 is change in Nr,
! nprc is change in Nc

        mw_nprc1(islot,K) = mw_prc(islot,K)/CONS29
        mw_nprc(islot,K) = mw_prc(islot,K)/(mw_qc3d(islot,k)/mw_nc3d(islot,K))

! hm bug fix 3/20/12
                mw_nprc(islot,K) = MIN(mw_nprc(islot,K),mw_nc3d(islot,K)/DT)
                mw_nprc1(islot,K) = MIN(mw_nprc1(islot,K),mw_nprc(islot,K))

         END IF

!.......................................................................
! HM ADD 12/13/06, COLLECTION OF SNOW BY RAIN ABOVE FREEZING
! FORMULA FROM IKAWA AND SAITO (1991)

         IF (mw_qr3d(islot,K).GE.1.E-8.AND.mw_qni3d(islot,K).GE.1.E-8) THEN

            UMS = mw_asn(islot,K)*CONS3/(mw_lams(islot,K)**BS)
            UMR = mw_arn(islot,K)*CONS4/(mw_lamr(islot,K)**BR)
            UNS = mw_asn(islot,K)*CONS5/mw_lams(islot,K)**BS
            UNR = mw_arn(islot,K)*CONS6/mw_lamr(islot,K)**BR

! SET REASLISTIC LIMITS ON FALLSPEEDS

! bug fix, 10/08/09
            dum=(rhosu/mw_rho(islot,k))**0.54
            UMS=MIN(UMS,1.2*dum)
            UNS=MIN(UNS,1.2*dum)
            UMR=MIN(UMR,9.1*dum)
            UNR=MIN(UNR,9.1*dum)

! hm fix, 2/12/13
! for above freezing conditions to get accelerated melting of snow,
! we need collection of rain by snow (following Lin et al. 1983)
!            PRACS(K) = CONS31*(((1.2*UMR-0.95*UMS)**2+              &
!                  0.08*UMS*UMR)**0.5*RHO(K)*                     &
!                 N0RR(K)*N0S(K)/LAMS(K)**3*                    &
!                  (5./(LAMS(K)**3*LAMR(K))+                    &
!                  2./(LAMS(K)**2*LAMR(K)**2)+                  &
!                  0.5/(LAMS(K)*LAMR(K)**3)))

            mw_pracs(islot,K) = CONS41*(((1.2*UMR-0.95*UMS)**2+                   &
                  0.08*UMS*UMR)**0.5*mw_rho(islot,K)*                      &
                  mw_n0rr(islot,K)*mw_n0s(islot,K)/mw_lamr(islot,K)**3*                              &
                  (5./(mw_lamr(islot,K)**3*mw_lams(islot,K))+                    &
                  2./(mw_lamr(islot,K)**2*mw_lams(islot,K)**2)+                  &				 
                  0.5/(mw_lamr(islot,k)*mw_lams(islot,k)**3)))

! fix 053011, npracs no longer subtracted from snow
!            NPRACS(K) = CONS32*RHO(K)*(1.7*(UNR-UNS)**2+            &
!                0.3*UNR*UNS)**0.5*N0RR(K)*N0S(K)*              &
!                (1./(LAMR(K)**3*LAMS(K))+                      &
!                 1./(LAMR(K)**2*LAMS(K)**2)+                   &
!                 1./(LAMR(K)*LAMS(K)**3))

         END IF

! ADD COLLECTION OF GRAUPEL BY RAIN ABOVE FREEZING
! ASSUME ALL RAIN COLLECTION BY GRAUPEL ABOVE FREEZING IS SHED
! ASSUME SHED DROPS ARE 1 MM IN SIZE

         IF (mw_qr3d(islot,K).GE.1.E-8.AND.mw_qg3d(islot,K).GE.1.E-8) THEN

            UMG = mw_agn(islot,K)*CONS7/(mw_lamg(islot,K)**BG)
            UMR = mw_arn(islot,K)*CONS4/(mw_lamr(islot,K)**BR)
            UNG = mw_agn(islot,K)*CONS8/mw_lamg(islot,K)**BG
            UNR = mw_arn(islot,K)*CONS6/mw_lamr(islot,K)**BR

! SET REASLISTIC LIMITS ON FALLSPEEDS
! bug fix, 10/08/09
            dum=(rhosu/mw_rho(islot,k))**0.54
            UMG=MIN(UMG,20.*dum)
            UNG=MIN(UNG,20.*dum)
            UMR=MIN(UMR,9.1*dum)
            UNR=MIN(UNR,9.1*dum)

! PRACG IS MIXING RATIO OF RAIN PER SEC COLLECTED BY GRAUPEL/HAIL
            mw_pracg(islot,K) = CONS41*(((1.2*UMR-0.95*UMG)**2+                   &
                  0.08*UMG*UMR)**0.5*mw_rho(islot,K)*                      &
                  mw_n0rr(islot,K)*mw_n0g(islot,K)/mw_lamr(islot,K)**3*                              &
                  (5./(mw_lamr(islot,K)**3*mw_lamg(islot,K))+                    &
                  2./(mw_lamr(islot,K)**2*mw_lamg(islot,K)**2)+				   &
				  0.5/(mw_lamr(islot,k)*mw_lamg(islot,k)**3)))

! ASSUME 1 MM DROPS ARE SHED, GET NUMBER SHED PER SEC

            DUM = mw_pracg(islot,K)/5.2E-7

            mw_npracg(islot,K) = CONS32*mw_rho(islot,K)*(1.7*(UNR-UNG)**2+            &
                0.3*UNR*UNG)**0.5*mw_n0rr(islot,K)*mw_n0g(islot,K)*              &
                (1./(mw_lamr(islot,K)**3*mw_lamg(islot,K))+                      &
                 1./(mw_lamr(islot,K)**2*mw_lamg(islot,K)**2)+                   &
                 1./(mw_lamr(islot,K)*mw_lamg(islot,K)**3))

! hm 7/15/13, remove limit so that the number of collected drops can smaller than 
! number of shed drops
!            NPRACG(K)=MAX(NPRACG(K)-DUM,0.)
            mw_npracg(islot,K)=mw_npracg(islot,K)-DUM

	    END IF

!.......................................................................
! ACCRETION OF CLOUD LIQUID WATER BY RAIN
! CONTINUOUS COLLECTION EQUATION WITH
! GRAVITATIONAL COLLECTION KERNEL, DROPLET FALL SPEED NEGLECTED

         IF (mw_qr3d(islot,K).GE.1.E-8 .AND. mw_qc3d(islot,K).GE.1.E-8) THEN

! 12/13/06 HM ADD, REPLACE WITH NEWER FORMULA FROM
! KHAIROUTDINOV AND KOGAN 2000, MWR

           DUM=(mw_qc3d(islot,K)*mw_qr3d(islot,K))
           mw_pra(islot,K) = 67.*(DUM)**1.15
           mw_npra(islot,K) = mw_pra(islot,K)/(mw_qc3d(islot,K)/mw_nc3d(islot,K))

         END IF
!.......................................................................
! SELF-COLLECTION OF RAIN DROPS
! FROM BEHENG(1994)
! FROM NUMERICAL SIMULATION OF THE STOCHASTIC COLLECTION EQUATION
! AS DESCRINED ABOVE FOR AUTOCONVERSION

         IF (mw_qr3d(islot,K).GE.1.E-8) THEN
! include breakup add 10/09/09
            dum1=300.e-6
            if (1./mw_lamr(islot,k).lt.dum1) then
            dum=1.
            else if (1./mw_lamr(islot,k).ge.dum1) then
            dum=2.-exp(2300.*(1./mw_lamr(islot,k)-dum1))
            end if
!            NRAGG(K) = -8.*NR3D(K)*QR3D(K)*RHO(K)
            mw_nragg(islot,K) = -5.78*dum*mw_nr3d(islot,K)*mw_qr3d(islot,K)*mw_rho(islot,K)
         END IF

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
! CALCULATE EVAP OF RAIN (RUTLEDGE AND HOBBS 1983)

      IF (mw_qr3d(islot,K).GE.QSMALL) THEN
        EPSR = 2.*PI*mw_n0rr(islot,K)*mw_rho(islot,K)*mw_dv(islot,K)*                           &
                   (F1R/(mw_lamr(islot,K)*mw_lamr(islot,K))+                       &
                    F2R*(mw_arn(islot,K)*mw_rho(islot,K)/mw_mu(islot,K))**0.5*                      &
                    mw_sc(islot,K)**(1./3.)*CONS9/                   &
                (mw_lamr(islot,K)**CONS34))
      ELSE
      EPSR = 0.
      END IF

! NO CONDENSATION ONTO RAIN, ONLY EVAP ALLOWED

           IF (mw_qv3d(islot,K).LT.mw_qvs(islot,K)) THEN
              mw_pre(islot,K) = EPSR*(mw_qv3d(islot,K)-mw_qvs(islot,K))/mw_ab(islot,K)
              mw_pre(islot,K) = MIN(mw_pre(islot,K),0.)
           ELSE
              mw_pre(islot,K) = 0.
           END IF

!.......................................................................
! MELTING OF SNOW

! SNOW MAY PERSITS ABOVE FREEZING, FORMULA FROM RUTLEDGE AND HOBBS, 1984
! IF WATER SUPERSATURATION, SNOW MELTS TO FORM RAIN

          IF (mw_qni3d(islot,K).GE.1.E-8) THEN

! fix 053011
! HM, MODIFY FOR V3.2, ADD ACCELERATED MELTING DUE TO COLLISION WITH RAIN
!             DUM = -CPW/XLF(K)*T3D(K)*PRACS(K)
             DUM = -CPW/mw_xlf(islot,K)*(mw_t3d(islot,K)-273.15)*mw_pracs(islot,K)

! hm fix 1/20/15
!             PSMLT(K)=2.*PI*N0S(K)*KAP(K)*(273.15-T3D(K))/       &
!                    XLF(K)*RHO(K)*(F1S/(LAMS(K)*LAMS(K))+        &
!                    F2S*(ASN(K)*RHO(K)/MU(K))**0.5*                      &
!                    SC(K)**(1./3.)*CONS10/                   &
!                   (LAMS(K)**CONS35))+DUM
             mw_psmlt(islot,K)=2.*PI*mw_n0s(islot,K)*mw_kap(islot,K)*(273.15-mw_t3d(islot,K))/       &
                    mw_xlf(islot,K)*(F1S/(mw_lams(islot,K)*mw_lams(islot,K))+        &
                    F2S*(mw_asn(islot,K)*mw_rho(islot,K)/mw_mu(islot,K))**0.5*                      &
                    mw_sc(islot,K)**(1./3.)*CONS10/                   &
                   (mw_lams(islot,K)**CONS35))+DUM

! IN WATER SUBSATURATION, SNOW MELTS AND EVAPORATES

      IF (mw_qvqvs(islot,K).LT.1.) THEN
        EPSS = 2.*PI*mw_n0s(islot,K)*mw_rho(islot,K)*mw_dv(islot,K)*                            &
                   (F1S/(mw_lams(islot,K)*mw_lams(islot,K))+                       &
                    F2S*(mw_asn(islot,K)*mw_rho(islot,K)/mw_mu(islot,K))**0.5*                      &
                    mw_sc(islot,K)**(1./3.)*CONS10/                   &
               (mw_lams(islot,K)**CONS35))
! hm fix 8/4/08
        mw_evpms(islot,K) = (mw_qv3d(islot,K)-mw_qvs(islot,K))*EPSS/mw_ab(islot,K)    
        mw_evpms(islot,K) = MAX(mw_evpms(islot,K),mw_psmlt(islot,K))
        mw_psmlt(islot,K) = mw_psmlt(islot,K)-mw_evpms(islot,K)
      END IF
      END IF

!.......................................................................
! MELTING OF GRAUPEL

! GRAUPEL MAY PERSITS ABOVE FREEZING, FORMULA FROM RUTLEDGE AND HOBBS, 1984
! IF WATER SUPERSATURATION, GRAUPEL MELTS TO FORM RAIN

          IF (mw_qg3d(islot,K).GE.1.E-8) THEN

! fix 053011
! HM, MODIFY FOR V3.2, ADD ACCELERATED MELTING DUE TO COLLISION WITH RAIN
!             DUM = -CPW/XLF(K)*T3D(K)*PRACG(K)
             DUM = -CPW/mw_xlf(islot,K)*(mw_t3d(islot,K)-273.15)*mw_pracg(islot,K)

! hm fix 1/20/15
!             PGMLT(K)=2.*PI*N0G(K)*KAP(K)*(273.15-T3D(K))/ 		 &
!                    XLF(K)*RHO(K)*(F1S/(LAMG(K)*LAMG(K))+                &
!                    F2S*(AGN(K)*RHO(K)/MU(K))**0.5*                      &
!                    SC(K)**(1./3.)*CONS11/                   &
!                   (LAMG(K)**CONS36))+DUM
             mw_pgmlt(islot,K)=2.*PI*mw_n0g(islot,K)*mw_kap(islot,K)*(273.15-mw_t3d(islot,K))/ 		 &
                    mw_xlf(islot,K)*(F1S/(mw_lamg(islot,K)*mw_lamg(islot,K))+                &
                    F2S*(mw_agn(islot,K)*mw_rho(islot,K)/mw_mu(islot,K))**0.5*                      &
                    mw_sc(islot,K)**(1./3.)*CONS11/                   &
                   (mw_lamg(islot,K)**CONS36))+DUM

! IN WATER SUBSATURATION, GRAUPEL MELTS AND EVAPORATES

      IF (mw_qvqvs(islot,K).LT.1.) THEN
        EPSG = 2.*PI*mw_n0g(islot,K)*mw_rho(islot,K)*mw_dv(islot,K)*                                &
                   (F1S/(mw_lamg(islot,K)*mw_lamg(islot,K))+                               &
                    F2S*(mw_agn(islot,K)*mw_rho(islot,K)/mw_mu(islot,K))**0.5*                      &
                    mw_sc(islot,K)**(1./3.)*CONS11/                   &
               (mw_lamg(islot,K)**CONS36))
! hm fix 8/4/08
        mw_evpmg(islot,K) = (mw_qv3d(islot,K)-mw_qvs(islot,K))*EPSG/mw_ab(islot,K)
        mw_evpmg(islot,K) = MAX(mw_evpmg(islot,K),mw_pgmlt(islot,K))
        mw_pgmlt(islot,K) = mw_pgmlt(islot,K)-mw_evpmg(islot,K)
      END IF
      END IF

! HM, V3.2
! RESET PRACG AND PRACS TO ZERO, THIS IS DONE BECAUSE THERE IS NO
! TRANSFER OF MASS FROM SNOW AND GRAUPEL TO RAIN DIRECTLY FROM COLLECTION
! ABOVE FREEZING, IT IS ONLY USED FOR ENHANCEMENT OF MELTING AND SHEDDING

      mw_pracg(islot,K) = 0.
      mw_pracs(islot,K) = 0.

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC

! FOR CLOUD ICE, ONLY PROCESSES OPERATING AT T > 273.15 IS
! MELTING, WHICH IS ALREADY CONSERVED DURING PROCESS
! CALCULATION

! CONSERVATION OF QC

      DUM = (mw_prc(islot,K)+mw_pra(islot,K))*DT

      IF (DUM.GT.mw_qc3d(islot,K).AND.mw_qc3d(islot,K).GE.QSMALL) THEN

        RATIO = mw_qc3d(islot,K)/DUM

        mw_prc(islot,K) = mw_prc(islot,K)*RATIO
        mw_pra(islot,K) = mw_pra(islot,K)*RATIO

        END IF

! CONSERVATION OF SNOW

        DUM = (-mw_psmlt(islot,K)-mw_evpms(islot,K)+mw_pracs(islot,K))*DT

        IF (DUM.GT.mw_qni3d(islot,K).AND.mw_qni3d(islot,K).GE.QSMALL) THEN

! NO SOURCE TERMS FOR SNOW AT T > FREEZING
        RATIO = mw_qni3d(islot,K)/DUM

        mw_psmlt(islot,K) = mw_psmlt(islot,K)*RATIO
        mw_evpms(islot,K) = mw_evpms(islot,K)*RATIO
        mw_pracs(islot,K) = mw_pracs(islot,K)*RATIO

        END IF

! CONSERVATION OF GRAUPEL

        DUM = (-mw_pgmlt(islot,K)-mw_evpmg(islot,K)+mw_pracg(islot,K))*DT

        IF (DUM.GT.mw_qg3d(islot,K).AND.mw_qg3d(islot,K).GE.QSMALL) THEN

! NO SOURCE TERM FOR GRAUPEL ABOVE FREEZING
        RATIO = mw_qg3d(islot,K)/DUM

        mw_pgmlt(islot,K) = mw_pgmlt(islot,K)*RATIO
        mw_evpmg(islot,K) = mw_evpmg(islot,K)*RATIO
        mw_pracg(islot,K) = mw_pracg(islot,K)*RATIO

        END IF

! CONSERVATION OF QR
! HM 12/13/06, ADDED CONSERVATION OF RAIN SINCE PRE IS NEGATIVE

        DUM = (-mw_pracs(islot,K)-mw_pracg(islot,K)-mw_pre(islot,K)-mw_pra(islot,K)-mw_prc(islot,K)+mw_psmlt(islot,K)+ &
           mw_pgmlt(islot,K))*DT

        IF (DUM.GT.mw_qr3d(islot,K).AND.mw_qr3d(islot,K).GE.QSMALL) THEN

        RATIO = (mw_qr3d(islot,K)/DT+mw_pracs(islot,K)+mw_pracg(islot,K)+mw_pra(islot,K)+mw_prc(islot,K)-mw_psmlt(islot,K)- &
           mw_pgmlt(islot,K))/ &
                        (-mw_pre(islot,K))
        mw_pre(islot,K) = mw_pre(islot,K)*RATIO
        
        END IF

!....................................

      mw_qv3dten(islot,K) = mw_qv3dten(islot,K)+(-mw_pre(islot,K)-mw_evpms(islot,K)-mw_evpmg(islot,K))

      mw_t3dten(islot,K) = mw_t3dten(islot,K)+(mw_pre(islot,K)*mw_xxlv(islot,K)+(mw_evpms(islot,K)+mw_evpmg(islot,K))* &
         mw_xxls(islot,K)+&
                    (mw_psmlt(islot,K)+mw_pgmlt(islot,K)-mw_pracs(islot,K)-mw_pracg(islot,K))*mw_xlf(islot,K))/mw_cpm(islot,K)

      mw_qc3dten(islot,K) = mw_qc3dten(islot,K)+(-mw_pra(islot,K)-mw_prc(islot,K))
      mw_qr3dten(islot,K) = mw_qr3dten(islot,K)+(mw_pre(islot,K)+mw_pra(islot,K)+mw_prc(islot,K)-mw_psmlt(islot,K)- &
         mw_pgmlt(islot,K)+mw_pracs(islot,K)+mw_pracg(islot,K))
      mw_qni3dten(islot,K) = mw_qni3dten(islot,K)+(mw_psmlt(islot,K)+mw_evpms(islot,K)-mw_pracs(islot,K))
      mw_qg3dten(islot,K) = mw_qg3dten(islot,K)+(mw_pgmlt(islot,K)+mw_evpmg(islot,K)-mw_pracg(islot,K))
! fix 053011
!      NS3DTEN(K) = NS3DTEN(K)-NPRACS(K)
! HM, bug fix 5/12/08, npracg is subtracted from nr not ng
!      NG3DTEN(K) = NG3DTEN(K)
      mw_nc3dten(islot,K) = mw_nc3dten(islot,K)+ (-mw_npra(islot,K)-mw_nprc(islot,K))
      mw_nr3dten(islot,K) = mw_nr3dten(islot,K)+ (mw_nprc1(islot,K)+mw_nragg(islot,K)-mw_npracg(islot,K))

! HM ADD, WRF-CHEM, ADD TENDENCIES FOR C2PREC

	mw_c2prec(islot,K) = mw_pra(islot,K)+mw_prc(islot,K)
      IF (mw_pre(islot,K).LT.0.) THEN
         DUM = mw_pre(islot,K)*DT/mw_qr3d(islot,K)
           DUM = MAX(-1.,DUM)
         mw_nsubr(islot,K) = DUM*mw_nr3d(islot,K)/DT
      END IF

        IF (mw_evpms(islot,K)+mw_psmlt(islot,K).LT.0.) THEN
         DUM = (mw_evpms(islot,K)+mw_psmlt(islot,K))*DT/mw_qni3d(islot,K)
           DUM = MAX(-1.,DUM)
         mw_nsmlts(islot,K) = DUM*mw_ns3d(islot,K)/DT
        END IF
        IF (mw_psmlt(islot,K).LT.0.) THEN
          DUM = mw_psmlt(islot,K)*DT/mw_qni3d(islot,K)
          DUM = MAX(-1.0,DUM)
          mw_nsmltr(islot,K) = DUM*mw_ns3d(islot,K)/DT
        END IF
        IF (mw_evpmg(islot,K)+mw_pgmlt(islot,K).LT.0.) THEN
         DUM = (mw_evpmg(islot,K)+mw_pgmlt(islot,K))*DT/mw_qg3d(islot,K)
           DUM = MAX(-1.,DUM)
         mw_ngmltg(islot,K) = DUM*mw_ng3d(islot,K)/DT
        END IF
        IF (mw_pgmlt(islot,K).LT.0.) THEN
          DUM = mw_pgmlt(islot,K)*DT/mw_qg3d(islot,K)
          DUM = MAX(-1.0,DUM)
          mw_ngmltr(islot,K) = DUM*mw_ng3d(islot,K)/DT
        END IF

         mw_ns3dten(islot,K) = mw_ns3dten(islot,K)+(mw_nsmlts(islot,K))
         mw_ng3dten(islot,K) = mw_ng3dten(islot,K)+(mw_ngmltg(islot,K))
         mw_nr3dten(islot,K) = mw_nr3dten(islot,K)+(mw_nsubr(islot,K)-mw_nsmltr(islot,K)-mw_ngmltr(islot,K))

 300  CONTINUE

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
! NOW CALCULATE SATURATION ADJUSTMENT TO CONDENSE EXTRA VAPOR ABOVE
! WATER SATURATION

      DUMT = mw_t3d(islot,K)+DT*mw_t3dten(islot,K)
      DUMQV = mw_qv3d(islot,K)+DT*mw_qv3dten(islot,K)
! hm, add fix for low pressure, 5/12/10
      dum=min(0.99*mw_pres(islot,k),POLYSVP(DUMT,0))
      DUMQSS = EP_2*dum/(mw_pres(islot,K)-dum)
      DUMQC = mw_qc3d(islot,K)+DT*mw_qc3dten(islot,K)
      DUMQC = MAX(DUMQC,0.)

! SATURATION ADJUSTMENT FOR LIQUID

      DUMS = DUMQV-DUMQSS
      mw_pcc(islot,K) = DUMS/(1.+mw_xxlv(islot,K)**2*DUMQSS/(mw_cpm(islot,K)*RV*DUMT**2))/DT
      IF (mw_pcc(islot,K)*DT+DUMQC.LT.0.) THEN
           mw_pcc(islot,K) = -DUMQC/DT
      END IF

      mw_qv3dten(islot,K) = mw_qv3dten(islot,K)-mw_pcc(islot,K)
      mw_t3dten(islot,K) = mw_t3dten(islot,K)+mw_pcc(islot,K)*mw_xxlv(islot,K)/mw_cpm(islot,K)
      mw_qc3dten(islot,K) = mw_qc3dten(islot,K)+mw_pcc(islot,K)

#if (WRF_CHEM == 1)
      IF( has_wetscav ) THEN
         mw_evapprod(islot,k) = - mw_pre(islot,K) - mw_evpms(islot,K) - mw_evpmg(islot,K)
         mw_rainprod(islot,k) = mw_pra(islot,K) + mw_prc(islot,K) + mw_tqimelt(islot,K)
      END IF
#endif

!.......................................................................
! ACTIVATION OF CLOUD DROPLETS
! ACTIVATION OF DROPLET CURRENTLY NOT CALCULATED
! DROPLET CONCENTRATION IS SPECIFIED !!!!!

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
! SUBLIMATE, MELT, OR EVAPORATE NUMBER CONCENTRATION
! THIS FORMULATION ASSUMES 1:1 RATIO BETWEEN MASS LOSS AND
! LOSS OF NUMBER CONCENTRATION

!     IF (PCC(K).LT.0.) THEN
!        DUM = PCC(K)*DT/QC3D(K)
!           DUM = MAX(-1.,DUM)
!        NSUBC(K) = DUM*NC3D(K)/DT
!     END IF

! UPDATE TENDENCIES

!        NC3DTEN(K) = NC3DTEN(K)+NSUBC(K)

!.....................................................................
!.....................................................................
         ELSE  ! TEMPERATURE < 273.15

!......................................................................
!HM ADD, ALLOW FOR CONSTANT DROPLET NUMBER
! INUM = 0, PREDICT DROPLET NUMBER
! INUM = 1, SET CONSTANT DROPLET NUMBER

         IF (iinum.EQ.1) THEN
! CONVERT NDCNST FROM CM-3 TO KG-1
            mw_nc3d(islot,K)=NDCNST*1.E6/mw_rho(islot,K)
         END IF

! CALCULATE SIZE DISTRIBUTION PARAMETERS
! MAKE SURE NUMBER CONCENTRATIONS AREN'T NEGATIVE

      mw_ni3d(islot,K) = MAX(0.,mw_ni3d(islot,K))
      mw_ns3d(islot,K) = MAX(0.,mw_ns3d(islot,K))
      mw_nc3d(islot,K) = MAX(0.,mw_nc3d(islot,K))
      mw_nr3d(islot,K) = MAX(0.,mw_nr3d(islot,K))
      mw_ng3d(islot,K) = MAX(0.,mw_ng3d(islot,K))

!......................................................................
! CLOUD ICE

      IF (mw_qi3d(islot,K).GE.QSMALL) THEN
         mw_lami(islot,K) = (CONS12*                 &
              mw_ni3d(islot,K)/mw_qi3d(islot,K))**(1./DI)
         mw_n0i(islot,K) = mw_ni3d(islot,K)*mw_lami(islot,K)

! CHECK FOR SLOPE

! ADJUST VARS

      IF (mw_lami(islot,K).LT.LAMMINI) THEN

      mw_lami(islot,K) = LAMMINI

      mw_n0i(islot,K) = mw_lami(islot,K)**4*mw_qi3d(islot,K)/CONS12

      mw_ni3d(islot,K) = mw_n0i(islot,K)/mw_lami(islot,K)
      ELSE IF (mw_lami(islot,K).GT.LAMMAXI) THEN
      mw_lami(islot,K) = LAMMAXI
      mw_n0i(islot,K) = mw_lami(islot,K)**4*mw_qi3d(islot,K)/CONS12

      mw_ni3d(islot,K) = mw_n0i(islot,K)/mw_lami(islot,K)
      END IF
      END IF

!......................................................................
! RAIN

      IF (mw_qr3d(islot,K).GE.QSMALL) THEN
      mw_lamr(islot,K) = (PI*RHOW*mw_nr3d(islot,K)/mw_qr3d(islot,K))**(1./3.)
      mw_n0rr(islot,K) = mw_nr3d(islot,K)*mw_lamr(islot,K)

! CHECK FOR SLOPE

! ADJUST VARS

      IF (mw_lamr(islot,K).LT.LAMMINR) THEN

      mw_lamr(islot,K) = LAMMINR

      mw_n0rr(islot,K) = mw_lamr(islot,K)**4*mw_qr3d(islot,K)/(PI*RHOW)

      mw_nr3d(islot,K) = mw_n0rr(islot,K)/mw_lamr(islot,K)
      ELSE IF (mw_lamr(islot,K).GT.LAMMAXR) THEN
      mw_lamr(islot,K) = LAMMAXR
      mw_n0rr(islot,K) = mw_lamr(islot,K)**4*mw_qr3d(islot,K)/(PI*RHOW)

      mw_nr3d(islot,K) = mw_n0rr(islot,K)/mw_lamr(islot,K)
      END IF
      END IF

!......................................................................
! CLOUD DROPLETS

! MARTIN ET AL. (1994) FORMULA FOR PGAM

      IF (mw_qc3d(islot,K).GE.QSMALL) THEN

         DUM = mw_pres(islot,K)/(287.15*mw_t3d(islot,K))
         mw_pgam(islot,K)=0.0005714*(mw_nc3d(islot,K)/1.E6*DUM)+0.2714
         mw_pgam(islot,K)=1./(mw_pgam(islot,K)**2)-1.
         mw_pgam(islot,K)=MAX(mw_pgam(islot,K),2.)
         mw_pgam(islot,K)=MIN(mw_pgam(islot,K),10.)

! CALCULATE LAMC

      mw_lamc(islot,K) = (CONS26*mw_nc3d(islot,K)*GAMMA(mw_pgam(islot,K)+4.)/   &
                 (mw_qc3d(islot,K)*GAMMA(mw_pgam(islot,K)+1.)))**(1./3.)

! LAMMIN, 60 MICRON DIAMETER
! LAMMAX, 1 MICRON

      LAMMIN = (mw_pgam(islot,K)+1.)/60.E-6
      LAMMAX = (mw_pgam(islot,K)+1.)/1.E-6

      IF (mw_lamc(islot,K).LT.LAMMIN) THEN
      mw_lamc(islot,K) = LAMMIN

      mw_nc3d(islot,K) = EXP(3.*LOG(mw_lamc(islot,K))+LOG(mw_qc3d(islot,K))+              &
                LOG(GAMMA(mw_pgam(islot,K)+1.))-LOG(GAMMA(mw_pgam(islot,K)+4.)))/CONS26
      ELSE IF (mw_lamc(islot,K).GT.LAMMAX) THEN
      mw_lamc(islot,K) = LAMMAX
      mw_nc3d(islot,K) = EXP(3.*LOG(mw_lamc(islot,K))+LOG(mw_qc3d(islot,K))+              &
                LOG(GAMMA(mw_pgam(islot,K)+1.))-LOG(GAMMA(mw_pgam(islot,K)+4.)))/CONS26

      END IF

! TO CALCULATE DROPLET FREEZING

        mw_cdist1(islot,K) = mw_nc3d(islot,K)/GAMMA(mw_pgam(islot,K)+1.)

      END IF

!......................................................................
! SNOW

      IF (mw_qni3d(islot,K).GE.QSMALL) THEN
      mw_lams(islot,K) = (CONS1*mw_ns3d(islot,K)/mw_qni3d(islot,K))**(1./DS)
      mw_n0s(islot,K) = mw_ns3d(islot,K)*mw_lams(islot,K)

! CHECK FOR SLOPE

! ADJUST VARS

      IF (mw_lams(islot,K).LT.LAMMINS) THEN
      mw_lams(islot,K) = LAMMINS
      mw_n0s(islot,K) = mw_lams(islot,K)**4*mw_qni3d(islot,K)/CONS1

      mw_ns3d(islot,K) = mw_n0s(islot,K)/mw_lams(islot,K)

      ELSE IF (mw_lams(islot,K).GT.LAMMAXS) THEN

      mw_lams(islot,K) = LAMMAXS
      mw_n0s(islot,K) = mw_lams(islot,K)**4*mw_qni3d(islot,K)/CONS1

      mw_ns3d(islot,K) = mw_n0s(islot,K)/mw_lams(islot,K)
      END IF
      END IF

!......................................................................
! GRAUPEL

      IF (mw_qg3d(islot,K).GE.QSMALL) THEN
      mw_lamg(islot,K) = (CONS2*mw_ng3d(islot,K)/mw_qg3d(islot,K))**(1./DG)
      mw_n0g(islot,K) = mw_ng3d(islot,K)*mw_lamg(islot,K)

! CHECK FOR SLOPE

! ADJUST VARS

      IF (mw_lamg(islot,K).LT.LAMMING) THEN
      mw_lamg(islot,K) = LAMMING
      mw_n0g(islot,K) = mw_lamg(islot,K)**4*mw_qg3d(islot,K)/CONS2

      mw_ng3d(islot,K) = mw_n0g(islot,K)/mw_lamg(islot,K)

      ELSE IF (mw_lamg(islot,K).GT.LAMMAXG) THEN

      mw_lamg(islot,K) = LAMMAXG
      mw_n0g(islot,K) = mw_lamg(islot,K)**4*mw_qg3d(islot,K)/CONS2

      mw_ng3d(islot,K) = mw_n0g(islot,K)/mw_lamg(islot,K)
      END IF
      END IF

!.....................................................................
! ZERO OUT PROCESS RATES

            mw_mnuccc(islot,K) = 0.
            mw_nnuccc(islot,K) = 0.
            mw_prc(islot,K) = 0.
            mw_nprc(islot,K) = 0.
            mw_nprc1(islot,K) = 0.
            mw_nsagg(islot,K) = 0.
            mw_psacws(islot,K) = 0.
            mw_npsacws(islot,K) = 0.
            mw_psacwi(islot,K) = 0.
            mw_npsacwi(islot,K) = 0.
            mw_pracs(islot,K) = 0.
            mw_npracs(islot,K) = 0.
            mw_nmults(islot,K) = 0.
            mw_qmults(islot,K) = 0.
            mw_nmultr(islot,K) = 0.
            mw_qmultr(islot,K) = 0.
            mw_nmultg(islot,K) = 0.
            mw_qmultg(islot,K) = 0.
            mw_nmultrg(islot,K) = 0.
            mw_qmultrg(islot,K) = 0.
            mw_mnuccr(islot,K) = 0.
            mw_nnuccr(islot,K) = 0.
            mw_pra(islot,K) = 0.
            mw_npra(islot,K) = 0.
            mw_nragg(islot,K) = 0.
            mw_prci(islot,K) = 0.
            mw_nprci(islot,K) = 0.
            mw_prai(islot,K) = 0.
            mw_nprai(islot,K) = 0.
            mw_nnuccd(islot,K) = 0.
            mw_mnuccd(islot,K) = 0.
            mw_pcc(islot,K) = 0.
            mw_pre(islot,K) = 0.
            mw_prd(islot,K) = 0.
            mw_prds(islot,K) = 0.
            mw_eprd(islot,K) = 0.
            mw_eprds(islot,K) = 0.
            mw_nsubc(islot,K) = 0.
            mw_nsubi(islot,K) = 0.
            mw_nsubs(islot,K) = 0.
            mw_nsubr(islot,K) = 0.
            mw_piacr(islot,K) = 0.
            mw_niacr(islot,K) = 0.
            mw_praci(islot,K) = 0.
            mw_piacrs(islot,K) = 0.
            mw_niacrs(islot,K) = 0.
            mw_pracis(islot,K) = 0.
! HM: ADD GRAUPEL PROCESSES
            mw_pracg(islot,K) = 0.
            mw_psacr(islot,K) = 0.
	    mw_psacwg(islot,K) = 0.
	    mw_pgsacw(islot,K) = 0.
            mw_pgracs(islot,K) = 0.
	    mw_prdg(islot,K) = 0.
	    mw_eprdg(islot,K) = 0.
	    mw_npracg(islot,K) = 0.
	    mw_npsacwg(islot,K) = 0.
	    mw_nscng(islot,K) = 0.
 	    mw_ngracs(islot,K) = 0.
	    mw_nsubg(islot,K) = 0.

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
! CALCULATION OF MICROPHYSICAL PROCESS RATES
! ACCRETION/AUTOCONVERSION/FREEZING/MELTING/COAG.
!.......................................................................
! FREEZING OF CLOUD DROPLETS
! ONLY ALLOWED BELOW -4 C
        IF (mw_qc3d(islot,K).GE.QSMALL .AND. mw_t3d(islot,K).LT.269.15) THEN

! NUMBER OF CONTACT NUCLEI (M^-3) FROM MEYERS ET AL., 1992
! FACTOR OF 1000 IS TO CONVERT FROM L^-1 TO M^-3

! MEYERS CURVE

           NACNT = EXP(-2.80+0.262*(273.15-mw_t3d(islot,K)))*1000.

! COOPER CURVE
!        NACNT =  5.*EXP(0.304*(273.15-T3D(K)))

! FLECTHER
!     NACNT = 0.01*EXP(0.6*(273.15-T3D(K)))

! CONTACT FREEZING

! MEAN FREE PATH

            DUM = 7.37*mw_t3d(islot,K)/(288.*10.*mw_pres(islot,K))/100.

! EFFECTIVE DIFFUSIVITY OF CONTACT NUCLEI
! BASED ON BROWNIAN DIFFUSION

            mw_dap(islot,K) = CONS37*mw_t3d(islot,K)*(1.+DUM/RIN)/mw_mu(islot,K)
 
           mw_mnuccc(islot,K) = CONS38*mw_dap(islot,K)*NACNT*EXP(LOG(mw_cdist1(islot,K))+   &
                   LOG(GAMMA(mw_pgam(islot,K)+5.))-4.*LOG(mw_lamc(islot,K)))
           mw_nnuccc(islot,K) = 2.*PI*mw_dap(islot,K)*NACNT*mw_cdist1(islot,K)*           &
                    GAMMA(mw_pgam(islot,K)+2.)/                         &
                    mw_lamc(islot,K)

! IMMERSION FREEZING (BIGG 1953)

!           MNUCCC(K) = MNUCCC(K)+CONS39*                   &
!                  EXP(LOG(CDIST1(K))+LOG(GAMMA(7.+PGAM(K)))-6.*LOG(LAMC(K)))*             &
!                   EXP(AIMM*(273.15-T3D(K)))

!           NNUCCC(K) = NNUCCC(K)+                                  &
!            CONS40*EXP(LOG(CDIST1(K))+LOG(GAMMA(PGAM(K)+4.))-3.*LOG(LAMC(K)))              &
!                *EXP(AIMM*(273.15-T3D(K)))

! hm 7/15/13 fix for consistency w/ original formula
           mw_mnuccc(islot,K) = mw_mnuccc(islot,K)+CONS39*                   &
                  EXP(LOG(mw_cdist1(islot,K))+LOG(GAMMA(7.+mw_pgam(islot,K)))-6.*LOG(mw_lamc(islot,K)))*             &
                   (EXP(AIMM*(273.15-mw_t3d(islot,K)))-1.)

           mw_nnuccc(islot,K) = mw_nnuccc(islot,K)+                                  &
            CONS40*EXP(LOG(mw_cdist1(islot,K))+LOG(GAMMA(mw_pgam(islot,K)+4.))-3.*LOG(mw_lamc(islot,K)))              &
                *(EXP(AIMM*(273.15-mw_t3d(islot,K)))-1.)

! PUT IN A CATCH HERE TO PREVENT DIVERGENCE BETWEEN NUMBER CONC. AND
! MIXING RATIO, SINCE STRICT CONSERVATION NOT CHECKED FOR NUMBER CONC

           mw_nnuccc(islot,K) = MIN(mw_nnuccc(islot,K),mw_nc3d(islot,K)/DT)

        END IF

!.................................................................
!.......................................................................
! AUTOCONVERSION OF CLOUD LIQUID WATER TO RAIN
! FORMULA FROM BEHENG (1994)
! USING NUMERICAL SIMULATION OF STOCHASTIC COLLECTION EQUATION
! AND INITIAL CLOUD DROPLET SIZE DISTRIBUTION SPECIFIED
! AS A GAMMA DISTRIBUTION

! USE MINIMUM VALUE OF 1.E-6 TO PREVENT FLOATING POINT ERROR

         IF (mw_qc3d(islot,K).GE.1.E-6) THEN

! HM ADD 12/13/06, REPLACE WITH NEWER FORMULA
! FROM KHAIROUTDINOV AND KOGAN 2000, MWR

                mw_prc(islot,K)=1350.*mw_qc3d(islot,K)**2.47*  &
           (mw_nc3d(islot,K)/1.e6*mw_rho(islot,K))**(-1.79)

! note: nprc1 is change in Nr,
! nprc is change in Nc

        mw_nprc1(islot,K) = mw_prc(islot,K)/CONS29
        mw_nprc(islot,K) = mw_prc(islot,K)/(mw_qc3d(islot,K)/mw_nc3d(islot,K))

! hm bug fix 3/20/12
                mw_nprc(islot,K) = MIN(mw_nprc(islot,K),mw_nc3d(islot,K)/DT)
                mw_nprc1(islot,K) = MIN(mw_nprc1(islot,K),mw_nprc(islot,K))

         END IF

!.......................................................................
! SELF-COLLECTION OF DROPLET NOT INCLUDED IN KK2000 SCHEME

! SNOW AGGREGATION FROM PASSARELLI, 1978, USED BY REISNER, 1998
! THIS IS HARD-WIRED FOR BS = 0.4 FOR NOW

         IF (mw_qni3d(islot,K).GE.1.E-8) THEN
             mw_nsagg(islot,K) = CONS15*mw_asn(islot,K)*mw_rho(islot,K)**            &
            ((2.+BS)/3.)*mw_qni3d(islot,K)**((2.+BS)/3.)*                  &
            (mw_ns3d(islot,K)*mw_rho(islot,K))**((4.-BS)/3.)/                       &
            (mw_rho(islot,K))
         END IF

!.......................................................................
! ACCRETION OF CLOUD DROPLETS ONTO SNOW/GRAUPEL
! HERE USE CONTINUOUS COLLECTION EQUATION WITH
! SIMPLE GRAVITATIONAL COLLECTION KERNEL IGNORING

! SNOW

         IF (mw_qni3d(islot,K).GE.1.E-8 .AND. mw_qc3d(islot,K).GE.QSMALL) THEN

           mw_psacws(islot,K) = CONS13*mw_asn(islot,K)*mw_qc3d(islot,K)*mw_rho(islot,K)*               &
                  mw_n0s(islot,K)/                        &
                  mw_lams(islot,K)**(BS+3.)
           mw_npsacws(islot,K) = CONS13*mw_asn(islot,K)*mw_nc3d(islot,K)*mw_rho(islot,K)*              &
                  mw_n0s(islot,K)/                        &
                  mw_lams(islot,K)**(BS+3.)

         END IF

!............................................................................
! COLLECTION OF CLOUD WATER BY GRAUPEL

         IF (mw_qg3d(islot,K).GE.1.E-8 .AND. mw_qc3d(islot,K).GE.QSMALL) THEN

           mw_psacwg(islot,K) = CONS14*mw_agn(islot,K)*mw_qc3d(islot,K)*mw_rho(islot,K)*               &
                  mw_n0g(islot,K)/                        &
                  mw_lamg(islot,K)**(BG+3.)
           mw_npsacwg(islot,K) = CONS14*mw_agn(islot,K)*mw_nc3d(islot,K)*mw_rho(islot,K)*              &
                  mw_n0g(islot,K)/                        &
                  mw_lamg(islot,K)**(BG+3.)
	    END IF

!.......................................................................
! HM, ADD 12/13/06
! CLOUD ICE COLLECTING DROPLETS, ASSUME THAT CLOUD ICE MEAN DIAM > 100 MICRON
! BEFORE RIMING CAN OCCUR
! ASSUME THAT RIME COLLECTED ON CLOUD ICE DOES NOT LEAD
! TO HALLET-MOSSOP SPLINTERING

         IF (mw_qi3d(islot,K).GE.1.E-8 .AND. mw_qc3d(islot,K).GE.QSMALL) THEN

! PUT IN SIZE DEPENDENT COLLECTION EFFICIENCY BASED ON STOKES LAW
! FROM THOMPSON ET AL. 2004, MWR

            IF (1./mw_lami(islot,K).GE.100.E-6) THEN

           mw_psacwi(islot,K) = CONS16*mw_ain(islot,K)*mw_qc3d(islot,K)*mw_rho(islot,K)*               &
                  mw_n0i(islot,K)/                        &
                  mw_lami(islot,K)**(BI+3.)
           mw_npsacwi(islot,K) = CONS16*mw_ain(islot,K)*mw_nc3d(islot,K)*mw_rho(islot,K)*              &
                  mw_n0i(islot,K)/                        &
                  mw_lami(islot,K)**(BI+3.)
           END IF
         END IF

!.......................................................................
! ACCRETION OF RAIN WATER BY SNOW
! FORMULA FROM IKAWA AND SAITO, 1991, USED BY REISNER ET AL, 1998

         IF (mw_qr3d(islot,K).GE.1.E-8.AND.mw_qni3d(islot,K).GE.1.E-8) THEN

            UMS = mw_asn(islot,K)*CONS3/(mw_lams(islot,K)**BS)
            UMR = mw_arn(islot,K)*CONS4/(mw_lamr(islot,K)**BR)
            UNS = mw_asn(islot,K)*CONS5/mw_lams(islot,K)**BS
            UNR = mw_arn(islot,K)*CONS6/mw_lamr(islot,K)**BR

! SET REASLISTIC LIMITS ON FALLSPEEDS

! bug fix, 10/08/09
            dum=(rhosu/mw_rho(islot,k))**0.54
            UMS=MIN(UMS,1.2*dum)
            UNS=MIN(UNS,1.2*dum)
            UMR=MIN(UMR,9.1*dum)
            UNR=MIN(UNR,9.1*dum)

            mw_pracs(islot,K) = CONS41*(((1.2*UMR-0.95*UMS)**2+                   &
                  0.08*UMS*UMR)**0.5*mw_rho(islot,K)*                      &
                  mw_n0rr(islot,K)*mw_n0s(islot,K)/mw_lamr(islot,K)**3*                              &
                  (5./(mw_lamr(islot,K)**3*mw_lams(islot,K))+                    &
                  2./(mw_lamr(islot,K)**2*mw_lams(islot,K)**2)+                  &				 
                  0.5/(mw_lamr(islot,k)*mw_lams(islot,k)**3)))

            mw_npracs(islot,K) = CONS32*mw_rho(islot,K)*(1.7*(UNR-UNS)**2+            &
                0.3*UNR*UNS)**0.5*mw_n0rr(islot,K)*mw_n0s(islot,K)*              &
                (1./(mw_lamr(islot,K)**3*mw_lams(islot,K))+                      &
                 1./(mw_lamr(islot,K)**2*mw_lams(islot,K)**2)+                   &
                 1./(mw_lamr(islot,K)*mw_lams(islot,K)**3))

! MAKE SURE PRACS DOESN'T EXCEED TOTAL RAIN MIXING RATIO
! AS THIS MAY OTHERWISE RESULT IN TOO MUCH TRANSFER OF WATER DURING
! RIME-SPLINTERING

            mw_pracs(islot,K) = MIN(mw_pracs(islot,K),mw_qr3d(islot,K)/DT)

! COLLECTION OF SNOW BY RAIN - NEEDED FOR GRAUPEL CONVERSION CALCULATIONS
! ONLY CALCULATE IF SNOW AND RAIN MIXING RATIOS EXCEED 0.1 G/KG

! HM MODIFY FOR WRFV3.1
!            IF (IHAIL.EQ.0) THEN
            IF (mw_qni3d(islot,K).GE.0.1E-3.AND.mw_qr3d(islot,K).GE.0.1E-3) THEN
            mw_psacr(islot,K) = CONS31*(((1.2*UMR-0.95*UMS)**2+              &
                  0.08*UMS*UMR)**0.5*mw_rho(islot,K)*                     &
                 mw_n0rr(islot,K)*mw_n0s(islot,K)/mw_lams(islot,K)**3*                               &
                  (5./(mw_lams(islot,K)**3*mw_lamr(islot,K))+                    &
                  2./(mw_lams(islot,K)**2*mw_lamr(islot,K)**2)+                  &
                  0.5/(mw_lams(islot,K)*mw_lamr(islot,K)**3)))            
            END IF
!            END IF

         END IF

!.......................................................................

! COLLECTION OF RAINWATER BY GRAUPEL, FROM IKAWA AND SAITO 1990, 
! USED BY REISNER ET AL 1998
         IF (mw_qr3d(islot,K).GE.1.E-8.AND.mw_qg3d(islot,K).GE.1.E-8) THEN

            UMG = mw_agn(islot,K)*CONS7/(mw_lamg(islot,K)**BG)
            UMR = mw_arn(islot,K)*CONS4/(mw_lamr(islot,K)**BR)
            UNG = mw_agn(islot,K)*CONS8/mw_lamg(islot,K)**BG
            UNR = mw_arn(islot,K)*CONS6/mw_lamr(islot,K)**BR

! SET REASLISTIC LIMITS ON FALLSPEEDS
! bug fix, 10/08/09
            dum=(rhosu/mw_rho(islot,k))**0.54
            UMG=MIN(UMG,20.*dum)
            UNG=MIN(UNG,20.*dum)
            UMR=MIN(UMR,9.1*dum)
            UNR=MIN(UNR,9.1*dum)

            mw_pracg(islot,K) = CONS41*(((1.2*UMR-0.95*UMG)**2+                   &
                  0.08*UMG*UMR)**0.5*mw_rho(islot,K)*                      &
                  mw_n0rr(islot,K)*mw_n0g(islot,K)/mw_lamr(islot,K)**3*                              &
                  (5./(mw_lamr(islot,K)**3*mw_lamg(islot,K))+                    &
                  2./(mw_lamr(islot,K)**2*mw_lamg(islot,K)**2)+				   &
				  0.5/(mw_lamr(islot,k)*mw_lamg(islot,k)**3)))

            mw_npracg(islot,K) = CONS32*mw_rho(islot,K)*(1.7*(UNR-UNG)**2+            &
                0.3*UNR*UNG)**0.5*mw_n0rr(islot,K)*mw_n0g(islot,K)*              &
                (1./(mw_lamr(islot,K)**3*mw_lamg(islot,K))+                      &
                 1./(mw_lamr(islot,K)**2*mw_lamg(islot,K)**2)+                   &
                 1./(mw_lamr(islot,K)*mw_lamg(islot,K)**3))

! MAKE SURE PRACG DOESN'T EXCEED TOTAL RAIN MIXING RATIO
! AS THIS MAY OTHERWISE RESULT IN TOO MUCH TRANSFER OF WATER DURING
! RIME-SPLINTERING

            mw_pracg(islot,K) = MIN(mw_pracg(islot,K),mw_qr3d(islot,K)/DT)

	    END IF

!.......................................................................
! RIME-SPLINTERING - SNOW
! HALLET-MOSSOP (1974)
! NUMBER OF SPLINTERS FORMED IS BASED ON MASS OF RIMED WATER

! DUM1 = MASS OF INDIVIDUAL SPLINTERS

! HM ADD THRESHOLD SNOW AND DROPLET MIXING RATIO FOR RIME-SPLINTERING
! TO LIMIT RIME-SPLINTERING IN STRATIFORM CLOUDS
! THESE THRESHOLDS CORRESPOND WITH GRAUPEL THRESHOLDS IN RH 1984

!v1.4
         IF (mw_qni3d(islot,K).GE.0.1E-3) THEN
         IF (mw_qc3d(islot,K).GE.0.5E-3.OR.mw_qr3d(islot,K).GE.0.1E-3) THEN
         IF (mw_psacws(islot,K).GT.0..OR.mw_pracs(islot,K).GT.0.) THEN
            IF (mw_t3d(islot,K).LT.270.16 .AND. mw_t3d(islot,K).GT.265.16) THEN

               IF (mw_t3d(islot,K).GT.270.16) THEN
                  FMULT = 0.
               ELSE IF (mw_t3d(islot,K).LE.270.16.AND.mw_t3d(islot,K).GT.268.16)  THEN
                  FMULT = (270.16-mw_t3d(islot,K))/2.
               ELSE IF (mw_t3d(islot,K).GE.265.16.AND.mw_t3d(islot,K).LE.268.16)   THEN
                  FMULT = (mw_t3d(islot,K)-265.16)/3.
               ELSE IF (mw_t3d(islot,K).LT.265.16) THEN
                  FMULT = 0.
               END IF

! 1000 IS TO CONVERT FROM KG TO G

! SPLINTERING FROM DROPLETS ACCRETED ONTO SNOW

               IF (mw_psacws(islot,K).GT.0.) THEN
                  mw_nmults(islot,K) = 35.E4*mw_psacws(islot,K)*FMULT*1000.
                  mw_qmults(islot,K) = mw_nmults(islot,K)*MMULT

! CONSTRAIN SO THAT TRANSFER OF MASS FROM SNOW TO ICE CANNOT BE MORE MASS
! THAN WAS RIMED ONTO SNOW

                  mw_qmults(islot,K) = MIN(mw_qmults(islot,K),mw_psacws(islot,K))
                  mw_psacws(islot,K) = mw_psacws(islot,K)-mw_qmults(islot,K)

               END IF

! RIMING AND SPLINTERING FROM ACCRETED RAINDROPS

               IF (mw_pracs(islot,K).GT.0.) THEN
                   mw_nmultr(islot,K) = 35.E4*mw_pracs(islot,K)*FMULT*1000.
                   mw_qmultr(islot,K) = mw_nmultr(islot,K)*MMULT

! CONSTRAIN SO THAT TRANSFER OF MASS FROM SNOW TO ICE CANNOT BE MORE MASS
! THAN WAS RIMED ONTO SNOW

                   mw_qmultr(islot,K) = MIN(mw_qmultr(islot,K),mw_pracs(islot,K))

                   mw_pracs(islot,K) = mw_pracs(islot,K)-mw_qmultr(islot,K)

               END IF

            END IF
         END IF
         END IF
         END IF

!.......................................................................
! RIME-SPLINTERING - GRAUPEL 
! HALLET-MOSSOP (1974)
! NUMBER OF SPLINTERS FORMED IS BASED ON MASS OF RIMED WATER

! DUM1 = MASS OF INDIVIDUAL SPLINTERS

! HM ADD THRESHOLD SNOW MIXING RATIO FOR RIME-SPLINTERING
! TO LIMIT RIME-SPLINTERING IN STRATIFORM CLOUDS

!         IF (IHAIL.EQ.0) THEN
! v1.4
         IF (mw_qg3d(islot,K).GE.0.1E-3) THEN
         IF (mw_qc3d(islot,K).GE.0.5E-3.OR.mw_qr3d(islot,K).GE.0.1E-3) THEN
         IF (mw_psacwg(islot,K).GT.0..OR.mw_pracg(islot,K).GT.0.) THEN
            IF (mw_t3d(islot,K).LT.270.16 .AND. mw_t3d(islot,K).GT.265.16) THEN

               IF (mw_t3d(islot,K).GT.270.16) THEN
                  FMULT = 0.
               ELSE IF (mw_t3d(islot,K).LE.270.16.AND.mw_t3d(islot,K).GT.268.16)  THEN
                  FMULT = (270.16-mw_t3d(islot,K))/2.
               ELSE IF (mw_t3d(islot,K).GE.265.16.AND.mw_t3d(islot,K).LE.268.16)   THEN
                  FMULT = (mw_t3d(islot,K)-265.16)/3.
               ELSE IF (mw_t3d(islot,K).LT.265.16) THEN
                  FMULT = 0.
               END IF

! 1000 IS TO CONVERT FROM KG TO G

! SPLINTERING FROM DROPLETS ACCRETED ONTO GRAUPEL

               IF (mw_psacwg(islot,K).GT.0.) THEN
                  mw_nmultg(islot,K) = 35.E4*mw_psacwg(islot,K)*FMULT*1000.
                  mw_qmultg(islot,K) = mw_nmultg(islot,K)*MMULT

! CONSTRAIN SO THAT TRANSFER OF MASS FROM GRAUPEL TO ICE CANNOT BE MORE MASS
! THAN WAS RIMED ONTO GRAUPEL

                  mw_qmultg(islot,K) = MIN(mw_qmultg(islot,K),mw_psacwg(islot,K))
                  mw_psacwg(islot,K) = mw_psacwg(islot,K)-mw_qmultg(islot,K)

               END IF

! RIMING AND SPLINTERING FROM ACCRETED RAINDROPS

               IF (mw_pracg(islot,K).GT.0.) THEN
                   mw_nmultrg(islot,K) = 35.E4*mw_pracg(islot,K)*FMULT*1000.
                   mw_qmultrg(islot,K) = mw_nmultrg(islot,K)*MMULT

! CONSTRAIN SO THAT TRANSFER OF MASS FROM GRAUPEL TO ICE CANNOT BE MORE MASS
! THAN WAS RIMED ONTO GRAUPEL

                   mw_qmultrg(islot,K) = MIN(mw_qmultrg(islot,K),mw_pracg(islot,K))
                   mw_pracg(islot,K) = mw_pracg(islot,K)-mw_qmultrg(islot,K)

               END IF
               END IF
               END IF
            END IF
            END IF
!         END IF

!........................................................................
! CONVERSION OF RIMED CLOUD WATER ONTO SNOW TO GRAUPEL/HAIL

!           IF (IHAIL.EQ.0) THEN
	   IF (mw_psacws(islot,K).GT.0.) THEN
! ONLY ALLOW CONVERSION IF QNI > 0.1 AND QC > 0.5 G/KG FOLLOWING RUTLEDGE AND HOBBS (1984)
              IF (mw_qni3d(islot,K).GE.0.1E-3.AND.mw_qc3d(islot,K).GE.0.5E-3) THEN

! PORTION OF RIMING CONVERTED TO GRAUPEL (REISNER ET AL. 1998, ORIGINALLY IS1991)
	     mw_pgsacw(islot,K) = MIN(mw_psacws(islot,K),CONS17*DT*mw_n0s(islot,K)*mw_qc3d(islot,K)*mw_qc3d(islot,K)* &
                          mw_asn(islot,K)*mw_asn(islot,K)/ &
                           (mw_rho(islot,K)*mw_lams(islot,K)**(2.*BS+2.))) 

! MIX RAT CONVERTED INTO GRAUPEL AS EMBRYO (REISNER ET AL. 1998, ORIG M1990)
	     DUM = MAX(RHOSN/(RHOG-RHOSN)*mw_pgsacw(islot,K),0.) 

! NUMBER CONCENTRAITON OF EMBRYO GRAUPEL FROM RIMING OF SNOW
	     mw_nscng(islot,K) = DUM/MG0*mw_rho(islot,K)
! LIMIT MAX NUMBER CONVERTED TO SNOW NUMBER
             mw_nscng(islot,K) = MIN(mw_nscng(islot,K),mw_ns3d(islot,K)/DT)

! PORTION OF RIMING LEFT FOR SNOW
             mw_psacws(islot,K) = mw_psacws(islot,K) - mw_pgsacw(islot,K)
             END IF
	   END IF

! CONVERSION OF RIMED RAINWATER ONTO SNOW CONVERTED TO GRAUPEL

	   IF (mw_pracs(islot,K).GT.0.) THEN
! ONLY ALLOW CONVERSION IF QNI > 0.1 AND QR > 0.1 G/KG FOLLOWING RUTLEDGE AND HOBBS (1984)
              IF (mw_qni3d(islot,K).GE.0.1E-3.AND.mw_qr3d(islot,K).GE.0.1E-3) THEN
! PORTION OF COLLECTED RAINWATER CONVERTED TO GRAUPEL (REISNER ET AL. 1998)
	      DUM = CONS18*(4./mw_lams(islot,K))**3*(4./mw_lams(islot,K))**3 &    
                   /(CONS18*(4./mw_lams(islot,K))**3*(4./mw_lams(islot,K))**3+ &  
                   CONS19*(4./mw_lamr(islot,K))**3*(4./mw_lamr(islot,K))**3)
              DUM=MIN(DUM,1.)
              DUM=MAX(DUM,0.)
	      mw_pgracs(islot,K) = (1.-DUM)*mw_pracs(islot,K)
            mw_ngracs(islot,K) = (1.-DUM)*mw_npracs(islot,K)
! LIMIT MAX NUMBER CONVERTED TO MIN OF EITHER RAIN OR SNOW NUMBER CONCENTRATION
            mw_ngracs(islot,K) = MIN(mw_ngracs(islot,K),mw_nr3d(islot,K)/DT)
            mw_ngracs(islot,K) = MIN(mw_ngracs(islot,K),mw_ns3d(islot,K)/DT)

! AMOUNT LEFT FOR SNOW PRODUCTION
            mw_pracs(islot,K) = mw_pracs(islot,K) - mw_pgracs(islot,K)
            mw_npracs(islot,K) = mw_npracs(islot,K) - mw_ngracs(islot,K)
! CONVERSION TO GRAUPEL DUE TO COLLECTION OF SNOW BY RAIN
            mw_psacr(islot,K)=mw_psacr(islot,K)*(1.-DUM)
            END IF
	   END IF
!           END IF

!.......................................................................
! FREEZING OF RAIN DROPS
! FREEZING ALLOWED BELOW -4 C

         IF (mw_t3d(islot,K).LT.269.15.AND.mw_qr3d(islot,K).GE.QSMALL) THEN

! IMMERSION FREEZING (BIGG 1953)
!            MNUCCR(K) = CONS20*NR3D(K)*EXP(AIMM*(273.15-T3D(K)))/LAMR(K)**3 &
!                 /LAMR(K)**3

!            NNUCCR(K) = PI*NR3D(K)*BIMM*EXP(AIMM*(273.15-T3D(K)))/LAMR(K)**3

! hm fix 7/15/13 for consistency w/ original formula
            mw_mnuccr(islot,K) = CONS20*mw_nr3d(islot,K)*(EXP(AIMM*(273.15-mw_t3d(islot,K)))-1.)/mw_lamr(islot,K)**3 &
                 /mw_lamr(islot,K)**3

            mw_nnuccr(islot,K) = PI*mw_nr3d(islot,K)*BIMM*(EXP(AIMM*(273.15-mw_t3d(islot,K)))-1.)/mw_lamr(islot,K)**3

! PREVENT DIVERGENCE BETWEEN MIXING RATIO AND NUMBER CONC
            mw_nnuccr(islot,K) = MIN(mw_nnuccr(islot,K),mw_nr3d(islot,K)/DT)

         END IF

!.......................................................................
! ACCRETION OF CLOUD LIQUID WATER BY RAIN
! CONTINUOUS COLLECTION EQUATION WITH
! GRAVITATIONAL COLLECTION KERNEL, DROPLET FALL SPEED NEGLECTED

         IF (mw_qr3d(islot,K).GE.1.E-8 .AND. mw_qc3d(islot,K).GE.1.E-8) THEN

! 12/13/06 HM ADD, REPLACE WITH NEWER FORMULA FROM
! KHAIROUTDINOV AND KOGAN 2000, MWR

           DUM=(mw_qc3d(islot,K)*mw_qr3d(islot,K))
           mw_pra(islot,K) = 67.*(DUM)**1.15
           mw_npra(islot,K) = mw_pra(islot,K)/(mw_qc3d(islot,K)/mw_nc3d(islot,K))

         END IF
!.......................................................................
! SELF-COLLECTION OF RAIN DROPS
! FROM BEHENG(1994)
! FROM NUMERICAL SIMULATION OF THE STOCHASTIC COLLECTION EQUATION
! AS DESCRINED ABOVE FOR AUTOCONVERSION

         IF (mw_qr3d(islot,K).GE.1.E-8) THEN
! include breakup add 10/09/09
            dum1=300.e-6
            if (1./mw_lamr(islot,k).lt.dum1) then
            dum=1.
            else if (1./mw_lamr(islot,k).ge.dum1) then
            dum=2.-exp(2300.*(1./mw_lamr(islot,k)-dum1))
            end if
!            NRAGG(K) = -8.*NR3D(K)*QR3D(K)*RHO(K)
            mw_nragg(islot,K) = -5.78*dum*mw_nr3d(islot,K)*mw_qr3d(islot,K)*mw_rho(islot,K)
         END IF

!.......................................................................
! AUTOCONVERSION OF CLOUD ICE TO SNOW
! FOLLOWING HARRINGTON ET AL. (1995) WITH MODIFICATION
! HERE IT IS ASSUMED THAT AUTOCONVERSION CAN ONLY OCCUR WHEN THE
! ICE IS GROWING, I.E. IN CONDITIONS OF ICE SUPERSATURATION

         IF (mw_qi3d(islot,K).GE.1.E-8 .AND.mw_qvqvsi(islot,K).GE.1.) THEN

!           COFFI = 2./LAMI(K)
!           IF (COFFI.GE.DCS) THEN
              mw_nprci(islot,K) = CONS21*(mw_qv3d(islot,K)-mw_qvi(islot,K))*mw_rho(islot,K)                         &
                *mw_n0i(islot,K)*EXP(-mw_lami(islot,K)*DCS)*mw_dv(islot,K)/mw_abi(islot,K)
              mw_prci(islot,K) = CONS22*mw_nprci(islot,K)
              mw_nprci(islot,K) = MIN(mw_nprci(islot,K),mw_ni3d(islot,K)/DT)

!           END IF
         END IF

!.......................................................................
! ACCRETION OF CLOUD ICE BY SNOW
! FOR THIS CALCULATION, IT IS ASSUMED THAT THE VS >> VI
! AND DS >> DI FOR CONTINUOUS COLLECTION

         IF (mw_qni3d(islot,K).GE.1.E-8 .AND. mw_qi3d(islot,K).GE.QSMALL) THEN
            mw_prai(islot,K) = CONS23*mw_asn(islot,K)*mw_qi3d(islot,K)*mw_rho(islot,K)*mw_n0s(islot,K)/     &
                     mw_lams(islot,K)**(BS+3.)
            mw_nprai(islot,K) = CONS23*mw_asn(islot,K)*mw_ni3d(islot,K)*                                       &
                  mw_rho(islot,K)*mw_n0s(islot,K)/                                 &
                  mw_lams(islot,K)**(BS+3.)
            mw_nprai(islot,K)=MIN(mw_nprai(islot,K),mw_ni3d(islot,K)/DT)
         END IF

!.......................................................................
! HM, ADD 12/13/06, COLLISION OF RAIN AND ICE TO PRODUCE SNOW OR GRAUPEL
! FOLLOWS REISNER ET AL. 1998
! ASSUMED FALLSPEED AND SIZE OF ICE CRYSTAL << THAN FOR RAIN

         IF (mw_qr3d(islot,K).GE.1.E-8.AND.mw_qi3d(islot,K).GE.1.E-8.AND.mw_t3d(islot,K).LE.273.15) THEN

! ALLOW GRAUPEL FORMATION FROM RAIN-ICE COLLISIONS ONLY IF RAIN MIXING RATIO > 0.1 G/KG,
! OTHERWISE ADD TO SNOW

            IF (mw_qr3d(islot,K).GE.0.1E-3) THEN
            mw_niacr(islot,K)=CONS24*mw_ni3d(islot,K)*mw_n0rr(islot,K)*mw_arn(islot,K) &
                /mw_lamr(islot,K)**(BR+3.)*mw_rho(islot,K)
            mw_piacr(islot,K)=CONS25*mw_ni3d(islot,K)*mw_n0rr(islot,K)*mw_arn(islot,K) &
                /mw_lamr(islot,K)**(BR+3.)/mw_lamr(islot,K)**3*mw_rho(islot,K)
            mw_praci(islot,K)=CONS24*mw_qi3d(islot,K)*mw_n0rr(islot,K)*mw_arn(islot,K)/ &
                mw_lamr(islot,K)**(BR+3.)*mw_rho(islot,K)
            mw_niacr(islot,K)=MIN(mw_niacr(islot,K),mw_nr3d(islot,K)/DT)
            mw_niacr(islot,K)=MIN(mw_niacr(islot,K),mw_ni3d(islot,K)/DT)
            ELSE 
            mw_niacrs(islot,K)=CONS24*mw_ni3d(islot,K)*mw_n0rr(islot,K)*mw_arn(islot,K) &
                /mw_lamr(islot,K)**(BR+3.)*mw_rho(islot,K)
            mw_piacrs(islot,K)=CONS25*mw_ni3d(islot,K)*mw_n0rr(islot,K)*mw_arn(islot,K) &
                /mw_lamr(islot,K)**(BR+3.)/mw_lamr(islot,K)**3*mw_rho(islot,K)
            mw_pracis(islot,K)=CONS24*mw_qi3d(islot,K)*mw_n0rr(islot,K)*mw_arn(islot,K)/ &
                mw_lamr(islot,K)**(BR+3.)*mw_rho(islot,K)
            mw_niacrs(islot,K)=MIN(mw_niacrs(islot,K),mw_nr3d(islot,K)/DT)
            mw_niacrs(islot,K)=MIN(mw_niacrs(islot,K),mw_ni3d(islot,K)/DT)
            END IF
         END IF

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
! NUCLEATION OF CLOUD ICE FROM HOMOGENEOUS AND HETEROGENEOUS FREEZING ON AEROSOL

         IF (INUC.EQ.0) THEN

! add threshold according to Greg Thomspon

         if ((mw_qvqvs(islot,K).GE.0.999.and.mw_t3d(islot,K).le.265.15).or. &
              mw_qvqvsi(islot,K).ge.1.08) then

! hm, modify dec. 5, 2006, replace with cooper curve
      kc2 = 0.005*exp(0.304*(273.15-mw_t3d(islot,K)))*1000. ! convert from L-1 to m-3
! limit to 500 L-1
      kc2 = min(kc2,500.e3)
      kc2=MAX(kc2/mw_rho(islot,k),0.)  ! convert to kg-1

          IF (KC2.GT.mw_ni3d(islot,K)+mw_ns3d(islot,K)+mw_ng3d(islot,K)) THEN
             mw_nnuccd(islot,K) = (KC2-mw_ni3d(islot,K)-mw_ns3d(islot,K)-mw_ng3d(islot,K))/DT
             mw_mnuccd(islot,K) = mw_nnuccd(islot,K)*MI0
          END IF

          END IF

          ELSE IF (INUC.EQ.1) THEN

          IF (mw_t3d(islot,K).LT.273.15.AND.mw_qvqvsi(islot,K).GT.1.) THEN

             KC2 = 0.16*1000./mw_rho(islot,K)  ! CONVERT FROM L-1 TO KG-1
          IF (KC2.GT.mw_ni3d(islot,K)+mw_ns3d(islot,K)+mw_ng3d(islot,K)) THEN
             mw_nnuccd(islot,K) = (KC2-mw_ni3d(islot,K)-mw_ns3d(islot,K)-mw_ng3d(islot,K))/DT
             mw_mnuccd(islot,K) = mw_nnuccd(islot,K)*MI0
          END IF
          END IF

         END IF

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC

 101      CONTINUE

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
! CALCULATE EVAP/SUB/DEP TERMS FOR QI,QNI,QR

! NO VENTILATION FOR CLOUD ICE

        IF (mw_qi3d(islot,K).GE.QSMALL) THEN

         EPSI = 2.*PI*mw_n0i(islot,K)*mw_rho(islot,K)*mw_dv(islot,K)/(mw_lami(islot,K)*mw_lami(islot,K))

      ELSE
         EPSI = 0.
      END IF

      IF (mw_qni3d(islot,K).GE.QSMALL) THEN
        EPSS = 2.*PI*mw_n0s(islot,K)*mw_rho(islot,K)*mw_dv(islot,K)*                            &
                   (F1S/(mw_lams(islot,K)*mw_lams(islot,K))+                       &
                    F2S*(mw_asn(islot,K)*mw_rho(islot,K)/mw_mu(islot,K))**0.5*                      &
                    mw_sc(islot,K)**(1./3.)*CONS10/                   &
               (mw_lams(islot,K)**CONS35))
      ELSE
      EPSS = 0.
      END IF

      IF (mw_qg3d(islot,K).GE.QSMALL) THEN
        EPSG = 2.*PI*mw_n0g(islot,K)*mw_rho(islot,K)*mw_dv(islot,K)*                                &
                   (F1S/(mw_lamg(islot,K)*mw_lamg(islot,K))+                               &
                    F2S*(mw_agn(islot,K)*mw_rho(islot,K)/mw_mu(islot,K))**0.5*                      &
                    mw_sc(islot,K)**(1./3.)*CONS11/                   &
               (mw_lamg(islot,K)**CONS36))


      ELSE
      EPSG = 0.
      END IF

      IF (mw_qr3d(islot,K).GE.QSMALL) THEN
        EPSR = 2.*PI*mw_n0rr(islot,K)*mw_rho(islot,K)*mw_dv(islot,K)*                           &
                   (F1R/(mw_lamr(islot,K)*mw_lamr(islot,K))+                       &
                    F2R*(mw_arn(islot,K)*mw_rho(islot,K)/mw_mu(islot,K))**0.5*                      &
                    mw_sc(islot,K)**(1./3.)*CONS9/                   &
                (mw_lamr(islot,K)**CONS34))
      ELSE
      EPSR = 0.
      END IF

! ONLY INCLUDE REGION OF ICE SIZE DIST < DCS
! DUM IS FRACTION OF D*N(D) < DCS

! LOGIC BELOW FOLLOWS THAT OF HARRINGTON ET AL. 1995 (JAS)
              IF (mw_qi3d(islot,K).GE.QSMALL) THEN              
              DUM=(1.-EXP(-mw_lami(islot,K)*DCS)*(1.+mw_lami(islot,K)*DCS))
              mw_prd(islot,K) = EPSI*(mw_qv3d(islot,K)-mw_qvi(islot,K))/mw_abi(islot,K)*DUM
              ELSE
              DUM=0.
              END IF
! ADD DEPOSITION IN TAIL OF ICE SIZE DIST TO SNOW IF SNOW IS PRESENT
              IF (mw_qni3d(islot,K).GE.QSMALL) THEN
              mw_prds(islot,K) = EPSS*(mw_qv3d(islot,K)-mw_qvi(islot,K))/mw_abi(islot,K)+ &
                EPSI*(mw_qv3d(islot,K)-mw_qvi(islot,K))/mw_abi(islot,K)*(1.-DUM)
! OTHERWISE ADD TO CLOUD ICE
              ELSE
              mw_prd(islot,K) = mw_prd(islot,K)+EPSI*(mw_qv3d(islot,K)-mw_qvi(islot,K))/mw_abi(islot,K)*(1.-DUM)
              END IF
! VAPOR DPEOSITION ON GRAUPEL
              mw_prdg(islot,K) = EPSG*(mw_qv3d(islot,K)-mw_qvi(islot,K))/mw_abi(islot,K)

! NO CONDENSATION ONTO RAIN, ONLY EVAP

           IF (mw_qv3d(islot,K).LT.mw_qvs(islot,K)) THEN
              mw_pre(islot,K) = EPSR*(mw_qv3d(islot,K)-mw_qvs(islot,K))/mw_ab(islot,K)
              mw_pre(islot,K) = MIN(mw_pre(islot,K),0.)
           ELSE
              mw_pre(islot,K) = 0.
           END IF

! MAKE SURE NOT PUSHED INTO ICE SUPERSAT/SUBSAT
! FORMULA FROM REISNER 2 SCHEME

           DUM = (mw_qv3d(islot,K)-mw_qvi(islot,K))/DT

           FUDGEF = 0.9999
           SUM_DEP = mw_prd(islot,K)+mw_prds(islot,K)+mw_mnuccd(islot,K)+mw_prdg(islot,K)

           IF( (DUM.GT.0. .AND. SUM_DEP.GT.DUM*FUDGEF) .OR.                      &
               (DUM.LT.0. .AND. SUM_DEP.LT.DUM*FUDGEF) ) THEN
               mw_mnuccd(islot,K) = FUDGEF*mw_mnuccd(islot,K)*DUM/SUM_DEP
               mw_prd(islot,K) = FUDGEF*mw_prd(islot,K)*DUM/SUM_DEP
               mw_prds(islot,K) = FUDGEF*mw_prds(islot,K)*DUM/SUM_DEP
	       mw_prdg(islot,K) = FUDGEF*mw_prdg(islot,K)*DUM/SUM_DEP
           ENDIF

! IF CLOUD ICE/SNOW/GRAUPEL VAP DEPOSITION IS NEG, THEN ASSIGN TO SUBLIMATION PROCESSES

           IF (mw_prd(islot,K).LT.0.) THEN
              mw_eprd(islot,K)=mw_prd(islot,K)
              mw_prd(islot,K)=0.
           END IF
           IF (mw_prds(islot,K).LT.0.) THEN
              mw_eprds(islot,K)=mw_prds(islot,K)
              mw_prds(islot,K)=0.
           END IF
           IF (mw_prdg(islot,K).LT.0.) THEN
              mw_eprdg(islot,K)=mw_prdg(islot,K)
              mw_prdg(islot,K)=0.
           END IF

!.......................................................................
!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC

! CONSERVATION OF WATER
! THIS IS ADOPTED LOOSELY FROM MM5 RESINER CODE. HOWEVER, HERE WE
! ONLY ADJUST PROCESSES THAT ARE NEGATIVE, RATHER THAN ALL PROCESSES.

! IF MIXING RATIOS LESS THAN QSMALL, THEN NO DEPLETION OF WATER
! THROUGH MICROPHYSICAL PROCESSES, SKIP CONSERVATION

! NOTE: CONSERVATION CHECK NOT APPLIED TO NUMBER CONCENTRATION SPECIES. ADDITIONAL CATCH
! BELOW WILL PREVENT NEGATIVE NUMBER CONCENTRATION
! FOR EACH MICROPHYSICAL PROCESS WHICH PROVIDES A SOURCE FOR NUMBER, THERE IS A CHECK
! TO MAKE SURE THAT CAN'T EXCEED TOTAL NUMBER OF DEPLETED SPECIES WITH THE TIME
! STEP

!****SENSITIVITY - NO ICE

      IF (ILIQ.EQ.1) THEN
      mw_mnuccc(islot,K)=0.
      mw_nnuccc(islot,K)=0.
      mw_mnuccr(islot,K)=0.
      mw_nnuccr(islot,K)=0.
      mw_mnuccd(islot,K)=0.
      mw_nnuccd(islot,K)=0.
      END IF

! ****SENSITIVITY - NO GRAUPEL
      IF (IGRAUP.EQ.1) THEN
            mw_pracg(islot,K) = 0.
            mw_psacr(islot,K) = 0.
	    mw_psacwg(islot,K) = 0.
	    mw_prdg(islot,K) = 0.
	    mw_eprdg(islot,K) = 0.
            mw_evpmg(islot,K) = 0.
            mw_pgmlt(islot,K) = 0.
	    mw_npracg(islot,K) = 0.
	    mw_npsacwg(islot,K) = 0.
	    mw_nscng(islot,K) = 0.
 	    mw_ngracs(islot,K) = 0.
	    mw_nsubg(islot,K) = 0.
	    mw_ngmltg(islot,K) = 0.
            mw_ngmltr(islot,K) = 0.
! fix 053011
            mw_piacrs(islot,K)=mw_piacrs(islot,K)+mw_piacr(islot,K)
            mw_piacr(islot,K) = 0.
! fix 070713
	    mw_pracis(islot,K)=mw_pracis(islot,K)+mw_praci(islot,K)
	    mw_praci(islot,K) = 0.
	    mw_psacws(islot,K)=mw_psacws(islot,K)+mw_pgsacw(islot,K)
	    mw_pgsacw(islot,K) = 0.
	    mw_pracs(islot,K)=mw_pracs(islot,K)+mw_pgracs(islot,K)
	    mw_pgracs(islot,K) = 0.
       END IF

! CONSERVATION OF QC

      DUM = (mw_prc(islot,K)+mw_pra(islot,K)+mw_mnuccc(islot,K)+mw_psacws(islot,K)+mw_psacwi(islot,K)+mw_qmults(islot,K)+ &
         mw_psacwg(islot,K)+mw_pgsacw(islot,K)+mw_qmultg(islot,K))*DT

      IF (DUM.GT.mw_qc3d(islot,K).AND.mw_qc3d(islot,K).GE.QSMALL) THEN
        RATIO = mw_qc3d(islot,K)/DUM

        mw_prc(islot,K) = mw_prc(islot,K)*RATIO
        mw_pra(islot,K) = mw_pra(islot,K)*RATIO
        mw_mnuccc(islot,K) = mw_mnuccc(islot,K)*RATIO
        mw_psacws(islot,K) = mw_psacws(islot,K)*RATIO
        mw_psacwi(islot,K) = mw_psacwi(islot,K)*RATIO
        mw_qmults(islot,K) = mw_qmults(islot,K)*RATIO
        mw_qmultg(islot,K) = mw_qmultg(islot,K)*RATIO
        mw_psacwg(islot,K) = mw_psacwg(islot,K)*RATIO
	mw_pgsacw(islot,K) = mw_pgsacw(islot,K)*RATIO
        END IF
 
! CONSERVATION OF QI

      DUM = (-mw_prd(islot,K)-mw_mnuccc(islot,K)+mw_prci(islot,K)+mw_prai(islot,K)-mw_qmults(islot,K)-mw_qmultg(islot,K)- &
         mw_qmultr(islot,K)-mw_qmultrg(islot,K) &
                -mw_mnuccd(islot,K)+mw_praci(islot,K)+mw_pracis(islot,K)-mw_eprd(islot,K)-mw_psacwi(islot,K))*DT

      IF (DUM.GT.mw_qi3d(islot,K).AND.mw_qi3d(islot,K).GE.QSMALL) THEN

        RATIO = (mw_qi3d(islot,K)/DT+mw_prd(islot,K)+mw_mnuccc(islot,K)+mw_qmults(islot,K)+mw_qmultg(islot,K)+mw_qmultr(islot,K)+ &
           mw_qmultrg(islot,K)+ &
                     mw_mnuccd(islot,K)+mw_psacwi(islot,K))/ &
                      (mw_prci(islot,K)+mw_prai(islot,K)+mw_praci(islot,K)+mw_pracis(islot,K)-mw_eprd(islot,K))

        mw_prci(islot,K) = mw_prci(islot,K)*RATIO
        mw_prai(islot,K) = mw_prai(islot,K)*RATIO
        mw_praci(islot,K) = mw_praci(islot,K)*RATIO
        mw_pracis(islot,K) = mw_pracis(islot,K)*RATIO
        mw_eprd(islot,K) = mw_eprd(islot,K)*RATIO

        END IF

! CONSERVATION OF QR

      DUM=((mw_pracs(islot,K)-mw_pre(islot,K))+(mw_qmultr(islot,K)+mw_qmultrg(islot,K)-mw_prc(islot,K))+(mw_mnuccr(islot,K)- &
         mw_pra(islot,K))+ &
             mw_piacr(islot,K)+mw_piacrs(islot,K)+mw_pgracs(islot,K)+mw_pracg(islot,K))*DT

      IF (DUM.GT.mw_qr3d(islot,K).AND.mw_qr3d(islot,K).GE.QSMALL) THEN

        RATIO = (mw_qr3d(islot,K)/DT+mw_prc(islot,K)+mw_pra(islot,K))/ &
             (-mw_pre(islot,K)+mw_qmultr(islot,K)+mw_qmultrg(islot,K)+mw_pracs(islot,K)+mw_mnuccr(islot,K)+mw_piacr(islot,K)+ &
                mw_piacrs(islot,K)+mw_pgracs(islot,K)+mw_pracg(islot,K))

        mw_pre(islot,K) = mw_pre(islot,K)*RATIO
        mw_pracs(islot,K) = mw_pracs(islot,K)*RATIO
        mw_qmultr(islot,K) = mw_qmultr(islot,K)*RATIO
        mw_qmultrg(islot,K) = mw_qmultrg(islot,K)*RATIO
        mw_mnuccr(islot,K) = mw_mnuccr(islot,K)*RATIO
        mw_piacr(islot,K) = mw_piacr(islot,K)*RATIO
        mw_piacrs(islot,K) = mw_piacrs(islot,K)*RATIO
        mw_pgracs(islot,K) = mw_pgracs(islot,K)*RATIO
        mw_pracg(islot,K) = mw_pracg(islot,K)*RATIO

        END IF

! CONSERVATION OF QNI
! CONSERVATION FOR GRAUPEL SCHEME

        IF (IGRAUP.EQ.0) THEN

      DUM = (-mw_prds(islot,K)-mw_psacws(islot,K)-mw_prai(islot,K)-mw_prci(islot,K)-mw_pracs(islot,K)-mw_eprds(islot,K)+ &
         mw_psacr(islot,K)-mw_piacrs(islot,K)-mw_pracis(islot,K))*DT

      IF (DUM.GT.mw_qni3d(islot,K).AND.mw_qni3d(islot,K).GE.QSMALL) THEN

        RATIO = (mw_qni3d(islot,K)/DT+mw_prds(islot,K)+mw_psacws(islot,K)+mw_prai(islot,K)+mw_prci(islot,K)+mw_pracs(islot,K)+ &
           mw_piacrs(islot,K)+mw_pracis(islot,K))/(-mw_eprds(islot,K)+mw_psacr(islot,K))

       mw_eprds(islot,K) = mw_eprds(islot,K)*RATIO
       mw_psacr(islot,K) = mw_psacr(islot,K)*RATIO

       END IF

! FOR NO GRAUPEL, NEED TO INCLUDE FREEZING OF RAIN FOR SNOW
       ELSE IF (IGRAUP.EQ.1) THEN

      DUM = (-mw_prds(islot,K)-mw_psacws(islot,K)-mw_prai(islot,K)-mw_prci(islot,K)-mw_pracs(islot,K)-mw_eprds(islot,K)+ &
         mw_psacr(islot,K)-mw_piacrs(islot,K)-mw_pracis(islot,K)-mw_mnuccr(islot,K))*DT

      IF (DUM.GT.mw_qni3d(islot,K).AND.mw_qni3d(islot,K).GE.QSMALL) THEN

       RATIO = (mw_qni3d(islot,K)/DT+mw_prds(islot,K)+mw_psacws(islot,K)+mw_prai(islot,K)+mw_prci(islot,K)+mw_pracs(islot,K)+ &
          mw_piacrs(islot,K)+mw_pracis(islot,K)+mw_mnuccr(islot,K))/(-mw_eprds(islot,K)+mw_psacr(islot,K))

       mw_eprds(islot,K) = mw_eprds(islot,K)*RATIO
       mw_psacr(islot,K) = mw_psacr(islot,K)*RATIO

       END IF

       END IF

! CONSERVATION OF QG

      DUM = (-mw_psacwg(islot,K)-mw_pracg(islot,K)-mw_pgsacw(islot,K)-mw_pgracs(islot,K)-mw_prdg(islot,K)-mw_mnuccr(islot,K)- &
         mw_eprdg(islot,K)-mw_piacr(islot,K)-mw_praci(islot,K)-mw_psacr(islot,K))*DT

      IF (DUM.GT.mw_qg3d(islot,K).AND.mw_qg3d(islot,K).GE.QSMALL) THEN

        RATIO = (mw_qg3d(islot,K)/DT+mw_psacwg(islot,K)+mw_pracg(islot,K)+mw_pgsacw(islot,K)+mw_pgracs(islot,K)+mw_prdg(islot,K)+ &
           mw_mnuccr(islot,K)+mw_psacr(islot,K)+&
                  mw_piacr(islot,K)+mw_praci(islot,K))/(-mw_eprdg(islot,K))

       mw_eprdg(islot,K) = mw_eprdg(islot,K)*RATIO

      END IF

! TENDENCIES

      mw_qv3dten(islot,K) = mw_qv3dten(islot,K)+(-mw_pre(islot,K)-mw_prd(islot,K)-mw_prds(islot,K)-mw_mnuccd(islot,K)- &
         mw_eprd(islot,K)-mw_eprds(islot,K)-mw_prdg(islot,K)-mw_eprdg(islot,K))

! BUG FIX HM, 3/1/11, INCLUDE PIACR AND PIACRS
      mw_t3dten(islot,K) = mw_t3dten(islot,K)+(mw_pre(islot,K)                                 &
               *mw_xxlv(islot,K)+(mw_prd(islot,K)+mw_prds(islot,K)+                            &
                mw_mnuccd(islot,K)+mw_eprd(islot,K)+mw_eprds(islot,K)+mw_prdg(islot,K)+mw_eprdg(islot,K))* &
                   mw_xxls(islot,K)+         &
               (mw_psacws(islot,K)+mw_psacwi(islot,K)+mw_mnuccc(islot,K)+mw_mnuccr(islot,K)+                      &
                mw_qmults(islot,K)+mw_qmultg(islot,K)+mw_qmultr(islot,K)+mw_qmultrg(islot,K)+mw_pracs(islot,K) &
                +mw_psacwg(islot,K)+mw_pracg(islot,K)+mw_pgsacw(islot,K)+mw_pgracs(islot,K)+mw_piacr(islot,K)+ &
                   mw_piacrs(islot,K))*mw_xlf(islot,K))/mw_cpm(islot,K)

      mw_qc3dten(islot,K) = mw_qc3dten(islot,K)+                                      &
                 (-mw_pra(islot,K)-mw_prc(islot,K)-mw_mnuccc(islot,K)+mw_pcc(islot,K)-                  &
                  mw_psacws(islot,K)-mw_psacwi(islot,K)-mw_qmults(islot,K)-mw_qmultg(islot,K)-mw_psacwg(islot,K)-mw_pgsacw(islot,K))
      mw_qi3dten(islot,K) = mw_qi3dten(islot,K)+                                      &
         (mw_prd(islot,K)+mw_eprd(islot,K)+mw_psacwi(islot,K)+mw_mnuccc(islot,K)-mw_prci(islot,K)-                                 &
                  mw_prai(islot,K)+mw_qmults(islot,K)+mw_qmultg(islot,K)+mw_qmultr(islot,K)+mw_qmultrg(islot,K)+ &
                     mw_mnuccd(islot,K)-mw_praci(islot,K)-mw_pracis(islot,K))
      mw_qr3dten(islot,K) = mw_qr3dten(islot,K)+                                      &
                 (mw_pre(islot,K)+mw_pra(islot,K)+mw_prc(islot,K)-mw_pracs(islot,K)-mw_mnuccr(islot,K)-mw_qmultr(islot,K)- &
                    mw_qmultrg(islot,K) &
             -mw_piacr(islot,K)-mw_piacrs(islot,K)-mw_pracg(islot,K)-mw_pgracs(islot,K))

      IF (IGRAUP.EQ.0) THEN

      mw_qni3dten(islot,K) = mw_qni3dten(islot,K)+                                    &
           (mw_prai(islot,K)+mw_psacws(islot,K)+mw_prds(islot,K)+mw_pracs(islot,K)+mw_prci(islot,K)+mw_eprds(islot,K)- &
              mw_psacr(islot,K)+mw_piacrs(islot,K)+mw_pracis(islot,K))
      mw_ns3dten(islot,K) = mw_ns3dten(islot,K)+(mw_nsagg(islot,K)+mw_nprci(islot,K)-mw_nscng(islot,K)-mw_ngracs(islot,K)+ &
         mw_niacrs(islot,K))
      mw_qg3dten(islot,K) = mw_qg3dten(islot,K)+(mw_pracg(islot,K)+mw_psacwg(islot,K)+mw_pgsacw(islot,K)+mw_pgracs(islot,K)+ &
                    mw_prdg(islot,K)+mw_eprdg(islot,K)+mw_mnuccr(islot,K)+mw_piacr(islot,K)+mw_praci(islot,K)+mw_psacr(islot,K))
      mw_ng3dten(islot,K) = mw_ng3dten(islot,K)+(mw_nscng(islot,K)+mw_ngracs(islot,K)+mw_nnuccr(islot,K)+mw_niacr(islot,K))

! FOR NO GRAUPEL, NEED TO INCLUDE FREEZING OF RAIN FOR SNOW
      ELSE IF (IGRAUP.EQ.1) THEN

      mw_qni3dten(islot,K) = mw_qni3dten(islot,K)+                                    &
           (mw_prai(islot,K)+mw_psacws(islot,K)+mw_prds(islot,K)+mw_pracs(islot,K)+mw_prci(islot,K)+mw_eprds(islot,K)- &
              mw_psacr(islot,K)+mw_piacrs(islot,K)+mw_pracis(islot,K)+mw_mnuccr(islot,K))
      mw_ns3dten(islot,K) = mw_ns3dten(islot,K)+(mw_nsagg(islot,K)+mw_nprci(islot,K)-mw_nscng(islot,K)-mw_ngracs(islot,K)+ &
         mw_niacrs(islot,K)+mw_nnuccr(islot,K))

      END IF

      mw_nc3dten(islot,K) = mw_nc3dten(islot,K)+(-mw_nnuccc(islot,K)-mw_npsacws(islot,K)                &
            -mw_npra(islot,K)-mw_nprc(islot,K)-mw_npsacwi(islot,K)-mw_npsacwg(islot,K))

      mw_ni3dten(islot,K) = mw_ni3dten(islot,K)+                                      &
       (mw_nnuccc(islot,K)-mw_nprci(islot,K)-mw_nprai(islot,K)+mw_nmults(islot,K)+mw_nmultg(islot,K)+mw_nmultr(islot,K)+ &
          mw_nmultrg(islot,K)+ &
               mw_nnuccd(islot,K)-mw_niacr(islot,K)-mw_niacrs(islot,K))

      mw_nr3dten(islot,K) = mw_nr3dten(islot,K)+(mw_nprc1(islot,K)-mw_npracs(islot,K)-mw_nnuccr(islot,K)      &
                   +mw_nragg(islot,K)-mw_niacr(islot,K)-mw_niacrs(islot,K)-mw_npracg(islot,K)-mw_ngracs(islot,K))

! HM ADD, WRF-CHEM, ADD TENDENCIES FOR C2PREC

	mw_c2prec(islot,K) = mw_pra(islot,K)+mw_prc(islot,K)+mw_psacws(islot,K)+mw_qmults(islot,K)+mw_qmultg(islot,K)+mw_psacwg(islot,K)+ &
       mw_pgsacw(islot,K)+mw_mnuccc(islot,K)+mw_psacwi(islot,K)
!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
! NOW CALCULATE SATURATION ADJUSTMENT TO CONDENSE EXTRA VAPOR ABOVE
! WATER SATURATION

      DUMT = mw_t3d(islot,K)+DT*mw_t3dten(islot,K)
      DUMQV = mw_qv3d(islot,K)+DT*mw_qv3dten(islot,K)
! hm, add fix for low pressure, 5/12/10
      dum=min(0.99*mw_pres(islot,k),POLYSVP(DUMT,0))
      DUMQSS = EP_2*dum/(mw_pres(islot,K)-dum)
      DUMQC = mw_qc3d(islot,K)+DT*mw_qc3dten(islot,K)
      DUMQC = MAX(DUMQC,0.)

! SATURATION ADJUSTMENT FOR LIQUID

      DUMS = DUMQV-DUMQSS
      mw_pcc(islot,K) = DUMS/(1.+mw_xxlv(islot,K)**2*DUMQSS/(mw_cpm(islot,K)*RV*DUMT**2))/DT
      IF (mw_pcc(islot,K)*DT+DUMQC.LT.0.) THEN
           mw_pcc(islot,K) = -DUMQC/DT
      END IF

      mw_qv3dten(islot,K) = mw_qv3dten(islot,K)-mw_pcc(islot,K)
      mw_t3dten(islot,K) = mw_t3dten(islot,K)+mw_pcc(islot,K)*mw_xxlv(islot,K)/mw_cpm(islot,K)
      mw_qc3dten(islot,K) = mw_qc3dten(islot,K)+mw_pcc(islot,K)

!.......................................................................
! ACTIVATION OF CLOUD DROPLETS
! ACTIVATION OF DROPLET CURRENTLY NOT CALCULATED
! DROPLET CONCENTRATION IS SPECIFIED !!!!!

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
! SUBLIMATE, MELT, OR EVAPORATE NUMBER CONCENTRATION
! THIS FORMULATION ASSUMES 1:1 RATIO BETWEEN MASS LOSS AND
! LOSS OF NUMBER CONCENTRATION

!     IF (PCC(K).LT.0.) THEN
!        DUM = PCC(K)*DT/QC3D(K)
!           DUM = MAX(-1.,DUM)
!        NSUBC(K) = DUM*NC3D(K)/DT
!     END IF

      IF (mw_eprd(islot,K).LT.0.) THEN
         DUM = mw_eprd(islot,K)*DT/mw_qi3d(islot,K)
            DUM = MAX(-1.,DUM)
         mw_nsubi(islot,K) = DUM*mw_ni3d(islot,K)/DT
      END IF
      IF (mw_eprds(islot,K).LT.0.) THEN
         DUM = mw_eprds(islot,K)*DT/mw_qni3d(islot,K)
           DUM = MAX(-1.,DUM)
         mw_nsubs(islot,K) = DUM*mw_ns3d(islot,K)/DT
      END IF
      IF (mw_pre(islot,K).LT.0.) THEN
         DUM = mw_pre(islot,K)*DT/mw_qr3d(islot,K)
           DUM = MAX(-1.,DUM)
         mw_nsubr(islot,K) = DUM*mw_nr3d(islot,K)/DT
      END IF
      IF (mw_eprdg(islot,K).LT.0.) THEN
         DUM = mw_eprdg(islot,K)*DT/mw_qg3d(islot,K)
           DUM = MAX(-1.,DUM)
         mw_nsubg(islot,K) = DUM*mw_ng3d(islot,K)/DT
      END IF

!        nsubr(k)=0.
!        nsubs(k)=0.
!        nsubg(k)=0.

! UPDATE TENDENCIES

!        NC3DTEN(K) = NC3DTEN(K)+NSUBC(K)
         mw_ni3dten(islot,K) = mw_ni3dten(islot,K)+mw_nsubi(islot,K)
         mw_ns3dten(islot,K) = mw_ns3dten(islot,K)+mw_nsubs(islot,K)
         mw_ng3dten(islot,K) = mw_ng3dten(islot,K)+mw_nsubg(islot,K)
         mw_nr3dten(islot,K) = mw_nr3dten(islot,K)+mw_nsubr(islot,K)

#if (WRF_CHEM == 1)
      IF( has_wetscav ) THEN
         mw_evapprod(islot,k) = - mw_pre(islot,K) - mw_eprds(islot,K) - mw_eprdg(islot,K) 
         mw_rainprod(islot,k) = mw_pra(islot,K) + mw_prc(islot,K) + mw_psacws(islot,K) + mw_psacwg(islot,K) + mw_pgsacw(islot,K) & 
                       + mw_prai(islot,K) + mw_prci(islot,K) + mw_praci(islot,K) + mw_pracis(islot,K)  &
                       + mw_prds(islot,K) + mw_prdg(islot,K)
      ENDIF
#endif

         END IF !!!!!! TEMPERATURE

! SWITCH LTRUE TO 1, SINCE HYDROMETEORS ARE PRESENT
         LTRUE = 1

 200     CONTINUE

        END DO

! INITIALIZE PRECIP AND SNOW RATES
      PRECRT = 0.
      SNOWRT = 0.
! hm added 7/13/13
      SNOWPRT = 0.
      GRPLPRT = 0.

! IF THERE ARE NO HYDROMETEORS, THEN SKIP TO END OF SUBROUTINE

        IF (LTRUE.EQ.0) GOTO 400

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
!.......................................................................
! CALCULATE SEDIMENATION
! THE NUMERICS HERE FOLLOW FROM REISNER ET AL. (1998)
! FALLOUT TERMS ARE CALCULATED ON SPLIT TIME STEPS TO ENSURE NUMERICAL
! STABILITY, I.E. COURANT# < 1

!.......................................................................

      NSTEP = 1

      DO K = KTE,KTS,-1

        mw_dumi(islot,K) = mw_qi3d(islot,K)+mw_qi3dten(islot,K)*DT
        mw_dumqs(islot,K) = mw_qni3d(islot,K)+mw_qni3dten(islot,K)*DT
        mw_dumr(islot,K) = mw_qr3d(islot,K)+mw_qr3dten(islot,K)*DT
        mw_dumfni(islot,K) = mw_ni3d(islot,K)+mw_ni3dten(islot,K)*DT
        mw_dumfns(islot,K) = mw_ns3d(islot,K)+mw_ns3dten(islot,K)*DT
        mw_dumfnr(islot,K) = mw_nr3d(islot,K)+mw_nr3dten(islot,K)*DT
        mw_dumc(islot,K) = mw_qc3d(islot,K)+mw_qc3dten(islot,K)*DT
        mw_dumfnc(islot,K) = mw_nc3d(islot,K)+mw_nc3dten(islot,K)*DT
	mw_dumg(islot,K) = mw_qg3d(islot,K)+mw_qg3dten(islot,K)*DT
	mw_dumfng(islot,K) = mw_ng3d(islot,K)+mw_ng3dten(islot,K)*DT

! SWITCH FOR CONSTANT DROPLET NUMBER
        IF (iinum.EQ.1) THEN
        mw_dumfnc(islot,K) = mw_nc3d(islot,K)
        END IF

! GET DUMMY LAMDA FOR SEDIMENTATION CALCULATIONS

! MAKE SURE NUMBER CONCENTRATIONS ARE POSITIVE
      mw_dumfni(islot,K) = MAX(0.,mw_dumfni(islot,K))
      mw_dumfns(islot,K) = MAX(0.,mw_dumfns(islot,K))
      mw_dumfnc(islot,K) = MAX(0.,mw_dumfnc(islot,K))
      mw_dumfnr(islot,K) = MAX(0.,mw_dumfnr(islot,K))
      mw_dumfng(islot,K) = MAX(0.,mw_dumfng(islot,K))

!......................................................................
! CLOUD ICE

      IF (mw_dumi(islot,K).GE.QSMALL) THEN
        DLAMI = (CONS12*mw_dumfni(islot,K)/mw_dumi(islot,K))**(1./DI)
        DLAMI=MAX(DLAMI,LAMMINI)
        DLAMI=MIN(DLAMI,LAMMAXI)
      END IF
!......................................................................
! RAIN

      IF (mw_dumr(islot,K).GE.QSMALL) THEN
        DLAMR = (PI*RHOW*mw_dumfnr(islot,K)/mw_dumr(islot,K))**(1./3.)
        DLAMR=MAX(DLAMR,LAMMINR)
        DLAMR=MIN(DLAMR,LAMMAXR)
      END IF
!......................................................................
! CLOUD DROPLETS

      IF (mw_dumc(islot,K).GE.QSMALL) THEN
         DUM = mw_pres(islot,K)/(287.15*mw_t3d(islot,K))
         mw_pgam(islot,K)=0.0005714*(mw_nc3d(islot,K)/1.E6*DUM)+0.2714
         mw_pgam(islot,K)=1./(mw_pgam(islot,K)**2)-1.
         mw_pgam(islot,K)=MAX(mw_pgam(islot,K),2.)
         mw_pgam(islot,K)=MIN(mw_pgam(islot,K),10.)

        DLAMC = (CONS26*mw_dumfnc(islot,K)*GAMMA(mw_pgam(islot,K)+4.)/(mw_dumc(islot,K)*GAMMA(mw_pgam(islot,K)+1.)))**(1./3.)
        LAMMIN = (mw_pgam(islot,K)+1.)/60.E-6
        LAMMAX = (mw_pgam(islot,K)+1.)/1.E-6
        DLAMC=MAX(DLAMC,LAMMIN)
        DLAMC=MIN(DLAMC,LAMMAX)
      END IF
!......................................................................
! SNOW

      IF (mw_dumqs(islot,K).GE.QSMALL) THEN
        DLAMS = (CONS1*mw_dumfns(islot,K)/ mw_dumqs(islot,K))**(1./DS)
        DLAMS=MAX(DLAMS,LAMMINS)
        DLAMS=MIN(DLAMS,LAMMAXS)
      END IF
!......................................................................
! GRAUPEL

      IF (mw_dumg(islot,K).GE.QSMALL) THEN
        DLAMG = (CONS2*mw_dumfng(islot,K)/ mw_dumg(islot,K))**(1./DG)
        DLAMG=MAX(DLAMG,LAMMING)
        DLAMG=MIN(DLAMG,LAMMAXG)
      END IF

!......................................................................
! CALCULATE NUMBER-WEIGHTED AND MASS-WEIGHTED TERMINAL FALL SPEEDS

! CLOUD WATER

      IF (mw_dumc(islot,K).GE.QSMALL) THEN
      UNC =  mw_acn(islot,K)*GAMMA(1.+BC+mw_pgam(islot,K))/ (DLAMC**BC*GAMMA(mw_pgam(islot,K)+1.))
      UMC = mw_acn(islot,K)*GAMMA(4.+BC+mw_pgam(islot,K))/  (DLAMC**BC*GAMMA(mw_pgam(islot,K)+4.))
      ELSE
      UMC = 0.
      UNC = 0.
      END IF

      IF (mw_dumi(islot,K).GE.QSMALL) THEN
      UNI =  mw_ain(islot,K)*CONS27/DLAMI**BI
      UMI = mw_ain(islot,K)*CONS28/(DLAMI**BI)
      ELSE
      UMI = 0.
      UNI = 0.
      END IF

      IF (mw_dumr(islot,K).GE.QSMALL) THEN
      UNR = mw_arn(islot,K)*CONS6/DLAMR**BR
      UMR = mw_arn(islot,K)*CONS4/(DLAMR**BR)
      ELSE
      UMR = 0.
      UNR = 0.
      END IF

      IF (mw_dumqs(islot,K).GE.QSMALL) THEN
      UMS = mw_asn(islot,K)*CONS3/(DLAMS**BS)
      UNS = mw_asn(islot,K)*CONS5/DLAMS**BS
      ELSE
      UMS = 0.
      UNS = 0.
      END IF

      IF (mw_dumg(islot,K).GE.QSMALL) THEN
      UMG = mw_agn(islot,K)*CONS7/(DLAMG**BG)
      UNG = mw_agn(islot,K)*CONS8/DLAMG**BG
      ELSE
      UMG = 0.
      UNG = 0.
      END IF

! SET REALISTIC LIMITS ON FALLSPEED

! bug fix, 10/08/09
        dum=(rhosu/mw_rho(islot,k))**0.54
        UMS=MIN(UMS,1.2*dum)
        UNS=MIN(UNS,1.2*dum)
! fix 053011
! fix for correction by AA 4/6/11
        UMI=MIN(UMI,1.2*(rhosu/mw_rho(islot,k))**0.35)
        UNI=MIN(UNI,1.2*(rhosu/mw_rho(islot,k))**0.35)
        UMR=MIN(UMR,9.1*dum)
        UNR=MIN(UNR,9.1*dum)
        UMG=MIN(UMG,20.*dum)
        UNG=MIN(UNG,20.*dum)

      mw_fr(islot,K) = UMR
      mw_fi(islot,K) = UMI
      mw_fni(islot,K) = UNI
      mw_fs(islot,K) = UMS
      mw_fns(islot,K) = UNS
      mw_fnr(islot,K) = UNR
      mw_fc(islot,K) = UMC
      mw_fnc(islot,K) = UNC
      mw_fg(islot,K) = UMG
      mw_fng(islot,K) = UNG

! V3.3 MODIFY FALLSPEED BELOW LEVEL OF PRECIP

	IF (K.LE.KTE-1) THEN
        IF (mw_fr(islot,K).LT.1.E-10) THEN
	mw_fr(islot,K)=mw_fr(islot,K+1)
	END IF
        IF (mw_fi(islot,K).LT.1.E-10) THEN
	mw_fi(islot,K)=mw_fi(islot,K+1)
	END IF
        IF (mw_fni(islot,K).LT.1.E-10) THEN
	mw_fni(islot,K)=mw_fni(islot,K+1)
	END IF
        IF (mw_fs(islot,K).LT.1.E-10) THEN
	mw_fs(islot,K)=mw_fs(islot,K+1)
	END IF
        IF (mw_fns(islot,K).LT.1.E-10) THEN
	mw_fns(islot,K)=mw_fns(islot,K+1)
	END IF
        IF (mw_fnr(islot,K).LT.1.E-10) THEN
	mw_fnr(islot,K)=mw_fnr(islot,K+1)
	END IF
        IF (mw_fc(islot,K).LT.1.E-10) THEN
	mw_fc(islot,K)=mw_fc(islot,K+1)
	END IF
        IF (mw_fnc(islot,K).LT.1.E-10) THEN
	mw_fnc(islot,K)=mw_fnc(islot,K+1)
	END IF
        IF (mw_fg(islot,K).LT.1.E-10) THEN
	mw_fg(islot,K)=mw_fg(islot,K+1)
	END IF
        IF (mw_fng(islot,K).LT.1.E-10) THEN
	mw_fng(islot,K)=mw_fng(islot,K+1)
	END IF
	END IF ! K LE KTE-1

! CALCULATE NUMBER OF SPLIT TIME STEPS

      RGVM = MAX(mw_fr(islot,K),mw_fi(islot,K),mw_fs(islot,K),mw_fc(islot,K),mw_fni(islot,K),mw_fnr(islot,K),mw_fns(islot,K), &
         mw_fnc(islot,K),mw_fg(islot,K),mw_fng(islot,K))
! VVT CHANGED IFIX -> INT (GENERIC FUNCTION)
      NSTEP = MAX(INT(RGVM*DT/mw_dzq(islot,K)+1.),NSTEP)

! MULTIPLY VARIABLES BY RHO
      mw_dumr(islot,k) = mw_dumr(islot,k)*mw_rho(islot,K)
      mw_dumi(islot,k) = mw_dumi(islot,k)*mw_rho(islot,K)
      mw_dumfni(islot,k) = mw_dumfni(islot,K)*mw_rho(islot,K)
      mw_dumqs(islot,k) = mw_dumqs(islot,K)*mw_rho(islot,K)
      mw_dumfns(islot,k) = mw_dumfns(islot,K)*mw_rho(islot,K)
      mw_dumfnr(islot,k) = mw_dumfnr(islot,K)*mw_rho(islot,K)
      mw_dumc(islot,k) = mw_dumc(islot,K)*mw_rho(islot,K)
      mw_dumfnc(islot,k) = mw_dumfnc(islot,K)*mw_rho(islot,K)
      mw_dumg(islot,k) = mw_dumg(islot,K)*mw_rho(islot,K)
      mw_dumfng(islot,k) = mw_dumfng(islot,K)*mw_rho(islot,K)

      END DO

      DO N = 1,NSTEP

      DO K = KTS,KTE
      mw_faloutr(islot,K) = mw_fr(islot,K)*mw_dumr(islot,K)
      mw_falouti(islot,K) = mw_fi(islot,K)*mw_dumi(islot,K)
      mw_faloutni(islot,K) = mw_fni(islot,K)*mw_dumfni(islot,K)
      mw_falouts(islot,K) = mw_fs(islot,K)*mw_dumqs(islot,K)
      mw_faloutns(islot,K) = mw_fns(islot,K)*mw_dumfns(islot,K)
      mw_faloutnr(islot,K) = mw_fnr(islot,K)*mw_dumfnr(islot,K)
      mw_faloutc(islot,K) = mw_fc(islot,K)*mw_dumc(islot,K)
      mw_faloutnc(islot,K) = mw_fnc(islot,K)*mw_dumfnc(islot,K)
      mw_faloutg(islot,K) = mw_fg(islot,K)*mw_dumg(islot,K)
      mw_faloutng(islot,K) = mw_fng(islot,K)*mw_dumfng(islot,K)
      END DO

! TOP OF MODEL

      K = KTE
      FALTNDR = mw_faloutr(islot,K)/mw_dzq(islot,k)
      FALTNDI = mw_falouti(islot,K)/mw_dzq(islot,k)
      FALTNDNI = mw_faloutni(islot,K)/mw_dzq(islot,k)
      FALTNDS = mw_falouts(islot,K)/mw_dzq(islot,k)
      FALTNDNS = mw_faloutns(islot,K)/mw_dzq(islot,k)
      FALTNDNR = mw_faloutnr(islot,K)/mw_dzq(islot,k)
      FALTNDC = mw_faloutc(islot,K)/mw_dzq(islot,k)
      FALTNDNC = mw_faloutnc(islot,K)/mw_dzq(islot,k)
      FALTNDG = mw_faloutg(islot,K)/mw_dzq(islot,k)
      FALTNDNG = mw_faloutng(islot,K)/mw_dzq(islot,k)
! ADD FALLOUT TERMS TO EULERIAN TENDENCIES

      mw_qrsten(islot,K) = mw_qrsten(islot,K)-FALTNDR/NSTEP/mw_rho(islot,k)
      mw_qisten(islot,K) = mw_qisten(islot,K)-FALTNDI/NSTEP/mw_rho(islot,k)
      mw_ni3dten(islot,K) = mw_ni3dten(islot,K)-FALTNDNI/NSTEP/mw_rho(islot,k)
      mw_qnisten(islot,K) = mw_qnisten(islot,K)-FALTNDS/NSTEP/mw_rho(islot,k)
      mw_ns3dten(islot,K) = mw_ns3dten(islot,K)-FALTNDNS/NSTEP/mw_rho(islot,k)
      mw_nr3dten(islot,K) = mw_nr3dten(islot,K)-FALTNDNR/NSTEP/mw_rho(islot,k)
      mw_qcsten(islot,K) = mw_qcsten(islot,K)-FALTNDC/NSTEP/mw_rho(islot,k)
      mw_nc3dten(islot,K) = mw_nc3dten(islot,K)-FALTNDNC/NSTEP/mw_rho(islot,k)
      mw_qgsten(islot,K) = mw_qgsten(islot,K)-FALTNDG/NSTEP/mw_rho(islot,k)
      mw_ng3dten(islot,K) = mw_ng3dten(islot,K)-FALTNDNG/NSTEP/mw_rho(islot,k)

      mw_dumr(islot,K) = mw_dumr(islot,K)-FALTNDR*DT/NSTEP
      mw_dumi(islot,K) = mw_dumi(islot,K)-FALTNDI*DT/NSTEP
      mw_dumfni(islot,K) = mw_dumfni(islot,K)-FALTNDNI*DT/NSTEP
      mw_dumqs(islot,K) = mw_dumqs(islot,K)-FALTNDS*DT/NSTEP
      mw_dumfns(islot,K) = mw_dumfns(islot,K)-FALTNDNS*DT/NSTEP
      mw_dumfnr(islot,K) = mw_dumfnr(islot,K)-FALTNDNR*DT/NSTEP
      mw_dumc(islot,K) = mw_dumc(islot,K)-FALTNDC*DT/NSTEP
      mw_dumfnc(islot,K) = mw_dumfnc(islot,K)-FALTNDNC*DT/NSTEP
      mw_dumg(islot,K) = mw_dumg(islot,K)-FALTNDG*DT/NSTEP
      mw_dumfng(islot,K) = mw_dumfng(islot,K)-FALTNDNG*DT/NSTEP

      DO K = KTE-1,KTS,-1
      FALTNDR = (mw_faloutr(islot,K+1)-mw_faloutr(islot,K))/mw_dzq(islot,K)
      FALTNDI = (mw_falouti(islot,K+1)-mw_falouti(islot,K))/mw_dzq(islot,K)
      FALTNDNI = (mw_faloutni(islot,K+1)-mw_faloutni(islot,K))/mw_dzq(islot,K)
      FALTNDS = (mw_falouts(islot,K+1)-mw_falouts(islot,K))/mw_dzq(islot,K)
      FALTNDNS = (mw_faloutns(islot,K+1)-mw_faloutns(islot,K))/mw_dzq(islot,K)
      FALTNDNR = (mw_faloutnr(islot,K+1)-mw_faloutnr(islot,K))/mw_dzq(islot,K)
      FALTNDC = (mw_faloutc(islot,K+1)-mw_faloutc(islot,K))/mw_dzq(islot,K)
      FALTNDNC = (mw_faloutnc(islot,K+1)-mw_faloutnc(islot,K))/mw_dzq(islot,K)
      FALTNDG = (mw_faloutg(islot,K+1)-mw_faloutg(islot,K))/mw_dzq(islot,K)
      FALTNDNG = (mw_faloutng(islot,K+1)-mw_faloutng(islot,K))/mw_dzq(islot,K)

! ADD FALLOUT TERMS TO EULERIAN TENDENCIES

      mw_qrsten(islot,K) = mw_qrsten(islot,K)+FALTNDR/NSTEP/mw_rho(islot,k)
      mw_qisten(islot,K) = mw_qisten(islot,K)+FALTNDI/NSTEP/mw_rho(islot,k)
      mw_ni3dten(islot,K) = mw_ni3dten(islot,K)+FALTNDNI/NSTEP/mw_rho(islot,k)
      mw_qnisten(islot,K) = mw_qnisten(islot,K)+FALTNDS/NSTEP/mw_rho(islot,k)
      mw_ns3dten(islot,K) = mw_ns3dten(islot,K)+FALTNDNS/NSTEP/mw_rho(islot,k)
      mw_nr3dten(islot,K) = mw_nr3dten(islot,K)+FALTNDNR/NSTEP/mw_rho(islot,k)
      mw_qcsten(islot,K) = mw_qcsten(islot,K)+FALTNDC/NSTEP/mw_rho(islot,k)
      mw_nc3dten(islot,K) = mw_nc3dten(islot,K)+FALTNDNC/NSTEP/mw_rho(islot,k)
      mw_qgsten(islot,K) = mw_qgsten(islot,K)+FALTNDG/NSTEP/mw_rho(islot,k)
      mw_ng3dten(islot,K) = mw_ng3dten(islot,K)+FALTNDNG/NSTEP/mw_rho(islot,k)

      mw_dumr(islot,K) = mw_dumr(islot,K)+FALTNDR*DT/NSTEP
      mw_dumi(islot,K) = mw_dumi(islot,K)+FALTNDI*DT/NSTEP
      mw_dumfni(islot,K) = mw_dumfni(islot,K)+FALTNDNI*DT/NSTEP
      mw_dumqs(islot,K) = mw_dumqs(islot,K)+FALTNDS*DT/NSTEP
      mw_dumfns(islot,K) = mw_dumfns(islot,K)+FALTNDNS*DT/NSTEP
      mw_dumfnr(islot,K) = mw_dumfnr(islot,K)+FALTNDNR*DT/NSTEP
      mw_dumc(islot,K) = mw_dumc(islot,K)+FALTNDC*DT/NSTEP
      mw_dumfnc(islot,K) = mw_dumfnc(islot,K)+FALTNDNC*DT/NSTEP
      mw_dumg(islot,K) = mw_dumg(islot,K)+FALTNDG*DT/NSTEP
      mw_dumfng(islot,K) = mw_dumfng(islot,K)+FALTNDNG*DT/NSTEP

! FOR WRF-CHEM, NEED PRECIP RATES (UNITS OF KG/M^2/S)
	  mw_csed(islot,K)=mw_csed(islot,K)+mw_faloutc(islot,K)/NSTEP
	  mw_ised(islot,K)=mw_ised(islot,K)+mw_falouti(islot,K)/NSTEP
	  mw_ssed(islot,K)=mw_ssed(islot,K)+mw_falouts(islot,K)/NSTEP
	  mw_gsed(islot,K)=mw_gsed(islot,K)+mw_faloutg(islot,K)/NSTEP
	  mw_rsed(islot,K)=mw_rsed(islot,K)+mw_faloutr(islot,K)/NSTEP
      END DO

! GET PRECIPITATION AND SNOWFALL ACCUMULATION DURING THE TIME STEP
! FACTOR OF 1000 CONVERTS FROM M TO MM, BUT DIVISION BY DENSITY
! OF LIQUID WATER CANCELS THIS FACTOR OF 1000

        PRECRT = PRECRT+(mw_faloutr(islot,KTS)+mw_faloutc(islot,KTS)+mw_falouts(islot,KTS)+mw_falouti(islot,KTS)+ &
           mw_faloutg(islot,KTS))  &
                     *DT/NSTEP
        SNOWRT = SNOWRT+(mw_falouts(islot,KTS)+mw_falouti(islot,KTS)+mw_faloutg(islot,KTS))*DT/NSTEP
! hm added 7/13/13
        SNOWPRT = SNOWPRT+(mw_falouti(islot,KTS)+mw_falouts(islot,KTS))*DT/NSTEP
        GRPLPRT = GRPLPRT+(mw_faloutg(islot,KTS))*DT/NSTEP

      END DO

        DO K=KTS,KTE

! ADD ON SEDIMENTATION TENDENCIES FOR MIXING RATIO TO REST OF TENDENCIES

        mw_qr3dten(islot,K)=mw_qr3dten(islot,K)+mw_qrsten(islot,K)
        mw_qi3dten(islot,K)=mw_qi3dten(islot,K)+mw_qisten(islot,K)
        mw_qc3dten(islot,K)=mw_qc3dten(islot,K)+mw_qcsten(islot,K)
        mw_qg3dten(islot,K)=mw_qg3dten(islot,K)+mw_qgsten(islot,K)
        mw_qni3dten(islot,K)=mw_qni3dten(islot,K)+mw_qnisten(islot,K)

! PUT ALL CLOUD ICE IN SNOW CATEGORY IF MEAN DIAMETER EXCEEDS 2 * dcs

!hm 4/7/09 bug fix
!        IF (QI3D(K).GE.QSMALL.AND.T3D(K).LT.273.15) THEN
        IF (mw_qi3d(islot,K).GE.QSMALL.AND.mw_t3d(islot,K).LT.273.15.AND.mw_lami(islot,K).GE.1.E-10) THEN
        IF (1./mw_lami(islot,K).GE.2.*DCS) THEN
           mw_qni3dten(islot,K) = mw_qni3dten(islot,K)+mw_qi3d(islot,K)/DT+ mw_qi3dten(islot,K)
           mw_ns3dten(islot,K) = mw_ns3dten(islot,K)+mw_ni3d(islot,K)/DT+   mw_ni3dten(islot,K)
           mw_qi3dten(islot,K) = -mw_qi3d(islot,K)/DT
           mw_ni3dten(islot,K) = -mw_ni3d(islot,K)/DT
        END IF
        END IF

! hm add tendencies here, then call sizeparameter
! to ensure consisitency between mixing ratio and number concentration

          mw_qc3d(islot,k)        = mw_qc3d(islot,k)+mw_qc3dten(islot,k)*DT
          mw_qi3d(islot,k)        = mw_qi3d(islot,k)+mw_qi3dten(islot,k)*DT
          mw_qni3d(islot,k)        = mw_qni3d(islot,k)+mw_qni3dten(islot,k)*DT
          mw_qr3d(islot,k)        = mw_qr3d(islot,k)+mw_qr3dten(islot,k)*DT
          mw_nc3d(islot,k)        = mw_nc3d(islot,k)+mw_nc3dten(islot,k)*DT
          mw_ni3d(islot,k)        = mw_ni3d(islot,k)+mw_ni3dten(islot,k)*DT
          mw_ns3d(islot,k)        = mw_ns3d(islot,k)+mw_ns3dten(islot,k)*DT
          mw_nr3d(islot,k)        = mw_nr3d(islot,k)+mw_nr3dten(islot,k)*DT

          IF (IGRAUP.EQ.0) THEN
          mw_qg3d(islot,k)        = mw_qg3d(islot,k)+mw_qg3dten(islot,k)*DT
          mw_ng3d(islot,k)        = mw_ng3d(islot,k)+mw_ng3dten(islot,k)*DT
          END IF

! ADD TEMPERATURE AND WATER VAPOR TENDENCIES FROM MICROPHYSICS
          mw_t3d(islot,K)         = mw_t3d(islot,K)+mw_t3dten(islot,k)*DT
          mw_qv3d(islot,K)        = mw_qv3d(islot,K)+mw_qv3dten(islot,k)*DT

! SATURATION VAPOR PRESSURE AND MIXING RATIO

! hm, add fix for low pressure, 5/12/10
            mw_evs(islot,K) = min(0.99*mw_pres(islot,k),POLYSVP(mw_t3d(islot,K),0))   ! PA
            mw_eis(islot,K) = min(0.99*mw_pres(islot,k),POLYSVP(mw_t3d(islot,K),1))   ! PA

! MAKE SURE ICE SATURATION DOESN'T EXCEED WATER SAT. NEAR FREEZING

            IF (mw_eis(islot,K).GT.mw_evs(islot,K)) mw_eis(islot,K) = mw_evs(islot,K)

            mw_qvs(islot,K) = EP_2*mw_evs(islot,K)/(mw_pres(islot,K)-mw_evs(islot,K))
            mw_qvi(islot,K) = EP_2*mw_eis(islot,K)/(mw_pres(islot,K)-mw_eis(islot,K))

            mw_qvqvs(islot,K) = mw_qv3d(islot,K)/mw_qvs(islot,K)
            mw_qvqvsi(islot,K) = mw_qv3d(islot,K)/mw_qvi(islot,K)

! AT SUBSATURATION, REMOVE SMALL AMOUNTS OF CLOUD/PRECIP WATER
! hm 7/9/09 change limit to 1.e-8

             IF (mw_qvqvs(islot,K).LT.0.9) THEN
               IF (mw_qr3d(islot,K).LT.1.E-8) THEN
                  mw_qv3d(islot,K)=mw_qv3d(islot,K)+mw_qr3d(islot,K)
                  mw_t3d(islot,K)=mw_t3d(islot,K)-mw_qr3d(islot,K)*mw_xxlv(islot,K)/mw_cpm(islot,K)
                  mw_qr3d(islot,K)=0.
               END IF
               IF (mw_qc3d(islot,K).LT.1.E-8) THEN
                  mw_qv3d(islot,K)=mw_qv3d(islot,K)+mw_qc3d(islot,K)
                  mw_t3d(islot,K)=mw_t3d(islot,K)-mw_qc3d(islot,K)*mw_xxlv(islot,K)/mw_cpm(islot,K)
                  mw_qc3d(islot,K)=0.
               END IF
             END IF

             IF (mw_qvqvsi(islot,K).LT.0.9) THEN
               IF (mw_qi3d(islot,K).LT.1.E-8) THEN
                  mw_qv3d(islot,K)=mw_qv3d(islot,K)+mw_qi3d(islot,K)
                  mw_t3d(islot,K)=mw_t3d(islot,K)-mw_qi3d(islot,K)*mw_xxls(islot,K)/mw_cpm(islot,K)
                  mw_qi3d(islot,K)=0.
               END IF
               IF (mw_qni3d(islot,K).LT.1.E-8) THEN
                  mw_qv3d(islot,K)=mw_qv3d(islot,K)+mw_qni3d(islot,K)
                  mw_t3d(islot,K)=mw_t3d(islot,K)-mw_qni3d(islot,K)*mw_xxls(islot,K)/mw_cpm(islot,K)
                  mw_qni3d(islot,K)=0.
               END IF
               IF (mw_qg3d(islot,K).LT.1.E-8) THEN
                  mw_qv3d(islot,K)=mw_qv3d(islot,K)+mw_qg3d(islot,K)
                  mw_t3d(islot,K)=mw_t3d(islot,K)-mw_qg3d(islot,K)*mw_xxls(islot,K)/mw_cpm(islot,K)
                  mw_qg3d(islot,K)=0.
               END IF
             END IF

!..................................................................
! IF MIXING RATIO < QSMALL SET MIXING RATIO AND NUMBER CONC TO ZERO

       IF (mw_qc3d(islot,K).LT.QSMALL) THEN
         mw_qc3d(islot,K) = 0.
         mw_nc3d(islot,K) = 0.
         mw_effc(islot,K) = 0.
       END IF
       IF (mw_qr3d(islot,K).LT.QSMALL) THEN
         mw_qr3d(islot,K) = 0.
         mw_nr3d(islot,K) = 0.
         mw_effr(islot,K) = 0.
       END IF
       IF (mw_qi3d(islot,K).LT.QSMALL) THEN
         mw_qi3d(islot,K) = 0.
         mw_ni3d(islot,K) = 0.
         mw_effi(islot,K) = 0.
       END IF
       IF (mw_qni3d(islot,K).LT.QSMALL) THEN
         mw_qni3d(islot,K) = 0.
         mw_ns3d(islot,K) = 0.
         mw_effs(islot,K) = 0.
       END IF
       IF (mw_qg3d(islot,K).LT.QSMALL) THEN
         mw_qg3d(islot,K) = 0.
         mw_ng3d(islot,K) = 0.
         mw_effg(islot,K) = 0.
       END IF

!..................................
! IF THERE IS NO CLOUD/PRECIP WATER, THEN SKIP CALCULATIONS

            IF (mw_qc3d(islot,K).LT.QSMALL.AND.mw_qi3d(islot,K).LT.QSMALL.AND.mw_qni3d(islot,K).LT.QSMALL &
                 .AND.mw_qr3d(islot,K).LT.QSMALL.AND.mw_qg3d(islot,K).LT.QSMALL) GOTO 500

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
! CALCULATE INSTANTANEOUS PROCESSES

! ADD MELTING OF CLOUD ICE TO FORM RAIN

        IF (mw_qi3d(islot,K).GE.QSMALL.AND.mw_t3d(islot,K).GE.273.15) THEN
           mw_qr3d(islot,K) = mw_qr3d(islot,K)+mw_qi3d(islot,K)
           mw_t3d(islot,K) = mw_t3d(islot,K)-mw_qi3d(islot,K)*mw_xlf(islot,K)/mw_cpm(islot,K)
#if (WRF_CHEM == 1)
           mw_tqimelt(islot,K)=mw_qi3d(islot,K)/DT
#endif
           mw_qi3d(islot,K) = 0.
           mw_nr3d(islot,K) = mw_nr3d(islot,K)+mw_ni3d(islot,K)
           mw_ni3d(islot,K) = 0.
        END IF

! ****SENSITIVITY - NO ICE
        IF (ILIQ.EQ.1) GOTO 778

! HOMOGENEOUS FREEZING OF CLOUD WATER

        IF (mw_t3d(islot,K).LE.233.15.AND.mw_qc3d(islot,K).GE.QSMALL) THEN
           mw_qi3d(islot,K)=mw_qi3d(islot,K)+mw_qc3d(islot,K)
           mw_t3d(islot,K)=mw_t3d(islot,K)+mw_qc3d(islot,K)*mw_xlf(islot,K)/mw_cpm(islot,K)
           mw_qc3d(islot,K)=0.
           mw_ni3d(islot,K)=mw_ni3d(islot,K)+mw_nc3d(islot,K)
           mw_nc3d(islot,K)=0.
        END IF

! HOMOGENEOUS FREEZING OF RAIN

        IF (IGRAUP.EQ.0) THEN

        IF (mw_t3d(islot,K).LE.233.15.AND.mw_qr3d(islot,K).GE.QSMALL) THEN
           mw_qg3d(islot,K) = mw_qg3d(islot,K)+mw_qr3d(islot,K)
           mw_t3d(islot,K) = mw_t3d(islot,K)+mw_qr3d(islot,K)*mw_xlf(islot,K)/mw_cpm(islot,K)
           mw_qr3d(islot,K) = 0.
           mw_ng3d(islot,K) = mw_ng3d(islot,K)+ mw_nr3d(islot,K)
           mw_nr3d(islot,K) = 0.
        END IF

        ELSE IF (IGRAUP.EQ.1) THEN

        IF (mw_t3d(islot,K).LE.233.15.AND.mw_qr3d(islot,K).GE.QSMALL) THEN
           mw_qni3d(islot,K) = mw_qni3d(islot,K)+mw_qr3d(islot,K)
           mw_t3d(islot,K) = mw_t3d(islot,K)+mw_qr3d(islot,K)*mw_xlf(islot,K)/mw_cpm(islot,K)
           mw_qr3d(islot,K) = 0.
           mw_ns3d(islot,K) = mw_ns3d(islot,K)+mw_nr3d(islot,K)
           mw_nr3d(islot,K) = 0.
        END IF

        END IF

 778    CONTINUE

! MAKE SURE NUMBER CONCENTRATIONS AREN'T NEGATIVE

      mw_ni3d(islot,K) = MAX(0.,mw_ni3d(islot,K))
      mw_ns3d(islot,K) = MAX(0.,mw_ns3d(islot,K))
      mw_nc3d(islot,K) = MAX(0.,mw_nc3d(islot,K))
      mw_nr3d(islot,K) = MAX(0.,mw_nr3d(islot,K))
      mw_ng3d(islot,K) = MAX(0.,mw_ng3d(islot,K))

!......................................................................
! CLOUD ICE

      IF (mw_qi3d(islot,K).GE.QSMALL) THEN
         mw_lami(islot,K) = (CONS12*                 &
              mw_ni3d(islot,K)/mw_qi3d(islot,K))**(1./DI)

! CHECK FOR SLOPE

! ADJUST VARS

      IF (mw_lami(islot,K).LT.LAMMINI) THEN

      mw_lami(islot,K) = LAMMINI

      mw_n0i(islot,K) = mw_lami(islot,K)**4*mw_qi3d(islot,K)/CONS12

      mw_ni3d(islot,K) = mw_n0i(islot,K)/mw_lami(islot,K)
      ELSE IF (mw_lami(islot,K).GT.LAMMAXI) THEN
      mw_lami(islot,K) = LAMMAXI
      mw_n0i(islot,K) = mw_lami(islot,K)**4*mw_qi3d(islot,K)/CONS12

      mw_ni3d(islot,K) = mw_n0i(islot,K)/mw_lami(islot,K)
      END IF
      END IF

!......................................................................
! RAIN

      IF (mw_qr3d(islot,K).GE.QSMALL) THEN
      mw_lamr(islot,K) = (PI*RHOW*mw_nr3d(islot,K)/mw_qr3d(islot,K))**(1./3.)

! CHECK FOR SLOPE

! ADJUST VARS

      IF (mw_lamr(islot,K).LT.LAMMINR) THEN

      mw_lamr(islot,K) = LAMMINR

      mw_n0rr(islot,K) = mw_lamr(islot,K)**4*mw_qr3d(islot,K)/(PI*RHOW)

      mw_nr3d(islot,K) = mw_n0rr(islot,K)/mw_lamr(islot,K)
      ELSE IF (mw_lamr(islot,K).GT.LAMMAXR) THEN
      mw_lamr(islot,K) = LAMMAXR
      mw_n0rr(islot,K) = mw_lamr(islot,K)**4*mw_qr3d(islot,K)/(PI*RHOW)

      mw_nr3d(islot,K) = mw_n0rr(islot,K)/mw_lamr(islot,K)
      END IF

      END IF

!......................................................................
! CLOUD DROPLETS

! MARTIN ET AL. (1994) FORMULA FOR PGAM

      IF (mw_qc3d(islot,K).GE.QSMALL) THEN

         DUM = mw_pres(islot,K)/(287.15*mw_t3d(islot,K))
         mw_pgam(islot,K)=0.0005714*(mw_nc3d(islot,K)/1.E6*DUM)+0.2714
         mw_pgam(islot,K)=1./(mw_pgam(islot,K)**2)-1.
         mw_pgam(islot,K)=MAX(mw_pgam(islot,K),2.)
         mw_pgam(islot,K)=MIN(mw_pgam(islot,K),10.)

! CALCULATE LAMC

      mw_lamc(islot,K) = (CONS26*mw_nc3d(islot,K)*GAMMA(mw_pgam(islot,K)+4.)/   &
                 (mw_qc3d(islot,K)*GAMMA(mw_pgam(islot,K)+1.)))**(1./3.)

! LAMMIN, 60 MICRON DIAMETER
! LAMMAX, 1 MICRON

      LAMMIN = (mw_pgam(islot,K)+1.)/60.E-6
      LAMMAX = (mw_pgam(islot,K)+1.)/1.E-6

      IF (mw_lamc(islot,K).LT.LAMMIN) THEN
      mw_lamc(islot,K) = LAMMIN
      mw_nc3d(islot,K) = EXP(3.*LOG(mw_lamc(islot,K))+LOG(mw_qc3d(islot,K))+              &
                LOG(GAMMA(mw_pgam(islot,K)+1.))-LOG(GAMMA(mw_pgam(islot,K)+4.)))/CONS26

      ELSE IF (mw_lamc(islot,K).GT.LAMMAX) THEN
      mw_lamc(islot,K) = LAMMAX
      mw_nc3d(islot,K) = EXP(3.*LOG(mw_lamc(islot,K))+LOG(mw_qc3d(islot,K))+              &
                LOG(GAMMA(mw_pgam(islot,K)+1.))-LOG(GAMMA(mw_pgam(islot,K)+4.)))/CONS26

      END IF

      END IF

!......................................................................
! SNOW

      IF (mw_qni3d(islot,K).GE.QSMALL) THEN
      mw_lams(islot,K) = (CONS1*mw_ns3d(islot,K)/mw_qni3d(islot,K))**(1./DS)

! CHECK FOR SLOPE

! ADJUST VARS

      IF (mw_lams(islot,K).LT.LAMMINS) THEN
      mw_lams(islot,K) = LAMMINS
      mw_n0s(islot,K) = mw_lams(islot,K)**4*mw_qni3d(islot,K)/CONS1

      mw_ns3d(islot,K) = mw_n0s(islot,K)/mw_lams(islot,K)

      ELSE IF (mw_lams(islot,K).GT.LAMMAXS) THEN

      mw_lams(islot,K) = LAMMAXS
      mw_n0s(islot,K) = mw_lams(islot,K)**4*mw_qni3d(islot,K)/CONS1
      mw_ns3d(islot,K) = mw_n0s(islot,K)/mw_lams(islot,K)
      END IF

      END IF

!......................................................................
! GRAUPEL

      IF (mw_qg3d(islot,K).GE.QSMALL) THEN
      mw_lamg(islot,K) = (CONS2*mw_ng3d(islot,K)/mw_qg3d(islot,K))**(1./DG)

! CHECK FOR SLOPE

! ADJUST VARS

      IF (mw_lamg(islot,K).LT.LAMMING) THEN
      mw_lamg(islot,K) = LAMMING
      mw_n0g(islot,K) = mw_lamg(islot,K)**4*mw_qg3d(islot,K)/CONS2

      mw_ng3d(islot,K) = mw_n0g(islot,K)/mw_lamg(islot,K)

      ELSE IF (mw_lamg(islot,K).GT.LAMMAXG) THEN

      mw_lamg(islot,K) = LAMMAXG
      mw_n0g(islot,K) = mw_lamg(islot,K)**4*mw_qg3d(islot,K)/CONS2

      mw_ng3d(islot,K) = mw_n0g(islot,K)/mw_lamg(islot,K)
      END IF

      END IF

 500  CONTINUE

! CALCULATE EFFECTIVE RADIUS

      IF (mw_qi3d(islot,K).GE.QSMALL) THEN
         mw_effi(islot,K) = 3./mw_lami(islot,K)/2.*1.E6
      ELSE
         mw_effi(islot,K) = 25.
      END IF

      IF (mw_qni3d(islot,K).GE.QSMALL) THEN
         mw_effs(islot,K) = 3./mw_lams(islot,K)/2.*1.E6
      ELSE
         mw_effs(islot,K) = 25.
      END IF

      IF (mw_qr3d(islot,K).GE.QSMALL) THEN
         mw_effr(islot,K) = 3./mw_lamr(islot,K)/2.*1.E6
      ELSE
         mw_effr(islot,K) = 25.
      END IF

      IF (mw_qc3d(islot,K).GE.QSMALL) THEN
      mw_effc(islot,K) = GAMMA(mw_pgam(islot,K)+4.)/                        &
             GAMMA(mw_pgam(islot,K)+3.)/mw_lamc(islot,K)/2.*1.E6
      ELSE
      mw_effc(islot,K) = 25.
      END IF

      IF (mw_qg3d(islot,K).GE.QSMALL) THEN
         mw_effg(islot,K) = 3./mw_lamg(islot,K)/2.*1.E6
      ELSE
         mw_effg(islot,K) = 25.
      END IF

! HM ADD 1/10/06, ADD UPPER BOUND ON ICE NUMBER, THIS IS NEEDED
! TO PREVENT VERY LARGE ICE NUMBER DUE TO HOMOGENEOUS FREEZING
! OF DROPLETS, ESPECIALLY WHEN INUM = 1, SET MAX AT 10 CM-3
!          NI3D(K) = MIN(NI3D(K),10.E6/RHO(K))
! HM, 12/28/12, LOWER MAXIMUM ICE CONCENTRATION TO ADDRESS PROBLEM
! OF EXCESSIVE AND PERSISTENT ANVIL
! NOTE: THIS MAY CHANGE/REDUCE SENSITIVITY TO AEROSOL/CCN CONCENTRATION
          mw_ni3d(islot,K) = MIN(mw_ni3d(islot,K),0.3E6/mw_rho(islot,K))

! ADD BOUND ON DROPLET NUMBER - CANNOT EXCEED AEROSOL CONCENTRATION
          IF (iinum.EQ.0.AND.IACT.EQ.2) THEN
          mw_nc3d(islot,K) = MIN(mw_nc3d(islot,K),(NANEW1+NANEW2)/mw_rho(islot,K))
          END IF
! SWITCH FOR CONSTANT DROPLET NUMBER
          IF (iinum.EQ.1) THEN 
! CHANGE NDCNST FROM CM-3 TO KG-1
             mw_nc3d(islot,K) = NDCNST*1.E6/mw_rho(islot,K)
          END IF

      END DO !!! K LOOP

 400         CONTINUE

! ALL DONE !!!!!!!!!!!
      RETURN
      END SUBROUTINE MORR_TWO_MOMENT_MICRO

      SUBROUTINE MORR_TWO_MOMENT_MICRO_DEV(PRECRT,SNOWRT,            &
       SNOWPRT,GRPLPRT,                & ! hm added 7/13/13
       DT,                                                   &
                                            IMS,IME, JMS,JME, KMS,KME,           &
                                            ITS,ITE, JTS,JTE, KTS,KTE,           &
                        iinum, islot, iphase, isp, klev & ! wrf-chem
#if (WRF_CHEM == 1)
        ,has_wetscav &
#endif
                        )
!$acc routine seq
! PHASE 58 TUNE DEAD2: DEVICE-ONLY COPY OF MORR_TWO_MOMENT_MICRO (GENERATED BY tools/morr_tune.py)
! WITHOUT THE UNCOUPLED DIAGNOSTICS EFF*, C2PREC, CSED/ISED/SSED/GSED/RSED. THE HOST PATH KEEPS
! THE ORIGINAL ROUTINE (ITS HOST CODE IS UNCHANGED); ONLY THE DEVICE KERNEL CALLS THIS ONE.

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
! THIS PROGRAM IS THE MAIN TWO-MOMENT MICROPHYSICS SUBROUTINE DESCRIBED BY
! MORRISON ET AL. 2005 JAS AND MORRISON ET AL. 2009 MWR

! THIS SCHEME IS A BULK DOUBLE-MOMENT SCHEME THAT PREDICTS MIXING
! RATIOS AND NUMBER CONCENTRATIONS OF FIVE HYDROMETEOR SPECIES:
! CLOUD DROPLETS, CLOUD (SMALL) ICE, RAIN, SNOW, AND GRAUPEL/HAIL.

! CODE STRUCTURE: MAIN SUBROUTINE IS 'MORR_TWO_MOMENT'. ALSO INCLUDED IN THIS FILE IS
! 'FUNCTION POLYSVP', 'FUNCTION DERF1', AND
! 'FUNCTION GAMMA'.

! NOTE: THIS SUBROUTINE USES 1D ARRAY IN VERTICAL (COLUMN), EVEN THOUGH VARIABLES ARE CALLED '3D'......

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC

! DECLARATIONS

      IMPLICIT NONE

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
! THESE VARIABLES BELOW MUST BE LINKED WITH THE MAIN MODEL.
! DEFINE ARRAY SIZES

! INPUT NUMBER OF GRID CELLS

! INPUT/OUTPUT PARAMETERS                                 ! DESCRIPTION (UNITS)
      INTEGER, INTENT( IN)  :: IMS,IME, JMS,JME, KMS,KME,          &
                               ITS,ITE, JTS,JTE, KTS,KTE
      INTEGER, INTENT(IN) :: islot          ! POOL SLOT (ROW) OF THIS COLUMN

! below for wrf-chem
      integer, intent(in) :: iinum
! PHASE 58: THE COLUMN IS DONE IN FOUR CALLS FROM FOUR DEVICE KERNELS (SEE MP_MORR_TWO_MOMENT). iphase =
!   4  FIRST K LOOP FOR THE SINGLE LEVEL klev (ITS BODY ONLY USES LEVEL K OF THE WORK POOL)
!   5  SEDIMENTATION PREPARATION (FALL SPEEDS, NSTEP, FLUX TOPS) FROM THE RESULTS OF ALL LEVELS
!   2  FALLOUT SUBSTEPS OF SPECIES isp (1 RAIN, 2 CLOUD ICE, 3 SNOW, 4 CLOUD WATER, 5 GRAUPEL)
!   3  PRECIPITATION SUMS AND FINAL K LOOP
! THE VALUES 0 (WHOLE COLUMN IN ONE CALL) AND 1 (4 AND 5 IN ONE CALL) RUN THE SAME STATEMENTS AND ARE NOT USED.
! WHAT ONE CALL LEAVES FOR THE NEXT IS IN THE WORK POOL AND IN morr_l1, morr_kt, morr_ks, morr_ns, morr_pf.
      INTEGER, INTENT(IN) :: iphase, isp
      INTEGER, INTENT(IN) :: klev
      INTEGER KLO, KHI

! HM ADDED GRAUPEL VARIABLES

! HM, ADD 1/16/07, SEDIMENTATION TENDENCIES FOR MIXING RATIO


! hm add cumulus tendencies for precip

! OUTPUT VARIABLES

        REAL PRECRT                ! TOTAL PRECIP PER TIME STEP (mm)
        REAL SNOWRT                ! SNOW PER TIME STEP (mm)
! hm added 7/13/13
        REAL SNOWPRT      ! TOTAL CLOUD ICE PLUS SNOW PER TIME STEP (mm)
	REAL GRPLPRT	  ! TOTAL GRAUPEL PER TIME STEP (mm)


! MODEL INPUT PARAMETERS (FORMERLY IN COMMON BLOCKS)

        REAL DT         ! MODEL TIME STEP (SEC)

#if (WRF_CHEM == 1)
      LOGICAL, INTENT(IN) :: has_wetscav
#endif


!.....................................................................................................
! LOCAL VARIABLES: ALL PARAMETERS BELOW ARE LOCAL TO SCHEME AND DON'T NEED TO COMMUNICATE WITH THE
! REST OF THE MODEL.

! SIZE PARAMETER VARIABLES


! MICROPHYSICAL PROCESSES

! HM ADDED 12/13/06
! HM ADDED GRAUPEL PROCESSES

! TIME-VARYING ATMOSPHERIC PARAMETERS


! TIME-VARYING MICROPHYSICS PARAMETERS

     REAL    NACNT                    ! NUMBER OF CONTACT IN
     REAL    FMULT                    ! TEMP.-DEP. PARAMETER FOR RIME-SPLINTERING
     REAL    COFFI                    ! ICE AUTOCONVERSION PARAMETER

! FALL SPEED WORKING VARIABLES (DEFINED IN CODE)

      REAL UNI, UMI,UMR
      REAL RGVM
      REAL FALTNDR,FALTNDI,FALTNDNI,RHO2
      REAL UMS,UNS
      REAL FALTNDS,FALTNDNS,UNR,FALTNDG,FALTNDNG
      REAL UNC,UMC,UNG,UMG
      REAL FALTNDC,FALTNDNC
      REAL FALTNDNR

! FALL-SPEED PARAMETER 'A' WITH AIR DENSITY CORRECTION


! EXTERNAL FUNCTION CALL RETURN VARIABLES

!      REAL GAMMA,      ! EULER GAMMA FUNCTION
!      REAL POLYSVP,    ! SAT. PRESSURE FUNCTION
!      REAL DERF1        ! ERROR FUNCTION

! DUMMY VARIABLES

     REAL DUM,DUM1,DUM2,DUMT,DUMQV,DUMQSS,DUMQSI,DUMS

! PROGNOSTIC SUPERSATURATION

     REAL DQSDT    ! CHANGE OF SAT. MIX. RAT. WITH TEMPERATURE
     REAL DQSIDT   ! CHANGE IN ICE SAT. MIXING RAT. WITH T
     REAL EPSI     ! 1/PHASE REL. TIME (SEE M2005), ICE
     REAL EPSS     ! 1/PHASE REL. TIME (SEE M2005), SNOW
     REAL EPSR     ! 1/PHASE REL. TIME (SEE M2005), RAIN
     REAL EPSG     ! 1/PHASE REL. TIME (SEE M2005), GRAUPEL

! NEW DROPLET ACTIVATION VARIABLES
     REAL TAUC     ! PHASE REL. TIME (SEE M2005), DROPLETS
     REAL TAUR     ! PHASE REL. TIME (SEE M2005), RAIN
     REAL TAUI     ! PHASE REL. TIME (SEE M2005), CLOUD ICE
     REAL TAUS     ! PHASE REL. TIME (SEE M2005), SNOW
     REAL TAUG     ! PHASE REL. TIME (SEE M2005), GRAUPEL
     REAL DUMACT,DUM3

! COUNTING/INDEX VARIABLES

     INTEGER K,NSTEP,N ! ,I
! PHASE 58: KTOP1 = HIGHEST LEVEL THE FIRST K LOOP DID NOT SKIP (KTS-1: NONE). KSR,KSI,KSS,KSC,KSG = HIGHEST
! LEVEL WITH A NONZERO FALLOUT FLUX OF RAIN, CLOUD ICE, SNOW, CLOUD WATER, GRAUPEL (KTS-1: NONE)
     INTEGER KTOP1, KSR, KSI, KSS, KSC, KSG

! LTRUE IS ONLY USED TO SPEED UP THE CODE !!
! LTRUE, SWITCH = 0, NO HYDROMETEORS IN COLUMN, 
!               = 1, HYDROMETEORS IN COLUMN

      INTEGER LTRUE

! DROPLET ACTIVATION/FREEZING AEROSOL


     REAL    CT      ! DROPLET ACTIVATION PARAMETER
     REAL    TEMP1   ! DUMMY TEMPERATURE
     REAL    SAT1    ! DUMMY SATURATION
     REAL    SIGVL   ! SURFACE TENSION LIQ/VAPOR
     REAL    KEL     ! KELVIN PARAMETER
     REAL    KC2     ! TOTAL ICE NUCLEATION RATE

       REAL CRY,KRY   ! AEROSOL ACTIVATION PARAMETERS

! MORE WORKING/DUMMY VARIABLES

     REAL DUMQI,DUMNI,DC0,DS0,DG0
     REAL DUMQC,DUMQR,RATIO,SUM_DEP,FUDGEF

! EFFECTIVE VERTICAL VELOCITY  (M/S)
     REAL WEF

! WORKING PARAMETERS FOR ICE NUCLEATION

      REAL ANUC,BNUC

! WORKING PARAMETERS FOR AEROSOL ACTIVATION

        REAL AACT,GAMM,GG,PSI,ETA1,ETA2,SM1,SM2,SMAX,UU1,UU2,ALPHA

! DUMMY SIZE DISTRIBUTION PARAMETERS

        REAL DLAMS,DLAMR,DLAMI,DLAMC,DLAMG,LAMMAX,LAMMIN

        INTEGER IDROP

! FOR WRF-CHEM
#if (WRF_CHEM == 1)
#endif

! comment lines for wrf-chem since these are intent(in) in that case
!       REAL, DIMENSION(KTS:KTE) ::  NC3DTEN            ! CLOUD DROPLET NUMBER CONCENTRATION (1/KG/S)
!       REAL, DIMENSION(KTS:KTE) ::  NC3D               ! CLOUD DROPLET NUMBER CONCENTRATION (1/KG)

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC

! SET LTRUE INITIALLY TO 0

         IF (iphase.EQ.2) GOTO 620
         IF (iphase.EQ.3) GOTO 630
         LTRUE = 0
         KTOP1 = KTS-1

! ATMOSPHERIC PARAMETERS THAT VARY IN TIME AND HEIGHT
! PHASE 58: iphase 4 DOES THE SINGLE LEVEL klev, iphase 5 STARTS BEHIND THE LOOP
         KLO = KTS
         KHI = KTE
         IF (iphase.EQ.4) THEN
         KLO = klev
         KHI = klev
         END IF
         IF (iphase.EQ.5) GOTO 610
         DO K = KLO,KHI

! NC3DTEN LOCAL ARRAY INITIALIZED
               mw_nc3dten(islot,K) = 0.
! INITIALIZE VARIABLES FOR WRF-CHEM OUTPUT TO ZERO


#if (WRF_CHEM == 1)
         mw_rainprod(islot,K) = 0.
         mw_evapprod(islot,K) = 0.
         mw_tqimelt(islot,K)  = 0.
         mw_prc(islot,K)      = 0.
         mw_pra(islot,K)      = 0.
#endif

! LATENT HEAT OF VAPORATION

            mw_xxlv(islot,K) = 3.1484E6-2370.*mw_t3d(islot,K)

! LATENT HEAT OF SUBLIMATION

            mw_xxls(islot,K) = 3.15E6-2370.*mw_t3d(islot,K)+0.3337E6

            mw_cpm(islot,K) = CP*(1.+0.887*mw_qv3d(islot,K))

! SATURATION VAPOR PRESSURE AND MIXING RATIO

! hm, add fix for low pressure, 5/12/10

            mw_evs(islot,K) = min(0.99*mw_pres(islot,k),POLYSVP(mw_t3d(islot,K),0))   ! PA
            mw_eis(islot,K) = min(0.99*mw_pres(islot,k),POLYSVP(mw_t3d(islot,K),1))   ! PA

! MAKE SURE ICE SATURATION DOESN'T EXCEED WATER SAT. NEAR FREEZING

            IF (mw_eis(islot,K).GT.mw_evs(islot,K)) mw_eis(islot,K) = mw_evs(islot,K)

            mw_qvs(islot,K) = EP_2*mw_evs(islot,K)/(mw_pres(islot,K)-mw_evs(islot,K))
            mw_qvi(islot,K) = EP_2*mw_eis(islot,K)/(mw_pres(islot,K)-mw_eis(islot,K))

            mw_qvqvs(islot,K) = mw_qv3d(islot,K)/mw_qvs(islot,K)
            mw_qvqvsi(islot,K) = mw_qv3d(islot,K)/mw_qvi(islot,K)

! AIR DENSITY

            mw_rho(islot,K) = mw_pres(islot,K)/(R*mw_t3d(islot,K))

! ADD NUMBER CONCENTRATION DUE TO CUMULUS TENDENCY
! ASSUME N0 ASSOCIATED WITH CUMULUS PARAM RAIN IS 10^7 M^-4
! ASSUME N0 ASSOCIATED WITH CUMULUS PARAM SNOW IS 2 X 10^7 M^-4
! FOR DETRAINED CLOUD ICE, ASSUME MEAN VOLUME DIAM OF 80 MICRON

            IF (mw_qrcu1d(islot,K).GE.1.E-10) THEN
            DUM=1.8e5*(mw_qrcu1d(islot,K)*DT/(PI*RHOW*mw_rho(islot,K)**3))**0.25
            mw_nr3d(islot,K)=mw_nr3d(islot,K)+DUM
            END IF
            IF (mw_qscu1d(islot,K).GE.1.E-10) THEN
            DUM=3.e5*(mw_qscu1d(islot,K)*DT/(CONS1*mw_rho(islot,K)**3))**(1./(DS+1.))
            mw_ns3d(islot,K)=mw_ns3d(islot,K)+DUM
            END IF
            IF (mw_qicu1d(islot,K).GE.1.E-10) THEN
            DUM=mw_qicu1d(islot,K)*DT/(CI*(80.E-6)**DI)
            mw_ni3d(islot,K)=mw_ni3d(islot,K)+DUM
            END IF

! AT SUBSATURATION, REMOVE SMALL AMOUNTS OF CLOUD/PRECIP WATER
! hm modify 7/0/09 change limit to 1.e-8

             IF (mw_qvqvs(islot,K).LT.0.9) THEN
               IF (mw_qr3d(islot,K).LT.1.E-8) THEN
                  mw_qv3d(islot,K)=mw_qv3d(islot,K)+mw_qr3d(islot,K)
                  mw_t3d(islot,K)=mw_t3d(islot,K)-mw_qr3d(islot,K)*mw_xxlv(islot,K)/mw_cpm(islot,K)
                  mw_qr3d(islot,K)=0.
               END IF
               IF (mw_qc3d(islot,K).LT.1.E-8) THEN
                  mw_qv3d(islot,K)=mw_qv3d(islot,K)+mw_qc3d(islot,K)
                  mw_t3d(islot,K)=mw_t3d(islot,K)-mw_qc3d(islot,K)*mw_xxlv(islot,K)/mw_cpm(islot,K)
                  mw_qc3d(islot,K)=0.
               END IF
             END IF

             IF (mw_qvqvsi(islot,K).LT.0.9) THEN
               IF (mw_qi3d(islot,K).LT.1.E-8) THEN
                  mw_qv3d(islot,K)=mw_qv3d(islot,K)+mw_qi3d(islot,K)
                  mw_t3d(islot,K)=mw_t3d(islot,K)-mw_qi3d(islot,K)*mw_xxls(islot,K)/mw_cpm(islot,K)
                  mw_qi3d(islot,K)=0.
               END IF
               IF (mw_qni3d(islot,K).LT.1.E-8) THEN
                  mw_qv3d(islot,K)=mw_qv3d(islot,K)+mw_qni3d(islot,K)
                  mw_t3d(islot,K)=mw_t3d(islot,K)-mw_qni3d(islot,K)*mw_xxls(islot,K)/mw_cpm(islot,K)
                  mw_qni3d(islot,K)=0.
               END IF
               IF (mw_qg3d(islot,K).LT.1.E-8) THEN
                  mw_qv3d(islot,K)=mw_qv3d(islot,K)+mw_qg3d(islot,K)
                  mw_t3d(islot,K)=mw_t3d(islot,K)-mw_qg3d(islot,K)*mw_xxls(islot,K)/mw_cpm(islot,K)
                  mw_qg3d(islot,K)=0.
               END IF
             END IF

! HEAT OF FUSION

            mw_xlf(islot,K) = mw_xxls(islot,K)-mw_xxlv(islot,K)

!..................................................................
! IF MIXING RATIO < QSMALL SET MIXING RATIO AND NUMBER CONC TO ZERO

       IF (mw_qc3d(islot,K).LT.QSMALL) THEN
         mw_qc3d(islot,K) = 0.
         mw_nc3d(islot,K) = 0.
       END IF
       IF (mw_qr3d(islot,K).LT.QSMALL) THEN
         mw_qr3d(islot,K) = 0.
         mw_nr3d(islot,K) = 0.
       END IF
       IF (mw_qi3d(islot,K).LT.QSMALL) THEN
         mw_qi3d(islot,K) = 0.
         mw_ni3d(islot,K) = 0.
       END IF
       IF (mw_qni3d(islot,K).LT.QSMALL) THEN
         mw_qni3d(islot,K) = 0.
         mw_ns3d(islot,K) = 0.
       END IF
       IF (mw_qg3d(islot,K).LT.QSMALL) THEN
         mw_qg3d(islot,K) = 0.
         mw_ng3d(islot,K) = 0.
       END IF

! INITIALIZE SEDIMENTATION TENDENCIES FOR MIXING RATIO

      mw_qrsten(islot,K) = 0.
      mw_qisten(islot,K) = 0.
      mw_qnisten(islot,K) = 0.
      mw_qcsten(islot,K) = 0.
      mw_qgsten(islot,K) = 0.

!..................................................................
! MICROPHYSICS PARAMETERS VARYING IN TIME/HEIGHT


!hm 4/7/09 bug fix, initialize lami to prevent later division by zero
            mw_lami(islot,K)=0.

!..................................
! IF THERE IS NO CLOUD/PRECIP WATER, AND IF SUBSATURATED, THEN SKIP MICROPHYSICS
! FOR THIS LEVEL

            IF (mw_qc3d(islot,K).LT.QSMALL.AND.mw_qi3d(islot,K).LT.QSMALL.AND.mw_qni3d(islot,K).LT.QSMALL &
                 .AND.mw_qr3d(islot,K).LT.QSMALL.AND.mw_qg3d(islot,K).LT.QSMALL) THEN
                 IF (mw_t3d(islot,K).LT.273.15.AND.mw_qvqvsi(islot,K).LT.0.999) GOTO 200
                 IF (mw_t3d(islot,K).GE.273.15.AND.mw_qvqvs(islot,K).LT.0.999) GOTO 200
            END IF

! PHASE 58: THIS LEVEL IS NOT SKIPPED. ABOVE KTOP1 EVERY HYDROMETEOR, NUMBER AND TENDENCY IS ZERO
            KTOP1 = K

! PHASE 58: VISCOSITY AND FALL SPEED PARAMETERS ARE COMPUTED HERE, BELOW THE LEVEL-SKIP TEST: THEY ARE ONLY
! READ AT LEVELS THAT HOLD A HYDROMETEOR, WHICH ARE NEVER SKIPPED
! fix 053011
            mw_mu(islot,K) = 1.496E-6*mw_t3d(islot,K)**1.5/(mw_t3d(islot,K)+120.)

! FALL SPEED WITH DENSITY CORRECTION (HEYMSFIELD AND BENSSEMER 2006)

            DUM = (RHOSU/mw_rho(islot,K))**0.54

! fix 053011
!            AIN(K) = DUM*AI
! AA revision 4/1/11: Ikawa and Saito 1991 air-density correction 
            mw_ain(islot,K) = (RHOSU/mw_rho(islot,K))**0.35*AI
            mw_arn(islot,K) = DUM*AR
            mw_asn(islot,K) = DUM*AS
!            ACN(K) = DUM*AC
! AA revision 4/1/11: temperature-dependent Stokes fall speed
            mw_acn(islot,K) = G*RHOW/(18.*mw_mu(islot,K))
! HM ADD GRAUPEL 8/28/06
            mw_agn(islot,K) = DUM*AG

! THERMAL CONDUCTIVITY FOR AIR

! fix 053011
            mw_kap(islot,K) = 1.414E3*mw_mu(islot,K)

! DIFFUSIVITY OF WATER VAPOR

            mw_dv(islot,K) = 8.794E-5*mw_t3d(islot,K)**1.81/mw_pres(islot,K)

! SCHMIT NUMBER

! fix 053011
            mw_sc(islot,K) = mw_mu(islot,K)/(mw_rho(islot,K)*mw_dv(islot,K))

! PSYCHOMETIC CORRECTIONS

! RATE OF CHANGE SAT. MIX. RATIO WITH TEMPERATURE

            DUM = (RV*mw_t3d(islot,K)**2)

            DQSDT = mw_xxlv(islot,K)*mw_qvs(islot,K)/DUM
            DQSIDT =  mw_xxls(islot,K)*mw_qvi(islot,K)/DUM

            mw_abi(islot,K) = 1.+DQSIDT*mw_xxls(islot,K)/mw_cpm(islot,K)
            mw_ab(islot,K) = 1.+DQSDT*mw_xxlv(islot,K)/mw_cpm(islot,K)

! 
!.....................................................................
!.....................................................................
! CASE FOR TEMPERATURE ABOVE FREEZING

            IF (mw_t3d(islot,K).GE.273.15) THEN

!......................................................................
!HM ADD, ALLOW FOR CONSTANT DROPLET NUMBER
! INUM = 0, PREDICT DROPLET NUMBER
! INUM = 1, SET CONSTANT DROPLET NUMBER

         IF (iinum.EQ.1) THEN
! CONVERT NDCNST FROM CM-3 TO KG-1
            mw_nc3d(islot,K)=NDCNST*1.E6/mw_rho(islot,K)
         END IF

! GET SIZE DISTRIBUTION PARAMETERS

! MELT VERY SMALL SNOW AND GRAUPEL MIXING RATIOS, ADD TO RAIN
       IF (mw_qni3d(islot,K).LT.1.E-6) THEN
          mw_qr3d(islot,K)=mw_qr3d(islot,K)+mw_qni3d(islot,K)
          mw_nr3d(islot,K)=mw_nr3d(islot,K)+mw_ns3d(islot,K)
          mw_t3d(islot,K)=mw_t3d(islot,K)-mw_qni3d(islot,K)*mw_xlf(islot,K)/mw_cpm(islot,K)
          mw_qni3d(islot,K) = 0.
          mw_ns3d(islot,K) = 0.
       END IF
       IF (mw_qg3d(islot,K).LT.1.E-6) THEN
          mw_qr3d(islot,K)=mw_qr3d(islot,K)+mw_qg3d(islot,K)
          mw_nr3d(islot,K)=mw_nr3d(islot,K)+mw_ng3d(islot,K)
          mw_t3d(islot,K)=mw_t3d(islot,K)-mw_qg3d(islot,K)*mw_xlf(islot,K)/mw_cpm(islot,K)
          mw_qg3d(islot,K) = 0.
          mw_ng3d(islot,K) = 0.
       END IF

       IF (mw_qc3d(islot,K).LT.QSMALL.AND.mw_qni3d(islot,K).LT.1.E-8.AND.mw_qr3d(islot,K).LT.QSMALL.AND. &
          mw_qg3d(islot,K).LT.1.E-8) GOTO 300

! MAKE SURE NUMBER CONCENTRATIONS AREN'T NEGATIVE

      mw_ns3d(islot,K) = MAX(0.,mw_ns3d(islot,K))
      mw_nc3d(islot,K) = MAX(0.,mw_nc3d(islot,K))
      mw_nr3d(islot,K) = MAX(0.,mw_nr3d(islot,K))
      mw_ng3d(islot,K) = MAX(0.,mw_ng3d(islot,K))

!......................................................................
! RAIN

      IF (mw_qr3d(islot,K).GE.QSMALL) THEN
      mw_lamr(islot,K) = (PI*RHOW*mw_nr3d(islot,K)/mw_qr3d(islot,K))**(1./3.)
      mw_n0rr(islot,K) = mw_nr3d(islot,K)*mw_lamr(islot,K)

! CHECK FOR SLOPE

! ADJUST VARS

      IF (mw_lamr(islot,K).LT.LAMMINR) THEN

      mw_lamr(islot,K) = LAMMINR

      mw_n0rr(islot,K) = mw_lamr(islot,K)**4*mw_qr3d(islot,K)/(PI*RHOW)

      mw_nr3d(islot,K) = mw_n0rr(islot,K)/mw_lamr(islot,K)
      ELSE IF (mw_lamr(islot,K).GT.LAMMAXR) THEN
      mw_lamr(islot,K) = LAMMAXR
      mw_n0rr(islot,K) = mw_lamr(islot,K)**4*mw_qr3d(islot,K)/(PI*RHOW)

      mw_nr3d(islot,K) = mw_n0rr(islot,K)/mw_lamr(islot,K)
      END IF
      END IF

!......................................................................
! CLOUD DROPLETS

! MARTIN ET AL. (1994) FORMULA FOR PGAM

      IF (mw_qc3d(islot,K).GE.QSMALL) THEN

         DUM = mw_pres(islot,K)/(287.15*mw_t3d(islot,K))
         mw_pgam(islot,K)=0.0005714*(mw_nc3d(islot,K)/1.E6*DUM)+0.2714
         mw_pgam(islot,K)=1./(mw_pgam(islot,K)**2)-1.
         mw_pgam(islot,K)=MAX(mw_pgam(islot,K),2.)
         mw_pgam(islot,K)=MIN(mw_pgam(islot,K),10.)

! CALCULATE LAMC

      mw_lamc(islot,K) = (CONS26*mw_nc3d(islot,K)*GAMMA(mw_pgam(islot,K)+4.)/   &
                 (mw_qc3d(islot,K)*GAMMA(mw_pgam(islot,K)+1.)))**(1./3.)

! LAMMIN, 60 MICRON DIAMETER
! LAMMAX, 1 MICRON

      LAMMIN = (mw_pgam(islot,K)+1.)/60.E-6
      LAMMAX = (mw_pgam(islot,K)+1.)/1.E-6

      IF (mw_lamc(islot,K).LT.LAMMIN) THEN
      mw_lamc(islot,K) = LAMMIN

      mw_nc3d(islot,K) = EXP(3.*LOG(mw_lamc(islot,K))+LOG(mw_qc3d(islot,K))+              &
                LOG(GAMMA(mw_pgam(islot,K)+1.))-LOG(GAMMA(mw_pgam(islot,K)+4.)))/CONS26
      ELSE IF (mw_lamc(islot,K).GT.LAMMAX) THEN
      mw_lamc(islot,K) = LAMMAX

      mw_nc3d(islot,K) = EXP(3.*LOG(mw_lamc(islot,K))+LOG(mw_qc3d(islot,K))+              &
                LOG(GAMMA(mw_pgam(islot,K)+1.))-LOG(GAMMA(mw_pgam(islot,K)+4.)))/CONS26

      END IF

      END IF

!......................................................................
! SNOW

      IF (mw_qni3d(islot,K).GE.QSMALL) THEN
      mw_lams(islot,K) = (CONS1*mw_ns3d(islot,K)/mw_qni3d(islot,K))**(1./DS)
      mw_n0s(islot,K) = mw_ns3d(islot,K)*mw_lams(islot,K)

! CHECK FOR SLOPE

! ADJUST VARS

      IF (mw_lams(islot,K).LT.LAMMINS) THEN
      mw_lams(islot,K) = LAMMINS
      mw_n0s(islot,K) = mw_lams(islot,K)**4*mw_qni3d(islot,K)/CONS1

      mw_ns3d(islot,K) = mw_n0s(islot,K)/mw_lams(islot,K)

      ELSE IF (mw_lams(islot,K).GT.LAMMAXS) THEN

      mw_lams(islot,K) = LAMMAXS
      mw_n0s(islot,K) = mw_lams(islot,K)**4*mw_qni3d(islot,K)/CONS1

      mw_ns3d(islot,K) = mw_n0s(islot,K)/mw_lams(islot,K)
      END IF
      END IF

!......................................................................
! GRAUPEL

      IF (mw_qg3d(islot,K).GE.QSMALL) THEN
      mw_lamg(islot,K) = (CONS2*mw_ng3d(islot,K)/mw_qg3d(islot,K))**(1./DG)
      mw_n0g(islot,K) = mw_ng3d(islot,K)*mw_lamg(islot,K)

! ADJUST VARS

      IF (mw_lamg(islot,K).LT.LAMMING) THEN
      mw_lamg(islot,K) = LAMMING
      mw_n0g(islot,K) = mw_lamg(islot,K)**4*mw_qg3d(islot,K)/CONS2

      mw_ng3d(islot,K) = mw_n0g(islot,K)/mw_lamg(islot,K)

      ELSE IF (mw_lamg(islot,K).GT.LAMMAXG) THEN

      mw_lamg(islot,K) = LAMMAXG
      mw_n0g(islot,K) = mw_lamg(islot,K)**4*mw_qg3d(islot,K)/CONS2

      mw_ng3d(islot,K) = mw_n0g(islot,K)/mw_lamg(islot,K)
      END IF
      END IF

!.....................................................................
! ZERO OUT PROCESS RATES

            mw_prc(islot,K) = 0.
            mw_nprc(islot,K) = 0.
            mw_nprc1(islot,K) = 0.
            mw_pra(islot,K) = 0.
            mw_npra(islot,K) = 0.
            mw_nragg(islot,K) = 0.
            mw_nsmlts(islot,K) = 0.
            mw_nsmltr(islot,K) = 0.
            mw_evpms(islot,K) = 0.
            mw_pcc(islot,K) = 0.
            mw_pre(islot,K) = 0.
            mw_nsubc(islot,K) = 0.
            mw_nsubr(islot,K) = 0.
            mw_pracg(islot,K) = 0.
            mw_npracg(islot,K) = 0.
            mw_psmlt(islot,K) = 0.
            mw_pgmlt(islot,K) = 0.
            mw_evpmg(islot,K) = 0.
            mw_pracs(islot,K) = 0.
            mw_npracs(islot,K) = 0.
            mw_ngmltg(islot,K) = 0.
            mw_ngmltr(islot,K) = 0.

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
! CALCULATION OF MICROPHYSICAL PROCESS RATES, T > 273.15 K

!.................................................................
!.......................................................................
! AUTOCONVERSION OF CLOUD LIQUID WATER TO RAIN
! FORMULA FROM BEHENG (1994)
! USING NUMERICAL SIMULATION OF STOCHASTIC COLLECTION EQUATION
! AND INITIAL CLOUD DROPLET SIZE DISTRIBUTION SPECIFIED
! AS A GAMMA DISTRIBUTION

! USE MINIMUM VALUE OF 1.E-6 TO PREVENT FLOATING POINT ERROR

         IF (mw_qc3d(islot,K).GE.1.E-6) THEN

! HM ADD 12/13/06, REPLACE WITH NEWER FORMULA
! FROM KHAIROUTDINOV AND KOGAN 2000, MWR

                mw_prc(islot,K)=1350.*mw_qc3d(islot,K)**2.47*  &
           (mw_nc3d(islot,K)/1.e6*mw_rho(islot,K))**(-1.79)

! note: nprc1 is change in Nr,
! nprc is change in Nc

        mw_nprc1(islot,K) = mw_prc(islot,K)/CONS29
        mw_nprc(islot,K) = mw_prc(islot,K)/(mw_qc3d(islot,k)/mw_nc3d(islot,K))

! hm bug fix 3/20/12
                mw_nprc(islot,K) = MIN(mw_nprc(islot,K),mw_nc3d(islot,K)/DT)
                mw_nprc1(islot,K) = MIN(mw_nprc1(islot,K),mw_nprc(islot,K))

         END IF

!.......................................................................
! HM ADD 12/13/06, COLLECTION OF SNOW BY RAIN ABOVE FREEZING
! FORMULA FROM IKAWA AND SAITO (1991)

         IF (mw_qr3d(islot,K).GE.1.E-8.AND.mw_qni3d(islot,K).GE.1.E-8) THEN

            UMS = mw_asn(islot,K)*CONS3/(mw_lams(islot,K)**BS)
            UMR = mw_arn(islot,K)*CONS4/(mw_lamr(islot,K)**BR)
            UNS = mw_asn(islot,K)*CONS5/mw_lams(islot,K)**BS
            UNR = mw_arn(islot,K)*CONS6/mw_lamr(islot,K)**BR

! SET REASLISTIC LIMITS ON FALLSPEEDS

! bug fix, 10/08/09
            dum=(rhosu/mw_rho(islot,k))**0.54
            UMS=MIN(UMS,1.2*dum)
            UNS=MIN(UNS,1.2*dum)
            UMR=MIN(UMR,9.1*dum)
            UNR=MIN(UNR,9.1*dum)

! hm fix, 2/12/13
! for above freezing conditions to get accelerated melting of snow,
! we need collection of rain by snow (following Lin et al. 1983)
!            PRACS(K) = CONS31*(((1.2*UMR-0.95*UMS)**2+              &
!                  0.08*UMS*UMR)**0.5*RHO(K)*                     &
!                 N0RR(K)*N0S(K)/LAMS(K)**3*                    &
!                  (5./(LAMS(K)**3*LAMR(K))+                    &
!                  2./(LAMS(K)**2*LAMR(K)**2)+                  &
!                  0.5/(LAMS(K)*LAMR(K)**3)))

            mw_pracs(islot,K) = CONS41*(((1.2*UMR-0.95*UMS)**2+                   &
                  0.08*UMS*UMR)**0.5*mw_rho(islot,K)*                      &
                  mw_n0rr(islot,K)*mw_n0s(islot,K)/mw_lamr(islot,K)**3*                              &
                  (5./(mw_lamr(islot,K)**3*mw_lams(islot,K))+                    &
                  2./(mw_lamr(islot,K)**2*mw_lams(islot,K)**2)+                  &				 
                  0.5/(mw_lamr(islot,k)*mw_lams(islot,k)**3)))

! fix 053011, npracs no longer subtracted from snow
!            NPRACS(K) = CONS32*RHO(K)*(1.7*(UNR-UNS)**2+            &
!                0.3*UNR*UNS)**0.5*N0RR(K)*N0S(K)*              &
!                (1./(LAMR(K)**3*LAMS(K))+                      &
!                 1./(LAMR(K)**2*LAMS(K)**2)+                   &
!                 1./(LAMR(K)*LAMS(K)**3))

         END IF

! ADD COLLECTION OF GRAUPEL BY RAIN ABOVE FREEZING
! ASSUME ALL RAIN COLLECTION BY GRAUPEL ABOVE FREEZING IS SHED
! ASSUME SHED DROPS ARE 1 MM IN SIZE

         IF (mw_qr3d(islot,K).GE.1.E-8.AND.mw_qg3d(islot,K).GE.1.E-8) THEN

            UMG = mw_agn(islot,K)*CONS7/(mw_lamg(islot,K)**BG)
            UMR = mw_arn(islot,K)*CONS4/(mw_lamr(islot,K)**BR)
            UNG = mw_agn(islot,K)*CONS8/mw_lamg(islot,K)**BG
            UNR = mw_arn(islot,K)*CONS6/mw_lamr(islot,K)**BR

! SET REASLISTIC LIMITS ON FALLSPEEDS
! bug fix, 10/08/09
            dum=(rhosu/mw_rho(islot,k))**0.54
            UMG=MIN(UMG,20.*dum)
            UNG=MIN(UNG,20.*dum)
            UMR=MIN(UMR,9.1*dum)
            UNR=MIN(UNR,9.1*dum)

! PRACG IS MIXING RATIO OF RAIN PER SEC COLLECTED BY GRAUPEL/HAIL
            mw_pracg(islot,K) = CONS41*(((1.2*UMR-0.95*UMG)**2+                   &
                  0.08*UMG*UMR)**0.5*mw_rho(islot,K)*                      &
                  mw_n0rr(islot,K)*mw_n0g(islot,K)/mw_lamr(islot,K)**3*                              &
                  (5./(mw_lamr(islot,K)**3*mw_lamg(islot,K))+                    &
                  2./(mw_lamr(islot,K)**2*mw_lamg(islot,K)**2)+				   &
				  0.5/(mw_lamr(islot,k)*mw_lamg(islot,k)**3)))

! ASSUME 1 MM DROPS ARE SHED, GET NUMBER SHED PER SEC

            DUM = mw_pracg(islot,K)/5.2E-7

            mw_npracg(islot,K) = CONS32*mw_rho(islot,K)*(1.7*(UNR-UNG)**2+            &
                0.3*UNR*UNG)**0.5*mw_n0rr(islot,K)*mw_n0g(islot,K)*              &
                (1./(mw_lamr(islot,K)**3*mw_lamg(islot,K))+                      &
                 1./(mw_lamr(islot,K)**2*mw_lamg(islot,K)**2)+                   &
                 1./(mw_lamr(islot,K)*mw_lamg(islot,K)**3))

! hm 7/15/13, remove limit so that the number of collected drops can smaller than 
! number of shed drops
!            NPRACG(K)=MAX(NPRACG(K)-DUM,0.)
            mw_npracg(islot,K)=mw_npracg(islot,K)-DUM

	    END IF

!.......................................................................
! ACCRETION OF CLOUD LIQUID WATER BY RAIN
! CONTINUOUS COLLECTION EQUATION WITH
! GRAVITATIONAL COLLECTION KERNEL, DROPLET FALL SPEED NEGLECTED

         IF (mw_qr3d(islot,K).GE.1.E-8 .AND. mw_qc3d(islot,K).GE.1.E-8) THEN

! 12/13/06 HM ADD, REPLACE WITH NEWER FORMULA FROM
! KHAIROUTDINOV AND KOGAN 2000, MWR

           DUM=(mw_qc3d(islot,K)*mw_qr3d(islot,K))
           mw_pra(islot,K) = 67.*(DUM)**1.15
           mw_npra(islot,K) = mw_pra(islot,K)/(mw_qc3d(islot,K)/mw_nc3d(islot,K))

         END IF
!.......................................................................
! SELF-COLLECTION OF RAIN DROPS
! FROM BEHENG(1994)
! FROM NUMERICAL SIMULATION OF THE STOCHASTIC COLLECTION EQUATION
! AS DESCRINED ABOVE FOR AUTOCONVERSION

         IF (mw_qr3d(islot,K).GE.1.E-8) THEN
! include breakup add 10/09/09
            dum1=300.e-6
            if (1./mw_lamr(islot,k).lt.dum1) then
            dum=1.
            else if (1./mw_lamr(islot,k).ge.dum1) then
            dum=2.-exp(2300.*(1./mw_lamr(islot,k)-dum1))
            end if
!            NRAGG(K) = -8.*NR3D(K)*QR3D(K)*RHO(K)
            mw_nragg(islot,K) = -5.78*dum*mw_nr3d(islot,K)*mw_qr3d(islot,K)*mw_rho(islot,K)
         END IF

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
! CALCULATE EVAP OF RAIN (RUTLEDGE AND HOBBS 1983)

      IF (mw_qr3d(islot,K).GE.QSMALL) THEN
        EPSR = 2.*PI*mw_n0rr(islot,K)*mw_rho(islot,K)*mw_dv(islot,K)*                           &
                   (F1R/(mw_lamr(islot,K)*mw_lamr(islot,K))+                       &
                    F2R*(mw_arn(islot,K)*mw_rho(islot,K)/mw_mu(islot,K))**0.5*                      &
                    mw_sc(islot,K)**(1./3.)*CONS9/                   &
                (mw_lamr(islot,K)**CONS34))
      ELSE
      EPSR = 0.
      END IF

! NO CONDENSATION ONTO RAIN, ONLY EVAP ALLOWED

           IF (mw_qv3d(islot,K).LT.mw_qvs(islot,K)) THEN
              mw_pre(islot,K) = EPSR*(mw_qv3d(islot,K)-mw_qvs(islot,K))/mw_ab(islot,K)
              mw_pre(islot,K) = MIN(mw_pre(islot,K),0.)
           ELSE
              mw_pre(islot,K) = 0.
           END IF

!.......................................................................
! MELTING OF SNOW

! SNOW MAY PERSITS ABOVE FREEZING, FORMULA FROM RUTLEDGE AND HOBBS, 1984
! IF WATER SUPERSATURATION, SNOW MELTS TO FORM RAIN

          IF (mw_qni3d(islot,K).GE.1.E-8) THEN

! fix 053011
! HM, MODIFY FOR V3.2, ADD ACCELERATED MELTING DUE TO COLLISION WITH RAIN
!             DUM = -CPW/XLF(K)*T3D(K)*PRACS(K)
             DUM = -CPW/mw_xlf(islot,K)*(mw_t3d(islot,K)-273.15)*mw_pracs(islot,K)

! hm fix 1/20/15
!             PSMLT(K)=2.*PI*N0S(K)*KAP(K)*(273.15-T3D(K))/       &
!                    XLF(K)*RHO(K)*(F1S/(LAMS(K)*LAMS(K))+        &
!                    F2S*(ASN(K)*RHO(K)/MU(K))**0.5*                      &
!                    SC(K)**(1./3.)*CONS10/                   &
!                   (LAMS(K)**CONS35))+DUM
             mw_psmlt(islot,K)=2.*PI*mw_n0s(islot,K)*mw_kap(islot,K)*(273.15-mw_t3d(islot,K))/       &
                    mw_xlf(islot,K)*(F1S/(mw_lams(islot,K)*mw_lams(islot,K))+        &
                    F2S*(mw_asn(islot,K)*mw_rho(islot,K)/mw_mu(islot,K))**0.5*                      &
                    mw_sc(islot,K)**(1./3.)*CONS10/                   &
                   (mw_lams(islot,K)**CONS35))+DUM

! IN WATER SUBSATURATION, SNOW MELTS AND EVAPORATES

      IF (mw_qvqvs(islot,K).LT.1.) THEN
        EPSS = 2.*PI*mw_n0s(islot,K)*mw_rho(islot,K)*mw_dv(islot,K)*                            &
                   (F1S/(mw_lams(islot,K)*mw_lams(islot,K))+                       &
                    F2S*(mw_asn(islot,K)*mw_rho(islot,K)/mw_mu(islot,K))**0.5*                      &
                    mw_sc(islot,K)**(1./3.)*CONS10/                   &
               (mw_lams(islot,K)**CONS35))
! hm fix 8/4/08
        mw_evpms(islot,K) = (mw_qv3d(islot,K)-mw_qvs(islot,K))*EPSS/mw_ab(islot,K)    
        mw_evpms(islot,K) = MAX(mw_evpms(islot,K),mw_psmlt(islot,K))
        mw_psmlt(islot,K) = mw_psmlt(islot,K)-mw_evpms(islot,K)
      END IF
      END IF

!.......................................................................
! MELTING OF GRAUPEL

! GRAUPEL MAY PERSITS ABOVE FREEZING, FORMULA FROM RUTLEDGE AND HOBBS, 1984
! IF WATER SUPERSATURATION, GRAUPEL MELTS TO FORM RAIN

          IF (mw_qg3d(islot,K).GE.1.E-8) THEN

! fix 053011
! HM, MODIFY FOR V3.2, ADD ACCELERATED MELTING DUE TO COLLISION WITH RAIN
!             DUM = -CPW/XLF(K)*T3D(K)*PRACG(K)
             DUM = -CPW/mw_xlf(islot,K)*(mw_t3d(islot,K)-273.15)*mw_pracg(islot,K)

! hm fix 1/20/15
!             PGMLT(K)=2.*PI*N0G(K)*KAP(K)*(273.15-T3D(K))/ 		 &
!                    XLF(K)*RHO(K)*(F1S/(LAMG(K)*LAMG(K))+                &
!                    F2S*(AGN(K)*RHO(K)/MU(K))**0.5*                      &
!                    SC(K)**(1./3.)*CONS11/                   &
!                   (LAMG(K)**CONS36))+DUM
             mw_pgmlt(islot,K)=2.*PI*mw_n0g(islot,K)*mw_kap(islot,K)*(273.15-mw_t3d(islot,K))/ 		 &
                    mw_xlf(islot,K)*(F1S/(mw_lamg(islot,K)*mw_lamg(islot,K))+                &
                    F2S*(mw_agn(islot,K)*mw_rho(islot,K)/mw_mu(islot,K))**0.5*                      &
                    mw_sc(islot,K)**(1./3.)*CONS11/                   &
                   (mw_lamg(islot,K)**CONS36))+DUM

! IN WATER SUBSATURATION, GRAUPEL MELTS AND EVAPORATES

      IF (mw_qvqvs(islot,K).LT.1.) THEN
        EPSG = 2.*PI*mw_n0g(islot,K)*mw_rho(islot,K)*mw_dv(islot,K)*                                &
                   (F1S/(mw_lamg(islot,K)*mw_lamg(islot,K))+                               &
                    F2S*(mw_agn(islot,K)*mw_rho(islot,K)/mw_mu(islot,K))**0.5*                      &
                    mw_sc(islot,K)**(1./3.)*CONS11/                   &
               (mw_lamg(islot,K)**CONS36))
! hm fix 8/4/08
        mw_evpmg(islot,K) = (mw_qv3d(islot,K)-mw_qvs(islot,K))*EPSG/mw_ab(islot,K)
        mw_evpmg(islot,K) = MAX(mw_evpmg(islot,K),mw_pgmlt(islot,K))
        mw_pgmlt(islot,K) = mw_pgmlt(islot,K)-mw_evpmg(islot,K)
      END IF
      END IF

! HM, V3.2
! RESET PRACG AND PRACS TO ZERO, THIS IS DONE BECAUSE THERE IS NO
! TRANSFER OF MASS FROM SNOW AND GRAUPEL TO RAIN DIRECTLY FROM COLLECTION
! ABOVE FREEZING, IT IS ONLY USED FOR ENHANCEMENT OF MELTING AND SHEDDING

      mw_pracg(islot,K) = 0.
      mw_pracs(islot,K) = 0.

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC

! FOR CLOUD ICE, ONLY PROCESSES OPERATING AT T > 273.15 IS
! MELTING, WHICH IS ALREADY CONSERVED DURING PROCESS
! CALCULATION

! CONSERVATION OF QC

      DUM = (mw_prc(islot,K)+mw_pra(islot,K))*DT

      IF (DUM.GT.mw_qc3d(islot,K).AND.mw_qc3d(islot,K).GE.QSMALL) THEN

        RATIO = mw_qc3d(islot,K)/DUM

        mw_prc(islot,K) = mw_prc(islot,K)*RATIO
        mw_pra(islot,K) = mw_pra(islot,K)*RATIO

        END IF

! CONSERVATION OF SNOW

        DUM = (-mw_psmlt(islot,K)-mw_evpms(islot,K)+mw_pracs(islot,K))*DT

        IF (DUM.GT.mw_qni3d(islot,K).AND.mw_qni3d(islot,K).GE.QSMALL) THEN

! NO SOURCE TERMS FOR SNOW AT T > FREEZING
        RATIO = mw_qni3d(islot,K)/DUM

        mw_psmlt(islot,K) = mw_psmlt(islot,K)*RATIO
        mw_evpms(islot,K) = mw_evpms(islot,K)*RATIO
        mw_pracs(islot,K) = mw_pracs(islot,K)*RATIO

        END IF

! CONSERVATION OF GRAUPEL

        DUM = (-mw_pgmlt(islot,K)-mw_evpmg(islot,K)+mw_pracg(islot,K))*DT

        IF (DUM.GT.mw_qg3d(islot,K).AND.mw_qg3d(islot,K).GE.QSMALL) THEN

! NO SOURCE TERM FOR GRAUPEL ABOVE FREEZING
        RATIO = mw_qg3d(islot,K)/DUM

        mw_pgmlt(islot,K) = mw_pgmlt(islot,K)*RATIO
        mw_evpmg(islot,K) = mw_evpmg(islot,K)*RATIO
        mw_pracg(islot,K) = mw_pracg(islot,K)*RATIO

        END IF

! CONSERVATION OF QR
! HM 12/13/06, ADDED CONSERVATION OF RAIN SINCE PRE IS NEGATIVE

        DUM = (-mw_pracs(islot,K)-mw_pracg(islot,K)-mw_pre(islot,K)-mw_pra(islot,K)-mw_prc(islot,K)+mw_psmlt(islot,K)+ &
           mw_pgmlt(islot,K))*DT

        IF (DUM.GT.mw_qr3d(islot,K).AND.mw_qr3d(islot,K).GE.QSMALL) THEN

        RATIO = (mw_qr3d(islot,K)/DT+mw_pracs(islot,K)+mw_pracg(islot,K)+mw_pra(islot,K)+mw_prc(islot,K)-mw_psmlt(islot,K)- &
           mw_pgmlt(islot,K))/ &
                        (-mw_pre(islot,K))
        mw_pre(islot,K) = mw_pre(islot,K)*RATIO
        
        END IF

!....................................

      mw_qv3dten(islot,K) = mw_qv3dten(islot,K)+(-mw_pre(islot,K)-mw_evpms(islot,K)-mw_evpmg(islot,K))

      mw_t3dten(islot,K) = mw_t3dten(islot,K)+(mw_pre(islot,K)*mw_xxlv(islot,K)+(mw_evpms(islot,K)+mw_evpmg(islot,K))* &
         mw_xxls(islot,K)+&
                    (mw_psmlt(islot,K)+mw_pgmlt(islot,K)-mw_pracs(islot,K)-mw_pracg(islot,K))*mw_xlf(islot,K))/mw_cpm(islot,K)

      mw_qc3dten(islot,K) = mw_qc3dten(islot,K)+(-mw_pra(islot,K)-mw_prc(islot,K))
      mw_qr3dten(islot,K) = mw_qr3dten(islot,K)+(mw_pre(islot,K)+mw_pra(islot,K)+mw_prc(islot,K)-mw_psmlt(islot,K)- &
         mw_pgmlt(islot,K)+mw_pracs(islot,K)+mw_pracg(islot,K))
      mw_qni3dten(islot,K) = mw_qni3dten(islot,K)+(mw_psmlt(islot,K)+mw_evpms(islot,K)-mw_pracs(islot,K))
      mw_qg3dten(islot,K) = mw_qg3dten(islot,K)+(mw_pgmlt(islot,K)+mw_evpmg(islot,K)-mw_pracg(islot,K))
! fix 053011
!      NS3DTEN(K) = NS3DTEN(K)-NPRACS(K)
! HM, bug fix 5/12/08, npracg is subtracted from nr not ng
!      NG3DTEN(K) = NG3DTEN(K)
      mw_nc3dten(islot,K) = mw_nc3dten(islot,K)+ (-mw_npra(islot,K)-mw_nprc(islot,K))
      mw_nr3dten(islot,K) = mw_nr3dten(islot,K)+ (mw_nprc1(islot,K)+mw_nragg(islot,K)-mw_npracg(islot,K))

! HM ADD, WRF-CHEM, ADD TENDENCIES FOR C2PREC

      IF (mw_pre(islot,K).LT.0.) THEN
         DUM = mw_pre(islot,K)*DT/mw_qr3d(islot,K)
           DUM = MAX(-1.,DUM)
         mw_nsubr(islot,K) = DUM*mw_nr3d(islot,K)/DT
      END IF

        IF (mw_evpms(islot,K)+mw_psmlt(islot,K).LT.0.) THEN
         DUM = (mw_evpms(islot,K)+mw_psmlt(islot,K))*DT/mw_qni3d(islot,K)
           DUM = MAX(-1.,DUM)
         mw_nsmlts(islot,K) = DUM*mw_ns3d(islot,K)/DT
        END IF
        IF (mw_psmlt(islot,K).LT.0.) THEN
          DUM = mw_psmlt(islot,K)*DT/mw_qni3d(islot,K)
          DUM = MAX(-1.0,DUM)
          mw_nsmltr(islot,K) = DUM*mw_ns3d(islot,K)/DT
        END IF
        IF (mw_evpmg(islot,K)+mw_pgmlt(islot,K).LT.0.) THEN
         DUM = (mw_evpmg(islot,K)+mw_pgmlt(islot,K))*DT/mw_qg3d(islot,K)
           DUM = MAX(-1.,DUM)
         mw_ngmltg(islot,K) = DUM*mw_ng3d(islot,K)/DT
        END IF
        IF (mw_pgmlt(islot,K).LT.0.) THEN
          DUM = mw_pgmlt(islot,K)*DT/mw_qg3d(islot,K)
          DUM = MAX(-1.0,DUM)
          mw_ngmltr(islot,K) = DUM*mw_ng3d(islot,K)/DT
        END IF

         mw_ns3dten(islot,K) = mw_ns3dten(islot,K)+(mw_nsmlts(islot,K))
         mw_ng3dten(islot,K) = mw_ng3dten(islot,K)+(mw_ngmltg(islot,K))
         mw_nr3dten(islot,K) = mw_nr3dten(islot,K)+(mw_nsubr(islot,K)-mw_nsmltr(islot,K)-mw_ngmltr(islot,K))

 300  CONTINUE

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
! NOW CALCULATE SATURATION ADJUSTMENT TO CONDENSE EXTRA VAPOR ABOVE
! WATER SATURATION

      DUMT = mw_t3d(islot,K)+DT*mw_t3dten(islot,K)
      DUMQV = mw_qv3d(islot,K)+DT*mw_qv3dten(islot,K)
! hm, add fix for low pressure, 5/12/10
      dum=min(0.99*mw_pres(islot,k),POLYSVP(DUMT,0))
      DUMQSS = EP_2*dum/(mw_pres(islot,K)-dum)
      DUMQC = mw_qc3d(islot,K)+DT*mw_qc3dten(islot,K)
      DUMQC = MAX(DUMQC,0.)

! SATURATION ADJUSTMENT FOR LIQUID

      DUMS = DUMQV-DUMQSS
      mw_pcc(islot,K) = DUMS/(1.+mw_xxlv(islot,K)**2*DUMQSS/(mw_cpm(islot,K)*RV*DUMT**2))/DT
      IF (mw_pcc(islot,K)*DT+DUMQC.LT.0.) THEN
           mw_pcc(islot,K) = -DUMQC/DT
      END IF

      mw_qv3dten(islot,K) = mw_qv3dten(islot,K)-mw_pcc(islot,K)
      mw_t3dten(islot,K) = mw_t3dten(islot,K)+mw_pcc(islot,K)*mw_xxlv(islot,K)/mw_cpm(islot,K)
      mw_qc3dten(islot,K) = mw_qc3dten(islot,K)+mw_pcc(islot,K)

#if (WRF_CHEM == 1)
      IF( has_wetscav ) THEN
         mw_evapprod(islot,k) = - mw_pre(islot,K) - mw_evpms(islot,K) - mw_evpmg(islot,K)
         mw_rainprod(islot,k) = mw_pra(islot,K) + mw_prc(islot,K) + mw_tqimelt(islot,K)
      END IF
#endif

!.......................................................................
! ACTIVATION OF CLOUD DROPLETS
! ACTIVATION OF DROPLET CURRENTLY NOT CALCULATED
! DROPLET CONCENTRATION IS SPECIFIED !!!!!

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
! SUBLIMATE, MELT, OR EVAPORATE NUMBER CONCENTRATION
! THIS FORMULATION ASSUMES 1:1 RATIO BETWEEN MASS LOSS AND
! LOSS OF NUMBER CONCENTRATION

!     IF (PCC(K).LT.0.) THEN
!        DUM = PCC(K)*DT/QC3D(K)
!           DUM = MAX(-1.,DUM)
!        NSUBC(K) = DUM*NC3D(K)/DT
!     END IF

! UPDATE TENDENCIES

!        NC3DTEN(K) = NC3DTEN(K)+NSUBC(K)

!.....................................................................
!.....................................................................
         ELSE  ! TEMPERATURE < 273.15

!......................................................................
!HM ADD, ALLOW FOR CONSTANT DROPLET NUMBER
! INUM = 0, PREDICT DROPLET NUMBER
! INUM = 1, SET CONSTANT DROPLET NUMBER

         IF (iinum.EQ.1) THEN
! CONVERT NDCNST FROM CM-3 TO KG-1
            mw_nc3d(islot,K)=NDCNST*1.E6/mw_rho(islot,K)
         END IF

! CALCULATE SIZE DISTRIBUTION PARAMETERS
! MAKE SURE NUMBER CONCENTRATIONS AREN'T NEGATIVE

      mw_ni3d(islot,K) = MAX(0.,mw_ni3d(islot,K))
      mw_ns3d(islot,K) = MAX(0.,mw_ns3d(islot,K))
      mw_nc3d(islot,K) = MAX(0.,mw_nc3d(islot,K))
      mw_nr3d(islot,K) = MAX(0.,mw_nr3d(islot,K))
      mw_ng3d(islot,K) = MAX(0.,mw_ng3d(islot,K))

!......................................................................
! CLOUD ICE

      IF (mw_qi3d(islot,K).GE.QSMALL) THEN
         mw_lami(islot,K) = (CONS12*                 &
              mw_ni3d(islot,K)/mw_qi3d(islot,K))**(1./DI)
         mw_n0i(islot,K) = mw_ni3d(islot,K)*mw_lami(islot,K)

! CHECK FOR SLOPE

! ADJUST VARS

      IF (mw_lami(islot,K).LT.LAMMINI) THEN

      mw_lami(islot,K) = LAMMINI

      mw_n0i(islot,K) = mw_lami(islot,K)**4*mw_qi3d(islot,K)/CONS12

      mw_ni3d(islot,K) = mw_n0i(islot,K)/mw_lami(islot,K)
      ELSE IF (mw_lami(islot,K).GT.LAMMAXI) THEN
      mw_lami(islot,K) = LAMMAXI
      mw_n0i(islot,K) = mw_lami(islot,K)**4*mw_qi3d(islot,K)/CONS12

      mw_ni3d(islot,K) = mw_n0i(islot,K)/mw_lami(islot,K)
      END IF
      END IF

!......................................................................
! RAIN

      IF (mw_qr3d(islot,K).GE.QSMALL) THEN
      mw_lamr(islot,K) = (PI*RHOW*mw_nr3d(islot,K)/mw_qr3d(islot,K))**(1./3.)
      mw_n0rr(islot,K) = mw_nr3d(islot,K)*mw_lamr(islot,K)

! CHECK FOR SLOPE

! ADJUST VARS

      IF (mw_lamr(islot,K).LT.LAMMINR) THEN

      mw_lamr(islot,K) = LAMMINR

      mw_n0rr(islot,K) = mw_lamr(islot,K)**4*mw_qr3d(islot,K)/(PI*RHOW)

      mw_nr3d(islot,K) = mw_n0rr(islot,K)/mw_lamr(islot,K)
      ELSE IF (mw_lamr(islot,K).GT.LAMMAXR) THEN
      mw_lamr(islot,K) = LAMMAXR
      mw_n0rr(islot,K) = mw_lamr(islot,K)**4*mw_qr3d(islot,K)/(PI*RHOW)

      mw_nr3d(islot,K) = mw_n0rr(islot,K)/mw_lamr(islot,K)
      END IF
      END IF

!......................................................................
! CLOUD DROPLETS

! MARTIN ET AL. (1994) FORMULA FOR PGAM

      IF (mw_qc3d(islot,K).GE.QSMALL) THEN

         DUM = mw_pres(islot,K)/(287.15*mw_t3d(islot,K))
         mw_pgam(islot,K)=0.0005714*(mw_nc3d(islot,K)/1.E6*DUM)+0.2714
         mw_pgam(islot,K)=1./(mw_pgam(islot,K)**2)-1.
         mw_pgam(islot,K)=MAX(mw_pgam(islot,K),2.)
         mw_pgam(islot,K)=MIN(mw_pgam(islot,K),10.)

! CALCULATE LAMC

      mw_lamc(islot,K) = (CONS26*mw_nc3d(islot,K)*GAMMA(mw_pgam(islot,K)+4.)/   &
                 (mw_qc3d(islot,K)*GAMMA(mw_pgam(islot,K)+1.)))**(1./3.)

! LAMMIN, 60 MICRON DIAMETER
! LAMMAX, 1 MICRON

      LAMMIN = (mw_pgam(islot,K)+1.)/60.E-6
      LAMMAX = (mw_pgam(islot,K)+1.)/1.E-6

      IF (mw_lamc(islot,K).LT.LAMMIN) THEN
      mw_lamc(islot,K) = LAMMIN

      mw_nc3d(islot,K) = EXP(3.*LOG(mw_lamc(islot,K))+LOG(mw_qc3d(islot,K))+              &
                LOG(GAMMA(mw_pgam(islot,K)+1.))-LOG(GAMMA(mw_pgam(islot,K)+4.)))/CONS26
      ELSE IF (mw_lamc(islot,K).GT.LAMMAX) THEN
      mw_lamc(islot,K) = LAMMAX
      mw_nc3d(islot,K) = EXP(3.*LOG(mw_lamc(islot,K))+LOG(mw_qc3d(islot,K))+              &
                LOG(GAMMA(mw_pgam(islot,K)+1.))-LOG(GAMMA(mw_pgam(islot,K)+4.)))/CONS26

      END IF

! TO CALCULATE DROPLET FREEZING

        mw_cdist1(islot,K) = mw_nc3d(islot,K)/GAMMA(mw_pgam(islot,K)+1.)

      END IF

!......................................................................
! SNOW

      IF (mw_qni3d(islot,K).GE.QSMALL) THEN
      mw_lams(islot,K) = (CONS1*mw_ns3d(islot,K)/mw_qni3d(islot,K))**(1./DS)
      mw_n0s(islot,K) = mw_ns3d(islot,K)*mw_lams(islot,K)

! CHECK FOR SLOPE

! ADJUST VARS

      IF (mw_lams(islot,K).LT.LAMMINS) THEN
      mw_lams(islot,K) = LAMMINS
      mw_n0s(islot,K) = mw_lams(islot,K)**4*mw_qni3d(islot,K)/CONS1

      mw_ns3d(islot,K) = mw_n0s(islot,K)/mw_lams(islot,K)

      ELSE IF (mw_lams(islot,K).GT.LAMMAXS) THEN

      mw_lams(islot,K) = LAMMAXS
      mw_n0s(islot,K) = mw_lams(islot,K)**4*mw_qni3d(islot,K)/CONS1

      mw_ns3d(islot,K) = mw_n0s(islot,K)/mw_lams(islot,K)
      END IF
      END IF

!......................................................................
! GRAUPEL

      IF (mw_qg3d(islot,K).GE.QSMALL) THEN
      mw_lamg(islot,K) = (CONS2*mw_ng3d(islot,K)/mw_qg3d(islot,K))**(1./DG)
      mw_n0g(islot,K) = mw_ng3d(islot,K)*mw_lamg(islot,K)

! CHECK FOR SLOPE

! ADJUST VARS

      IF (mw_lamg(islot,K).LT.LAMMING) THEN
      mw_lamg(islot,K) = LAMMING
      mw_n0g(islot,K) = mw_lamg(islot,K)**4*mw_qg3d(islot,K)/CONS2

      mw_ng3d(islot,K) = mw_n0g(islot,K)/mw_lamg(islot,K)

      ELSE IF (mw_lamg(islot,K).GT.LAMMAXG) THEN

      mw_lamg(islot,K) = LAMMAXG
      mw_n0g(islot,K) = mw_lamg(islot,K)**4*mw_qg3d(islot,K)/CONS2

      mw_ng3d(islot,K) = mw_n0g(islot,K)/mw_lamg(islot,K)
      END IF
      END IF

!.....................................................................
! ZERO OUT PROCESS RATES

            mw_mnuccc(islot,K) = 0.
            mw_nnuccc(islot,K) = 0.
            mw_prc(islot,K) = 0.
            mw_nprc(islot,K) = 0.
            mw_nprc1(islot,K) = 0.
            mw_nsagg(islot,K) = 0.
            mw_psacws(islot,K) = 0.
            mw_npsacws(islot,K) = 0.
            mw_psacwi(islot,K) = 0.
            mw_npsacwi(islot,K) = 0.
            mw_pracs(islot,K) = 0.
            mw_npracs(islot,K) = 0.
            mw_nmults(islot,K) = 0.
            mw_qmults(islot,K) = 0.
            mw_nmultr(islot,K) = 0.
            mw_qmultr(islot,K) = 0.
            mw_nmultg(islot,K) = 0.
            mw_qmultg(islot,K) = 0.
            mw_nmultrg(islot,K) = 0.
            mw_qmultrg(islot,K) = 0.
            mw_mnuccr(islot,K) = 0.
            mw_nnuccr(islot,K) = 0.
            mw_pra(islot,K) = 0.
            mw_npra(islot,K) = 0.
            mw_nragg(islot,K) = 0.
            mw_prci(islot,K) = 0.
            mw_nprci(islot,K) = 0.
            mw_prai(islot,K) = 0.
            mw_nprai(islot,K) = 0.
            mw_nnuccd(islot,K) = 0.
            mw_mnuccd(islot,K) = 0.
            mw_pcc(islot,K) = 0.
            mw_pre(islot,K) = 0.
            mw_prd(islot,K) = 0.
            mw_prds(islot,K) = 0.
            mw_eprd(islot,K) = 0.
            mw_eprds(islot,K) = 0.
            mw_nsubc(islot,K) = 0.
            mw_nsubi(islot,K) = 0.
            mw_nsubs(islot,K) = 0.
            mw_nsubr(islot,K) = 0.
            mw_piacr(islot,K) = 0.
            mw_niacr(islot,K) = 0.
            mw_praci(islot,K) = 0.
            mw_piacrs(islot,K) = 0.
            mw_niacrs(islot,K) = 0.
            mw_pracis(islot,K) = 0.
! HM: ADD GRAUPEL PROCESSES
            mw_pracg(islot,K) = 0.
            mw_psacr(islot,K) = 0.
	    mw_psacwg(islot,K) = 0.
	    mw_pgsacw(islot,K) = 0.
            mw_pgracs(islot,K) = 0.
	    mw_prdg(islot,K) = 0.
	    mw_eprdg(islot,K) = 0.
	    mw_npracg(islot,K) = 0.
	    mw_npsacwg(islot,K) = 0.
	    mw_nscng(islot,K) = 0.
 	    mw_ngracs(islot,K) = 0.
	    mw_nsubg(islot,K) = 0.

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
! CALCULATION OF MICROPHYSICAL PROCESS RATES
! ACCRETION/AUTOCONVERSION/FREEZING/MELTING/COAG.
!.......................................................................
! FREEZING OF CLOUD DROPLETS
! ONLY ALLOWED BELOW -4 C
        IF (mw_qc3d(islot,K).GE.QSMALL .AND. mw_t3d(islot,K).LT.269.15) THEN

! NUMBER OF CONTACT NUCLEI (M^-3) FROM MEYERS ET AL., 1992
! FACTOR OF 1000 IS TO CONVERT FROM L^-1 TO M^-3

! MEYERS CURVE

           NACNT = EXP(-2.80+0.262*(273.15-mw_t3d(islot,K)))*1000.

! COOPER CURVE
!        NACNT =  5.*EXP(0.304*(273.15-T3D(K)))

! FLECTHER
!     NACNT = 0.01*EXP(0.6*(273.15-T3D(K)))

! CONTACT FREEZING

! MEAN FREE PATH

            DUM = 7.37*mw_t3d(islot,K)/(288.*10.*mw_pres(islot,K))/100.

! EFFECTIVE DIFFUSIVITY OF CONTACT NUCLEI
! BASED ON BROWNIAN DIFFUSION

            mw_dap(islot,K) = CONS37*mw_t3d(islot,K)*(1.+DUM/RIN)/mw_mu(islot,K)
 
           mw_mnuccc(islot,K) = CONS38*mw_dap(islot,K)*NACNT*EXP(LOG(mw_cdist1(islot,K))+   &
                   LOG(GAMMA(mw_pgam(islot,K)+5.))-4.*LOG(mw_lamc(islot,K)))
           mw_nnuccc(islot,K) = 2.*PI*mw_dap(islot,K)*NACNT*mw_cdist1(islot,K)*           &
                    GAMMA(mw_pgam(islot,K)+2.)/                         &
                    mw_lamc(islot,K)

! IMMERSION FREEZING (BIGG 1953)

!           MNUCCC(K) = MNUCCC(K)+CONS39*                   &
!                  EXP(LOG(CDIST1(K))+LOG(GAMMA(7.+PGAM(K)))-6.*LOG(LAMC(K)))*             &
!                   EXP(AIMM*(273.15-T3D(K)))

!           NNUCCC(K) = NNUCCC(K)+                                  &
!            CONS40*EXP(LOG(CDIST1(K))+LOG(GAMMA(PGAM(K)+4.))-3.*LOG(LAMC(K)))              &
!                *EXP(AIMM*(273.15-T3D(K)))

! hm 7/15/13 fix for consistency w/ original formula
           mw_mnuccc(islot,K) = mw_mnuccc(islot,K)+CONS39*                   &
                  EXP(LOG(mw_cdist1(islot,K))+LOG(GAMMA(7.+mw_pgam(islot,K)))-6.*LOG(mw_lamc(islot,K)))*             &
                   (EXP(AIMM*(273.15-mw_t3d(islot,K)))-1.)

           mw_nnuccc(islot,K) = mw_nnuccc(islot,K)+                                  &
            CONS40*EXP(LOG(mw_cdist1(islot,K))+LOG(GAMMA(mw_pgam(islot,K)+4.))-3.*LOG(mw_lamc(islot,K)))              &
                *(EXP(AIMM*(273.15-mw_t3d(islot,K)))-1.)

! PUT IN A CATCH HERE TO PREVENT DIVERGENCE BETWEEN NUMBER CONC. AND
! MIXING RATIO, SINCE STRICT CONSERVATION NOT CHECKED FOR NUMBER CONC

           mw_nnuccc(islot,K) = MIN(mw_nnuccc(islot,K),mw_nc3d(islot,K)/DT)

        END IF

!.................................................................
!.......................................................................
! AUTOCONVERSION OF CLOUD LIQUID WATER TO RAIN
! FORMULA FROM BEHENG (1994)
! USING NUMERICAL SIMULATION OF STOCHASTIC COLLECTION EQUATION
! AND INITIAL CLOUD DROPLET SIZE DISTRIBUTION SPECIFIED
! AS A GAMMA DISTRIBUTION

! USE MINIMUM VALUE OF 1.E-6 TO PREVENT FLOATING POINT ERROR

         IF (mw_qc3d(islot,K).GE.1.E-6) THEN

! HM ADD 12/13/06, REPLACE WITH NEWER FORMULA
! FROM KHAIROUTDINOV AND KOGAN 2000, MWR

                mw_prc(islot,K)=1350.*mw_qc3d(islot,K)**2.47*  &
           (mw_nc3d(islot,K)/1.e6*mw_rho(islot,K))**(-1.79)

! note: nprc1 is change in Nr,
! nprc is change in Nc

        mw_nprc1(islot,K) = mw_prc(islot,K)/CONS29
        mw_nprc(islot,K) = mw_prc(islot,K)/(mw_qc3d(islot,K)/mw_nc3d(islot,K))

! hm bug fix 3/20/12
                mw_nprc(islot,K) = MIN(mw_nprc(islot,K),mw_nc3d(islot,K)/DT)
                mw_nprc1(islot,K) = MIN(mw_nprc1(islot,K),mw_nprc(islot,K))

         END IF

!.......................................................................
! SELF-COLLECTION OF DROPLET NOT INCLUDED IN KK2000 SCHEME

! SNOW AGGREGATION FROM PASSARELLI, 1978, USED BY REISNER, 1998
! THIS IS HARD-WIRED FOR BS = 0.4 FOR NOW

         IF (mw_qni3d(islot,K).GE.1.E-8) THEN
             mw_nsagg(islot,K) = CONS15*mw_asn(islot,K)*mw_rho(islot,K)**            &
            ((2.+BS)/3.)*mw_qni3d(islot,K)**((2.+BS)/3.)*                  &
            (mw_ns3d(islot,K)*mw_rho(islot,K))**((4.-BS)/3.)/                       &
            (mw_rho(islot,K))
         END IF

!.......................................................................
! ACCRETION OF CLOUD DROPLETS ONTO SNOW/GRAUPEL
! HERE USE CONTINUOUS COLLECTION EQUATION WITH
! SIMPLE GRAVITATIONAL COLLECTION KERNEL IGNORING

! SNOW

         IF (mw_qni3d(islot,K).GE.1.E-8 .AND. mw_qc3d(islot,K).GE.QSMALL) THEN

           mw_psacws(islot,K) = CONS13*mw_asn(islot,K)*mw_qc3d(islot,K)*mw_rho(islot,K)*               &
                  mw_n0s(islot,K)/                        &
                  mw_lams(islot,K)**(BS+3.)
           mw_npsacws(islot,K) = CONS13*mw_asn(islot,K)*mw_nc3d(islot,K)*mw_rho(islot,K)*              &
                  mw_n0s(islot,K)/                        &
                  mw_lams(islot,K)**(BS+3.)

         END IF

!............................................................................
! COLLECTION OF CLOUD WATER BY GRAUPEL

         IF (mw_qg3d(islot,K).GE.1.E-8 .AND. mw_qc3d(islot,K).GE.QSMALL) THEN

           mw_psacwg(islot,K) = CONS14*mw_agn(islot,K)*mw_qc3d(islot,K)*mw_rho(islot,K)*               &
                  mw_n0g(islot,K)/                        &
                  mw_lamg(islot,K)**(BG+3.)
           mw_npsacwg(islot,K) = CONS14*mw_agn(islot,K)*mw_nc3d(islot,K)*mw_rho(islot,K)*              &
                  mw_n0g(islot,K)/                        &
                  mw_lamg(islot,K)**(BG+3.)
	    END IF

!.......................................................................
! HM, ADD 12/13/06
! CLOUD ICE COLLECTING DROPLETS, ASSUME THAT CLOUD ICE MEAN DIAM > 100 MICRON
! BEFORE RIMING CAN OCCUR
! ASSUME THAT RIME COLLECTED ON CLOUD ICE DOES NOT LEAD
! TO HALLET-MOSSOP SPLINTERING

         IF (mw_qi3d(islot,K).GE.1.E-8 .AND. mw_qc3d(islot,K).GE.QSMALL) THEN

! PUT IN SIZE DEPENDENT COLLECTION EFFICIENCY BASED ON STOKES LAW
! FROM THOMPSON ET AL. 2004, MWR

            IF (1./mw_lami(islot,K).GE.100.E-6) THEN

           mw_psacwi(islot,K) = CONS16*mw_ain(islot,K)*mw_qc3d(islot,K)*mw_rho(islot,K)*               &
                  mw_n0i(islot,K)/                        &
                  mw_lami(islot,K)**(BI+3.)
           mw_npsacwi(islot,K) = CONS16*mw_ain(islot,K)*mw_nc3d(islot,K)*mw_rho(islot,K)*              &
                  mw_n0i(islot,K)/                        &
                  mw_lami(islot,K)**(BI+3.)
           END IF
         END IF

!.......................................................................
! ACCRETION OF RAIN WATER BY SNOW
! FORMULA FROM IKAWA AND SAITO, 1991, USED BY REISNER ET AL, 1998

         IF (mw_qr3d(islot,K).GE.1.E-8.AND.mw_qni3d(islot,K).GE.1.E-8) THEN

            UMS = mw_asn(islot,K)*CONS3/(mw_lams(islot,K)**BS)
            UMR = mw_arn(islot,K)*CONS4/(mw_lamr(islot,K)**BR)
            UNS = mw_asn(islot,K)*CONS5/mw_lams(islot,K)**BS
            UNR = mw_arn(islot,K)*CONS6/mw_lamr(islot,K)**BR

! SET REASLISTIC LIMITS ON FALLSPEEDS

! bug fix, 10/08/09
            dum=(rhosu/mw_rho(islot,k))**0.54
            UMS=MIN(UMS,1.2*dum)
            UNS=MIN(UNS,1.2*dum)
            UMR=MIN(UMR,9.1*dum)
            UNR=MIN(UNR,9.1*dum)

            mw_pracs(islot,K) = CONS41*(((1.2*UMR-0.95*UMS)**2+                   &
                  0.08*UMS*UMR)**0.5*mw_rho(islot,K)*                      &
                  mw_n0rr(islot,K)*mw_n0s(islot,K)/mw_lamr(islot,K)**3*                              &
                  (5./(mw_lamr(islot,K)**3*mw_lams(islot,K))+                    &
                  2./(mw_lamr(islot,K)**2*mw_lams(islot,K)**2)+                  &				 
                  0.5/(mw_lamr(islot,k)*mw_lams(islot,k)**3)))

            mw_npracs(islot,K) = CONS32*mw_rho(islot,K)*(1.7*(UNR-UNS)**2+            &
                0.3*UNR*UNS)**0.5*mw_n0rr(islot,K)*mw_n0s(islot,K)*              &
                (1./(mw_lamr(islot,K)**3*mw_lams(islot,K))+                      &
                 1./(mw_lamr(islot,K)**2*mw_lams(islot,K)**2)+                   &
                 1./(mw_lamr(islot,K)*mw_lams(islot,K)**3))

! MAKE SURE PRACS DOESN'T EXCEED TOTAL RAIN MIXING RATIO
! AS THIS MAY OTHERWISE RESULT IN TOO MUCH TRANSFER OF WATER DURING
! RIME-SPLINTERING

            mw_pracs(islot,K) = MIN(mw_pracs(islot,K),mw_qr3d(islot,K)/DT)

! COLLECTION OF SNOW BY RAIN - NEEDED FOR GRAUPEL CONVERSION CALCULATIONS
! ONLY CALCULATE IF SNOW AND RAIN MIXING RATIOS EXCEED 0.1 G/KG

! HM MODIFY FOR WRFV3.1
!            IF (IHAIL.EQ.0) THEN
            IF (mw_qni3d(islot,K).GE.0.1E-3.AND.mw_qr3d(islot,K).GE.0.1E-3) THEN
            mw_psacr(islot,K) = CONS31*(((1.2*UMR-0.95*UMS)**2+              &
                  0.08*UMS*UMR)**0.5*mw_rho(islot,K)*                     &
                 mw_n0rr(islot,K)*mw_n0s(islot,K)/mw_lams(islot,K)**3*                               &
                  (5./(mw_lams(islot,K)**3*mw_lamr(islot,K))+                    &
                  2./(mw_lams(islot,K)**2*mw_lamr(islot,K)**2)+                  &
                  0.5/(mw_lams(islot,K)*mw_lamr(islot,K)**3)))            
            END IF
!            END IF

         END IF

!.......................................................................

! COLLECTION OF RAINWATER BY GRAUPEL, FROM IKAWA AND SAITO 1990, 
! USED BY REISNER ET AL 1998
         IF (mw_qr3d(islot,K).GE.1.E-8.AND.mw_qg3d(islot,K).GE.1.E-8) THEN

            UMG = mw_agn(islot,K)*CONS7/(mw_lamg(islot,K)**BG)
            UMR = mw_arn(islot,K)*CONS4/(mw_lamr(islot,K)**BR)
            UNG = mw_agn(islot,K)*CONS8/mw_lamg(islot,K)**BG
            UNR = mw_arn(islot,K)*CONS6/mw_lamr(islot,K)**BR

! SET REASLISTIC LIMITS ON FALLSPEEDS
! bug fix, 10/08/09
            dum=(rhosu/mw_rho(islot,k))**0.54
            UMG=MIN(UMG,20.*dum)
            UNG=MIN(UNG,20.*dum)
            UMR=MIN(UMR,9.1*dum)
            UNR=MIN(UNR,9.1*dum)

            mw_pracg(islot,K) = CONS41*(((1.2*UMR-0.95*UMG)**2+                   &
                  0.08*UMG*UMR)**0.5*mw_rho(islot,K)*                      &
                  mw_n0rr(islot,K)*mw_n0g(islot,K)/mw_lamr(islot,K)**3*                              &
                  (5./(mw_lamr(islot,K)**3*mw_lamg(islot,K))+                    &
                  2./(mw_lamr(islot,K)**2*mw_lamg(islot,K)**2)+				   &
				  0.5/(mw_lamr(islot,k)*mw_lamg(islot,k)**3)))

            mw_npracg(islot,K) = CONS32*mw_rho(islot,K)*(1.7*(UNR-UNG)**2+            &
                0.3*UNR*UNG)**0.5*mw_n0rr(islot,K)*mw_n0g(islot,K)*              &
                (1./(mw_lamr(islot,K)**3*mw_lamg(islot,K))+                      &
                 1./(mw_lamr(islot,K)**2*mw_lamg(islot,K)**2)+                   &
                 1./(mw_lamr(islot,K)*mw_lamg(islot,K)**3))

! MAKE SURE PRACG DOESN'T EXCEED TOTAL RAIN MIXING RATIO
! AS THIS MAY OTHERWISE RESULT IN TOO MUCH TRANSFER OF WATER DURING
! RIME-SPLINTERING

            mw_pracg(islot,K) = MIN(mw_pracg(islot,K),mw_qr3d(islot,K)/DT)

	    END IF

!.......................................................................
! RIME-SPLINTERING - SNOW
! HALLET-MOSSOP (1974)
! NUMBER OF SPLINTERS FORMED IS BASED ON MASS OF RIMED WATER

! DUM1 = MASS OF INDIVIDUAL SPLINTERS

! HM ADD THRESHOLD SNOW AND DROPLET MIXING RATIO FOR RIME-SPLINTERING
! TO LIMIT RIME-SPLINTERING IN STRATIFORM CLOUDS
! THESE THRESHOLDS CORRESPOND WITH GRAUPEL THRESHOLDS IN RH 1984

!v1.4
         IF (mw_qni3d(islot,K).GE.0.1E-3) THEN
         IF (mw_qc3d(islot,K).GE.0.5E-3.OR.mw_qr3d(islot,K).GE.0.1E-3) THEN
         IF (mw_psacws(islot,K).GT.0..OR.mw_pracs(islot,K).GT.0.) THEN
            IF (mw_t3d(islot,K).LT.270.16 .AND. mw_t3d(islot,K).GT.265.16) THEN

               IF (mw_t3d(islot,K).GT.270.16) THEN
                  FMULT = 0.
               ELSE IF (mw_t3d(islot,K).LE.270.16.AND.mw_t3d(islot,K).GT.268.16)  THEN
                  FMULT = (270.16-mw_t3d(islot,K))/2.
               ELSE IF (mw_t3d(islot,K).GE.265.16.AND.mw_t3d(islot,K).LE.268.16)   THEN
                  FMULT = (mw_t3d(islot,K)-265.16)/3.
               ELSE IF (mw_t3d(islot,K).LT.265.16) THEN
                  FMULT = 0.
               END IF

! 1000 IS TO CONVERT FROM KG TO G

! SPLINTERING FROM DROPLETS ACCRETED ONTO SNOW

               IF (mw_psacws(islot,K).GT.0.) THEN
                  mw_nmults(islot,K) = 35.E4*mw_psacws(islot,K)*FMULT*1000.
                  mw_qmults(islot,K) = mw_nmults(islot,K)*MMULT

! CONSTRAIN SO THAT TRANSFER OF MASS FROM SNOW TO ICE CANNOT BE MORE MASS
! THAN WAS RIMED ONTO SNOW

                  mw_qmults(islot,K) = MIN(mw_qmults(islot,K),mw_psacws(islot,K))
                  mw_psacws(islot,K) = mw_psacws(islot,K)-mw_qmults(islot,K)

               END IF

! RIMING AND SPLINTERING FROM ACCRETED RAINDROPS

               IF (mw_pracs(islot,K).GT.0.) THEN
                   mw_nmultr(islot,K) = 35.E4*mw_pracs(islot,K)*FMULT*1000.
                   mw_qmultr(islot,K) = mw_nmultr(islot,K)*MMULT

! CONSTRAIN SO THAT TRANSFER OF MASS FROM SNOW TO ICE CANNOT BE MORE MASS
! THAN WAS RIMED ONTO SNOW

                   mw_qmultr(islot,K) = MIN(mw_qmultr(islot,K),mw_pracs(islot,K))

                   mw_pracs(islot,K) = mw_pracs(islot,K)-mw_qmultr(islot,K)

               END IF

            END IF
         END IF
         END IF
         END IF

!.......................................................................
! RIME-SPLINTERING - GRAUPEL 
! HALLET-MOSSOP (1974)
! NUMBER OF SPLINTERS FORMED IS BASED ON MASS OF RIMED WATER

! DUM1 = MASS OF INDIVIDUAL SPLINTERS

! HM ADD THRESHOLD SNOW MIXING RATIO FOR RIME-SPLINTERING
! TO LIMIT RIME-SPLINTERING IN STRATIFORM CLOUDS

!         IF (IHAIL.EQ.0) THEN
! v1.4
         IF (mw_qg3d(islot,K).GE.0.1E-3) THEN
         IF (mw_qc3d(islot,K).GE.0.5E-3.OR.mw_qr3d(islot,K).GE.0.1E-3) THEN
         IF (mw_psacwg(islot,K).GT.0..OR.mw_pracg(islot,K).GT.0.) THEN
            IF (mw_t3d(islot,K).LT.270.16 .AND. mw_t3d(islot,K).GT.265.16) THEN

               IF (mw_t3d(islot,K).GT.270.16) THEN
                  FMULT = 0.
               ELSE IF (mw_t3d(islot,K).LE.270.16.AND.mw_t3d(islot,K).GT.268.16)  THEN
                  FMULT = (270.16-mw_t3d(islot,K))/2.
               ELSE IF (mw_t3d(islot,K).GE.265.16.AND.mw_t3d(islot,K).LE.268.16)   THEN
                  FMULT = (mw_t3d(islot,K)-265.16)/3.
               ELSE IF (mw_t3d(islot,K).LT.265.16) THEN
                  FMULT = 0.
               END IF

! 1000 IS TO CONVERT FROM KG TO G

! SPLINTERING FROM DROPLETS ACCRETED ONTO GRAUPEL

               IF (mw_psacwg(islot,K).GT.0.) THEN
                  mw_nmultg(islot,K) = 35.E4*mw_psacwg(islot,K)*FMULT*1000.
                  mw_qmultg(islot,K) = mw_nmultg(islot,K)*MMULT

! CONSTRAIN SO THAT TRANSFER OF MASS FROM GRAUPEL TO ICE CANNOT BE MORE MASS
! THAN WAS RIMED ONTO GRAUPEL

                  mw_qmultg(islot,K) = MIN(mw_qmultg(islot,K),mw_psacwg(islot,K))
                  mw_psacwg(islot,K) = mw_psacwg(islot,K)-mw_qmultg(islot,K)

               END IF

! RIMING AND SPLINTERING FROM ACCRETED RAINDROPS

               IF (mw_pracg(islot,K).GT.0.) THEN
                   mw_nmultrg(islot,K) = 35.E4*mw_pracg(islot,K)*FMULT*1000.
                   mw_qmultrg(islot,K) = mw_nmultrg(islot,K)*MMULT

! CONSTRAIN SO THAT TRANSFER OF MASS FROM GRAUPEL TO ICE CANNOT BE MORE MASS
! THAN WAS RIMED ONTO GRAUPEL

                   mw_qmultrg(islot,K) = MIN(mw_qmultrg(islot,K),mw_pracg(islot,K))
                   mw_pracg(islot,K) = mw_pracg(islot,K)-mw_qmultrg(islot,K)

               END IF
               END IF
               END IF
            END IF
            END IF
!         END IF

!........................................................................
! CONVERSION OF RIMED CLOUD WATER ONTO SNOW TO GRAUPEL/HAIL

!           IF (IHAIL.EQ.0) THEN
	   IF (mw_psacws(islot,K).GT.0.) THEN
! ONLY ALLOW CONVERSION IF QNI > 0.1 AND QC > 0.5 G/KG FOLLOWING RUTLEDGE AND HOBBS (1984)
              IF (mw_qni3d(islot,K).GE.0.1E-3.AND.mw_qc3d(islot,K).GE.0.5E-3) THEN

! PORTION OF RIMING CONVERTED TO GRAUPEL (REISNER ET AL. 1998, ORIGINALLY IS1991)
	     mw_pgsacw(islot,K) = MIN(mw_psacws(islot,K),CONS17*DT*mw_n0s(islot,K)*mw_qc3d(islot,K)*mw_qc3d(islot,K)* &
                          mw_asn(islot,K)*mw_asn(islot,K)/ &
                           (mw_rho(islot,K)*mw_lams(islot,K)**(2.*BS+2.))) 

! MIX RAT CONVERTED INTO GRAUPEL AS EMBRYO (REISNER ET AL. 1998, ORIG M1990)
	     DUM = MAX(RHOSN/(RHOG-RHOSN)*mw_pgsacw(islot,K),0.) 

! NUMBER CONCENTRAITON OF EMBRYO GRAUPEL FROM RIMING OF SNOW
	     mw_nscng(islot,K) = DUM/MG0*mw_rho(islot,K)
! LIMIT MAX NUMBER CONVERTED TO SNOW NUMBER
             mw_nscng(islot,K) = MIN(mw_nscng(islot,K),mw_ns3d(islot,K)/DT)

! PORTION OF RIMING LEFT FOR SNOW
             mw_psacws(islot,K) = mw_psacws(islot,K) - mw_pgsacw(islot,K)
             END IF
	   END IF

! CONVERSION OF RIMED RAINWATER ONTO SNOW CONVERTED TO GRAUPEL

	   IF (mw_pracs(islot,K).GT.0.) THEN
! ONLY ALLOW CONVERSION IF QNI > 0.1 AND QR > 0.1 G/KG FOLLOWING RUTLEDGE AND HOBBS (1984)
              IF (mw_qni3d(islot,K).GE.0.1E-3.AND.mw_qr3d(islot,K).GE.0.1E-3) THEN
! PORTION OF COLLECTED RAINWATER CONVERTED TO GRAUPEL (REISNER ET AL. 1998)
	      DUM = CONS18*(4./mw_lams(islot,K))**3*(4./mw_lams(islot,K))**3 &    
                   /(CONS18*(4./mw_lams(islot,K))**3*(4./mw_lams(islot,K))**3+ &  
                   CONS19*(4./mw_lamr(islot,K))**3*(4./mw_lamr(islot,K))**3)
              DUM=MIN(DUM,1.)
              DUM=MAX(DUM,0.)
	      mw_pgracs(islot,K) = (1.-DUM)*mw_pracs(islot,K)
            mw_ngracs(islot,K) = (1.-DUM)*mw_npracs(islot,K)
! LIMIT MAX NUMBER CONVERTED TO MIN OF EITHER RAIN OR SNOW NUMBER CONCENTRATION
            mw_ngracs(islot,K) = MIN(mw_ngracs(islot,K),mw_nr3d(islot,K)/DT)
            mw_ngracs(islot,K) = MIN(mw_ngracs(islot,K),mw_ns3d(islot,K)/DT)

! AMOUNT LEFT FOR SNOW PRODUCTION
            mw_pracs(islot,K) = mw_pracs(islot,K) - mw_pgracs(islot,K)
            mw_npracs(islot,K) = mw_npracs(islot,K) - mw_ngracs(islot,K)
! CONVERSION TO GRAUPEL DUE TO COLLECTION OF SNOW BY RAIN
            mw_psacr(islot,K)=mw_psacr(islot,K)*(1.-DUM)
            END IF
	   END IF
!           END IF

!.......................................................................
! FREEZING OF RAIN DROPS
! FREEZING ALLOWED BELOW -4 C

         IF (mw_t3d(islot,K).LT.269.15.AND.mw_qr3d(islot,K).GE.QSMALL) THEN

! IMMERSION FREEZING (BIGG 1953)
!            MNUCCR(K) = CONS20*NR3D(K)*EXP(AIMM*(273.15-T3D(K)))/LAMR(K)**3 &
!                 /LAMR(K)**3

!            NNUCCR(K) = PI*NR3D(K)*BIMM*EXP(AIMM*(273.15-T3D(K)))/LAMR(K)**3

! hm fix 7/15/13 for consistency w/ original formula
            mw_mnuccr(islot,K) = CONS20*mw_nr3d(islot,K)*(EXP(AIMM*(273.15-mw_t3d(islot,K)))-1.)/mw_lamr(islot,K)**3 &
                 /mw_lamr(islot,K)**3

            mw_nnuccr(islot,K) = PI*mw_nr3d(islot,K)*BIMM*(EXP(AIMM*(273.15-mw_t3d(islot,K)))-1.)/mw_lamr(islot,K)**3

! PREVENT DIVERGENCE BETWEEN MIXING RATIO AND NUMBER CONC
            mw_nnuccr(islot,K) = MIN(mw_nnuccr(islot,K),mw_nr3d(islot,K)/DT)

         END IF

!.......................................................................
! ACCRETION OF CLOUD LIQUID WATER BY RAIN
! CONTINUOUS COLLECTION EQUATION WITH
! GRAVITATIONAL COLLECTION KERNEL, DROPLET FALL SPEED NEGLECTED

         IF (mw_qr3d(islot,K).GE.1.E-8 .AND. mw_qc3d(islot,K).GE.1.E-8) THEN

! 12/13/06 HM ADD, REPLACE WITH NEWER FORMULA FROM
! KHAIROUTDINOV AND KOGAN 2000, MWR

           DUM=(mw_qc3d(islot,K)*mw_qr3d(islot,K))
           mw_pra(islot,K) = 67.*(DUM)**1.15
           mw_npra(islot,K) = mw_pra(islot,K)/(mw_qc3d(islot,K)/mw_nc3d(islot,K))

         END IF
!.......................................................................
! SELF-COLLECTION OF RAIN DROPS
! FROM BEHENG(1994)
! FROM NUMERICAL SIMULATION OF THE STOCHASTIC COLLECTION EQUATION
! AS DESCRINED ABOVE FOR AUTOCONVERSION

         IF (mw_qr3d(islot,K).GE.1.E-8) THEN
! include breakup add 10/09/09
            dum1=300.e-6
            if (1./mw_lamr(islot,k).lt.dum1) then
            dum=1.
            else if (1./mw_lamr(islot,k).ge.dum1) then
            dum=2.-exp(2300.*(1./mw_lamr(islot,k)-dum1))
            end if
!            NRAGG(K) = -8.*NR3D(K)*QR3D(K)*RHO(K)
            mw_nragg(islot,K) = -5.78*dum*mw_nr3d(islot,K)*mw_qr3d(islot,K)*mw_rho(islot,K)
         END IF

!.......................................................................
! AUTOCONVERSION OF CLOUD ICE TO SNOW
! FOLLOWING HARRINGTON ET AL. (1995) WITH MODIFICATION
! HERE IT IS ASSUMED THAT AUTOCONVERSION CAN ONLY OCCUR WHEN THE
! ICE IS GROWING, I.E. IN CONDITIONS OF ICE SUPERSATURATION

         IF (mw_qi3d(islot,K).GE.1.E-8 .AND.mw_qvqvsi(islot,K).GE.1.) THEN

!           COFFI = 2./LAMI(K)
!           IF (COFFI.GE.DCS) THEN
              mw_nprci(islot,K) = CONS21*(mw_qv3d(islot,K)-mw_qvi(islot,K))*mw_rho(islot,K)                         &
                *mw_n0i(islot,K)*EXP(-mw_lami(islot,K)*DCS)*mw_dv(islot,K)/mw_abi(islot,K)
              mw_prci(islot,K) = CONS22*mw_nprci(islot,K)
              mw_nprci(islot,K) = MIN(mw_nprci(islot,K),mw_ni3d(islot,K)/DT)

!           END IF
         END IF

!.......................................................................
! ACCRETION OF CLOUD ICE BY SNOW
! FOR THIS CALCULATION, IT IS ASSUMED THAT THE VS >> VI
! AND DS >> DI FOR CONTINUOUS COLLECTION

         IF (mw_qni3d(islot,K).GE.1.E-8 .AND. mw_qi3d(islot,K).GE.QSMALL) THEN
            mw_prai(islot,K) = CONS23*mw_asn(islot,K)*mw_qi3d(islot,K)*mw_rho(islot,K)*mw_n0s(islot,K)/     &
                     mw_lams(islot,K)**(BS+3.)
            mw_nprai(islot,K) = CONS23*mw_asn(islot,K)*mw_ni3d(islot,K)*                                       &
                  mw_rho(islot,K)*mw_n0s(islot,K)/                                 &
                  mw_lams(islot,K)**(BS+3.)
            mw_nprai(islot,K)=MIN(mw_nprai(islot,K),mw_ni3d(islot,K)/DT)
         END IF

!.......................................................................
! HM, ADD 12/13/06, COLLISION OF RAIN AND ICE TO PRODUCE SNOW OR GRAUPEL
! FOLLOWS REISNER ET AL. 1998
! ASSUMED FALLSPEED AND SIZE OF ICE CRYSTAL << THAN FOR RAIN

         IF (mw_qr3d(islot,K).GE.1.E-8.AND.mw_qi3d(islot,K).GE.1.E-8.AND.mw_t3d(islot,K).LE.273.15) THEN

! ALLOW GRAUPEL FORMATION FROM RAIN-ICE COLLISIONS ONLY IF RAIN MIXING RATIO > 0.1 G/KG,
! OTHERWISE ADD TO SNOW

            IF (mw_qr3d(islot,K).GE.0.1E-3) THEN
            mw_niacr(islot,K)=CONS24*mw_ni3d(islot,K)*mw_n0rr(islot,K)*mw_arn(islot,K) &
                /mw_lamr(islot,K)**(BR+3.)*mw_rho(islot,K)
            mw_piacr(islot,K)=CONS25*mw_ni3d(islot,K)*mw_n0rr(islot,K)*mw_arn(islot,K) &
                /mw_lamr(islot,K)**(BR+3.)/mw_lamr(islot,K)**3*mw_rho(islot,K)
            mw_praci(islot,K)=CONS24*mw_qi3d(islot,K)*mw_n0rr(islot,K)*mw_arn(islot,K)/ &
                mw_lamr(islot,K)**(BR+3.)*mw_rho(islot,K)
            mw_niacr(islot,K)=MIN(mw_niacr(islot,K),mw_nr3d(islot,K)/DT)
            mw_niacr(islot,K)=MIN(mw_niacr(islot,K),mw_ni3d(islot,K)/DT)
            ELSE 
            mw_niacrs(islot,K)=CONS24*mw_ni3d(islot,K)*mw_n0rr(islot,K)*mw_arn(islot,K) &
                /mw_lamr(islot,K)**(BR+3.)*mw_rho(islot,K)
            mw_piacrs(islot,K)=CONS25*mw_ni3d(islot,K)*mw_n0rr(islot,K)*mw_arn(islot,K) &
                /mw_lamr(islot,K)**(BR+3.)/mw_lamr(islot,K)**3*mw_rho(islot,K)
            mw_pracis(islot,K)=CONS24*mw_qi3d(islot,K)*mw_n0rr(islot,K)*mw_arn(islot,K)/ &
                mw_lamr(islot,K)**(BR+3.)*mw_rho(islot,K)
            mw_niacrs(islot,K)=MIN(mw_niacrs(islot,K),mw_nr3d(islot,K)/DT)
            mw_niacrs(islot,K)=MIN(mw_niacrs(islot,K),mw_ni3d(islot,K)/DT)
            END IF
         END IF

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
! NUCLEATION OF CLOUD ICE FROM HOMOGENEOUS AND HETEROGENEOUS FREEZING ON AEROSOL

         IF (INUC.EQ.0) THEN

! add threshold according to Greg Thomspon

         if ((mw_qvqvs(islot,K).GE.0.999.and.mw_t3d(islot,K).le.265.15).or. &
              mw_qvqvsi(islot,K).ge.1.08) then

! hm, modify dec. 5, 2006, replace with cooper curve
      kc2 = 0.005*exp(0.304*(273.15-mw_t3d(islot,K)))*1000. ! convert from L-1 to m-3
! limit to 500 L-1
      kc2 = min(kc2,500.e3)
      kc2=MAX(kc2/mw_rho(islot,k),0.)  ! convert to kg-1

          IF (KC2.GT.mw_ni3d(islot,K)+mw_ns3d(islot,K)+mw_ng3d(islot,K)) THEN
             mw_nnuccd(islot,K) = (KC2-mw_ni3d(islot,K)-mw_ns3d(islot,K)-mw_ng3d(islot,K))/DT
             mw_mnuccd(islot,K) = mw_nnuccd(islot,K)*MI0
          END IF

          END IF

          ELSE IF (INUC.EQ.1) THEN

          IF (mw_t3d(islot,K).LT.273.15.AND.mw_qvqvsi(islot,K).GT.1.) THEN

             KC2 = 0.16*1000./mw_rho(islot,K)  ! CONVERT FROM L-1 TO KG-1
          IF (KC2.GT.mw_ni3d(islot,K)+mw_ns3d(islot,K)+mw_ng3d(islot,K)) THEN
             mw_nnuccd(islot,K) = (KC2-mw_ni3d(islot,K)-mw_ns3d(islot,K)-mw_ng3d(islot,K))/DT
             mw_mnuccd(islot,K) = mw_nnuccd(islot,K)*MI0
          END IF
          END IF

         END IF

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC

 101      CONTINUE

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
! CALCULATE EVAP/SUB/DEP TERMS FOR QI,QNI,QR

! NO VENTILATION FOR CLOUD ICE

        IF (mw_qi3d(islot,K).GE.QSMALL) THEN

         EPSI = 2.*PI*mw_n0i(islot,K)*mw_rho(islot,K)*mw_dv(islot,K)/(mw_lami(islot,K)*mw_lami(islot,K))

      ELSE
         EPSI = 0.
      END IF

      IF (mw_qni3d(islot,K).GE.QSMALL) THEN
        EPSS = 2.*PI*mw_n0s(islot,K)*mw_rho(islot,K)*mw_dv(islot,K)*                            &
                   (F1S/(mw_lams(islot,K)*mw_lams(islot,K))+                       &
                    F2S*(mw_asn(islot,K)*mw_rho(islot,K)/mw_mu(islot,K))**0.5*                      &
                    mw_sc(islot,K)**(1./3.)*CONS10/                   &
               (mw_lams(islot,K)**CONS35))
      ELSE
      EPSS = 0.
      END IF

      IF (mw_qg3d(islot,K).GE.QSMALL) THEN
        EPSG = 2.*PI*mw_n0g(islot,K)*mw_rho(islot,K)*mw_dv(islot,K)*                                &
                   (F1S/(mw_lamg(islot,K)*mw_lamg(islot,K))+                               &
                    F2S*(mw_agn(islot,K)*mw_rho(islot,K)/mw_mu(islot,K))**0.5*                      &
                    mw_sc(islot,K)**(1./3.)*CONS11/                   &
               (mw_lamg(islot,K)**CONS36))


      ELSE
      EPSG = 0.
      END IF

      IF (mw_qr3d(islot,K).GE.QSMALL) THEN
        EPSR = 2.*PI*mw_n0rr(islot,K)*mw_rho(islot,K)*mw_dv(islot,K)*                           &
                   (F1R/(mw_lamr(islot,K)*mw_lamr(islot,K))+                       &
                    F2R*(mw_arn(islot,K)*mw_rho(islot,K)/mw_mu(islot,K))**0.5*                      &
                    mw_sc(islot,K)**(1./3.)*CONS9/                   &
                (mw_lamr(islot,K)**CONS34))
      ELSE
      EPSR = 0.
      END IF

! ONLY INCLUDE REGION OF ICE SIZE DIST < DCS
! DUM IS FRACTION OF D*N(D) < DCS

! LOGIC BELOW FOLLOWS THAT OF HARRINGTON ET AL. 1995 (JAS)
              IF (mw_qi3d(islot,K).GE.QSMALL) THEN              
              DUM=(1.-EXP(-mw_lami(islot,K)*DCS)*(1.+mw_lami(islot,K)*DCS))
              mw_prd(islot,K) = EPSI*(mw_qv3d(islot,K)-mw_qvi(islot,K))/mw_abi(islot,K)*DUM
              ELSE
              DUM=0.
              END IF
! ADD DEPOSITION IN TAIL OF ICE SIZE DIST TO SNOW IF SNOW IS PRESENT
              IF (mw_qni3d(islot,K).GE.QSMALL) THEN
              mw_prds(islot,K) = EPSS*(mw_qv3d(islot,K)-mw_qvi(islot,K))/mw_abi(islot,K)+ &
                EPSI*(mw_qv3d(islot,K)-mw_qvi(islot,K))/mw_abi(islot,K)*(1.-DUM)
! OTHERWISE ADD TO CLOUD ICE
              ELSE
              mw_prd(islot,K) = mw_prd(islot,K)+EPSI*(mw_qv3d(islot,K)-mw_qvi(islot,K))/mw_abi(islot,K)*(1.-DUM)
              END IF
! VAPOR DPEOSITION ON GRAUPEL
              mw_prdg(islot,K) = EPSG*(mw_qv3d(islot,K)-mw_qvi(islot,K))/mw_abi(islot,K)

! NO CONDENSATION ONTO RAIN, ONLY EVAP

           IF (mw_qv3d(islot,K).LT.mw_qvs(islot,K)) THEN
              mw_pre(islot,K) = EPSR*(mw_qv3d(islot,K)-mw_qvs(islot,K))/mw_ab(islot,K)
              mw_pre(islot,K) = MIN(mw_pre(islot,K),0.)
           ELSE
              mw_pre(islot,K) = 0.
           END IF

! MAKE SURE NOT PUSHED INTO ICE SUPERSAT/SUBSAT
! FORMULA FROM REISNER 2 SCHEME

           DUM = (mw_qv3d(islot,K)-mw_qvi(islot,K))/DT

           FUDGEF = 0.9999
           SUM_DEP = mw_prd(islot,K)+mw_prds(islot,K)+mw_mnuccd(islot,K)+mw_prdg(islot,K)

           IF( (DUM.GT.0. .AND. SUM_DEP.GT.DUM*FUDGEF) .OR.                      &
               (DUM.LT.0. .AND. SUM_DEP.LT.DUM*FUDGEF) ) THEN
               mw_mnuccd(islot,K) = FUDGEF*mw_mnuccd(islot,K)*DUM/SUM_DEP
               mw_prd(islot,K) = FUDGEF*mw_prd(islot,K)*DUM/SUM_DEP
               mw_prds(islot,K) = FUDGEF*mw_prds(islot,K)*DUM/SUM_DEP
	       mw_prdg(islot,K) = FUDGEF*mw_prdg(islot,K)*DUM/SUM_DEP
           ENDIF

! IF CLOUD ICE/SNOW/GRAUPEL VAP DEPOSITION IS NEG, THEN ASSIGN TO SUBLIMATION PROCESSES

           IF (mw_prd(islot,K).LT.0.) THEN
              mw_eprd(islot,K)=mw_prd(islot,K)
              mw_prd(islot,K)=0.
           END IF
           IF (mw_prds(islot,K).LT.0.) THEN
              mw_eprds(islot,K)=mw_prds(islot,K)
              mw_prds(islot,K)=0.
           END IF
           IF (mw_prdg(islot,K).LT.0.) THEN
              mw_eprdg(islot,K)=mw_prdg(islot,K)
              mw_prdg(islot,K)=0.
           END IF

!.......................................................................
!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC

! CONSERVATION OF WATER
! THIS IS ADOPTED LOOSELY FROM MM5 RESINER CODE. HOWEVER, HERE WE
! ONLY ADJUST PROCESSES THAT ARE NEGATIVE, RATHER THAN ALL PROCESSES.

! IF MIXING RATIOS LESS THAN QSMALL, THEN NO DEPLETION OF WATER
! THROUGH MICROPHYSICAL PROCESSES, SKIP CONSERVATION

! NOTE: CONSERVATION CHECK NOT APPLIED TO NUMBER CONCENTRATION SPECIES. ADDITIONAL CATCH
! BELOW WILL PREVENT NEGATIVE NUMBER CONCENTRATION
! FOR EACH MICROPHYSICAL PROCESS WHICH PROVIDES A SOURCE FOR NUMBER, THERE IS A CHECK
! TO MAKE SURE THAT CAN'T EXCEED TOTAL NUMBER OF DEPLETED SPECIES WITH THE TIME
! STEP

!****SENSITIVITY - NO ICE

      IF (ILIQ.EQ.1) THEN
      mw_mnuccc(islot,K)=0.
      mw_nnuccc(islot,K)=0.
      mw_mnuccr(islot,K)=0.
      mw_nnuccr(islot,K)=0.
      mw_mnuccd(islot,K)=0.
      mw_nnuccd(islot,K)=0.
      END IF

! ****SENSITIVITY - NO GRAUPEL
      IF (IGRAUP.EQ.1) THEN
            mw_pracg(islot,K) = 0.
            mw_psacr(islot,K) = 0.
	    mw_psacwg(islot,K) = 0.
	    mw_prdg(islot,K) = 0.
	    mw_eprdg(islot,K) = 0.
            mw_evpmg(islot,K) = 0.
            mw_pgmlt(islot,K) = 0.
	    mw_npracg(islot,K) = 0.
	    mw_npsacwg(islot,K) = 0.
	    mw_nscng(islot,K) = 0.
 	    mw_ngracs(islot,K) = 0.
	    mw_nsubg(islot,K) = 0.
	    mw_ngmltg(islot,K) = 0.
            mw_ngmltr(islot,K) = 0.
! fix 053011
            mw_piacrs(islot,K)=mw_piacrs(islot,K)+mw_piacr(islot,K)
            mw_piacr(islot,K) = 0.
! fix 070713
	    mw_pracis(islot,K)=mw_pracis(islot,K)+mw_praci(islot,K)
	    mw_praci(islot,K) = 0.
	    mw_psacws(islot,K)=mw_psacws(islot,K)+mw_pgsacw(islot,K)
	    mw_pgsacw(islot,K) = 0.
	    mw_pracs(islot,K)=mw_pracs(islot,K)+mw_pgracs(islot,K)
	    mw_pgracs(islot,K) = 0.
       END IF

! CONSERVATION OF QC

      DUM = (mw_prc(islot,K)+mw_pra(islot,K)+mw_mnuccc(islot,K)+mw_psacws(islot,K)+mw_psacwi(islot,K)+mw_qmults(islot,K)+ &
         mw_psacwg(islot,K)+mw_pgsacw(islot,K)+mw_qmultg(islot,K))*DT

      IF (DUM.GT.mw_qc3d(islot,K).AND.mw_qc3d(islot,K).GE.QSMALL) THEN
        RATIO = mw_qc3d(islot,K)/DUM

        mw_prc(islot,K) = mw_prc(islot,K)*RATIO
        mw_pra(islot,K) = mw_pra(islot,K)*RATIO
        mw_mnuccc(islot,K) = mw_mnuccc(islot,K)*RATIO
        mw_psacws(islot,K) = mw_psacws(islot,K)*RATIO
        mw_psacwi(islot,K) = mw_psacwi(islot,K)*RATIO
        mw_qmults(islot,K) = mw_qmults(islot,K)*RATIO
        mw_qmultg(islot,K) = mw_qmultg(islot,K)*RATIO
        mw_psacwg(islot,K) = mw_psacwg(islot,K)*RATIO
	mw_pgsacw(islot,K) = mw_pgsacw(islot,K)*RATIO
        END IF
 
! CONSERVATION OF QI

      DUM = (-mw_prd(islot,K)-mw_mnuccc(islot,K)+mw_prci(islot,K)+mw_prai(islot,K)-mw_qmults(islot,K)-mw_qmultg(islot,K)- &
         mw_qmultr(islot,K)-mw_qmultrg(islot,K) &
                -mw_mnuccd(islot,K)+mw_praci(islot,K)+mw_pracis(islot,K)-mw_eprd(islot,K)-mw_psacwi(islot,K))*DT

      IF (DUM.GT.mw_qi3d(islot,K).AND.mw_qi3d(islot,K).GE.QSMALL) THEN

        RATIO = (mw_qi3d(islot,K)/DT+mw_prd(islot,K)+mw_mnuccc(islot,K)+mw_qmults(islot,K)+mw_qmultg(islot,K)+mw_qmultr(islot,K)+ &
           mw_qmultrg(islot,K)+ &
                     mw_mnuccd(islot,K)+mw_psacwi(islot,K))/ &
                      (mw_prci(islot,K)+mw_prai(islot,K)+mw_praci(islot,K)+mw_pracis(islot,K)-mw_eprd(islot,K))

        mw_prci(islot,K) = mw_prci(islot,K)*RATIO
        mw_prai(islot,K) = mw_prai(islot,K)*RATIO
        mw_praci(islot,K) = mw_praci(islot,K)*RATIO
        mw_pracis(islot,K) = mw_pracis(islot,K)*RATIO
        mw_eprd(islot,K) = mw_eprd(islot,K)*RATIO

        END IF

! CONSERVATION OF QR

      DUM=((mw_pracs(islot,K)-mw_pre(islot,K))+(mw_qmultr(islot,K)+mw_qmultrg(islot,K)-mw_prc(islot,K))+(mw_mnuccr(islot,K)- &
         mw_pra(islot,K))+ &
             mw_piacr(islot,K)+mw_piacrs(islot,K)+mw_pgracs(islot,K)+mw_pracg(islot,K))*DT

      IF (DUM.GT.mw_qr3d(islot,K).AND.mw_qr3d(islot,K).GE.QSMALL) THEN

        RATIO = (mw_qr3d(islot,K)/DT+mw_prc(islot,K)+mw_pra(islot,K))/ &
             (-mw_pre(islot,K)+mw_qmultr(islot,K)+mw_qmultrg(islot,K)+mw_pracs(islot,K)+mw_mnuccr(islot,K)+mw_piacr(islot,K)+ &
                mw_piacrs(islot,K)+mw_pgracs(islot,K)+mw_pracg(islot,K))

        mw_pre(islot,K) = mw_pre(islot,K)*RATIO
        mw_pracs(islot,K) = mw_pracs(islot,K)*RATIO
        mw_qmultr(islot,K) = mw_qmultr(islot,K)*RATIO
        mw_qmultrg(islot,K) = mw_qmultrg(islot,K)*RATIO
        mw_mnuccr(islot,K) = mw_mnuccr(islot,K)*RATIO
        mw_piacr(islot,K) = mw_piacr(islot,K)*RATIO
        mw_piacrs(islot,K) = mw_piacrs(islot,K)*RATIO
        mw_pgracs(islot,K) = mw_pgracs(islot,K)*RATIO
        mw_pracg(islot,K) = mw_pracg(islot,K)*RATIO

        END IF

! CONSERVATION OF QNI
! CONSERVATION FOR GRAUPEL SCHEME

        IF (IGRAUP.EQ.0) THEN

      DUM = (-mw_prds(islot,K)-mw_psacws(islot,K)-mw_prai(islot,K)-mw_prci(islot,K)-mw_pracs(islot,K)-mw_eprds(islot,K)+ &
         mw_psacr(islot,K)-mw_piacrs(islot,K)-mw_pracis(islot,K))*DT

      IF (DUM.GT.mw_qni3d(islot,K).AND.mw_qni3d(islot,K).GE.QSMALL) THEN

        RATIO = (mw_qni3d(islot,K)/DT+mw_prds(islot,K)+mw_psacws(islot,K)+mw_prai(islot,K)+mw_prci(islot,K)+mw_pracs(islot,K)+ &
           mw_piacrs(islot,K)+mw_pracis(islot,K))/(-mw_eprds(islot,K)+mw_psacr(islot,K))

       mw_eprds(islot,K) = mw_eprds(islot,K)*RATIO
       mw_psacr(islot,K) = mw_psacr(islot,K)*RATIO

       END IF

! FOR NO GRAUPEL, NEED TO INCLUDE FREEZING OF RAIN FOR SNOW
       ELSE IF (IGRAUP.EQ.1) THEN

      DUM = (-mw_prds(islot,K)-mw_psacws(islot,K)-mw_prai(islot,K)-mw_prci(islot,K)-mw_pracs(islot,K)-mw_eprds(islot,K)+ &
         mw_psacr(islot,K)-mw_piacrs(islot,K)-mw_pracis(islot,K)-mw_mnuccr(islot,K))*DT

      IF (DUM.GT.mw_qni3d(islot,K).AND.mw_qni3d(islot,K).GE.QSMALL) THEN

       RATIO = (mw_qni3d(islot,K)/DT+mw_prds(islot,K)+mw_psacws(islot,K)+mw_prai(islot,K)+mw_prci(islot,K)+mw_pracs(islot,K)+ &
          mw_piacrs(islot,K)+mw_pracis(islot,K)+mw_mnuccr(islot,K))/(-mw_eprds(islot,K)+mw_psacr(islot,K))

       mw_eprds(islot,K) = mw_eprds(islot,K)*RATIO
       mw_psacr(islot,K) = mw_psacr(islot,K)*RATIO

       END IF

       END IF

! CONSERVATION OF QG

      DUM = (-mw_psacwg(islot,K)-mw_pracg(islot,K)-mw_pgsacw(islot,K)-mw_pgracs(islot,K)-mw_prdg(islot,K)-mw_mnuccr(islot,K)- &
         mw_eprdg(islot,K)-mw_piacr(islot,K)-mw_praci(islot,K)-mw_psacr(islot,K))*DT

      IF (DUM.GT.mw_qg3d(islot,K).AND.mw_qg3d(islot,K).GE.QSMALL) THEN

        RATIO = (mw_qg3d(islot,K)/DT+mw_psacwg(islot,K)+mw_pracg(islot,K)+mw_pgsacw(islot,K)+mw_pgracs(islot,K)+mw_prdg(islot,K)+ &
           mw_mnuccr(islot,K)+mw_psacr(islot,K)+&
                  mw_piacr(islot,K)+mw_praci(islot,K))/(-mw_eprdg(islot,K))

       mw_eprdg(islot,K) = mw_eprdg(islot,K)*RATIO

      END IF

! TENDENCIES

      mw_qv3dten(islot,K) = mw_qv3dten(islot,K)+(-mw_pre(islot,K)-mw_prd(islot,K)-mw_prds(islot,K)-mw_mnuccd(islot,K)- &
         mw_eprd(islot,K)-mw_eprds(islot,K)-mw_prdg(islot,K)-mw_eprdg(islot,K))

! BUG FIX HM, 3/1/11, INCLUDE PIACR AND PIACRS
      mw_t3dten(islot,K) = mw_t3dten(islot,K)+(mw_pre(islot,K)                                 &
               *mw_xxlv(islot,K)+(mw_prd(islot,K)+mw_prds(islot,K)+                            &
                mw_mnuccd(islot,K)+mw_eprd(islot,K)+mw_eprds(islot,K)+mw_prdg(islot,K)+mw_eprdg(islot,K))* &
                   mw_xxls(islot,K)+         &
               (mw_psacws(islot,K)+mw_psacwi(islot,K)+mw_mnuccc(islot,K)+mw_mnuccr(islot,K)+                      &
                mw_qmults(islot,K)+mw_qmultg(islot,K)+mw_qmultr(islot,K)+mw_qmultrg(islot,K)+mw_pracs(islot,K) &
                +mw_psacwg(islot,K)+mw_pracg(islot,K)+mw_pgsacw(islot,K)+mw_pgracs(islot,K)+mw_piacr(islot,K)+ &
                   mw_piacrs(islot,K))*mw_xlf(islot,K))/mw_cpm(islot,K)

      mw_qc3dten(islot,K) = mw_qc3dten(islot,K)+                                      &
                 (-mw_pra(islot,K)-mw_prc(islot,K)-mw_mnuccc(islot,K)+mw_pcc(islot,K)-                  &
                  mw_psacws(islot,K)-mw_psacwi(islot,K)-mw_qmults(islot,K)-mw_qmultg(islot,K)-mw_psacwg(islot,K)-mw_pgsacw(islot,K))
      mw_qi3dten(islot,K) = mw_qi3dten(islot,K)+                                      &
         (mw_prd(islot,K)+mw_eprd(islot,K)+mw_psacwi(islot,K)+mw_mnuccc(islot,K)-mw_prci(islot,K)-                                 &
                  mw_prai(islot,K)+mw_qmults(islot,K)+mw_qmultg(islot,K)+mw_qmultr(islot,K)+mw_qmultrg(islot,K)+ &
                     mw_mnuccd(islot,K)-mw_praci(islot,K)-mw_pracis(islot,K))
      mw_qr3dten(islot,K) = mw_qr3dten(islot,K)+                                      &
                 (mw_pre(islot,K)+mw_pra(islot,K)+mw_prc(islot,K)-mw_pracs(islot,K)-mw_mnuccr(islot,K)-mw_qmultr(islot,K)- &
                    mw_qmultrg(islot,K) &
             -mw_piacr(islot,K)-mw_piacrs(islot,K)-mw_pracg(islot,K)-mw_pgracs(islot,K))

      IF (IGRAUP.EQ.0) THEN

      mw_qni3dten(islot,K) = mw_qni3dten(islot,K)+                                    &
           (mw_prai(islot,K)+mw_psacws(islot,K)+mw_prds(islot,K)+mw_pracs(islot,K)+mw_prci(islot,K)+mw_eprds(islot,K)- &
              mw_psacr(islot,K)+mw_piacrs(islot,K)+mw_pracis(islot,K))
      mw_ns3dten(islot,K) = mw_ns3dten(islot,K)+(mw_nsagg(islot,K)+mw_nprci(islot,K)-mw_nscng(islot,K)-mw_ngracs(islot,K)+ &
         mw_niacrs(islot,K))
      mw_qg3dten(islot,K) = mw_qg3dten(islot,K)+(mw_pracg(islot,K)+mw_psacwg(islot,K)+mw_pgsacw(islot,K)+mw_pgracs(islot,K)+ &
                    mw_prdg(islot,K)+mw_eprdg(islot,K)+mw_mnuccr(islot,K)+mw_piacr(islot,K)+mw_praci(islot,K)+mw_psacr(islot,K))
      mw_ng3dten(islot,K) = mw_ng3dten(islot,K)+(mw_nscng(islot,K)+mw_ngracs(islot,K)+mw_nnuccr(islot,K)+mw_niacr(islot,K))

! FOR NO GRAUPEL, NEED TO INCLUDE FREEZING OF RAIN FOR SNOW
      ELSE IF (IGRAUP.EQ.1) THEN

      mw_qni3dten(islot,K) = mw_qni3dten(islot,K)+                                    &
           (mw_prai(islot,K)+mw_psacws(islot,K)+mw_prds(islot,K)+mw_pracs(islot,K)+mw_prci(islot,K)+mw_eprds(islot,K)- &
              mw_psacr(islot,K)+mw_piacrs(islot,K)+mw_pracis(islot,K)+mw_mnuccr(islot,K))
      mw_ns3dten(islot,K) = mw_ns3dten(islot,K)+(mw_nsagg(islot,K)+mw_nprci(islot,K)-mw_nscng(islot,K)-mw_ngracs(islot,K)+ &
         mw_niacrs(islot,K)+mw_nnuccr(islot,K))

      END IF

      mw_nc3dten(islot,K) = mw_nc3dten(islot,K)+(-mw_nnuccc(islot,K)-mw_npsacws(islot,K)                &
            -mw_npra(islot,K)-mw_nprc(islot,K)-mw_npsacwi(islot,K)-mw_npsacwg(islot,K))

      mw_ni3dten(islot,K) = mw_ni3dten(islot,K)+                                      &
       (mw_nnuccc(islot,K)-mw_nprci(islot,K)-mw_nprai(islot,K)+mw_nmults(islot,K)+mw_nmultg(islot,K)+mw_nmultr(islot,K)+ &
          mw_nmultrg(islot,K)+ &
               mw_nnuccd(islot,K)-mw_niacr(islot,K)-mw_niacrs(islot,K))

      mw_nr3dten(islot,K) = mw_nr3dten(islot,K)+(mw_nprc1(islot,K)-mw_npracs(islot,K)-mw_nnuccr(islot,K)      &
                   +mw_nragg(islot,K)-mw_niacr(islot,K)-mw_niacrs(islot,K)-mw_npracg(islot,K)-mw_ngracs(islot,K))

! HM ADD, WRF-CHEM, ADD TENDENCIES FOR C2PREC

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
! NOW CALCULATE SATURATION ADJUSTMENT TO CONDENSE EXTRA VAPOR ABOVE
! WATER SATURATION

      DUMT = mw_t3d(islot,K)+DT*mw_t3dten(islot,K)
      DUMQV = mw_qv3d(islot,K)+DT*mw_qv3dten(islot,K)
! hm, add fix for low pressure, 5/12/10
      dum=min(0.99*mw_pres(islot,k),POLYSVP(DUMT,0))
      DUMQSS = EP_2*dum/(mw_pres(islot,K)-dum)
      DUMQC = mw_qc3d(islot,K)+DT*mw_qc3dten(islot,K)
      DUMQC = MAX(DUMQC,0.)

! SATURATION ADJUSTMENT FOR LIQUID

      DUMS = DUMQV-DUMQSS
      mw_pcc(islot,K) = DUMS/(1.+mw_xxlv(islot,K)**2*DUMQSS/(mw_cpm(islot,K)*RV*DUMT**2))/DT
      IF (mw_pcc(islot,K)*DT+DUMQC.LT.0.) THEN
           mw_pcc(islot,K) = -DUMQC/DT
      END IF

      mw_qv3dten(islot,K) = mw_qv3dten(islot,K)-mw_pcc(islot,K)
      mw_t3dten(islot,K) = mw_t3dten(islot,K)+mw_pcc(islot,K)*mw_xxlv(islot,K)/mw_cpm(islot,K)
      mw_qc3dten(islot,K) = mw_qc3dten(islot,K)+mw_pcc(islot,K)

!.......................................................................
! ACTIVATION OF CLOUD DROPLETS
! ACTIVATION OF DROPLET CURRENTLY NOT CALCULATED
! DROPLET CONCENTRATION IS SPECIFIED !!!!!

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
! SUBLIMATE, MELT, OR EVAPORATE NUMBER CONCENTRATION
! THIS FORMULATION ASSUMES 1:1 RATIO BETWEEN MASS LOSS AND
! LOSS OF NUMBER CONCENTRATION

!     IF (PCC(K).LT.0.) THEN
!        DUM = PCC(K)*DT/QC3D(K)
!           DUM = MAX(-1.,DUM)
!        NSUBC(K) = DUM*NC3D(K)/DT
!     END IF

      IF (mw_eprd(islot,K).LT.0.) THEN
         DUM = mw_eprd(islot,K)*DT/mw_qi3d(islot,K)
            DUM = MAX(-1.,DUM)
         mw_nsubi(islot,K) = DUM*mw_ni3d(islot,K)/DT
      END IF
      IF (mw_eprds(islot,K).LT.0.) THEN
         DUM = mw_eprds(islot,K)*DT/mw_qni3d(islot,K)
           DUM = MAX(-1.,DUM)
         mw_nsubs(islot,K) = DUM*mw_ns3d(islot,K)/DT
      END IF
      IF (mw_pre(islot,K).LT.0.) THEN
         DUM = mw_pre(islot,K)*DT/mw_qr3d(islot,K)
           DUM = MAX(-1.,DUM)
         mw_nsubr(islot,K) = DUM*mw_nr3d(islot,K)/DT
      END IF
      IF (mw_eprdg(islot,K).LT.0.) THEN
         DUM = mw_eprdg(islot,K)*DT/mw_qg3d(islot,K)
           DUM = MAX(-1.,DUM)
         mw_nsubg(islot,K) = DUM*mw_ng3d(islot,K)/DT
      END IF

!        nsubr(k)=0.
!        nsubs(k)=0.
!        nsubg(k)=0.

! UPDATE TENDENCIES

!        NC3DTEN(K) = NC3DTEN(K)+NSUBC(K)
         mw_ni3dten(islot,K) = mw_ni3dten(islot,K)+mw_nsubi(islot,K)
         mw_ns3dten(islot,K) = mw_ns3dten(islot,K)+mw_nsubs(islot,K)
         mw_ng3dten(islot,K) = mw_ng3dten(islot,K)+mw_nsubg(islot,K)
         mw_nr3dten(islot,K) = mw_nr3dten(islot,K)+mw_nsubr(islot,K)

#if (WRF_CHEM == 1)
      IF( has_wetscav ) THEN
         mw_evapprod(islot,k) = - mw_pre(islot,K) - mw_eprds(islot,K) - mw_eprdg(islot,K) 
         mw_rainprod(islot,k) = mw_pra(islot,K) + mw_prc(islot,K) + mw_psacws(islot,K) + mw_psacwg(islot,K) + mw_pgsacw(islot,K) & 
                       + mw_prai(islot,K) + mw_prci(islot,K) + mw_praci(islot,K) + mw_pracis(islot,K)  &
                       + mw_prds(islot,K) + mw_prdg(islot,K)
      ENDIF
#endif

         END IF !!!!!! TEMPERATURE

! SWITCH LTRUE TO 1, SINCE HYDROMETEORS ARE PRESENT
         LTRUE = 1

 200     CONTINUE

        END DO
! PHASE 58: THE LOOP LEAVES TWO RESULTS FOR THE REST OF THE COLUMN, LTRUE AND KTOP1. iphase 4 STORES THEM PER LEVEL
! (BIT 0: LTRUE, BIT 1: THIS LEVEL WAS NOT SKIPPED) AND STOPS; iphase 5 COLLECTS THEM OVER THE LEVELS.
        IF (iphase.EQ.4) THEN
        morr_l1(islot,klev) = LTRUE
        IF (KTOP1.GE.KTS) morr_l1(islot,klev) = LTRUE + 2
        GOTO 400
        END IF
 610    CONTINUE
        IF (iphase.EQ.5) THEN
        DO K = KTS,KTE
        IF (morr_l1(islot,K).GE.2) KTOP1 = K
        IF (MOD(morr_l1(islot,K),2).EQ.1) LTRUE = 1
        END DO
        END IF

! INITIALIZE PRECIP AND SNOW RATES
      PRECRT = 0.
      SNOWRT = 0.
! hm added 7/13/13
      SNOWPRT = 0.
      GRPLPRT = 0.

! IF THERE ARE NO HYDROMETEORS, THEN SKIP TO END OF SUBROUTINE

! PHASE 58: A COLUMN WITHOUT HYDROMETEORS HAS NO LEVEL FOR THE LATER CALLS (KTOP1 = KTS-1, NO SUBSTEP)
        IF ((iphase.EQ.1.OR.iphase.EQ.5) .AND. LTRUE.EQ.0) THEN
        morr_kt(islot) = KTS-1
        morr_ns(islot) = 0
        END IF
        IF (LTRUE.EQ.0) GOTO 400

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
!.......................................................................
! CALCULATE SEDIMENATION
! THE NUMERICS HERE FOLLOW FROM REISNER ET AL. (1998)
! FALLOUT TERMS ARE CALCULATED ON SPLIT TIME STEPS TO ENSURE NUMERICAL
! STABILITY, I.E. COURANT# < 1

!.......................................................................

      NSTEP = 1

! PHASE 58: THE LEVELS ABOVE KTOP1 HOLD NOTHING, SO THE LOOP STARTS AT KTOP1. LEVEL KTOP1+1 GETS THE ZERO FALL
! SPEEDS AND CONTENTS THE FULL LOOP WOULD STORE THERE (READ BY LEVEL KTOP1 BELOW AND BY THE FALLOUT LOOPS)
      IF (KTOP1.LT.KTE) THEN
      K = KTOP1+1
      mw_fr(islot,K) = 0.
      mw_fi(islot,K) = 0.
      mw_fni(islot,K) = 0.
      mw_fs(islot,K) = 0.
      mw_fns(islot,K) = 0.
      mw_fnr(islot,K) = 0.
      mw_fc(islot,K) = 0.
      mw_fnc(islot,K) = 0.
      mw_fg(islot,K) = 0.
      mw_fng(islot,K) = 0.
      mw_dumr(islot,K) = 0.
      mw_dumi(islot,K) = 0.
      mw_dumfni(islot,K) = 0.
      mw_dumqs(islot,K) = 0.
      mw_dumfns(islot,K) = 0.
      mw_dumfnr(islot,K) = 0.
      mw_dumc(islot,K) = 0.
      mw_dumfnc(islot,K) = 0.
      mw_dumg(islot,K) = 0.
      mw_dumfng(islot,K) = 0.
      END IF

      DO K = KTOP1,KTS,-1

        mw_dumi(islot,K) = mw_qi3d(islot,K)+mw_qi3dten(islot,K)*DT
        mw_dumqs(islot,K) = mw_qni3d(islot,K)+mw_qni3dten(islot,K)*DT
        mw_dumr(islot,K) = mw_qr3d(islot,K)+mw_qr3dten(islot,K)*DT
        mw_dumfni(islot,K) = mw_ni3d(islot,K)+mw_ni3dten(islot,K)*DT
        mw_dumfns(islot,K) = mw_ns3d(islot,K)+mw_ns3dten(islot,K)*DT
        mw_dumfnr(islot,K) = mw_nr3d(islot,K)+mw_nr3dten(islot,K)*DT
        mw_dumc(islot,K) = mw_qc3d(islot,K)+mw_qc3dten(islot,K)*DT
        mw_dumfnc(islot,K) = mw_nc3d(islot,K)+mw_nc3dten(islot,K)*DT
	mw_dumg(islot,K) = mw_qg3d(islot,K)+mw_qg3dten(islot,K)*DT
	mw_dumfng(islot,K) = mw_ng3d(islot,K)+mw_ng3dten(islot,K)*DT

! SWITCH FOR CONSTANT DROPLET NUMBER
        IF (iinum.EQ.1) THEN
        mw_dumfnc(islot,K) = mw_nc3d(islot,K)
        END IF

! GET DUMMY LAMDA FOR SEDIMENTATION CALCULATIONS

! MAKE SURE NUMBER CONCENTRATIONS ARE POSITIVE
      mw_dumfni(islot,K) = MAX(0.,mw_dumfni(islot,K))
      mw_dumfns(islot,K) = MAX(0.,mw_dumfns(islot,K))
      mw_dumfnc(islot,K) = MAX(0.,mw_dumfnc(islot,K))
      mw_dumfnr(islot,K) = MAX(0.,mw_dumfnr(islot,K))
      mw_dumfng(islot,K) = MAX(0.,mw_dumfng(islot,K))

!......................................................................
! CLOUD ICE

      IF (mw_dumi(islot,K).GE.QSMALL) THEN
        DLAMI = (CONS12*mw_dumfni(islot,K)/mw_dumi(islot,K))**(1./DI)
        DLAMI=MAX(DLAMI,LAMMINI)
        DLAMI=MIN(DLAMI,LAMMAXI)
      END IF
!......................................................................
! RAIN

      IF (mw_dumr(islot,K).GE.QSMALL) THEN
        DLAMR = (PI*RHOW*mw_dumfnr(islot,K)/mw_dumr(islot,K))**(1./3.)
        DLAMR=MAX(DLAMR,LAMMINR)
        DLAMR=MIN(DLAMR,LAMMAXR)
      END IF
!......................................................................
! CLOUD DROPLETS

      IF (mw_dumc(islot,K).GE.QSMALL) THEN
         DUM = mw_pres(islot,K)/(287.15*mw_t3d(islot,K))
         mw_pgam(islot,K)=0.0005714*(mw_nc3d(islot,K)/1.E6*DUM)+0.2714
         mw_pgam(islot,K)=1./(mw_pgam(islot,K)**2)-1.
         mw_pgam(islot,K)=MAX(mw_pgam(islot,K),2.)
         mw_pgam(islot,K)=MIN(mw_pgam(islot,K),10.)

        DLAMC = (CONS26*mw_dumfnc(islot,K)*GAMMA(mw_pgam(islot,K)+4.)/(mw_dumc(islot,K)*GAMMA(mw_pgam(islot,K)+1.)))**(1./3.)
        LAMMIN = (mw_pgam(islot,K)+1.)/60.E-6
        LAMMAX = (mw_pgam(islot,K)+1.)/1.E-6
        DLAMC=MAX(DLAMC,LAMMIN)
        DLAMC=MIN(DLAMC,LAMMAX)
      END IF
!......................................................................
! SNOW

      IF (mw_dumqs(islot,K).GE.QSMALL) THEN
        DLAMS = (CONS1*mw_dumfns(islot,K)/ mw_dumqs(islot,K))**(1./DS)
        DLAMS=MAX(DLAMS,LAMMINS)
        DLAMS=MIN(DLAMS,LAMMAXS)
      END IF
!......................................................................
! GRAUPEL

      IF (mw_dumg(islot,K).GE.QSMALL) THEN
        DLAMG = (CONS2*mw_dumfng(islot,K)/ mw_dumg(islot,K))**(1./DG)
        DLAMG=MAX(DLAMG,LAMMING)
        DLAMG=MIN(DLAMG,LAMMAXG)
      END IF

!......................................................................
! CALCULATE NUMBER-WEIGHTED AND MASS-WEIGHTED TERMINAL FALL SPEEDS

! CLOUD WATER

      IF (mw_dumc(islot,K).GE.QSMALL) THEN
      UNC =  mw_acn(islot,K)*GAMMA(1.+BC+mw_pgam(islot,K))/ (DLAMC**BC*GAMMA(mw_pgam(islot,K)+1.))
      UMC = mw_acn(islot,K)*GAMMA(4.+BC+mw_pgam(islot,K))/  (DLAMC**BC*GAMMA(mw_pgam(islot,K)+4.))
      ELSE
      UMC = 0.
      UNC = 0.
      END IF

      IF (mw_dumi(islot,K).GE.QSMALL) THEN
      UNI =  mw_ain(islot,K)*CONS27/DLAMI**BI
      UMI = mw_ain(islot,K)*CONS28/(DLAMI**BI)
      ELSE
      UMI = 0.
      UNI = 0.
      END IF

      IF (mw_dumr(islot,K).GE.QSMALL) THEN
      UNR = mw_arn(islot,K)*CONS6/DLAMR**BR
      UMR = mw_arn(islot,K)*CONS4/(DLAMR**BR)
      ELSE
      UMR = 0.
      UNR = 0.
      END IF

      IF (mw_dumqs(islot,K).GE.QSMALL) THEN
      UMS = mw_asn(islot,K)*CONS3/(DLAMS**BS)
      UNS = mw_asn(islot,K)*CONS5/DLAMS**BS
      ELSE
      UMS = 0.
      UNS = 0.
      END IF

      IF (mw_dumg(islot,K).GE.QSMALL) THEN
      UMG = mw_agn(islot,K)*CONS7/(DLAMG**BG)
      UNG = mw_agn(islot,K)*CONS8/DLAMG**BG
      ELSE
      UMG = 0.
      UNG = 0.
      END IF

! SET REALISTIC LIMITS ON FALLSPEED

! bug fix, 10/08/09
        dum=(rhosu/mw_rho(islot,k))**0.54
        UMS=MIN(UMS,1.2*dum)
        UNS=MIN(UNS,1.2*dum)
! fix 053011
! fix for correction by AA 4/6/11
        UMI=MIN(UMI,1.2*(rhosu/mw_rho(islot,k))**0.35)
        UNI=MIN(UNI,1.2*(rhosu/mw_rho(islot,k))**0.35)
        UMR=MIN(UMR,9.1*dum)
        UNR=MIN(UNR,9.1*dum)
        UMG=MIN(UMG,20.*dum)
        UNG=MIN(UNG,20.*dum)

      mw_fr(islot,K) = UMR
      mw_fi(islot,K) = UMI
      mw_fni(islot,K) = UNI
      mw_fs(islot,K) = UMS
      mw_fns(islot,K) = UNS
      mw_fnr(islot,K) = UNR
      mw_fc(islot,K) = UMC
      mw_fnc(islot,K) = UNC
      mw_fg(islot,K) = UMG
      mw_fng(islot,K) = UNG

! V3.3 MODIFY FALLSPEED BELOW LEVEL OF PRECIP

	IF (K.LE.KTE-1) THEN
        IF (mw_fr(islot,K).LT.1.E-10) THEN
	mw_fr(islot,K)=mw_fr(islot,K+1)
	END IF
        IF (mw_fi(islot,K).LT.1.E-10) THEN
	mw_fi(islot,K)=mw_fi(islot,K+1)
	END IF
        IF (mw_fni(islot,K).LT.1.E-10) THEN
	mw_fni(islot,K)=mw_fni(islot,K+1)
	END IF
        IF (mw_fs(islot,K).LT.1.E-10) THEN
	mw_fs(islot,K)=mw_fs(islot,K+1)
	END IF
        IF (mw_fns(islot,K).LT.1.E-10) THEN
	mw_fns(islot,K)=mw_fns(islot,K+1)
	END IF
        IF (mw_fnr(islot,K).LT.1.E-10) THEN
	mw_fnr(islot,K)=mw_fnr(islot,K+1)
	END IF
        IF (mw_fc(islot,K).LT.1.E-10) THEN
	mw_fc(islot,K)=mw_fc(islot,K+1)
	END IF
        IF (mw_fnc(islot,K).LT.1.E-10) THEN
	mw_fnc(islot,K)=mw_fnc(islot,K+1)
	END IF
        IF (mw_fg(islot,K).LT.1.E-10) THEN
	mw_fg(islot,K)=mw_fg(islot,K+1)
	END IF
        IF (mw_fng(islot,K).LT.1.E-10) THEN
	mw_fng(islot,K)=mw_fng(islot,K+1)
	END IF
	END IF ! K LE KTE-1

! CALCULATE NUMBER OF SPLIT TIME STEPS

      RGVM = MAX(mw_fr(islot,K),mw_fi(islot,K),mw_fs(islot,K),mw_fc(islot,K),mw_fni(islot,K),mw_fnr(islot,K),mw_fns(islot,K), &
         mw_fnc(islot,K),mw_fg(islot,K),mw_fng(islot,K))
! VVT CHANGED IFIX -> INT (GENERIC FUNCTION)
      NSTEP = MAX(INT(RGVM*DT/mw_dzq(islot,K)+1.),NSTEP)

! MULTIPLY VARIABLES BY RHO
      mw_dumr(islot,k) = mw_dumr(islot,k)*mw_rho(islot,K)
      mw_dumi(islot,k) = mw_dumi(islot,k)*mw_rho(islot,K)
      mw_dumfni(islot,k) = mw_dumfni(islot,K)*mw_rho(islot,K)
      mw_dumqs(islot,k) = mw_dumqs(islot,K)*mw_rho(islot,K)
      mw_dumfns(islot,k) = mw_dumfns(islot,K)*mw_rho(islot,K)
      mw_dumfnr(islot,k) = mw_dumfnr(islot,K)*mw_rho(islot,K)
      mw_dumc(islot,k) = mw_dumc(islot,K)*mw_rho(islot,K)
      mw_dumfnc(islot,k) = mw_dumfnc(islot,K)*mw_rho(islot,K)
      mw_dumg(islot,k) = mw_dumg(islot,K)*mw_rho(islot,K)
      mw_dumfng(islot,k) = mw_dumfng(islot,K)*mw_rho(islot,K)

      END DO

! PHASE 58: PER SPECIES, HIGHEST LEVEL WITH A NONZERO FALLOUT FLUX (MASS OR NUMBER). A FLUX ONLY MOVES CONTENT
! DOWNWARD, SO ABOVE THAT LEVEL THE FLUX STAYS ZERO IN EVERY SUBSTEP AND THE UPDATES THERE WOULD ADD ZERO
      KSR = KTS-1; KSI = KTS-1; KSS = KTS-1; KSC = KTS-1; KSG = KTS-1
      DO K = KTS,KTOP1
      IF (mw_fr(islot,K)*mw_dumr(islot,K).NE.0. .OR. mw_fnr(islot,K)*mw_dumfnr(islot,K).NE.0.) KSR = K
      IF (mw_fi(islot,K)*mw_dumi(islot,K).NE.0. .OR. mw_fni(islot,K)*mw_dumfni(islot,K).NE.0.) KSI = K
      IF (mw_fs(islot,K)*mw_dumqs(islot,K).NE.0. .OR. mw_fns(islot,K)*mw_dumfns(islot,K).NE.0.) KSS = K
      IF (mw_fc(islot,K)*mw_dumc(islot,K).NE.0. .OR. mw_fnc(islot,K)*mw_dumfnc(islot,K).NE.0.) KSC = K
      IF (mw_fg(islot,K)*mw_dumg(islot,K).NE.0. .OR. mw_fng(islot,K)*mw_dumfng(islot,K).NE.0.) KSG = K
      END DO
! THE PRECIPITATION SUMS BELOW READ THE LOWEST-LEVEL MASS FLUX OF EVERY SPECIES, ALSO OF ONE WITHOUT FLUX
      IF (KSR.LT.KTS) mw_faloutr(islot,KTS) = 0.
      IF (KSI.LT.KTS) mw_falouti(islot,KTS) = 0.
      IF (KSS.LT.KTS) mw_falouts(islot,KTS) = 0.
      IF (KSC.LT.KTS) mw_faloutc(islot,KTS) = 0.
      IF (KSG.LT.KTS) mw_faloutg(islot,KTS) = 0.
! PHASE 58: iphase 5 STOPS HERE AND LEAVES THE SUBSTEPS TO THE CALLS WITH iphase 2, ONE PER SPECIES. A COLUMN WITH
! MORE THAN morr_nsmax SUBSTEPS (morr_pf HOLDS morr_nsmax FLUXES PER SPECIES) DOES THEM HERE INSTEAD, WITH THE
! UNCHANGED LOOP BELOW, AND IS MARKED BY morr_ns = -1.
      IF ((iphase.EQ.1.OR.iphase.EQ.5)) THEN
      morr_kt(islot) = KTOP1
      morr_ks(islot,1) = KSR
      morr_ks(islot,2) = KSI
      morr_ks(islot,3) = KSS
      morr_ks(islot,4) = KSC
      morr_ks(islot,5) = KSG
      IF (NSTEP.LE.morr_nsmax) THEN
      morr_ns(islot) = NSTEP
      GOTO 400
      END IF
      END IF
      DO N = 1,NSTEP

      IF (KSR.GE.KTS) THEN
      DO K = KTS,MIN(KSR+1,KTE)
      mw_faloutr(islot,K) = mw_fr(islot,K)*mw_dumr(islot,K)
      mw_faloutnr(islot,K) = mw_fnr(islot,K)*mw_dumfnr(islot,K)
      END DO
      IF (KSR.EQ.KTE) THEN
      K = KTE
      FALTNDR = mw_faloutr(islot,K)/mw_dzq(islot,k)
      FALTNDNR = mw_faloutnr(islot,K)/mw_dzq(islot,k)
      mw_qrsten(islot,K) = mw_qrsten(islot,K)-FALTNDR/NSTEP/mw_rho(islot,k)
      mw_nr3dten(islot,K) = mw_nr3dten(islot,K)-FALTNDNR/NSTEP/mw_rho(islot,k)
      mw_dumr(islot,K) = mw_dumr(islot,K)-FALTNDR*DT/NSTEP
      mw_dumfnr(islot,K) = mw_dumfnr(islot,K)-FALTNDNR*DT/NSTEP
      END IF
      DO K = MIN(KSR,KTE-1),KTS,-1
      FALTNDR = (mw_faloutr(islot,K+1)-mw_faloutr(islot,K))/mw_dzq(islot,K)
      FALTNDNR = (mw_faloutnr(islot,K+1)-mw_faloutnr(islot,K))/mw_dzq(islot,K)
      mw_qrsten(islot,K) = mw_qrsten(islot,K)+FALTNDR/NSTEP/mw_rho(islot,k)
      mw_nr3dten(islot,K) = mw_nr3dten(islot,K)+FALTNDNR/NSTEP/mw_rho(islot,k)
      mw_dumr(islot,K) = mw_dumr(islot,K)+FALTNDR*DT/NSTEP
      mw_dumfnr(islot,K) = mw_dumfnr(islot,K)+FALTNDNR*DT/NSTEP
      END DO
      END IF

      IF (KSI.GE.KTS) THEN
      DO K = KTS,MIN(KSI+1,KTE)
      mw_falouti(islot,K) = mw_fi(islot,K)*mw_dumi(islot,K)
      mw_faloutni(islot,K) = mw_fni(islot,K)*mw_dumfni(islot,K)
      END DO
      IF (KSI.EQ.KTE) THEN
      K = KTE
      FALTNDI = mw_falouti(islot,K)/mw_dzq(islot,k)
      FALTNDNI = mw_faloutni(islot,K)/mw_dzq(islot,k)
      mw_qisten(islot,K) = mw_qisten(islot,K)-FALTNDI/NSTEP/mw_rho(islot,k)
      mw_ni3dten(islot,K) = mw_ni3dten(islot,K)-FALTNDNI/NSTEP/mw_rho(islot,k)
      mw_dumi(islot,K) = mw_dumi(islot,K)-FALTNDI*DT/NSTEP
      mw_dumfni(islot,K) = mw_dumfni(islot,K)-FALTNDNI*DT/NSTEP
      END IF
      DO K = MIN(KSI,KTE-1),KTS,-1
      FALTNDI = (mw_falouti(islot,K+1)-mw_falouti(islot,K))/mw_dzq(islot,K)
      FALTNDNI = (mw_faloutni(islot,K+1)-mw_faloutni(islot,K))/mw_dzq(islot,K)
      mw_qisten(islot,K) = mw_qisten(islot,K)+FALTNDI/NSTEP/mw_rho(islot,k)
      mw_ni3dten(islot,K) = mw_ni3dten(islot,K)+FALTNDNI/NSTEP/mw_rho(islot,k)
      mw_dumi(islot,K) = mw_dumi(islot,K)+FALTNDI*DT/NSTEP
      mw_dumfni(islot,K) = mw_dumfni(islot,K)+FALTNDNI*DT/NSTEP
      END DO
      END IF

      IF (KSS.GE.KTS) THEN
      DO K = KTS,MIN(KSS+1,KTE)
      mw_falouts(islot,K) = mw_fs(islot,K)*mw_dumqs(islot,K)
      mw_faloutns(islot,K) = mw_fns(islot,K)*mw_dumfns(islot,K)
      END DO
      IF (KSS.EQ.KTE) THEN
      K = KTE
      FALTNDS = mw_falouts(islot,K)/mw_dzq(islot,k)
      FALTNDNS = mw_faloutns(islot,K)/mw_dzq(islot,k)
      mw_qnisten(islot,K) = mw_qnisten(islot,K)-FALTNDS/NSTEP/mw_rho(islot,k)
      mw_ns3dten(islot,K) = mw_ns3dten(islot,K)-FALTNDNS/NSTEP/mw_rho(islot,k)
      mw_dumqs(islot,K) = mw_dumqs(islot,K)-FALTNDS*DT/NSTEP
      mw_dumfns(islot,K) = mw_dumfns(islot,K)-FALTNDNS*DT/NSTEP
      END IF
      DO K = MIN(KSS,KTE-1),KTS,-1
      FALTNDS = (mw_falouts(islot,K+1)-mw_falouts(islot,K))/mw_dzq(islot,K)
      FALTNDNS = (mw_faloutns(islot,K+1)-mw_faloutns(islot,K))/mw_dzq(islot,K)
      mw_qnisten(islot,K) = mw_qnisten(islot,K)+FALTNDS/NSTEP/mw_rho(islot,k)
      mw_ns3dten(islot,K) = mw_ns3dten(islot,K)+FALTNDNS/NSTEP/mw_rho(islot,k)
      mw_dumqs(islot,K) = mw_dumqs(islot,K)+FALTNDS*DT/NSTEP
      mw_dumfns(islot,K) = mw_dumfns(islot,K)+FALTNDNS*DT/NSTEP
      END DO
      END IF

      IF (KSC.GE.KTS) THEN
      DO K = KTS,MIN(KSC+1,KTE)
      mw_faloutc(islot,K) = mw_fc(islot,K)*mw_dumc(islot,K)
      mw_faloutnc(islot,K) = mw_fnc(islot,K)*mw_dumfnc(islot,K)
      END DO
      IF (KSC.EQ.KTE) THEN
      K = KTE
      FALTNDC = mw_faloutc(islot,K)/mw_dzq(islot,k)
      FALTNDNC = mw_faloutnc(islot,K)/mw_dzq(islot,k)
      mw_qcsten(islot,K) = mw_qcsten(islot,K)-FALTNDC/NSTEP/mw_rho(islot,k)
      mw_nc3dten(islot,K) = mw_nc3dten(islot,K)-FALTNDNC/NSTEP/mw_rho(islot,k)
      mw_dumc(islot,K) = mw_dumc(islot,K)-FALTNDC*DT/NSTEP
      mw_dumfnc(islot,K) = mw_dumfnc(islot,K)-FALTNDNC*DT/NSTEP
      END IF
      DO K = MIN(KSC,KTE-1),KTS,-1
      FALTNDC = (mw_faloutc(islot,K+1)-mw_faloutc(islot,K))/mw_dzq(islot,K)
      FALTNDNC = (mw_faloutnc(islot,K+1)-mw_faloutnc(islot,K))/mw_dzq(islot,K)
      mw_qcsten(islot,K) = mw_qcsten(islot,K)+FALTNDC/NSTEP/mw_rho(islot,k)
      mw_nc3dten(islot,K) = mw_nc3dten(islot,K)+FALTNDNC/NSTEP/mw_rho(islot,k)
      mw_dumc(islot,K) = mw_dumc(islot,K)+FALTNDC*DT/NSTEP
      mw_dumfnc(islot,K) = mw_dumfnc(islot,K)+FALTNDNC*DT/NSTEP
      END DO
      END IF

      IF (KSG.GE.KTS) THEN
      DO K = KTS,MIN(KSG+1,KTE)
      mw_faloutg(islot,K) = mw_fg(islot,K)*mw_dumg(islot,K)
      mw_faloutng(islot,K) = mw_fng(islot,K)*mw_dumfng(islot,K)
      END DO
      IF (KSG.EQ.KTE) THEN
      K = KTE
      FALTNDG = mw_faloutg(islot,K)/mw_dzq(islot,k)
      FALTNDNG = mw_faloutng(islot,K)/mw_dzq(islot,k)
      mw_qgsten(islot,K) = mw_qgsten(islot,K)-FALTNDG/NSTEP/mw_rho(islot,k)
      mw_ng3dten(islot,K) = mw_ng3dten(islot,K)-FALTNDNG/NSTEP/mw_rho(islot,k)
      mw_dumg(islot,K) = mw_dumg(islot,K)-FALTNDG*DT/NSTEP
      mw_dumfng(islot,K) = mw_dumfng(islot,K)-FALTNDNG*DT/NSTEP
      END IF
      DO K = MIN(KSG,KTE-1),KTS,-1
      FALTNDG = (mw_faloutg(islot,K+1)-mw_faloutg(islot,K))/mw_dzq(islot,K)
      FALTNDNG = (mw_faloutng(islot,K+1)-mw_faloutng(islot,K))/mw_dzq(islot,K)
      mw_qgsten(islot,K) = mw_qgsten(islot,K)+FALTNDG/NSTEP/mw_rho(islot,k)
      mw_ng3dten(islot,K) = mw_ng3dten(islot,K)+FALTNDNG/NSTEP/mw_rho(islot,k)
      mw_dumg(islot,K) = mw_dumg(islot,K)+FALTNDG*DT/NSTEP
      mw_dumfng(islot,K) = mw_dumfng(islot,K)+FALTNDNG*DT/NSTEP
      END DO
      END IF

! GET PRECIPITATION AND SNOWFALL ACCUMULATION DURING THE TIME STEP
! FACTOR OF 1000 CONVERTS FROM M TO MM, BUT DIVISION BY DENSITY
! OF LIQUID WATER CANCELS THIS FACTOR OF 1000

        PRECRT = PRECRT+(mw_faloutr(islot,KTS)+mw_faloutc(islot,KTS)+mw_falouts(islot,KTS)+mw_falouti(islot,KTS)+ &
           mw_faloutg(islot,KTS))  &
                     *DT/NSTEP
        SNOWRT = SNOWRT+(mw_falouts(islot,KTS)+mw_falouti(islot,KTS)+mw_faloutg(islot,KTS))*DT/NSTEP
! hm added 7/13/13
        SNOWPRT = SNOWPRT+(mw_falouti(islot,KTS)+mw_falouts(islot,KTS))*DT/NSTEP
        GRPLPRT = GRPLPRT+(mw_faloutg(islot,KTS))*DT/NSTEP

      END DO
! PHASE 58: A COLUMN THAT DID ITS SUBSTEPS HERE PASSES THE FOUR PRECIPITATION SUMS TO THE CALL WITH iphase 3
      IF ((iphase.EQ.1.OR.iphase.EQ.5)) THEN
      morr_pf(islot,1,1) = PRECRT
      morr_pf(islot,2,1) = SNOWRT
      morr_pf(islot,3,1) = SNOWPRT
      morr_pf(islot,4,1) = GRPLPRT
      morr_ns(islot) = -1
      GOTO 400
      END IF
 640  CONTINUE

! PHASE 58: ONLY UP TO KTOP1. ABOVE IT THE TENDENCIES ARE ZERO AND THE LOOP WOULD LEAVE QV, T, THE HYDROMETEORS
! AND THEIR NUMBERS AS THEY ARE
        DO K=KTS,KTOP1

! ADD ON SEDIMENTATION TENDENCIES FOR MIXING RATIO TO REST OF TENDENCIES

        mw_qr3dten(islot,K)=mw_qr3dten(islot,K)+mw_qrsten(islot,K)
        mw_qi3dten(islot,K)=mw_qi3dten(islot,K)+mw_qisten(islot,K)
        mw_qc3dten(islot,K)=mw_qc3dten(islot,K)+mw_qcsten(islot,K)
        mw_qg3dten(islot,K)=mw_qg3dten(islot,K)+mw_qgsten(islot,K)
        mw_qni3dten(islot,K)=mw_qni3dten(islot,K)+mw_qnisten(islot,K)

! PUT ALL CLOUD ICE IN SNOW CATEGORY IF MEAN DIAMETER EXCEEDS 2 * dcs

!hm 4/7/09 bug fix
!        IF (QI3D(K).GE.QSMALL.AND.T3D(K).LT.273.15) THEN
        IF (mw_qi3d(islot,K).GE.QSMALL.AND.mw_t3d(islot,K).LT.273.15.AND.mw_lami(islot,K).GE.1.E-10) THEN
        IF (1./mw_lami(islot,K).GE.2.*DCS) THEN
           mw_qni3dten(islot,K) = mw_qni3dten(islot,K)+mw_qi3d(islot,K)/DT+ mw_qi3dten(islot,K)
           mw_ns3dten(islot,K) = mw_ns3dten(islot,K)+mw_ni3d(islot,K)/DT+   mw_ni3dten(islot,K)
           mw_qi3dten(islot,K) = -mw_qi3d(islot,K)/DT
           mw_ni3dten(islot,K) = -mw_ni3d(islot,K)/DT
        END IF
        END IF

! hm add tendencies here, then call sizeparameter
! to ensure consisitency between mixing ratio and number concentration

          mw_qc3d(islot,k)        = mw_qc3d(islot,k)+mw_qc3dten(islot,k)*DT
          mw_qi3d(islot,k)        = mw_qi3d(islot,k)+mw_qi3dten(islot,k)*DT
          mw_qni3d(islot,k)        = mw_qni3d(islot,k)+mw_qni3dten(islot,k)*DT
          mw_qr3d(islot,k)        = mw_qr3d(islot,k)+mw_qr3dten(islot,k)*DT
          mw_nc3d(islot,k)        = mw_nc3d(islot,k)+mw_nc3dten(islot,k)*DT
          mw_ni3d(islot,k)        = mw_ni3d(islot,k)+mw_ni3dten(islot,k)*DT
          mw_ns3d(islot,k)        = mw_ns3d(islot,k)+mw_ns3dten(islot,k)*DT
          mw_nr3d(islot,k)        = mw_nr3d(islot,k)+mw_nr3dten(islot,k)*DT

          IF (IGRAUP.EQ.0) THEN
          mw_qg3d(islot,k)        = mw_qg3d(islot,k)+mw_qg3dten(islot,k)*DT
          mw_ng3d(islot,k)        = mw_ng3d(islot,k)+mw_ng3dten(islot,k)*DT
          END IF

! ADD TEMPERATURE AND WATER VAPOR TENDENCIES FROM MICROPHYSICS
          mw_t3d(islot,K)         = mw_t3d(islot,K)+mw_t3dten(islot,k)*DT
          mw_qv3d(islot,K)        = mw_qv3d(islot,K)+mw_qv3dten(islot,k)*DT

! SATURATION VAPOR PRESSURE AND MIXING RATIO

! hm, add fix for low pressure, 5/12/10
            mw_evs(islot,K) = min(0.99*mw_pres(islot,k),POLYSVP(mw_t3d(islot,K),0))   ! PA
            mw_eis(islot,K) = min(0.99*mw_pres(islot,k),POLYSVP(mw_t3d(islot,K),1))   ! PA

! MAKE SURE ICE SATURATION DOESN'T EXCEED WATER SAT. NEAR FREEZING

            IF (mw_eis(islot,K).GT.mw_evs(islot,K)) mw_eis(islot,K) = mw_evs(islot,K)

            mw_qvs(islot,K) = EP_2*mw_evs(islot,K)/(mw_pres(islot,K)-mw_evs(islot,K))
            mw_qvi(islot,K) = EP_2*mw_eis(islot,K)/(mw_pres(islot,K)-mw_eis(islot,K))

            mw_qvqvs(islot,K) = mw_qv3d(islot,K)/mw_qvs(islot,K)
            mw_qvqvsi(islot,K) = mw_qv3d(islot,K)/mw_qvi(islot,K)

! AT SUBSATURATION, REMOVE SMALL AMOUNTS OF CLOUD/PRECIP WATER
! hm 7/9/09 change limit to 1.e-8

             IF (mw_qvqvs(islot,K).LT.0.9) THEN
               IF (mw_qr3d(islot,K).LT.1.E-8) THEN
                  mw_qv3d(islot,K)=mw_qv3d(islot,K)+mw_qr3d(islot,K)
                  mw_t3d(islot,K)=mw_t3d(islot,K)-mw_qr3d(islot,K)*mw_xxlv(islot,K)/mw_cpm(islot,K)
                  mw_qr3d(islot,K)=0.
               END IF
               IF (mw_qc3d(islot,K).LT.1.E-8) THEN
                  mw_qv3d(islot,K)=mw_qv3d(islot,K)+mw_qc3d(islot,K)
                  mw_t3d(islot,K)=mw_t3d(islot,K)-mw_qc3d(islot,K)*mw_xxlv(islot,K)/mw_cpm(islot,K)
                  mw_qc3d(islot,K)=0.
               END IF
             END IF

             IF (mw_qvqvsi(islot,K).LT.0.9) THEN
               IF (mw_qi3d(islot,K).LT.1.E-8) THEN
                  mw_qv3d(islot,K)=mw_qv3d(islot,K)+mw_qi3d(islot,K)
                  mw_t3d(islot,K)=mw_t3d(islot,K)-mw_qi3d(islot,K)*mw_xxls(islot,K)/mw_cpm(islot,K)
                  mw_qi3d(islot,K)=0.
               END IF
               IF (mw_qni3d(islot,K).LT.1.E-8) THEN
                  mw_qv3d(islot,K)=mw_qv3d(islot,K)+mw_qni3d(islot,K)
                  mw_t3d(islot,K)=mw_t3d(islot,K)-mw_qni3d(islot,K)*mw_xxls(islot,K)/mw_cpm(islot,K)
                  mw_qni3d(islot,K)=0.
               END IF
               IF (mw_qg3d(islot,K).LT.1.E-8) THEN
                  mw_qv3d(islot,K)=mw_qv3d(islot,K)+mw_qg3d(islot,K)
                  mw_t3d(islot,K)=mw_t3d(islot,K)-mw_qg3d(islot,K)*mw_xxls(islot,K)/mw_cpm(islot,K)
                  mw_qg3d(islot,K)=0.
               END IF
             END IF

!..................................................................
! IF MIXING RATIO < QSMALL SET MIXING RATIO AND NUMBER CONC TO ZERO

       IF (mw_qc3d(islot,K).LT.QSMALL) THEN
         mw_qc3d(islot,K) = 0.
         mw_nc3d(islot,K) = 0.
       END IF
       IF (mw_qr3d(islot,K).LT.QSMALL) THEN
         mw_qr3d(islot,K) = 0.
         mw_nr3d(islot,K) = 0.
       END IF
       IF (mw_qi3d(islot,K).LT.QSMALL) THEN
         mw_qi3d(islot,K) = 0.
         mw_ni3d(islot,K) = 0.
       END IF
       IF (mw_qni3d(islot,K).LT.QSMALL) THEN
         mw_qni3d(islot,K) = 0.
         mw_ns3d(islot,K) = 0.
       END IF
       IF (mw_qg3d(islot,K).LT.QSMALL) THEN
         mw_qg3d(islot,K) = 0.
         mw_ng3d(islot,K) = 0.
       END IF

!..................................
! IF THERE IS NO CLOUD/PRECIP WATER, THEN SKIP CALCULATIONS

            IF (mw_qc3d(islot,K).LT.QSMALL.AND.mw_qi3d(islot,K).LT.QSMALL.AND.mw_qni3d(islot,K).LT.QSMALL &
                 .AND.mw_qr3d(islot,K).LT.QSMALL.AND.mw_qg3d(islot,K).LT.QSMALL) GOTO 500

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
! CALCULATE INSTANTANEOUS PROCESSES

! ADD MELTING OF CLOUD ICE TO FORM RAIN

        IF (mw_qi3d(islot,K).GE.QSMALL.AND.mw_t3d(islot,K).GE.273.15) THEN
           mw_qr3d(islot,K) = mw_qr3d(islot,K)+mw_qi3d(islot,K)
           mw_t3d(islot,K) = mw_t3d(islot,K)-mw_qi3d(islot,K)*mw_xlf(islot,K)/mw_cpm(islot,K)
#if (WRF_CHEM == 1)
           mw_tqimelt(islot,K)=mw_qi3d(islot,K)/DT
#endif
           mw_qi3d(islot,K) = 0.
           mw_nr3d(islot,K) = mw_nr3d(islot,K)+mw_ni3d(islot,K)
           mw_ni3d(islot,K) = 0.
        END IF

! ****SENSITIVITY - NO ICE
        IF (ILIQ.EQ.1) GOTO 778

! HOMOGENEOUS FREEZING OF CLOUD WATER

        IF (mw_t3d(islot,K).LE.233.15.AND.mw_qc3d(islot,K).GE.QSMALL) THEN
           mw_qi3d(islot,K)=mw_qi3d(islot,K)+mw_qc3d(islot,K)
           mw_t3d(islot,K)=mw_t3d(islot,K)+mw_qc3d(islot,K)*mw_xlf(islot,K)/mw_cpm(islot,K)
           mw_qc3d(islot,K)=0.
           mw_ni3d(islot,K)=mw_ni3d(islot,K)+mw_nc3d(islot,K)
           mw_nc3d(islot,K)=0.
        END IF

! HOMOGENEOUS FREEZING OF RAIN

        IF (IGRAUP.EQ.0) THEN

        IF (mw_t3d(islot,K).LE.233.15.AND.mw_qr3d(islot,K).GE.QSMALL) THEN
           mw_qg3d(islot,K) = mw_qg3d(islot,K)+mw_qr3d(islot,K)
           mw_t3d(islot,K) = mw_t3d(islot,K)+mw_qr3d(islot,K)*mw_xlf(islot,K)/mw_cpm(islot,K)
           mw_qr3d(islot,K) = 0.
           mw_ng3d(islot,K) = mw_ng3d(islot,K)+ mw_nr3d(islot,K)
           mw_nr3d(islot,K) = 0.
        END IF

        ELSE IF (IGRAUP.EQ.1) THEN

        IF (mw_t3d(islot,K).LE.233.15.AND.mw_qr3d(islot,K).GE.QSMALL) THEN
           mw_qni3d(islot,K) = mw_qni3d(islot,K)+mw_qr3d(islot,K)
           mw_t3d(islot,K) = mw_t3d(islot,K)+mw_qr3d(islot,K)*mw_xlf(islot,K)/mw_cpm(islot,K)
           mw_qr3d(islot,K) = 0.
           mw_ns3d(islot,K) = mw_ns3d(islot,K)+mw_nr3d(islot,K)
           mw_nr3d(islot,K) = 0.
        END IF

        END IF

 778    CONTINUE

! MAKE SURE NUMBER CONCENTRATIONS AREN'T NEGATIVE

      mw_ni3d(islot,K) = MAX(0.,mw_ni3d(islot,K))
      mw_ns3d(islot,K) = MAX(0.,mw_ns3d(islot,K))
      mw_nc3d(islot,K) = MAX(0.,mw_nc3d(islot,K))
      mw_nr3d(islot,K) = MAX(0.,mw_nr3d(islot,K))
      mw_ng3d(islot,K) = MAX(0.,mw_ng3d(islot,K))

!......................................................................
! CLOUD ICE

      IF (mw_qi3d(islot,K).GE.QSMALL) THEN
         mw_lami(islot,K) = (CONS12*                 &
              mw_ni3d(islot,K)/mw_qi3d(islot,K))**(1./DI)

! CHECK FOR SLOPE

! ADJUST VARS

      IF (mw_lami(islot,K).LT.LAMMINI) THEN

      mw_lami(islot,K) = LAMMINI

      mw_n0i(islot,K) = mw_lami(islot,K)**4*mw_qi3d(islot,K)/CONS12

      mw_ni3d(islot,K) = mw_n0i(islot,K)/mw_lami(islot,K)
      ELSE IF (mw_lami(islot,K).GT.LAMMAXI) THEN
      mw_lami(islot,K) = LAMMAXI
      mw_n0i(islot,K) = mw_lami(islot,K)**4*mw_qi3d(islot,K)/CONS12

      mw_ni3d(islot,K) = mw_n0i(islot,K)/mw_lami(islot,K)
      END IF
      END IF

!......................................................................
! RAIN

      IF (mw_qr3d(islot,K).GE.QSMALL) THEN
      mw_lamr(islot,K) = (PI*RHOW*mw_nr3d(islot,K)/mw_qr3d(islot,K))**(1./3.)

! CHECK FOR SLOPE

! ADJUST VARS

      IF (mw_lamr(islot,K).LT.LAMMINR) THEN

      mw_lamr(islot,K) = LAMMINR

      mw_n0rr(islot,K) = mw_lamr(islot,K)**4*mw_qr3d(islot,K)/(PI*RHOW)

      mw_nr3d(islot,K) = mw_n0rr(islot,K)/mw_lamr(islot,K)
      ELSE IF (mw_lamr(islot,K).GT.LAMMAXR) THEN
      mw_lamr(islot,K) = LAMMAXR
      mw_n0rr(islot,K) = mw_lamr(islot,K)**4*mw_qr3d(islot,K)/(PI*RHOW)

      mw_nr3d(islot,K) = mw_n0rr(islot,K)/mw_lamr(islot,K)
      END IF

      END IF

!......................................................................
! CLOUD DROPLETS

! MARTIN ET AL. (1994) FORMULA FOR PGAM
! PHASE 58: ONLY FOR PREDICTED DROPLET NUMBER (iinum = 0). WITH iinum = 1 THE BLOCK ONLY CHANGES PGAM, LAMC (NOT
! READ AFTERWARDS) AND NC3D, WHICH IS RESET TO THE CONSTANT AT THE END OF THIS LOOP

      IF (iinum.EQ.0 .AND. mw_qc3d(islot,K).GE.QSMALL) THEN

         DUM = mw_pres(islot,K)/(287.15*mw_t3d(islot,K))
         mw_pgam(islot,K)=0.0005714*(mw_nc3d(islot,K)/1.E6*DUM)+0.2714
         mw_pgam(islot,K)=1./(mw_pgam(islot,K)**2)-1.
         mw_pgam(islot,K)=MAX(mw_pgam(islot,K),2.)
         mw_pgam(islot,K)=MIN(mw_pgam(islot,K),10.)

! CALCULATE LAMC

      mw_lamc(islot,K) = (CONS26*mw_nc3d(islot,K)*GAMMA(mw_pgam(islot,K)+4.)/   &
                 (mw_qc3d(islot,K)*GAMMA(mw_pgam(islot,K)+1.)))**(1./3.)

! LAMMIN, 60 MICRON DIAMETER
! LAMMAX, 1 MICRON

      LAMMIN = (mw_pgam(islot,K)+1.)/60.E-6
      LAMMAX = (mw_pgam(islot,K)+1.)/1.E-6

      IF (mw_lamc(islot,K).LT.LAMMIN) THEN
      mw_lamc(islot,K) = LAMMIN
      mw_nc3d(islot,K) = EXP(3.*LOG(mw_lamc(islot,K))+LOG(mw_qc3d(islot,K))+              &
                LOG(GAMMA(mw_pgam(islot,K)+1.))-LOG(GAMMA(mw_pgam(islot,K)+4.)))/CONS26

      ELSE IF (mw_lamc(islot,K).GT.LAMMAX) THEN
      mw_lamc(islot,K) = LAMMAX
      mw_nc3d(islot,K) = EXP(3.*LOG(mw_lamc(islot,K))+LOG(mw_qc3d(islot,K))+              &
                LOG(GAMMA(mw_pgam(islot,K)+1.))-LOG(GAMMA(mw_pgam(islot,K)+4.)))/CONS26

      END IF

      END IF

!......................................................................
! SNOW

      IF (mw_qni3d(islot,K).GE.QSMALL) THEN
      mw_lams(islot,K) = (CONS1*mw_ns3d(islot,K)/mw_qni3d(islot,K))**(1./DS)

! CHECK FOR SLOPE

! ADJUST VARS

      IF (mw_lams(islot,K).LT.LAMMINS) THEN
      mw_lams(islot,K) = LAMMINS
      mw_n0s(islot,K) = mw_lams(islot,K)**4*mw_qni3d(islot,K)/CONS1

      mw_ns3d(islot,K) = mw_n0s(islot,K)/mw_lams(islot,K)

      ELSE IF (mw_lams(islot,K).GT.LAMMAXS) THEN

      mw_lams(islot,K) = LAMMAXS
      mw_n0s(islot,K) = mw_lams(islot,K)**4*mw_qni3d(islot,K)/CONS1
      mw_ns3d(islot,K) = mw_n0s(islot,K)/mw_lams(islot,K)
      END IF

      END IF

!......................................................................
! GRAUPEL

      IF (mw_qg3d(islot,K).GE.QSMALL) THEN
      mw_lamg(islot,K) = (CONS2*mw_ng3d(islot,K)/mw_qg3d(islot,K))**(1./DG)

! CHECK FOR SLOPE

! ADJUST VARS

      IF (mw_lamg(islot,K).LT.LAMMING) THEN
      mw_lamg(islot,K) = LAMMING
      mw_n0g(islot,K) = mw_lamg(islot,K)**4*mw_qg3d(islot,K)/CONS2

      mw_ng3d(islot,K) = mw_n0g(islot,K)/mw_lamg(islot,K)

      ELSE IF (mw_lamg(islot,K).GT.LAMMAXG) THEN

      mw_lamg(islot,K) = LAMMAXG
      mw_n0g(islot,K) = mw_lamg(islot,K)**4*mw_qg3d(islot,K)/CONS2

      mw_ng3d(islot,K) = mw_n0g(islot,K)/mw_lamg(islot,K)
      END IF

      END IF

 500  CONTINUE

! CALCULATE EFFECTIVE RADIUS

! HM ADD 1/10/06, ADD UPPER BOUND ON ICE NUMBER, THIS IS NEEDED
! TO PREVENT VERY LARGE ICE NUMBER DUE TO HOMOGENEOUS FREEZING
! OF DROPLETS, ESPECIALLY WHEN INUM = 1, SET MAX AT 10 CM-3
!          NI3D(K) = MIN(NI3D(K),10.E6/RHO(K))
! HM, 12/28/12, LOWER MAXIMUM ICE CONCENTRATION TO ADDRESS PROBLEM
! OF EXCESSIVE AND PERSISTENT ANVIL
! NOTE: THIS MAY CHANGE/REDUCE SENSITIVITY TO AEROSOL/CCN CONCENTRATION
          mw_ni3d(islot,K) = MIN(mw_ni3d(islot,K),0.3E6/mw_rho(islot,K))

! ADD BOUND ON DROPLET NUMBER - CANNOT EXCEED AEROSOL CONCENTRATION
          IF (iinum.EQ.0.AND.IACT.EQ.2) THEN
          mw_nc3d(islot,K) = MIN(mw_nc3d(islot,K),(NANEW1+NANEW2)/mw_rho(islot,K))
          END IF
! SWITCH FOR CONSTANT DROPLET NUMBER
          IF (iinum.EQ.1) THEN 
! CHANGE NDCNST FROM CM-3 TO KG-1
             mw_nc3d(islot,K) = NDCNST*1.E6/mw_rho(islot,K)
          END IF

      END DO !!! K LOOP
      GOTO 400

! PHASE 58, iphase 2: THE SUBSTEPS OF SPECIES isp FOR THIS COLUMN, WITH THE STATEMENTS OF THE LOOP ABOVE. A SPECIES
! ONLY READS AND WRITES ITS OWN FALL SPEED, CONTENT, FALLOUT AND TENDENCY ROWS (AND READS DZQ, RHO), SO THE FIVE
! SPECIES OF A COLUMN CAN RUN AT THE SAME TIME. THE LOWEST-LEVEL MASS FLUX OF EVERY SUBSTEP IS KEPT FOR THE SUMS.
 620  CONTINUE
      NSTEP = morr_ns(islot)
      IF (NSTEP.LT.1) GOTO 400
      IF (isp.EQ.1) THEN
      KSR = morr_ks(islot,1)
      IF (KSR.LT.KTS) THEN
      DO N = 1,NSTEP
      morr_pf(islot,N,1) = 0.
      END DO
      ELSE
      DO N = 1,NSTEP
      DO K = KTS,MIN(KSR+1,KTE)
      mw_faloutr(islot,K) = mw_fr(islot,K)*mw_dumr(islot,K)
      mw_faloutnr(islot,K) = mw_fnr(islot,K)*mw_dumfnr(islot,K)
      END DO
      IF (KSR.EQ.KTE) THEN
      K = KTE
      FALTNDR = mw_faloutr(islot,K)/mw_dzq(islot,k)
      FALTNDNR = mw_faloutnr(islot,K)/mw_dzq(islot,k)
      mw_qrsten(islot,K) = mw_qrsten(islot,K)-FALTNDR/NSTEP/mw_rho(islot,k)
      mw_nr3dten(islot,K) = mw_nr3dten(islot,K)-FALTNDNR/NSTEP/mw_rho(islot,k)
      mw_dumr(islot,K) = mw_dumr(islot,K)-FALTNDR*DT/NSTEP
      mw_dumfnr(islot,K) = mw_dumfnr(islot,K)-FALTNDNR*DT/NSTEP
      END IF
      DO K = MIN(KSR,KTE-1),KTS,-1
      FALTNDR = (mw_faloutr(islot,K+1)-mw_faloutr(islot,K))/mw_dzq(islot,K)
      FALTNDNR = (mw_faloutnr(islot,K+1)-mw_faloutnr(islot,K))/mw_dzq(islot,K)
      mw_qrsten(islot,K) = mw_qrsten(islot,K)+FALTNDR/NSTEP/mw_rho(islot,k)
      mw_nr3dten(islot,K) = mw_nr3dten(islot,K)+FALTNDNR/NSTEP/mw_rho(islot,k)
      mw_dumr(islot,K) = mw_dumr(islot,K)+FALTNDR*DT/NSTEP
      mw_dumfnr(islot,K) = mw_dumfnr(islot,K)+FALTNDNR*DT/NSTEP
      END DO
      morr_pf(islot,N,1) = mw_faloutr(islot,KTS)
      END DO
      END IF
      END IF
      IF (isp.EQ.2) THEN
      KSI = morr_ks(islot,2)
      IF (KSI.LT.KTS) THEN
      DO N = 1,NSTEP
      morr_pf(islot,N,2) = 0.
      END DO
      ELSE
      DO N = 1,NSTEP
      DO K = KTS,MIN(KSI+1,KTE)
      mw_falouti(islot,K) = mw_fi(islot,K)*mw_dumi(islot,K)
      mw_faloutni(islot,K) = mw_fni(islot,K)*mw_dumfni(islot,K)
      END DO
      IF (KSI.EQ.KTE) THEN
      K = KTE
      FALTNDI = mw_falouti(islot,K)/mw_dzq(islot,k)
      FALTNDNI = mw_faloutni(islot,K)/mw_dzq(islot,k)
      mw_qisten(islot,K) = mw_qisten(islot,K)-FALTNDI/NSTEP/mw_rho(islot,k)
      mw_ni3dten(islot,K) = mw_ni3dten(islot,K)-FALTNDNI/NSTEP/mw_rho(islot,k)
      mw_dumi(islot,K) = mw_dumi(islot,K)-FALTNDI*DT/NSTEP
      mw_dumfni(islot,K) = mw_dumfni(islot,K)-FALTNDNI*DT/NSTEP
      END IF
      DO K = MIN(KSI,KTE-1),KTS,-1
      FALTNDI = (mw_falouti(islot,K+1)-mw_falouti(islot,K))/mw_dzq(islot,K)
      FALTNDNI = (mw_faloutni(islot,K+1)-mw_faloutni(islot,K))/mw_dzq(islot,K)
      mw_qisten(islot,K) = mw_qisten(islot,K)+FALTNDI/NSTEP/mw_rho(islot,k)
      mw_ni3dten(islot,K) = mw_ni3dten(islot,K)+FALTNDNI/NSTEP/mw_rho(islot,k)
      mw_dumi(islot,K) = mw_dumi(islot,K)+FALTNDI*DT/NSTEP
      mw_dumfni(islot,K) = mw_dumfni(islot,K)+FALTNDNI*DT/NSTEP
      END DO
      morr_pf(islot,N,2) = mw_falouti(islot,KTS)
      END DO
      END IF
      END IF
      IF (isp.EQ.3) THEN
      KSS = morr_ks(islot,3)
      IF (KSS.LT.KTS) THEN
      DO N = 1,NSTEP
      morr_pf(islot,N,3) = 0.
      END DO
      ELSE
      DO N = 1,NSTEP
      DO K = KTS,MIN(KSS+1,KTE)
      mw_falouts(islot,K) = mw_fs(islot,K)*mw_dumqs(islot,K)
      mw_faloutns(islot,K) = mw_fns(islot,K)*mw_dumfns(islot,K)
      END DO
      IF (KSS.EQ.KTE) THEN
      K = KTE
      FALTNDS = mw_falouts(islot,K)/mw_dzq(islot,k)
      FALTNDNS = mw_faloutns(islot,K)/mw_dzq(islot,k)
      mw_qnisten(islot,K) = mw_qnisten(islot,K)-FALTNDS/NSTEP/mw_rho(islot,k)
      mw_ns3dten(islot,K) = mw_ns3dten(islot,K)-FALTNDNS/NSTEP/mw_rho(islot,k)
      mw_dumqs(islot,K) = mw_dumqs(islot,K)-FALTNDS*DT/NSTEP
      mw_dumfns(islot,K) = mw_dumfns(islot,K)-FALTNDNS*DT/NSTEP
      END IF
      DO K = MIN(KSS,KTE-1),KTS,-1
      FALTNDS = (mw_falouts(islot,K+1)-mw_falouts(islot,K))/mw_dzq(islot,K)
      FALTNDNS = (mw_faloutns(islot,K+1)-mw_faloutns(islot,K))/mw_dzq(islot,K)
      mw_qnisten(islot,K) = mw_qnisten(islot,K)+FALTNDS/NSTEP/mw_rho(islot,k)
      mw_ns3dten(islot,K) = mw_ns3dten(islot,K)+FALTNDNS/NSTEP/mw_rho(islot,k)
      mw_dumqs(islot,K) = mw_dumqs(islot,K)+FALTNDS*DT/NSTEP
      mw_dumfns(islot,K) = mw_dumfns(islot,K)+FALTNDNS*DT/NSTEP
      END DO
      morr_pf(islot,N,3) = mw_falouts(islot,KTS)
      END DO
      END IF
      END IF
      IF (isp.EQ.4) THEN
      KSC = morr_ks(islot,4)
      IF (KSC.LT.KTS) THEN
      DO N = 1,NSTEP
      morr_pf(islot,N,4) = 0.
      END DO
      ELSE
      DO N = 1,NSTEP
      DO K = KTS,MIN(KSC+1,KTE)
      mw_faloutc(islot,K) = mw_fc(islot,K)*mw_dumc(islot,K)
      mw_faloutnc(islot,K) = mw_fnc(islot,K)*mw_dumfnc(islot,K)
      END DO
      IF (KSC.EQ.KTE) THEN
      K = KTE
      FALTNDC = mw_faloutc(islot,K)/mw_dzq(islot,k)
      FALTNDNC = mw_faloutnc(islot,K)/mw_dzq(islot,k)
      mw_qcsten(islot,K) = mw_qcsten(islot,K)-FALTNDC/NSTEP/mw_rho(islot,k)
      mw_nc3dten(islot,K) = mw_nc3dten(islot,K)-FALTNDNC/NSTEP/mw_rho(islot,k)
      mw_dumc(islot,K) = mw_dumc(islot,K)-FALTNDC*DT/NSTEP
      mw_dumfnc(islot,K) = mw_dumfnc(islot,K)-FALTNDNC*DT/NSTEP
      END IF
      DO K = MIN(KSC,KTE-1),KTS,-1
      FALTNDC = (mw_faloutc(islot,K+1)-mw_faloutc(islot,K))/mw_dzq(islot,K)
      FALTNDNC = (mw_faloutnc(islot,K+1)-mw_faloutnc(islot,K))/mw_dzq(islot,K)
      mw_qcsten(islot,K) = mw_qcsten(islot,K)+FALTNDC/NSTEP/mw_rho(islot,k)
      mw_nc3dten(islot,K) = mw_nc3dten(islot,K)+FALTNDNC/NSTEP/mw_rho(islot,k)
      mw_dumc(islot,K) = mw_dumc(islot,K)+FALTNDC*DT/NSTEP
      mw_dumfnc(islot,K) = mw_dumfnc(islot,K)+FALTNDNC*DT/NSTEP
      END DO
      morr_pf(islot,N,4) = mw_faloutc(islot,KTS)
      END DO
      END IF
      END IF
      IF (isp.EQ.5) THEN
      KSG = morr_ks(islot,5)
      IF (KSG.LT.KTS) THEN
      DO N = 1,NSTEP
      morr_pf(islot,N,5) = 0.
      END DO
      ELSE
      DO N = 1,NSTEP
      DO K = KTS,MIN(KSG+1,KTE)
      mw_faloutg(islot,K) = mw_fg(islot,K)*mw_dumg(islot,K)
      mw_faloutng(islot,K) = mw_fng(islot,K)*mw_dumfng(islot,K)
      END DO
      IF (KSG.EQ.KTE) THEN
      K = KTE
      FALTNDG = mw_faloutg(islot,K)/mw_dzq(islot,k)
      FALTNDNG = mw_faloutng(islot,K)/mw_dzq(islot,k)
      mw_qgsten(islot,K) = mw_qgsten(islot,K)-FALTNDG/NSTEP/mw_rho(islot,k)
      mw_ng3dten(islot,K) = mw_ng3dten(islot,K)-FALTNDNG/NSTEP/mw_rho(islot,k)
      mw_dumg(islot,K) = mw_dumg(islot,K)-FALTNDG*DT/NSTEP
      mw_dumfng(islot,K) = mw_dumfng(islot,K)-FALTNDNG*DT/NSTEP
      END IF
      DO K = MIN(KSG,KTE-1),KTS,-1
      FALTNDG = (mw_faloutg(islot,K+1)-mw_faloutg(islot,K))/mw_dzq(islot,K)
      FALTNDNG = (mw_faloutng(islot,K+1)-mw_faloutng(islot,K))/mw_dzq(islot,K)
      mw_qgsten(islot,K) = mw_qgsten(islot,K)+FALTNDG/NSTEP/mw_rho(islot,k)
      mw_ng3dten(islot,K) = mw_ng3dten(islot,K)+FALTNDNG/NSTEP/mw_rho(islot,k)
      mw_dumg(islot,K) = mw_dumg(islot,K)+FALTNDG*DT/NSTEP
      mw_dumfng(islot,K) = mw_dumfng(islot,K)+FALTNDNG*DT/NSTEP
      END DO
      morr_pf(islot,N,5) = mw_faloutg(islot,KTS)
      END DO
      END IF
      END IF
      GOTO 400

! PHASE 58, iphase 3: THE PRECIPITATION SUMS OF THE SUBSTEP LOOP, SUBSTEP BY SUBSTEP AND WITH THE SPECIES IN THE SAME
! ORDER AS THERE (morr_pf(,N,1..5) = LOWEST-LEVEL FLUX OF RAIN, CLOUD ICE, SNOW, CLOUD WATER, GRAUPEL), THEN THE
! FINAL K LOOP.
 630  CONTINUE
      KTOP1 = morr_kt(islot)
      PRECRT = 0.
      SNOWRT = 0.
      SNOWPRT = 0.
      GRPLPRT = 0.
      IF (KTOP1.LT.KTS) GOTO 400
      NSTEP = morr_ns(islot)
      IF (NSTEP.LT.0) THEN
      PRECRT = morr_pf(islot,1,1)
      SNOWRT = morr_pf(islot,2,1)
      SNOWPRT = morr_pf(islot,3,1)
      GRPLPRT = morr_pf(islot,4,1)
      ELSE
      DO N = 1,NSTEP
        PRECRT = PRECRT+(morr_pf(islot,N,1)+morr_pf(islot,N,4)+morr_pf(islot,N,3)+morr_pf(islot,N,2)+ &
           morr_pf(islot,N,5))  &
                     *DT/NSTEP
        SNOWRT = SNOWRT+(morr_pf(islot,N,3)+morr_pf(islot,N,2)+morr_pf(islot,N,5))*DT/NSTEP
        SNOWPRT = SNOWPRT+(morr_pf(islot,N,2)+morr_pf(islot,N,3))*DT/NSTEP
        GRPLPRT = GRPLPRT+(morr_pf(islot,N,5))*DT/NSTEP
      END DO
      END IF
      GOTO 640

 400         CONTINUE

! ALL DONE !!!!!!!!!!!
      RETURN
      END SUBROUTINE MORR_TWO_MOMENT_MICRO_DEV

!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC

      REAL FUNCTION POLYSVP (T,TYPE)
!$acc routine seq

!-------------------------------------------

!  COMPUTE SATURATION VAPOR PRESSURE

!  POLYSVP RETURNED IN UNITS OF PA.
!  T IS INPUT IN UNITS OF K.
!  TYPE REFERS TO SATURATION WITH RESPECT TO LIQUID (0) OR ICE (1)

! REPLACE GOFF-GRATCH WITH FASTER FORMULATION FROM FLATAU ET AL. 1992, TABLE 4 (RIGHT-HAND COLUMN)

      IMPLICIT NONE

      REAL DUM
      REAL, VALUE :: T
      INTEGER, VALUE :: TYPE
! ice
      real, parameter :: a0i = 6.11147274, a1i = 0.503160820, a2i = 0.188439774e-1, &
        a3i = 0.420895665e-3, a4i = 0.615021634e-5, a5i = 0.602588177e-7, &
        a6i = 0.385852041e-9, a7i = 0.146898966e-11, a8i = 0.252751365e-14

! liquid
      real, parameter :: a0 = 6.11239921, a1 = 0.443987641, a2 = 0.142986287e-1, &
        a3 = 0.264847430e-3, a4 = 0.302950461e-5, a5 = 0.206739458e-7, &
        a6 = 0.640689451e-10, a7 = -0.952447341e-13, a8 = -0.976195544e-15

! V1.7
      real dt

! ICE

      IF (TYPE.EQ.1) THEN

!         POLYSVP = 10.**(-9.09718*(273.16/T-1.)-3.56654*                &
!          LOG10(273.16/T)+0.876793*(1.-T/273.16)+						&
!          LOG10(6.1071))*100.
! hm 11/16/20, use Goff-Gratch for T < 195.8 K and Flatau et al. equal or above 195.8 K
      if (t.ge.195.8) then
         dt=t-273.15
         polysvp = a0i + dt*(a1i+dt*(a2i+dt*(a3i+dt*(a4i+dt*(a5i+dt*(a6i+dt*(a7i+a8i*dt))))))) 
         polysvp = polysvp*100.
      else

         polysvp = 10.**(-9.09718*(273.16/t-1.)-3.56654* &
          alog10(273.16/t)+0.876793*(1.-t/273.16)+ &
          alog10(6.1071))*100.

      end if

      END IF

! LIQUID

      IF (TYPE.EQ.0) THEN

!         POLYSVP = 10.**(-7.90298*(373.16/T-1.)+                        &
!             5.02808*LOG10(373.16/T)-									&
!             1.3816E-7*(10**(11.344*(1.-T/373.16))-1.)+				&
!             8.1328E-3*(10**(-3.49149*(373.16/T-1.))-1.)+				&
!             LOG10(1013.246))*100.
! hm 11/16/20, use Goff-Gratch for T < 202.0 K and Flatau et al. equal or above 202.0 K
      if (t.ge.202.0) then
         dt = t-273.15
         polysvp = a0 + dt*(a1+dt*(a2+dt*(a3+dt*(a4+dt*(a5+dt*(a6+dt*(a7+a8*dt)))))))
         polysvp = polysvp*100.
      else

! note: uncertain below -70 C, but produces physical values (non-negative) unlike flatau
         polysvp = 10.**(-7.90298*(373.16/t-1.)+ &
             5.02808*alog10(373.16/t)- &
             1.3816e-7*(10**(11.344*(1.-t/373.16))-1.)+ &
             8.1328e-3*(10**(-3.49149*(373.16/t-1.))-1.)+ &
             alog10(1013.246))*100.                      
      end if

      END IF


      END FUNCTION POLYSVP

!------------------------------------------------------------------------------

      REAL FUNCTION GAMMA(X)
!$acc routine seq
!----------------------------------------------------------------------
!
! THIS ROUTINE CALCULATES THE GAMMA FUNCTION FOR A REAL ARGUMENT X.
!   COMPUTATION IS BASED ON AN ALGORITHM OUTLINED IN REFERENCE 1.
!   THE PROGRAM USES RATIONAL FUNCTIONS THAT APPROXIMATE THE GAMMA
!   FUNCTION TO AT LEAST 20 SIGNIFICANT DECIMAL DIGITS.  COEFFICIENTS
!   FOR THE APPROXIMATION OVER THE INTERVAL (1,2) ARE UNPUBLISHED.
!   THOSE FOR THE APPROXIMATION FOR X .GE. 12 ARE FROM REFERENCE 2.
!   THE ACCURACY ACHIEVED DEPENDS ON THE ARITHMETIC SYSTEM, THE
!   COMPILER, THE INTRINSIC FUNCTIONS, AND PROPER SELECTION OF THE
!   MACHINE-DEPENDENT CONSTANTS.
!
!
!*******************************************************************
!*******************************************************************
!
! EXPLANATION OF MACHINE-DEPENDENT CONSTANTS
!
! BETA   - RADIX FOR THE FLOATING-POINT REPRESENTATION
! MAXEXP - THE SMALLEST POSITIVE POWER OF BETA THAT OVERFLOWS
! XBIG   - THE LARGEST ARGUMENT FOR WHICH GAMMA(X) IS REPRESENTABLE
!          IN THE MACHINE, I.E., THE SOLUTION TO THE EQUATION
!                  GAMMA(XBIG) = BETA**MAXEXP
! XINF   - THE LARGEST MACHINE REPRESENTABLE FLOATING-POINT NUMBER;
!          APPROXIMATELY BETA**MAXEXP
! EPS    - THE SMALLEST POSITIVE FLOATING-POINT NUMBER SUCH THAT
!          1.0+EPS .GT. 1.0
! XMININ - THE SMALLEST POSITIVE FLOATING-POINT NUMBER SUCH THAT
!          1/XMININ IS MACHINE REPRESENTABLE
!
!     APPROXIMATE VALUES FOR SOME IMPORTANT MACHINES ARE:
!
!                            BETA       MAXEXP        XBIG
!
! CRAY-1         (S.P.)        2         8191        966.961
! CYBER 180/855
!   UNDER NOS    (S.P.)        2         1070        177.803
! IEEE (IBM/XT,
!   SUN, ETC.)   (S.P.)        2          128        35.040
! IEEE (IBM/XT,
!   SUN, ETC.)   (D.P.)        2         1024        171.624
! IBM 3033       (D.P.)       16           63        57.574
! VAX D-FORMAT   (D.P.)        2          127        34.844
! VAX G-FORMAT   (D.P.)        2         1023        171.489
!
!                            XINF         EPS        XMININ
!
! CRAY-1         (S.P.)   5.45E+2465   7.11E-15    1.84E-2466
! CYBER 180/855
!   UNDER NOS    (S.P.)   1.26E+322    3.55E-15    3.14E-294
! IEEE (IBM/XT,
!   SUN, ETC.)   (S.P.)   3.40E+38     1.19E-7     1.18E-38
! IEEE (IBM/XT,
!   SUN, ETC.)   (D.P.)   1.79D+308    2.22D-16    2.23D-308
! IBM 3033       (D.P.)   7.23D+75     2.22D-16    1.39D-76
! VAX D-FORMAT   (D.P.)   1.70D+38     1.39D-17    5.88D-39
! VAX G-FORMAT   (D.P.)   8.98D+307    1.11D-16    1.12D-308
!
!*******************************************************************
!*******************************************************************
!
! ERROR RETURNS
!
!  THE PROGRAM RETURNS THE VALUE XINF FOR SINGULARITIES OR
!     WHEN OVERFLOW WOULD OCCUR.  THE COMPUTATION IS BELIEVED
!     TO BE FREE OF UNDERFLOW AND OVERFLOW.
!
!
!  INTRINSIC FUNCTIONS REQUIRED ARE:
!
!     INT, DBLE, EXP, LOG, REAL, SIN
!
!
! REFERENCES:  AN OVERVIEW OF SOFTWARE DEVELOPMENT FOR SPECIAL
!              FUNCTIONS   W. J. CODY, LECTURE NOTES IN MATHEMATICS,
!              506, NUMERICAL ANALYSIS DUNDEE, 1975, G. A. WATSON
!              (ED.), SPRINGER VERLAG, BERLIN, 1976.
!
!              COMPUTER APPROXIMATIONS, HART, ET. AL., WILEY AND
!              SONS, NEW YORK, 1968.
!
!  LATEST MODIFICATION: OCTOBER 12, 1989
!
!  AUTHORS: W. J. CODY AND L. STOLTZ
!           APPLIED MATHEMATICS DIVISION
!           ARGONNE NATIONAL LABORATORY
!           ARGONNE, IL 60439
!
!----------------------------------------------------------------------
      implicit none
      INTEGER I,N
      LOGICAL PARITY
      REAL                                                          &
          FACT,RES,SUM,                                             &
          XDEN,XNUM,Y,Y1,YSQ,Z
      REAL, VALUE :: X
!----------------------------------------------------------------------
!  MATHEMATICAL CONSTANTS
!----------------------------------------------------------------------
      REAL, PARAMETER :: ONE = 1.0E0, HALF = 0.5E0, TWELVE = 12.0E0, TWO = 2.0E0, ZERO = 0.0E0


!----------------------------------------------------------------------
!  MACHINE DEPENDENT PARAMETERS
!----------------------------------------------------------------------
      REAL, PARAMETER :: XBIG = 35.040E0, XMININ = 1.18E-38, EPS = 1.19E-7
      REAL, PARAMETER :: XINF = 3.4E38
!----------------------------------------------------------------------
!  NUMERATOR AND DENOMINATOR COEFFICIENTS FOR RATIONAL MINIMAX
!     APPROXIMATION OVER (1,2).
!----------------------------------------------------------------------
      REAL, DIMENSION(8), PARAMETER :: P = (/ &
             -1.71618513886549492533811E+0, 2.47656508055759199108314E+1, &
             -3.79804256470945635097577E+2, 6.29331155312818442661052E+2, &
             8.66966202790413211295064E+2, -3.14512729688483675254357E+4, &
             -3.61444134186911729807069E+4, 6.64561438202405440627855E+4 /)
      REAL, DIMENSION(8), PARAMETER :: Q = (/ &
             -3.08402300119738975254353E+1, 3.15350626979604161529144E+2, &
             -1.01515636749021914166146E+3, -3.10777167157231109440444E+3, &
             2.25381184209801510330112E+4, 4.75584627752788110767815E+3, &
             -1.34659959864969306392456E+5, -1.15132259675553483497211E+5 /)
!----------------------------------------------------------------------
!  COEFFICIENTS FOR MINIMAX APPROXIMATION OVER (12, INF).
!----------------------------------------------------------------------
      REAL, DIMENSION(7), PARAMETER :: C = (/ &
             -1.910444077728E-03, 8.4171387781295E-04, &
             -5.952379913043012E-04, 7.93650793500350248E-04, &
             -2.777777777777681622553E-03, 8.333333333333333331554247E-02, &
             5.7083835261E-03 /)
!----------------------------------------------------------------------
!  STATEMENT FUNCTIONS FOR CONVERSION BETWEEN INTEGER AND FLOAT
!----------------------------------------------------------------------
      PARITY=.FALSE.
      FACT=ONE
      N=0
      Y=X
      IF(Y.LE.ZERO)THEN
!----------------------------------------------------------------------
!  ARGUMENT IS NEGATIVE
!----------------------------------------------------------------------
        Y=-X
        Y1=AINT(Y)
        RES=Y-Y1
        IF(RES.NE.ZERO)THEN
          IF(Y1.NE.AINT(Y1*HALF)*TWO)PARITY=.TRUE.
          FACT=-PI/SIN(PI*RES)
          Y=Y+ONE
        ELSE
          RES=XINF
          GOTO 900
        ENDIF
      ENDIF
!----------------------------------------------------------------------
!  ARGUMENT IS POSITIVE
!----------------------------------------------------------------------
      IF(Y.LT.EPS)THEN
!----------------------------------------------------------------------
!  ARGUMENT .LT. EPS
!----------------------------------------------------------------------
        IF(Y.GE.XMININ)THEN
          RES=ONE/Y
        ELSE
          RES=XINF
          GOTO 900
        ENDIF
      ELSEIF(Y.LT.TWELVE)THEN
        Y1=Y
        IF(Y.LT.ONE)THEN
!----------------------------------------------------------------------
!  0.0 .LT. ARGUMENT .LT. 1.0
!----------------------------------------------------------------------
          Z=Y
          Y=Y+ONE
        ELSE
!----------------------------------------------------------------------
!  1.0 .LT. ARGUMENT .LT. 12.0, REDUCE ARGUMENT IF NECESSARY
!----------------------------------------------------------------------
          N=INT(Y)-1
          Y=Y-REAL(N)
          Z=Y-ONE
        ENDIF
!----------------------------------------------------------------------
!  EVALUATE APPROXIMATION FOR 1.0 .LT. ARGUMENT .LT. 2.0
!----------------------------------------------------------------------
        XNUM=ZERO
        XDEN=ONE
        DO I=1,8
          XNUM=(XNUM+P(I))*Z
          XDEN=XDEN*Z+Q(I)
        END DO
        RES=XNUM/XDEN+ONE
        IF(Y1.LT.Y)THEN
!----------------------------------------------------------------------
!  ADJUST RESULT FOR CASE  0.0 .LT. ARGUMENT .LT. 1.0
!----------------------------------------------------------------------
          RES=RES/Y1
        ELSEIF(Y1.GT.Y)THEN
!----------------------------------------------------------------------
!  ADJUST RESULT FOR CASE  2.0 .LT. ARGUMENT .LT. 12.0
!----------------------------------------------------------------------
          DO I=1,N
            RES=RES*Y
            Y=Y+ONE
          END DO
        ENDIF
      ELSE
!----------------------------------------------------------------------
!  EVALUATE FOR ARGUMENT .GE. 12.0,
!----------------------------------------------------------------------
        IF(Y.LE.XBIG)THEN
          YSQ=Y*Y
          SUM=C(7)
          DO I=1,6
            SUM=SUM/YSQ+C(I)
          END DO
          SUM=SUM/Y-Y+xxx
          SUM=SUM+(Y-HALF)*LOG(Y)
          RES=EXP(SUM)
        ELSE
          RES=XINF
          GOTO 900
        ENDIF
      ENDIF
!----------------------------------------------------------------------
!  FINAL ADJUSTMENTS AND RETURN
!----------------------------------------------------------------------
      IF(PARITY)RES=-RES
      IF(FACT.NE.ONE)RES=FACT/RES
  900 GAMMA=RES
      RETURN
! ---------- LAST LINE OF GAMMA ----------
      END FUNCTION GAMMA


      REAL FUNCTION DERF1(X)
      IMPLICIT NONE
      REAL X
      REAL, DIMENSION(0 : 64) :: A, B
      REAL W,T,Y
      INTEGER K,I
      DATA A/                                                 &
         0.00000000005958930743E0, -0.00000000113739022964E0, &
         0.00000001466005199839E0, -0.00000016350354461960E0, &
         0.00000164610044809620E0, -0.00001492559551950604E0, &
         0.00012055331122299265E0, -0.00085483269811296660E0, &
         0.00522397762482322257E0, -0.02686617064507733420E0, &
         0.11283791670954881569E0, -0.37612638903183748117E0, &
         1.12837916709551257377E0,	                          &
         0.00000000002372510631E0, -0.00000000045493253732E0, &
         0.00000000590362766598E0, -0.00000006642090827576E0, &
         0.00000067595634268133E0, -0.00000621188515924000E0, &
         0.00005103883009709690E0, -0.00037015410692956173E0, &
         0.00233307631218880978E0, -0.01254988477182192210E0, &
         0.05657061146827041994E0, -0.21379664776456006580E0, &
         0.84270079294971486929E0,							  &
         0.00000000000949905026E0, -0.00000000018310229805E0, &
         0.00000000239463074000E0, -0.00000002721444369609E0, &
         0.00000028045522331686E0, -0.00000261830022482897E0, &
         0.00002195455056768781E0, -0.00016358986921372656E0, &
         0.00107052153564110318E0, -0.00608284718113590151E0, &
         0.02986978465246258244E0, -0.13055593046562267625E0, &
         0.67493323603965504676E0, 							  &
         0.00000000000382722073E0, -0.00000000007421598602E0, &
         0.00000000097930574080E0, -0.00000001126008898854E0, &
         0.00000011775134830784E0, -0.00000111992758382650E0, &
         0.00000962023443095201E0, -0.00007404402135070773E0, &
         0.00050689993654144881E0, -0.00307553051439272889E0, &
         0.01668977892553165586E0, -0.08548534594781312114E0, &
         0.56909076642393639985E0,							  &
         0.00000000000155296588E0, -0.00000000003032205868E0, &
         0.00000000040424830707E0, -0.00000000471135111493E0, &
         0.00000005011915876293E0, -0.00000048722516178974E0, &
         0.00000430683284629395E0, -0.00003445026145385764E0, &
         0.00024879276133931664E0, -0.00162940941748079288E0, &
         0.00988786373932350462E0, -0.05962426839442303805E0, &
         0.49766113250947636708E0 /
      DATA (B(I), I = 0, 12) /                                  &
         -0.00000000029734388465E0,  0.00000000269776334046E0, 	&
         -0.00000000640788827665E0, -0.00000001667820132100E0,  &
         -0.00000021854388148686E0,  0.00000266246030457984E0, 	&
          0.00001612722157047886E0, -0.00025616361025506629E0, 	&
          0.00015380842432375365E0,  0.00815533022524927908E0, 	&
         -0.01402283663896319337E0, -0.19746892495383021487E0,  &
          0.71511720328842845913E0 /
      DATA (B(I), I = 13, 25) /                                 &
         -0.00000000001951073787E0, -0.00000000032302692214E0,  &
          0.00000000522461866919E0,  0.00000000342940918551E0, 	&
         -0.00000035772874310272E0,  0.00000019999935792654E0, 	&
          0.00002687044575042908E0, -0.00011843240273775776E0, 	&
         -0.00080991728956032271E0,  0.00661062970502241174E0, 	&
          0.00909530922354827295E0, -0.20160072778491013140E0, 	&
          0.51169696718727644908E0 /
      DATA (B(I), I = 26, 38) /                                 &
         0.00000000003147682272E0, -0.00000000048465972408E0,   &
         0.00000000063675740242E0,  0.00000003377623323271E0, 	&
        -0.00000015451139637086E0, -0.00000203340624738438E0, 	&
         0.00001947204525295057E0,  0.00002854147231653228E0, 	&
        -0.00101565063152200272E0,  0.00271187003520095655E0, 	&
         0.02328095035422810727E0, -0.16725021123116877197E0, 	&
         0.32490054966649436974E0 /
      DATA (B(I), I = 39, 51) /                                 &
         0.00000000002319363370E0, -0.00000000006303206648E0,   &
        -0.00000000264888267434E0,  0.00000002050708040581E0, 	&
         0.00000011371857327578E0, -0.00000211211337219663E0, 	&
         0.00000368797328322935E0,  0.00009823686253424796E0, 	&
        -0.00065860243990455368E0, -0.00075285814895230877E0, 	&
         0.02585434424202960464E0, -0.11637092784486193258E0, 	&
         0.18267336775296612024E0 /
      DATA (B(I), I = 52, 64) /                                 &
        -0.00000000000367789363E0,  0.00000000020876046746E0, 	&
        -0.00000000193319027226E0, -0.00000000435953392472E0, 	&
         0.00000018006992266137E0, -0.00000078441223763969E0, 	&
        -0.00000675407647949153E0,  0.00008428418334440096E0, 	&
        -0.00017604388937031815E0, -0.00239729611435071610E0, 	&
         0.02064129023876022970E0, -0.06905562880005864105E0,   &
         0.09084526782065478489E0 /
      W = ABS(X)
      IF (W .LT. 2.2D0) THEN
          T = W * W
          K = INT(T)
          T = T - K
          K = K * 13
          Y = ((((((((((((A(K) * T + A(K + 1)) * T +              &
              A(K + 2)) * T + A(K + 3)) * T + A(K + 4)) * T +     &
              A(K + 5)) * T + A(K + 6)) * T + A(K + 7)) * T +     &
              A(K + 8)) * T + A(K + 9)) * T + A(K + 10)) * T + 	  &
              A(K + 11)) * T + A(K + 12)) * W
      ELSE IF (W .LT. 6.9D0) THEN
          K = INT(W)
          T = W - K
          K = 13 * (K - 2)
          Y = (((((((((((B(K) * T + B(K + 1)) * T +               &
              B(K + 2)) * T + B(K + 3)) * T + B(K + 4)) * T + 	  &
              B(K + 5)) * T + B(K + 6)) * T + B(K + 7)) * T + 	  &
              B(K + 8)) * T + B(K + 9)) * T + B(K + 10)) * T + 	  &
              B(K + 11)) * T + B(K + 12)
          Y = Y * Y
          Y = Y * Y
          Y = Y * Y
          Y = 1 - Y * Y
      ELSE
          Y = 1
      END IF
      IF (X .LT. 0) Y = -Y
      DERF1 = Y
      END FUNCTION DERF1

!+---+-----------------------------------------------------------------+

      subroutine refl10cm_hm (qv1d, qr1d, nr1d, qs1d, ns1d, qg1d, ng1d, &
                      t1d, p1d, dBZ, kts, kte, ii, jj)

      IMPLICIT NONE

!..Sub arguments
      INTEGER, INTENT(IN):: kts, kte, ii, jj
      REAL, DIMENSION(kts:kte), INTENT(IN)::                            &
                      qv1d, qr1d, nr1d, qs1d, ns1d, qg1d, ng1d, t1d, p1d
      REAL, DIMENSION(kts:kte), INTENT(INOUT):: dBZ

!..Local variables
      REAL, DIMENSION(kts:kte):: temp, pres, qv, rho
      REAL, DIMENSION(kts:kte):: rr, nr, rs, ns, rg, ng

      DOUBLE PRECISION, DIMENSION(kts:kte):: ilamr, ilamg, ilams
      DOUBLE PRECISION, DIMENSION(kts:kte):: N0_r, N0_g, N0_s
      DOUBLE PRECISION:: lamr, lamg, lams
      LOGICAL, DIMENSION(kts:kte):: L_qr, L_qs, L_qg

      REAL, DIMENSION(kts:kte):: ze_rain, ze_snow, ze_graupel
      DOUBLE PRECISION:: fmelt_s, fmelt_g
      DOUBLE PRECISION:: cback, x, eta, f_d

      INTEGER:: i, k, k_0, kbot, n
      LOGICAL:: melti

!+---+

      do k = kts, kte
         dBZ(k) = -35.0
      enddo

!+---+-----------------------------------------------------------------+
!..Put column of data into local arrays.
!+---+-----------------------------------------------------------------+
      do k = kts, kte
         temp(k) = t1d(k)
         qv(k) = MAX(1.E-10, qv1d(k))
         pres(k) = p1d(k)
         rho(k) = 0.622*pres(k)/(R*temp(k)*(qv(k)+0.622))

         if (qr1d(k) .gt. 1.E-9) then
            rr(k) = qr1d(k)*rho(k)
            nr(k) = nr1d(k)*rho(k)
            lamr = (xam_r*xcrg(3)*xorg2*nr(k)/rr(k))**xobmr
            ilamr(k) = 1./lamr
            N0_r(k) = nr(k)*xorg2*lamr**xcre(2)
            L_qr(k) = .true.
         else
            rr(k) = 1.E-12
            nr(k) = 1.E-12
            L_qr(k) = .false.
         endif

         if (qs1d(k) .gt. 1.E-9) then
            rs(k) = qs1d(k)*rho(k)
            ns(k) = ns1d(k)*rho(k)
            lams = (xam_s*xcsg(3)*xosg2*ns(k)/rs(k))**xobms
            ilams(k) = 1./lams
            N0_s(k) = ns(k)*xosg2*lams**xcse(2)
            L_qs(k) = .true.
         else
            rs(k) = 1.E-12
            ns(k) = 1.E-12
            L_qs(k) = .false.
         endif

         if (qg1d(k) .gt. 1.E-9) then
            rg(k) = qg1d(k)*rho(k)
            ng(k) = ng1d(k)*rho(k)
            lamg = (xam_g*xcgg(3)*xogg2*ng(k)/rg(k))**xobmg
            ilamg(k) = 1./lamg
            N0_g(k) = ng(k)*xogg2*lamg**xcge(2)
            L_qg(k) = .true.
         else
            rg(k) = 1.E-12
            ng(k) = 1.E-12
            L_qg(k) = .false.
         endif
      enddo

!+---+-----------------------------------------------------------------+
!..Locate K-level of start of melting (k_0 is level above).
!+---+-----------------------------------------------------------------+
      melti = .false.
      k_0 = kts
      do k = kte-1, kts, -1
         if ( (temp(k).gt.273.15) .and. L_qr(k)                         &
                                  .and. (L_qs(k+1).or.L_qg(k+1)) ) then
            k_0 = MAX(k+1, k_0)
            melti=.true.
            goto 195
         endif
      enddo
 195  continue

!+---+-----------------------------------------------------------------+
!..Assume Rayleigh approximation at 10 cm wavelength. Rain (all temps)
!.. and non-water-coated snow and graupel when below freezing are
!.. simple. Integrations of m(D)*m(D)*N(D)*dD.
!+---+-----------------------------------------------------------------+

      do k = kts, kte
         ze_rain(k) = 1.e-22
         ze_snow(k) = 1.e-22
         ze_graupel(k) = 1.e-22
         if (L_qr(k)) ze_rain(k) = N0_r(k)*xcrg(4)*ilamr(k)**xcre(4)
         if (L_qs(k)) ze_snow(k) = (0.176/0.93) * (6.0/PI)*(6.0/PI)     &
                                 * (xam_s/900.0)*(xam_s/900.0)          &
                                 * N0_s(k)*xcsg(4)*ilams(k)**xcse(4)
         if (L_qg(k)) ze_graupel(k) = (0.176/0.93) * (6.0/PI)*(6.0/PI)  &
                                    * (xam_g/900.0)*(xam_g/900.0)       &
                                    * N0_g(k)*xcgg(4)*ilamg(k)**xcge(4)
      enddo

!+---+-----------------------------------------------------------------+
!..Special case of melting ice (snow/graupel) particles.  Assume the
!.. ice is surrounded by the liquid water.  Fraction of meltwater is
!.. extremely simple based on amount found above the melting level.
!.. Uses code from Uli Blahak (rayleigh_soak_wetgraupel and supporting
!.. routines).
!+---+-----------------------------------------------------------------+

      if (melti .and. k_0.ge.kts+1) then
       do k = k_0-1, kts, -1

!..Reflectivity contributed by melting snow
          if (L_qs(k) .and. L_qs(k_0) ) then
           fmelt_s = MAX(0.005d0, MIN(1.0d0-rs(k)/rs(k_0), 0.99d0))
           eta = 0.d0
           lams = 1./ilams(k)
           do n = 1, nrbins
              x = xam_s * xxDs(n)**xbm_s
              call rayleigh_soak_wetgraupel (x,DBLE(xocms),DBLE(xobms), &
                    fmelt_s, melt_outside_s, m_w_0, m_i_0, lamda_radar, &
                    CBACK, mixingrulestring_s, matrixstring_s,          &
                    inclusionstring_s, hoststring_s,                    &
                    hostmatrixstring_s, hostinclusionstring_s)
              f_d = N0_s(k)*xxDs(n)**xmu_s * DEXP(-lams*xxDs(n))
              eta = eta + f_d * CBACK * simpson(n) * xdts(n)
           enddo
           ze_snow(k) = SNGL(lamda4 / (pi5 * K_w) * eta)
          endif


!..Reflectivity contributed by melting graupel

          if (L_qg(k) .and. L_qg(k_0) ) then
           fmelt_g = MAX(0.005d0, MIN(1.0d0-rg(k)/rg(k_0), 0.99d0))
           eta = 0.d0
           lamg = 1./ilamg(k)
           do n = 1, nrbins
              x = xam_g * xxDg(n)**xbm_g
              call rayleigh_soak_wetgraupel (x,DBLE(xocmg),DBLE(xobmg), &
                    fmelt_g, melt_outside_g, m_w_0, m_i_0, lamda_radar, &
                    CBACK, mixingrulestring_g, matrixstring_g,          &
                    inclusionstring_g, hoststring_g,                    &
                    hostmatrixstring_g, hostinclusionstring_g)
              f_d = N0_g(k)*xxDg(n)**xmu_g * DEXP(-lamg*xxDg(n))
              eta = eta + f_d * CBACK * simpson(n) * xdtg(n)
           enddo
           ze_graupel(k) = SNGL(lamda4 / (pi5 * K_w) * eta)
          endif

       enddo
      endif

      do k = kte, kts, -1
         dBZ(k) = 10.*log10((ze_rain(k)+ze_snow(k)+ze_graupel(k))*1.d18)
      enddo


      end subroutine refl10cm_hm

!+---+-----------------------------------------------------------------+

END MODULE module_mp_morr_two_moment
!+---+-----------------------------------------------------------------+
!+---+-----------------------------------------------------------------+
