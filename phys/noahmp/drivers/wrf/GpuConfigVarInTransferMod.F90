module NoahmpGpuConfigVarInTransferMod

! S4c GENERATED TRANSFER CLONE: capability-false branches and dead parameter copies are absent.
! Source file: ConfigVarInTransferMod.F90; regenerate with generate_s4c_specialized.py.

! S4 GENERATED EXPLICIT-INDEX CLONE: no shared NoahmpIO I/J/ICE mutation.
! Regenerate with generate_s4_specialized.py.

!!! Transfer input 2-D NoahmpIO Configuration variables to 1-D column variable
!!! 1-D variables should be first defined in /src/ConfigVarType.F90
!!! 2-D variables should be first defined in NoahmpIOVarType.F90

! ------------------------ Code history -----------------------------------
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

  use Machine
  use NoahmpIOVarType, only : NoahmpIO_type
  use NoahmpGpuVarType
  use NoahmpC4ParameterTypeMod, only : noahmp_c4_parameter_payload_type
  use NoahmpGpuStatusMod, only : noahmp_status_type, NoahmpStatusSet, &
    NOAHMP_STATUS_WARNING, NOAHMP_STAGE_CONFIG, NOAHMP_WARN_SOIL_TYPE_WATER_AT_LAND
  use NoahmpGpuConfigSoaVarType, only : config_soa

  implicit none

contains

!=== initialize with input/restart data or table values

  subroutine ConfigVarInTransfer(noahmp, NoahmpIO, ColumnIndex, GridIndexI, GridIndexJ, &
                                 IndicatorIceSfc, status, parameters)

    !$acc routine seq

    implicit none

    type(NoahmpIO_type) , intent(inout) :: NoahmpIO
    type(noahmp_type),    intent(inout) :: noahmp
    integer,              intent(in)    :: ColumnIndex, GridIndexI, GridIndexJ, IndicatorIceSfc
    type(noahmp_status_type), intent(inout) :: status
    type(noahmp_c4_parameter_payload_type), intent(in) :: parameters
    integer :: soa_icol_

! --------------------------------------------------------------------- 
    soa_icol_ = ColumnIndex
    associate(                                      &
              I               => GridIndexI        ,&
              J               => GridIndexJ        ,&
              NumSnowLayerMax => NoahmpIO%NSNOW    ,&
              NumSoilLayer    => NoahmpIO%NSOIL     &
             )
