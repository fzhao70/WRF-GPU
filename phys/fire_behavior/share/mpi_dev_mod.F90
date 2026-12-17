  module mpi_dev_mod

    ! phase 60 GPU port (stage 5b): device versions of the CFBM halo exchanges of mpi_mod
    ! (Do_halo_exchange, Do_halo_exchange_with_corners_real32) for the device level set and the device fire step.
    ! Same mechanism as this project's other device halos (external/RSL_LITE, hydro/MPP/mpp_land.F90):
    !   - persistent message buffers: host malloc (not managed under -gpu=mem:managed) + enter data create, so only
    !     the device copy is ever used; allocated once, grown only when a larger message is needed;
    !   - pack and unpack are async(1) device kernels over the same strips, in the same element order, as the host
    !     loops; the field array is never touched on the host;
    !   - device buffer addresses go to GPU-aware MPI through host_data use_device (MPICH_GPU_SUPPORT_ENABLED=1);
    !   - the same messages as the host routines (sizes, tags, neighbours, order of posting, two-phase corner fill);
    !   - !$acc wait(1) only before MPI reads the packed buffers; a strip is packed only when its neighbour exists, and
    !     with no neighbour at all (single rank) the routines return after MPI_Cart_shift without any work.
    ! Kept in a module of its own (not in mpi_mod) because mpi_mod is used by state_mod and namelist_mod, which frame/
    ! uses: an edit of mpi_mod rebuilds all of WRF.
    ! Selector: WRF_CFBM_HOST or WRF_CFBM_HOST_HALO (non-empty) -> !$acc wait(1) and the unchanged host exchange.

    use, intrinsic :: iso_c_binding, only : c_ptr, c_size_t, c_f_pointer, c_associated
    use mpi_mod, only : topology_dim_order, Do_halo_exchange, Do_halo_exchange_with_corners
    use stderrout_mod, only : Print_message, Stop_simulation

    implicit none

    private

    public :: Cfbm_halo_on_device, Do_halo_exchange_d, Do_halo_exchange_with_corners_d

    logical, save :: halo_dev_checked = .false., halo_dev_selected = .true.

      ! persistent message buffers (capacity hb_cap elements each): send right/left/up/down, receive left/right/down/up
    integer, save :: hb_cap = 0
    type (c_ptr), dimension(8), save :: hb_p
    real, pointer, contiguous, save :: hb_sr(:) => null (), hb_sl(:) => null (), hb_su(:) => null (), hb_sd(:) => null ()
    real, pointer, contiguous, save :: hb_rl(:) => null (), hb_rr(:) => null (), hb_rd(:) => null (), hb_ru(:) => null ()

    interface
      type (c_ptr) function Hb_c_malloc (n) bind (C, name = 'malloc')
        import :: c_ptr, c_size_t
        integer (c_size_t), value :: n
      end function Hb_c_malloc
      subroutine Hb_c_free (p) bind (C, name = 'free')
        import :: c_ptr
        type (c_ptr), value :: p
      end subroutine Hb_c_free
    end interface

  contains

    function Cfbm_halo_on_device () result (return_value)

      ! .true. (device halo exchanges) unless the environment variable WRF_CFBM_HOST (everything CFBM on the host)
      ! or WRF_CFBM_HOST_HALO (only the halo exchanges of the device path on the host) is set (non-empty).
      ! Read once and cached.
      ! Built without OpenACC (neither WRF_OPENACC, defined by the WRF build, nor _OPENACC, defined by the
      ! compiler when it preprocesses with OpenACC on): .false., so that the upstream host routines run.

      implicit none

      logical :: return_value

#if defined(WRF_OPENACC) || defined(_OPENACC)
      integer :: ll, ll2
      character (len = 8) :: v


      if (.not. halo_dev_checked) then
        v = ' '
        ll = 0
        call get_environment_variable ('WRF_CFBM_HOST', v, length = ll)
        v = ' '
        ll2 = 0
        call get_environment_variable ('WRF_CFBM_HOST_HALO', v, length = ll2)
        halo_dev_selected = (ll == 0 .and. ll2 == 0)
        halo_dev_checked = .true.
        if (halo_dev_selected) then
          call Print_message ('CFBM: halo exchange runs on the device (set WRF_CFBM_HOST_HALO=1 for the host path)')
        else
          call Print_message ('CFBM: halo exchange runs on the host (WRF_CFBM_HOST or WRF_CFBM_HOST_HALO is set)')
        end if
      end if

      return_value = halo_dev_selected
#else
      return_value = .false.
