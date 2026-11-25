module NoahmpGpuSurfaceEmissivityMod

!!! Compute ground, vegetation, and total surface longwave emissivity

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine SurfaceEmissivity(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: None (embedded in ENERGY subroutine)
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

! in & out variables
    type(noahmp_type), intent(inout) :: noahmp
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                              &
              IndicatorIceSfc    => config_soa%domain%IndicatorIceSfc(soa_icol_)   ,& ! in,  indicator for ice point: 1->seaice; -1->land ice; 0->soil
              SurfaceType        => config_soa%domain%SurfaceType(soa_icol_)       ,& ! in,  surface type 1-soil; 2-lake
              EmissivitySnow     => energy_soa%param%EmissivitySnow(soa_icol_)     ,& ! in,  snow emissivity
              EmissivitySoilLake => energy_soa%param%EmissivitySoilLake ,& ! in,  emissivity soil surface
              EmissivityIceSfc   => energy_soa%param%EmissivityIceSfc(soa_icol_)   ,& ! in,  emissivity ice surface
              SnowCoverFrac      => water_soa%state%SnowCoverFrac(soa_icol_)       ,& ! in,  snow cover fraction
              LeafAreaIndEff     => energy_soa%state%LeafAreaIndEff(soa_icol_)     ,& ! in,  leaf area index, after burying by snow
              StemAreaIndEff     => energy_soa%state%StemAreaIndEff(soa_icol_)     ,& ! in,  stem area index, after burying by snow
              VegFrac            => energy_soa%state%VegFrac(soa_icol_)            ,& ! in,  greeness vegetation fraction
              EmissivityVeg      => energy_soa%state%EmissivityVeg(soa_icol_)      ,& ! out, vegetation emissivity
              EmissivityGrd      => energy_soa%state%EmissivityGrd(soa_icol_)      ,& ! out, ground emissivity
              EmissivitySfc      => energy_soa%state%EmissivitySfc(soa_icol_)       & ! out, surface emissivity
             )
! ----------------------------------------------------------------------

    ! vegetation emissivity
    EmissivityVeg = 1.0 - exp(-(LeafAreaIndEff + StemAreaIndEff) / 1.0)

    ! ground emissivity
    if ( IndicatorIceSfc == 1 ) then
       EmissivityGrd = EmissivityIceSfc * (1.0-SnowCoverFrac) + EmissivitySnow * SnowCoverFrac
    else
       EmissivityGrd = EmissivitySoilLake(soa_icol_, SurfaceType) * (1.0-SnowCoverFrac) + EmissivitySnow * SnowCoverFrac
    endif

    ! net surface emissivity
    EmissivitySfc = VegFrac * (EmissivityGrd*(1-EmissivityVeg) + EmissivityVeg + &
                    EmissivityVeg*(1-EmissivityVeg)*(1-EmissivityGrd)) + (1-VegFrac) * EmissivityGrd

    end associate

  end subroutine SurfaceEmissivity

end module NoahmpGpuSurfaceEmissivityMod
