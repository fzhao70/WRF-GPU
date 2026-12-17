
  module fire_physics_mod

    use, intrinsic :: iso_fortran_env, only : REAL64

    use constants_mod, only : XLV, CMBCNST
    use state_mod, only: state_fire_t
    use namelist_mod, only: namelist_t
    use emis_mod, only : EMIS_WRFFIRE, EMIS_FMC_PM2P5
    use stderrout_mod, only : Stop_simulation, Print_message

    private

    public :: Calc_fire_fluxes, Calc_flame_length, Calc_smoke_emissions

      ! phase 60 GPU port: device path (selected by Cfbm_phys_on_device)
    public :: Cfbm_phys_on_device, Calc_fire_fluxes_d, Calc_flame_length_d, Calc_smoke_emissions_d

      ! phase 60 GPU port: cached path selection
    logical, save :: phys_dev_checked = .false., phys_dev_selected = .true.

      ! hfgl: surface fire heat flux threshold to ignite canopy [W/m2]
!    real, parameter :: HFGL = 17.0e4

  contains

    subroutine Calc_fire_fluxes (dt, grid, ifms, ifme, jfms, jfme, ifts, ifte, jfts, jfte, &
      iffs, iffe, jffs, jffe, fuel_load_g, fuel_frac_burnt_dt, grnhft, grnqft)

      implicit none

      type (state_fire_t), target :: grid
      real, intent(in) :: dt
      integer, intent(in) :: ifts, ifte, jfts, jfte, ifms, ifme, jfms, jfme, iffs, iffe, jffs, jffe
      real, dimension(ifms:ifme, jfms:jfme), intent (in) :: fuel_load_g
      real(REAL64), dimension(ifms:ifme, jfms:jfme), intent (in) :: fuel_frac_burnt_dt
      real, dimension(ifms:ifme, jfms:jfme), intent (out) :: grnhft, grnqft

      integer :: i, j
      real(REAL64) :: dmass
      real :: bmst


      do j = jfts, jfte
        do i = ifts, ifte
            ! surface fuel dry mass burnt this call [kg/m2]
          dmass = fuel_load_g(i, j) * fuel_frac_burnt_dt(i, j)
          bmst = grid%fmc_g(i, j)/(1.0 + grid%fmc_g(i, j))
            ! surface fire sensible heat flux [W/m2]
          grnhft(i, j) = (dmass / dt) * (1.0 - bmst) * CMBCNST
            ! surface fire latent heat flux [W/m2]
            ! Assume 56% of cellulose molecule mass is water.
          grnqft(i, j) = (bmst + (1.0 - bmst) * 0.56) * (dmass / dt) * XLV
        end do
      end do

    end subroutine Calc_fire_fluxes

    subroutine Calc_flame_length (ifts, ifte, jfts, jfte, ifms, ifme, jfms, jfme, &
        ros, iboros, flame_length, ros_fl, fire_area)

      ! flame length according to Byram (1959)

      implicit none

      integer, intent(in) :: ifts, ifte, jfts, jfte, ifms, ifme, jfms, jfme
      real, dimension(ifms:ifme, jfms:jfme), intent(in) :: ros, iboros, fire_area
      real, dimension(ifms:ifme, jfms:jfme), intent(out) :: flame_length, ros_fl

      integer :: i, j


      do j = jfts, jfte
        do i = ifts, ifte
          if (fire_area(i, j) > 0.0 .and. fire_area(i, j) < 1.0) then
            flame_length(i, j) = 0.0775 * (iboros(i, j) * ros(i, j)) ** 0.46 
            ros_fl(i, j) = ros(i, j)
          else
            flame_length(i, j) = 0.0
            ros_fl(i, j) = 0.0
          end if
        end do
      end do

    end subroutine Calc_flame_length

    subroutine Calc_smoke_emissions (grid, config_flags, ifts, ifte, jfts, jfte)

      implicit none

      type (state_fire_t), intent(in out) :: grid
      type (namelist_t), intent(in) :: config_flags
      integer, intent(in) :: ifts, ifte, jfts, jfte

      integer :: i, j
      real :: emis_pm2p5
      real, parameter :: PERCEN_CARBON_LITTER = 0.5


      select case (config_flags%emis_opt)
        case (EMIS_WRFFIRE)
!          write (*, *) 'Smoke WRF-Fire', config_flags%frac_fburnt_to_smoke
          do j = jfts, jfte
            do i = ifts, ifte
              grid%emis_smoke(i, j) = config_flags%frac_fburnt_to_smoke * grid%fuel_frac_burnt_dt(i, j) * grid%fuel_load_g(i, j) ! kg/m^2
            end do
          end do

        case (EMIS_FMC_PM2P5)
             ! Assuminmg the fuel is litter for the moment
