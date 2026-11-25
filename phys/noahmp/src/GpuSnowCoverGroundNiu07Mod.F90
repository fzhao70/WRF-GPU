module NoahmpGpuSnowCoverGroundNiu07Mod

!!! Compute ground snow cover fraction based on Niu and Yang (2007, JGR) scheme

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine SnowCoverGroundNiu07(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: None (embedded in ENERGY subroutine)
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    real(kind=kind_noahmp)           :: SnowDensBulk   ! bulk density of snow [Kg/m3]
    real(kind=kind_noahmp)           :: MeltFac        ! melting factor for snow cover frac
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                     &
              SnowMeltFac    => water_soa%param%SnowMeltFac(soa_icol_)    ,& ! in,  snowmelt m parameter
              SnowCoverFac   => water_soa%param%SnowCoverFac(soa_icol_)   ,& ! in,  snow cover factor [m]
              SnowDepth      => water_soa%state%SnowDepth(soa_icol_)      ,& ! in,  snow depth [m]
              SnowWaterEquiv => water_soa%state%SnowWaterEquiv(soa_icol_) ,& ! in,  snow water equivalent [mm]
              SnowCoverFrac  => water_soa%state%SnowCoverFrac(soa_icol_)   & ! out, snow cover fraction
             )
! ----------------------------------------------------------------------

    SnowCoverFrac = 0.0
    if ( SnowDepth > 0.0 ) then
         SnowDensBulk  = SnowWaterEquiv / SnowDepth
         MeltFac       = (SnowDensBulk / 100.0)**SnowMeltFac
        !SnowCoverFrac = tanh( SnowDepth /(2.5 * Z0 * MeltFac))
         SnowCoverFrac = tanh( SnowDepth /(SnowCoverFac * MeltFac)) ! C.He: bring hard-coded 2.5*z0 to MPTABLE
    endif

    end associate

  end subroutine SnowCoverGroundNiu07

end module NoahmpGpuSnowCoverGroundNiu07Mod
