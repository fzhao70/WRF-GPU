module NoahmpGpuResistanceLeafToGroundMod

!!! Compute under-canopy aerodynamic resistance and leaf boundary layer resistance

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine ResistanceLeafToGround(noahmp, IndIter, VegAreaIndEff, HeatSenGrdTmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: RAGRB
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    integer               , intent(in   ) :: IndIter         ! iteration index
    real(kind=kind_noahmp), intent(in   ) :: HeatSenGrdTmp   ! temporary ground sensible heat flux (w/m2) in each iteration
    real(kind=kind_noahmp), intent(in   ) :: VegAreaIndEff   ! temporary effective vegetation area index with constraint (<=6.0)
    type(noahmp_type)     , intent(inout) :: noahmp

! local variable
    real(kind=kind_noahmp)                :: MPE             ! prevents overflow for division by zero
    real(kind=kind_noahmp)                :: KH              ! turbulent transfer coefficient, sensible heat, (m2/s)
    real(kind=kind_noahmp)                :: TMP1            ! temporary calculation
    real(kind=kind_noahmp)                :: TMP2            ! temporary calculation
    real(kind=kind_noahmp)                :: TMPRAH2         ! temporary calculation for aerodynamic resistances
    real(kind=kind_noahmp)                :: TMPRB           ! temporary calculation for rb
    real(kind=kind_noahmp)                :: FHGNEW          ! temporary vars
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                      &
              LeafDimLength          => energy_soa%param%LeafDimLength(soa_icol_)          ,& ! in,    characteristic leaf dimension [m]
              CanopyWindExtFac       => energy_soa%param%CanopyWindExtFac(soa_icol_)       ,& ! in,    canopy wind extinction parameter
              DensityAirRefHeight    => energy_soa%state%DensityAirRefHeight(soa_icol_)    ,& ! in,    density air [kg/m3]
              TemperatureCanopyAir   => energy_soa%state%TemperatureCanopyAir(soa_icol_)   ,& ! in,    canopy air temperature [K]
              ZeroPlaneDispSfc       => energy_soa%state%ZeroPlaneDispSfc(soa_icol_)       ,& ! in,    zero plane displacement [m]
              RoughLenMomGrd         => energy_soa%state%RoughLenMomGrd(soa_icol_)         ,& ! in,    roughness length [m], momentum, ground
              CanopyHeight           => energy_soa%state%CanopyHeight(soa_icol_)           ,& ! in,    canopy height [m]
              WindSpdCanopyTop       => energy_soa%state%WindSpdCanopyTop(soa_icol_)       ,& ! in,    wind speed at top of canopy [m/s]
              RoughLenShCanopy       => energy_soa%state%RoughLenShCanopy(soa_icol_)       ,& ! in,    roughness length [m], sensible heat, canopy
              RoughLenShVegGrd       => energy_soa%state%RoughLenShVegGrd(soa_icol_)       ,& ! in,    roughness length [m], sensible heat ground, below canopy
              FrictionVelVeg         => energy_soa%state%FrictionVelVeg(soa_icol_)         ,& ! in,    friction velocity [m/s], vegetated
              MoStabCorrShUndCan     => energy_soa%state%MoStabCorrShUndCan(soa_icol_)     ,& ! inout, stability correction ground, below canopy
              WindExtCoeffCanopy     => energy_soa%state%WindExtCoeffCanopy(soa_icol_)     ,& ! out,   canopy wind extinction coefficient
              MoStabParaUndCan       => energy_soa%state%MoStabParaUndCan(soa_icol_)       ,& ! out,   Monin-Obukhov stability parameter ground, below canopy
              MoLengthUndCan         => energy_soa%state%MoLengthUndCan(soa_icol_)         ,& ! out,   Monin-Obukhov length [m], ground, below canopy
              ResistanceMomUndCan    => energy_soa%state%ResistanceMomUndCan(soa_icol_)    ,& ! out,   ground aerodynamic resistance for momentum [s/m]
              ResistanceShUndCan     => energy_soa%state%ResistanceShUndCan(soa_icol_)     ,& ! out,   ground aerodynamic resistance for sensible heat [s/m]
              ResistanceLhUndCan     => energy_soa%state%ResistanceLhUndCan(soa_icol_)     ,& ! out,   ground aerodynamic resistance for water vapor [s/m]
              ResistanceLeafBoundary => energy_soa%state%ResistanceLeafBoundary(soa_icol_)  & ! out,   bulk leaf boundary layer resistance [s/m]
             )
! ----------------------------------------------------------------------

    ! initialization
    MPE              = 1.0e-6
    MoStabParaUndCan = 0.0
    MoLengthUndCan   = 0.0

    ! stability correction to below canopy resistance
    if ( IndIter > 1 ) then
       TMP1 = ConstVonKarman * (ConstGravityAcc / TemperatureCanopyAir) * HeatSenGrdTmp / &
              (DensityAirRefHeight * ConstHeatCapacAir)
       if ( abs(TMP1) <= MPE ) TMP1 = MPE
       MoLengthUndCan   = -1.0 * FrictionVelVeg**3 / TMP1
       MoStabParaUndCan = min((ZeroPlaneDispSfc-RoughLenMomGrd)/MoLengthUndCan, 1.0)
    endif
    if ( MoStabParaUndCan < 0.0 ) then
       FHGNEW = (1.0 - 15.0 * MoStabParaUndCan)**(-0.25)
    else
       FHGNEW = 1.0 + 4.7 * MoStabParaUndCan
    endif
    if ( IndIter == 1 ) then
       MoStabCorrShUndCan = FHGNEW
    else
       MoStabCorrShUndCan = 0.5 * (MoStabCorrShUndCan + FHGNEW)
    endif

    ! wind attenuation within canopy
    WindExtCoeffCanopy = (CanopyWindExtFac * VegAreaIndEff * CanopyHeight * MoStabCorrShUndCan)**0.5
    TMP1               = exp(-WindExtCoeffCanopy * RoughLenShVegGrd / CanopyHeight)
    TMP2               = exp(-WindExtCoeffCanopy * (RoughLenShCanopy + ZeroPlaneDispSfc) / CanopyHeight)
    TMPRAH2            = CanopyHeight * exp(WindExtCoeffCanopy) / WindExtCoeffCanopy * (TMP1-TMP2)

    ! aerodynamic resistances raw and rah between heights ZeroPlaneDisp+RoughLenShVegGrd and RoughLenShVegGrd.
    KH                  = max(ConstVonKarman*FrictionVelVeg*(CanopyHeight-ZeroPlaneDispSfc), MPE)
    ResistanceMomUndCan = 0.0
    ResistanceShUndCan  = TMPRAH2 / KH
    ResistanceLhUndCan  = ResistanceShUndCan

    ! leaf boundary layer resistance
    TMPRB                  = WindExtCoeffCanopy * 50.0 / (1.0 - exp(-WindExtCoeffCanopy/2.0))
    ResistanceLeafBoundary = TMPRB * sqrt(LeafDimLength / WindSpdCanopyTop)
    ResistanceLeafBoundary = min(max(ResistanceLeafBoundary, 5.0), 50.0)      ! limit ResistanceLeafBoundary to 5-50, typically <50

    end associate

  end subroutine ResistanceLeafToGround

end module NoahmpGpuResistanceLeafToGroundMod
