module NoahmpGpuSnowAgingBatsMod

!!! Estimate snow age based on BATS snow albedo scheme for use in BATS snow albedo calculation
!!! Reference: Yang et al. (1997) J.of Climate

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine SnowAgingBats(noahmp)

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: SNOW_AGE
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    real(kind=kind_noahmp)           :: SnowAgeFacTot       ! total aging effects
    real(kind=kind_noahmp)           :: SnowAgeVapEff       ! effects of grain growth due to vapor diffusion
    real(kind=kind_noahmp)           :: SnowAgeFrzEff       ! effects of grain growth at freezing of melt water
    real(kind=kind_noahmp)           :: SnowAgeSootEff      ! effects of soot
    real(kind=kind_noahmp)           :: SnowAgeChg          ! nondimensional snow age change
    real(kind=kind_noahmp)           :: SnowAgeTmp          ! temporary nondimensional snow age
    real(kind=kind_noahmp)           :: SnowFreshFac        ! fresh snowfall factor
    real(kind=kind_noahmp)           :: SnowAgeTimeFac      ! snow aging time factor
    real(kind=kind_noahmp)           :: SnowGrowVapExp      ! snow vapor diffusion growth exponential factor
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                 &
              MainTimeStep         => config_soa%domain%MainTimeStep(soa_icol_)       ,& ! in,    main noahmp timestep [s]
              SnowMassFullCoverOld => water_soa%param%SnowMassFullCoverOld(soa_icol_) ,& ! in,    new snow mass to fully cover old snow [mm]
              SnowAgeFacBats       => energy_soa%param%SnowAgeFacBats(soa_icol_)      ,& ! in,    snow aging parameter
              SnowGrowVapFacBats   => energy_soa%param%SnowGrowVapFacBats(soa_icol_)  ,& ! in,    vapor diffusion snow growth factor
              SnowGrowFrzFacBats   => energy_soa%param%SnowGrowFrzFacBats(soa_icol_)  ,& ! in,    extra snow growth factor near freezing
              SnowSootFacBats      => energy_soa%param%SnowSootFacBats(soa_icol_)     ,& ! in,    dirt and soot effect factor
              TemperatureGrd       => energy_soa%state%TemperatureGrd(soa_icol_)      ,& ! in,    ground temperature [K]
              SnowWaterEquiv       => water_soa%state%SnowWaterEquiv(soa_icol_)       ,& ! in,    snow water equivalent [mm]
              SnowWaterEquivPrev   => water_soa%state%SnowWaterEquivPrev(soa_icol_)   ,& ! in,    snow water equivalent at previous time step [mm]
              SnowAgeNondim        => energy_soa%state%SnowAgeNondim(soa_icol_)       ,& ! inout, non-dimensional snow age
              SnowAgeFac           => energy_soa%state%SnowAgeFac(soa_icol_)           & ! out,   snow age factor
             )
! ----------------------------------------------------------------------

    if ( SnowWaterEquiv <= 0.0 ) then
       SnowAgeNondim  = 0.0
    else
       SnowAgeTimeFac = MainTimeStep / SnowAgeFacBats
       SnowGrowVapExp = SnowGrowVapFacBats * (1.0/ConstFreezePoint - 1.0/TemperatureGrd)
       SnowAgeVapEff  = exp(SnowGrowVapExp)
       SnowAgeFrzEff  = exp(amin1(0.0, SnowGrowFrzFacBats*SnowGrowVapExp))
       SnowAgeSootEff = SnowSootFacBats
       SnowAgeFacTot  = SnowAgeVapEff + SnowAgeFrzEff + SnowAgeSootEff
       SnowAgeChg     = SnowAgeTimeFac * SnowAgeFacTot
       SnowFreshFac   = amax1(0.0, SnowWaterEquiv-SnowWaterEquivPrev) / SnowMassFullCoverOld
       SnowAgeTmp     = (SnowAgeNondim + SnowAgeChg) * (1.0 - SnowFreshFac)
       SnowAgeNondim  = amax1(0.0, SnowAgeTmp)
    endif

    SnowAgeFac = SnowAgeNondim / (SnowAgeNondim + 1.0)

    end associate

  end subroutine SnowAgingBats

end module NoahmpGpuSnowAgingBatsMod
