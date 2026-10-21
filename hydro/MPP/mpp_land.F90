!#### This is a module for parallel Land model.
MODULE MODULE_MPP_LAND

   use MODULE_CPL_LAND
   use mpi
   use iso_fortran_env, only: int64
   use iso_c_binding, only: c_ptr, c_size_t, c_f_pointer, c_associated

   IMPLICIT NONE
   !integer, public :: HYDRO_COMM_WORLD ! communicator for WRF-Hydro - moved to MODULE_CPL_LAND
   integer, public :: left_id,right_id,up_id,down_id,my_id
   integer, public :: left_right_np,up_down_np ! define total process in two dimensions.
   integer, public :: left_right_p ,up_down_p ! the position of the current process in the logical topography.
   integer, public :: IO_id   ! the number for IO. (Last processor for IO)
   integer, public :: global_nx, global_ny, local_nx,local_ny
   integer, public :: global_rt_nx, global_rt_ny
   integer, public :: local_rt_nx,local_rt_ny,rt_AGGFACTRT
   integer, public :: numprocs   ! total process, get by MPI initialization.
   integer :: local_startx, local_starty
   integer :: local_startx_rt, local_starty_rt, local_endx_rt, local_endy_rt

   integer mpp_status(MPI_STATUS_SIZE)

   integer  overlap_n
   integer, allocatable, DIMENSION(:), public :: local_nx_size,local_ny_size
   integer, allocatable, DIMENSION(:), public :: local_rt_nx_size,local_rt_ny_size
   integer, allocatable, DIMENSION(:), public :: startx,starty
   integer, allocatable, DIMENSION(:), public :: mpp_nlinks

   !dwj offset vectors and size vectors for scatterv and gatherv
   integer, allocatable, dimension(:), public :: offset_vectors, offset_vectors_rt
   integer, allocatable, dimension(:), public :: size_vectors, size_vectors_rt

   ! phase 49 (HYDRT): GPU routing path switch and device halo buffers.
   logical, private, save :: hydro_gpu_checked = .false.
   logical, private, save :: hydro_gpu_flag = .false.
   ! phase 49 (FIX49): coalesced device halo messages. Buffers = host malloc (not managed) + acc enter data
   ! create: kernels and GPU-aware MPI use only the device copy. Two views (real*8, real) of each buffer.
   type(c_ptr), private, save :: hdvb_p(4)
   integer, private, save :: hdvb_cap = 0
   real*8, pointer, contiguous, private :: hdvb_s1_8(:) => null(), hdvb_s2_8(:) => null()
   real*8, pointer, contiguous, private :: hdvb_r1_8(:) => null(), hdvb_r2_8(:) => null()
   real,   pointer, contiguous, private :: hdvb_s1_4(:) => null(), hdvb_s2_4(:) => null()
   real,   pointer, contiguous, private :: hdvb_r1_4(:) => null(), hdvb_r2_4(:) => null()
   real,   allocatable, dimension(:), private :: hdv_int_tmp
   ! placeholders for unused MPP_LAND_COM_GRP_DEV slots (size 1, managed; allocated by hydro_gpu_enabled)
   real,    allocatable, dimension(:), public :: hdv_nil4
   real*8,  allocatable, dimension(:), public :: hdv_nil8
   integer, allocatable, dimension(:), public :: hdv_nili
   private :: c_ptr, c_size_t, c_f_pointer, c_associated

   interface
      type(c_ptr) function hdv_c_malloc(n) bind(C, name='malloc')
         import :: c_ptr, c_size_t
         integer(c_size_t), value :: n
      end function hdv_c_malloc
      subroutine hdv_c_free(p) bind(C, name='free')
         import :: c_ptr
         type(c_ptr), value :: p
      end subroutine hdv_c_free
   end interface
   private :: hdv_c_malloc, hdv_c_free

   interface check_land
      module procedure check_landreal1
      module procedure check_landreal1d
      module procedure check_landreal2d
      module procedure check_landreal3d
   end interface

   interface write_io_land
      module procedure write_io_real3d
   end interface

   interface mpp_land_bcast
      module procedure mpp_land_bcast_real2
      module procedure mpp_land_bcast_real_1d
      module procedure mpp_land_bcast_real8_1d
      module procedure mpp_land_bcast_real1
      module procedure mpp_land_bcast_real1_double
      module procedure mpp_land_bcast_char1d
      module procedure mpp_land_bcast_char1
      module procedure mpp_land_bcast_int1
      module procedure mpp_land_bcast_int1d
      module procedure mpp_land_bcast_int2d
      module procedure mpp_land_bcast_logical
   end interface

contains

   subroutine LOG_MAP2d()
      implicit none
      integer :: ndim, ierr
      integer, dimension(0:1) :: dims, coords

      logical cyclic(0:1), reorder
      data cyclic/.false.,.false./  ! not cyclic
      data reorder/.false./

      call MPI_Comm_rank( HYDRO_COMM_WORLD, my_id, ierr )
      call MPI_Comm_size( HYDRO_COMM_WORLD, numprocs, ierr )

      call getNX_NY(numprocs, left_right_np,up_down_np)
      if(my_id.eq.IO_id) then
#ifdef HYDRO_D
         write(6,*) ""
         write(6,*) "total process:",numprocs
         write(6,*) "left_right_np =", left_right_np,&
            "up_down_np=",up_down_np
#endif
      end if

!   ### get the row and column of the current process in the logical topography.
!   ### left --> right, 0 -->left_right_np -1
!   ### up --> down, 0 --> up_down_np -1
      left_right_p = mod(my_id , left_right_np)
      up_down_p = my_id / left_right_np

!   ### get the neighbors.  -1 means no neighbor.
      down_id = my_id - left_right_np
      up_id =   my_id + left_right_np
      if( up_down_p .eq. 0) down_id = -1
      if( up_down_p .eq. (up_down_np-1) ) up_id = -1

      left_id = my_id - 1
      right_id = my_id + 1
      if( left_right_p .eq. 0) left_id = -1
      if( left_right_p .eq. (left_right_np-1) ) right_id =-1

!    ### the IO node is the last processor.
!yw        IO_id = numprocs - 1
      IO_id = 0

! print the information for debug.

! BF  setup virtual cartesian grid topology
      ndim = 2

      dims(0) = up_down_np      ! rows
      dims(1) = left_right_np   ! columns
!
      call MPI_Cart_create(HYDRO_COMM_WORLD, ndim, dims, &
         cyclic, reorder, cartGridComm, ierr)

      call MPI_Cart_get(cartGridComm, 2, dims, cyclic, coords, ierr)

      p_up_down = coords(0)
      p_left_right = coords(1)
      np_up_down = up_down_np
      np_left_right = left_right_np

   end  subroutine log_map2d

   subroutine MPP_LAND_INIT(in_global_nx,in_global_ny)
!    ### initialize the land model logically based on the two D method.
!    ### Call this function directly if it is nested with WRF.
      implicit none
      integer, optional :: in_global_nx, in_global_ny
      integer :: ierr, provided
      logical mpi_inited

      if (present(in_global_nx) .and. present(in_global_ny)) then
         global_nx = in_global_nx
         global_ny = in_global_ny
      end if

      call MPI_Initialized( mpi_inited, ierr )
      if ( .not. mpi_inited ) then
         call MPI_Init_thread( MPI_THREAD_FUNNELED, provided, ierr )
         if (ierr /= MPI_SUCCESS) call fatal_error_stop("MPI Error: MPI_Init failed")
         call MPI_Comm_dup(MPI_COMM_WORLD, HYDRO_COMM_WORLD, ierr)
         if (ierr /= MPI_SUCCESS) call fatal_error_stop("MPI Error: MPI_Comm_dup failed")
      endif

      call MPI_Comm_rank( HYDRO_COMM_WORLD, my_id, ierr )
      call MPI_Comm_size( HYDRO_COMM_WORLD, numprocs, ierr )
      if (ierr /= MPI_SUCCESS) call fatal_error_stop("MPI Error: MPI_Comm_rank and/or MPI_Comm_size failed")

      !     create 2d logical mapping of the CPU.
      call log_map2d()
   end   subroutine MPP_LAND_INIT


   subroutine MPP_LAND_PAR_INI(over_lap,in_global_nx,in_global_ny,AGGFACTRT)
      integer in_global_nx,in_global_ny, AGGFACTRT
      integer :: over_lap   ! the overlaped grid number. (default is 1)
      integer :: i

      global_nx = in_global_nx
      global_ny = in_global_ny
      rt_AGGFACTRT = AGGFACTRT
      global_rt_nx = in_global_nx*AGGFACTRT
      global_rt_ny = in_global_ny *AGGFACTRT
      !overlap_n = 1
!ywold        local_nx = global_nx / left_right_np
!ywold        if(left_right_p .eq. (left_right_np-1) ) then
!ywold              local_nx = global_nx   &
!ywold                    -int(global_nx/left_right_np)*(left_right_np-1)
!ywold        end if
!ywold        local_ny = global_ny / up_down_np
!ywold        if(  up_down_p .eq. (up_down_np-1) ) then
!ywold           local_ny = global_ny  &
!ywold                 -int(global_ny/up_down_np)*(up_down_np -1)
!ywold       end if

      local_nx = int(global_nx / left_right_np)
      !if(global_nx .ne. (local_nx*left_right_np) ) then
      if(mod(global_nx, left_right_np) .ne. 0) then
         do i = 1, mod(global_nx, left_right_np)
            if(left_right_p .eq. i ) then
               local_nx = local_nx + 1
            end if
         end do
      end if

      local_ny = int(global_ny / up_down_np)
      !if(global_ny .ne. (local_ny * up_down_np) ) then
      if(mod(global_ny,up_down_np) .ne. 0 ) then
         do i = 1, mod(global_ny,up_down_np)
            if( up_down_p .eq. i) then
               local_ny = local_ny + 1
            end if
         end do
      end if

      local_rt_nx=local_nx*AGGFACTRT+2
      local_rt_ny=local_ny*AGGFACTRT+2
      if(left_id.lt.0) local_rt_nx = local_rt_nx -1
      if(right_id.lt.0) local_rt_nx = local_rt_nx -1
      if(up_id.lt.0) local_rt_ny = local_rt_ny -1
      if(down_id.lt.0) local_rt_ny = local_rt_ny -1

      call get_local_size(local_nx, local_ny,local_rt_nx,local_rt_ny)
      call calculate_start_p()
      call calculate_offset_vectors()

      in_global_nx = local_nx
      in_global_ny = local_ny
#ifdef HYDRO_D
      write(6,*) "my_id=",my_id,"global_rt_nx=",global_rt_nx
      write(6,*) "my_id=",my_id,"global_rt_nx=",global_rt_ny
      write(6,*) "my_id=",my_id,"global_nx=",global_nx
      write(6,*) "my_id=",my_id,"global_nx=",global_ny
#endif
   end  subroutine MPP_LAND_PAR_INI

   subroutine MPP_LAND_LR_COM(in_out_data,NX,NY,flag)
!   ### Communicate message on left right direction.
      integer NX,NY
      real in_out_data(nx,ny),data_r(2,ny)
      integer count,size,tag,  ierr
      integer flag   ! 99 replace the boundary, else get the sum.

      if(flag .eq. 99) then ! replace the data
         if(right_id .ge. 0) then  !   ### send to right first.
            tag = 11
            size = ny
            call MPI_Send(in_out_data(nx-1,:),size,MPI_REAL,   &
               right_id,tag,HYDRO_COMM_WORLD,ierr)
         end if
         if(left_id .ge. 0) then !   receive from left
            tag = 11
            size = ny
            call MPI_Recv(in_out_data(1,:),size,MPI_REAL,  &
               left_id,tag,HYDRO_COMM_WORLD,mpp_status,ierr)
         endif

         if(left_id .ge. 0 ) then !   ### send to left second.
            size = ny
            tag = 21
            call MPI_Send(in_out_data(2,:),size,MPI_REAL,   &
               left_id,tag,HYDRO_COMM_WORLD,ierr)
         endif
         if(right_id .ge. 0) then !   receive from  right
            tag = 21
            size = ny
            call MPI_Recv(in_out_data(nx,:),size,MPI_REAL,&
               right_id,tag,HYDRO_COMM_WORLD, mpp_status,ierr)
         endif

      else   ! get the sum

         if(right_id .ge. 0) then !   ### send to right first.
            tag = 11
            size = 2*ny
            call MPI_Send(in_out_data(nx-1:nx,:),size,MPI_REAL,   &
               right_id,tag,HYDRO_COMM_WORLD,ierr)
         end if
         if(left_id .ge. 0) then !   receive from left
            tag = 11
            size = 2*ny
            call MPI_Recv(data_r,size,MPI_REAL,left_id,tag, &
               HYDRO_COMM_WORLD,mpp_status,ierr)
            in_out_data(1,:) = in_out_data(1,:) + data_r(1,:)
            in_out_data(2,:) = in_out_data(2,:) + data_r(2,:)
         endif

         if(left_id .ge. 0 ) then !   ### send to left second.
            size = 2*ny
            tag = 21
            call MPI_Send(in_out_data(1:2,:),size,MPI_REAL,   &
               left_id,tag,HYDRO_COMM_WORLD,ierr)
         endif
         if(right_id .ge. 0) then !   receive from  right
            tag = 21
            size = 2*ny
            call MPI_Recv(in_out_data(nx-1:nx,:),size,MPI_REAL,&
               right_id,tag,HYDRO_COMM_WORLD, mpp_status,ierr)
         endif
      endif   ! end if black for flag.

   end subroutine MPP_LAND_LR_COM

   subroutine MPP_LAND_LR_COM8(in_out_data,NX,NY,flag)
!   ### Communicate message on left right direction.
      integer NX,NY
      real*8 in_out_data(nx,ny),data_r(2,ny)
      integer count,size,tag,  ierr
      integer flag   ! 99 replace the boundary, else get the sum.

      if(flag .eq. 99) then ! replace the data
         if(right_id .ge. 0) then  !   ### send to right first.
            tag = 11
            size = ny
            call MPI_Send(in_out_data(nx-1,:),size,MPI_DOUBLE_PRECISION,   &
               right_id,tag,HYDRO_COMM_WORLD,ierr)
         end if
         if(left_id .ge. 0) then !   receive from left
            tag = 11
            size = ny
            call MPI_Recv(in_out_data(1,:),size,MPI_DOUBLE_PRECISION,  &
               left_id,tag,HYDRO_COMM_WORLD,mpp_status,ierr)
         endif

         if(left_id .ge. 0 ) then !   ### send to left second.
            size = ny
            tag = 21
            call MPI_Send(in_out_data(2,:),size,MPI_DOUBLE_PRECISION,   &
               left_id,tag,HYDRO_COMM_WORLD,ierr)
         endif
         if(right_id .ge. 0) then !   receive from  right
            tag = 21
            size = ny
            call MPI_Recv(in_out_data(nx,:),size,MPI_DOUBLE_PRECISION,&
               right_id,tag,HYDRO_COMM_WORLD, mpp_status,ierr)
         endif

      else   ! get the sum

         if(right_id .ge. 0) then !   ### send to right first.
            tag = 11
            size = 2*ny
            call MPI_Send(in_out_data(nx-1:nx,:),size,MPI_DOUBLE_PRECISION,   &
               right_id,tag,HYDRO_COMM_WORLD,ierr)
         end if
         if(left_id .ge. 0) then !   receive from left
            tag = 11
            size = 2*ny
            call MPI_Recv(data_r,size,MPI_DOUBLE_PRECISION,left_id,tag, &
               HYDRO_COMM_WORLD,mpp_status,ierr)
            in_out_data(1,:) = in_out_data(1,:) + data_r(1,:)
            in_out_data(2,:) = in_out_data(2,:) + data_r(2,:)
         endif

         if(left_id .ge. 0 ) then !   ### send to left second.
            size = 2*ny
            tag = 21
            call MPI_Send(in_out_data(1:2,:),size,MPI_DOUBLE_PRECISION,   &
               left_id,tag,HYDRO_COMM_WORLD,ierr)
         endif
         if(right_id .ge. 0) then !   receive from  right
            tag = 21
            size = 2*ny
            call MPI_Recv(in_out_data(nx-1:nx,:),size,MPI_DOUBLE_PRECISION,&
               right_id,tag,HYDRO_COMM_WORLD, mpp_status,ierr)
         endif
      endif   ! end if black for flag.

   end subroutine MPP_LAND_LR_COM8


   subroutine get_local_size(local_nx, local_ny,rt_nx,rt_ny)
      integer local_nx, local_ny, rt_nx,rt_ny
      integer i,status,ierr, tag
      integer tmp_nx,tmp_ny
!   ### if it is IO node, get the local_size of the x and y direction
!   ### for all other tasks.
      integer s_r(2)

!   if(my_id .eq. IO_id) then
      if(.not. allocated(local_nx_size) ) allocate(local_nx_size(numprocs),stat = status)
      if(.not. allocated(local_ny_size) ) allocate(local_ny_size(numprocs),stat = status)
      if(.not. allocated(local_rt_nx_size) ) allocate(local_rt_nx_size(numprocs),stat = status)
      if(.not. allocated(local_rt_ny_size) ) allocate(local_rt_ny_size(numprocs),stat = status)
