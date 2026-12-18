  module fire_output_d_mod

    ! phase 60 (stage 12) GPU port: device path of the fire_output write of the WRF-coupled CFBM, the counterpart of
    ! state_mod Handle_output / Save_state. Those stay unchanged and run when the environment variable WRF_CFBM_HOST
    ! or WRF_CFBM_HOST_OUTPUT is set, and in a build without OpenACC (Cfbm_output_on_device).
    ! Same file name, variables, variable order, names, attributes and values as Save_state. Differences:
    !   - the netCDF file is created, defined and closed once (Save_state: one open/redef/enddef/close per variable);
    !   - the patch of every field is packed on the device into one buffer outside managed memory and copied to
    !     the host with one update (the managed fields do not migrate to the host);
    !   - the gather to rank 0 (Gather_var2d, one per variable) is kept.
    ! Only the file layout differs (HDF5 object placement, attribute order); every value is the same.
    ! Used only by dyn_em/module_first_rk_step_part1.F (the WRF coupling), so state_mod and netcdf_mod, which frame/
    ! and most CFBM modules depend on, are not touched.

    use, intrinsic :: iso_fortran_env, only : REAL32, REAL64
    use, intrinsic :: iso_c_binding, only : c_ptr, c_size_t, c_f_pointer, c_associated
    use namelist_mod, only : namelist_t
    use netcdf_mod, only : NAME_DIM_X, NAME_DIM_Y, NF90_FILL_FLOAT
    use state_mod, only : state_fire_t
    use stderrout_mod, only : Stop_simulation, Print_message
#ifdef DM_PARALLEL
    use mpi_mod, only : Gather_var2d
#endif

    implicit none

    private

    public :: Cfbm_output_on_device, Handle_output_d

      ! cached path selection; pack buffer (C malloc: not managed memory) with its device copy
    logical, save :: out_dev_checked = .false., out_dev_selected = .false.
    integer, save :: buf_cap = 0
    type (c_ptr), save :: buf_ptr
    real, dimension(:), pointer, contiguous, save :: buf => null ()

    interface
      type (c_ptr) function C_malloc (n) bind (C, name = 'malloc')
        import :: c_ptr, c_size_t
        integer (c_size_t), value :: n
      end function C_malloc
      subroutine C_free (p) bind (C, name = 'free')
        import :: c_ptr
        type (c_ptr), value :: p
      end subroutine C_free
    end interface

  contains

    function Cfbm_output_on_device () result (return_value)

      ! .true. (device fire_output) unless the environment variable WRF_CFBM_HOST (everything CFBM on the host)
      ! or WRF_CFBM_HOST_OUTPUT (only the fire_output write on the host) is set (non-empty). Read once and cached.
      ! Built without OpenACC (neither WRF_OPENACC, defined by the WRF build, nor _OPENACC, defined by the
      ! compiler when it preprocesses with OpenACC on): .false., so that state_mod Handle_output runs.

      implicit none

      logical :: return_value

#if defined(WRF_OPENACC) || defined(_OPENACC)
      integer :: ll, ll2
      character (len = 8) :: v


      if (.not. out_dev_checked) then
        v = ' '
        ll = 0
        call get_environment_variable ('WRF_CFBM_HOST', v, length = ll)
        v = ' '
        ll2 = 0
        call get_environment_variable ('WRF_CFBM_HOST_OUTPUT', v, length = ll2)
        out_dev_selected = (ll == 0 .and. ll2 == 0)
        out_dev_checked = .true.
        if (out_dev_selected) then
          call Print_message ('CFBM: fire_output runs on the device (set WRF_CFBM_HOST_OUTPUT=1 for the host path)')
        else
          call Print_message ('CFBM: fire_output runs on the host (WRF_CFBM_HOST or WRF_CFBM_HOST_OUTPUT is set)')
        end if
      end if

      return_value = out_dev_selected
#else
      return_value = .false.
#endif

    end function Cfbm_output_on_device

    subroutine Handle_output_d (state, config_flags)

      ! device path of state_mod Handle_output (same test, same clock update)

      implicit none

      type (state_fire_t), intent (in out) :: state
      type (namelist_t), intent (in) :: config_flags


      if (state%datetime_now == state%datetime_next_output) then
        call Save_state_d (state)
        call state%datetime_next_output%Add_seconds (config_flags%interval_output)
      end if

    end subroutine Handle_output_d

    subroutine Save_state_d (st)

      ! device path of state_mod Save_state: same file, variables, order, attributes and values (see the module
      ! header for what differs)

      use netcdf, only : nf90_create, nf90_def_dim, nf90_def_var, nf90_put_att, nf90_enddef, nf90_put_var, &
          nf90_close, NF90_NETCDF4, NF90_FLOAT
#ifdef DM_PARALLEL
      use mpi
