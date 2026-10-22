module NoahmpGpuForcingVarInTransferMod

! S4c GENERATED TRANSFER CLONE: capability-false branches and dead parameter copies are absent.
! Source file: ForcingVarInTransferMod.F90; regenerate with generate_s4c_specialized.py.

!!! Transfer input 2-D NoahmpIO Forcing variables to 1-D column variable
!!! 1-D variables should be first defined in /src/ForcingVarType.F90
!!! 2-D variables should be first defined in NoahmpIOVarType.F90

! ------------------------ Code history -----------------------------------
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

  use Machine
  use NoahmpIOVarType, only : NoahmpIO_type
  use NoahmpGpuVarType
  use NoahmpGpuForcingSoaVarType, only : forcing_soa

  implicit none

contains

!=== initialize with input data or table values

  subroutine ForcingVarInTransfer(noahmp, NoahmpIO)

    !$acc routine seq

    implicit none

    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    type(noahmp_type),   intent(inout) :: noahmp
    
    ! local variables
    real(kind=kind_noahmp)              :: PrecipOtherRefHeight  ! other precipitation, e.g. fog [mm/s] at reference height
    real(kind=kind_noahmp)              :: PrecipTotalRefHeight  ! total precipitation [mm/s] at reference height

! ---------------------------------------------------------------
    associate(                                           &
              I      => noahmp%config%domain%GridIndexI ,&
              J      => noahmp%config%domain%GridIndexJ  &
             )
! ---------------------------------------------------------------

    forcing_soa%TemperatureAirRefHeight(noahmp%config%domain%ColumnIndex) = NoahmpIO%T_PHY(I,1,J)
    forcing_soa%WindEastwardRefHeight(noahmp%config%domain%ColumnIndex)   = NoahmpIO%U_PHY(I,1,J)
    forcing_soa%WindNorthwardRefHeight(noahmp%config%domain%ColumnIndex)  = NoahmpIO%V_PHY(I,1,J)
    forcing_soa%SpecHumidityRefHeight(noahmp%config%domain%ColumnIndex)   = NoahmpIO%QV_CURR(I,1,J)/(1.0+NoahmpIO%QV_CURR(I,1,J))  ! convert from mixing ratio to specific humidity
    forcing_soa%PressureAirRefHeight(noahmp%config%domain%ColumnIndex)    = (NoahmpIO%P8W(I,NoahmpIO%KTS,J) + NoahmpIO%P8W(I,NoahmpIO%KTS+1,J)) * 0.5 ! air pressure at middle point of lowest atmos model layer
    forcing_soa%PressureAirSurface(noahmp%config%domain%ColumnIndex)      = NoahmpIO%P8W      (I,1,J)
    forcing_soa%RadLwDownRefHeight(noahmp%config%domain%ColumnIndex)      = NoahmpIO%GLW      (I,J)
    forcing_soa%RadSwDownRefHeight(noahmp%config%domain%ColumnIndex)      = NoahmpIO%SWDOWN   (I,J)
    forcing_soa%TemperatureSoilBottom(noahmp%config%domain%ColumnIndex)   = NoahmpIO%TMN      (I,J)

    ! treat different precipitation types
    PrecipTotalRefHeight                   = NoahmpIO%RAINBL   (I,J) / NoahmpIO%DTBL                ! convert precip unit from mm/timestep to mm/s
    forcing_soa%PrecipConvRefHeight(noahmp%config%domain%ColumnIndex)     = NoahmpIO%MP_RAINC (I,J) / NoahmpIO%DTBL
    forcing_soa%PrecipNonConvRefHeight(noahmp%config%domain%ColumnIndex)  = NoahmpIO%MP_RAINNC(I,J) / NoahmpIO%DTBL
    forcing_soa%PrecipShConvRefHeight(noahmp%config%domain%ColumnIndex)   = NoahmpIO%MP_SHCV  (I,J) / NoahmpIO%DTBL
    forcing_soa%PrecipSnowRefHeight(noahmp%config%domain%ColumnIndex)     = NoahmpIO%MP_SNOW  (I,J) / NoahmpIO%DTBL
    forcing_soa%PrecipGraupelRefHeight(noahmp%config%domain%ColumnIndex)  = NoahmpIO%MP_GRAUP (I,J) / NoahmpIO%DTBL
    forcing_soa%PrecipHailRefHeight(noahmp%config%domain%ColumnIndex)     = NoahmpIO%MP_HAIL  (I,J) / NoahmpIO%DTBL
    ! treat other precipitation (e.g. fog) contained in total precipitation
    PrecipOtherRefHeight                   = PrecipTotalRefHeight - forcing_soa%PrecipConvRefHeight(noahmp%config%domain%ColumnIndex) - &
                                             forcing_soa%PrecipNonConvRefHeight(noahmp%config%domain%ColumnIndex) - forcing_soa%PrecipShConvRefHeight(noahmp%config%domain%ColumnIndex)
    PrecipOtherRefHeight                   = max(0.0, PrecipOtherRefHeight)
    forcing_soa%PrecipNonConvRefHeight(noahmp%config%domain%ColumnIndex)  = forcing_soa%PrecipNonConvRefHeight(noahmp%config%domain%ColumnIndex) + PrecipOtherRefHeight
    forcing_soa%PrecipSnowRefHeight(noahmp%config%domain%ColumnIndex)     = forcing_soa%PrecipSnowRefHeight(noahmp%config%domain%ColumnIndex) + PrecipOtherRefHeight * NoahmpIO%SR(I,J)

    ! downward solar radiation direct/diffuse and visible/NIR partition
    forcing_soa%RadSwDirFrac(noahmp%config%domain%ColumnIndex)            = NoahmpIO%RadSwDirFrac(I,J)
    forcing_soa%RadSwVisFrac(noahmp%config%domain%ColumnIndex)            = NoahmpIO%RadSwVisFrac(I,J)

    ! SNICAR aerosol deposition flux forcing

    end associate
 
  end subroutine ForcingVarInTransfer

end module NoahmpGpuForcingVarInTransferMod