!   end if

      if(my_id .eq. IO_id) then
         do i = 0, numprocs - 1
            if(i .ne. my_id) then
               !block receive  from other node.
               tag = 1
               call MPI_Recv(s_r,2,MPI_INTEGER,i, &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)
               local_nx_size(i+1) = s_r(1)
               local_ny_size(i+1) = s_r(2)
            else
               local_nx_size(i+1) = local_nx
               local_ny_size(i+1) = local_ny
            end if
         end do
      else
         tag =  1
         s_r(1) = local_nx
         s_r(2) = local_ny
         call MPI_Send(s_r,2,MPI_INTEGER, IO_id,     &
            tag,HYDRO_COMM_WORLD,ierr)
      end if


      if(my_id .eq. IO_id) then
         do i = 0, numprocs - 1
            if(i .ne. my_id) then
               !block receive  from other node.
               tag = 2
               call MPI_Recv(s_r,2,MPI_INTEGER,i, &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)
               local_rt_nx_size(i+1) = s_r(1)
               local_rt_ny_size(i+1) = s_r(2)
            else
               local_rt_nx_size(i+1) = rt_nx
               local_rt_ny_size(i+1) = rt_ny
            end if
         end do
      else
         tag =  2
         s_r(1) = rt_nx
         s_r(2) = rt_ny
         call MPI_Send(s_r,2,MPI_INTEGER, IO_id,     &
            tag,HYDRO_COMM_WORLD,ierr)
      end if

   end  subroutine get_local_size


   subroutine MPP_LAND_UB_COM(in_out_data,NX,NY,flag)
!   ### Communicate message on up down direction.
      integer NX,NY
      real in_out_data(nx,ny),data_r(nx,2)
      integer count,size,tag, status, ierr
      integer flag  ! 99 replace the boundary , else get the sum of the boundary


      if(flag .eq. 99) then  ! replace the boundary data.

         if(up_id .ge. 0 ) then !   ### send to up first.
            tag = 31
            size = nx
            call MPI_Send(in_out_data(:,ny-1),size,MPI_REAL,   &
               up_id,tag,HYDRO_COMM_WORLD,ierr)
         endif
         if(down_id .ge. 0 ) then !   receive from down
            tag = 31
            size = nx
            call MPI_Recv(in_out_data(:,1),size,MPI_REAL, &
               down_id,tag,HYDRO_COMM_WORLD, mpp_status,ierr)
         endif

         if(down_id .ge. 0 ) then !   send down.
            tag = 41
            size = nx
            call MPI_Send(in_out_data(:,2),size,MPI_REAL,      &
               down_id,tag,HYDRO_COMM_WORLD,ierr)
         endif
         if(up_id .ge. 0 ) then !   receive from upper
            tag = 41
            size = nx
            call MPI_Recv(in_out_data(:,ny),size,MPI_REAL, &
               up_id,tag,HYDRO_COMM_WORLD,mpp_status,ierr)
         endif

      else  ! flag = 1

         if(up_id .ge. 0 ) then !   ### send to up first.
            tag = 31
            size = nx*2
            call MPI_Send(in_out_data(:,ny-1:ny),size,MPI_REAL,   &
               up_id,tag,HYDRO_COMM_WORLD,ierr)
         endif
         if(down_id .ge. 0 ) then !   receive from down
            tag = 31
            size = nx*2
            call MPI_Recv(data_r,size,MPI_REAL, &
               down_id,tag,HYDRO_COMM_WORLD, mpp_status,ierr)
            in_out_data(:,1) = in_out_data(:,1) + data_r(:,1)
            in_out_data(:,2) = in_out_data(:,2) + data_r(:,2)
         endif

         if(down_id .ge. 0 ) then !   send down.
            tag = 41
            size = nx*2
            call MPI_Send(in_out_data(:,1:2),size,MPI_REAL,      &
               down_id,tag,HYDRO_COMM_WORLD,ierr)
         endif
         if(up_id .ge. 0 ) then !   receive from upper
            tag = 41
            size = nx * 2
            call MPI_Recv(in_out_data(:,ny-1:ny),size,MPI_REAL, &
               up_id,tag,HYDRO_COMM_WORLD,mpp_status,ierr)
         endif
      endif  ! end of block  flag
   end  subroutine MPP_LAND_UB_COM

   subroutine MPP_LAND_UB_COM8(in_out_data,NX,NY,flag)
!   ### Communicate message on up down direction.
      integer NX,NY
      real*8 in_out_data(nx,ny),data_r(nx,2)
      integer count,size,tag, status, ierr
      integer flag  ! 99 replace the boundary , else get the sum of the boundary


      if(flag .eq. 99) then  ! replace the boundary data.

         if(up_id .ge. 0 ) then !   ### send to up first.
            tag = 31
            size = nx
            call MPI_Send(in_out_data(:,ny-1),size,MPI_DOUBLE_PRECISION,   &
               up_id,tag,HYDRO_COMM_WORLD,ierr)
         endif
         if(down_id .ge. 0 ) then !   receive from down
            tag = 31
            size = nx
            call MPI_Recv(in_out_data(:,1),size,MPI_DOUBLE_PRECISION, &
               down_id,tag,HYDRO_COMM_WORLD, mpp_status,ierr)
         endif

         if(down_id .ge. 0 ) then !   send down.
            tag = 41
            size = nx
            call MPI_Send(in_out_data(:,2),size,MPI_DOUBLE_PRECISION,      &
               down_id,tag,HYDRO_COMM_WORLD,ierr)
         endif
         if(up_id .ge. 0 ) then !   receive from upper
            tag = 41
            size = nx
            call MPI_Recv(in_out_data(:,ny),size,MPI_DOUBLE_PRECISION, &
               up_id,tag,HYDRO_COMM_WORLD,mpp_status,ierr)
         endif

      else  ! flag = 1

         if(up_id .ge. 0 ) then !   ### send to up first.
            tag = 31
            size = nx*2
            call MPI_Send(in_out_data(:,ny-1:ny),size,MPI_DOUBLE_PRECISION,   &
               up_id,tag,HYDRO_COMM_WORLD,ierr)
         endif
         if(down_id .ge. 0 ) then !   receive from down
            tag = 31
            size = nx*2
            call MPI_Recv(data_r,size,MPI_DOUBLE_PRECISION, &
               down_id,tag,HYDRO_COMM_WORLD, mpp_status,ierr)
            in_out_data(:,1) = in_out_data(:,1) + data_r(:,1)
            in_out_data(:,2) = in_out_data(:,2) + data_r(:,2)
         endif

         if(down_id .ge. 0 ) then !   send down.
            tag = 41
            size = nx*2
            call MPI_Send(in_out_data(:,1:2),size,MPI_DOUBLE_PRECISION,      &
               down_id,tag,HYDRO_COMM_WORLD,ierr)
         endif
         if(up_id .ge. 0 ) then !   receive from upper
            tag = 41
            size = nx * 2
            call MPI_Recv(in_out_data(:,ny-1:ny),size,MPI_DOUBLE_PRECISION, &
               up_id,tag,HYDRO_COMM_WORLD,mpp_status,ierr)
         endif
      endif  ! end of block  flag
   end  subroutine MPP_LAND_UB_COM8

   subroutine calculate_start_p()
! calculate startx and starty
      integer :: i,status, ierr, tag
      integer :: r_s(2)
      integer ::  t_nx, t_ny

      if(.not. allocated(starty) ) allocate(starty(numprocs),stat = ierr)
      if(.not. allocated(startx) ) allocate(startx(numprocs),stat = ierr)

      local_startx = int(global_nx/left_right_np) * left_right_p+1
      local_starty = int(global_ny/up_down_np) * up_down_p+1

!ywold
      t_nx = 0
      do i = 1, mod(global_nx,left_right_np)
         if(left_right_p .gt. i ) then
            t_nx = t_nx + 1
         end if
      end do
      local_startx = local_startx + t_nx

      t_ny = 0
      do i = 1, mod(global_ny,up_down_np)
         if( up_down_p .gt. i) then
            t_ny = t_ny + 1
         end if
      end do
      local_starty = local_starty + t_ny


      if(left_id .lt. 0) local_startx = 1
      if(down_id .lt. 0) local_starty = 1


      if(my_id .eq. IO_id) then
         startx(my_id+1) = local_startx
         starty(my_id+1) = local_starty
      end if

      r_s(1) = local_startx
      r_s(2) = local_starty

      if(my_id .eq. IO_id) then
         do i = 0, numprocs - 1
            ! block receive  from other node.
            if(i.ne.my_id) then
               tag = 1
               call MPI_Recv(r_s,2,MPI_INTEGER,i, &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)
               startx(i+1) = r_s(1)
               starty(i+1) = r_s(2)
            end if
         end do
      else
         tag =  1
         call MPI_Send(r_s,2,MPI_INTEGER, IO_id,     &
            tag,HYDRO_COMM_WORLD,ierr)
      end if

! calculate the routing land start x and y
      local_startx_rt = local_startx*rt_AGGFACTRT - (rt_AGGFACTRT-1)
      if(local_startx_rt.gt.1) local_startx_rt=local_startx_rt - 1
      local_starty_rt = local_starty*rt_AGGFACTRT - (rt_AGGFACTRT-1)
      if(local_starty_rt.gt.1) local_starty_rt=local_starty_rt - 1

      local_endx_rt   = local_startx_rt + local_rt_nx -1
      local_endy_rt   = local_starty_rt + local_rt_ny -1

   end subroutine calculate_start_p

   subroutine calculate_offset_vectors()
      !calculate the size and offset vectors needed by scatterv and gatherv
      integer :: i, ierr, last_offset

      ! first make sure the arrays have been allocated
      if ( .not. allocated(offset_vectors) ) allocate(offset_vectors(numprocs),stat = ierr)
      if ( .not. allocated(offset_vectors_rt) ) allocate(offset_vectors_rt(numprocs),stat = ierr)
      if ( .not. allocated(size_vectors)   ) allocate(size_vectors(numprocs),stat = ierr)
      if ( .not. allocated(size_vectors_rt)   ) allocate(size_vectors_rt(numprocs),stat = ierr)

      ! calculate the size and offsets using local_nx_size and local_ny_size
      last_offset = 0
      do i=1, numprocs
         size_vectors(i) = local_ny_size(i) * local_nx_size(i)
         offset_vectors(i) = last_offset
         last_offset = last_offset + size_vectors(i)
      end do

      ! calculate the RT size and offsets using local_rt_nx_size and local_rt_ny_size
      last_offset = 0
      do i=1, numprocs
         size_vectors_rt(i) = local_rt_ny_size(i) * local_rt_nx_size(i)
         offset_vectors_rt(i) = last_offset
         last_offset = last_offset + size_vectors_rt(i)
      end do

   end subroutine calculate_offset_vectors

   subroutine decompose_data_real3d (in_buff,out_buff,klevel)
      implicit none
      integer:: klevel, k
      real,dimension(:,:,:) ::  in_buff,out_buff
      do k = 1, klevel
         call decompose_data_real(in_buff(:,k,:),out_buff(:,k,:))
      end do
   end subroutine decompose_data_real3d

   subroutine decompose_data_real (in_buff,out_buff)
      ! usage: all of the cpu call this subroutine.
      ! the IO node will distribute the data to rest of the node.
      real,intent(in), dimension(:,:) :: in_buff
      real,intent(out), dimension(:,:), volatile :: out_buff
      real, dimension(:), allocatable :: send_buff
      integer tag, i, ii, jj, pos, status, ierr,size
      integer ibegin,iend,jbegin,jend

      if(my_id .eq. IO_id) then

         ! allocate the buffer to hold data as required by MPI_Scatterv
         ! be careful with the index range if using array prepared for MPI in fortran (offset_vectors)
         allocate(send_buff(0: (global_nx*global_ny) -1),stat = ierr)

         ! for each sub region in the global buffer linearize the data and place it in the
         ! correct send buffer location
         do i = 1, numprocs
            ibegin = startx(i)
            iend   = startx(i)+local_nx_size(i) -1
            jbegin = starty(i)
            jend   = starty(i)+local_ny_size(i) -1

            !write (6,*) offset_vectors(i), offset_vectors(i) +size_vectors(i) -1, ibegin, iend, jbegin, jend

            ! we may want use this direct loop to avoid array temps
            pos = offset_vectors(i)
            do jj = jbegin, jend
               do ii = ibegin, iend
                  send_buff(pos) = in_buff(ii,jj)
                  pos = pos + 1
               end do
            end do

            ! this is much more readable
            ! send_buff(offset_vectors(i): offset_vectors(i) + size_vectors(i) - 1) = &
            !    reshape(in_buff(ibegin:iend,jbegin:jend), (/size_vectors(i)/) )
         end do

         ! send the to each process size_vector(mpi_rank+1) data elements
         ! and store the results in out_buff
         call MPI_Scatterv(send_buff, size_vectors, offset_vectors, MPI_REAL, &
            out_buff, size_vectors(my_id+1), MPI_REAL, IO_id, HYDRO_COMM_WORLD, ierr)

         ! remove the send buffer
         deallocate(send_buff)

      else
         ! other processes only need to make MPI_Scatterv call
         call MPI_Scatterv(send_buff, size_vectors, offset_vectors, MPI_REAL, &
            out_buff, local_nx*local_ny, MPI_REAL, IO_id, HYDRO_COMM_WORLD, ierr)
      end if

   end subroutine decompose_data_real


   subroutine decompose_data_int (in_buff,out_buff)
! usage: all of the cpu call this subroutine.
! the IO node will distribute the data to rest of the node.
      integer,dimension(:,:) ::  in_buff,out_buff
      integer tag, i, status, ierr,size
      integer ibegin,iend,jbegin,jend

      tag = 2
      if(my_id .eq. IO_id) then
         do i = 0, numprocs - 1
            ibegin = startx(i+1)
            iend   = startx(i+1)+local_nx_size(i+1) -1
            jbegin = starty(i+1)
            jend   = starty(i+1)+local_ny_size(i+1) -1
            if(my_id .eq. i) then
               out_buff=in_buff(ibegin:iend,jbegin:jend)
            else
               ! send data to the rest process.
               size = local_nx_size(i+1)*local_ny_size(i+1)
               call MPI_Send(in_buff(ibegin:iend,jbegin:jend),size,&
                  MPI_INTEGER, i,tag,HYDRO_COMM_WORLD,ierr)
            end if
         end do
      else
         size = local_nx*local_ny
         call MPI_Recv(out_buff,size,MPI_INTEGER,IO_id, &
            tag,HYDRO_COMM_WORLD,mpp_status,ierr)
      end if
   end subroutine decompose_data_int

   subroutine write_IO_int(in_buff,out_buff)
! the IO node will receive the data from the rest process.
      integer,dimension(:,:):: in_buff,  out_buff
      integer tag, i, status, ierr,size
      integer ibegin,iend,jbegin,jend
      if(my_id .ne. IO_id) then
         size = local_nx*local_ny
         tag = 2
         call MPI_Send(in_buff,size,MPI_INTEGER, IO_id,     &
            tag,HYDRO_COMM_WORLD,ierr)
      else
         do i = 0, numprocs - 1
            ibegin = startx(i+1)
            iend   = startx(i+1)+local_nx_size(i+1) -1
            jbegin = starty(i+1)
            jend   = starty(i+1)+local_ny_size(i+1) -1
            if(i .eq. IO_id) then
               out_buff(ibegin:iend,jbegin:jend) = in_buff
            else
               size = local_nx_size(i+1)*local_ny_size(i+1)
               tag = 2
               call MPI_Recv(out_buff(ibegin:iend,jbegin:jend),size,&
                  MPI_INTEGER,i,tag,HYDRO_COMM_WORLD,mpp_status,ierr)
            end if
         end do
      end if
   end subroutine write_IO_int

   subroutine write_IO_char_head(in, out, imageHead)
      !! JLM 2015-11-30
      !! for i is image number (starting from 0),
      !! this routine writes
      !! in(1:imageHead(i+1))
      !! to
      !! out( (sum(imageHead(i+1-1))+1) : ((sum(imageHead(i+1-1))+1)+imageHead(i+1)) )
      !! where out is on the IO node.
      character(len=*), intent(in),  dimension(:) :: in
      character(len=*), intent(out), dimension(:) :: out
      integer,   intent(in),  dimension(:) :: imageHead
      integer :: tag, i, status, ierr, size
      integer :: ibegin,iend,jbegin,jend
      integer :: lenSize, theStart, theEnd
      tag = 2
      if(my_id .ne. IO_id) then
         lenSize = imageHead(my_id+1)*len(in(1))  !! some times necessary for character arrays?
         if(lenSize .eq. 0) return
         call MPI_Send(in,lenSize,MPI_CHARACTER,IO_id,tag,HYDRO_COMM_WORLD,ierr)
      else
         do i = 0, numprocs-1
            lenSize  = imageHead(i+1)*len(in(1))  !! necessary?
            if(lenSize .eq. 0) cycle
            if(i .eq. 0) then
               theStart = 1
            else
               theStart = sum(imageHead(1:(i+1-1))) +1
            end if
            theEnd   = theStart + imageHead(i+1) -1
            if(i .eq. IO_id) then
               out(theStart:theEnd) = in(1:imageHead(i+1))
            else
               call MPI_Recv(out(theStart:theEnd),lenSize,&
                  MPI_CHARACTER,i,tag,HYDRO_COMM_WORLD,mpp_status,ierr)
            end if
         end do
      end if
   end subroutine write_IO_char_head


   subroutine write_IO_real3d(in_buff,out_buff,klevel)
      implicit none