!          write (*, *) 'Smoke CFBM'
          do j = jfts, jfte
            do i = ifts, ifte
              if (grid%fmc_g(i, j) <= 0.035) then
                emis_pm2p5 = 8.1
              else if (grid%fmc_g(i, j) <= 0.1) then
                emis_pm2p5 = 8.1 + (160.5 - 8.1) / (0.1 - 0.035) * (grid%fmc_g(i, j) - 0.035)
              else if (grid%fmc_g(i, j) <= 0.2) then
                emis_pm2p5 = 160.5 + (179.9 - 160.5) / (0.2 - 0.1) * (grid%fmc_g(i, j) - 0.1)
              else
                emis_pm2p5 = 179.9
              end if
                ! 0.001 to convert to Kg which would be later coverted to g, until fixed
              emis_pm2p5 = emis_pm2p5 * PERCEN_CARBON_LITTER * 0.001
              grid%emis_smoke(i, j) = emis_pm2p5 * grid%fuel_frac_burnt_dt(i, j) * grid%fuel_load_g(i, j) ! kg/m^2
!              if (grid%fuel_load_g(i, j)>0.0) write (*, *) i, j, grid%fmc_g(i, j), emis_pm2p5, grid%emis_smoke(i, j)
            end do
          end do

        case default
          call Stop_simulation ('The emission option selected does not exist.')

      end select

    end subroutine Calc_smoke_emissions

      ! phase 60 GPU port (OpenACC): device copies of the routines above. Same statements in the same order;
      ! the state components the host routines read through grid% / config_flags% are dummy arguments here.
      ! Every compute construct is async(1) default(present); the caller waits before host code reads the results.

    function Cfbm_phys_on_device () result (return_value)

      ! .true. (device fire physics: flame length, line ignition, fluxes, emissions, fuel moisture) unless the
      ! environment variable WRF_CFBM_HOST or WRF_CFBM_HOST_PHYS is set (non-empty). Read once and cached.
      ! Built without OpenACC (neither WRF_OPENACC, defined by the WRF build, nor _OPENACC, defined by the
      ! compiler when it preprocesses with OpenACC on): .false., so that the upstream host routines run.

      implicit none

      logical :: return_value

#if defined(WRF_OPENACC) || defined(_OPENACC)
      integer :: ll, ll2
      character (len = 8) :: v


      if (.not. phys_dev_checked) then
        v = ' '
        ll = 0
        call get_environment_variable ('WRF_CFBM_HOST', v, length = ll)
        v = ' '
        ll2 = 0
        call get_environment_variable ('WRF_CFBM_HOST_PHYS', v, length = ll2)
        phys_dev_selected = (ll == 0 .and. ll2 == 0)
        phys_dev_checked = .true.
        if (phys_dev_selected) then
          call Print_message ('CFBM: fire physics runs on the device (set WRF_CFBM_HOST_PHYS=1 for the host path)')
        else
          call Print_message ('CFBM: fire physics runs on the host (WRF_CFBM_HOST or WRF_CFBM_HOST_PHYS is set)')
        end if
      end if

      return_value = phys_dev_selected
#else
      return_value = .false.
