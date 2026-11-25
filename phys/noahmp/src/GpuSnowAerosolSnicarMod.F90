module NoahmpGpuSnowAerosolSnicarMod

!!! compute aerosol content in snow and its evolution prepared for SNICAR snow albedo calculation

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuForcingSoaVarType, only : forcing_soa
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine SnowAerosolSnicar(noahmp)

! --------------------------------- Code history -----------------------------------
! Implementation: T.-S. Lin, C. He, et al. (2025, JHM)
! Adapted from CTSM, AerosolFluxes, AerosolMasses, CalcAndApplyAerosolFluxes modules
! ----------------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                          :: LoopInd                       ! do loop/array indices
    real(kind=kind_noahmp)           :: SnowMass                      ! liquid+ice snow mass in a layer [kg/m2]
    real(kind=kind_noahmp)           :: FluxInBChydrophi              ! flux of hydrophilic BC into   layer [kg/s]
    real(kind=kind_noahmp)           :: FluxOutBChydrophi             ! flux of hydrophilic BC out of layer [kg/s]
    real(kind=kind_noahmp)           :: FluxInBChydropho              ! flux of hydrophobic BC into   layer [kg/s]
    real(kind=kind_noahmp)           :: FluxOutBChydropho             ! flux of hydrophobic BC out of layer [kg/s]
    real(kind=kind_noahmp)           :: FluxInOChydrophi              ! flux of hydrophilic OC into   layer [kg/s]
    real(kind=kind_noahmp)           :: FluxOutOChydrophi             ! flux of hydrophilic OC out of layer [kg/s]
    real(kind=kind_noahmp)           :: FluxInOChydropho              ! flux of hydrophobic OC into   layer [kg/s]
    real(kind=kind_noahmp)           :: FluxOutOChydropho             ! flux of hydrophobic OC out of layer [kg/s]
    real(kind=kind_noahmp)           :: FluxInDust1                   ! flux of dust species 1 into   layer [kg/s]
    real(kind=kind_noahmp)           :: FluxOutDust1                  ! flux of dust species 1 out of layer [kg/s]
    real(kind=kind_noahmp)           :: FluxInDust2                   ! flux of dust species 2 into   layer [kg/s]
    real(kind=kind_noahmp)           :: FluxOutDust2                  ! flux of dust species 2 out of layer [kg/s]
    real(kind=kind_noahmp)           :: FluxInDust3                   ! flux of dust species 3 into   layer [kg/s]
    real(kind=kind_noahmp)           :: FluxOutDust3                  ! flux of dust species 3 out of layer [kg/s]
    real(kind=kind_noahmp)           :: FluxInDust4                   ! flux of dust species 4 into   layer [kg/s]
    real(kind=kind_noahmp)           :: FluxOutDust4                  ! flux of dust species 4 out of layer [kg/s]
    real(kind=kind_noahmp)           :: FluxInDust5                   ! flux of dust species 5 into   layer [kg/s]
    real(kind=kind_noahmp)           :: FluxOutDust5                  ! flux of dust species 5 out of layer [kg/s]
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                          &
              MainTimeStep           => config_soa%domain%MainTimeStep(soa_icol_)              ,& ! in,    noahmp main time step [s]
              NumSnowLayerMax        => config_soa%domain%NumSnowLayerMax(soa_icol_)           ,& ! in,    maximum number of snow layers
              NumSnowLayerNeg        => config_soa%domain%NumSnowLayerNeg(soa_icol_)           ,& ! in,    actual number of snow layers (negative)
              DepBChydropho          => forcing_soa%DepBChydropho(noahmp%config%domain%ColumnIndex)                   ,& ! in,    hydrophobic Black Carbon deposition [kg m-2 s-1] 
              DepBChydrophi          => forcing_soa%DepBChydrophi(noahmp%config%domain%ColumnIndex)                   ,& ! in,    hydrophillic Black Carbon deposition [kg m-2 s-1]
              DepOChydropho          => forcing_soa%DepOChydropho(noahmp%config%domain%ColumnIndex)                   ,& ! in,    hydrophobic Organic Carbon deposition [kg m-2 s-1]
              DepOChydrophi          => forcing_soa%DepOChydrophi(noahmp%config%domain%ColumnIndex)                   ,& ! in,    hydrophillic Organic Carbon deposition [kg m-2 s-1]
              DepDust1               => forcing_soa%DepDust1(noahmp%config%domain%ColumnIndex)                        ,& ! in,    dust species 1 deposition [kg m-2 s-1]
              DepDust2               => forcing_soa%DepDust2(noahmp%config%domain%ColumnIndex)                        ,& ! in,    dust species 2 deposition [kg m-2 s-1]
              DepDust3               => forcing_soa%DepDust3(noahmp%config%domain%ColumnIndex)                        ,& ! in,    dust species 3 deposition [kg m-2 s-1]
              DepDust4               => forcing_soa%DepDust4(noahmp%config%domain%ColumnIndex)                        ,& ! in,    dust species 4 deposition [kg m-2 s-1]
              DepDust5               => forcing_soa%DepDust5(noahmp%config%domain%ColumnIndex)                        ,& ! in,    dust species 5 deposition [kg m-2 s-1]
              ScavEffMeltScale       => water_soa%param%ScavEffMeltScale(soa_icol_)            ,& ! in,    Scaling factor modifying scavenging factors for aerosol in meltwater (-)
              ScavEffMeltBCphi       => water_soa%param%ScavEffMeltBCphi(soa_icol_)            ,& ! in,    scavenging factor for hydrophillic BC inclusion in meltwater [frc]
              ScavEffMeltBCpho       => water_soa%param%ScavEffMeltBCpho(soa_icol_)            ,& ! in,    scavenging factor for hydrophobic BC inclusion in meltwater  [frc]
              ScavEffMeltOCphi       => water_soa%param%ScavEffMeltOCphi(soa_icol_)            ,& ! in,    scavenging factor for hydrophillic OC inclusion in meltwater [frc]
              ScavEffMeltOCpho       => water_soa%param%ScavEffMeltOCpho(soa_icol_)            ,& ! in,    scavenging factor for hydrophobic OC inclusion in meltwater  [frc]
              ScavEffMeltDust1       => water_soa%param%ScavEffMeltDust1(soa_icol_)            ,& ! in,    scavenging factor for dust species 1 inclusion in meltwater  [frc]
              ScavEffMeltDust2       => water_soa%param%ScavEffMeltDust2(soa_icol_)            ,& ! in,    scavenging factor for dust species 2 inclusion in meltwater  [frc]
              ScavEffMeltDust3       => water_soa%param%ScavEffMeltDust3(soa_icol_)            ,& ! in,    scavenging factor for dust species 3 inclusion in meltwater  [frc]
              ScavEffMeltDust4       => water_soa%param%ScavEffMeltDust4(soa_icol_)            ,& ! in,    scavenging factor for dust species 4 inclusion in meltwater  [frc]
              ScavEffMeltDust5       => water_soa%param%ScavEffMeltDust5(soa_icol_)            ,& ! in,    scavenging factor for dust species 5 inclusion in meltwater  [frc]
              SnowIce                => water_soa%state%SnowIce                     ,& ! in,    snow layer ice [mm]
              SnowLiqWater           => water_soa%state%SnowLiqWater                ,& ! in,    snow layer liquid water [mm]
              SnowWaterEquiv         => water_soa%state%SnowWaterEquiv(soa_icol_)              ,& ! in,    snow water equivalent [mm]
              OutflowSnowLayer       => water_soa%flux%OutflowSnowLayer             ,& ! in,    water flow out of each snow layer [mm/s]
              MassBChydropho         => water_soa%state%MassBChydropho              ,& ! inout, mass of hydrophobic Black Carbon in snow [kg m-2]
              MassBChydrophi         => water_soa%state%MassBChydrophi              ,& ! inout, mass of hydrophillic Black Carbon in snow [kg m-2]
              MassOChydropho         => water_soa%state%MassOChydropho              ,& ! inout, mass of hydrophobic Organic Carbon in snow [kg m-2]
              MassOChydrophi         => water_soa%state%MassOChydrophi              ,& ! inout, mass of hydrophillic Organic Carbon in snow [kg m-2]
              MassDust1              => water_soa%state%MassDust1                   ,& ! inout, mass of dust species 1 in snow [kg m-2]
              MassDust2              => water_soa%state%MassDust2                   ,& ! inout, mass of dust species 2 in snow [kg m-2]
              MassDust3              => water_soa%state%MassDust3                   ,& ! inout, mass of dust species 3 in snow [kg m-2]
              MassDust4              => water_soa%state%MassDust4                   ,& ! inout, mass of dust species 4 in snow [kg m-2]
              MassDust5              => water_soa%state%MassDust5                   ,& ! inout, mass of dust species 5 in snow [kg m-2]
              MassConcBChydropho     => water_soa%state%MassConcBChydropho          ,& ! inout, mass concentration of hydrophobic Black Carbon in snow [kg/kg]
              MassConcBChydrophi     => water_soa%state%MassConcBChydrophi          ,& ! inout, mass concentration of hydrophillic Black Carbon in snow [kg/kg]
              MassConcOChydropho     => water_soa%state%MassConcOChydropho          ,& ! inout, mass concentration of hydrophobic Organic Carbon in snow [kg/kg]
              MassConcOChydrophi     => water_soa%state%MassConcOChydrophi          ,& ! inout, mass concentration of hydrophillic Organic Carbon in snow [kg/kg]
              MassConcDust1          => water_soa%state%MassConcDust1               ,& ! inout, mass concentration of dust species 1 in snow [kg/kg]
              MassConcDust2          => water_soa%state%MassConcDust2               ,& ! inout, mass concentration of dust species 2 in snow [kg/kg]
              MassConcDust3          => water_soa%state%MassConcDust3               ,& ! inout, mass concentration of dust species 3 in snow [kg/kg]
              MassConcDust4          => water_soa%state%MassConcDust4               ,& ! inout, mass concentration of dust species 4 in snow [kg/kg]
              MassConcDust5          => water_soa%state%MassConcDust5                & ! inout, mass concentration of dust species 5 in snow [kg/kg]
             )
