module NoahmpGpuForcingSoaVarType

  use Machine, only : kind_noahmp

  implicit none
  save
  private

! Structure-of-Arrays mirror of ForcingVarType.
! The leading dimension is always the column index.

  type, public :: forcing_soa_type

    real(kind=kind_noahmp), allocatable :: SpecHumidityRefHeight(:)  ! Specific humidity [kg water vapor / kg moist air] forcing at reference height
    real(kind=kind_noahmp), allocatable :: TemperatureAirRefHeight(:)  ! Air temperature [K] forcing at reference height
    real(kind=kind_noahmp), allocatable :: WindEastwardRefHeight(:)  ! wind speed [m/s] in eastward dir at reference height
    real(kind=kind_noahmp), allocatable :: WindNorthwardRefHeight(:)  ! wind speed [m/s] in northward dir at reference height
    real(kind=kind_noahmp), allocatable :: RadSwDownRefHeight(:)  ! downward shortwave radiation [W/m2] at reference height
    real(kind=kind_noahmp), allocatable :: RadLwDownRefHeight(:)  ! downward longwave radiation [W/m2] at reference height
    real(kind=kind_noahmp), allocatable :: PressureAirRefHeight(:)  ! air pressure [Pa] at reference height
    real(kind=kind_noahmp), allocatable :: PressureAirSurface(:)  ! air pressure [Pa] at surface-atmosphere interface (lowest atmos model boundary)
    real(kind=kind_noahmp), allocatable :: PrecipConvRefHeight(:)  ! convective precipitation rate [mm/s] at reference height
    real(kind=kind_noahmp), allocatable :: PrecipNonConvRefHeight(:)  ! non-convective precipitation rate [mm/s] at reference height
    real(kind=kind_noahmp), allocatable :: PrecipShConvRefHeight(:)  ! shallow convective precipitation rate [mm/s] at reference height
    real(kind=kind_noahmp), allocatable :: PrecipSnowRefHeight(:)  ! snowfall rate [mm/s] at reference height
    real(kind=kind_noahmp), allocatable :: PrecipGraupelRefHeight(:)  ! graupel rate [mm/s] at reference height
    real(kind=kind_noahmp), allocatable :: PrecipHailRefHeight(:)  ! hail rate [mm/s] at reference height
    real(kind=kind_noahmp), allocatable :: TemperatureSoilBottom(:)  ! bottom boundary condition for soil temperature [K]
    real(kind=kind_noahmp), allocatable :: DepBChydropho(:)  ! hydrophobic Black Carbon deposition flux [kg m-2 s-1]
    real(kind=kind_noahmp), allocatable :: DepBChydrophi(:)  ! hydrophillic Black Carbon deposition flux [kg m-2 s-1]
    real(kind=kind_noahmp), allocatable :: DepOChydropho(:)  ! hydrophobic Organic Carbon deposition flux [kg m-2 s-1]
    real(kind=kind_noahmp), allocatable :: DepOChydrophi(:)  ! hydrophillic Organic Carbon deposition flux [kg m-2 s-1]
    real(kind=kind_noahmp), allocatable :: DepDust1(:)  ! dust species 1 deposition flux [kg m-2 s-1]
    real(kind=kind_noahmp), allocatable :: DepDust2(:)  ! dust species 2 deposition flux [kg m-2 s-1]
    real(kind=kind_noahmp), allocatable :: DepDust3(:)  ! dust species 3 deposition flux [kg m-2 s-1]
    real(kind=kind_noahmp), allocatable :: DepDust4(:)  ! dust species 4 deposition flux [kg m-2 s-1]
    real(kind=kind_noahmp), allocatable :: DepDust5(:)  ! dust species 4 deposition flux [kg m-2 s-1]
    real(kind=kind_noahmp), allocatable :: RadSwVisFrac(:)  ! fraction of visible band radiation
    real(kind=kind_noahmp), allocatable :: RadSwDirFrac(:)  ! fraction of direct raidation

  end type forcing_soa_type

  type(forcing_soa_type), save, public :: forcing_soa
  !$acc declare create(forcing_soa)

end module NoahmpGpuForcingSoaVarType

