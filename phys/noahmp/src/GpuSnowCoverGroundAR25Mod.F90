module NoahmpGpuSnowCoverGroundAR25Mod

!!! Compute ground snow cover fraction based on Abolafia-Rosenzweig et al. (2025, JAMES) scheme

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine SnowCoverGroundAR25(noahmp)

! ------------------------ Code history -----------------------------------
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! Code updated: R. Abolafia-Rosenzweig and C. He (Abolafia-Rosenzweig et al., 2025)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    real(kind=kind_noahmp)           :: SnowDensBulk   ! bulk density of snow [Kg/m3]
    real(kind=kind_noahmp)           :: MeltFac        ! melting factor for snow cover frac
    real(kind=kind_noahmp)           :: SnowMeltFac    ! snowmelt m parameter (scale-dependent)
    real(kind=kind_noahmp)           :: SnowCoverFac   ! snow cover factor [scfac] (scale-dependent)
    integer :: soa_icol_
! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                           &
              SnowDepth         => water_soa%state%SnowDepth(soa_icol_)         ,& ! in,  snow depth [m]
              SnowWaterEquiv    => water_soa%state%SnowWaterEquiv(soa_icol_)    ,& ! in,  snow water equivalent [mm]
              GridSize          => config_soa%domain%GridSize(soa_icol_)        ,& ! in,  noahmp model grid spacing [m]
              SnowCoverM1AR25   => water_soa%param%SnowCoverM1AR25(soa_icol_)   ,& ! in,  SCFm1 parameter from AR2025
              SnowCoverM2AR25   => water_soa%param%SnowCoverM2AR25(soa_icol_)   ,& ! in,  SCFm2 parameter from AR2025
              SnowCoverFac1AR25 => water_soa%param%SnowCoverFac1AR25(soa_icol_) ,& ! in,  SCfac1 parameter from AR2025
              SnowCoverFac2AR25 => water_soa%param%SnowCoverFac2AR25(soa_icol_) ,& ! in,  SCfac2 parameter from AR2025
              SnowCoverFrac     => water_soa%state%SnowCoverFrac(soa_icol_)      & ! out, snow cover fraction
             )
! ----------------------------------------------------------------------

    SnowCoverFrac = 0.0
    if ( SnowDepth > 0.0 ) then
         ! calculate SCF parameters as a function of grid size (limit gridsize to 500m~36km due to parameterization limitation)
         SnowMeltFac  = SnowCoverM1AR25 + tanh(SnowCoverM2AR25 * min((max(GridSize,500.0)/1000),36.0))
         SnowCoverFac = SnowCoverFac1AR25 * sinh(SnowCoverFac2AR25*min((max(GridSize,500.0)/1000),36.0)) + SnowCoverFac2AR25
        
         ! using scale-dependent parameters, employ the Niu-Yang 07 SCF soluiton
         SnowDensBulk  = SnowWaterEquiv / SnowDepth
         MeltFac       = (SnowDensBulk / 100.0)**SnowMeltFac
         SnowCoverFrac = tanh( SnowDepth /(SnowCoverFac * MeltFac))
    endif

    end associate

  end subroutine SnowCoverGroundAR25

end module NoahmpGpuSnowCoverGroundAR25Mod