#endif

    end function Cfbm_phys_on_device

    subroutine Calc_fire_fluxes_d (dt, ifms, ifme, jfms, jfme, ifts, ifte, jfts, jfte, &
      iffs, iffe, jffs, jffe, fuel_load_g, fuel_frac_burnt_dt, fmc_g, grnhft, grnqft)

      ! device copy of Calc_fire_fluxes: grid%fmc_g is the dummy fmc_g

      implicit none

      real, intent(in) :: dt
      integer, intent(in) :: ifts, ifte, jfts, jfte, ifms, ifme, jfms, jfme, iffs, iffe, jffs, jffe
      real, dimension(ifms:ifme, jfms:jfme), intent (in) :: fuel_load_g, fmc_g
      real(REAL64), dimension(ifms:ifme, jfms:jfme), intent (in) :: fuel_frac_burnt_dt
      real, dimension(ifms:ifme, jfms:jfme), intent (out) :: grnhft, grnqft

      integer :: i, j
      real(REAL64) :: dmass
      real :: bmst


      !$acc parallel loop gang vector collapse(2) default(present) async(1) private(dmass, bmst)
      do j = jfts, jfte
        do i = ifts, ifte
            ! surface fuel dry mass burnt this call [kg/m2]
          dmass = fuel_load_g(i, j) * fuel_frac_burnt_dt(i, j)
          bmst = fmc_g(i, j)/(1.0 + fmc_g(i, j))
            ! surface fire sensible heat flux [W/m2]
          grnhft(i, j) = (dmass / dt) * (1.0 - bmst) * CMBCNST
            ! surface fire latent heat flux [W/m2]
            ! Assume 56% of cellulose molecule mass is water.
          grnqft(i, j) = (bmst + (1.0 - bmst) * 0.56) * (dmass / dt) * XLV
        end do
      end do

    end subroutine Calc_fire_fluxes_d

    subroutine Calc_flame_length_d (ifts, ifte, jfts, jfte, ifms, ifme, jfms, jfme, &
        ros, iboros, flame_length, ros_fl, fire_area)

      ! device copy of Calc_flame_length (flame length according to Byram (1959))

      implicit none

      integer, intent(in) :: ifts, ifte, jfts, jfte, ifms, ifme, jfms, jfme
      real, dimension(ifms:ifme, jfms:jfme), intent(in) :: ros, iboros, fire_area
      real, dimension(ifms:ifme, jfms:jfme), intent(out) :: flame_length, ros_fl

      integer :: i, j


      !$acc parallel loop gang vector collapse(2) default(present) async(1)
      do j = jfts, jfte
        do i = ifts, ifte
          if (fire_area(i, j) > 0.0 .and. fire_area(i, j) < 1.0) then
            flame_length(i, j) = 0.0775 * (iboros(i, j) * ros(i, j)) ** 0.46 
            ros_fl(i, j) = ros(i, j)
          else
            flame_length(i, j) = 0.0
            ros_fl(i, j) = 0.0
          end if
        end do
      end do

    end subroutine Calc_flame_length_d

    subroutine Calc_smoke_emissions_d (emis_opt, frac_fburnt_to_smoke, ifms, ifme, jfms, jfme, ifts, ifte, jfts, jfte, &
        fuel_frac_burnt_dt, fuel_load_g, fmc_g, emis_smoke)

      ! device copy of Calc_smoke_emissions: config_flags%emis_opt, config_flags%frac_fburnt_to_smoke and the
      ! grid% arrays are dummies; the option is selected on the host, one kernel per case

      implicit none

      integer, intent(in) :: emis_opt, ifms, ifme, jfms, jfme, ifts, ifte, jfts, jfte
      real, intent(in) :: frac_fburnt_to_smoke
      real(REAL64), dimension(ifms:ifme, jfms:jfme), intent (in) :: fuel_frac_burnt_dt
      real, dimension(ifms:ifme, jfms:jfme), intent (in) :: fuel_load_g, fmc_g
      real, dimension(ifms:ifme, jfms:jfme), intent (out) :: emis_smoke

      integer :: i, j
      real :: emis_pm2p5
      real, parameter :: PERCEN_CARBON_LITTER = 0.5


      select case (emis_opt)
        case (EMIS_WRFFIRE)
          !$acc parallel loop gang vector collapse(2) default(present) async(1)
          do j = jfts, jfte
            do i = ifts, ifte
              emis_smoke(i, j) = frac_fburnt_to_smoke * fuel_frac_burnt_dt(i, j) * fuel_load_g(i, j) ! kg/m^2
            end do
          end do

        case (EMIS_FMC_PM2P5)
             ! Assuminmg the fuel is litter for the moment
          !$acc parallel loop gang vector collapse(2) default(present) async(1) private(emis_pm2p5)
          do j = jfts, jfte
            do i = ifts, ifte
              if (fmc_g(i, j) <= 0.035) then
                emis_pm2p5 = 8.1
              else if (fmc_g(i, j) <= 0.1) then
                emis_pm2p5 = 8.1 + (160.5 - 8.1) / (0.1 - 0.035) * (fmc_g(i, j) - 0.035)
              else if (fmc_g(i, j) <= 0.2) then
                emis_pm2p5 = 160.5 + (179.9 - 160.5) / (0.2 - 0.1) * (fmc_g(i, j) - 0.1)
              else
                emis_pm2p5 = 179.9
              end if
                ! 0.001 to convert to Kg which would be later coverted to g, until fixed
              emis_pm2p5 = emis_pm2p5 * PERCEN_CARBON_LITTER * 0.001
              emis_smoke(i, j) = emis_pm2p5 * fuel_frac_burnt_dt(i, j) * fuel_load_g(i, j) ! kg/m^2
            end do
          end do

        case default
          call Stop_simulation ('The emission option selected does not exist.')

      end select

    end subroutine Calc_smoke_emissions_d

  end module fire_physics_mod

