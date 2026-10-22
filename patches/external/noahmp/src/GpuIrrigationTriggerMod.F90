module NoahmpGpuIrrigationTriggerMod

!!! Trigger irrigation if soil moisture less than the management allowable deficit (MAD)
!!! and estimate irrigation water depth [m] using current rootzone soil moisture and field 
!!! capacity. There are two options here to trigger the irrigation scheme based on MAD
!!! OptIrrigation = 1 -> if irrigated fraction > threshold fraction
!!! OptIrrigation = 2 -> if irrigated fraction > threshold fraction and within crop season
!!! OptIrrigation = 3 -> if irrigated fraction > threshold fraction and LeafAreaIndex > threshold LeafAreaIndex

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuBiochemSoaVarType, only : biochem_soa
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine IrrigationTrigger(noahmp)

! ------------------------ Code history --------------------------------------------------
! Original Noah-MP subroutine: TRIGGER_IRRIGATION
! Original code: P. Valayamkunnath (NCAR) <prasanth@ucar.edu> (08/06/2020)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! ----------------------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    logical                          :: FlagIrri           ! flag for irrigation activation
    integer                          :: LoopInd            ! loop index  
    real(kind=kind_noahmp)           :: SoilMoistAvail     ! available soil moisture [m] at timestep
    real(kind=kind_noahmp)           :: SoilMoistAvailMax  ! maximum available moisture [m]
    real(kind=kind_noahmp)           :: IrrigationWater    ! irrigation water amount [m]
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              DepthSoilLayer          => config_soa%domain%DepthSoilLayer        ,& ! in,    depth [m] of layer-bottom from soil surface
              DayJulianInYear         => config_soa%domain%DayJulianInYear(soa_icol_)       ,& ! in,    Julian day of the year
              OptIrrigation           => config_soa%nmlist%OptIrrigation(soa_icol_)         ,& ! in,    irrigation option
              OptIrrigationMethod     => config_soa%nmlist%OptIrrigationMethod(soa_icol_)   ,& ! in,    irrigation method option
              DatePlanting            => biochem_soa%param%DatePlanting(noahmp%config%domain%ColumnIndex)          ,& ! in,    Planting day (day of year)
              DateHarvest             => biochem_soa%param%DateHarvest(noahmp%config%domain%ColumnIndex)           ,& ! in,    Harvest date (day of year)
              SoilMoistureWilt        => water_soa%param%SoilMoistureWilt        ,& ! in,    wilting point soil moisture [m3/m3]
              SoilMoistureFieldCap    => water_soa%param%SoilMoistureFieldCap    ,& ! in,    reference soil moisture (field capacity) (m3/m3)
              NumSoilLayerRoot        => water_soa%param%NumSoilLayerRoot(soa_icol_)        ,& ! in,    number of soil layers with root present
              IrriStopDayBfHarvest    => water_soa%param%IrriStopDayBfHarvest(soa_icol_)    ,& ! in,    number of days before harvest date to stop irrigation
              IrriTriggerLaiMin       => water_soa%param%IrriTriggerLaiMin(soa_icol_)       ,& ! in,    minimum lai to trigger irrigation
              SoilWatDeficitAllow     => water_soa%param%SoilWatDeficitAllow(soa_icol_)     ,& ! in,    management allowable deficit (0-1)
              IrriFloodLossFrac       => water_soa%param%IrriFloodLossFrac(soa_icol_)       ,& ! in,    factor of flood irrigation loss
              VegFrac                 => energy_soa%state%VegFrac(soa_icol_)                ,& ! in,    greeness vegetation fraction
              LeafAreaIndex           => energy_soa%state%LeafAreaIndex(soa_icol_)          ,& ! in,    leaf area index [m2/m2]
              IrrigationFracGrid      => water_soa%state%IrrigationFracGrid(soa_icol_)      ,& ! in,    irrigated area fraction of a grid
              SoilLiqWater            => water_soa%state%SoilLiqWater            ,& ! in,    soil water content [m3/m3]
              IrrigationFracMicro     => water_soa%state%IrrigationFracMicro(soa_icol_)     ,& ! in,    fraction of grid under micro irrigation (0 to 1)
              IrrigationFracFlood     => water_soa%state%IrrigationFracFlood(soa_icol_)     ,& ! in,    fraction of grid under flood irrigation (0 to 1)
              IrrigationFracSprinkler => water_soa%state%IrrigationFracSprinkler(soa_icol_) ,& ! in,    sprinkler irrigation fraction (0 to 1)
              IrrigationAmtMicro      => water_soa%state%IrrigationAmtMicro(soa_icol_)      ,& ! inout, irrigation water amount [m] to be applied, Micro
              IrrigationAmtFlood      => water_soa%state%IrrigationAmtFlood(soa_icol_)      ,& ! inout, irrigation water amount [m] to be applied, Flood
              IrrigationAmtSprinkler  => water_soa%state%IrrigationAmtSprinkler(soa_icol_)  ,& ! inout, irrigation water amount [m] to be applied, Sprinkler
              IrrigationCntSprinkler  => water_soa%state%IrrigationCntSprinkler(soa_icol_)  ,& ! inout, irrigation event number, Sprinkler
              IrrigationCntMicro      => water_soa%state%IrrigationCntMicro(soa_icol_)      ,& ! inout, irrigation event number, Micro
              IrrigationCntFlood      => water_soa%state%IrrigationCntFlood(soa_icol_)       & ! inout, irrigation event number, Flood
             )
