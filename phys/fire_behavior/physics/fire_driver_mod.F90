  module fire_driver_mod

    use fire_model_mod, only : Advance_fire_model, Cfbm_phys_on_device
    use level_set_mod, only : Extrapol_var_at_bdys, Cfbm_ls_on_device
    use state_mod, only : state_fire_t
    use namelist_mod, only : namelist_t
    use stderrout_mod, only : Print_message, Stop_simulation

    use fuel_mod, only : FUEL_ANDERSON
    use fuel_anderson_mod, only : fuel_anderson_t

    use ros_mod, only : ROS_WRFFIRE
    use ros_wrffire_mod, only : ros_wrffire_t, Set_params_d

    use fmc_mod, only : FMC_WRFFIRE
    use fmc_wrffire_mod, only : fmc_wrffire_t, Advance_fmc_model_d

#ifdef DM_PARALLEL
    use mpi_mod, only : Max_across_mpi_tasks, Sum_across_mpi_tasks
#endif

    implicit none

    private

    public :: Advance_fire_components, Init_fire_components

    integer, parameter:: REAL_SUM = 10, REAL_MAX = 20, RNRM_SUM = 30, RNRM_MAX = 40

  contains

    subroutine Init_fire_components (grid, config_flags)

      implicit none

      type (state_fire_t) :: grid
      type (namelist_t), intent(in) :: config_flags

      integer :: ij


        ! Ignitions lines
      call grid%Init_ignition_lines (config_flags)

        ! Fuel model
      select case (config_flags%fuel_opt)
        case (FUEL_ANDERSON)
          allocate (fuel_anderson_t::grid%fuels)

        case default
          call Stop_simulation ('The selected fuel_opt does not exist')
      end select
      call grid%fuels%Initialization (config_flags%fuelmc_c)
      call grid%Init_fuel_vars ()

        ! FMC model
      select case (config_flags%fmc_opt)
        case (FMC_WRFFIRE)
          allocate (fmc_wrffire_t::grid%fmc_param)

        case default
          call Stop_simulation ('The selected fmc_param does not exist')
      end select
      if (config_flags%fmoist_run) call grid%fmc_param%Init (grid%fuels, config_flags%fuelmc_g, config_flags%fuelmc_g_live, grid%ifms, &
          grid%ifme, grid%jfms, grid%jfme, grid%itimestep, grid%dt)

        ! Rate of spread parameterization
      select case (config_flags%ros_opt)
        case (ROS_WRFFIRE)
          allocate (ros_wrffire_t::grid%ros_param)

        case default
          call Stop_simulation ('The selected ros_opt does not exist')
      end select
      call grid%ros_param%Init (grid%ifms, grid%ifme, grid%jfms, grid%jfme)

      !$OMP PARALLEL DO   &
      !$OMP PRIVATE (ij)
      do ij = 1, grid%num_tiles
        call Extrapol_var_at_bdys (grid%ifms, grid%ifme, grid%jfms, grid%jfme, grid%ifds, grid%ifde, &
            grid%jfds, grid%jfde, grid%i_start(ij), grid%i_end(ij), grid%j_start(ij), grid%j_end(ij), &
            grid%lfn)

        call Extrapol_var_at_bdys (grid%ifms, grid%ifme, grid%jfms, grid%jfme, grid%ifds, grid%ifde, &
            grid%jfds, grid%jfde, grid%i_start(ij), grid%i_end(ij), grid%j_start(ij), grid%j_end(ij), &
            grid%tign_g)

        call grid%ros_param%Set_params (grid%ifms, grid%ifme, grid%jfms, grid%jfme, grid%i_start(ij), grid%i_end(ij), &
            grid%j_start(ij), grid%j_end(ij), grid%fuels, grid%nfuel_cat, grid%fmc_g)
      end do
      !$OMP END PARALLEL DO

    end subroutine Init_fire_components

    subroutine Advance_fire_components (grid, config_flags)

      implicit none

      type (state_fire_t), intent (in out) :: grid
      type (namelist_t), intent (in) :: config_flags

      integer, parameter :: PRINT_LEVEL = 1
      integer :: ij
      logical, parameter :: DEBUG_LOCAL = .false.


      if (DEBUG_LOCAL) call Print_message ('Entering Advance_fire_components...') 

        ! phase 60 GPU port: fuel moisture on the device unless WRF_CFBM_HOST or WRF_CFBM_HOST_PHYS is set.
        ! Advance_fmc_model_d is Advance_fmc_model without its last step, the spread-parameter update, which
        ! follows here with Set_params_d (same tiles, same arguments) when the moisture was advanced.
      if (config_flags%fmoist_run .and. Cfbm_phys_on_device ()) then
        select type (fmc_param => grid%fmc_param)
          type is (fmc_wrffire_t)
            call Advance_fmc_model_d (fmc_param, config_flags%fmoist_freq, config_flags%fmoist_dt, &
                grid%itimestep, grid%dt, grid%ifms, grid%ifme, grid%jfms, grid%jfme, &
                grid%i_start, grid%i_end, grid%j_start, &
                grid%j_end, grid%num_tiles, grid%fire_rain, grid%fire_t2, grid%fire_q2, grid%fire_psfc, &
                grid%fire_rain_old, grid%fire_t2_old, grid%fire_q2_old, grid%fire_psfc_old, grid%fire_rh_fire, config_flags%fuelmc_g, &
                grid%fmc_g, grid%nfuel_cat, grid%fuels)
            if (fmc_param%run_advance_moisture) then
              do ij = 1, grid%num_tiles
                call Set_params_d (grid%ros_param, grid%ifms, grid%ifme, grid%jfms, grid%jfme, grid%i_start(ij), grid%i_end(ij), &
                    grid%j_start(ij), grid%j_end(ij), grid%fuels, grid%nfuel_cat, grid%fmc_g)
              end do
            end if
          class default
            call Stop_simulation ('Advance_fmc_model_d: fmc_param is not fmc_wrffire_t')
        end select
      else
        if (config_flags%fmoist_run) call grid%fmc_param%Advance_fmc_model (config_flags%fmoist_freq, config_flags%fmoist_dt, &
            grid%itimestep, grid%dt, grid%ifms, grid%ifme, grid%jfms, grid%jfme, &
            grid%i_start, grid%i_end, grid%j_start, &
            grid%j_end, grid%num_tiles, grid%fire_rain, grid%fire_t2, grid%fire_q2, grid%fire_psfc, &
            grid%fire_rain_old, grid%fire_t2_old, grid%fire_q2_old, grid%fire_psfc_old, grid%fire_rh_fire, config_flags%fuelmc_g, &
            grid%fmc_g, grid%nfuel_cat, grid%fuels, grid%ros_param)
      end if

      call Advance_fire_model (config_flags, grid)

      if (config_flags%fire_print_msg >= PRINT_LEVEL) then
          ! phase 60 (stage 5b): with the level set and the fire physics on the device, the summary statistics are device
          ! reductions (Print_summary_d); otherwise the host loops of Print_summary read uf, vf, fire_area, fgrnhfx, fgrnqfx.
        if (Cfbm_ls_on_device () .and. Cfbm_phys_on_device ()) then
          call Print_summary_d (config_flags, grid)
        else
          !$acc wait(1)
          call Print_summary (config_flags, grid)
        end if
      end if

      if (DEBUG_LOCAL) call Print_message ('Leaving Advance_fire_components...') 

    end subroutine Advance_fire_components

    function Calc_domain_stats (fun, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, a, b, cart_comm) result (return_value)

      implicit none

      integer, intent (in) :: fun, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, cart_comm
      real, dimension(ifms:ifme, jfms:jfme), intent (in) :: a, b
      real :: return_value

      real :: lmax, lsum, gmax, gsum
      integer :: i, j


      if (fun == REAL_SUM) then
        lsum = 0.0
        do j = jfps, jfpe
          do i = ifps, ifpe
            lsum = lsum + a(i, j)
          end do
        end do
