module NoahmpGpuAtmosForcingMod

!!! Process input atmospheric forcing variables

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuForcingSoaVarType, only : forcing_soa
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine ProcessAtmosForcing(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: ATM
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local varibles
    integer                          :: LoopInd                ! loop index
    integer, parameter               :: LoopNum = 10           ! iterations for Twet calculation
    real(kind=kind_noahmp)           :: PrecipFrozenTot        ! total frozen precipitation [mm/s] ! MB/AN : v3.7
    real(kind=kind_noahmp)           :: RadDirFrac             ! direct solar radiation fraction
    real(kind=kind_noahmp)           :: RadVisFrac             ! visible band solar radiation fraction
    real(kind=kind_noahmp)           :: VapPresSat             ! saturated vapor pressure of air
    real(kind=kind_noahmp)           :: LatHeatVap             ! latent heat of vapor/sublimation
    real(kind=kind_noahmp)           :: PsychConst             ! (cp*p)/(eps*L), psychrometric coefficient
    real(kind=kind_noahmp)           :: TemperatureDegC        ! air temperature [C]
    real(kind=kind_noahmp)           :: TemperatureWetBulb     ! wetbulb temperature
    integer :: soa_icol_

! ------------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                        &
              CosSolarZenithAngle     => config_soa%domain%CosSolarZenithAngle(soa_icol_)    ,& ! in,  cosine solar zenith angle [0-1]
              OptRainSnowPartition    => config_soa%nmlist%OptRainSnowPartition(soa_icol_)   ,& ! in,  rain-snow partition physics option
              PressureAirRefHeight    => forcing_soa%PressureAirRefHeight(noahmp%config%domain%ColumnIndex)         ,& ! in,  air pressure [Pa] at reference height
              TemperatureAirRefHeight => forcing_soa%TemperatureAirRefHeight(noahmp%config%domain%ColumnIndex)      ,& ! in,  air temperature [K] at reference height
              SpecHumidityRefHeight   => forcing_soa%SpecHumidityRefHeight(noahmp%config%domain%ColumnIndex)        ,& ! in,  specific humidity [kg/kg] forcing at reference height
              PrecipConvRefHeight     => forcing_soa%PrecipConvRefHeight(noahmp%config%domain%ColumnIndex)          ,& ! in,  convective precipitation rate [mm/s] at reference height
              PrecipNonConvRefHeight  => forcing_soa%PrecipNonConvRefHeight(noahmp%config%domain%ColumnIndex)       ,& ! in,  non-convective precipitation rate [mm/s] at reference height
              PrecipShConvRefHeight   => forcing_soa%PrecipShConvRefHeight(noahmp%config%domain%ColumnIndex)        ,& ! in,  shallow convective precipitation rate [mm/s] at reference height
              PrecipSnowRefHeight     => forcing_soa%PrecipSnowRefHeight(noahmp%config%domain%ColumnIndex)          ,& ! in,  snowfall rate [mm/s] at reference height
              PrecipGraupelRefHeight  => forcing_soa%PrecipGraupelRefHeight(noahmp%config%domain%ColumnIndex)       ,& ! in,  graupel rate [mm/s] at reference height
              PrecipHailRefHeight     => forcing_soa%PrecipHailRefHeight(noahmp%config%domain%ColumnIndex)          ,& ! in,  hail rate [mm/s] at reference height
              RadSwDownRefHeight      => forcing_soa%RadSwDownRefHeight(noahmp%config%domain%ColumnIndex)           ,& ! in,  downward shortwave radiation [W/m2] at reference height
              WindEastwardRefHeight   => forcing_soa%WindEastwardRefHeight(noahmp%config%domain%ColumnIndex)        ,& ! in,  wind speed [m/s] in eastward direction at reference height
              WindNorthwardRefHeight  => forcing_soa%WindNorthwardRefHeight(noahmp%config%domain%ColumnIndex)       ,& ! in,  wind speed [m/s] in northward direction at reference height
              RadSwVisFrac            => forcing_soa%RadSwVisFrac(noahmp%config%domain%ColumnIndex)                 ,& ! in,  downward solar radiation visible band fraction
              RadSwDirFrac            => forcing_soa%RadSwDirFrac(noahmp%config%domain%ColumnIndex)                 ,& ! in,  downward solar radiation direct beam fraction
              SnowfallDensityMax      => water_soa%param%SnowfallDensityMax(soa_icol_)       ,& ! in,  maximum fresh snowfall density [kg/m3]
              TemperaturePotRefHeight => energy_soa%state%TemperaturePotRefHeight(soa_icol_) ,& ! out, surface potential temperature [K]
              PressureVaporRefHeight  => energy_soa%state%PressureVaporRefHeight(soa_icol_)  ,& ! out, vapor pressure air [Pa] at reference height
              DensityAirRefHeight     => energy_soa%state%DensityAirRefHeight(soa_icol_)     ,& ! out, density air [kg/m3]
              WindSpdRefHeight        => energy_soa%state%WindSpdRefHeight(soa_icol_)        ,& ! out, wind speed [m/s] at reference height
              RadSwDownDir            => energy_soa%flux%RadSwDownDir             ,& ! out, incoming direct solar radiation [W/m2]
              RadSwDownDif            => energy_soa%flux%RadSwDownDif             ,& ! out, incoming diffuse solar radiation [W/m2]
              RainfallRefHeight       => water_soa%flux%RainfallRefHeight(soa_icol_)         ,& ! out, rainfall [mm/s] at reference height
              SnowfallRefHeight       => water_soa%flux%SnowfallRefHeight(soa_icol_)         ,& ! out, liquid equivalent snowfall [mm/s] at reference height
              PrecipTotRefHeight      => water_soa%flux%PrecipTotRefHeight(soa_icol_)        ,& ! out, total precipitation [mm/s] at reference height
              PrecipConvTotRefHeight  => water_soa%flux%PrecipConvTotRefHeight(soa_icol_)    ,& ! out, total convective precipitation [mm/s] at reference height
              PrecipLargeSclRefHeight => water_soa%flux%PrecipLargeSclRefHeight(soa_icol_)   ,& ! out, large-scale precipitation [mm/s] at reference height
              PrecipAreaFrac          => water_soa%state%PrecipAreaFrac(soa_icol_)           ,& ! out, fraction of area receiving precipitation
              FrozenPrecipFrac        => water_soa%state%FrozenPrecipFrac(soa_icol_)         ,& ! out, frozen precipitation fraction
              SnowfallDensity         => water_soa%state%SnowfallDensity(soa_icol_)           & ! out, bulk density of snowfall [kg/m3]
             )