! the IO node will receive the data from the rest process.
      integer klevel, k
      real,dimension(:,:,:):: in_buff, out_buff
      do k = 1, klevel
         call write_IO_real(in_buff(:,k,:),out_buff(:,k,:))
      end do
   end subroutine write_IO_real3d

   subroutine write_IO_real(in_buff,out_buff)
! the IO node will receive the data from the rest process.
      real,dimension(:,:):: in_buff, out_buff
      integer tag, i, status, ierr,size
      integer ibegin,iend,jbegin,jend
      if(my_id .ne. IO_id) then
         size = local_nx*local_ny
         tag = 2
         call MPI_Send(in_buff,size,MPI_REAL, IO_id,     &
            tag,HYDRO_COMM_WORLD,ierr)
      else
         do i = 0, numprocs - 1
            ibegin = startx(i+1)
            iend   = startx(i+1)+local_nx_size(i+1) -1
            jbegin = starty(i+1)
            jend   = starty(i+1)+local_ny_size(i+1) -1
            if(i .eq. IO_id) then
               out_buff(ibegin:iend,jbegin:jend) = in_buff
            else
               size = local_nx_size(i+1)*local_ny_size(i+1)
               tag = 2
               call MPI_Recv(out_buff(ibegin:iend,jbegin:jend),size,&
                  MPI_REAL,i,tag,HYDRO_COMM_WORLD,mpp_status,ierr)
            end if
         end do
      end if
   end subroutine write_IO_real

!   subroutine write_IO_RT_real_prev(in_buff,out_buff)
! ! the IO node will receive the data from the rest process.
!       real,dimension(:,:) ::  in_buff, out_buff
!       integer tag, i, status, ierr,size
!       integer ibegin,iend,jbegin,jend
!       if(my_id .ne. IO_id) then
!          size = local_rt_nx*local_rt_ny
!          tag = 2
!          call MPI_Send(in_buff,size,MPI_REAL, IO_id,     &
!             tag,HYDRO_COMM_WORLD,ierr)
!       else
!          do i = 0, numprocs - 1
!             ibegin = startx(i+1)*rt_AGGFACTRT - (rt_AGGFACTRT-1)
!             if(ibegin.gt.1) ibegin=ibegin - 1
!             iend   = ibegin + local_rt_nx_size(i+1) -1
!             jbegin = starty(i+1)*rt_AGGFACTRT - (rt_AGGFACTRT-1)
!             if(jbegin.gt.1) jbegin=jbegin - 1
!             jend   = jbegin + local_rt_ny_size(i+1) -1
!             if(i .eq. IO_id) then
!                out_buff(ibegin:iend,jbegin:jend) = in_buff
!             else
!                size = local_rt_nx_size(i+1)*local_rt_ny_size(i+1)
!                tag = 2
!                call MPI_Recv(out_buff(ibegin:iend,jbegin:jend),size,&
!                   MPI_REAL,i,tag,HYDRO_COMM_WORLD,mpp_status,ierr)
!             end if
!          end do
!       end if
!    end subroutine write_IO_RT_real_prev

   subroutine write_IO_RT_real (in_buff,out_buff)
      ! usage: all of the cpu call this subroutine.
      ! the IO node will recieve data from rest of the node.
            real,intent(in), dimension(:,:) :: in_buff
            real,intent(inout), dimension(:,:) :: out_buff
            real, dimension(:), allocatable :: recv_buff
            integer tag, i, ii, jj, pos, status, ierr,size
            integer ibegin,iend,jbegin,jend,rt_startx,rt_starty

            if(my_id .eq. IO_id) then

               ! allocate the buffer to hold data as required by MPI_Scatterv
               ! (this will be larger than out_buff due to halo cell overlap)
               ! be careful with the index range if using array prepared for MPI in fortran (offset_vectors)
               allocate(recv_buff(0: sum(size_vectors_rt) -1),stat = ierr)

               ! recieve from each process size_vector(mpi_rank+1) data elements
               ! and store the results in recv_buffer
               call MPI_Gatherv(in_buff, size_vectors_rt(my_id+1), MPI_REAL, &
                                recv_buff, size_vectors_rt, offset_vectors_rt, MPI_REAL, &
                                IO_id, HYDRO_COMM_WORLD, ierr)

               ! for each sub region in the recv buffer create a correct shapped array
               ! and assign it to the output buffer
               do i = 1, numprocs
                  ibegin = startx(i)*rt_AGGFACTRT - (rt_AGGFACTRT-1)
                  if (ibegin > 1) ibegin=ibegin - 1
                  iend   = ibegin + local_rt_nx_size(i) - 1
                  jbegin = starty(i)*rt_AGGFACTRT - (rt_AGGFACTRT-1)
                  if (jbegin > 1) jbegin=jbegin - 1
                  jend   = jbegin + local_rt_ny_size(i) - 1

                  ! this is much more readable
                  out_buff(ibegin:iend,jbegin:jend) = &
                      reshape(recv_buff(offset_vectors_rt(i): offset_vectors_rt(i) + size_vectors_rt(i) - 1), &
                      (/local_rt_nx_size(i), local_rt_ny_size(i)/) )
               end do

               ! remove the send buffer
               deallocate(recv_buff)

            else
               ! other processes only need to make MPI_Gatherv call
               call MPI_Gatherv(in_buff, local_rt_nx*local_rt_ny, MPI_REAL, &
                                recv_buff, size_vectors_rt, offset_vectors_rt, MPI_REAL, &
                                IO_id, HYDRO_COMM_WORLD, ierr)
            end if
   end subroutine write_IO_RT_real

   subroutine write_IO_RT_int (in_buff,out_buff)
      ! usage: all of the cpu call this subroutine.
      ! the IO node will recieve data from rest of the node.
            integer, intent(in), dimension(:,:) :: in_buff
            integer, intent(inout), dimension(:,:) :: out_buff
            integer, dimension(:), allocatable :: recv_buff
            integer tag, i, ii, jj, pos, status, ierr,size
            integer ibegin,iend,jbegin,jend,rt_startx,rt_starty

            if(my_id .eq. IO_id) then

               ! allocate the buffer to hold data as required by MPI_Scatterv
               ! (this will be larger than out_buff due to halo cell overlap)
               ! be careful with the index range if using array prepared for MPI in fortran (offset_vectors)
               allocate(recv_buff(0: sum(size_vectors_rt) -1),stat = ierr)

               ! recieve from each process size_vector(mpi_rank+1) data elements
               ! and store the results in recv_buffer
               call MPI_Gatherv(in_buff, size_vectors_rt(my_id+1), MPI_REAL, &
                                recv_buff, size_vectors_rt, offset_vectors_rt, MPI_REAL, &
                                IO_id, HYDRO_COMM_WORLD, ierr)

               ! for each sub region in the recv buffer create a correct shapped array
               ! and assign it to the output buffer
               do i = 1, numprocs
                  ibegin = startx(i)*rt_AGGFACTRT - (rt_AGGFACTRT-1)
                  if (ibegin > 1) ibegin=ibegin - 1
                  iend   = ibegin + local_rt_nx_size(i) - 1
                  jbegin = starty(i)*rt_AGGFACTRT - (rt_AGGFACTRT-1)
                  if (jbegin > 1) jbegin=jbegin - 1
                  jend   = jbegin + local_rt_ny_size(i) - 1

                  ! this is much more readable
                  out_buff(ibegin:iend,jbegin:jend) = &
                      reshape(recv_buff(offset_vectors_rt(i): offset_vectors_rt(i) + size_vectors_rt(i) - 1), &
                      (/local_rt_nx_size(i), local_rt_ny_size(i)/) )
               end do

               ! remove the send buffer
               deallocate(recv_buff)

            else
               ! other processes only need to make MPI_Gatherv call
               call MPI_Gatherv(in_buff, local_rt_nx*local_rt_ny, MPI_INTEGER, &
                                recv_buff, size_vectors_rt, offset_vectors_rt, MPI_INTEGER, &
                                IO_id, HYDRO_COMM_WORLD, ierr)
            end if
   end subroutine write_IO_RT_int

!    subroutine write_IO_RT_int (in_buff,out_buff)
! ! the IO node will receive the data from the rest process.
!       integer,intent(in),dimension(:,:) :: in_buff
!       integer,intent(out),dimension(:,:) ::  out_buff
!       integer tag, i, status, ierr,size
!       integer ibegin,iend,jbegin,jend
!       if(my_id .ne. IO_id) then
!          size = local_rt_nx*local_rt_ny
!          tag = 2
!          call MPI_Send(in_buff,size,MPI_INTEGER, IO_id,     &
!             tag,HYDRO_COMM_WORLD,ierr)
!       else
!          do i = 0, numprocs - 1
!             ibegin = startx(i+1)*rt_AGGFACTRT - (rt_AGGFACTRT-1)
!             if(ibegin.gt.1) ibegin=ibegin - 1
!             iend   = ibegin + local_rt_nx_size(i+1) -1
!             jbegin = starty(i+1)*rt_AGGFACTRT - (rt_AGGFACTRT-1)
!             if(jbegin.gt.1) jbegin=jbegin - 1
!             jend   = jbegin + local_rt_ny_size(i+1) -1
!             if(i .eq. IO_id) then
!                out_buff(ibegin:iend,jbegin:jend) = in_buff
!             else
!                size = local_rt_nx_size(i+1)*local_rt_ny_size(i+1)
!                tag = 2
!                call MPI_Recv(out_buff(ibegin:iend,jbegin:jend),size,&
!                   MPI_INTEGER,i,tag,HYDRO_COMM_WORLD,mpp_status,ierr)
!             end if
!          end do
!       end if
!    end subroutine write_IO_RT_int

   subroutine write_IO_RT_int8(in_buff,out_buff)
      ! the IO node will receive the data from the rest process.
      integer(kind=int64),intent(in),dimension(:,:) :: in_buff
      integer(kind=int64),intent(out),dimension(:,:) ::  out_buff
      integer tag, i, status, ierr,size
      integer ibegin,iend,jbegin,jend
      if(my_id .ne. IO_id) then
         size = local_rt_nx*local_rt_ny
         tag = 2
         call MPI_Send(in_buff,size,MPI_INTEGER8, IO_id,     &
            tag,HYDRO_COMM_WORLD,ierr)
      else
         do i = 0, numprocs - 1
            ibegin = startx(i+1)*rt_AGGFACTRT - (rt_AGGFACTRT-1)
            if(ibegin.gt.1) ibegin=ibegin - 1
            iend   = ibegin + local_rt_nx_size(i+1) -1
            jbegin = starty(i+1)*rt_AGGFACTRT - (rt_AGGFACTRT-1)
            if(jbegin.gt.1) jbegin=jbegin - 1
            jend   = jbegin + local_rt_ny_size(i+1) -1
            if(i .eq. IO_id) then
               out_buff(ibegin:iend,jbegin:jend) = in_buff
            else
               size = local_rt_nx_size(i+1)*local_rt_ny_size(i+1)
               tag = 2
               call MPI_Recv(out_buff(ibegin:iend,jbegin:jend),size,&
                  MPI_INTEGER8,i,tag,HYDRO_COMM_WORLD,mpp_status,ierr)
            end if
         end do
      end if
   end subroutine write_IO_RT_int8

   subroutine mpp_land_bcast_log1(inout)
      logical inout
      integer ierr
      call MPI_Bcast(inout,1,MPI_LOGICAL,   &
         IO_id,HYDRO_COMM_WORLD,ierr)
   end subroutine mpp_land_bcast_log1


   subroutine mpp_land_bcast_int(size,inout)
      integer size
      integer inout(size)
      integer ierr
      call MPI_Bcast(inout,size,MPI_INTEGER,   &
         IO_id,HYDRO_COMM_WORLD,ierr)
   end subroutine mpp_land_bcast_int

   subroutine mpp_land_bcast_int8(size,inout)
      integer size
      integer(kind=int64) inout(size)
      integer ierr
      call MPI_Bcast(inout,size,MPI_INTEGER8,   &
         IO_id,HYDRO_COMM_WORLD,ierr)
   end subroutine mpp_land_bcast_int8

   subroutine mpp_land_bcast_int8_1d(inout)
      integer len
      integer(kind=int64) inout(:)
      integer ierr
      len = size(inout,1)
      call MPI_Bcast(inout,len,MPI_INTEGER8,   &
         IO_id,HYDRO_COMM_WORLD,ierr)
   end subroutine mpp_land_bcast_int8_1d

   subroutine mpp_land_bcast_int1d(inout)
      integer len
      integer inout(:)
      integer ierr
      len = size(inout,1)
      call MPI_Bcast(inout,len,MPI_INTEGER,   &
         IO_id,HYDRO_COMM_WORLD,ierr)
   end subroutine mpp_land_bcast_int1d

   subroutine mpp_land_bcast_int1d_root(inout, rootId)
      integer len
      integer inout(:)
      integer, intent(in) :: rootId
      integer ierr
      len = size(inout,1)
      call MPI_Bcast(inout,len,MPI_INTEGER,rootId,HYDRO_COMM_WORLD,ierr)
   end subroutine mpp_land_bcast_int1d_root

   subroutine mpp_land_bcast_int1(inout)
      integer inout
      integer ierr
      call MPI_Bcast(inout,1,MPI_INTEGER,   &
         IO_id,HYDRO_COMM_WORLD,ierr)
   end subroutine mpp_land_bcast_int1

   subroutine mpp_land_bcast_int1_root(inout, rootId)
      integer inout
      integer ierr
      integer, intent(in) :: rootId
      call MPI_Bcast(inout,1,MPI_INTEGER,rootId,HYDRO_COMM_WORLD,ierr)
   end subroutine mpp_land_bcast_int1_root

   subroutine mpp_land_bcast_logical(inout)
      logical ::  inout
      integer ierr
      call MPI_Bcast(inout,1,MPI_LOGICAL,   &
         IO_id,HYDRO_COMM_WORLD,ierr)
   end subroutine mpp_land_bcast_logical

   subroutine mpp_land_bcast_logical_root(inout, rootId)
      logical ::  inout
      integer, intent(in) :: rootId
      integer ierr
      call MPI_Bcast(inout,1,MPI_LOGICAL,rootId,HYDRO_COMM_WORLD,ierr)
   end subroutine mpp_land_bcast_logical_root

   subroutine mpp_land_bcast_real1(inout)
      real inout
      integer ierr
      call MPI_Bcast(inout,1,MPI_REAL,   &
         IO_id,HYDRO_COMM_WORLD,ierr)
   end subroutine mpp_land_bcast_real1

   subroutine mpp_land_bcast_real1_double(inout)
      real*8 inout
      integer ierr
      call MPI_Bcast(inout,1,MPI_REAL8, &
         IO_id,HYDRO_COMM_WORLD,ierr)
   end subroutine mpp_land_bcast_real1_double

   subroutine mpp_land_bcast_real_1d(inout)
      integer len
      real inout(:)
      integer ierr
      len = size(inout,1)
      call MPI_Bcast(inout,len,MPI_REAL,   &
         IO_id,HYDRO_COMM_WORLD,ierr)
   end subroutine mpp_land_bcast_real_1d

   subroutine mpp_land_bcast_real_1d_root(inout, rootId)
      integer len
      real inout(:)
      integer, intent(in) :: rootId
      integer ierr
      len = size(inout,1)
      call MPI_Bcast(inout,len,MPI_REAL,rootId,HYDRO_COMM_WORLD,ierr)
   end subroutine mpp_land_bcast_real_1d_root

   subroutine mpp_land_bcast_real8_1d(inout)
      integer len
      real*8 inout(:)
      integer ierr
      len = size(inout,1)
      call MPI_Bcast(inout,len,MPI_DOUBLE,   &
         IO_id,HYDRO_COMM_WORLD,ierr)
   end subroutine mpp_land_bcast_real8_1d

   subroutine mpp_land_bcast_real(size1,inout)
      integer size1
      ! real inout(size1)
      real , dimension(:) :: inout
      integer ierr, len
      call MPI_Bcast(inout,size1,MPI_REAL,   &
         IO_id,HYDRO_COMM_WORLD,ierr)
   end subroutine mpp_land_bcast_real

   subroutine mpp_land_bcast_int2d(inout)
      integer length1, k,length2
      integer inout(:,:)
      integer ierr
      length1 = size(inout,1)
      length2 = size(inout,2)
      do k = 1, length2
         call MPI_Bcast(inout(:,k),length1,MPI_INTEGER,   &
            IO_id,HYDRO_COMM_WORLD,ierr)
      end do
   end subroutine mpp_land_bcast_int2d

   subroutine mpp_land_bcast_real2(inout)
      integer length1, k,length2
      real inout(:,:)
      integer ierr
      length1 = size(inout,1)
      length2 = size(inout,2)
      do k = 1, length2
         call MPI_Bcast(inout(:,k),length1,MPI_REAL,   &
            IO_id,HYDRO_COMM_WORLD,ierr)
      end do
   end subroutine mpp_land_bcast_real2

   subroutine mpp_land_bcast_real3d(inout)
      integer j, k, length1, length2, length3
      real inout(:,:,:)
      integer ierr
      length1 = size(inout,1)
      length2 = size(inout,2)
      length3 = size(inout,3)
      do k = 1, length3
         do j = 1, length2
            call MPI_Bcast(inout(:,j,k), length1, MPI_REAL, &
               IO_id, HYDRO_COMM_WORLD, ierr)
         end do
      end do
   end subroutine mpp_land_bcast_real3d

   subroutine mpp_land_bcast_rd(size,inout)
      integer size
      real*8 inout(size)
      integer ierr
      call MPI_Bcast(inout,size,MPI_REAL8,   &
         IO_id,HYDRO_COMM_WORLD,ierr)
   end subroutine mpp_land_bcast_rd

   subroutine mpp_land_bcast_char(size,inout)
      integer size
      character inout(*)
      integer ierr
      call MPI_Bcast(inout,size,MPI_CHARACTER,   &
         IO_id,HYDRO_COMM_WORLD,ierr)
   end subroutine mpp_land_bcast_char

   subroutine mpp_land_bcast_char_root(size,inout,rootId)
      integer size
      character inout(*)
      integer, intent(in) :: rootId
      integer ierr
      call MPI_Bcast(inout,size,MPI_CHARACTER,rootId,HYDRO_COMM_WORLD,ierr)
   end subroutine mpp_land_bcast_char_root

   subroutine mpp_land_bcast_char1d(inout)
      character(len=*) :: inout(:)
      integer :: lenSize
      integer :: ierr
      lenSize = size(inout,1)*len(inout)
      call MPI_Bcast(inout,lenSize,MPI_CHARACTER,   &
         IO_id,HYDRO_COMM_WORLD,ierr)
   end subroutine mpp_land_bcast_char1d

   subroutine mpp_land_bcast_char1d_root(inout,rootId)
      character(len=*) :: inout(:)
      integer, intent(in) :: rootId
      integer :: lenSize
      integer :: ierr
      lenSize = size(inout,1)*len(inout)
      call MPI_Bcast(inout,lenSize,MPI_CHARACTER,rootId,HYDRO_COMM_WORLD,ierr)
   end subroutine mpp_land_bcast_char1d_root

   subroutine mpp_land_bcast_char1(inout)
      integer len
      character(len=*) inout
      integer ierr
      len = LEN_TRIM(inout)
      call MPI_Bcast(inout,len,MPI_CHARACTER,   &
         IO_id,HYDRO_COMM_WORLD,ierr)
   end subroutine mpp_land_bcast_char1

   subroutine MPP_LAND_COM_REAL(in_out_data,NX,NY,flag)