#endif

    end function Cfbm_halo_on_device

    subroutine Halo_buffers_ensure (n)

      ! grow-only persistent device message buffers

      implicit none

      integer, intent (in) :: n

      integer :: k, ncap


      if (n <= hb_cap) return

      if (hb_cap > 0) then
          ! unpack kernels of an earlier exchange may still read the old buffers
        !$acc wait(1)
        !$acc exit data delete(hb_sr, hb_sl, hb_su, hb_sd, hb_rl, hb_rr, hb_rd, hb_ru)
        do k = 1, 8
          call Hb_c_free (hb_p(k))
        end do
      end if

      ncap = max (n, 4096)
      do k = 1, 8
        hb_p(k) = Hb_c_malloc (int (ncap, c_size_t) * int (storage_size (1.0) / 8, c_size_t))
        if (.not. c_associated (hb_p(k))) call Stop_simulation ('Halo_buffers_ensure: malloc failed for the device halo buffers')
      end do
      call c_f_pointer (hb_p(1), hb_sr, [ncap])
      call c_f_pointer (hb_p(2), hb_sl, [ncap])
      call c_f_pointer (hb_p(3), hb_su, [ncap])
      call c_f_pointer (hb_p(4), hb_sd, [ncap])
      call c_f_pointer (hb_p(5), hb_rl, [ncap])
      call c_f_pointer (hb_p(6), hb_rr, [ncap])
      call c_f_pointer (hb_p(7), hb_rd, [ncap])
      call c_f_pointer (hb_p(8), hb_ru, [ncap])
      !$acc enter data create(hb_sr, hb_sl, hb_su, hb_sd, hb_rl, hb_rr, hb_rd, hb_ru)
      hb_cap = ncap

    end subroutine Halo_buffers_ensure

    subroutine Halo_pack_d (ims, ime, jms, jme, i1, i2, j1, j2, patch, n, buf)

      ! buf(k) = patch(i, j), j = j1..j2 outer, i = i1..i2 inner, k = 1, 2, ... (the order of the host pack loops)

      implicit none

      integer, intent (in) :: ims, ime, jms, jme, i1, i2, j1, j2, n
      real, dimension(ims:ime, jms:jme), intent (in) :: patch
      real, dimension(n), intent (in out) :: buf

      integer :: i, j, ni


      ni = i2 - i1 + 1
      !$acc parallel loop gang vector collapse(2) default(present) async(1)
      do j = j1, j2
        do i = i1, i2
          buf((j - j1) * ni + (i - i1) + 1) = patch(i, j)
        end do
      end do

    end subroutine Halo_pack_d

    subroutine Halo_unpack_d (ims, ime, jms, jme, i1, i2, j1, j2, patch, n, buf)

      ! patch(i, j) = buf(k), j = j1..j2 outer, i = i1..i2 inner, k = 1, 2, ... (the order of the host unpack loops)

      implicit none

      integer, intent (in) :: ims, ime, jms, jme, i1, i2, j1, j2, n
      real, dimension(ims:ime, jms:jme), intent (in out) :: patch
      real, dimension(n), intent (in) :: buf

      integer :: i, j, ni


      ni = i2 - i1 + 1
      !$acc parallel loop gang vector collapse(2) default(present) async(1)
      do j = j1, j2
        do i = i1, i2
          patch(i, j) = buf((j - j1) * ni + (i - i1) + 1)
        end do
      end do

    end subroutine Halo_unpack_d

    subroutine Do_halo_exchange_d (patch, ims, ime, jms, jme, ips, ipe, jps, jpe, nghost, cart_comm)

      ! device version of mpi_mod Do_halo_exchange (no corners): same arguments, same messages

#ifdef DM_PARALLEL
      use mpi
#endif

      implicit none

      integer, intent (in) :: cart_comm, ims, ime, jms, jme, ips, ipe, jps, jpe, nghost
      real, dimension(ims:ime, jms:jme), intent (in out) :: patch