! ------------------------------------------------------------------------

    ! surface air variables
    TemperaturePotRefHeight = TemperatureAirRefHeight * &
                              (PressureAirRefHeight / PressureAirRefHeight) ** (ConstGasDryAir / ConstHeatCapacAir) 
    PressureVaporRefHeight  = SpecHumidityRefHeight * PressureAirRefHeight / (0.622 + 0.378*SpecHumidityRefHeight)
    DensityAirRefHeight     = (PressureAirRefHeight - 0.378*PressureVaporRefHeight) / &
                              (ConstGasDryAir * TemperatureAirRefHeight)

    ! downward solar radiation
    RadDirFrac = 0.7
    RadVisFrac = 0.5

    if ( RadSwDirFrac >= 0.0 .and. RadSwDirFrac <= 1.0 ) then
       RadDirFrac   = RadSwDirFrac
    else
       RadSwDirFrac = RadDirFrac
    endif

    if ( RadSwVisFrac >= 0.0 .and. RadSwVisFrac <= 1.0 ) then 
       RadVisFrac   = RadSwVisFrac
    else
       RadSwVisFrac = RadVisFrac
    endif

    if ( CosSolarZenithAngle <= 0.0 ) RadSwDownRefHeight = 0.0                  ! filter by solar zenith angle
    RadSwDownDir(soa_icol_, 1) = RadSwDownRefHeight * RadDirFrac       * RadVisFrac        ! direct  vis
    RadSwDownDir(soa_icol_, 2) = RadSwDownRefHeight * RadDirFrac       * (1.0-RadVisFrac)  ! direct  nir
    RadSwDownDif(soa_icol_, 1) = RadSwDownRefHeight * (1.0-RadDirFrac) * RadVisFrac        ! diffuse vis
    RadSwDownDif(soa_icol_, 2) = RadSwDownRefHeight * (1.0-RadDirFrac) * (1.0-RadVisFrac)  ! diffuse nir

    ! precipitation
    PrecipTotRefHeight = PrecipConvRefHeight + PrecipNonConvRefHeight + PrecipShConvRefHeight
    if ( OptRainSnowPartition == 4 ) then
       PrecipConvTotRefHeight  = PrecipConvRefHeight + PrecipShConvRefHeight
       PrecipLargeSclRefHeight = PrecipNonConvRefHeight
    else
       PrecipConvTotRefHeight  = 0.10 * PrecipTotRefHeight
       PrecipLargeSclRefHeight = 0.90 * PrecipTotRefHeight
    endif

    ! fractional area that receives precipitation (see, Niu et al. 2005)
    PrecipAreaFrac = 0.0
    if ( (PrecipConvTotRefHeight+PrecipLargeSclRefHeight) > 0.0 ) then
       PrecipAreaFrac = (PrecipConvTotRefHeight + PrecipLargeSclRefHeight) / &
                        (10.0*PrecipConvTotRefHeight + PrecipLargeSclRefHeight)
    endif

    ! partition precipitation into rain and snow. Moved from CANWAT MB/AN: v3.7
    ! Jordan (1991)
    if ( OptRainSnowPartition == 1 ) then
       if ( TemperatureAirRefHeight > (ConstFreezePoint+2.5) ) then
          FrozenPrecipFrac = 0.0
       else
          if ( TemperatureAirRefHeight <= (ConstFreezePoint+0.5) ) then
             FrozenPrecipFrac = 1.0
          elseif ( TemperatureAirRefHeight <= (ConstFreezePoint+2.0) ) then
             FrozenPrecipFrac = 1.0 - (-54.632 + 0.2*TemperatureAirRefHeight)
          else
             FrozenPrecipFrac = 0.6
          endif
       endif
    endif

    ! BATS scheme
    if ( OptRainSnowPartition == 2 ) then
       if ( TemperatureAirRefHeight >= (ConstFreezePoint+2.2) ) then
          FrozenPrecipFrac = 0.0
       else
          FrozenPrecipFrac = 1.0
       endif
    endif

    ! Simple temperature scheme
    if ( OptRainSnowPartition == 3 ) then
       if ( TemperatureAirRefHeight >= ConstFreezePoint ) then
          FrozenPrecipFrac = 0.0
       else
          FrozenPrecipFrac = 1.0
       endif
    endif

    ! Use WRF microphysics output
    ! Hedstrom NR and JW Pomeroy (1998), Hydrol. Processes, 12, 1611-1625
    SnowfallDensity = min( SnowfallDensityMax, 67.92+51.25*exp((TemperatureAirRefHeight-ConstFreezePoint)/2.59) )   ! fresh snow density !MB/AN: change to MIN  
    if ( OptRainSnowPartition == 4 ) then
       PrecipFrozenTot = PrecipSnowRefHeight + PrecipGraupelRefHeight + PrecipHailRefHeight
       if ( (PrecipNonConvRefHeight > 0.0) .and. (PrecipFrozenTot > 0.0) ) then
          FrozenPrecipFrac  = min( 1.0, PrecipFrozenTot/PrecipNonConvRefHeight )
          FrozenPrecipFrac  = max( 0.0, FrozenPrecipFrac )
          SnowfallDensity   = SnowfallDensity     * (PrecipSnowRefHeight/PrecipFrozenTot)    + &
                              ConstDensityGraupel * (PrecipGraupelRefHeight/PrecipFrozenTot) + &
                              ConstDensityHail    * (PrecipHailRefHeight/PrecipFrozenTot)
       else
          FrozenPrecipFrac  = 0.0
       endif
    endif

    ! wet-bulb scheme (Wang et al., 2019 GRL), C.He, 12/18/2020, R. Abolafia-Rosnezweig, 02/01/2024
    if ( OptRainSnowPartition == 5 ) then

        if ( TemperatureAirRefHeight >= (ConstFreezePoint+8) ) then !avoid numerical errors when temperature is high
            FrozenPrecipFrac = 0.0
        else
            TemperatureDegC = min( 50.0, max(-50.0,(TemperatureAirRefHeight-ConstFreezePoint)) )    ! Kelvin to degree Celsius with limit -50 to +50
            if ( TemperatureAirRefHeight > ConstFreezePoint ) then
                LatHeatVap = ConstLatHeatEvap
            else
                LatHeatVap = ConstLatHeatSublim
            endif
            PsychConst            = ConstHeatCapacAir * PressureAirRefHeight / (0.622 * LatHeatVap)
            TemperatureWetBulb    = TemperatureDegC - 5.0    ! first guess wetbulb temperature
            do LoopInd = 1, LoopNum
                VapPresSat         = 610.8 * exp( (17.27*TemperatureWetBulb) / (237.3+TemperatureWetBulb) )
                TemperatureWetBulb = TemperatureWetBulb - (VapPresSat - PressureVaporRefHeight) / PsychConst   ! Wang et al., 2019 GRL Eq.2
            enddo
            FrozenPrecipFrac      = 1.0 / (1.0 + 6.99e-5 * exp(2.0*(TemperatureWetBulb+3.97)))                ! Wang et al., 2019 GRL Eq. 1
        endif
    endif

    ! rain-snow partitioning
    RainfallRefHeight = PrecipTotRefHeight * (1.0 - FrozenPrecipFrac)
    SnowfallRefHeight = PrecipTotRefHeight * FrozenPrecipFrac

    ! wind speed at reference height for turbulence calculation
    WindSpdRefHeight = max(sqrt(WindEastwardRefHeight**2.0 + WindNorthwardRefHeight**2.0), 1.0)

    end associate

  end subroutine ProcessAtmosForcing

end module NoahmpGpuAtmosForcingMod