! ---------------------------------------------------------------------

    ! config namelist variable
    config_soa%nmlist%OptDynamicVeg(soa_icol_)               = NoahmpIO%IOPT_DVEG
    config_soa%nmlist%OptRainSnowPartition(soa_icol_)        = NoahmpIO%IOPT_SNF
    config_soa%nmlist%OptSoilWaterTranspiration(soa_icol_)   = NoahmpIO%IOPT_BTR
    config_soa%nmlist%OptGroundResistanceEvap(soa_icol_)     = NoahmpIO%IOPT_RSF
    config_soa%nmlist%OptSurfaceDrag(soa_icol_)              = NoahmpIO%IOPT_SFC
    config_soa%nmlist%OptStomataResistance(soa_icol_)        = NoahmpIO%IOPT_CRS
    config_soa%nmlist%OptSnowAlbedo(soa_icol_)               = NoahmpIO%IOPT_ALB
    config_soa%nmlist%OptCanopyRadiationTransfer(soa_icol_)  = NoahmpIO%IOPT_RAD
    config_soa%nmlist%OptSnowSoilTempTime(soa_icol_)         = NoahmpIO%IOPT_STC
    config_soa%nmlist%OptSnowThermConduct(soa_icol_)         = NoahmpIO%IOPT_TKSNO
    config_soa%nmlist%OptSoilTemperatureBottom(soa_icol_)    = NoahmpIO%IOPT_TBOT
    config_soa%nmlist%OptSoilSupercoolWater(soa_icol_)       = NoahmpIO%IOPT_FRZ
    config_soa%nmlist%OptSoilPermeabilityFrozen(soa_icol_)   = NoahmpIO%IOPT_INF
    config_soa%nmlist%OptDynVicInfiltration(soa_icol_)       = NoahmpIO%IOPT_INFDV
    config_soa%nmlist%OptTileDrainage(soa_icol_)             = NoahmpIO%IOPT_TDRN
    config_soa%nmlist%OptIrrigation(soa_icol_)               = NoahmpIO%IOPT_IRR
    config_soa%nmlist%OptIrrigationMethod(soa_icol_)         = NoahmpIO%IOPT_IRRM
    config_soa%nmlist%OptCropModel(soa_icol_)                = NoahmpIO%IOPT_CROP
    config_soa%nmlist%OptSoilProperty(soa_icol_)             = NoahmpIO%IOPT_SOIL
    config_soa%nmlist%OptPedotransfer(soa_icol_)             = NoahmpIO%IOPT_PEDO
    config_soa%nmlist%OptRunoffSurface(soa_icol_)            = NoahmpIO%IOPT_RUNSRF
    config_soa%nmlist%OptRunoffSubsurface(soa_icol_)         = NoahmpIO%IOPT_RUNSUB
    config_soa%nmlist%OptGlacierTreatment(soa_icol_)         = NoahmpIO%IOPT_GLA
    config_soa%nmlist%OptSnowCompaction(soa_icol_)           = NoahmpIO%IOPT_COMPACT
    config_soa%nmlist%OptWetlandModel(soa_icol_)             = NoahmpIO%IOPT_WETLAND
    config_soa%nmlist%OptSnowCoverGround(soa_icol_)          = NoahmpIO%IOPT_SCF


    ! config domain variable
    config_soa%domain%SurfaceType(soa_icol_)                 = 1
    config_soa%domain%NumSwRadBand(soa_icol_)                = NoahmpIO%NUMRAD
    config_soa%domain%SoilColor(soa_icol_)                   = 4
    config_soa%domain%NumCropGrowStage(soa_icol_)            = 8
    config_soa%domain%FlagSoilProcess(soa_icol_)             = NoahmpIO%calculate_soil
    config_soa%domain%NumSoilTimeStep(soa_icol_)             = NoahmpIO%soil_update_steps
    config_soa%domain%NumSnowLayerMax(soa_icol_)             = NoahmpIO%NSNOW
    config_soa%domain%NumSnowLayerNeg(soa_icol_)             = NoahmpIO%ISNOWXY(I,J)
    config_soa%domain%NumSoilLayer(soa_icol_)                = NoahmpIO%NSOIL
    noahmp%config%domain%ColumnIndex                 = ColumnIndex
    noahmp%config%domain%GridIndexI                  = GridIndexI
    noahmp%config%domain%GridIndexJ                  = GridIndexJ
    config_soa%domain%MainTimeStep(soa_icol_)                = NoahmpIO%DTBL
    config_soa%domain%SoilTimeStep(soa_icol_)                = NoahmpIO%DTBL * NoahmpIO%soil_update_steps
    config_soa%domain%GridSize(soa_icol_)                    = sqrt(max(10.0,NoahmpIO%DX) * max(10.0,NoahmpIO%DY))
    config_soa%domain%LandUseDataName(soa_icol_)             = 1  ! C5/C1 enum: capability-frozen USGS
    config_soa%domain%VegType(soa_icol_)                     = NoahmpIO%IVGTYP(I,J)
    config_soa%domain%CropType(soa_icol_)                    = NoahmpIO%CROPCAT(I,J)
    config_soa%domain%IndicatorIceSfc(soa_icol_)             = IndicatorIceSfc
    config_soa%domain%DayJulianInYear(soa_icol_)             = NoahmpIO%JULIAN
    config_soa%domain%NumDayInYear(soa_icol_)                = NoahmpIO%YEARLEN
    config_soa%domain%Latitude(soa_icol_)                    = NoahmpIO%XLAT(I,J)
    config_soa%domain%RefHeightAboveSfc(soa_icol_)           = NoahmpIO%DZ8W(I,1,J)*0.5
    config_soa%domain%ThicknessAtmosBotLayer(soa_icol_)      = NoahmpIO%DZ8W(I,1,J)
    config_soa%domain%CosSolarZenithAngle(soa_icol_)         = NoahmpIO%COSZEN(I,J) 
    config_soa%domain%IndexWaterPoint(soa_icol_)             = parameters%iswater_table
    config_soa%domain%IndexBarrenPoint(soa_icol_)            = parameters%isbarren_table
    config_soa%domain%IndexIcePoint(soa_icol_)               = parameters%isice_table
    config_soa%domain%IndexCropPoint(soa_icol_)              = parameters%iscrop_table
    config_soa%domain%IndexEBLForest(soa_icol_)              = parameters%eblforest_table
    config_soa%domain%RunoffSlopeType(soa_icol_)             = NoahmpIO%SLOPETYP
    config_soa%domain%DepthSoilTempBottom(soa_icol_)         = parameters%zbot_table


    ! the following initialization cannot be done in ConfigVarInitMod
    ! because the NumSoilLayer and NumSnowLayerMax are initialized with input values in this module
    
    config_soa%domain%SoilType              (soa_icol_, :)   = undefined_int
    config_soa%domain%DepthSoilLayer        (soa_icol_, :)   = undefined_real
    config_soa%domain%ThicknessSoilLayer    (soa_icol_, :)   = undefined_real
    config_soa%domain%ThicknessSnowSoilLayer(soa_icol_, :)   = undefined_real
    config_soa%domain%DepthSnowSoilLayer    (soa_icol_, :)   = undefined_real

       config_soa%domain%SoilType(soa_icol_, 1:NumSoilLayer) = NoahmpIO%ISLTYP(I,J)  ! soil type same in all layers
       
    config_soa%domain%DepthSoilLayer(soa_icol_, 1:NumSoilLayer) = NoahmpIO%ZSOIL(1:NumSoilLayer)
    config_soa%domain%DepthSnowSoilLayer(soa_icol_, -NumSnowLayerMax+1:NumSoilLayer) = &
                         NoahmpIO%ZSNSOXY(I,-NumSnowLayerMax+1:NumSoilLayer,J)

    ! treatment for urban point
    if ( (NoahmpIO%IVGTYP(I,J) == parameters%isurban_table) .or. &
         (NoahmpIO%IVGTYP(I,J) > parameters%urbtype_beg) ) then
       if ( NoahmpIO%SF_URBAN_PHYSICS == 0 ) then
          config_soa%domain%VegType(soa_icol_) = parameters%isurban_table
          config_soa%domain%FlagUrban(soa_icol_) = .true.
       endif
    endif

    ! treatment for crop point
    config_soa%domain%CropType(soa_icol_) = 0
       

    ! correct inconsistent soil type
    if ( any(config_soa%domain%SoilType(soa_icol_, :) == 14) .and. (NoahmpIO%XICE(I,J) == 0.0) ) then
       call NoahmpStatusSet(status, NOAHMP_WARN_SOIL_TYPE_WATER_AT_LAND, &
         NOAHMP_STATUS_WARNING, NOAHMP_STAGE_CONFIG, I, J, 14.0_kind_noahmp, 7.0_kind_noahmp)
       config_soa%domain%SoilType(soa_icol_, :) = 7
    endif

    ! set warning message for inconsistent surface and subsurface runoff option
    ! for now, only the same options for surface and subsurface runoff have been tested

    end associate

  end subroutine ConfigVarInTransfer

end module NoahmpGpuConfigVarInTransferMod
