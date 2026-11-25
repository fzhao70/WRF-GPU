module NoahmpGpuSoilWaterDiffusionRichardsMod

!!! Solve Richards equation for soil water movement/diffusion
!!! Compute the right hand side of the time tendency term of the soil
!!! water diffusion equation.  also to compute (prepare) the matrix
!!! coefficients for the tri-diagonal matrix of the implicit time scheme.

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuSoilHydraulicPropertyMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine SoilWaterDiffusionRichards(noahmp, MatLeft1, MatLeft2, MatLeft3, MatRight)

    !$acc routine seq

! ------------------------ Code history --------------------------------------------------
! Original Noah-MP subroutine: SRT
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! ----------------------------------------------------------------------------------------

    implicit none

! in & out variables
    type(noahmp_type)     , intent(inout) :: noahmp
    real(kind=kind_noahmp), dimension(1:4), intent(inout) :: MatRight ! right-hand side term of the matrix
    real(kind=kind_noahmp), dimension(1:4), intent(inout) :: MatLeft1 ! left-hand side term of the matrix
    real(kind=kind_noahmp), dimension(1:4), intent(inout) :: MatLeft2 ! left-hand side term of the matrix
    real(kind=kind_noahmp), dimension(1:4), intent(inout) :: MatLeft3 ! left-hand side term of the matrix

! local variable
    integer                                           :: LoopInd                     ! loop index
    real(kind=kind_noahmp)                            :: DepthSnowSoilTmp            ! temporary snow/soil layer depth [m]
    real(kind=kind_noahmp)                            :: SoilMoistTmpToWT            ! temporary soil moisture between bottom of the soil and water table
    real(kind=kind_noahmp)                            :: SoilMoistBotTmp             ! temporary soil moisture below bottom to calculate flux
    real(kind=kind_noahmp), dimension(1:4) :: DepthSnowSoilInv ! inverse of snow/soil layer depth [1/m]
    real(kind=kind_noahmp), dimension(1:4) :: SoilThickTmp ! temporary soil thickness
    real(kind=kind_noahmp), dimension(1:4) :: SoilWaterGrad ! temporary soil moisture vertical gradient
    real(kind=kind_noahmp), dimension(1:4) :: WaterExcess ! temporary excess water flux
    real(kind=kind_noahmp), dimension(1:4) :: SoilMoistureTmp ! temporary soil moisture
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                             &
              NumSoilLayer              => config_soa%domain%NumSoilLayer(soa_icol_)              ,& ! in,  number of soil layers
              DepthSoilLayer            => config_soa%domain%DepthSoilLayer            ,& ! in,  depth [m] of layer-bottom from soil surface
              OptSoilPermeabilityFrozen => config_soa%nmlist%OptSoilPermeabilityFrozen(soa_icol_) ,& ! in,  options for frozen soil permeability
              OptRunoffSubsurface       => config_soa%nmlist%OptRunoffSubsurface(soa_icol_)       ,& ! in,  options for drainage and subsurface runoff
              SoilDrainSlope            => water_soa%param%SoilDrainSlope(soa_icol_)              ,& ! in,  slope index for soil drainage
              InfilRateSfc              => water_soa%flux%InfilRateSfc(soa_icol_)                 ,& ! in,  infiltration rate at surface [m/s]
              EvapSoilSfcLiqMean        => water_soa%flux%EvapSoilSfcLiqMean(soa_icol_)           ,& ! in,  mean evaporation from soil surface [m/s]
              TranspWatLossSoilMean     => water_soa%flux%TranspWatLossSoilMean        ,& ! in,  mean transpiration water loss from soil layers [m/s]
              SoilLiqWater              => water_soa%state%SoilLiqWater                ,& ! in,  soil water content [m3/m3]
              SoilMoisture              => water_soa%state%SoilMoisture                ,& ! in,  total soil moisture [m3/m3]
              WaterTableDepth           => water_soa%state%WaterTableDepth(soa_icol_)             ,& ! in,  water table depth [m]
              SoilImpervFrac            => water_soa%state%SoilImpervFrac              ,& ! in,  fraction of imperviousness due to frozen soil
              SoilImpervFracMax         => water_soa%state%SoilImpervFracMax(soa_icol_)           ,& ! in,  maximum soil imperviousness fraction
              SoilIceMax                => water_soa%state%SoilIceMax(soa_icol_)                  ,& ! in,  maximum soil ice content [m3/m3]
              SoilMoistureToWT          => water_soa%state%SoilMoistureToWT(soa_icol_)            ,& ! in,  soil moisture between bottom of the soil and the water table
              SoilWatConductivity       => water_soa%state%SoilWatConductivity         ,& ! out, soil hydraulic conductivity [m/s]
              SoilWatDiffusivity        => water_soa%state%SoilWatDiffusivity          ,& ! out, soil water diffusivity [m2/s]
              DrainSoilBot              => water_soa%flux%DrainSoilBot(soa_icol_)                  & ! out, soil bottom drainage [m/s]
             )