#endif

      implicit none

      type (state_fire_t), intent (in) :: st

      integer, parameter :: NV_MAX = 21
      character (len = 24) :: vname(NV_MAX)
      character (len = 80) :: vunits(NV_MAX), vlong(NV_MAX)
      logical :: has_units(NV_MAX)
      real, dimension(:, :), allocatable :: glob
      real, dimension(:, :), pointer, contiguous :: patch
      character (len = :), allocatable :: file_output
      integer :: rank, ierr, ncid, n, nv, nloc, ntot, k0
      integer :: dimids(2), varids(NV_MAX)
      integer :: ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe


      ifms = st%ifms
      ifme = st%ifme
      jfms = st%jfms
      jfme = st%jfme
      ifps = st%ifps
      ifpe = st%ifpe
      jfps = st%jfps
      jfpe = st%jfpe

#ifdef DM_PARALLEL
      call Mpi_comm_rank (st%cfbm_comm, rank, ierr)
      if (ierr /= MPI_SUCCESS) call Stop_simulation ('Problems with Mpi_comm_rank ')
#else
      rank = 0
#endif

        ! the variables of Save_state, in its order, with its names and attributes
      call Set_var (1, 'lats', 'degrees_north', 'fire-grid cell-center latitude')
      call Set_var (2, 'lons', 'degrees_east', 'fire-grid cell-center longitude')
      call Set_var (3, 'fgrnhfx', 'W m-2', 'ground fire sensible heat flux')
      call Set_var (4, 'fgrnqfx', 'W m-2', 'ground fire latent heat flux')
      call Set_var (5, 'fire_area', '1', 'fire-area fraction within cell')
      call Set_var (6, 'fuel_frac_burnt_dt', '1', 'fuel fraction burned during current fire timestep')
      call Set_var (7, 'fuel_frac', '1', 'remaining fuel fraction')
      call Set_var (8, 'emis_smoke', 'kg m-2', 'fire particulate emissions per cell area during current timestep')
      call Set_var (9, 'fire_t2', 'K', 'air temperature at 2 m')
      call Set_var (10, 'fire_q2', 'kg kg-1', 'water-vapor mixing ratio at 2 m (legacy variable name)')
      call Set_var (11, 'fire_psfc', 'Pa', 'surface air pressure')
      call Set_var (12, 'fire_rain', '', 'standalone accumulated precipitation; coupled-driver units unresolved')
      has_units(12) = .false.
      call Set_var (13, 'fz0', 'm', 'surface roughness length')
      call Set_var (14, 'fmc_g', 'kg kg-1', 'ground fuel moisture content')
      call Set_var (15, 'uf', 'm s-1', 'eastward wind used by fire spread')
      call Set_var (16, 'vf', 'm s-1', 'northward wind used by fire spread')
      call Set_var (17, 'zsf', 'm', 'fire-grid terrain height')
      call Set_var (18, 'lfn', 'm', 'signed level-set distance to fire perimeter')
      call Set_var (19, 'nfuel_cat', '1', 'fuel category identifier')
      nv = 19
      if (st%output_level > 0) then
        call Set_var (20, 'grad_norm_ls', '1', 'level-set gradient norm used during propagation')
        call Set_var (21, 'grad_norm_reinit', '1', 'level-set gradient norm used during reinitialization')
        nv = 21
      end if

        ! every field's patch -> one buffer on the device -> one copy to the host
      nloc = (ifpe - ifps + 1) * (jfpe - jfps + 1)
      ntot = nv * nloc
      if (ntot > buf_cap) then
        if (buf_cap > 0) then
          !$acc exit data delete(buf)
          call C_free (buf_ptr)
        end if
        buf_ptr = C_malloc (int (ntot, c_size_t) * int (storage_size (1.0) / 8, c_size_t))
        if (.not. c_associated (buf_ptr)) call Stop_simulation ('Save_state_d: allocation of the output buffer failed')
        call c_f_pointer (buf_ptr, buf, [ntot])
        !$acc enter data create(buf)
        buf_cap = ntot
      end if

      call Pack_real32_d (st%lats, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, buf, buf_cap, 0 * nloc)
      call Pack_real32_d (st%lons, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, buf, buf_cap, 1 * nloc)
      call Pack_real32_d (st%fgrnhfx, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, buf, buf_cap, 2 * nloc)
      call Pack_real32_d (st%fgrnqfx, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, buf, buf_cap, 3 * nloc)
      call Pack_real32_d (st%fire_area, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, buf, buf_cap, 4 * nloc)
      call Pack_real64_d (st%fuel_frac_burnt_dt, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, buf, buf_cap, 5 * nloc)
      call Pack_real64_d (st%fuel_frac, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, buf, buf_cap, 6 * nloc)
      call Pack_real32_d (st%emis_smoke, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, buf, buf_cap, 7 * nloc)
      call Pack_real32_d (st%fire_t2, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, buf, buf_cap, 8 * nloc)
      call Pack_real32_d (st%fire_q2, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, buf, buf_cap, 9 * nloc)
      call Pack_real32_d (st%fire_psfc, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, buf, buf_cap, 10 * nloc)
      call Pack_real32_d (st%fire_rain, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, buf, buf_cap, 11 * nloc)
      call Pack_real32_d (st%fz0, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, buf, buf_cap, 12 * nloc)
      call Pack_real32_d (st%fmc_g, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, buf, buf_cap, 13 * nloc)
      call Pack_real32_d (st%uf, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, buf, buf_cap, 14 * nloc)
      call Pack_real32_d (st%vf, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, buf, buf_cap, 15 * nloc)
      call Pack_real32_d (st%zsf, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, buf, buf_cap, 16 * nloc)
      call Pack_real32_d (st%lfn, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, buf, buf_cap, 17 * nloc)
      call Pack_real32_d (st%nfuel_cat, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, buf, buf_cap, 18 * nloc)
      if (nv == 21) then
        call Pack_real32_d (st%grad_norm_ls, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, buf, buf_cap, 19 * nloc)
        call Pack_real32_d (st%grad_norm_reinit, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, buf, buf_cap, 20 * nloc)
      end if
      !$acc wait(1)
      !$acc update host(buf(1:ntot))

        ! rank 0: one file, all definitions, one enddef
      file_output = 'fire_output_' // st%datetime_now%datetime // '.nc'
      if (rank == 0) then
        call Check_nc (nf90_create (trim (file_output), NF90_NETCDF4, ncid))
        call Check_nc (nf90_def_dim (ncid, NAME_DIM_X, st%nx, dimids(1)))
        call Check_nc (nf90_def_dim (ncid, NAME_DIM_Y, st%ny, dimids(2)))
        do n = 1, nv
          call Check_nc (nf90_def_var (ncid, trim (vname(n)), NF90_FLOAT, dimids, varids(n)))
          call Check_nc (nf90_put_att (ncid, varids(n), '_FillValue', NF90_FILL_FLOAT))
          if (has_units(n)) call Check_nc (nf90_put_att (ncid, varids(n), 'units', trim (vunits(n))))
          call Check_nc (nf90_put_att (ncid, varids(n), 'long_name', trim (vlong(n))))
        end do
        call Check_nc (nf90_enddef (ncid))
      end if

        ! per variable: gather to rank 0 (as Add_netcdf_var_mpi), rank 0 writes
      allocate (glob(st%nx, st%ny))
      do n = 1, nv
        k0 = (n - 1) * nloc
        patch(ifps:ifpe, jfps:jfpe) => buf(k0 + 1:k0 + nloc)