!   ### Communicate message on left right and up bottom directions.
      integer NX,NY
      integer flag != 99  test only for land model. (replace the boundary).
      != 1   get the sum of the boundary value.
      real in_out_data(nx,ny)

      call MPP_LAND_LR_COM(in_out_data,NX,NY,flag)
      call MPP_LAND_UB_COM(in_out_data,NX,NY,flag)

   end subroutine MPP_LAND_COM_REAL

   subroutine MPP_LAND_COM_REAL8(in_out_data,NX,NY,flag)
!   ### Communicate message on left right and up bottom directions.
      integer NX,NY
      integer flag != 99  test only for land model. (replace the boundary).
      != 1   get the sum of the boundary value.
      real*8 in_out_data(nx,ny)

      call MPP_LAND_LR_COM8(in_out_data,NX,NY,flag)
      call MPP_LAND_UB_COM8(in_out_data,NX,NY,flag)

   end subroutine MPP_LAND_COM_REAL8

   subroutine MPP_LAND_COM_INTEGER(data,NX,NY,flag)
!   ### Communicate message on left right and up bottom directions.
      integer NX,NY
      integer flag != 99  test only for land model. (replace the boundary).
      != 1   get the sum of the boundary value.
      integer data(nx,ny)
      real in_out_data(nx,ny)

      in_out_data = data + 0.0
      call MPP_LAND_LR_COM(in_out_data,NX,NY,flag)
      call MPP_LAND_UB_COM(in_out_data,NX,NY,flag)
      data = in_out_data + 0

   end subroutine MPP_LAND_COM_INTEGER


   subroutine MPP_LAND_COM_INTEGER8(data,NX,NY,flag)
      !   ### Communicate message on left right and up bottom directions.
      integer NX,NY
      integer flag != 99  test only for land model. (replace the boundary).
      != 1   get the sum of the boundary value.
      integer(kind=int64) data(nx,ny)
      real in_out_data(nx,ny)

      in_out_data = data + 0.0
      call MPP_LAND_LR_COM(in_out_data,NX,NY,flag)
      call MPP_LAND_UB_COM(in_out_data,NX,NY,flag)
      data = in_out_data + 0

   end subroutine MPP_LAND_COM_INTEGER8

   subroutine read_restart_3(unit,nz,out)
      integer unit,nz,i
      real buf3(global_nx,global_ny,nz),&
         out(local_nx,local_ny,3)
      if(my_id.eq.IO_id) read(unit) buf3
      do i = 1,nz
         call decompose_data_real (buf3(:,:,i),out(:,:,i))
      end do
   end subroutine read_restart_3

   subroutine read_restart_2(unit,out)
      integer unit,ierr2
      real  buf2(global_nx,global_ny),&
         out(local_nx,local_ny)

      if(my_id.eq.IO_id) read(unit,IOSTAT=ierr2) buf2
      call mpp_land_bcast_int1(ierr2)
      if(ierr2 .ne. 0) return

      call decompose_data_real (buf2,out)
   end subroutine read_restart_2

   subroutine read_restart_rt_2(unit,out)
      integer unit,ierr2
      real  buf2(global_rt_nx,global_rt_ny),&
         out(local_rt_nx,local_rt_ny)

      if(my_id.eq.IO_id) read(unit,IOSTAT=ierr2) buf2
      call mpp_land_bcast_int1(ierr2)
      if(ierr2.ne.0) return

      call decompose_RT_real(buf2,out, &
         global_rt_nx,global_rt_ny,local_rt_nx,local_rt_ny)
   end subroutine read_restart_rt_2

   subroutine read_restart_rt_3(unit,nz,out)
      integer unit,nz,i,ierr2
      real buf3(global_rt_nx,global_rt_ny,nz),&
         out(local_rt_nx,local_rt_ny,3)

      if(my_id.eq.IO_id) read(unit,IOSTAT=ierr2) buf3
      call mpp_land_bcast_int1(ierr2)
      if(ierr2.ne.0) return

      do i = 1,nz
         call decompose_RT_real (buf3(:,:,i),out(:,:,i),&
            global_rt_nx,global_rt_ny,local_rt_nx,local_rt_ny)
      end do
   end subroutine read_restart_rt_3

   subroutine write_restart_3(unit,nz,in)
      integer unit,nz,i
      real buf3(global_nx,global_ny,nz),&
         in(local_nx,local_ny,nz)
      do i = 1,nz
         call write_IO_real(in(:,:,i),buf3(:,:,i))
      end do
      if(my_id.eq.IO_id) write(unit) buf3
   end subroutine write_restart_3

   subroutine write_restart_2(unit,in)
      integer unit
      real  buf2(global_nx,global_ny),&
         in(local_nx,local_ny)
      call write_IO_real(in,buf2)
      if(my_id.eq.IO_id) write(unit) buf2
   end subroutine write_restart_2

   subroutine write_restart_rt_2(unit,in)
      integer unit
      real  buf2(global_rt_nx,global_rt_ny), &
         in(local_rt_nx,local_rt_ny)
      call write_IO_RT_real(in,buf2)
      if(my_id.eq.IO_id) write(unit) buf2
   end subroutine write_restart_rt_2

   subroutine write_restart_rt_3(unit,nz,in)
      integer unit,nz,i
      real buf3(global_rt_nx,global_rt_ny,nz),&
         in(local_rt_nx,local_rt_ny,nz)
      do i = 1,nz
         call write_IO_RT_real(in(:,:,i),buf3(:,:,i))
      end do
      if(my_id.eq.IO_id) write(unit) buf3
   end subroutine write_restart_rt_3

   subroutine decompose_RT_real (in_buff,out_buff,g_nx,g_ny,nx,ny)
! usage: all of the cpu call this subroutine.
! the IO node will distribute the data to rest of the node.
      integer g_nx,g_ny,nx,ny
      real,intent(in),dimension(:,:) :: in_buff
      real,intent(out),dimension(:,:) :: out_buff
      integer tag, i, status, ierr,size
      integer ibegin,iend,jbegin,jend

      tag = 2
      if(my_id .eq. IO_id) then
         do i = 0, numprocs - 1
            ibegin = startx(i+1)*rt_AGGFACTRT - (rt_AGGFACTRT-1)
            if(ibegin.gt.1) ibegin=ibegin - 1
            iend   = ibegin + local_rt_nx_size(i+1) -1
            jbegin = starty(i+1)*rt_AGGFACTRT - (rt_AGGFACTRT-1)
            if(jbegin.gt.1) jbegin=jbegin - 1
            jend   = jbegin + local_rt_ny_size(i+1) -1

            if(my_id .eq. i) then
               out_buff=in_buff(ibegin:iend,jbegin:jend)
            else
               ! send data to the rest process.
               size = (iend-ibegin+1)*(jend-jbegin+1)
               call MPI_Send(in_buff(ibegin:iend,jbegin:jend),size,&
                  MPI_REAL, i,tag,HYDRO_COMM_WORLD,ierr)
            end if
         end do
      else
         size = nx*ny
         call MPI_Recv(out_buff,size,MPI_REAL,IO_id, &
            tag,HYDRO_COMM_WORLD,mpp_status,ierr)
      end if
   end subroutine decompose_RT_real

   subroutine decompose_RT_int (in_buff,out_buff,g_nx,g_ny,nx,ny)
! usage: all of the cpu call this subroutine.
! the IO node will distribute the data to rest of the node.
      integer g_nx,g_ny,nx,ny
      integer,intent(in),dimension(:,:) ::  in_buff
      integer,intent(out),dimension(:,:) :: out_buff
      integer tag, i, status, ierr,size
      integer ibegin,iend,jbegin,jend

      tag = 2
      if(my_id .eq. IO_id) then
         do i = 0, numprocs - 1
            ibegin = startx(i+1)*rt_AGGFACTRT - (rt_AGGFACTRT-1)
            if(ibegin.gt.1) ibegin=ibegin - 1
            iend   = ibegin + local_rt_nx_size(i+1) -1
            jbegin = starty(i+1)*rt_AGGFACTRT - (rt_AGGFACTRT-1)
            if(jbegin.gt.1) jbegin=jbegin - 1
            jend   = jbegin + local_rt_ny_size(i+1) -1

            if(my_id .eq. i) then
               out_buff=in_buff(ibegin:iend,jbegin:jend)
            else
               ! send data to the rest process.
               size = (iend-ibegin+1)*(jend-jbegin+1)
               call MPI_Send(in_buff(ibegin:iend,jbegin:jend),size,&
                  MPI_INTEGER, i,tag,HYDRO_COMM_WORLD,ierr)
            end if
         end do
      else
         size = nx*ny
         call MPI_Recv(out_buff,size,MPI_INTEGER,IO_id, &
            tag,HYDRO_COMM_WORLD,mpp_status,ierr)
      end if
   end subroutine decompose_RT_int

   subroutine decompose_RT_int8 (in_buff,out_buff,g_nx,g_ny,nx,ny)
      ! usage: all of the cpu call this subroutine.
      ! the IO node will distribute the data to rest of the node.
      integer g_nx,g_ny,nx,ny
      integer(kind=int64),intent(in),dimension(:,:) ::  in_buff
      integer(kind=int64),intent(out),dimension(:,:) :: out_buff
      integer tag, i, status, ierr,size
      integer ibegin,iend,jbegin,jend

      tag = 2
      if(my_id == IO_id) then
         do i = 0, numprocs - 1
            ibegin = startx(i+1)*rt_AGGFACTRT - (rt_AGGFACTRT-1)
            if(ibegin > 1) ibegin=ibegin - 1
            iend   = ibegin + local_rt_nx_size(i+1) -1
            jbegin = starty(i+1)*rt_AGGFACTRT - (rt_AGGFACTRT-1)
            if(jbegin > 1) jbegin=jbegin - 1
            jend   = jbegin + local_rt_ny_size(i+1) -1

            if(my_id == i) then
               out_buff=in_buff(ibegin:iend,jbegin:jend)
            else
               ! send data to the rest process.
               size = (iend-ibegin+1)*(jend-jbegin+1)
               call MPI_Send(in_buff(ibegin:iend,jbegin:jend),size,&
                  MPI_INTEGER8, i,tag,HYDRO_COMM_WORLD,ierr)
            end if
         end do
      else
         size = nx*ny
         call MPI_Recv(out_buff,size,MPI_INTEGER8,IO_id, &
            tag,HYDRO_COMM_WORLD,mpp_status,ierr)
      end if
   end subroutine decompose_RT_int8

   subroutine getNX_NY(nprocs,nx,ny)
      ! calculate the nx and ny based on the total nprocs.
      integer nprocs, nx, ny, n
      integer i, j, max

      n = global_nx * global_ny
      if( nprocs .ge. n ) then
         call fatal_error_stop("Error: number of processes greater than number of cells in the land grid")
      end if

      max = nprocs
      do j = 1, nprocs
         if( mod(nprocs,j) .eq. 0 ) then
            i = nprocs/j
            if( i .le. global_nx ) then
               if( abs(i-j) .lt. max) then
                  if( j .le. global_ny ) then
                     max = abs(i-j)
                     nx = i
                     ny = j
                  end if
               end if
            end if
         end if
      end do
   end subroutine getNX_NY

   subroutine pack_global_22(in,   &
      out,k)
      integer ix,jx,k,i
      real out(global_nx,global_ny,k)
      real  in(local_nx,local_ny,k)
      do i = 1, k
         call write_IO_real(in(:,:,i),out(:,:,i))
      enddo
   end subroutine pack_global_22


   subroutine wrf_LAND_set_INIT(info,total_pe,AGGFACTRT)
      implicit none
      integer total_pe
      integer info(9,total_pe),AGGFACTRT
      integer :: ierr, status
      integer i

      call MPI_Comm_rank( HYDRO_COMM_WORLD, my_id, ierr )
      call MPI_Comm_size( HYDRO_COMM_WORLD, numprocs, ierr )

      if(numprocs .ne. total_pe) then
         write(6,*) "FATAL ERROR: In wrf_LAND_set_INIT() - numprocs .ne. total_pe ",numprocs, total_pe
         call mpp_land_abort()
      endif


!   ### get the neighbors.  -1 means no neighbor.
      left_id = info(2,my_id+1)
      right_id = info(3,my_id+1)
      up_id =   info(4,my_id+1)
      down_id = info(5,my_id+1)
      IO_id = 0

      allocate(local_nx_size(numprocs),stat = status)
      allocate(local_ny_size(numprocs),stat = status)
      allocate(local_rt_nx_size(numprocs),stat = status)
      allocate(local_rt_ny_size(numprocs),stat = status)
      allocate(starty(numprocs),stat = ierr)
      allocate(startx(numprocs),stat = ierr)

      i = my_id + 1
      local_nx = info(7,i) - info(6,i) + 1
      local_ny = info(9,i) - info(8,i) + 1

      global_nx = 0
      global_ny = 0
      do i = 1, numprocs
         global_nx = max(global_nx,info(7,i))
         global_ny = max(global_ny,info(9,i))
      enddo

      local_rt_nx = local_nx*AGGFACTRT+2
      local_rt_ny = local_ny*AGGFACTRT+2
      if(left_id.lt.0) local_rt_nx = local_rt_nx -1
      if(right_id.lt.0) local_rt_nx = local_rt_nx -1
      if(up_id.lt.0) local_rt_ny = local_rt_ny -1
      if(down_id.lt.0) local_rt_ny = local_rt_ny -1

      global_rt_nx = global_nx*AGGFACTRT
      global_rt_ny = global_ny*AGGFACTRT
      rt_AGGFACTRT = AGGFACTRT

      do i =1,numprocs
         local_nx_size(i) = info(7,i) - info(6,i) + 1
         local_ny_size(i) = info(9,i) - info(8,i) + 1
         startx(i)        = info(6,i)
         starty(i)        = info(8,i)

         local_rt_nx_size(i) = (info(7,i) - info(6,i) + 1)*AGGFACTRT+2
         local_rt_ny_size(i) = (info(9,i) - info(8,i) + 1 )*AGGFACTRT+2
         if(info(2,i).lt.0) local_rt_nx_size(i) = local_rt_nx_size(i) -1
         if(info(3,i).lt.0) local_rt_nx_size(i) = local_rt_nx_size(i) -1
         if(info(4,i).lt.0) local_rt_ny_size(i) = local_rt_ny_size(i) -1
         if(info(5,i).lt.0) local_rt_ny_size(i) = local_rt_ny_size(i) -1
      enddo
      call calculate_offset_vectors()

   end   subroutine wrf_LAND_set_INIT

   subroutine getMy_global_id()
      integer ierr
      call MPI_Comm_rank( HYDRO_COMM_WORLD, my_id, ierr )
   end subroutine getMy_global_id

   subroutine MPP_CHANNEL_COM_REAL(Link_location,ix,jy,Link_V,size,flag)
      ! communicate the data for channel routine.
      implicit none
      integer ix,jy,size
      integer(kind=int64) Link_location(ix,jy)
      integer i,j, flag
      real Link_V(size), tmp_inout(ix,jy)

      tmp_inout = -999

      if(size .eq. 0) then
         tmp_inout = -999
      else

         !     map the Link_V data to tmp_inout(ix,jy)
         do i = 1,ix
            if(Link_location(i,1) .gt. 0) &
               tmp_inout(i,1) = Link_V(Link_location(i,1))
            if(Link_location(i,2) .gt. 0) &
               tmp_inout(i,2) = Link_V(Link_location(i,2))
            if(Link_location(i,jy-1) .gt. 0) &
               tmp_inout(i,jy-1) = Link_V(Link_location(i,jy-1))
            if(Link_location(i,jy) .gt. 0) &
               tmp_inout(i,jy) = Link_V(Link_location(i,jy))
         enddo
         do j = 1,jy
            if(Link_location(1,j) .gt. 0) &
               tmp_inout(1,j) = Link_V(Link_location(1,j))
            if(Link_location(2,j) .gt. 0) &
               tmp_inout(2,j) = Link_V(Link_location(2,j))
            if(Link_location(ix-1,j) .gt. 0) &
               tmp_inout(ix-1,j) = Link_V(Link_location(ix-1,j))
            if(Link_location(ix,j) .gt. 0) &
               tmp_inout(ix,j) = Link_V(Link_location(ix,j))
         enddo
      endif