! ----------------------------------------------------------------------

    FlagIrri = .true.

    ! check if irrigation is can be activated or not
    if ( OptIrrigation == 2 ) then ! activate irrigation if within crop season
       if ( (DayJulianInYear < DatePlanting) .or. (DayJulianInYear > (DateHarvest-IrriStopDayBfHarvest)) ) &
          FlagIrri = .false.
    elseif ( OptIrrigation == 3) then ! activate if LeafAreaIndex > threshold LeafAreaIndex
       if ( LeafAreaIndex < IrriTriggerLaiMin) FlagIrri = .false.
    elseif ( (OptIrrigation > 3) .or. (OptIrrigation < 1) ) then
       FlagIrri = .false.
    endif

    if ( FlagIrri .eqv. .true. ) then
       ! estimate available water and field capacity for the root zone
       SoilMoistAvail      = 0.0
       SoilMoistAvailMax   = 0.0
       SoilMoistAvail      = (SoilLiqWater(soa_icol_, 1) - SoilMoistureWilt(soa_icol_, 1)) * (-1.0) * DepthSoilLayer(soa_icol_, 1)          ! current soil water (m) 
       SoilMoistAvailMax   = (SoilMoistureFieldCap(soa_icol_, 1) - SoilMoistureWilt(soa_icol_, 1)) * (-1.0) * DepthSoilLayer(soa_icol_, 1)  ! available water (m)
       do LoopInd = 2, NumSoilLayerRoot
         SoilMoistAvail    = SoilMoistAvail + (SoilLiqWater(soa_icol_, LoopInd) - SoilMoistureWilt(soa_icol_, LoopInd)) * &
                                              (DepthSoilLayer(soa_icol_, LoopInd-1) - DepthSoilLayer(soa_icol_, LoopInd))
         SoilMoistAvailMax = SoilMoistAvailMax + (SoilMoistureFieldCap(soa_icol_, LoopInd) - SoilMoistureWilt(soa_icol_, LoopInd)) * &
                                                 (DepthSoilLayer(soa_icol_, LoopInd-1) - DepthSoilLayer(soa_icol_, LoopInd))
       enddo

      ! check if root zone soil moisture < SoilWatDeficitAllow (calibratable)
      if ( (SoilMoistAvail/SoilMoistAvailMax) <= SoilWatDeficitAllow ) then
         ! amount of water need to be added to bring soil moisture back to 
         ! field capacity, i.e., irrigation water amount (m)
         IrrigationWater = (SoilMoistAvailMax - SoilMoistAvail) * IrrigationFracGrid * VegFrac

         ! sprinkler irrigation amount (m) based on 2D IrrigationFracSprinkler
         if ( (IrrigationAmtSprinkler == 0.0) .and. (IrrigationFracSprinkler > 0.0) .and. (OptIrrigationMethod == 0) ) then
            IrrigationAmtSprinkler = IrrigationFracSprinkler * IrrigationWater
            IrrigationCntSprinkler = IrrigationCntSprinkler + 1
         ! sprinkler irrigation amount (m) based on namelist choice
         elseif ( (IrrigationAmtSprinkler == 0.0) .and. (OptIrrigationMethod == 1) ) then
            IrrigationAmtSprinkler = IrrigationWater
            IrrigationCntSprinkler = IrrigationCntSprinkler + 1
         endif

         ! micro irrigation amount (m) based on 2D IrrigationFracMicro
         if ( (IrrigationAmtMicro == 0.0) .and. (IrrigationFracMicro > 0.0) .and. (OptIrrigationMethod == 0) ) then
            IrrigationAmtMicro = IrrigationFracMicro * IrrigationWater
            IrrigationCntMicro = IrrigationCntMicro + 1
         ! micro irrigation amount (m) based on namelist choice
         elseif ( (IrrigationAmtMicro == 0.0) .and. (OptIrrigationMethod == 2) ) then
            IrrigationAmtMicro = IrrigationWater
            IrrigationCntMicro = IrrigationCntMicro + 1
         endif

         ! flood irrigation amount (m): Assumed to saturate top two layers and 
         ! third layer to FC. As water moves from one end of the field to
         ! another, surface layers will be saturated. 
         ! flood irrigation amount (m) based on 2D IrrigationFracFlood
         if ( (IrrigationAmtFlood == 0.0) .and. (IrrigationFracFlood > 0.0) .and. (OptIrrigationMethod == 0) ) then
            IrrigationAmtFlood = IrrigationFracFlood * IrrigationWater * (1.0/(1.0 - IrriFloodLossFrac))
            IrrigationCntFlood = IrrigationCntFlood + 1
         !flood irrigation amount (m) based on namelist choice
         elseif ( (IrrigationAmtFlood == 0.0) .and. (OptIrrigationMethod == 3) ) then
            IrrigationAmtFlood = IrrigationWater * (1.0/(1.0 - IrriFloodLossFrac))
            IrrigationCntFlood = IrrigationCntFlood + 1
         endif
      else
         IrrigationWater        = 0.0
         IrrigationAmtSprinkler = 0.0
         IrrigationAmtMicro     = 0.0
         IrrigationAmtFlood     = 0.0
      endif

    endif

    end associate

  end subroutine IrrigationTrigger

end module NoahmpGpuIrrigationTriggerMod
