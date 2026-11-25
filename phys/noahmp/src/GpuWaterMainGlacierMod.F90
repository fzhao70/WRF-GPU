module NoahmpGpuWaterMainGlacierMod

!!! Main glacier water module including all water relevant processes
!!! snowpack water -> ice water -> runoff

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuStatusMod, only : noahmp_status_type, NoahmpStatusSet, &
    NOAHMP_STATUS_WARNING, NOAHMP_STAGE_BALANCE, NOAHMP_WARN_GLACIER_MELTED
  use NoahmpGpuSnowWaterMainGlacierMod, only : SnowWaterMainGlacier
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine WaterMainGlacier(noahmp, column_status)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: WATER_GLACIER
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
    type(noahmp_status_type), intent(inout) :: column_status

! Fixed glacier scratch bounds: capability requires NSNOW=3 and NSOIL=4.
! local variable
    integer                          :: LoopInd                           ! loop index
    real(kind=kind_noahmp)           :: WatReplaceSublim                  ! replacement water due to sublimation of glacier
    real(kind=kind_noahmp), dimension(1:4) :: SoilIceTmp       ! temporary glacier ice content [m3/m3]
    real(kind=kind_noahmp), dimension(1:4) :: SoilLiqWaterTmp  ! temporary glacier liquid water content [m3/m3]
    integer :: soa_icol_
    integer :: nmp_k

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              OptGlacierTreatment    => config_soa%nmlist%OptGlacierTreatment(soa_icol_)    ,& ! in,    option for glacier treatment
              NumSoilLayer           => config_soa%domain%NumSoilLayer(soa_icol_)           ,& ! in,    number of soil layers
              MainTimeStep           => config_soa%domain%MainTimeStep(soa_icol_)           ,& ! in,    noahmp main time step [s]
              GridIndexI             => noahmp%config%domain%GridIndexI             ,& ! in,    grid index in x-direction
              GridIndexJ             => noahmp%config%domain%GridIndexJ             ,& ! in,    grid index in y-direction
              VaporizeGrd            => water_soa%flux%VaporizeGrd(soa_icol_)               ,& ! in,    ground vaporize rate total (evap+sublim) [mm/s]
              CondenseVapGrd         => water_soa%flux%CondenseVapGrd(soa_icol_)            ,& ! in,    ground vapor condense rate total (dew+frost) [mm/s]
              RainfallGround         => water_soa%flux%RainfallGround(soa_icol_)            ,& ! in,    ground surface rain rate [mm/s]
              SnowfallGround         => water_soa%flux%SnowfallGround(soa_icol_)            ,& ! in,    snowfall on the ground [mm/s]
              SnowfallDensity        => water_soa%state%SnowfallDensity(soa_icol_)          ,& ! in,    bulk density of snowfall [kg/m3]
              LatHeatVapGrd          => energy_soa%state%LatHeatVapGrd(soa_icol_)           ,& ! in,    latent heat of vaporization/subli [J/kg], ground
              HeatLatentGrd          => energy_soa%flux%HeatLatentGrd(soa_icol_)            ,& ! inout, total ground latent heat [W/m2] (+ to atm)
              NumSnowLayerNeg        => config_soa%domain%NumSnowLayerNeg(soa_icol_)        ,& ! inout, actual number of snow layers (negative)
              ThicknessSnowSoilLayer => config_soa%domain%ThicknessSnowSoilLayer ,& ! inout, thickness of snow/glacier layers [m]
              SnowWaterEquiv         => water_soa%state%SnowWaterEquiv(soa_icol_)           ,& ! inout, snow water equivalent [mm]
              SnowWaterEquivPrev     => water_soa%state%SnowWaterEquivPrev(soa_icol_)       ,& ! inout, snow water equivalent at last time step [mm]
              SoilLiqWater           => water_soa%state%SoilLiqWater             ,& ! inout, glacier water content [m3/m3]
              SoilIce                => water_soa%state%SoilIce                  ,& ! inout, glacier ice moisture [m3/m3]
              SoilMoisture           => water_soa%state%SoilMoisture             ,& ! inout, total glacier water [m3/m3]
              PondSfcThinSnwMelt     => water_soa%state%PondSfcThinSnwMelt(soa_icol_)       ,& ! inout, surface ponding [mm] from snowmelt when thin snow has no layer
              WaterHeadSfc           => water_soa%state%WaterHeadSfc(soa_icol_)             ,& ! inout, surface water head [mm)]
              SoilSfcInflow          => water_soa%flux%SoilSfcInflow(soa_icol_)             ,& ! inout, water input on glacier/soil surface [m/s]
              FrostSnowSfcIce        => water_soa%flux%FrostSnowSfcIce(soa_icol_)           ,& ! inout, snow surface frost rate [mm/s]
              SublimSnowSfcIce       => water_soa%flux%SublimSnowSfcIce(soa_icol_)          ,& ! inout, snow surface sublimation rate [mm/s]
              GlacierExcessFlow      => water_soa%flux%GlacierExcessFlow(soa_icol_)         ,& ! inout, glacier snow excess flow [mm/s]
              SnowDepthIncr          => water_soa%flux%SnowDepthIncr(soa_icol_)             ,& ! out,   snow depth increasing rate [m/s] due to snowfall
              EvapGroundNet          => water_soa%flux%EvapGroundNet(soa_icol_)             ,& ! out,   net direct ground evaporation [mm/s]
              RunoffSurface          => water_soa%flux%RunoffSurface(soa_icol_)             ,& ! out,   surface runoff [mm/s]
              RunoffSubsurface       => water_soa%flux%RunoffSubsurface(soa_icol_)          ,& ! out,   subsurface runoff [mm/s]
              SnowBotOutflow         => water_soa%flux%SnowBotOutflow(soa_icol_)            ,& ! out,   total water (snowmelt + rain through pack) out of snowpack bottom [mm/s]
              PondSfcThinSnwComb     => water_soa%state%PondSfcThinSnwComb(soa_icol_)       ,& ! out,   surface ponding [mm] from liquid in thin snow layer combination
              PondSfcThinSnwTrans    => water_soa%state%PondSfcThinSnwTrans(soa_icol_)       & ! out,   surface ponding [mm] from thin snow liquid during transition from multilayer to no layer
             )