!   commu nicate tmp_inout
      call MPP_LAND_COM_REAL(tmp_inout, ix,jy,flag)

!map the data back to Link_V
      if(size .eq. 0) return
      do j = 1,jy
         if( (Link_location(1,j) .gt. 0) .and. (tmp_inout(1,j) .ne. -999) ) &
            Link_V(Link_location(1,j)) = tmp_inout(1,j)
         if((Link_location(2,j) .gt. 0) .and. (tmp_inout(2,j) .ne. -999) ) &
            Link_V(Link_location(2,j)) = tmp_inout(2,j)
         if((Link_location(ix-1,j) .gt. 0) .and. (tmp_inout(ix-1,j) .ne. -999)) &
            Link_V(Link_location(ix-1,j)) = tmp_inout(ix-1,j)
         if((Link_location(ix,j) .gt. 0) .and. (tmp_inout(ix,j) .ne. -999) )&
            Link_V(Link_location(ix,j)) = tmp_inout(ix,j)
      enddo
      do i = 1,ix
         if((Link_location(i,1) .gt. 0) .and. (tmp_inout(i,1) .ne. -999) )&
            Link_V(Link_location(i,1)) = tmp_inout(i,1)
         if( (Link_location(i,2) .gt. 0) .and. (tmp_inout(i,2) .ne. -999) )&
            Link_V(Link_location(i,2)) = tmp_inout(i,2)
         if((Link_location(i,jy-1) .gt. 0) .and. (tmp_inout(i,jy-1) .ne. -999) ) &
            Link_V(Link_location(i,jy-1)) = tmp_inout(i,jy-1)
         if((Link_location(i,jy) .gt. 0) .and. (tmp_inout(i,jy) .ne. -999) ) &
            Link_V(Link_location(i,jy)) = tmp_inout(i,jy)
      enddo
   end subroutine MPP_CHANNEL_COM_REAL


   subroutine MPP_CHANNEL_COM_REAL8(Link_location,ix,jy,Link_V,size,flag)
      ! communicate the data for channel routine.
      implicit none
      integer ix,jy,size
      integer(kind=int64) Link_location(ix,jy)
      integer i,j, flag
      real*8 ::  Link_V(size), tmp_inout(ix,jy)

      tmp_inout = -999

      if(size .eq. 0) then
         tmp_inout = -999
      else

         !     map the Link_V data to tmp_inout(ix,jy)
         do i = 1,ix
            if(Link_location(i,1) .gt. 0) &
               tmp_inout(i,1) = Link_V(Link_location(i,1))
            if(Link_location(i,2) .gt. 0) &
               tmp_inout(i,2) = Link_V(Link_location(i,2))
            if(Link_location(i,jy-1) .gt. 0) &
               tmp_inout(i,jy-1) = Link_V(Link_location(i,jy-1))
            if(Link_location(i,jy) .gt. 0) &
               tmp_inout(i,jy) = Link_V(Link_location(i,jy))
         enddo
         do j = 1,jy
            if(Link_location(1,j) .gt. 0) &
               tmp_inout(1,j) = Link_V(Link_location(1,j))
            if(Link_location(2,j) .gt. 0) &
               tmp_inout(2,j) = Link_V(Link_location(2,j))
            if(Link_location(ix-1,j) .gt. 0) &
               tmp_inout(ix-1,j) = Link_V(Link_location(ix-1,j))
            if(Link_location(ix,j) .gt. 0) &
               tmp_inout(ix,j) = Link_V(Link_location(ix,j))
         enddo
      endif

!   commu nicate tmp_inout
      call MPP_LAND_COM_REAL8(tmp_inout, ix,jy,flag)

!map the data back to Link_V
      if(size .eq. 0) return
      do j = 1,jy
         if( (Link_location(1,j) .gt. 0) .and. (tmp_inout(1,j) .ne. -999) ) &
            Link_V(Link_location(1,j)) = tmp_inout(1,j)
         if((Link_location(2,j) .gt. 0) .and. (tmp_inout(2,j) .ne. -999) ) &
            Link_V(Link_location(2,j)) = tmp_inout(2,j)
         if((Link_location(ix-1,j) .gt. 0) .and. (tmp_inout(ix-1,j) .ne. -999)) &
            Link_V(Link_location(ix-1,j)) = tmp_inout(ix-1,j)
         if((Link_location(ix,j) .gt. 0) .and. (tmp_inout(ix,j) .ne. -999) )&
            Link_V(Link_location(ix,j)) = tmp_inout(ix,j)
      enddo
      do i = 1,ix
         if((Link_location(i,1) .gt. 0) .and. (tmp_inout(i,1) .ne. -999) )&
            Link_V(Link_location(i,1)) = tmp_inout(i,1)
         if( (Link_location(i,2) .gt. 0) .and. (tmp_inout(i,2) .ne. -999) )&
            Link_V(Link_location(i,2)) = tmp_inout(i,2)
         if((Link_location(i,jy-1) .gt. 0) .and. (tmp_inout(i,jy-1) .ne. -999) ) &
            Link_V(Link_location(i,jy-1)) = tmp_inout(i,jy-1)
         if((Link_location(i,jy) .gt. 0) .and. (tmp_inout(i,jy) .ne. -999) ) &
            Link_V(Link_location(i,jy)) = tmp_inout(i,jy)
      enddo
   end subroutine MPP_CHANNEL_COM_REAL8

   subroutine MPP_CHANNEL_COM_INT(Link_location,ix,jy,Link_V,size,flag)
      ! communicate the data for channel routine.
      implicit none
      integer ix,jy,size
      integer(kind=int64) Link_location(ix,jy)
      integer i,j, flag
      integer(kind=int64) Link_V(size), tmp_inout(ix,jy)

      if(size .eq. 0) then
         tmp_inout = -999
      else

         !     map the Link_V data to tmp_inout(ix,jy)
         do i = 1,ix
            if(Link_location(i,1) .gt. 0) &
               tmp_inout(i,1) = Link_V(Link_location(i,1))
            if(Link_location(i,2) .gt. 0) &
               tmp_inout(i,2) = Link_V(Link_location(i,2))
            if(Link_location(i,jy-1) .gt. 0) &
               tmp_inout(i,jy-1) = Link_V(Link_location(i,jy-1))
            if(Link_location(i,jy) .gt. 0) &
               tmp_inout(i,jy) = Link_V(Link_location(i,jy))
         enddo
         do j = 1,jy
            if(Link_location(1,j) .gt. 0) &
               tmp_inout(1,j) = Link_V(Link_location(1,j))
            if(Link_location(2,j) .gt. 0) &
               tmp_inout(2,j) = Link_V(Link_location(2,j))
            if(Link_location(ix-1,j) .gt. 0) &
               tmp_inout(ix-1,j) = Link_V(Link_location(ix-1,j))
            if(Link_location(ix,j) .gt. 0) &
               tmp_inout(ix,j) = Link_V(Link_location(ix,j))
         enddo
      endif



!   commu nicate tmp_inout
      call MPP_LAND_COM_INTEGER8(tmp_inout, ix,jy,flag)

!map the data back to Link_V
      if(size .eq. 0) return
      do j = 1,jy
         if( (Link_location(1,j) .gt. 0) .and. (tmp_inout(1,j) .ne. -999) ) &
            Link_V(Link_location(1,j)) = tmp_inout(1,j)
         if((Link_location(2,j) .gt. 0) .and. (tmp_inout(2,j) .ne. -999) ) &
            Link_V(Link_location(2,j)) = tmp_inout(2,j)
         if((Link_location(ix-1,j) .gt. 0) .and. (tmp_inout(ix-1,j) .ne. -999)) &
            Link_V(Link_location(ix-1,j)) = tmp_inout(ix-1,j)
         if((Link_location(ix,j) .gt. 0) .and. (tmp_inout(ix,j) .ne. -999) )&
            Link_V(Link_location(ix,j)) = tmp_inout(ix,j)
      enddo
      do i = 1,ix
         if((Link_location(i,1) .gt. 0) .and. (tmp_inout(i,1) .ne. -999) )&
            Link_V(Link_location(i,1)) = tmp_inout(i,1)
         if( (Link_location(i,2) .gt. 0) .and. (tmp_inout(i,2) .ne. -999) )&
            Link_V(Link_location(i,2)) = tmp_inout(i,2)
         if((Link_location(i,jy-1) .gt. 0) .and. (tmp_inout(i,jy-1) .ne. -999) ) &
            Link_V(Link_location(i,jy-1)) = tmp_inout(i,jy-1)
         if((Link_location(i,jy) .gt. 0) .and. (tmp_inout(i,jy) .ne. -999) ) &
            Link_V(Link_location(i,jy)) = tmp_inout(i,jy)
      enddo
   end subroutine MPP_CHANNEL_COM_INT


   subroutine print_2(unit,in,fm)
      integer unit
      character(len=*) fm
      real  buf2(global_nx,global_ny),&
         in(local_nx,local_ny)
      call write_IO_real(in,buf2)
      if(my_id.eq.IO_id) write(unit,*) buf2
   end subroutine print_2

   subroutine print_rt_2(unit,in)
      integer unit
      real  buf2(global_nx,global_ny),&
         in(local_nx,local_ny)
      call write_IO_real(in,buf2)
      if(my_id.eq.IO_id) write(unit,*) buf2
   end subroutine print_rt_2

   subroutine mpp_land_max_int1(v)
      implicit none
      integer v, r1, max
      integer i, ierr, tag
      if(my_id .eq. IO_id) then
         max = v
         do i = 0, numprocs - 1
            if(i .ne. my_id) then
               !block receive  from other node.
               tag = 101
               call MPI_Recv(r1,1,MPI_INTEGER,i, &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)
               if(max <= r1) max = r1
            end if
         end do
      else
         tag =  101
         call MPI_Send(v,1,MPI_INTEGER, IO_id,     &
            tag,HYDRO_COMM_WORLD,ierr)
      end if
      call mpp_land_bcast_int1(max)
      v = max
   end subroutine mpp_land_max_int1

   subroutine mpp_land_max_real1(v)
      implicit none
      real v, r1, max
      integer i, ierr, tag
      if(my_id .eq. IO_id) then
         max = v
         do i = 0, numprocs - 1
            if(i .ne. my_id) then
               !block receive  from other node.
               tag = 101
               call MPI_Recv(r1,1,MPI_REAL,i, &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)
               if(max <= r1) max = r1
            end if
         end do
      else
         tag =  101
         call MPI_Send(v,1,MPI_REAL, IO_id,     &
            tag,HYDRO_COMM_WORLD,ierr)
      end if
      call mpp_land_bcast_real1(max)
      v = max
   end subroutine mpp_land_max_real1

   subroutine mpp_same_int1(v)
      implicit none
      integer v,r1
      integer i, ierr, tag
      if(my_id .eq. IO_id) then
         do i = 0, numprocs - 1
            if(i .ne. my_id) then
               !block receive  from other node.
               tag = 109
               call MPI_Recv(r1,1,MPI_INTEGER,i, &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)
               if(v .ne. r1) v = -99
            end if
         end do
      else
         tag =  109
         call MPI_Send(v,1,MPI_INTEGER, IO_id,     &
            tag,HYDRO_COMM_WORLD,ierr)
      end if
      call mpp_land_bcast_int1(v)
   end subroutine mpp_same_int1



   subroutine write_chanel_real(v,map_l2g,gnlinks,nlinks,g_v)
      implicit none
      integer  gnlinks,nlinks, map_l2g(nlinks)
      real recv(nlinks), v(nlinks)
      ! real g_v(gnlinks), tmp_v(gnlinks)
      integer i, ierr, tag, k
      integer length, node, message_len
      integer,allocatable,dimension(:) :: tmp_map
      real, allocatable, dimension(:) :: tmp_v
      real, dimension(:) :: g_v

      if(my_id .eq. io_id) then
         allocate(tmp_map(gnlinks))
         allocate(tmp_v(gnlinks))
         if(nlinks .le. 0) then
            tmp_map = -999
         else
            tmp_map(1:nlinks) = map_l2g(1:nlinks)
         endif
      else
         allocate(tmp_map(1))
         allocate(tmp_v(1))
      endif

      if(my_id .eq. IO_id) then
         do i = 0, numprocs - 1
            message_len = mpp_nlinks(i+1)
            if(i .ne. my_id) then
               !block receive  from other node.

               tag = 109
               call MPI_Recv(tmp_map(1:message_len),message_len,MPI_INTEGER,i, &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)
               tag = 119

               call MPI_Recv(tmp_v(1:message_len),message_len,MPI_REAL,i,  &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)

               do k = 1,message_len
                  node = tmp_map(k)
                  if(node .gt. 0) then
                     g_v(node) = tmp_v(k)
                  else
#ifdef HYDRO_D
                     write(6,*) "Maping infor k=",k," node=", node
#endif
                  endif
               enddo
            else
               do k = 1,nlinks
                  node = map_l2g(k)
                  if(node .gt. 0) then
                     g_v(node) = v(k)
                  else
#ifdef HYDRO_D
                     write(6,*) "local Maping infor k=",k," node=",node
#endif
                  endif
               enddo
            end if

         end do
      else
         tag =  109
         call MPI_Send(map_l2g,nlinks,MPI_INTEGER, IO_id,     &
            tag,HYDRO_COMM_WORLD,ierr)
         tag = 119
         call MPI_Send(v,nlinks,MPI_REAL,IO_id,   &
            tag,HYDRO_COMM_WORLD,ierr)

      end if
      if(allocated(tmp_map)) deallocate(tmp_map)
      if(allocated(tmp_v)) deallocate(tmp_v)
   end subroutine write_chanel_real

   subroutine write_chanel_int(v,map_l2g,gnlinks,nlinks,g_v)
      implicit none
      integer gnlinks,nlinks, map_l2g(nlinks)
      integer ::  recv(nlinks), v(nlinks)
      integer, allocatable, dimension(:) :: tmp_map , tmp_v
      integer, dimension(:) :: g_v
      integer i, ierr, tag, k
      integer length, node, message_len

      if(my_id .eq. io_id) then
         allocate(tmp_map(gnlinks))
         allocate(tmp_v(gnlinks))
         if(nlinks .le. 0) then
            tmp_map = -999
         else
            tmp_map(1:nlinks) = map_l2g(1:nlinks)
         endif
      else
         allocate(tmp_map(1))
         allocate(tmp_v(1))
      endif


      if(my_id .eq. IO_id) then
         do i = 0, numprocs - 1
            message_len = mpp_nlinks(i+1)
            if(i .ne. my_id) then
               !block receive  from other node.

               tag = 109
               call MPI_Recv(tmp_map(1:message_len),message_len,MPI_INTEGER,i, &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)
               tag = 119

               call MPI_Recv(tmp_v(1:message_len),message_len,MPI_INTEGER,i,  &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)

               do k = 1,message_len
                  if(tmp_map(k) .gt. 0) then
                     node = tmp_map(k)
                     g_v(node) = tmp_v(k)
                  else
#ifdef HYDRO_D
                     write(6,*) "Maping infor k=",k," node=",tmp_v(k)
#endif
                  endif
               enddo
            else
               do k = 1,nlinks
                  if(map_l2g(k) .gt. 0) then
                     node = map_l2g(k)
                     g_v(node) = v(k)
                  else
#ifdef HYDRO_D
                     write(6,*) "Maping infor k=",k," node=",map_l2g(k)