#ifdef DM_PARALLEL
        call Sum_across_mpi_tasks (lsum, cart_comm, gsum)
        return_value = gsum
#else
        return_value = lsum
#endif

      else if (fun == RNRM_SUM) then
        lsum = 0.0
        do j = jfps, jfpe
          do i = ifps, ifpe
            lsum = lsum + sqrt (a(i, j) * a(i, j) + b(i, j) * b(i, j))
          end do
        end do
#ifdef DM_PARALLEL
        call Sum_across_mpi_tasks (lsum, cart_comm, gsum)
        return_value = gsum
#else
        return_value = lsum
#endif

      else if (fun == REAL_MAX) then
        lmax = - huge (lmax)
        do j = jfps, jfpe
          do i = ifps, ifpe
            lmax = max (lmax, a(i, j))
          end do
        end do
#ifdef DM_PARALLEL
        call Max_across_mpi_tasks (lmax, cart_comm, gmax)
        return_value = gmax
#else
        return_value = lmax
#endif

      else if (fun == RNRM_MAX) then
        lmax = 0.0
        do j = jfps, jfpe
          do i = ifps, ifpe
            lmax = max (lmax, sqrt (a(i, j) * a(i, j) + b(i, j) * b(i, j)))
          end do
        end do
#ifdef DM_PARALLEL
        call Max_across_mpi_tasks (lmax, cart_comm, gmax)
        return_value = gmax
