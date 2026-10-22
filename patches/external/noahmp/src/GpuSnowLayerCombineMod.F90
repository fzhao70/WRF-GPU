module NoahmpGpuSnowLayerCombineMod

!!! Snowpack layer combination process
!!! Update snow ice, snow water, snow thickness, snow temperature

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuSnowLayerWaterComboMod, only: SnowLayerWaterCombo
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine SnowLayerCombine(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: COMBINE
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                          :: I,J,K,L           ! node indices
    integer                          :: NumSnowLayerOld   ! number of snow layer
    integer                          :: IndLayer          ! node index
    integer                          :: IndNeighbor       ! adjacent node selected for combination
    real(kind=kind_noahmp)           :: SnowIceTmp        ! total ice mass in snow
    real(kind=kind_noahmp)           :: SnowLiqTmp        ! total liquid water in snow
    real(kind=kind_noahmp)           :: SnowThickMin(3)   ! minimum thickness of each snow layer
    data SnowThickMin /0.025, 0.025, 0.1/                 ! MB: change limit
    integer :: soa_icol_
    !data SnowThickMin /0.045, 0.05, 0.2/

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              OptSnowAlbedo          => config_soa%nmlist%OptSnowAlbedo(soa_icol_)          ,& ! in,    options for ground snow surface albedo
              NumSnowLayerNeg        => config_soa%domain%NumSnowLayerNeg(soa_icol_)        ,& ! inout, actual number of snow layers (negative)
              ThicknessSnowSoilLayer => config_soa%domain%ThicknessSnowSoilLayer ,& ! inout, thickness of snow/soil layers [m]
              TemperatureSoilSnow    => energy_soa%state%TemperatureSoilSnow     ,& ! inout, snow and soil layer temperature [K]
              SnowDepth              => water_soa%state%SnowDepth(soa_icol_)                ,& ! inout, snow depth [m]
              SnowWaterEquiv         => water_soa%state%SnowWaterEquiv(soa_icol_)           ,& ! inout, snow water equivalent [mm]
              SnowIce                => water_soa%state%SnowIce                  ,& ! inout, snow layer ice [mm]
              SnowLiqWater           => water_soa%state%SnowLiqWater             ,& ! inout, snow layer liquid water [mm]
              SoilLiqWater           => water_soa%state%SoilLiqWater             ,& ! inout, soil liquid moisture [m3/m3]
              SoilIce                => water_soa%state%SoilIce                  ,& ! inout, soil ice moisture [m3/m3]
              MassBChydropho         => water_soa%state%MassBChydropho           ,& ! inout, mass of hydrophobic Black Carbon in snow [kg m-2]
              MassBChydrophi         => water_soa%state%MassBChydrophi           ,& ! inout, mass of hydrophillic Black Carbon in snow [kg m-2]
              MassOChydropho         => water_soa%state%MassOChydropho           ,& ! inout, mass of hydrophobic Organic Carbon in snow [kg m-2]
              MassOChydrophi         => water_soa%state%MassOChydrophi           ,& ! inout, mass of hydrophillic Organic Carbon in snow [kg m-2]
              MassDust1              => water_soa%state%MassDust1                ,& ! inout, mass of dust species 1 in snow [kg m-2]
              MassDust2              => water_soa%state%MassDust2                ,& ! inout, mass of dust species 2 in snow [kg m-2]
              MassDust3              => water_soa%state%MassDust3                ,& ! inout, mass of dust species 3 in snow [kg m-2]
              MassDust4              => water_soa%state%MassDust4                ,& ! inout, mass of dust species 4 in snow [kg m-2]
              MassDust5              => water_soa%state%MassDust5                ,& ! inout, mass of dust species 5 in snow [kg m-2]
              SnowRadius             => water_soa%state%SnowRadius               ,& ! inout, effective grain radius [microns, m-6]
              PondSfcThinSnwComb     => water_soa%state%PondSfcThinSnwComb(soa_icol_)       ,& ! out,   surface ponding [mm] from liquid in thin snow layer combination
              PondSfcThinSnwTrans    => water_soa%state%PondSfcThinSnwTrans(soa_icol_)       & ! out,   surface ponding [mm] from thin snow when changing from multilayer to no layer
             )