#ifdef DM_PARALLEL
      integer :: ierr, nbr_left, nbr_right, nbr_up, nbr_down, tag_base, nx, ny, dim_x, dim_y
      integer, dimension(8) :: reqs


      if (.not. Cfbm_halo_on_device ()) then
        !$acc wait(1)
        call Do_halo_exchange (patch, ims, ime, jms, jme, ips, ipe, jps, jpe, nghost, cart_comm)
        return
      end if

      nx = ipe - ips + 1
      ny = jpe - jps + 1
      tag_base = 1000

      if (topology_dim_order == 0) then
        dim_x = 0
        dim_y = 1
      else
        dim_x = 1
        dim_y = 0
      end if
      call MPI_Cart_shift (cart_comm, dim_x, 1, nbr_left, nbr_right, ierr)
      call MPI_Cart_shift (cart_comm, dim_y, 1, nbr_down, nbr_up, ierr)

        ! no neighbour: the host routine sends and receives nothing and leaves patch unchanged
      if (nbr_left == MPI_PROC_NULL .and. nbr_right == MPI_PROC_NULL .and. &
          nbr_down == MPI_PROC_NULL .and. nbr_up == MPI_PROC_NULL) return

      call Halo_buffers_ensure (max (ny * nghost, nx * nghost))

        ! Pack (only strips that are sent)
      if (nbr_right /= MPI_PROC_NULL) call Halo_pack_d (ims, ime, jms, jme, ipe - nghost + 1, ipe, jps, jpe, &
          patch, ny * nghost, hb_sr)
      if (nbr_left /= MPI_PROC_NULL) call Halo_pack_d (ims, ime, jms, jme, ips, ips + nghost - 1, jps, jpe, &
          patch, ny * nghost, hb_sl)
      if (nbr_up /= MPI_PROC_NULL) call Halo_pack_d (ims, ime, jms, jme, ips, ipe, jpe - nghost + 1, jpe, &
          patch, nx * nghost, hb_su)
      if (nbr_down /= MPI_PROC_NULL) call Halo_pack_d (ims, ime, jms, jme, ips, ipe, jps, jps + nghost - 1, &
          patch, nx * nghost, hb_sd)

        ! MPI reads the packed buffers; this wait also completes every earlier unpack of the receive buffers
      !$acc wait(1)

      !$acc host_data use_device(hb_sr, hb_sl, hb_su, hb_sd, hb_rl, hb_rr, hb_rd, hb_ru)
        ! Send RIGHT, receive LEFT
      call MPI_Irecv (hb_rl, ny * nghost, MPI_REAL, nbr_left, tag_base + 0, cart_comm, reqs(1), ierr)
      call MPI_Isend (hb_sr, ny * nghost, MPI_REAL, nbr_right, tag_base + 0, cart_comm, reqs(2), ierr)
        ! Send LEFT, receive RIGHT
      call MPI_Irecv (hb_rr, ny * nghost, MPI_REAL, nbr_right, tag_base + 1, cart_comm, reqs(3), ierr)
      call MPI_Isend (hb_sl, ny * nghost, MPI_REAL, nbr_left, tag_base + 1, cart_comm, reqs(4), ierr)
        ! Send UP, receive DOWN
      call MPI_Irecv (hb_rd, nx * nghost, MPI_REAL, nbr_down, tag_base + 2, cart_comm, reqs(5), ierr)
      call MPI_Isend (hb_su, nx * nghost, MPI_REAL, nbr_up, tag_base + 2, cart_comm, reqs(6), ierr)
        ! Send DOWN, receive UP
      call MPI_Irecv (hb_ru, nx * nghost, MPI_REAL, nbr_up, tag_base + 3, cart_comm, reqs(7), ierr)
      call MPI_Isend (hb_sd, nx * nghost, MPI_REAL, nbr_down, tag_base + 3, cart_comm, reqs(8), ierr)
      !$acc end host_data

      call MPI_Waitall (8, reqs, MPI_STATUSES_IGNORE, ierr)

        ! Unpack ghost zones (async(1); ordered before the next kernel on queue 1)
      if (nbr_left /= MPI_PROC_NULL) call Halo_unpack_d (ims, ime, jms, jme, ips - nghost, ips - 1, jps, jpe, &
          patch, ny * nghost, hb_rl)
      if (nbr_right /= MPI_PROC_NULL) call Halo_unpack_d (ims, ime, jms, jme, ipe + 1, ipe + nghost, jps, jpe, &
          patch, ny * nghost, hb_rr)
      if (nbr_up /= MPI_PROC_NULL) call Halo_unpack_d (ims, ime, jms, jme, ips, ipe, jpe + 1, jpe + nghost, &
          patch, nx * nghost, hb_ru)
      if (nbr_down /= MPI_PROC_NULL) call Halo_unpack_d (ims, ime, jms, jme, ips, ipe, jps - nghost, jps - 1, &
          patch, nx * nghost, hb_rd)
#endif

    end subroutine Do_halo_exchange_d

    subroutine Do_halo_exchange_with_corners_d (patch, ims, ime, jms, jme, ips, ipe, jps, jpe, nghost, cart_comm)

      ! device version of mpi_mod Do_halo_exchange_with_corners_real32: same arguments, same messages,
      ! x exchange first, then the y exchange of rows that include the x halos (corners)

#ifdef DM_PARALLEL
      use mpi
#endif

      implicit none

      integer, intent (in) :: cart_comm, ims, ime, jms, jme, ips, ipe, jps, jpe, nghost
      real, dimension(ims:ime, jms:jme), intent (in out) :: patch