#endif
                  endif
               enddo
            end if

         end do
      else
         tag =  109
         call MPI_Send(map_l2g,nlinks,MPI_INTEGER, IO_id,     &
            tag,HYDRO_COMM_WORLD,ierr)
         tag = 119
         call MPI_Send(v,nlinks,MPI_INTEGER,IO_id,   &
            tag,HYDRO_COMM_WORLD,ierr)
      end if
      if(allocated(tmp_map)) deallocate(tmp_map)
      if(allocated(tmp_v)) deallocate(tmp_v)
   end subroutine write_chanel_int

   subroutine write_chanel_int8(v,map_l2g,gnlinks,nlinks,g_v)
      implicit none
      integer gnlinks,nlinks, map_l2g(nlinks)
      integer(kind=int64) ::  recv(nlinks), v(nlinks)
      integer(kind=int64), allocatable, dimension(:) :: tmp_v
      integer, allocatable, dimension(:) :: tmp_map
      integer(kind=int64), dimension(:) :: g_v
      integer i, ierr, tag, k
      integer length, node, message_len

      if(my_id .eq. io_id) then
         allocate(tmp_map(gnlinks))
         allocate(tmp_v(gnlinks))
         if(nlinks .le. 0) then
            tmp_map = -999
         else
            tmp_map(1:nlinks) = map_l2g(1:nlinks)
         endif
      else
         allocate(tmp_map(1))
         allocate(tmp_v(1))
      endif


      if(my_id .eq. IO_id) then
         do i = 0, numprocs - 1
            message_len = mpp_nlinks(i+1)
            if(i .ne. my_id) then
               !block receive  from other node.

               tag = 109
               call MPI_Recv(tmp_map(1:message_len),message_len,MPI_INTEGER,i, &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)
               tag = 119
               call MPI_Recv(tmp_v(1:message_len),message_len,MPI_INTEGER8,i,  &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)

               do k = 1,message_len
                  if(tmp_map(k) .gt. 0) then
                     node = tmp_map(k)
                     g_v(node) = tmp_v(k)
                  else
#ifdef HYDRO_D
                     write(6,*) "Maping infor k=",k," node=",tmp_v(k)
#endif
                  endif
               enddo
            else
               do k = 1,nlinks
                  if(map_l2g(k) .gt. 0) then
                     node = map_l2g(k)
                     g_v(node) = v(k)
                  else
#ifdef HYDRO_D
                     write(6,*) "Maping infor k=",k," node=",map_l2g(k)
#endif
                  endif
               enddo
            end if

         end do
      else
         tag =  109
         call MPI_Send(map_l2g,nlinks,MPI_INTEGER, IO_id,     &
            tag,HYDRO_COMM_WORLD,ierr)
         tag = 119
         call MPI_Send(v,nlinks,MPI_INTEGER8,IO_id,   &
            tag,HYDRO_COMM_WORLD,ierr)
      end if
      if(allocated(tmp_map)) deallocate(tmp_map)
      if(allocated(tmp_v)) deallocate(tmp_v)
   end subroutine write_chanel_int8


   subroutine write_lake_real(v,nodelist_in,nlakes)
      implicit none
      real recv(nlakes), v(nlakes)
      integer nodelist(nlakes), nlakes, nodelist_in(nlakes)
      integer i, ierr, tag, k
      integer length, node

      nodelist = nodelist_in
      if(my_id .eq. IO_id) then
         do i = 0, numprocs - 1
            if(i .ne. my_id) then
               !block receive  from other node.
               tag = 129
               call MPI_Recv(nodelist,nlakes,MPI_INTEGER,i, &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)
               tag = 139
               call MPI_Recv(recv(:),nlakes,MPI_REAL,i,  &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)

               do k = 1,nlakes
                  if(nodelist(k) .gt. -99) then
                     node = nodelist(k)
                     v(node) = recv(node)
                  endif
               enddo
            end if
         end do
      else
         tag =  129
         call MPI_Send(nodelist,nlakes,MPI_INTEGER, IO_id,     &
            tag,HYDRO_COMM_WORLD,ierr)
         tag = 139
         call MPI_Send(v,nlakes,MPI_REAL,IO_id,   &
            tag,HYDRO_COMM_WORLD,ierr)
      end if
   end subroutine write_lake_real


   subroutine write_lake_char(v,nodelist_in,nlakes)
      implicit none
      character(len=256) recv(nlakes), v(nlakes)
      integer nodelist(nlakes), nlakes, nodelist_in(nlakes)
      integer i, ierr, tag, k, in_len
      integer length, node

      in_len = size(v, 1)*len(v)

      nodelist = nodelist_in
      if(my_id .eq. IO_id) then
         do i = 0, numprocs - 1
            if(i .ne. my_id) then
               !block receive  from other node.
               tag = 129
               call MPI_Recv(nodelist,nlakes,MPI_INTEGER,i, &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)
               tag = 139
               call MPI_Recv(recv(:),in_len,MPI_CHARACTER,i,  &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)

               do k = 1,nlakes
                  if(nodelist(k) .gt. -99) then
                     node = nodelist(k)
                     v(node) = recv(node)
                  endif
               enddo
            end if
         end do
      else
         tag =  129
         call MPI_Send(nodelist,nlakes,MPI_INTEGER, IO_id,     &
            tag,HYDRO_COMM_WORLD,ierr)
         tag = 139
         call MPI_Send(v,in_len,MPI_CHARACTER,IO_id,   &
            tag,HYDRO_COMM_WORLD,ierr)
      end if
   end subroutine write_lake_char


   subroutine read_rst_crt_r(unit,out,size)
      implicit none
      integer unit, size, ierr,ierr2
      real  out(size),out1(size)
      if(my_id.eq.IO_id) then
         read(unit,IOSTAT=ierr2,end=99) out1
         if(ierr2.eq.0) out=out1
      endif
99    continue
      call mpp_land_bcast_int1(ierr2)
      if(ierr2 .ne. 0) return
      call MPI_Bcast(out,size,MPI_REAL,   &
         IO_id,HYDRO_COMM_WORLD,ierr)
   end subroutine read_rst_crt_r

   subroutine write_rst_crt_r(unit,cd,map_l2g,gnlinks,nlinks)
      integer :: unit,gnlinks,nlinks,map_l2g(nlinks)
      real cd(nlinks)
      real g_cd (gnlinks)
      call write_chanel_real(cd,map_l2g,gnlinks,nlinks, g_cd)
      write(unit) g_cd
   end subroutine write_rst_crt_r

   subroutine sum_int1d(vin,nsize)
      implicit none
      integer nsize,i,j,tag,ierr
      integer, dimension(nsize):: vin,recv
      tag = 319
      if(nsize .le. 0) return
      if(my_id .eq. IO_id) then
         do i = 0, numprocs - 1
            if(i .ne. my_id) then
               call MPI_Recv(recv,nsize,MPI_INTEGER,i,  &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)
               vin(:) = vin(:) + recv(:)
            endif
         end do
      else
         call MPI_Send(vin,nsize,MPI_INTEGER,IO_id,   &
            tag,HYDRO_COMM_WORLD,ierr)
      endif
      call mpp_land_bcast_int1d(vin)
   end subroutine sum_int1d

   subroutine combine_int1d(vin,nsize, flag)
      implicit none
      integer nsize,i,j,tag,ierr, flag, k
      integer, dimension(nsize):: vin,recv
      tag = 319
      if(nsize .le. 0) return
      if(my_id .eq. IO_id) then
         do i = 0, numprocs - 1
            if(i .ne. my_id) then
               call MPI_Recv(recv,nsize,MPI_INTEGER,i,  &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)
               do k = 1, nsize
                  if(recv(k) .ne. flag) then
                     vin(k) = recv(k)
                  endif
               enddo
            endif
         end do
      else
         call MPI_Send(vin,nsize,MPI_INTEGER,IO_id,   &
            tag,HYDRO_COMM_WORLD,ierr)
      endif
      call mpp_land_bcast_int1d(vin)
   end subroutine combine_int1d

   subroutine combine_int8_1d(vin,nsize, flag)
      implicit none
      integer nsize,i,j,tag,ierr, flag, k
      integer(kind=int64), dimension(nsize):: vin,recv
      tag = 319
      if(nsize .le. 0) return
      if(my_id .eq. IO_id) then
         do i = 0, numprocs - 1
            if(i .ne. my_id) then
               call MPI_Recv(recv,nsize,MPI_INTEGER8,i,  &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)
               do k = 1, nsize
                  if(recv(k) .ne. flag) then
                     vin(k) = recv(k)
                  endif
               enddo
            endif
         end do
      else
         call MPI_Send(vin,nsize,MPI_INTEGER8,IO_id,   &
            tag,HYDRO_COMM_WORLD,ierr)
      endif
      call mpp_land_bcast_int8_1d(vin)
   end subroutine combine_int8_1d

   subroutine sum_real1d(vin,nsize)
      implicit none
      integer  :: nsize
      real,dimension(nsize) :: vin
      real*8,dimension(nsize) :: vin8
      vin8=vin
      call sum_real8(vin8,nsize)
      vin=vin8
   end subroutine sum_real1d

   subroutine sum_real8(vin,nsize)
      implicit none
      integer nsize,i,j,tag,ierr
      real*8, dimension(nsize):: vin,recv
      real, dimension(nsize):: v
      tag = 319
      if(my_id .eq. IO_id) then
         do i = 0, numprocs - 1
            if(i .ne. my_id) then
               call MPI_Recv(recv,nsize,MPI_DOUBLE_PRECISION,i,  &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)
               vin(:) = vin(:) + recv(:)
            endif
         end do
         v = vin
      else
         call MPI_Send(vin,nsize,MPI_DOUBLE_PRECISION,IO_id,   &
            tag,HYDRO_COMM_WORLD,ierr)
      endif
      call mpp_land_bcast_real(nsize,v)
      vin = v
   end subroutine sum_real8

!  subroutine get_globalDim(ix,g_ix)
!     implicit none
!     integer ix,g_ix, ierr
!
!     if ( my_id .eq. IO_id ) then
!           g_ix = ix
!        call MPI_Reduce( MPI_IN_PLACE, g_ix, 4, MPI_INTEGER, &
!             MPI_SUM, 0, HYDRO_COMM_WORLD, ierr )
!     else
!        call MPI_Reduce( ix,       0,      4, MPI_INTEGER, &
!             MPI_SUM,  0, HYDRO_COMM_WORLD, ierr )
!     endif
!      call mpp_land_bcast_int1(g_ix)
!
!
!  end subroutine get_globalDim

   subroutine gather_1d_real_tmp(vl,s_in,e_in,vg,sg)
      integer sg, s,e, size, s_in, e_in
      integer index_s(2)
      integer tag, ierr,i
!   s: start index, e: end index
      real  vl(e_in-s_in+1), vg(sg)
      s = s_in
      e = e_in

      if(my_id .eq. IO_id) then
         vg(s:e) = vl
      end if

      index_s(1) = s
      index_s(2) = e
      size = e - s + 1

      if(my_id .eq. IO_id) then
         do i = 0, numprocs - 1
            if(i .ne. my_id) then
               !block receive  from other node.
               tag = 202
               call MPI_Recv(index_s,2,MPI_INTEGER,i, &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)

               tag = 203
               e = index_s(2)
               s = index_s(1)
               size = e - s + 1
               call MPI_Recv(vg(s:e),size,MPI_REAL,  &
                  i,tag,HYDRO_COMM_WORLD,mpp_status,ierr)
            endif
         end do
      else
         tag =  202
         call MPI_Send(index_s,2,MPI_INTEGER, IO_id,     &
            tag,HYDRO_COMM_WORLD,ierr)

         tag =  203
         call MPI_Send(vl,size,MPI_REAL,IO_id,   &
            tag,HYDRO_COMM_WORLD,ierr)
      end if

   end  subroutine gather_1d_real_tmp

   subroutine sum_real1(inout)
      implicit none
      real:: inout, send
      integer :: ierr
      send = inout
      call MPI_Allreduce(send,inout,1,MPI_REAL,MPI_SUM,HYDRO_COMM_WORLD,ierr)
   end subroutine sum_real1

   subroutine sum_double(inout)
      implicit none
      real*8:: inout, send
      integer :: ierr
      send = inout
      !yw call MPI_Allreduce(send,inout,1,MPI_DOUBLE,MPI_SUM,HYDRO_COMM_WORLD,ierr)
      call MPI_Allreduce(send,inout,1,MPI_DOUBLE_PRECISION,MPI_SUM,HYDRO_COMM_WORLD,ierr)
   end subroutine sum_double

   subroutine mpp_chrt_nlinks_collect(nlinks)
      ! collect the nlinks
      implicit none
      integer :: nlinks
      integer :: i, ierr, status, tag
      allocate(mpp_nlinks(numprocs),stat = status)
      tag = 138
      mpp_nlinks = 0
      if(my_id .eq. IO_id) then
         do i = 0,numprocs -1
            if(i .ne. my_id) then
               call MPI_Recv(mpp_nlinks(i+1),1,MPI_INTEGER,i, &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)
            else
               mpp_nlinks(i+1) = 0
            end if
         end do
      else
         call MPI_Send(nlinks,1,MPI_INTEGER, IO_id,     &
            tag,HYDRO_COMM_WORLD,ierr)
      endif


   end subroutine mpp_chrt_nlinks_collect

   subroutine  getLocalXY(ix,jx,startx,starty,endx,endy)