#else
        return_value = lmax
#endif

      else
        call Stop_simulation ('Value not supported for printing summary')

      end if

    end function Calc_domain_stats

    subroutine Print_summary (config_flags, grid)

      implicit none

      type (namelist_t), intent (in) :: config_flags
      type (state_fire_t), intent (in) :: grid

      real :: tfa, thf, mhf, tqf, mqf, aw, mw
      real :: time_start
      integer :: stat_lev = 1
      integer :: ifds, ifde, jfds, jfde, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe
      character (len = 256) :: msg


      ifds = grid%ifds
      ifde = grid%ifde
      jfds = grid%jfds
      jfde = grid%jfde

      ifms = grid%ifms
      ifme = grid%ifme
      jfms = grid%jfms
      jfme = grid%jfme

      ifps = grid%ifps
      ifpe = grid%ifpe
      jfps = grid%jfps
      jfpe = grid%jfpe

      time_start = grid%itimestep * grid%dt

      aw = Calc_domain_stats (RNRM_SUM, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, grid%uf,grid%vf, grid%cart_comm) / &
          ((ifde - ifds + 1) * (jfde - jfds + 1))
      mw = Calc_domain_stats (RNRM_MAX, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, grid%uf, grid%vf, grid%cart_comm)

      tfa = Calc_domain_stats (REAL_SUM, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, grid%fire_area, &
         grid%fire_area, grid%cart_comm) * grid%dx * grid%dy

      thf = Calc_domain_stats (REAL_SUM, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, grid%fgrnhfx, &
          grid%fgrnhfx, grid%cart_comm) * grid%dx * grid%dy

      mhf = Calc_domain_stats (REAL_MAX, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, grid%fgrnhfx, &
          grid%fgrnhfx, grid%cart_comm)

      tqf = Calc_domain_stats (REAL_SUM, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, grid%fgrnqfx, &
          grid%fgrnqfx, grid%cart_comm) * grid%dx * grid%dy

      mqf = Calc_domain_stats (REAL_MAX, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, grid%fgrnqfx, &
          grid%fgrnqfx, grid%cart_comm)

 91   format('Time ',f11.3,' s ',a,e12.3,1x,a)

      write (msg, 91) time_start, 'Average wind        ', aw, 'm/s'
      call Print_message (msg)

      write (msg, 91) time_start, 'Maximum wind        ', mw, 'm/s'
      call Print_message (msg)

      write (msg, 91) time_start, 'Fire area           ', tfa, 'm^2'
      call Print_message (msg)

      write (msg, 91) time_start, 'Heat output         ', thf, 'W'
      call Print_message (msg)

      write (msg, 91) time_start, 'Max heat flux       ', mhf, 'W/m^2'
      call Print_message (msg)

      write (msg, 91) time_start, 'Latent heat output  ', tqf, 'W'
      call Print_message (msg)

      write (msg, 91) time_start, 'Max latent heat flux', mqf, 'W/m^2'
      call Print_message (msg)

    end subroutine Print_summary

    subroutine Calc_domain_stats_d (ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, uf, vf, fire_area, fgrnhfx, fgrnqfx, &
        sum_wind, max_wind, sum_area, sum_hfx, max_hfx, sum_qfx, max_qfx)

      ! phase 60 GPU port (stage 5b): the seven local statistics of Print_summary (Calc_domain_stats with RNRM_SUM,
      ! RNRM_MAX, REAL_SUM, REAL_SUM, REAL_MAX, REAL_SUM, REAL_MAX) in one async(1) device kernel, read after
      ! !$acc wait(1). Same terms and initial values as the host loops; the sums are formed in a different order
      ! (tree reduction), so they can differ from the host sums in the last digits (printed text only).

      implicit none

      integer, intent (in) :: ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe
      real, dimension(ifms:ifme, jfms:jfme), intent (in) :: uf, vf, fire_area, fgrnhfx, fgrnqfx
      real, intent (out) :: sum_wind, max_wind, sum_area, sum_hfx, max_hfx, sum_qfx, max_qfx

      real :: lsw, lmw, lsa, lsh, lmh, lsq, lmq
      integer :: i, j


      lsw = 0.0
      lmw = 0.0
      lsa = 0.0
      lsh = 0.0
      lmh = - huge (lmh)
      lsq = 0.0
      lmq = - huge (lmq)

      !$acc parallel loop gang vector collapse(2) default(present) async(1) &
      !$acc   reduction(+:lsw, lsa, lsh, lsq) reduction(max:lmw, lmh, lmq)
      do j = jfps, jfpe
        do i = ifps, ifpe
          lsw = lsw + sqrt (uf(i, j) * uf(i, j) + vf(i, j) * vf(i, j))
          lmw = max (lmw, sqrt (uf(i, j) * uf(i, j) + vf(i, j) * vf(i, j)))
          lsa = lsa + fire_area(i, j)
          lsh = lsh + fgrnhfx(i, j)
          lmh = max (lmh, fgrnhfx(i, j))
          lsq = lsq + fgrnqfx(i, j)
          lmq = max (lmq, fgrnqfx(i, j))
        end do
      end do
      !$acc wait(1)

      sum_wind = lsw
      max_wind = lmw
      sum_area = lsa
      sum_hfx = lsh
      max_hfx = lmh
      sum_qfx = lsq
      max_qfx = lmq

    end subroutine Calc_domain_stats_d

    subroutine Print_summary_d (config_flags, grid)

      ! phase 60 GPU port (stage 5b): Print_summary with the local statistics from one device kernel
      ! (Calc_domain_stats_d). The MPI reductions (same order: sum, max, sum, sum, max, sum, max), the formulas and
      ! the printed format are those of Print_summary.

      implicit none

      type (namelist_t), intent (in) :: config_flags
      type (state_fire_t), intent (in) :: grid

      real :: tfa, thf, mhf, tqf, mqf, aw, mw
      real :: lsw, lmw, lsa, lsh, lmh, lsq, lmq, g
      real :: time_start
      integer :: ifds, ifde, jfds, jfde
      character (len = 256) :: msg


      ifds = grid%ifds
      ifde = grid%ifde
      jfds = grid%jfds
      jfde = grid%jfde

      time_start = grid%itimestep * grid%dt

      call Calc_domain_stats_d (grid%ifms, grid%ifme, grid%jfms, grid%jfme, grid%ifps, grid%ifpe, grid%jfps, grid%jfpe, &
          grid%uf, grid%vf, grid%fire_area, grid%fgrnhfx, grid%fgrnqfx, lsw, lmw, lsa, lsh, lmh, lsq, lmq)

