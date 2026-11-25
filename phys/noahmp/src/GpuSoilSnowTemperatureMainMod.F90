module NoahmpGpuSoilSnowTemperatureMainMod

!!! Main module to compute snow (if exists) and soil layer temperature. 
!!! Note that snow temperatures during melting season may exceed melting 
!!! point but later in SoilSnowPhaseChange subroutine the snow
!!! temperatures are reset to melting point for melting snow.

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuSoilSnowTemperatureSolverMod, only : SoilSnowTemperatureSolver
  use NoahmpGpuSoilSnowThermalDiffusionMod,  only : SoilSnowThermalDiffusion 
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine SoilSnowTemperatureMain(noahmp)

    !$acc routine seq

! ------------------------ Code history --------------------------------------------------
! Original Noah-MP subroutine: TSNOSOI
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! ----------------------------------------------------------------------------------------

    implicit none

! in & out variables
    type(noahmp_type)     , intent(inout) :: noahmp

! local variable
    integer                                           :: IndLoop      ! snow and soil layer loop
    real(kind=kind_noahmp), dimension(-2:4) :: MatRight ! right-hand side term of the matrix
    real(kind=kind_noahmp), dimension(-2:4) :: MatLeft1 ! left-hand side term
    real(kind=kind_noahmp), dimension(-2:4) :: MatLeft2 ! left-hand side term
    real(kind=kind_noahmp), dimension(-2:4) :: MatLeft3 ! left-hand side term
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                    &
              NumSoilLayer          => config_soa%domain%NumSoilLayer(soa_icol_)         ,& ! in,  number of soil layers
              NumSnowLayerMax       => config_soa%domain%NumSnowLayerMax(soa_icol_)      ,& ! in,  maximum number of snow layers
              NumSnowLayerNeg       => config_soa%domain%NumSnowLayerNeg(soa_icol_)      ,& ! in,  actual number of snow layers (negative)
              SoilTimeStep          => config_soa%domain%SoilTimeStep(soa_icol_)         ,& ! in,  noahmp soil process timestep [s]
              DepthSoilTempBottom   => config_soa%domain%DepthSoilTempBottom(soa_icol_)  ,& ! in,  depth [m] from soil surface for soil temp. lower boundary
              OptSnowAlbedo         => config_soa%nmlist%OptSnowAlbedo(soa_icol_)        ,& ! in,  options for ground snow surface albedo
              SnowDepth             => water_soa%state%SnowDepth(soa_icol_)              ,& ! in,  snow depth [m]
              RadSwAbsSnowSoilLayer => energy_soa%flux%RadSwAbsSnowSoilLayer  ,& ! in,  total absorbed solar radiation by snow for each layer [W/m2]
              RadSwAbsGrd           => energy_soa%flux%RadSwAbsGrd(soa_icol_)            ,& ! in,  solar radiation absorbed by ground [W/m2]
              DepthSoilTempBotToSno => energy_soa%state%DepthSoilTempBotToSno(soa_icol_) ,& ! out, depth [m] of soil temp. lower boundary from snow surface
              HeatFromSoilBot       => energy_soa%flux%HeatFromSoilBot(soa_icol_)        ,& ! out, energy influx from soil bottom during soil timestep [J/m2]
              RadSwPenetrateGrd     => energy_soa%flux%RadSwPenetrateGrd       & ! out, light penetrating through soil/snow water [W/m2]
             )
! ----------------------------------------------------------------------

    ! initialization
    MatRight(:) = 0.0
    MatLeft1(:) = 0.0
    MatLeft2(:) = 0.0
    MatLeft3(:) = 0.0

    ! compute solar penetration through snowpack and soil
    RadSwPenetrateGrd(soa_icol_, -NumSnowLayerMax+1:NumSoilLayer) = 0.0
   
    if (OptSnowAlbedo == 3 .and. NumSnowLayerNeg < 0) then
       if (sum(RadSwAbsSnowSoilLayer(soa_icol_, :)) > 0.0) then
          do IndLoop = NumSnowLayerNeg+1, 1, 1
             if (IndLoop == NumSnowLayerNeg+1) then
                RadSwPenetrateGrd(soa_icol_, IndLoop) = RadSwAbsSnowSoilLayer(soa_icol_, IndLoop) - RadSwAbsGrd 
             else
                RadSwPenetrateGrd(soa_icol_, IndLoop) = RadSwAbsSnowSoilLayer(soa_icol_, IndLoop)
             endif
          enddo
       endif
    endif

    ! adjust DepthSoilTempBottom from soil surface to DepthSoilTempBotToSno from snow surface
    DepthSoilTempBotToSno = DepthSoilTempBottom - SnowDepth

    ! compute soil temperatures
    call SoilSnowThermalDiffusion(noahmp, MatLeft1, MatLeft2, MatLeft3, MatRight)
    call SoilSnowTemperatureSolver(noahmp, SoilTimeStep, MatLeft1, MatLeft2, MatLeft3, MatRight)

    ! accumulate soil bottom flux for soil timestep
    HeatFromSoilBot = HeatFromSoilBot * SoilTimeStep

    ! deallocate local arrays to avoid memory leaks

    end associate

  end subroutine SoilSnowTemperatureMain

end module NoahmpGpuSoilSnowTemperatureMainMod
