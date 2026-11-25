module NoahmpGpuPhenologyMainMod

!!! Main Phenology module to estimate vegetation phenology
!!! considering vegeation canopy being buries by snow and evolution in time

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuStatusMod, only : noahmp_status_type, NoahmpStatusSet, &
    NOAHMP_STATUS_FATAL, NOAHMP_STAGE_PHENOLOGY, NOAHMP_ERR_INVALID_DYNAMIC_VEGETATION
  use NoahmpGpuBiochemSoaVarType, only : biochem_soa
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine PhenologyMain (noahmp, status)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: PHENOLOGY
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
    type(noahmp_status_type), intent(inout) :: status

! local variables
    integer                          :: IntpMonth1,IntpMonth2   ! interpolation months
    real(kind=kind_noahmp)           :: ThicknessCanBury        ! thickness of canopy buried by snow [m]
    real(kind=kind_noahmp)           :: SnowDepthVegBury        ! critical snow depth at which short vege is fully covered by snow
    real(kind=kind_noahmp)           :: DayCurrent              ! current day of year (0<=DayCurrent<NumDayInYear)
    real(kind=kind_noahmp)           :: IntpWgt1,IntpWgt2       ! interpolation weights
    real(kind=kind_noahmp)           :: MonthCurrent            ! current month (1.00, ..., 12.00)
    integer :: soa_icol_

!---------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              OptDynamicVeg          => config_soa%nmlist%OptDynamicVeg(soa_icol_)          ,& ! in,    dynamic vegetation option
              OptCropModel           => config_soa%nmlist%OptCropModel(soa_icol_)           ,& ! in,    crop model option
              VegType                => config_soa%domain%VegType(soa_icol_)                ,& ! in,    vegetation type 
              CropType               => config_soa%domain%CropType(soa_icol_)               ,& ! in,    crop type 
              IndexIcePoint          => config_soa%domain%IndexIcePoint(soa_icol_)          ,& ! in,    land ice flag
              IndexBarrenPoint       => config_soa%domain%IndexBarrenPoint(soa_icol_)       ,& ! in,    bare soil flag
              IndexWaterPoint        => config_soa%domain%IndexWaterPoint(soa_icol_)        ,& ! in,    water point flag
              FlagUrban              => config_soa%domain%FlagUrban(soa_icol_)              ,& ! in,    urban point flag
              FlagDynamicVeg         => config_soa%domain%FlagDynamicVeg(soa_icol_)         ,& ! in,    flag to activate dynamic vegetation model
              FlagDynamicCrop        => config_soa%domain%FlagDynamicCrop(soa_icol_)        ,& ! in,    flag to activate dynamic crop model
              Latitude               => config_soa%domain%Latitude(soa_icol_)               ,& ! in,    latitude [deg]
              NumDayInYear           => config_soa%domain%NumDayInYear(soa_icol_)           ,& ! in,    Number of days in the particular year
              DayJulianInYear        => config_soa%domain%DayJulianInYear(soa_icol_)        ,& ! in,    Julian day of year
              HeightCanopyTop        => energy_soa%param%HeightCanopyTop(soa_icol_)         ,& ! in,    top of canopy [m]
              HeightCanopyBot        => energy_soa%param%HeightCanopyBot(soa_icol_)         ,& ! in,    bottom of canopy [m]
              LeafAreaIndexMon       => energy_soa%param%LeafAreaIndexMon        ,& ! in,    monthly leaf area index, one-sided
              StemAreaIndexMon       => energy_soa%param%StemAreaIndexMon        ,& ! in,    monthly stem area index, one-sided
              VegFracAnnMax          => energy_soa%param%VegFracAnnMax(soa_icol_)           ,& ! in,    annual maximum vegetation fraction
              VegFracGreen           => energy_soa%param%VegFracGreen(soa_icol_)            ,& ! in,    green vegetation fraction
              TemperatureMinPhotosyn => biochem_soa%param%TemperatureMinPhotosyn(noahmp%config%domain%ColumnIndex) ,& ! in,    minimum temperature for photosynthesis [K]
              PlantGrowStage         => biochem_soa%state%PlantGrowStage(noahmp%config%domain%ColumnIndex)         ,& ! in,    plant growing stage
              SnowDepth              => water_soa%state%SnowDepth(soa_icol_)                ,& ! in,    snow depth [m]
              TemperatureCanopy      => energy_soa%state%TemperatureCanopy(soa_icol_)       ,& ! in,    vegetation temperature [K]
              LeafAreaIndex          => energy_soa%state%LeafAreaIndex(soa_icol_)           ,& ! inout, LeafAreaIndex, unadjusted for burying by snow
              StemAreaIndex          => energy_soa%state%StemAreaIndex(soa_icol_)           ,& ! inout, StemAreaIndex, unadjusted for burying by snow
              LeafAreaIndEff         => energy_soa%state%LeafAreaIndEff(soa_icol_)          ,& ! out,   leaf area index, after burying by snow
              StemAreaIndEff         => energy_soa%state%StemAreaIndEff(soa_icol_)          ,& ! out,   stem area index, after burying by snow
              VegFrac                => energy_soa%state%VegFrac(soa_icol_)                 ,& ! out,   green vegetation fraction 
              CanopyFracSnowBury     => energy_soa%state%CanopyFracSnowBury(soa_icol_)      ,& ! out,   fraction of canopy buried by snow
              IndexGrowSeason        => biochem_soa%state%IndexGrowSeason(noahmp%config%domain%ColumnIndex)         & ! out,   growing season index (0=off, 1=on)
             )                    