! ----------------------------------------------------------------------

    ! initialization
    MatRight(:)         = 0.0
    MatLeft1(:)         = 0.0
    MatLeft2(:)         = 0.0
    MatLeft3(:)         = 0.0
    DepthSnowSoilInv(:) = 0.0
    SoilThickTmp(:)     = 0.0
    SoilWaterGrad(:)    = 0.0
    WaterExcess(:)      = 0.0
    SoilMoistureTmp(:)  = 0.0

    ! compute soil hydraulic conductivity and diffusivity
    if ( OptSoilPermeabilityFrozen == 1 ) then
       do LoopInd = 1, NumSoilLayer
          call SoilDiffusivityConductivityOpt1(noahmp,SoilWatDiffusivity(soa_icol_, LoopInd),SoilWatConductivity(soa_icol_, LoopInd),&
                                               SoilMoisture(soa_icol_, LoopInd),SoilImpervFrac(soa_icol_, LoopInd),LoopInd) 
          SoilMoistureTmp(LoopInd) = SoilMoisture(soa_icol_, LoopInd)
       enddo
       if ( OptRunoffSubsurface == 5 ) SoilMoistTmpToWT = SoilMoistureToWT
    endif

    if ( OptSoilPermeabilityFrozen == 2 ) then
       do LoopInd = 1, NumSoilLayer
          call SoilDiffusivityConductivityOpt2(noahmp,SoilWatDiffusivity(soa_icol_, LoopInd),SoilWatConductivity(soa_icol_, LoopInd),&
                                               SoilLiqWater(soa_icol_, LoopInd),SoilIceMax,LoopInd)
          SoilMoistureTmp(LoopInd) = SoilLiqWater(soa_icol_, LoopInd)
       enddo
       if ( OptRunoffSubsurface == 5 ) &
          SoilMoistTmpToWT = SoilMoistureToWT * SoilLiqWater(soa_icol_, NumSoilLayer) / SoilMoisture(soa_icol_, NumSoilLayer)  !same liquid fraction as in the bottom layer
    endif

    ! compute gradient and flux of soil water diffusion terms
    do LoopInd = 1, NumSoilLayer
       if ( LoopInd == 1 ) then
          SoilThickTmp(LoopInd)     = - DepthSoilLayer(soa_icol_, LoopInd)
          DepthSnowSoilTmp          = - DepthSoilLayer(soa_icol_, LoopInd+1)
          DepthSnowSoilInv(LoopInd) = 2.0 / DepthSnowSoilTmp
          SoilWaterGrad(LoopInd)    = 2.0 * (SoilMoistureTmp(LoopInd)-SoilMoistureTmp(LoopInd+1)) / DepthSnowSoilTmp
          WaterExcess(LoopInd)      = SoilWatDiffusivity(soa_icol_, LoopInd)*SoilWaterGrad(LoopInd) + SoilWatConductivity(soa_icol_, LoopInd) - &
                                      InfilRateSfc + TranspWatLossSoilMean(soa_icol_, LoopInd) + EvapSoilSfcLiqMean
       else if ( LoopInd < NumSoilLayer ) then
          SoilThickTmp(LoopInd)     = (DepthSoilLayer(soa_icol_, LoopInd-1) - DepthSoilLayer(soa_icol_, LoopInd))
          DepthSnowSoilTmp          = (DepthSoilLayer(soa_icol_, LoopInd-1) - DepthSoilLayer(soa_icol_, LoopInd+1))
          DepthSnowSoilInv(LoopInd) = 2.0 / DepthSnowSoilTmp
          SoilWaterGrad(LoopInd)    = 2.0 * (SoilMoistureTmp(LoopInd) - SoilMoistureTmp(LoopInd+1)) / DepthSnowSoilTmp
          WaterExcess(LoopInd)      = SoilWatDiffusivity(soa_icol_, LoopInd)*SoilWaterGrad(LoopInd) + SoilWatConductivity(soa_icol_, LoopInd) - &
                                      SoilWatDiffusivity(soa_icol_, LoopInd-1)*SoilWaterGrad(LoopInd-1) - SoilWatConductivity(soa_icol_, LoopInd-1) + &
                                      TranspWatLossSoilMean(soa_icol_, LoopInd)
       else
          SoilThickTmp(LoopInd) = (DepthSoilLayer(soa_icol_, LoopInd-1) - DepthSoilLayer(soa_icol_, LoopInd))
          if ( (OptRunoffSubsurface == 1) .or. (OptRunoffSubsurface == 2) ) then
             DrainSoilBot = 0.0
          endif
          if ( (OptRunoffSubsurface == 3) .or. (OptRunoffSubsurface == 6) .or. &
               (OptRunoffSubsurface == 7) .or. (OptRunoffSubsurface == 8) ) then
             DrainSoilBot = SoilDrainSlope * SoilWatConductivity(soa_icol_, LoopInd)
          endif
          if ( OptRunoffSubsurface == 4 ) then
             DrainSoilBot = (1.0 - SoilImpervFracMax) * SoilWatConductivity(soa_icol_, LoopInd)
          endif
          if ( OptRunoffSubsurface == 5 ) then   ! gmm new m-m&f water table dynamics formulation
             DepthSnowSoilTmp  = 2.0 * SoilThickTmp(LoopInd)
             if ( WaterTableDepth < (DepthSoilLayer(soa_icol_, NumSoilLayer)-SoilThickTmp(NumSoilLayer)) ) then
                ! gmm interpolate from below, midway to the water table, 
                ! to the middle of the auxiliary layer below the soil bottom
                SoilMoistBotTmp = SoilMoistureTmp(LoopInd) - (SoilMoistureTmp(LoopInd)-SoilMoistTmpToWT) * &
                                  SoilThickTmp(LoopInd)*2.0 / (SoilThickTmp(LoopInd)+DepthSoilLayer(soa_icol_, LoopInd)-WaterTableDepth)
             else
                SoilMoistBotTmp = SoilMoistTmpToWT
             endif
             SoilWaterGrad(LoopInd) = 2.0 * (SoilMoistureTmp(LoopInd) - SoilMoistBotTmp) / DepthSnowSoilTmp
             DrainSoilBot           = SoilWatDiffusivity(soa_icol_, LoopInd) * SoilWaterGrad(LoopInd) + SoilWatConductivity(soa_icol_, LoopInd)
          endif
          WaterExcess(LoopInd) = -(SoilWatDiffusivity(soa_icol_, LoopInd-1)*SoilWaterGrad(LoopInd-1)) - SoilWatConductivity(soa_icol_, LoopInd-1) + &
                                 TranspWatLossSoilMean(soa_icol_, LoopInd) + DrainSoilBot
       endif
    enddo

    ! prepare the matrix coefficients for the tri-diagonal matrix
    do LoopInd = 1, NumSoilLayer
       if ( LoopInd == 1 ) then
          MatLeft1(LoopInd) =   0.0
          MatLeft2(LoopInd) =   SoilWatDiffusivity(soa_icol_, LoopInd  ) * DepthSnowSoilInv(LoopInd  ) / SoilThickTmp(LoopInd)
          MatLeft3(LoopInd) = - MatLeft2(LoopInd)
       else if ( LoopInd < NumSoilLayer ) then
          MatLeft1(LoopInd) = - SoilWatDiffusivity(soa_icol_, LoopInd-1) * DepthSnowSoilInv(LoopInd-1) / SoilThickTmp(LoopInd)
          MatLeft3(LoopInd) = - SoilWatDiffusivity(soa_icol_, LoopInd  ) * DepthSnowSoilInv(LoopInd  ) / SoilThickTmp(LoopInd)
          MatLeft2(LoopInd) = - (MatLeft1(LoopInd) + MatLeft3(LoopInd))
       else
          MatLeft1(LoopInd) = - SoilWatDiffusivity(soa_icol_, LoopInd-1) * DepthSnowSoilInv(LoopInd-1) / SoilThickTmp(LoopInd)
          MatLeft3(LoopInd) =   0.0
          MatLeft2(LoopInd) = - (MatLeft1(LoopInd) + MatLeft3(LoopInd))
       endif
       MatRight(LoopInd) = WaterExcess(LoopInd) / (-SoilThickTmp(LoopInd))
    enddo

    ! deallocate local arrays to avoid memory leaks

    end associate

  end subroutine SoilWaterDiffusionRichards

end module NoahmpGpuSoilWaterDiffusionRichardsMod