#ifdef DM_PARALLEL
        call Gather_var2d (st%cfbm_comm, st%nx, st%ny, ifps, ifpe, jfps, jfpe, patch, glob)
#else
        glob(:, :) = patch(:, :)
#endif
        if (rank == 0) call Check_nc (nf90_put_var (ncid, varids(n), glob))
      end do
      deallocate (glob)

      if (rank == 0) call Check_nc (nf90_close (ncid))

    contains

      subroutine Set_var (k, name, units, long_name)

        integer, intent (in) :: k
        character (len = *), intent (in) :: name, units, long_name


        vname(k) = name
        vunits(k) = units
        vlong(k) = long_name
        has_units(k) = .true.

      end subroutine Set_var

    end subroutine Save_state_d

    subroutine Check_nc (status)

      ! as netcdf_mod Check_status

      use netcdf, only : nf90_strerror, NF90_NOERR

      implicit none

      integer, intent (in) :: status


      if (status /= NF90_NOERR) call Stop_simulation (trim (nf90_strerror (status)))

    end subroutine Check_nc

    subroutine Pack_real32_d (a, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, pbuf, n, off)

      ! patch of a (memory bounds ifms:ifme, jfms:jfme) -> pbuf(off + 1 : off + patch size), i fastest

      implicit none

      integer, intent (in) :: ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, n, off
      real, dimension (ifms:ifme, jfms:jfme), intent (in) :: a
      real, dimension (n), intent (in out) :: pbuf

      integer :: i, j, ni


      ni = ifpe - ifps + 1
      !$acc parallel loop gang vector collapse(2) default(present) async(1)
      do j = jfps, jfpe
        do i = ifps, ifpe
          pbuf(off + (j - jfps) * ni + (i - ifps) + 1) = a(i, j)
        end do
      end do

    end subroutine Pack_real32_d

    subroutine Pack_real64_d (a, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, pbuf, n, off)

      ! as Pack_real32_d for a REAL64 field, with the conversion Save_state makes (real (a, REAL32))

      implicit none

      integer, intent (in) :: ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, n, off
      real (REAL64), dimension (ifms:ifme, jfms:jfme), intent (in) :: a
      real, dimension (n), intent (in out) :: pbuf

      integer :: i, j, ni


      ni = ifpe - ifps + 1
      !$acc parallel loop gang vector collapse(2) default(present) async(1)
      do j = jfps, jfpe
        do i = ifps, ifpe
          pbuf(off + (j - jfps) * ni + (i - ifps) + 1) = real (a(i, j), REAL32)
        end do
      end do

    end subroutine Pack_real64_d

  end module fire_output_d_mod