!!! this is for NoahMP only
      implicit none
      integer:: ix,jx,startx,starty,endx,endy
      startx = local_startx
      starty = local_starty
      endx = startx + ix -1
      endy = starty + jx -1
   end subroutine getLocalXY

   subroutine check_landreal1(unit, inVar)
      implicit none
      integer :: unit
      real :: inVar
      if(my_id .eq. IO_id) then
         write(unit,*) inVar
         call flush(unit)
      endif
   end subroutine check_landreal1

   subroutine check_landreal1d(unit, inVar)
      implicit none
      integer :: unit
      real :: inVar(:)
      if(my_id .eq. IO_id) then
         write(unit,*) inVar
         call flush(unit)
      endif
   end subroutine check_landreal1d
   subroutine check_landreal2d(unit, inVar)
      implicit none
      integer :: unit
      real :: inVar(:,:)
      real :: g_var(global_nx,global_ny)
      call write_io_real(inVar,g_var)
      if(my_id .eq. IO_id) then
         write(unit,*) g_var
         call flush(unit)
      endif
   end subroutine check_landreal2d

   subroutine check_landreal3d(unit, inVar)
      implicit none
      integer :: unit, k, klevel
      real :: inVar(:,:,:)
      real :: g_var(global_nx,global_ny)
      klevel = size(inVar,2)
      do k = 1, klevel
         call write_io_real(inVar(:,k,:),g_var)
         if(my_id .eq. IO_id) then
            write(unit,*) g_var
            call flush(unit)
         endif
      end do
   end subroutine check_landreal3d

   subroutine mpp_collect_1d_int(nlinks,vinout)
      ! collect the nlinks
      implicit none
      integer :: nlinks
      integer :: i, ierr, status, tag
      integer, dimension(nlinks) :: vinout
      integer, dimension(nlinks) :: buf
      tag = 139
      if(my_id .eq. IO_id) then
         do i = 0,numprocs -1
            if(i .ne. my_id) then
               call MPI_Recv(buf,nlinks,MPI_INTEGER,i, &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)
               vinout = vinout + buf
            end if
         end do
      else
         call MPI_Send(vinout,nlinks,MPI_INTEGER, IO_id,     &
            tag,HYDRO_COMM_WORLD,ierr)
      endif
      call mpp_land_bcast_int1d(vinout)

   end subroutine mpp_collect_1d_int

   subroutine mpp_collect_1d_int_mem(nlinks,vinout)
      ! consider the memory and big size data transport
      ! collect the nlinks
      implicit none
      integer :: nlinks
      integer :: i, ierr, status, tag
      integer, dimension(nlinks) :: vinout, tmpIn
      integer, dimension(nlinks) :: buf
      integer :: lsize, k,m
      integer, allocatable, dimension(:) :: tmpBuf

      if(my_id .eq. IO_id) then
         allocate (tmpBuf(nlinks))
         do i = 0,numprocs -1
            if(i .ne. my_id) then
               tag = 120
               call MPI_Recv(lsize,1,MPI_INTEGER,i, &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)
               if(lsize .gt. 0) then
                  tag = 121
                  call MPI_Recv(tmpBuf(1:lsize),lsize,MPI_INTEGER,i, &
                     tag,HYDRO_COMM_WORLD,mpp_status,ierr)
                  do k = 1, lsize
                     m = tmpBuf(k)
                     vinout(m) = 1
                  end do
               endif
            end if
         end do
         if(allocated(tmpBuf)) deallocate(tmpBuf)
      else
         lsize = 0
         do k = 1, nlinks
            if(vinout(k) .gt. 0) then
               lsize = lsize + 1
               tmpIn(lsize) = k
            end if
         end do
         tag = 120
         call MPI_Send(lsize,1,MPI_INTEGER, IO_id,     &
            tag,HYDRO_COMM_WORLD,ierr)
         if(lsize .gt. 0) then
            tag = 121
            call MPI_Send(tmpIn(1:lsize),lsize,MPI_INTEGER, IO_id,     &
               tag,HYDRO_COMM_WORLD,ierr)
         endif
      endif
      call mpp_land_bcast_int1d(vinout)

   end subroutine mpp_collect_1d_int_mem

   subroutine updateLake_seqInt(in,nsize,in0)
      implicit none
      integer :: nsize
      integer, dimension(nsize) :: in
      integer, dimension(nsize) :: tmp
      integer, dimension(:) :: in0
      integer tag, i, status, ierr, k
      if(nsize .le. 0) return

      tag = 29
      if(my_id .ne. IO_id) then
         call MPI_Send(in,nsize,MPI_INTEGER, IO_id,     &
            tag,HYDRO_COMM_WORLD,ierr)
      else
         do i = 0, numprocs - 1
            if(i .ne. IO_id) then
               call MPI_Recv(tmp,nsize,&
                  MPI_INTEGER,i,tag,HYDRO_COMM_WORLD,mpp_status,ierr)
               do k = 1, nsize
                  if(in0(k) .ne. tmp(k)) in(k) = tmp(k)
               end do
            end if
         end do
      end if
      call mpp_land_bcast_int1d(in)

   end subroutine updateLake_seqInt

   subroutine updateLake_seqInt8(in,nsize,in0)
      implicit none
      integer :: nsize
      integer(kind=int64), dimension(nsize) :: in
      integer(kind=int64), dimension(nsize) :: tmp
      integer(kind=int64), dimension(:) :: in0
      integer tag, i, status, ierr, k
      if(nsize .le. 0) return

      tag = 29
      if(my_id .ne. IO_id) then
         call MPI_Send(in,nsize,MPI_INTEGER8, IO_id,     &
            tag,HYDRO_COMM_WORLD,ierr)
      else
         do i = 0, numprocs - 1
            if(i .ne. IO_id) then
               call MPI_Recv(tmp,nsize,&
                  MPI_INTEGER8,i,tag,HYDRO_COMM_WORLD,mpp_status,ierr)
               do k = 1, nsize
                  if(in0(k) .ne. tmp(k)) in(k) = tmp(k)
               end do
            end if
         end do
      end if
      call mpp_land_bcast_int8_1d(in)

   end subroutine updateLake_seqInt8


   subroutine updateLake_seq(in,nsize,in0)
      implicit none

      integer :: nsize
      real, dimension(:), intent(inout), asynchronous :: in
      real, dimension(:), intent(in) :: in0

      real, dimension(nsize) :: tmp
      real, dimension(:), allocatable, asynchronous :: prev
      real, dimension(:), allocatable :: adjustment
      logical new
      integer tag, i, status, ierr, k

      if (nsize .le. 0) return

      allocate(adjustment(nsize))
      allocate(prev(nsize))

      if (my_id == IO_id) prev = in0
      call MPI_Bcast(prev, nsize, MPI_REAL, IO_id, HYDRO_COMM_WORLD, ierr)

      if (my_id == IO_id) then
         adjustment = in
      else
         adjustment = in - prev
      end if

      call MPI_Allreduce(adjustment, in, nsize, MPI_REAL, MPI_SUM, HYDRO_COMM_WORLD, ierr)  ! TODO: check ierr!

      deallocate(adjustment)
      deallocate(prev)

   end subroutine updateLake_seq


   subroutine updateLake_seq_char(in,nsize,in0)
      implicit none
      integer :: nsize
      character(len=256), dimension(nsize) :: in
      character(len=256), dimension(nsize) :: tmp
      character(len=256), dimension(:) :: in0
      integer tag, i, status, ierr, k, in_len
      if(nsize .le. 0) return

      in_len = size(in, 1)*len(in)

      tag = 29
      if(my_id .ne. IO_id) then
         call MPI_Send(in,in_len,MPI_CHARACTER, IO_id,     &
            tag,HYDRO_COMM_WORLD,ierr)
      else
         do i = 0, numprocs - 1
            if(i .ne. IO_id) then
               call MPI_Recv(tmp,in_len,&
                  MPI_CHARACTER,i,tag,HYDRO_COMM_WORLD,mpp_status,ierr)
               do k = 1, nsize
                  if(in0(k) .ne. tmp(k)) in(k) = tmp(k)
               end do
            end if
         end do
      end if
      call mpp_land_bcast_char1d(in)

   end subroutine updateLake_seq_char


   subroutine updateLake_grid(in,nsize,lake_index)
      implicit none
      integer :: nsize
      real, dimension(nsize) :: in
      integer, dimension(nsize) :: lake_index
      real, dimension(nsize) :: tmp
      integer tag, i, status, ierr, k
      if(nsize .le. 0) return

      if(my_id .ne. IO_id) then
         tag = 29
         call MPI_Send(in,nsize,MPI_REAL, IO_id,     &
            tag,HYDRO_COMM_WORLD,ierr)
         tag = 30
         call MPI_Send(lake_index,nsize,MPI_INTEGER, IO_id,     &
            tag,HYDRO_COMM_WORLD,ierr)
      else
         do i = 0, numprocs - 1
            if(i .ne. IO_id) then
               tag = 29
               call MPI_Recv(tmp,nsize,&
                  MPI_REAL,i,tag,HYDRO_COMM_WORLD,mpp_status,ierr)
               tag = 30
               call MPI_Recv(lake_index,nsize,&
                  MPI_INTEGER,i,tag,HYDRO_COMM_WORLD,mpp_status,ierr)
               do k = 1, nsize
                  if(lake_index(k) .gt. 0) in(k) = tmp(k)
               end do
            end if
         end do
      end if
      call mpp_land_bcast_real_1d(in)

   end subroutine updateLake_grid


!subroutine match1dLake:
!global lake. Find the same lake and mark as flag
! default of win is 0
   subroutine match1dLake(vin,nsize,flag)
      implicit none
      integer nsize,i,j,tag,ierr, flag, k
      integer, dimension(nsize):: vin,recv
      tag = 319
      if(nsize .le. 0) return
      if(my_id .eq. IO_id) then
         do i = 0, numprocs - 1
            if(i .ne. my_id) then
               call MPI_Recv(recv,nsize,MPI_INTEGER,i,  &
                  tag,HYDRO_COMM_WORLD,mpp_status,ierr)
               do k = 1, nsize
                  if(recv(k) .eq. flag) vin(k) = flag
                  if(vin(k) .ne. flag) then
                     if(vin(k) .gt. 0 .and. recv(k) .gt. 0) then
                        vin(k) = flag
                     else
                        if(recv(k) .gt. 0) vin(k) = recv(k)
                     endif
                  endif
               end do
            endif
         end do
      else
         call MPI_Send(vin,nsize,MPI_INTEGER,IO_id,   &
            tag,HYDRO_COMM_WORLD,ierr)
      endif
      call mpp_land_bcast_int1d(vin)
   end subroutine match1dLake

   subroutine mpp_land_abort()
      implicit none
      integer ierr
      call MPI_Abort(HYDRO_COMM_WORLD,1,ierr)
   end subroutine mpp_land_abort ! mpp_land_abort

   subroutine mpp_land_sync()
      implicit none
      integer ierr
      call MPI_Barrier( HYDRO_COMM_WORLD ,ierr)
      if(ierr .ne. 0) call mpp_land_abort()
   end subroutine mpp_land_sync ! mpp_land_sync

   subroutine mpp_comm_scalar_real(scalar, fromImage, toImage)
      implicit none
      real,    intent(inout) :: scalar
      integer, intent(in)    :: fromImage, toImage
      integer:: ierr, tag
      tag=2
      if(my_id .eq. fromImage) &
         call MPI_Send(scalar, 1, MPI_REAL, &
         toImage, tag, HYDRO_COMM_WORLD, ierr)
      if(my_id .eq. toImage) &
         call MPI_Recv(scalar, 1, MPI_REAL, &
         fromImage, tag, HYDRO_COMM_WORLD, mpp_status, ierr)
   end subroutine mpp_comm_scalar_real

   subroutine mpp_comm_scalar_char(scalar, fromImage, toImage)
      implicit none
      character(len=*), intent(inout) :: scalar
      integer,          intent(in)    :: fromImage, toImage
      integer:: ierr, tag, length
      tag=2
      length=len(scalar)
      if(my_id .eq. fromImage) &
         call MPI_Send(scalar, length, MPI_CHARACTER, &
         toImage, tag, HYDRO_COMM_WORLD, ierr)
      if(my_id .eq. toImage) &
         call MPI_Recv(scalar, length, MPI_CHARACTER, &
         fromImage, tag, HYDRO_COMM_WORLD, mpp_status, ierr)
   end subroutine mpp_comm_scalar_char


   subroutine mpp_comm_1d_real(vector, fromImage, toImage)
      implicit none
      real,    dimension(:), intent(inout) :: vector
      integer,               intent(in)    :: fromImage, toImage
      integer:: ierr, tag
      integer:: my_id, numprocs
      tag=2
      call MPI_Comm_rank(HYDRO_COMM_WORLD,my_id,ierr)
      call MPI_Comm_size(HYDRO_COMM_WORLD,numprocs,ierr)
      if(numprocs > 1) then
         if(my_id .eq. fromImage) &
            call MPI_Send(vector, size(vector), MPI_REAL, &
            toImage, tag, HYDRO_COMM_WORLD, ierr)
         if(my_id .eq. toImage) &
            call MPI_Recv(vector, size(vector), MPI_REAL, &
            fromImage, tag, HYDRO_COMM_WORLD, mpp_status, ierr)
      endif
   end subroutine mpp_comm_1d_real


   subroutine mpp_comm_1d_char(vector, fromImage, toImage)
      implicit none
      character(len=*), dimension(:), intent(inout) :: vector
      integer,                        intent(in)    :: fromImage, toImage
      integer:: ierr, tag, totalLength
      integer:: my_id,numprocs
      tag=2
      call MPI_Comm_rank(HYDRO_COMM_WORLD,my_id,ierr)
      call MPI_Comm_size(HYDRO_COMM_WORLD,numprocs,ierr)
      totalLength=len(vector(1))*size(vector,1)
      if(numprocs > 1) then
         if(my_id .eq. fromImage) &
            call MPI_Send(vector, totalLength, MPI_CHARACTER, &
            toImage, tag, HYDRO_COMM_WORLD, ierr)
         if(my_id .eq. toImage) &
            call MPI_Recv(vector, totalLength, MPI_CHARACTER, &
            fromImage, tag, HYDRO_COMM_WORLD, mpp_status, ierr)
      endif
   end subroutine mpp_comm_1d_char


!===================================================================================================
! phase 49 (HYDRT): GPU routing path switch + device halo exchange (pack/unpack on the device).
! hydro_gpu_enabled(): .true. when compiled with OpenACC and env HYDRO_GPU_FORCE_HOST is not "1".
! MPP_LAND_COM_REAL_DEV / _REAL8_DEV / _INTEGER_DEV have the semantics of MPP_LAND_COM_REAL / _REAL8 /
! _INTEGER (flag 99 = copy the halo, any other flag = sum the two overlap lines).
! phase 49 (FIX49): all three are one-array cases of MPP_LAND_COM_GRP_DEV, which exchanges several arrays
! (and all their layers) with one message per neighbour and direction (LR then UB, same per-array
! operation order), one pack/unpack kernel per step, device-resident (non-managed) buffers and GPU-aware
! MPI, so neither the host nor MPI ever touches managed memory here.
!===================================================================================================
   logical function hydro_gpu_enabled()
      implicit none
      character(len=8) :: envv
      integer :: envlen, envstat
      if (.not. hydro_gpu_checked) then
#ifdef _OPENACC
         hydro_gpu_flag = .true.
         envv = ' '
         envlen = 0
         call get_environment_variable('HYDRO_GPU_FORCE_HOST', envv, envlen, envstat)
         if (envstat .eq. 0 .and. envlen .gt. 0) then
            if (envv(1:1) .eq. '1') hydro_gpu_flag = .false.
         end if
#else
         hydro_gpu_flag = .false.
#endif
         hydro_gpu_checked = .true.
         call hdv_nil_ensure()
         if (my_id .eq. IO_id) write(6,*) 'WRF-Hydro routing on GPU (HYDRO_GPU_FORCE_HOST=1 selects host): ', &
            hydro_gpu_flag
      end if
      hydro_gpu_enabled = hydro_gpu_flag
   end function hydro_gpu_enabled

   subroutine hdv_nil_ensure()
      implicit none
      if (.not. allocated(hdv_nil4)) allocate(hdv_nil4(1))
      if (.not. allocated(hdv_nil8)) allocate(hdv_nil8(1))
      if (.not. allocated(hdv_nili)) allocate(hdv_nili(1))
   end subroutine hdv_nil_ensure

   ! Message buffers: host malloc (NOT managed under -gpu=mem:managed) + !$acc enter data create, so the
   ! kernels and the GPU-aware MPI (host_data use_device) only ever use the device copy; the host copy
   ! is never touched. Grow-only; nw = needed capacity in 8-byte words.
   subroutine hdvb_ensure(nw)
      implicit none
      integer, intent(in) :: nw
      integer :: k, ncap
      if (nw .le. hdvb_cap) return
      if (hdvb_cap .gt. 0) then
!$acc exit data delete(hdvb_s1_8, hdvb_s2_8, hdvb_r1_8, hdvb_r2_8)
         do k = 1, 4
            call hdv_c_free(hdvb_p(k))
         end do
      end if
      ncap = max(nw, 2*hdvb_cap, 4096)
      do k = 1, 4
         hdvb_p(k) = hdv_c_malloc(int(ncap, c_size_t) * 8_c_size_t)
         if (.not. c_associated(hdvb_p(k))) then
            write(6,*) 'FATAL ERROR: hdvb_ensure: malloc failed for the device halo buffers, words =', ncap
            call mpp_land_abort()
         end if
      end do
      call c_f_pointer(hdvb_p(1), hdvb_s1_8, [ncap])
      call c_f_pointer(hdvb_p(1), hdvb_s1_4, [2*ncap])
      call c_f_pointer(hdvb_p(2), hdvb_s2_8, [ncap])
      call c_f_pointer(hdvb_p(2), hdvb_s2_4, [2*ncap])
      call c_f_pointer(hdvb_p(3), hdvb_r1_8, [ncap])
      call c_f_pointer(hdvb_p(3), hdvb_r1_4, [2*ncap])
      call c_f_pointer(hdvb_p(4), hdvb_r2_8, [ncap])
      call c_f_pointer(hdvb_p(4), hdvb_r2_4, [2*ncap])
!$acc enter data create(hdvb_s1_8, hdvb_s2_8, hdvb_r1_8, hdvb_r2_8)
      hdvb_cap = ncap
   end subroutine hdvb_ensure

   ! ---- one kernel for all arrays and layers of a coalesced halo message ------------------------
   ! Line q of array a = column a(q,:,l) (lr) or row a(:,q,l) (.not. lr); p = position along the line.
   ! Buffer layout (both views of one buffer): real*8 slots first, element (m-1)*w*len + t*len + p;
   ! then the real slots, real-view element off4 + (m-1)*w*len + t*len + p with off4 = 2*l8*w*len.
   ! op 1 pack  : if doa  buffer a <- lines qa..qa+w-1 ; if dob  buffer b <- lines qb..qb+w-1
   ! op 2 unpack: if doa  lines qa..qa+w-1 <- buffer a ; if dob  lines qb..qb+w-1 <- buffer b
   ! op 3 sum   : lines qa..qa+w-1 = lines + buffer a (same expression as a(1,:)+data_r(1,:)), then
   !              buffer b <- the summed lines (the original re-pack of the summed lines)
   ! Every thread owns one (array, layer, position): no two threads touch the same element.
   subroutine hdvg_k(op, lr, nx, ny, w, qa, doa, qb, dob, &
                     n1,a1, n2,a2, n3,a3, n4,a4, n5,a5, n6,a6, n7,a7, m1,d1, m2,d2, &
                     ba4, ba8, bb4, bb8, ncap)
      implicit none
      integer, intent(in) :: op, nx, ny, w, qa, qb, ncap
      logical, intent(in) :: lr, doa, dob
      integer, intent(in) :: n1, n2, n3, n4, n5, n6, n7, m1, m2
      real :: a1(nx,ny,n1)
      real :: a2(nx,ny,n2)
      real :: a3(nx,ny,n3)
      real :: a4(nx,ny,n4)
      real :: a5(nx,ny,n5)
      real :: a6(nx,ny,n6)
      real :: a7(nx,ny,n7)
      real*8 :: d1(nx,ny,m1)
      real*8 :: d2(nx,ny,m2)
      real :: ba4(2*ncap), bb4(2*ncap)
      real*8 :: ba8(ncap), bb8(ncap)
      integer :: len, l4, l8, k1, k2, k3, k4, k5, k6, off4
      integer :: m, p, t, s, l, e0, e, ia, ja, ib, jb

      if (lr) then
         len = ny
      else
         len = nx
      end if
      k1 = n1
      k2 = k1 + n2
      k3 = k2 + n3
      k4 = k3 + n4
      k5 = k4 + n5
      k6 = k5 + n6
      l4 = k6 + n7
      l8 = m1 + m2
      off4 = 2*l8*w*len
      if (l4 + l8 .eq. 0) return