#ifdef DM_PARALLEL
      call Sum_across_mpi_tasks (lsw, grid%cart_comm, g)
      aw = g / ((ifde - ifds + 1) * (jfde - jfds + 1))
      call Max_across_mpi_tasks (lmw, grid%cart_comm, g)
      mw = g
      call Sum_across_mpi_tasks (lsa, grid%cart_comm, g)
      tfa = g * grid%dx * grid%dy
      call Sum_across_mpi_tasks (lsh, grid%cart_comm, g)
      thf = g * grid%dx * grid%dy
      call Max_across_mpi_tasks (lmh, grid%cart_comm, g)
      mhf = g
      call Sum_across_mpi_tasks (lsq, grid%cart_comm, g)
      tqf = g * grid%dx * grid%dy
      call Max_across_mpi_tasks (lmq, grid%cart_comm, g)
      mqf = g
#else
      aw = lsw / ((ifde - ifds + 1) * (jfde - jfds + 1))
      mw = lmw
      tfa = lsa * grid%dx * grid%dy
      thf = lsh * grid%dx * grid%dy
      mhf = lmh
      tqf = lsq * grid%dx * grid%dy
      mqf = lmq
#endif

 92   format('Time ',f11.3,' s ',a,e12.3,1x,a)

      write (msg, 92) time_start, 'Average wind        ', aw, 'm/s'
      call Print_message (msg)

      write (msg, 92) time_start, 'Maximum wind        ', mw, 'm/s'
      call Print_message (msg)

      write (msg, 92) time_start, 'Fire area           ', tfa, 'm^2'
      call Print_message (msg)

      write (msg, 92) time_start, 'Heat output         ', thf, 'W'
      call Print_message (msg)

      write (msg, 92) time_start, 'Max heat flux       ', mhf, 'W/m^2'
      call Print_message (msg)

      write (msg, 92) time_start, 'Latent heat output  ', tqf, 'W'
      call Print_message (msg)

      write (msg, 92) time_start, 'Max latent heat flux', mqf, 'W/m^2'
      call Print_message (msg)

    end subroutine Print_summary_d

  end module fire_driver_mod