! ----------------------------------------------------------------------

    ! initialize
    FluxInBChydropho  = 0.0
    FluxInBChydrophi  = 0.0
    FluxInOChydropho  = 0.0
    FluxInOChydrophi  = 0.0
    FluxInDust1       = 0.0
    FluxInDust2       = 0.0
    FluxInDust3       = 0.0
    FluxInDust4       = 0.0
    FluxInDust5       = 0.0
    FluxOutBChydropho = 0.0
    FluxOutBChydrophi = 0.0
    FluxOutOChydropho = 0.0
    FluxOutOChydrophi = 0.0
    FluxOutDust1      = 0.0
    FluxOutDust2      = 0.0
    FluxOutDust3      = 0.0
    FluxOutDust4      = 0.0
    FluxOutDust5      = 0.0

    ! compute aerosol mass in snow for each layer from interlayer flux
    do LoopInd = -NumSnowLayerMax+1, 0

       SnowMass = SnowLiqWater(soa_icol_, LoopInd) + SnowIce(soa_icol_, LoopInd)

       if (LoopInd >= NumSnowLayerNeg+1 .and. SnowMass > 0.0) then

          MassBChydropho(soa_icol_, LoopInd) =  MassBChydropho (soa_icol_, LoopInd) + FluxInBChydropho * MainTimeStep
          MassBChydrophi(soa_icol_, LoopInd) =  MassBChydrophi (soa_icol_, LoopInd) + FluxInBChydrophi * MainTimeStep
          MassOChydropho(soa_icol_, LoopInd) =  MassOChydropho (soa_icol_, LoopInd) + FluxInOChydropho * MainTimeStep
          MassOChydrophi(soa_icol_, LoopInd) =  MassOChydrophi (soa_icol_, LoopInd) + FluxInOChydrophi * MainTimeStep
          MassDust1(soa_icol_, LoopInd)      =  MassDust1 (soa_icol_, LoopInd)      + FluxInDust1 * MainTimeStep
          MassDust2(soa_icol_, LoopInd)      =  MassDust2 (soa_icol_, LoopInd)      + FluxInDust2 * MainTimeStep
          MassDust3(soa_icol_, LoopInd)      =  MassDust3 (soa_icol_, LoopInd)      + FluxInDust3 * MainTimeStep
          MassDust4(soa_icol_, LoopInd)      =  MassDust4 (soa_icol_, LoopInd)      + FluxInDust4 * MainTimeStep
          MassDust5(soa_icol_, LoopInd)      =  MassDust5 (soa_icol_, LoopInd)      + FluxInDust5 * MainTimeStep

          !BCPHO
          FluxOutBChydropho = OutflowSnowLayer(soa_icol_, LoopInd) * ScavEffMeltScale * &
                              ScavEffMeltBCpho * (MassBChydropho(soa_icol_, LoopInd) / SnowMass)
          if (FluxOutBChydropho * MainTimeStep > MassBChydropho(soa_icol_, LoopInd)) then
             FluxOutBChydropho = MassBChydropho(soa_icol_, LoopInd) / MainTimeStep
             MassBChydropho(soa_icol_, LoopInd) = 0.0
          else
             MassBChydropho(soa_icol_, LoopInd) = MassBChydropho(soa_icol_, LoopInd) - FluxOutBChydropho * MainTimeStep
          end if
          FluxInBChydropho = FluxOutBChydropho

          !BCPHI
          FluxOutBChydrophi = OutflowSnowLayer(soa_icol_, LoopInd) * ScavEffMeltScale * &
                              ScavEffMeltBCphi * (MassBChydrophi(soa_icol_, LoopInd) / SnowMass)
          if (FluxOutBChydrophi * MainTimeStep > MassBChydrophi(soa_icol_, LoopInd)) then
             FluxOutBChydrophi = MassBChydrophi(soa_icol_, LoopInd) / MainTimeStep
             MassBChydrophi(soa_icol_, LoopInd) = 0.0
          else
             MassBChydrophi(soa_icol_, LoopInd) = MassBChydrophi(soa_icol_, LoopInd) - FluxOutBChydrophi * MainTimeStep
          end if
          FluxInBChydrophi = FluxOutBChydrophi

          !OCPHO
          FluxOutOChydropho = OutflowSnowLayer(soa_icol_, LoopInd) * ScavEffMeltScale * &
                              ScavEffMeltOCpho * (MassOChydropho(soa_icol_, LoopInd) / SnowMass)
          if (FluxOutOChydropho * MainTimeStep > MassOChydropho(soa_icol_, LoopInd)) then
             FluxOutOChydropho = MassOChydropho(soa_icol_, LoopInd) / MainTimeStep
             MassOChydropho(soa_icol_, LoopInd) = 0.0
          else
             MassOChydropho(soa_icol_, LoopInd) = MassOChydropho(soa_icol_, LoopInd) - FluxOutOChydropho * MainTimeStep
          end if
          FluxInOChydropho = FluxOutOChydropho

          !OCPHI
          FluxOutOChydrophi = OutflowSnowLayer(soa_icol_, LoopInd) * ScavEffMeltScale * &
                              ScavEffMeltOCphi * (MassOChydrophi(soa_icol_, LoopInd) / SnowMass)
          if (FluxOutOChydrophi * MainTimeStep > MassOChydrophi(soa_icol_, LoopInd)) then
             FluxOutOChydrophi = MassOChydrophi(soa_icol_, LoopInd) / MainTimeStep
             MassOChydrophi(soa_icol_, LoopInd) = 0.0
          else
             MassOChydrophi(soa_icol_, LoopInd) = MassOChydrophi(soa_icol_, LoopInd) - FluxOutOChydrophi * MainTimeStep
          end if
          FluxInOChydrophi = FluxOutOChydrophi

          !Dust 1
          FluxOutDust1 = OutflowSnowLayer(soa_icol_, LoopInd) * ScavEffMeltScale * &
                         ScavEffMeltDust1 * (MassDust1(soa_icol_, LoopInd) / SnowMass)
          if (FluxOutDust1 * MainTimeStep > MassDust1(soa_icol_, LoopInd)) then
             FluxOutDust1 = MassDust1(soa_icol_, LoopInd) / MainTimeStep
             MassDust1(soa_icol_, LoopInd) = 0.0
          else
             MassDust1(soa_icol_, LoopInd) = MassDust1(soa_icol_, LoopInd) - FluxOutDust1 * MainTimeStep
          end if
          FluxInDust1 = FluxOutDust1

          !Dust 2
          FluxOutDust2 = OutflowSnowLayer(soa_icol_, LoopInd) * ScavEffMeltScale * &
                         ScavEffMeltDust2 * (MassDust2(soa_icol_, LoopInd) / SnowMass)
          if (FluxOutDust2 * MainTimeStep > MassDust2(soa_icol_, LoopInd)) then
             FluxOutDust2 = MassDust2(soa_icol_, LoopInd) / MainTimeStep
             MassDust2(soa_icol_, LoopInd) = 0.0
          else
             MassDust2(soa_icol_, LoopInd) = MassDust2(soa_icol_, LoopInd) - FluxOutDust2 * MainTimeStep
          end if
          FluxInDust2 = FluxOutDust2

          !Dust 3
          FluxOutDust3 = OutflowSnowLayer(soa_icol_, LoopInd) * ScavEffMeltScale * &
                         ScavEffMeltDust3 * (MassDust3(soa_icol_, LoopInd) / SnowMass)
          if (FluxOutDust3 * MainTimeStep > MassDust3(soa_icol_, LoopInd)) then
             FluxOutDust3 = MassDust3(soa_icol_, LoopInd) / MainTimeStep
             MassDust3(soa_icol_, LoopInd) = 0.0
          else
             MassDust3(soa_icol_, LoopInd) = MassDust3(soa_icol_, LoopInd) - FluxOutDust3 * MainTimeStep
          end if
          FluxInDust3 = FluxOutDust3

          !Dust 4
          FluxOutDust4 = OutflowSnowLayer(soa_icol_, LoopInd) * ScavEffMeltScale * &
                         ScavEffMeltDust4 * (MassDust4(soa_icol_, LoopInd) / SnowMass)
          if (FluxOutDust4 * MainTimeStep > MassDust4(soa_icol_, LoopInd)) then
             FluxOutDust4 = MassDust4(soa_icol_, LoopInd) / MainTimeStep
             MassDust4(soa_icol_, LoopInd) = 0.0
          else
             MassDust4(soa_icol_, LoopInd) = MassDust4(soa_icol_, LoopInd) - FluxOutDust4 * MainTimeStep
          end if
          FluxInDust4 = FluxOutDust4

          !Dust 5
          FluxOutDust5 = OutflowSnowLayer(soa_icol_, LoopInd) * ScavEffMeltScale * &
                         ScavEffMeltDust5 * (MassDust5(soa_icol_, LoopInd) / SnowMass)
          if (FluxOutDust5 * MainTimeStep > MassDust5(soa_icol_, LoopInd)) then
             FluxOutDust5 = MassDust5(soa_icol_, LoopInd) / MainTimeStep
             MassDust5(soa_icol_, LoopInd) = 0.0
          else
             MassDust5(soa_icol_, LoopInd) = MassDust5(soa_icol_, LoopInd) - FluxOutDust5 * MainTimeStep
          end if
          FluxInDust5 = FluxOutDust5

       else ! SnowMass <=0 or non-existence snow layer

          MassBChydropho(soa_icol_, LoopInd) = 0.0
          MassBChydrophi(soa_icol_, LoopInd) = 0.0
          MassOChydropho(soa_icol_, LoopInd) = 0.0
          MassOChydrophi(soa_icol_, LoopInd) = 0.0
          MassDust1(soa_icol_, LoopInd)      = 0.0
          MassDust2(soa_icol_, LoopInd)      = 0.0
          MassDust3(soa_icol_, LoopInd)      = 0.0
          MassDust4(soa_icol_, LoopInd)      = 0.0
          MassDust5(soa_icol_, LoopInd)      = 0.0
          FluxInBChydropho        = 0.0
          FluxInBChydrophi        = 0.0
          FluxInOChydropho        = 0.0
          FluxInOChydrophi        = 0.0
          FluxInDust1             = 0.0
          FluxInDust2             = 0.0
          FluxInDust3             = 0.0
          FluxInDust4             = 0.0
          FluxInDust5             = 0.0
          FluxOutBChydropho       = 0.0
          FluxOutBChydrophi       = 0.0
          FluxOutOChydropho       = 0.0
          FluxOutOChydrophi       = 0.0
          FluxOutDust1            = 0.0
          FluxOutDust2            = 0.0
          FluxOutDust3            = 0.0
          FluxOutDust4            = 0.0
          FluxOutDust5            = 0.0

       endif
    enddo

    ! update aerosol mass for the top snow layer from atmos deposition flux
    if (NumSnowLayerNeg < 0 ) then
       MassBChydropho(soa_icol_, NumSnowLayerNeg+1) =  MassBChydropho (soa_icol_, NumSnowLayerNeg+1) +  DepBChydropho * MainTimeStep
       MassBChydrophi(soa_icol_, NumSnowLayerNeg+1) =  MassBChydrophi (soa_icol_, NumSnowLayerNeg+1) +  DepBChydrophi * MainTimeStep
       MassOChydropho(soa_icol_, NumSnowLayerNeg+1) =  MassOChydropho (soa_icol_, NumSnowLayerNeg+1) +  DepOChydropho * MainTimeStep
       MassOChydrophi(soa_icol_, NumSnowLayerNeg+1) =  MassOChydrophi (soa_icol_, NumSnowLayerNeg+1) +  DepOChydrophi * MainTimeStep
       MassDust1(soa_icol_, NumSnowLayerNeg+1)      =  MassDust1 (soa_icol_, NumSnowLayerNeg+1)      +  DepDust1 * MainTimeStep
       MassDust2(soa_icol_, NumSnowLayerNeg+1)      =  MassDust2 (soa_icol_, NumSnowLayerNeg+1)      +  DepDust2 * MainTimeStep
       MassDust3(soa_icol_, NumSnowLayerNeg+1)      =  MassDust3 (soa_icol_, NumSnowLayerNeg+1)      +  DepDust3 * MainTimeStep
       MassDust4(soa_icol_, NumSnowLayerNeg+1)      =  MassDust4 (soa_icol_, NumSnowLayerNeg+1)      +  DepDust4 * MainTimeStep
       MassDust5(soa_icol_, NumSnowLayerNeg+1)      =  MassDust5 (soa_icol_, NumSnowLayerNeg+1)      +  DepDust5 * MainTimeStep
    endif

    ! update aerosol mass concentration in snow for each layer
    do LoopInd = -NumSnowLayerMax+1, 0

       SnowMass = SnowLiqWater(soa_icol_, LoopInd) + SnowIce(soa_icol_, LoopInd) 

       if (LoopInd >= NumSnowLayerNeg+1 .and. SnowMass > 0.0) then
          MassConcBChydropho(soa_icol_, LoopInd) =  MassBChydropho(soa_icol_, LoopInd) / SnowMass
          MassConcBChydrophi(soa_icol_, LoopInd) =  MassBChydrophi(soa_icol_, LoopInd) / SnowMass
          MassConcOChydropho(soa_icol_, LoopInd) =  MassOChydropho(soa_icol_, LoopInd) / SnowMass
          MassConcOChydrophi(soa_icol_, LoopInd) =  MassOChydrophi(soa_icol_, LoopInd) / SnowMass
          MassConcDust1(soa_icol_, LoopInd)      =  MassDust1(soa_icol_, LoopInd) / SnowMass
          MassConcDust2(soa_icol_, LoopInd)      =  MassDust2(soa_icol_, LoopInd) / SnowMass
          MassConcDust3(soa_icol_, LoopInd)      =  MassDust3(soa_icol_, LoopInd) / SnowMass
          MassConcDust4(soa_icol_, LoopInd)      =  MassDust4(soa_icol_, LoopInd) / SnowMass
          MassConcDust5(soa_icol_, LoopInd)      =  MassDust5(soa_icol_, LoopInd) / SnowMass
       else
          MassConcBChydropho(soa_icol_, LoopInd) =  0.0
          MassConcBChydrophi(soa_icol_, LoopInd) =  0.0
          MassConcOChydropho(soa_icol_, LoopInd) =  0.0
          MassConcOChydrophi(soa_icol_, LoopInd) =  0.0
          MassConcDust1(soa_icol_, LoopInd)      =  0.0
          MassConcDust2(soa_icol_, LoopInd)      =  0.0
          MassConcDust3(soa_icol_, LoopInd)      =  0.0
          MassConcDust4(soa_icol_, LoopInd)      =  0.0
          MassConcDust5(soa_icol_, LoopInd)      =  0.0
          MassBChydropho(soa_icol_, LoopInd)     =  0.0
          MassBChydrophi(soa_icol_, LoopInd)     =  0.0
          MassOChydropho(soa_icol_, LoopInd)     =  0.0
          MassOChydrophi(soa_icol_, LoopInd)     =  0.0
          MassDust1(soa_icol_, LoopInd)          =  0.0
          MassDust2(soa_icol_, LoopInd)          =  0.0
          MassDust3(soa_icol_, LoopInd)          =  0.0
          MassDust4(soa_icol_, LoopInd)          =  0.0
          MassDust5(soa_icol_, LoopInd)          =  0.0
       endif

    enddo

    ! special treatment for very shallow snowpack (NumSnowLayerNeg = 0 and SnowMass > 0.0)
    if ( NumSnowLayerNeg == 0 ) then

       SnowMass = SnowWaterEquiv

       if ( SnowMass > 0.1 ) then ! set minimum threshold (0.1 mm SWE) for computing aerosol-snow albedo
          MassBChydropho(soa_icol_, 0)     =  MassBChydropho (soa_icol_, 0) +  DepBChydropho * MainTimeStep
          MassBChydrophi(soa_icol_, 0)     =  MassBChydrophi (soa_icol_, 0) +  DepBChydrophi * MainTimeStep
          MassOChydropho(soa_icol_, 0)     =  MassOChydropho (soa_icol_, 0) +  DepOChydropho * MainTimeStep
          MassOChydrophi(soa_icol_, 0)     =  MassOChydrophi (soa_icol_, 0) +  DepOChydrophi * MainTimeStep
          MassDust1(soa_icol_, 0)          =  MassDust1 (soa_icol_, 0)      +  DepDust1 * MainTimeStep
          MassDust2(soa_icol_, 0)          =  MassDust2 (soa_icol_, 0)      +  DepDust2 * MainTimeStep
          MassDust3(soa_icol_, 0)          =  MassDust3 (soa_icol_, 0)      +  DepDust3 * MainTimeStep
          MassDust4(soa_icol_, 0)          =  MassDust4 (soa_icol_, 0)      +  DepDust4 * MainTimeStep
          MassDust5(soa_icol_, 0)          =  MassDust5 (soa_icol_, 0)      +  DepDust5 * MainTimeStep
          MassConcBChydropho(soa_icol_, 0) =  MassBChydropho(soa_icol_, 0) / SnowMass
          MassConcBChydrophi(soa_icol_, 0) =  MassBChydrophi(soa_icol_, 0) / SnowMass
          MassConcOChydropho(soa_icol_, 0) =  MassOChydropho(soa_icol_, 0) / SnowMass
          MassConcOChydrophi(soa_icol_, 0) =  MassOChydrophi(soa_icol_, 0) / SnowMass
          MassConcDust1(soa_icol_, 0)      =  MassDust1(soa_icol_, 0) / SnowMass
          MassConcDust2(soa_icol_, 0)      =  MassDust2(soa_icol_, 0) / SnowMass
          MassConcDust3(soa_icol_, 0)      =  MassDust3(soa_icol_, 0) / SnowMass
          MassConcDust4(soa_icol_, 0)      =  MassDust4(soa_icol_, 0) / SnowMass
          MassConcDust5(soa_icol_, 0)      =  MassDust5(soa_icol_, 0) / SnowMass
       else
          MassBChydropho(soa_icol_, 0)     =  0.0
          MassBChydrophi(soa_icol_, 0)     =  0.0
          MassOChydropho(soa_icol_, 0)     =  0.0
          MassOChydrophi(soa_icol_, 0)     =  0.0
          MassDust1(soa_icol_, 0)          =  0.0
          MassDust2(soa_icol_, 0)          =  0.0
          MassDust3(soa_icol_, 0)          =  0.0
          MassDust4(soa_icol_, 0)          =  0.0
          MassDust5(soa_icol_, 0)          =  0.0
          MassConcBChydropho(soa_icol_, 0) =  0.0
          MassConcBChydrophi(soa_icol_, 0) =  0.0
          MassConcOChydropho(soa_icol_, 0) =  0.0
          MassConcOChydrophi(soa_icol_, 0) =  0.0
          MassConcDust1(soa_icol_, 0)      =  0.0
          MassConcDust2(soa_icol_, 0)      =  0.0
          MassConcDust3(soa_icol_, 0)      =  0.0
          MassConcDust4(soa_icol_, 0)      =  0.0
          MassConcDust5(soa_icol_, 0)      =  0.0
       endif

    endif

    end associate

  end subroutine SnowAerosolSnicar

end module NoahmpGpuSnowAerosolSnicarMod