#ifdef DM_PARALLEL
      integer :: ierr, nbr_left, nbr_right, nbr_up, nbr_down, tag_base, nx, ny, dim_x, dim_y, nyb
      integer, dimension(8) :: reqs


      if (.not. Cfbm_halo_on_device ()) then
        !$acc wait(1)
        call Do_halo_exchange_with_corners (patch, ims, ime, jms, jme, ips, ipe, jps, jpe, nghost, cart_comm)
        return
      end if

      nx = ipe - ips + 1
      ny = jpe - jps + 1
      tag_base = 1000

      if (topology_dim_order == 0) then
        dim_x = 0
        dim_y = 1
      else
        dim_x = 1
        dim_y = 0
      end if
      call MPI_Cart_shift (cart_comm, dim_x, 1, nbr_left, nbr_right, ierr)
      call MPI_Cart_shift (cart_comm, dim_y, 1, nbr_down, nbr_up, ierr)

      nyb = (nx + 2 * nghost) * nghost

        ! Halo exchange in X direction (no x neighbour: nothing sent, received or unpacked)
      if (nbr_left /= MPI_PROC_NULL .or. nbr_right /= MPI_PROC_NULL) then
        call Halo_buffers_ensure (max (ny * nghost, nyb))
        if (nbr_right /= MPI_PROC_NULL) call Halo_pack_d (ims, ime, jms, jme, ipe - nghost + 1, ipe, jps, jpe, &
            patch, ny * nghost, hb_sr)
        if (nbr_left /= MPI_PROC_NULL) call Halo_pack_d (ims, ime, jms, jme, ips, ips + nghost - 1, jps, jpe, &
            patch, ny * nghost, hb_sl)
        !$acc wait(1)
        !$acc host_data use_device(hb_sr, hb_sl, hb_rl, hb_rr)
        call MPI_Irecv (hb_rl, ny * nghost, MPI_REAL, nbr_left, tag_base + 0, cart_comm, reqs(1), ierr)
        call MPI_Isend (hb_sr, ny * nghost, MPI_REAL, nbr_right, tag_base + 0, cart_comm, reqs(2), ierr)
        call MPI_Irecv (hb_rr, ny * nghost, MPI_REAL, nbr_right, tag_base + 1, cart_comm, reqs(3), ierr)
        call MPI_Isend (hb_sl, ny * nghost, MPI_REAL, nbr_left, tag_base + 1, cart_comm, reqs(4), ierr)
        !$acc end host_data
        call MPI_Waitall (4, reqs, MPI_STATUSES_IGNORE, ierr)
        if (nbr_left /= MPI_PROC_NULL) call Halo_unpack_d (ims, ime, jms, jme, ips - nghost, ips - 1, jps, jpe, &
            patch, ny * nghost, hb_rl)
        if (nbr_right /= MPI_PROC_NULL) call Halo_unpack_d (ims, ime, jms, jme, ipe + 1, ipe + nghost, jps, jpe, &
            patch, ny * nghost, hb_rr)
      end if

        ! Exchange in Y direction (including halos in X direction); the packs follow the x unpack on queue 1
      if (nbr_down /= MPI_PROC_NULL .or. nbr_up /= MPI_PROC_NULL) then
        call Halo_buffers_ensure (max (ny * nghost, nyb))
        if (nbr_up /= MPI_PROC_NULL) call Halo_pack_d (ims, ime, jms, jme, ips - nghost, ipe + nghost, &
            jpe - nghost + 1, jpe, patch, nyb, hb_su)
        if (nbr_down /= MPI_PROC_NULL) call Halo_pack_d (ims, ime, jms, jme, ips - nghost, ipe + nghost, &
            jps, jps + nghost - 1, patch, nyb, hb_sd)
        !$acc wait(1)
        !$acc host_data use_device(hb_su, hb_sd, hb_rd, hb_ru)
        call MPI_Irecv (hb_rd, nyb, MPI_REAL, nbr_down, tag_base + 2, cart_comm, reqs(1), ierr)
        call MPI_Isend (hb_su, nyb, MPI_REAL, nbr_up, tag_base + 2, cart_comm, reqs(2), ierr)
        call MPI_Irecv (hb_ru, nyb, MPI_REAL, nbr_up, tag_base + 3, cart_comm, reqs(3), ierr)
        call MPI_Isend (hb_sd, nyb, MPI_REAL, nbr_down, tag_base + 3, cart_comm, reqs(4), ierr)
        !$acc end host_data
        call MPI_Waitall (4, reqs, MPI_STATUSES_IGNORE, ierr)
        if (nbr_down /= MPI_PROC_NULL) call Halo_unpack_d (ims, ime, jms, jme, ips - nghost, ipe + nghost, &
            jps - nghost, jps - 1, patch, nyb, hb_rd)
        if (nbr_up /= MPI_PROC_NULL) call Halo_unpack_d (ims, ime, jms, jme, ips - nghost, ipe + nghost, &
            jpe + 1, jpe + nghost, patch, nyb, hb_ru)
      end if
#endif

    end subroutine Do_halo_exchange_with_corners_d

  end module mpi_dev_mod