!----------------------------------------------------------------------

    ! compute LeafAreaIndex based on dynamic vegetation option
    if ( CropType == 0 ) then

       ! no dynamic vegetation, use table LeafAreaIndex
       if ( (OptDynamicVeg == 1) .or. (OptDynamicVeg == 3) .or. (OptDynamicVeg == 4) ) then
          if ( Latitude >= 0.0 ) then
            ! Northern Hemisphere
            DayCurrent = DayJulianInYear
          else
            ! Southern Hemisphere.  DayCurrent is shifted by 1/2 year.
            DayCurrent = mod(DayJulianInYear+(0.5*NumDayInYear), real(NumDayInYear))
          endif
          ! interpolate from monthly data to target time point
          MonthCurrent = 12.0 * DayCurrent / real(NumDayInYear)
          IntpMonth1   = MonthCurrent + 0.5
          IntpMonth2   = IntpMonth1 + 1
          IntpWgt1     = (IntpMonth1 + 0.5) - MonthCurrent
          IntpWgt2     = 1.0 - IntpWgt1
          if ( IntpMonth1 <  1 ) IntpMonth1 = 12
          if ( IntpMonth2 > 12 ) IntpMonth2 = 1
          LeafAreaIndex = IntpWgt1 * LeafAreaIndexMon(soa_icol_, IntpMonth1) + IntpWgt2 * LeafAreaIndexMon(soa_icol_, IntpMonth2)
          StemAreaIndex = IntpWgt1 * StemAreaIndexMon(soa_icol_, IntpMonth1) + IntpWgt2 * StemAreaIndexMon(soa_icol_, IntpMonth2)
       endif

       ! no dynamic vegetation, use input LeafAreaIndex time series
       if ( (OptDynamicVeg == 7) .or. (OptDynamicVeg == 8) .or. (OptDynamicVeg == 9) ) then
          StemAreaIndex = max(0.05, 0.1*LeafAreaIndex)                                 ! set StemAreaIndex to 10% LeafAreaIndex, but not below 0.05 MB: v3.8
          if ( LeafAreaIndex < 0.05 ) StemAreaIndex = 0.0                              ! if LeafAreaIndex below minimum, make sure StemAreaIndex = 0
       endif
       if ( StemAreaIndex < 0.05 ) StemAreaIndex = 0.0                                 ! MB: StemAreaIndex CHECK, change to 0.05 v3.6
       if ( (LeafAreaIndex < 0.05) .or. (StemAreaIndex == 0.0) ) LeafAreaIndex = 0.0   ! MB: LeafAreaIndex CHECK

       ! for non-vegetation point
       if ( (VegType == IndexWaterPoint) .or. (VegType == IndexBarrenPoint) .or. &
            (VegType == IndexIcePoint  ) .or. (FlagUrban .eqv. .true.) ) then
          LeafAreaIndex = 0.0
          StemAreaIndex = 0.0
       endif

    endif   ! CropType == 0

    ! vegetation fraction buried by snow
    ThicknessCanBury      = min(max(SnowDepth-HeightCanopyBot,0.0), (HeightCanopyTop-HeightCanopyBot))
    CanopyFracSnowBury    = ThicknessCanBury / max(1.0e-06, (HeightCanopyTop-HeightCanopyBot))           ! snow buried fraction
    if ( (HeightCanopyTop > 0.0) .and. (HeightCanopyTop <= 1.0) ) then                                   ! MB: change to 1.0 & 0.2 to reflect changes to HeightCanopyTop in MPTABLE
       SnowDepthVegBury   = HeightCanopyTop * exp(-min(SnowDepth,10.0) / 0.2)     ! CH: add limit to avoid numerical floating issue
       CanopyFracSnowBury = min(SnowDepth, SnowDepthVegBury) / SnowDepthVegBury
    endif

    ! adjust LeafAreaIndex and StemAreaIndex bused on snow bury
    LeafAreaIndEff = LeafAreaIndex * (1.0 - CanopyFracSnowBury)
    StemAreaIndEff = StemAreaIndex * (1.0 - CanopyFracSnowBury)
    if ( (StemAreaIndEff < 0.05) .and. (CropType == 0) ) StemAreaIndEff = 0.0                  ! MB: StemAreaIndEff CHECK, change to 0.05 v3.6
    if ( ((LeafAreaIndEff < 0.05) .or. (StemAreaIndEff == 0.0)) .and. (CropType == 0) ) &
       LeafAreaIndEff = 0.0                                                                    ! MB: LeafAreaIndex CHECK

    ! set growing season flag
    if ( ((TemperatureCanopy > TemperatureMinPhotosyn) .and. (CropType == 0)) .or. &
         ((PlantGrowStage > 2) .and. (PlantGrowStage < 7) .and. (CropType > 0))) then
       IndexGrowSeason = 1.0
    else
       IndexGrowSeason = 0.0
    endif 

    ! compute vegetation fraction
    ! input green vegetation fraction should be consistent with LeafAreaIndex
    if ( (OptDynamicVeg == 1) .or. (OptDynamicVeg == 6) .or. (OptDynamicVeg == 7) ) then      ! use VegFrac = VegFracGreen from input
       VegFrac = VegFracGreen
    elseif ( (OptDynamicVeg == 2) .or. (OptDynamicVeg == 3) .or. (OptDynamicVeg == 8) ) then  ! computed VegFrac from LeafAreaIndex & StemAreaIndex
       VegFrac = 1.0 - exp(-0.52 * (LeafAreaIndex + StemAreaIndex))
    elseif ( (OptDynamicVeg == 4) .or. (OptDynamicVeg == 5) .or. (OptDynamicVeg == 9) ) then  ! use yearly maximum vegetation fraction
       VegFrac = VegFracAnnMax
    else                                                                                      ! outside existing vegetation options
       call NoahmpStatusSet(status, NOAHMP_ERR_INVALID_DYNAMIC_VEGETATION, &
         NOAHMP_STATUS_FATAL, NOAHMP_STAGE_PHENOLOGY, &
         noahmp%config%domain%GridIndexI, noahmp%config%domain%GridIndexJ, &
         real(OptDynamicVeg,kind_noahmp), 0.0_kind_noahmp)
       return
    endif
    ! use maximum vegetation fraction for crop run
    if ( (OptCropModel > 0) .and. (CropType > 0) ) then
       VegFrac = VegFracAnnMax
    endif

    ! adjust unreasonable vegetation fraction
    if ( VegFrac <= 0.05 ) VegFrac = 0.05
    if ( (FlagUrban .eqv. .true.) .or. (VegType == IndexBarrenPoint) ) VegFrac = 0.0
    if ( (LeafAreaIndEff+StemAreaIndEff) == 0.0 ) VegFrac = 0.0

    ! determine if activate dynamic vegetation or crop run
    FlagDynamicCrop = .false.
    FlagDynamicVeg  = .false.
    if ( (OptDynamicVeg == 2) .or. (OptDynamicVeg == 5) .or. (OptDynamicVeg == 6) ) &
       FlagDynamicVeg = .true.
    if ( (OptCropModel > 0) .and. (CropType > 0) ) then
       FlagDynamicCrop = .true.
       FlagDynamicVeg  = .false.
    endif

    end associate

  end subroutine PhenologyMain

end module NoahmpGpuPhenologyMainMod