!$acc parallel loop gang vector collapse(2) default(present) present(ba4, ba8, bb4, bb8) async(1) &
!$acc   private(t, s, l, e0, e, ia, ja, ib, jb)
      do m = 1, l4 + l8
         do p = 1, len
            if (m .le. l4) then
               e0 = off4 + (m-1)*w*len + p
               if (m .le. k1) then
                  s = 1
                  l = m
               else if (m .le. k2) then
                  s = 2
                  l = m - k1
               else if (m .le. k3) then
                  s = 3
                  l = m - k2
               else if (m .le. k4) then
                  s = 4
                  l = m - k3
               else if (m .le. k5) then
                  s = 5
                  l = m - k4
               else if (m .le. k6) then
                  s = 6
                  l = m - k5
               else
                  s = 7
                  l = m - k6
               end if
            else
               e0 = (m-l4-1)*w*len + p
               if (m - l4 .le. m1) then
                  s = 8
                  l = m - l4
               else
                  s = 9
                  l = m - l4 - m1
               end if
            end if
!$acc loop seq
            do t = 0, w-1
               e = e0 + t*len
               if (lr) then
                  ia = qa + t
                  ja = p
                  ib = qb + t
                  jb = p
               else
                  ia = p
                  ja = qa + t
                  ib = p
                  jb = qb + t
               end if
               select case (s)
             case (1)
                if (op .eq. 1) then
                   if (doa) ba4(e) = a1(ia,ja,l)
                   if (dob) bb4(e) = a1(ib,jb,l)
                else if (op .eq. 2) then
                   if (doa) a1(ia,ja,l) = ba4(e)
                   if (dob) a1(ib,jb,l) = bb4(e)
                else
                   a1(ia,ja,l) = a1(ia,ja,l) + ba4(e)
                   bb4(e) = a1(ia,ja,l)
                end if
             case (2)
                if (op .eq. 1) then
                   if (doa) ba4(e) = a2(ia,ja,l)
                   if (dob) bb4(e) = a2(ib,jb,l)
                else if (op .eq. 2) then
                   if (doa) a2(ia,ja,l) = ba4(e)
                   if (dob) a2(ib,jb,l) = bb4(e)
                else
                   a2(ia,ja,l) = a2(ia,ja,l) + ba4(e)
                   bb4(e) = a2(ia,ja,l)
                end if
             case (3)
                if (op .eq. 1) then
                   if (doa) ba4(e) = a3(ia,ja,l)
                   if (dob) bb4(e) = a3(ib,jb,l)
                else if (op .eq. 2) then
                   if (doa) a3(ia,ja,l) = ba4(e)
                   if (dob) a3(ib,jb,l) = bb4(e)
                else
                   a3(ia,ja,l) = a3(ia,ja,l) + ba4(e)
                   bb4(e) = a3(ia,ja,l)
                end if
             case (4)
                if (op .eq. 1) then
                   if (doa) ba4(e) = a4(ia,ja,l)
                   if (dob) bb4(e) = a4(ib,jb,l)
                else if (op .eq. 2) then
                   if (doa) a4(ia,ja,l) = ba4(e)
                   if (dob) a4(ib,jb,l) = bb4(e)
                else
                   a4(ia,ja,l) = a4(ia,ja,l) + ba4(e)
                   bb4(e) = a4(ia,ja,l)
                end if
             case (5)
                if (op .eq. 1) then
                   if (doa) ba4(e) = a5(ia,ja,l)
                   if (dob) bb4(e) = a5(ib,jb,l)
                else if (op .eq. 2) then
                   if (doa) a5(ia,ja,l) = ba4(e)
                   if (dob) a5(ib,jb,l) = bb4(e)
                else
                   a5(ia,ja,l) = a5(ia,ja,l) + ba4(e)
                   bb4(e) = a5(ia,ja,l)
                end if
             case (6)
                if (op .eq. 1) then
                   if (doa) ba4(e) = a6(ia,ja,l)
                   if (dob) bb4(e) = a6(ib,jb,l)
                else if (op .eq. 2) then
                   if (doa) a6(ia,ja,l) = ba4(e)
                   if (dob) a6(ib,jb,l) = bb4(e)
                else
                   a6(ia,ja,l) = a6(ia,ja,l) + ba4(e)
                   bb4(e) = a6(ia,ja,l)
                end if
             case (7)
                if (op .eq. 1) then
                   if (doa) ba4(e) = a7(ia,ja,l)
                   if (dob) bb4(e) = a7(ib,jb,l)
                else if (op .eq. 2) then
                   if (doa) a7(ia,ja,l) = ba4(e)
                   if (dob) a7(ib,jb,l) = bb4(e)
                else
                   a7(ia,ja,l) = a7(ia,ja,l) + ba4(e)
                   bb4(e) = a7(ia,ja,l)
                end if
             case (8)
                if (op .eq. 1) then
                   if (doa) ba8(e) = d1(ia,ja,l)
                   if (dob) bb8(e) = d1(ib,jb,l)
                else if (op .eq. 2) then
                   if (doa) d1(ia,ja,l) = ba8(e)
                   if (dob) d1(ib,jb,l) = bb8(e)
                else
                   d1(ia,ja,l) = d1(ia,ja,l) + ba8(e)
                   bb8(e) = d1(ia,ja,l)
                end if
             case (9)
                if (op .eq. 1) then
                   if (doa) ba8(e) = d2(ia,ja,l)
                   if (dob) bb8(e) = d2(ib,jb,l)
                else if (op .eq. 2) then
                   if (doa) d2(ia,ja,l) = ba8(e)
                   if (dob) d2(ib,jb,l) = bb8(e)
                else
                   d2(ia,ja,l) = d2(ia,ja,l) + ba8(e)
                   bb8(e) = d2(ia,ja,l)
                end if
             end select
            end do
         end do
      end do
   end subroutine hdvg_k

   ! integer -> real copy over the whole array (in_out_data = data + 0.0)
   subroutine hdv_int2real(d, r, n)
      implicit none
      integer, intent(in) :: n
      integer, intent(in) :: d(n)
      real :: r(n)
      integer :: k
!$acc parallel loop gang vector default(present) async(1)
      do k = 1, n
         r(k) = d(k) + 0.0
      end do
   end subroutine hdv_int2real

   ! real -> integer copy over the whole array (data = in_out_data + 0)
   subroutine hdv_real2int(r, d, n)
      implicit none
      integer, intent(in) :: n
      real, intent(in) :: r(n)
      integer :: d(n)
      integer :: k
!$acc parallel loop gang vector default(present) async(1)
      do k = 1, n
         d(k) = r(k) + 0
      end do
   end subroutine hdv_real2int

   ! ---- coalesced device halo exchange ----------------------------------------------------------
   ! MPP_LAND_COM_GRP_DEV(nx, ny, flag, n1,a1, ..., n6,a6, m1,d1, m2,d2, ni,idata):
   ! the same result as calling, for every array of the list, MPP_LAND_COM_REAL (a1..a6, each layer
   ! l = 1..nk of a(nx,ny,nk)), MPP_LAND_COM_REAL8 (d1, d2) and MPP_LAND_COM_INTEGER (idata if ni = 1)
   ! with the same flag (99 = copy the halo lines, else sum the two overlap lines), because the
   ! arrays are distinct and every array still gets, in the same order, the same operations: LR
   ! (send right/receive left, then send left/receive right) before UB (up, then down); copy: both send
   ! lines packed before the receives, halo lines replaced after; sum: right lines sent, received lines
   ! added to lines 1:2 (same expression), summed lines 1:2 sent left, received lines replace nx-1:nx.
   ! Integer arrays: whole-array int->real, real halo, whole-array real->int as MPP_LAND_COM_INTEGER
   ! (done even without neighbours, as the original). Unused slots: n = 0 with hdv_nil4/8/i.
   ! Differences to MPP_LAND_COM_*: one message per neighbour and direction carries all arrays (MPI_BYTE,
   ! device buffers, GPU-aware MPI, Irecv/Isend/Waitall per step, same tags 11/21/31/41); one kernel per
   ! pack/unpack step; one stream wait before each MPI step and one at the end (host readers follow).
   ! H7OVN (phase 49 round 3): optional last argument phase = 1 -> LR exchange only (as MPP_LAND_LR_COM),
   ! phase = 2 -> UB exchange only (as MPP_LAND_UB_COM); absent -> both (unchanged behaviour).
   subroutine MPP_LAND_COM_GRP_DEV(nx, ny, flag, n1,a1, n2,a2, n3,a3, n4,a4, n5,a5, n6,a6, &
                                   m1,d1, m2,d2, ni,idata, phase)
      implicit none
      integer, intent(in) :: nx, ny, flag, n1, n2, n3, n4, n5, n6, m1, m2, ni
      integer, intent(in), optional :: phase   ! H7OVN
      real :: a1(nx,ny,n1), a2(nx,ny,n2), a3(nx,ny,n3), a4(nx,ny,n4), a5(nx,ny,n5), a6(nx,ny,n6)
      real*8 :: d1(nx,ny,m1), d2(nx,ny,m2)
      integer :: idata(nx*ny*ni)
      integer :: iph, len, nn, lo, hi, tga, tgb, w, l4, l8, nw, nbytes, nreq, ierr
      integer :: req(4)
      logical :: lr, dolo, dohi

      call hdv_nil_ensure()
      l4 = n1 + n2 + n3 + n4 + n5 + n6 + ni
      l8 = m1 + m2
      if (allocated(hdv_int_tmp)) then
         if (size(hdv_int_tmp) .lt. nx*ny) deallocate(hdv_int_tmp)
      end if
      if (.not. allocated(hdv_int_tmp)) allocate(hdv_int_tmp(nx*ny))
      if (ni .gt. 0) call hdv_int2real(idata, hdv_int_tmp, nx*ny)

      do iph = 1, 2
         ! H7OVN: one direction only when phase is present
         if (present(phase)) then
            if (phase .ne. iph) cycle
         end if
         lr = (iph .eq. 1)
         if (lr) then
            lo = left_id
            hi = right_id
            len = ny
            nn = nx
            tga = 11
            tgb = 21
         else
            lo = down_id
            hi = up_id
            len = nx
            nn = ny
            tga = 31
            tgb = 41
         end if
         dolo = (lo .ge. 0)
         dohi = (hi .ge. 0)
         if (.not. (dolo .or. dohi)) cycle
         if (flag .eq. 99) then
            w = 1
         else
            w = 2
         end if
         nw = l8*w*len + (l4*w*len + 1)/2
         nbytes = 8*l8*w*len + 4*l4*w*len
         call hdvb_ensure(nw)

         if (flag .eq. 99) then   ! replace the halo lines
            ! pack: line nn-1 -> s1 (to hi), line 2 -> s2 (to lo)
            call hdvg_k(1, lr, nx, ny, 1, nn-1, dohi, 2, dolo, &
                        n1,a1, n2,a2, n3,a3, n4,a4, n5,a5, n6,a6, ni,hdv_int_tmp, m1,d1, m2,d2, &
                        hdvb_s1_4, hdvb_s1_8, hdvb_s2_4, hdvb_s2_8, hdvb_cap)
!$acc wait(1)
            nreq = 0
!$acc host_data use_device(hdvb_s1_8, hdvb_s2_8, hdvb_r1_8, hdvb_r2_8)
            if (dolo) then   ! receive from lo (its "send to hi first", tag tga)
               nreq = nreq + 1
               call MPI_Irecv(hdvb_r1_8, nbytes, MPI_BYTE, lo, tga, HYDRO_COMM_WORLD, req(nreq), ierr)
            end if
            if (dohi) then   ! receive from hi (its "send to lo second", tag tgb)
               nreq = nreq + 1
               call MPI_Irecv(hdvb_r2_8, nbytes, MPI_BYTE, hi, tgb, HYDRO_COMM_WORLD, req(nreq), ierr)
            end if
            if (dohi) then
               nreq = nreq + 1
               call MPI_Isend(hdvb_s1_8, nbytes, MPI_BYTE, hi, tga, HYDRO_COMM_WORLD, req(nreq), ierr)
            end if
            if (dolo) then
               nreq = nreq + 1
               call MPI_Isend(hdvb_s2_8, nbytes, MPI_BYTE, lo, tgb, HYDRO_COMM_WORLD, req(nreq), ierr)
            end if
!$acc end host_data
            call MPI_Waitall(nreq, req, MPI_STATUSES_IGNORE, ierr)
            ! unpack: r1 -> line 1 (from lo), r2 -> line nn (from hi)
            call hdvg_k(2, lr, nx, ny, 1, 1, dolo, nn, dohi, &
                        n1,a1, n2,a2, n3,a3, n4,a4, n5,a5, n6,a6, ni,hdv_int_tmp, m1,d1, m2,d2, &
                        hdvb_r1_4, hdvb_r1_8, hdvb_r2_4, hdvb_r2_8, hdvb_cap)

         else   ! get the sum
            ! step 1: lines nn-1:nn -> hi; lines from lo added to 1:2 and re-packed into s2
            if (dohi) call hdvg_k(1, lr, nx, ny, 2, nn-1, .true., 1, .false., &
                        n1,a1, n2,a2, n3,a3, n4,a4, n5,a5, n6,a6, ni,hdv_int_tmp, m1,d1, m2,d2, &
                        hdvb_s1_4, hdvb_s1_8, hdvb_s2_4, hdvb_s2_8, hdvb_cap)
!$acc wait(1)
            nreq = 0
!$acc host_data use_device(hdvb_s1_8, hdvb_r1_8)
            if (dolo) then
               nreq = nreq + 1
               call MPI_Irecv(hdvb_r1_8, nbytes, MPI_BYTE, lo, tga, HYDRO_COMM_WORLD, req(nreq), ierr)
            end if
            if (dohi) then
               nreq = nreq + 1
               call MPI_Isend(hdvb_s1_8, nbytes, MPI_BYTE, hi, tga, HYDRO_COMM_WORLD, req(nreq), ierr)
            end if
!$acc end host_data
            call MPI_Waitall(nreq, req, MPI_STATUSES_IGNORE, ierr)
            if (dolo) call hdvg_k(3, lr, nx, ny, 2, 1, .true., 1, .false., &
                        n1,a1, n2,a2, n3,a3, n4,a4, n5,a5, n6,a6, ni,hdv_int_tmp, m1,d1, m2,d2, &
                        hdvb_r1_4, hdvb_r1_8, hdvb_s2_4, hdvb_s2_8, hdvb_cap)
            ! step 2: summed lines 1:2 -> lo; lines from hi replace nn-1:nn
!$acc wait(1)
            nreq = 0
!$acc host_data use_device(hdvb_s2_8, hdvb_r2_8)
            if (dohi) then
               nreq = nreq + 1
               call MPI_Irecv(hdvb_r2_8, nbytes, MPI_BYTE, hi, tgb, HYDRO_COMM_WORLD, req(nreq), ierr)
            end if
            if (dolo) then
               nreq = nreq + 1
               call MPI_Isend(hdvb_s2_8, nbytes, MPI_BYTE, lo, tgb, HYDRO_COMM_WORLD, req(nreq), ierr)
            end if
!$acc end host_data
            call MPI_Waitall(nreq, req, MPI_STATUSES_IGNORE, ierr)
            if (dohi) call hdvg_k(2, lr, nx, ny, 2, nn-1, .true., 1, .false., &
                        n1,a1, n2,a2, n3,a3, n4,a4, n5,a5, n6,a6, ni,hdv_int_tmp, m1,d1, m2,d2, &
                        hdvb_r2_4, hdvb_r2_8, hdvb_r1_4, hdvb_r1_8, hdvb_cap)
         end if
      end do

      if (ni .gt. 0) call hdv_real2int(hdv_int_tmp, idata, nx*ny)
!$acc wait(1)
   end subroutine MPP_LAND_COM_GRP_DEV

   subroutine MPP_LAND_COM_REAL_DEV(in_out_data,NX,NY,flag)
!   ### device version of MPP_LAND_COM_REAL (same semantics).
      implicit none
      integer NX,NY
      integer flag
      real in_out_data(nx,ny)

      call hdv_nil_ensure()
      call MPP_LAND_COM_GRP_DEV(nx, ny, flag, 1,in_out_data, 0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil4, &
                                0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil8, 0,hdv_nil8, 0,hdv_nili)

   end subroutine MPP_LAND_COM_REAL_DEV

   subroutine MPP_LAND_COM_REAL8_DEV(in_out_data,NX,NY,flag)
!   ### device version of MPP_LAND_COM_REAL8 (same semantics).
      implicit none
      integer NX,NY
      integer flag
      real*8 in_out_data(nx,ny)

      call hdv_nil_ensure()
      call MPP_LAND_COM_GRP_DEV(nx, ny, flag, 0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil4, &
                                0,hdv_nil4, 0,hdv_nil4, 1,in_out_data, 0,hdv_nil8, 0,hdv_nili)

   end subroutine MPP_LAND_COM_REAL8_DEV

   subroutine MPP_LAND_COM_INTEGER_DEV(data,NX,NY,flag)
!   ### device version of MPP_LAND_COM_INTEGER: whole-array int->real, real halo exchange, real->int.
      implicit none
      integer NX,NY
      integer flag
      integer data(nx,ny)

      call hdv_nil_ensure()
      call MPP_LAND_COM_GRP_DEV(nx, ny, flag, 0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil4, &
                                0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil8, 0,hdv_nil8, 1,data)

   end subroutine MPP_LAND_COM_INTEGER_DEV


END MODULE MODULE_MPP_LAND