! ----------------------------------------------------------------------

    ! initialize
    SoilIceTmp         = 0.0
    SoilLiqWaterTmp    = 0.0
    GlacierExcessFlow  = 0.0
    RunoffSubsurface   = 0.0
    RunoffSurface      = 0.0
    SnowDepthIncr      = 0.0

    ! prepare for water process
    ! phase22/06: explicit loop; the strided-section expression made a device-heap temporary (malloc/free)
    do nmp_k = lbound(SoilIce,2), ubound(SoilIce,2)
       SoilIce(soa_icol_, nmp_k) = max(0.0, SoilMoisture(soa_icol_, nmp_k)-SoilLiqWater(soa_icol_, nmp_k))
    enddo
    SoilIceTmp         = SoilIce(soa_icol_, :)
    SoilLiqWaterTmp    = SoilLiqWater(soa_icol_, :)      
    SnowWaterEquivPrev = SnowWaterEquiv

    ! compute soil/snow surface evap/dew rate based on energy flux
    VaporizeGrd        = max(HeatLatentGrd/LatHeatVapGrd, 0.0)       ! positive part of ground latent heat; Barlage change to ground v3.6
    CondenseVapGrd     = abs(min(HeatLatentGrd/LatHeatVapGrd, 0.0))  ! negative part of ground latent heat
    EvapGroundNet      = VaporizeGrd - CondenseVapGrd

    ! snow height increase
    SnowDepthIncr      = SnowfallGround / SnowfallDensity

    ! ground sublimation and evaporation
    SublimSnowSfcIce   = VaporizeGrd

    ! ground frost and dew
    FrostSnowSfcIce    = CondenseVapGrd

    ! snowpack water processs
    call SnowWaterMainGlacier(noahmp)

    ! total surface input water to glacier ice
    SoilSfcInflow = (PondSfcThinSnwMelt + PondSfcThinSnwComb + PondSfcThinSnwTrans) / MainTimeStep * 0.001  ! convert units (mm/s -> m/s)
    if ( NumSnowLayerNeg == 0 ) then
       SoilSfcInflow = SoilSfcInflow + (SnowBotOutflow + RainfallGround) * 0.001
    else
       SoilSfcInflow = SoilSfcInflow + SnowBotOutflow * 0.001
    endif
#ifdef WRF_HYDRO
    SoilSfcInflow = SoilSfcInflow + WaterHeadSfc / MainTimeStep * 0.001
#endif

    ! surface runoff
    RunoffSurface = SoilSfcInflow * 1000.0   ! mm/s

    ! glacier ice water
    if ( OptGlacierTreatment == 1 ) then
       WatReplaceSublim = 0.0
       do LoopInd = 1, NumSoilLayer
          WatReplaceSublim = WatReplaceSublim + ThicknessSnowSoilLayer(soa_icol_, LoopInd)*(SoilIce(soa_icol_, LoopInd) - &
                             SoilIceTmp(LoopInd) + SoilLiqWater(soa_icol_, LoopInd) - SoilLiqWaterTmp(LoopInd))
       enddo
       WatReplaceSublim    = WatReplaceSublim * 1000.0 / MainTimeStep     ! convert to [mm/s]
       SoilIce(soa_icol_, :) = min(1.0, SoilIceTmp)
    elseif ( OptGlacierTreatment == 2 ) then
       SoilIce(soa_icol_, :) = 1.0
    endif
    ! phase22/06: explicit loop; the strided-section expression made a device-heap temporary (malloc/free)
    do nmp_k = lbound(SoilLiqWater,2), ubound(SoilLiqWater,2)
       SoilLiqWater(soa_icol_, nmp_k) = 1.0 - SoilIce(soa_icol_, nmp_k)
    enddo

    ! use RunoffSubsurface as a water balancer, GlacierExcessFlow is snow that disappears, WatReplaceSublim is
    ! water from below that replaces glacier loss
    if ( OptGlacierTreatment == 1 ) then
       RunoffSubsurface = GlacierExcessFlow + WatReplaceSublim
    elseif ( OptGlacierTreatment == 2 ) then
       RunoffSubsurface = GlacierExcessFlow
       VaporizeGrd      = SublimSnowSfcIce
       CondenseVapGrd   = FrostSnowSfcIce
    endif

    if ( OptGlacierTreatment == 2 ) then
       EvapGroundNet = VaporizeGrd - CondenseVapGrd
       HeatLatentGrd = EvapGroundNet * LatHeatVapGrd
    endif

    if ( maxval(SoilIce(soa_icol_, :)) < 0.0001 ) then
       call NoahmpStatusSet(column_status, NOAHMP_WARN_GLACIER_MELTED, &
         NOAHMP_STATUS_WARNING, NOAHMP_STAGE_BALANCE, GridIndexI, GridIndexJ, &
         maxval(SoilIce(soa_icol_, :)), SnowWaterEquiv)
    endif

 
    end associate

  end subroutine WaterMainGlacier

end module NoahmpGpuWaterMainGlacierMod
