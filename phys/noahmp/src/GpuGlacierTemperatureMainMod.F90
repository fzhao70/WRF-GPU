module NoahmpGpuGlacierTemperatureMainMod

!!! Main module to compute snow (if exists) and glacier ice temperature. 
!!! Note that snow temperatures during melting season may exceed melting 
!!! point but later in GlacierPhaseChange subroutine the snow
!!! temperatures are reset to melting point for melting snow.

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuGlacierTemperatureSolverMod, only : GlacierTemperatureSolver
  use NoahmpGpuGlacierThermalDiffusionMod,  only : GlacierThermalDiffusion 
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine GlacierTemperatureMain(noahmp)

    !$acc routine seq

! ------------------------ Code history --------------------------------------------------
! Original Noah-MP subroutine: TSNOSOI_GLACIER
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! ----------------------------------------------------------------------------------------

    implicit none

! in & out variables
    type(noahmp_type)     , intent(inout) :: noahmp

! Fixed glacier scratch bounds: capability requires NSNOW=3 and NSOIL=4.
! local variable
    integer                                           :: IndLoop   ! snow and soil layer loop
    real(kind=kind_noahmp), dimension(-2:4) :: MatRight  ! right-hand side term of the matrix
    real(kind=kind_noahmp), dimension(-2:4) :: MatLeft1  ! left-hand side term of the matrix
    real(kind=kind_noahmp), dimension(-2:4) :: MatLeft2  ! left-hand side term of the matrix
    real(kind=kind_noahmp), dimension(-2:4) :: MatLeft3  ! left-hand side term of the matrix
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                    &
              NumSoilLayer          => config_soa%domain%NumSoilLayer(soa_icol_)         ,& ! in,  number of glacier/soil layers
              NumSnowLayerMax       => config_soa%domain%NumSnowLayerMax(soa_icol_)      ,& ! in,  maximum number of snow layers
              NumSnowLayerNeg       => config_soa%domain%NumSnowLayerNeg(soa_icol_)      ,& ! in,  actual number of snow layers (negative)
              MainTimeStep          => config_soa%domain%MainTimeStep(soa_icol_)         ,& ! in,  main noahmp timestep [s]
              DepthSoilTempBottom   => config_soa%domain%DepthSoilTempBottom(soa_icol_)  ,& ! in,  depth [m] from glacier surface for lower soil temperature boundary
              OptSnowAlbedo         => config_soa%nmlist%OptSnowAlbedo(soa_icol_)        ,& ! in,  options for ground snow surface albedo
              SnowDepth             => water_soa%state%SnowDepth(soa_icol_)              ,& ! in,  snow depth [m]
              RadSwAbsSnowSoilLayer => energy_soa%flux%RadSwAbsSnowSoilLayer  ,& ! in,  total absorbed solar radiation by snow for each layer [W/m2]
              RadSwAbsGrd           => energy_soa%flux%RadSwAbsGrd(soa_icol_)            ,& ! in,  solar radiation absorbed by ground [W/m2]
              DepthSoilTempBotToSno => energy_soa%state%DepthSoilTempBotToSno(soa_icol_) ,& ! out, depth of lower boundary condition [m] from snow surface
              RadSwPenetrateGrd     => energy_soa%flux%RadSwPenetrateGrd       & ! out, light penetrating through snow/ice [W/m2]
             )
! ----------------------------------------------------------------------

    ! initialization
    MatRight(:) = 0.0
    MatLeft1(:) = 0.0
    MatLeft2(:) = 0.0
    MatLeft3(:) = 0.0

    ! compute solar penetration through snowpack and glacier ice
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

    ! adjust DepthSoilTempBottom from glacier ice surface to DepthSoilTempBotToSno from snow surface
    DepthSoilTempBotToSno = DepthSoilTempBottom - SnowDepth

    ! compute soil temperatures
    call GlacierThermalDiffusion(noahmp, MatLeft1, MatLeft2, MatLeft3, MatRight)
    call GlacierTemperatureSolver(noahmp, MainTimeStep, MatLeft1, MatLeft2, MatLeft3, MatRight)


    end associate

  end subroutine GlacierTemperatureMain

end module NoahmpGpuGlacierTemperatureMainMod