! ----------------------------------------------------------------------

    ! check and combine small ice content layer
    NumSnowLayerOld = NumSnowLayerNeg

    do J = NumSnowLayerOld+1,0
       if ( SnowIce(soa_icol_, J) <= 0.1 ) then
          if ( J /= 0 ) then
             SnowLiqWater(soa_icol_, J+1)           = SnowLiqWater(soa_icol_, J+1) + SnowLiqWater(soa_icol_, J)
             SnowIce(soa_icol_, J+1)                = SnowIce(soa_icol_, J+1) + SnowIce(soa_icol_, J)
             ThicknessSnowSoilLayer(soa_icol_, J+1) = ThicknessSnowSoilLayer(soa_icol_, J+1) + ThicknessSnowSoilLayer(soa_icol_, J)

             if ( OptSnowAlbedo == 3 ) then
                MassBChydropho(soa_icol_, J+1)      = MassBChydropho(soa_icol_, J+1) +  MassBChydropho(soa_icol_, J)
                MassBChydrophi(soa_icol_, J+1)      = MassBChydrophi(soa_icol_, J+1) +  MassBChydrophi(soa_icol_, J)
                MassOChydropho(soa_icol_, J+1)      = MassOChydropho(soa_icol_, J+1) +  MassOChydropho(soa_icol_, J)
                MassOChydrophi(soa_icol_, J+1)      = MassOChydrophi(soa_icol_, J+1) +  MassOChydrophi(soa_icol_, J)
                MassDust1(soa_icol_, J+1)           = MassDust1(soa_icol_, J+1) +  MassDust1(soa_icol_, J)
                MassDust2(soa_icol_, J+1)           = MassDust2(soa_icol_, J+1) +  MassDust2(soa_icol_, J)
                MassDust3(soa_icol_, J+1)           = MassDust3(soa_icol_, J+1) +  MassDust3(soa_icol_, J)
                MassDust4(soa_icol_, J+1)           = MassDust4(soa_icol_, J+1) +  MassDust4(soa_icol_, J)
                MassDust5(soa_icol_, J+1)           = MassDust5(soa_icol_, J+1) +  MassDust5(soa_icol_, J)
             endif

          else
             if ( NumSnowLayerNeg < -1 ) then    ! MB/KM: change to NumSnowLayerNeg
                SnowLiqWater(soa_icol_, J-1)           = SnowLiqWater(soa_icol_, J-1) + SnowLiqWater(soa_icol_, J)
                SnowIce(soa_icol_, J-1)                = SnowIce(soa_icol_, J-1) + SnowIce(soa_icol_, J)
                ThicknessSnowSoilLayer(soa_icol_, J-1) = ThicknessSnowSoilLayer(soa_icol_, J-1) + ThicknessSnowSoilLayer(soa_icol_, J)

                if ( OptSnowAlbedo == 3 ) then
                   MassBChydropho(soa_icol_, J-1)      = MassBChydropho(soa_icol_, J-1) +  MassBChydropho(soa_icol_, J)
                   MassBChydrophi(soa_icol_, J-1)      = MassBChydrophi(soa_icol_, J-1) +  MassBChydrophi(soa_icol_, J)
                   MassOChydropho(soa_icol_, J-1)      = MassOChydropho(soa_icol_, J-1) +  MassOChydropho(soa_icol_, J)
                   MassOChydrophi(soa_icol_, J-1)      = MassOChydrophi(soa_icol_, J-1) +  MassOChydrophi(soa_icol_, J)
                   MassDust1(soa_icol_, J-1)           = MassDust1(soa_icol_, J-1) +  MassDust1(soa_icol_, J)
                   MassDust2(soa_icol_, J-1)           = MassDust2(soa_icol_, J-1) +  MassDust2(soa_icol_, J)
                   MassDust3(soa_icol_, J-1)           = MassDust3(soa_icol_, J-1) +  MassDust3(soa_icol_, J)
                   MassDust4(soa_icol_, J-1)           = MassDust4(soa_icol_, J-1) +  MassDust4(soa_icol_, J)
                   MassDust5(soa_icol_, J-1)           = MassDust5(soa_icol_, J-1) +  MassDust5(soa_icol_, J)
                endif

             else
                if ( SnowIce(soa_icol_, J) >= 0.0 ) then
                   PondSfcThinSnwComb = SnowLiqWater(soa_icol_, J)                ! NumSnowLayerNeg WILL GET SET TO ZERO BELOW; PondSfcThinSnwComb WILL GET 
                   SnowWaterEquiv     = SnowIce(soa_icol_, J)                     ! ADDED TO PONDING FROM PHASECHANGE PONDING SHOULD BE
                   SnowDepth          = ThicknessSnowSoilLayer(soa_icol_, J)      ! ZERO HERE BECAUSE IT WAS CALCULATED FOR THIN SNOW
                else  ! SnowIce(soa_icol_, :) OVER-SUBLIMATED EARLIER
                   PondSfcThinSnwComb = SnowLiqWater(soa_icol_, J) + SnowIce(soa_icol_, J)
                   if ( PondSfcThinSnwComb < 0.0 ) then                ! IF SnowIce(soa_icol_, :) AND SnowLiqWater(soa_icol_, :) SUBLIMATES REMOVE FROM SOIL
                      SoilIce(soa_icol_, 1) = SoilIce(soa_icol_, 1) + PondSfcThinSnwComb/(ThicknessSnowSoilLayer(soa_icol_, 1)*1000.0) ! negative SoilIce(soa_icol_, :) from oversublimation is adjusted below
                      PondSfcThinSnwComb = 0.0
                   endif
                   SnowWaterEquiv = 0.0
                   SnowDepth      = 0.0
                endif ! if(SnowIce(soa_icol_, J) >= 0.0)
                SnowLiqWater(soa_icol_, J)   = 0.0
                SnowIce(soa_icol_, J)        = 0.0
                ThicknessSnowSoilLayer(soa_icol_, J) = 0.0

                ! SNICAR, aerosol flux may infiltrate into top soil like PondSfcThinSnwComb, it
                ! would be more thorough to do so later  
                if ( OptSnowAlbedo == 3 ) then
                   MassBChydropho(soa_icol_, J) = 0.0 
                   MassBChydrophi(soa_icol_, J) = 0.0       
                   MassOChydropho(soa_icol_, J) = 0.0    
                   MassOChydrophi(soa_icol_, J) = 0.0    
                   MassDust1(soa_icol_, J)      = 0.0        
                   MassDust2(soa_icol_, J)      = 0.0        
                   MassDust3(soa_icol_, J)      = 0.0     
                   MassDust4(soa_icol_, J)      = 0.0  
                   MassDust5(soa_icol_, J)      = 0.0
                endif

             endif ! if(NumSnowLayerNeg < -1)
          endif ! if(J /= 0)

          ! shift all elements above this down by one.
          if ( (J > NumSnowLayerNeg+1) .and. (NumSnowLayerNeg < -1) ) then
             do I = J, NumSnowLayerNeg+2, -1
                TemperatureSoilSnow(soa_icol_, I)    = TemperatureSoilSnow(soa_icol_, I-1)
                SnowLiqWater(soa_icol_, I)           = SnowLiqWater(soa_icol_, I-1)
                SnowIce(soa_icol_, I)                = SnowIce(soa_icol_, I-1)
                ThicknessSnowSoilLayer(soa_icol_, I) = ThicknessSnowSoilLayer(soa_icol_, I-1)

                if ( OptSnowAlbedo == 3 ) then
                   MassBChydropho(soa_icol_, I)      = MassBChydropho(soa_icol_, I-1)
                   MassBChydrophi(soa_icol_, I)      = MassBChydrophi(soa_icol_, I-1)
                   MassOChydropho(soa_icol_, I)      = MassOChydropho(soa_icol_, I-1)
                   MassOChydrophi(soa_icol_, I)      = MassOChydrophi(soa_icol_, I-1)
                   MassDust1(soa_icol_, I)           = MassDust1(soa_icol_, I-1)
                   MassDust2(soa_icol_, I)           = MassDust2(soa_icol_, I-1)
                   MassDust3(soa_icol_, I)           = MassDust3(soa_icol_, I-1)
                   MassDust4(soa_icol_, I)           = MassDust4(soa_icol_, I-1)
                   MassDust5(soa_icol_, I)           = MassDust5(soa_icol_, I-1)
                   SnowRadius(soa_icol_, I)          = SnowRadius(soa_icol_, I-1)
                endif

             enddo
          endif
          NumSnowLayerNeg = NumSnowLayerNeg + 1

       endif ! if(SnowIce(soa_icol_, J) <= 0.1)
    enddo ! do J

    ! to conserve water in case of too large surface sublimation
    if ( SoilIce(soa_icol_, 1) < 0.0) then
       SoilLiqWater(soa_icol_, 1) = SoilLiqWater(soa_icol_, 1) + SoilIce(soa_icol_, 1)
       SoilIce(soa_icol_, 1)      = 0.0
    endif

    if ( NumSnowLayerNeg ==0 ) return   ! MB: get out if no longer multi-layer

    SnowWaterEquiv = 0.0
    SnowDepth      = 0.0
    SnowIceTmp     = 0.0
    SnowLiqTmp     = 0.0

    do J = NumSnowLayerNeg+1, 0
       SnowWaterEquiv = SnowWaterEquiv + SnowIce(soa_icol_, J) + SnowLiqWater(soa_icol_, J)
       SnowDepth      = SnowDepth + ThicknessSnowSoilLayer(soa_icol_, J)
       SnowIceTmp     = SnowIceTmp + SnowIce(soa_icol_, J)
       SnowLiqTmp     = SnowLiqTmp + SnowLiqWater(soa_icol_, J)
    enddo

    ! check the snow depth - all snow gone, the liquid water assumes ponding on soil surface.
    ! if ( (SnowDepth < 0.05) .and. (NumSnowLayerNeg < 0) ) then
    if ( (SnowDepth < 0.025) .and. (NumSnowLayerNeg < 0) ) then ! MB: change limit
       NumSnowLayerNeg     = 0
       SnowWaterEquiv      = SnowIceTmp
       PondSfcThinSnwTrans = SnowLiqTmp                ! LIMIT OF NumSnowLayerNeg < 0 MEANS INPUT PONDING
       if ( SnowWaterEquiv <= 0.0 ) SnowDepth = 0.0    ! SHOULD BE ZERO; SEE ABOVE
    endif

    ! check the snow depth - snow layers combined
    if ( NumSnowLayerNeg < -1 ) then
       NumSnowLayerOld = NumSnowLayerNeg
       IndLayer        = 1
       do I = NumSnowLayerOld+1, 0
          if ( ThicknessSnowSoilLayer(soa_icol_, I) < SnowThickMin(IndLayer) ) then
             if ( I == NumSnowLayerNeg+1 ) then
                IndNeighbor = I + 1
             else if ( I == 0 ) then
                IndNeighbor = I - 1
             else
                IndNeighbor = I + 1
                if ( (ThicknessSnowSoilLayer(soa_icol_, I-1)+ThicknessSnowSoilLayer(soa_icol_, I)) < &
                     (ThicknessSnowSoilLayer(soa_icol_, I+1)+ThicknessSnowSoilLayer(soa_icol_, I)) ) IndNeighbor = I-1
             endif
             ! Node l and j are combined and stored as node j.
             if ( IndNeighbor > I ) then
                J = IndNeighbor
                L = I
             else
                J = I
                L = IndNeighbor
             endif

             if ( OptSnowAlbedo == 3 ) then
                MassBChydropho(soa_icol_, J) = MassBChydropho(soa_icol_, J) +  MassBChydropho(soa_icol_, L)
                MassBChydrophi(soa_icol_, J) = MassBChydrophi(soa_icol_, J) +  MassBChydrophi(soa_icol_, L)
                MassOChydropho(soa_icol_, J) = MassOChydropho(soa_icol_, J) +  MassOChydropho(soa_icol_, L)
                MassOChydrophi(soa_icol_, J) = MassOChydrophi(soa_icol_, J) +  MassOChydrophi(soa_icol_, L)
                MassDust1(soa_icol_, J)      = MassDust1(soa_icol_, J) +  MassDust1(soa_icol_, L)
                MassDust2(soa_icol_, J)      = MassDust2(soa_icol_, J) +  MassDust2(soa_icol_, L)
                MassDust3(soa_icol_, J)      = MassDust3(soa_icol_, J) +  MassDust3(soa_icol_, L)
                MassDust4(soa_icol_, J)      = MassDust4(soa_icol_, J) +  MassDust4(soa_icol_, L)
                MassDust5(soa_icol_, J)      = MassDust5(soa_icol_, J) +  MassDust5(soa_icol_, L)
                SnowRadius(soa_icol_, J)     = (SnowRadius(soa_icol_, J)*(SnowLiqWater(soa_icol_, J)+SnowIce(soa_icol_, J)) + SnowRadius(soa_icol_, L)*(SnowLiqWater(soa_icol_, L)+SnowIce(soa_icol_, L))) / &
                                    (SnowLiqWater(soa_icol_, J) + SnowIce(soa_icol_, J) + SnowLiqWater(soa_icol_, L) + SnowIce(soa_icol_, L))
             endif

             ! update combined snow water & temperature
             call SnowLayerWaterCombo(ThicknessSnowSoilLayer(soa_icol_, J), SnowLiqWater(soa_icol_, J), SnowIce(soa_icol_, J), TemperatureSoilSnow(soa_icol_, J), &
                                      ThicknessSnowSoilLayer(soa_icol_, L), SnowLiqWater(soa_icol_, L), SnowIce(soa_icol_, L), TemperatureSoilSnow(soa_icol_, L) )


             ! Now shift all elements above this down one.
             if ( (J-1) > (NumSnowLayerNeg+1) ) then
                do K = J-1, NumSnowLayerNeg+2, -1
                   TemperatureSoilSnow(soa_icol_, K)    = TemperatureSoilSnow(soa_icol_, K-1)
                   SnowIce(soa_icol_, K)                = SnowIce(soa_icol_, K-1)
                   SnowLiqWater(soa_icol_, K)           = SnowLiqWater(soa_icol_, K-1)
                   ThicknessSnowSoilLayer(soa_icol_, K) = ThicknessSnowSoilLayer(soa_icol_, K-1)

                   if ( OptSnowAlbedo == 3 ) then
                      MassBChydropho(soa_icol_, K)      = MassBChydropho(soa_icol_, K-1) 
                      MassBChydrophi(soa_icol_, K)      = MassBChydrophi(soa_icol_, K-1) 
                      MassOChydropho(soa_icol_, K)      = MassOChydropho(soa_icol_, K-1) 
                      MassOChydrophi(soa_icol_, K)      = MassOChydrophi(soa_icol_, K-1) 
                      MassDust1(soa_icol_, K)           = MassDust1(soa_icol_, K-1) 
                      MassDust2(soa_icol_, K)           = MassDust2(soa_icol_, K-1) 
                      MassDust3(soa_icol_, K)           = MassDust3(soa_icol_, K-1) 
                      MassDust4(soa_icol_, K)           = MassDust4(soa_icol_, K-1) 
                      MassDust5(soa_icol_, K)           = MassDust5(soa_icol_, K-1)
                      SnowRadius(soa_icol_, K)          = SnowRadius(soa_icol_, K-1)
                   endif

                enddo
             endif
             ! Decrease the number of snow layers
             NumSnowLayerNeg = NumSnowLayerNeg + 1
             if ( NumSnowLayerNeg >= -1 ) Exit
          else 
             ! The layer thickness is greater than the prescribed minimum value
             IndLayer = IndLayer + 1
          endif
       enddo
    endif

    end associate

  end subroutine SnowLayerCombine

end module NoahmpGpuSnowLayerCombineMod
