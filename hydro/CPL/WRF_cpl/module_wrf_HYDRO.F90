
module module_WRF_HYDRO

#ifdef MPP_LAND
    use mpi
    use module_mpp_land, only: global_nx, global_ny, decompose_data_real, &
                 write_io_real, my_id, mpp_land_bcast_real1, IO_id, &
                mpp_land_bcast_real, mpp_land_bcast_int1, mpp_land_init, &
                hydro_gpu_enabled
    use module_CPL_LAND, only: CPL_LAND_INIT, cpl_outdate, HYDRO_COMM_WORLD
    use module_hydro_stop, only: HYDRO_stop
#endif
    use module_HYDRO_drv, only: HYDRO_ini, HYDRO_exe

    use module_rt_data, only:  rt_domain
    use module_gw_gw2d_data, only:  gw2d
    use module_CPL_LAND, only: CPL_LAND_INIT, cpl_outdate
    use config_base, only: nlst
    USE module_domain, ONLY : domain, domain_clock_get
    USE module_configure, ONLY : grid_config_rec_type
    !yw USE module_configure, only : config_flags
    USE module_configure, only: model_config_rec


    implicit none

    !yw   added for check soil moisture and soiltype
    integer ::  checkSOIL_flag

#ifndef MPP_LAND
    character(len=19) :: cpl_outdate
#endif
!
! added to consider the adaptive time step from WRF model.
    real    :: dtrt_ter0  , dtrt_ch0
    integer ::  mm0




CONTAINS

!wrf_cpl_HYDRO will not call the off-line lsm
!ywGW subroutine wrf_cpl_HYDRO(HYDRO_dt,grid, config_flags, its,ite,jts,jte)
    subroutine wrf_cpl_HYDRO(HYDRO_dt,grid,its,ite,jts,jte)

       implicit none
       TYPE ( domain ), INTENT(INOUT) :: grid
!ywGW       TYPE ( grid_config_rec_type ), INTENT(IN) :: config_flags
       integer its, ite, jts, jte, ij
       real :: HYDRO_dt


        integer k, ix,jx, mm, nn

        integer ::  did

        integer ntime

        integer :: i,j

        integer :: ierr
        integer :: wrf_compute_comm   ! phase 49: WRF compute communicator (wrf_get_dm_communicator)
        logical :: use_gpu

!output flux and state variable

        did = 1


        ix = ite - its + 1
        jx = jte - jts + 1

        if(HYDRO_dt .le. 0) then
             write(6,*) "WARNING: HYDRO_dt <= 0 from land input. set it to be 1 seconds."
             HYDRO_dt = 1
        endif

        ntime = 1


            nlst(did)%dt = HYDRO_dt


        if(.not. RT_DOMAIN(did)%initialized) then
           !yw nlst_rt(did)%nsoil = config_flags%num_soil_layers
           !nlst_rt(did)%nsoil = model_config_rec%num_metgrid_soil_levels
           nlst(did)%nsoil = grid%num_soil_layers


#ifdef MPP_LAND
           ! phase 49 (2026-10-21): hydro uses WRF's compute communicator, not MPI_COMM_WORLD, so that quilt I/O
           ! servers (nio_tasks_per_group > 0), which never call the LSM, are not part of the hydro communicator.
           ! Without I/O servers the two communicators have the same ranks in the same order.
           call wrf_get_dm_communicator(wrf_compute_comm)
           call MPI_Comm_dup(wrf_compute_comm, HYDRO_COMM_WORLD, ierr)
           call MPP_LAND_INIT(grid%e_we - grid%s_we - 1, grid%e_sn - grid%s_sn - 1)

           call mpp_land_bcast_int1 (nlst(did)%nsoil)
#endif
           allocate(nlst(did)%zsoil8(nlst(did)%nsoil))
           if(grid%zs(1) <  0) then
              nlst(did)%zsoil8(1:nlst(did)%nsoil) = grid%zs(1:nlst(did)%nsoil)
           else
              nlst(did)%zsoil8(1:nlst(did)%nsoil) = -1*grid%zs(1:nlst(did)%nsoil)
           endif

            CALL domain_clock_get( grid, current_timestr=cpl_outdate)
            nlst(did)%startdate(1:19) = cpl_outdate(1:19)
            nlst(did)%olddate(1:19) = cpl_outdate(1:19)


#ifdef MPP_LAND
            call CPL_LAND_INIT(its,ite,jts,jte)
#endif

#ifdef HYDRO_D
               write(6,*) "sf_surface_physics is ", grid%sf_surface_physics
#endif

           if(grid%sf_surface_physics .eq. 5) then
                ! clm4
               call HYDRO_ini(ntime,did=did,ix0=1,jx0=1)
           else
               call HYDRO_ini(ntime,did,ix0=ix,jx0=jx,vegtyp=grid%IVGTYP(its:ite,jts:jte),soltyp=grid%isltyp(its:ite,jts:jte))
           endif



            if(nlst(did)%sys_cpl .ne. 2) then
               call hydro_stop("In module_wrf_HYDRO.F wrf_cpl_HYDRO() - "// &
                               "sys_cpl should be 2.  Check hydro.namelist file.")
            endif


            nlst(did)%startdate(1:19) = cpl_outdate(1:19)
            nlst(did)%olddate(1:19) = cpl_outdate(1:19)

            nlst(did)%dt = HYDRO_dt
            if(nlst(did)%dtrt_ter .ge. HYDRO_dt) then
               nlst(did)%dtrt_ter = HYDRO_dt
               mm0 = 1
            else
               mm = HYDRO_dt/nlst(did)%dtrt_ter
               if(mm*nlst(did)%dtrt_ter.lt. HYDRO_dt) nlst(did)%dtrt_ter = HYDRO_dt/mm
               mm0 = mm
            endif

            dtrt_ter0 = nlst(did)%dtrt_ter

            if(nlst(did)%dtrt_ch .ge. HYDRO_dt) then
               nlst(did)%dtrt_ch = HYDRO_dt
               mm0 = 1
            else
               mm = HYDRO_dt/nlst(did)%dtrt_ch
               if(mm*nlst(did)%dtrt_ch.lt. HYDRO_dt) nlst(did)%dtrt_ch = HYDRO_dt/mm
               mm0 = mm
            endif

            dtrt_ch0 = nlst(did)%dtrt_ch
        endif

            if((mm0*nlst(did)%dtrt_ter) .ne. HYDRO_dt) then   ! WRF model time step changed.
               if(dtrt_ter0 .ge. HYDRO_dt) then
                  nlst(did)%dtrt_ter = HYDRO_dt
                  mm0 = 1
               else
                  mm = HYDRO_dt/dtrt_ter0
                  if(mm*dtrt_ter0 .lt. HYDRO_dt) nlst(did)%dtrt_ter = HYDRO_dt/mm
                  mm0 = mm
               endif
            endif

            if((mm0*nlst(did)%dtrt_ch) .ne. HYDRO_dt) then   ! WRF model time step changed.
               if(dtrt_ch0 .ge. HYDRO_dt) then
                  nlst(did)%dtrt_ch = HYDRO_dt
                  mm0 = 1
               else
                  mm = HYDRO_dt/dtrt_ch0
                  if(mm*dtrt_ch0 .lt. HYDRO_dt) nlst(did)%dtrt_ch = HYDRO_dt/mm
                  mm0 = mm
               endif
            endif

#ifdef HYDRO_D
        write(6,*) "mm, nlst(did)%dt = ",mm, nlst(did)%dt
#endif

        if(nlst(did)%rtFlag .eq. 0) return


        nn = nlst(did)%nsoil

! phase 49 (HYDRT): WRF <-> hydro copies as device loops unless HYDRO_GPU_FORCE_HOST=1 / no OpenACC /
! HYDRO_D, and only when the hydro LSM arrays have the patch shape the whole-array assignments imply.
        use_gpu = .false.
#if defined(MPP_LAND) && !defined(HYDRO_D)
        use_gpu = hydro_gpu_enabled()
        if (use_gpu) then
           if (size(RT_DOMAIN(did)%STC,1) .ne. ix .or. size(RT_DOMAIN(did)%STC,2) .ne. jx .or. &
               size(RT_DOMAIN(did)%STC,3) .lt. nlst(did)%nsoil) use_gpu = .false.
        end if
#endif

        ! get the data from WRF



       if((.not. RT_DOMAIN(did)%initialized) .and. (nlst(did)%rst_typ .eq. 1) ) then
#ifdef HYDRO_D
           write(6,*) "restart initial data from offline file"
#endif
       else if (use_gpu) then
            call hyd_cpl_in_k(grid%TSLB, grid%smois, grid%sh2o, &
                 lbound(grid%TSLB,1), ubound(grid%TSLB,1), lbound(grid%TSLB,2), ubound(grid%TSLB,2), &
                 lbound(grid%TSLB,3), ubound(grid%TSLB,3), &
                 grid%infxsrt, grid%soldrain, &
                 lbound(grid%infxsrt,1), ubound(grid%infxsrt,1), lbound(grid%infxsrt,2), ubound(grid%infxsrt,2), &
                 its, ite, jts, jte, nlst(did)%nsoil, &
                 RT_DOMAIN(did)%STC, RT_DOMAIN(did)%smc, RT_DOMAIN(did)%sh2ox, &
                 size(RT_DOMAIN(did)%STC,3), rt_domain(did)%infxsrt, rt_domain(did)%soldrain)
       else
            do k = 1, nlst(did)%nsoil
                RT_DOMAIN(did)%STC(:,:,k) = grid%TSLB(its:ite,k,jts:jte)
                RT_DOMAIN(did)%smc(:,:,k) = grid%smois(its:ite,k,jts:jte)
                RT_DOMAIN(did)%sh2ox(:,:,k) = grid%sh2o(its:ite,k,jts:jte)
            end do
            rt_domain(did)%infxsrt = grid%infxsrt(its:ite,jts:jte)
            rt_domain(did)%soldrain = grid%soldrain(its:ite,jts:jte)
       endif

            call HYDRO_exe(did)


        if (use_gpu) then
! add for update the WRF state variable; update WRF variable after running routing model (device loops).
            call hyd_cpl_out_k(grid%smois, grid%sh2o, &
                 lbound(grid%smois,1), ubound(grid%smois,1), lbound(grid%smois,2), ubound(grid%smois,2), &
                 lbound(grid%smois,3), ubound(grid%smois,3), &
                 grid%sfcheadrt, &
                 lbound(grid%sfcheadrt,1), ubound(grid%sfcheadrt,1), lbound(grid%sfcheadrt,2), ubound(grid%sfcheadrt,2), &
                 its, ite, jts, jte, nlst(did)%nsoil, &
                 RT_DOMAIN(did)%smc, RT_DOMAIN(did)%sh2ox, size(RT_DOMAIN(did)%smc,3), &
                 rt_domain(did)%overland%control%surface_water_head_lsm)
        else
! add for update the WRF state variable.
            do k = 1, nlst(did)%nsoil
                ! grid%TSLB(its:ite,k,jts:jte) = RT_DOMAIN(did)%STC(:,:,k)
                grid%smois(its:ite,k,jts:jte) = RT_DOMAIN(did)%smc(:,:,k)
                grid%sh2o(its:ite,k,jts:jte) = RT_DOMAIN(did)%sh2ox(:,:,k)
            end do

! update WRF variable after running routing model.
            grid%sfcheadrt(its:ite,jts:jte) = rt_domain(did)%overland%control%surface_water_head_lsm
        endif

! provide groundwater soil flux to WRF for fully coupled simulations (FERSCH 09/2014)
            if(nlst(did)%GWBASESWCRT .eq. 3 ) then
!Wei Yu: comment the following two lines. Not ready for WRF3.7 release
!yw             grid%qsgw(its:ite,jts:jte) = gw2d(did)%qsgw
!yw             config_flags%gwsoilcpl = nlst_rt(did)%gwsoilcpl
            end if

!yw not sure for the following
!           grid%xice(its:ite,jts:jte) = rt_domain(did)%sice

            RT_DOMAIN(did)%initialized = .true.
     end subroutine wrf_cpl_HYDRO

! phase 49 (HYDRT): WRF -> hydro copy-in as device loops (explicit-shape dummies, no grid% in kernels).
! Same element mapping as RT_DOMAIN%X(:,:,k) = grid%X(its:ite,k,jts:jte) and the 2-D copies.
     subroutine hyd_cpl_in_k(tslb, smois, sh2o, i1, i2, k1, k2, j1, j2, infx_w, sold_w, a1, a2, b1, b2, &
                             its, ite, jts, jte, nsoil, stc, smc, sh2ox, nz, infx_rt, sold_rt)
       implicit none
       integer, intent(in) :: i1, i2, k1, k2, j1, j2, a1, a2, b1, b2, its, ite, jts, jte, nsoil, nz
       real, intent(in), dimension(i1:i2,k1:k2,j1:j2) :: tslb, smois, sh2o
       real, intent(in), dimension(a1:a2,b1:b2) :: infx_w, sold_w
       real, dimension(ite-its+1,jte-jts+1,nz) :: stc, smc, sh2ox
       real, dimension(ite-its+1,jte-jts+1) :: infx_rt, sold_rt
       integer :: i, j, k
!$acc wait
!$acc parallel loop gang vector collapse(3) default(present) async(1)
       do k = 1, nsoil
          do j = jts, jte
             do i = its, ite
                stc(i-its+1,j-jts+1,k) = tslb(i,k,j)
                smc(i-its+1,j-jts+1,k) = smois(i,k,j)
                sh2ox(i-its+1,j-jts+1,k) = sh2o(i,k,j)
             end do
          end do
       end do
!$acc parallel loop gang vector collapse(2) default(present) async(1)
       do j = jts, jte
          do i = its, ite
             infx_rt(i-its+1,j-jts+1) = infx_w(i,j)
             sold_rt(i-its+1,j-jts+1) = sold_w(i,j)
          end do
       end do
!$acc wait(1)
     end subroutine hyd_cpl_in_k

! phase 49 (HYDRT): hydro -> WRF copy-out as device loops (TSLB is not written back, as on the host).
     subroutine hyd_cpl_out_k(smois, sh2o, i1, i2, k1, k2, j1, j2, sfchead_w, a1, a2, b1, b2, &
                              its, ite, jts, jte, nsoil, smc, sh2ox, nz, swhlsm)
       implicit none
       integer, intent(in) :: i1, i2, k1, k2, j1, j2, a1, a2, b1, b2, its, ite, jts, jte, nsoil, nz
       real, dimension(i1:i2,k1:k2,j1:j2) :: smois, sh2o
       real, dimension(a1:a2,b1:b2) :: sfchead_w
       real, intent(in), dimension(ite-its+1,jte-jts+1,nz) :: smc, sh2ox
       real, intent(in), dimension(ite-its+1,jte-jts+1) :: swhlsm
       integer :: i, j, k
!$acc parallel loop gang vector collapse(3) default(present) async(1)
       do k = 1, nsoil
          do j = jts, jte
             do i = its, ite
                smois(i,k,j) = smc(i-its+1,j-jts+1,k)
                sh2o(i,k,j) = sh2ox(i-its+1,j-jts+1,k)
             end do
          end do
       end do
!$acc parallel loop gang vector collapse(2) default(present) async(1)
       do j = jts, jte
          do i = its, ite
             sfchead_w(i,j) = swhlsm(i-its+1,j-jts+1)
          end do
       end do
!$acc wait(1)
     end subroutine hyd_cpl_out_k





!program drive rtland
! This subroutine will be used if the 4-layer Noah lsm is not used.
      subroutine wrf2lsm (z1,v1,kk1,z,vout,ix,jx,kk,vegtyp)
!  input: z1,v1,kk1,z,ix,jx,kk
!  output: vout
!  interpolate based on soil layer: z1 and z
!  z :  soil layer of output variable.
!  z1: array of soil layers of input variable.
         implicit none
         integer:: i,j,k
         integer:: kk1, ix,jx,kk, vegtyp(ix,jx)
         real :: z1(kk1), z(kk), v1(ix,kk1,jx),vout(ix,jx,kk)


         do j = 1, jx
            do i = 1, ix
                do k = 1, kk
                  call interpLayer(Z1,v1(i,1:kk1,j),kk1,Z(k),vout(i,j,k))
                end do
            end do
         end do
      end subroutine wrf2lsm

! This subroutine will be used if the 4-layer Noah lsm is not used.
      subroutine lsm2wrf (z1,v1,kk1,z,vout,ix,jx,kk,vegtyp)
!  input: z1,v1,kk1,z,ix,jx,kk
!  output: vout
!  interpolate based on soil layer: z1 and z
!  z :  soil layer of output variable.
!  z1: array of soil layers of input variable.
         implicit none
         integer:: i,j,k
         integer:: kk1, ix,jx,kk, vegtyp(ix,jx)
         real :: z1(kk1), z(kk), v1(ix,jx,kk1),vout(ix,kk,jx)


         do j = 1, jx
            do i = 1, ix
                 do k = 1, kk
                    call interpLayer(Z1,v1(i,j,1:kk1),kk1,Z(k),vout(i,k,j))
                 end do
            end do
         end do
      end subroutine lsm2wrf

      subroutine interpLayer(inZ,inV,inK,outZ,outV)
         implicit none
         integer:: k, k1, k2
         integer :: inK
         real:: inV(inK),inZ(inK)
         real:: outV, outZ, w1, w2

         if(outZ .le. inZ(1)) then
             w1 = (inZ(2)-outZ)/(inZ(2)-inZ(1))
             w2 = (inZ(1)-outZ)/(inZ(2)-inZ(1))
             outV = inV(1)*w1-inV(2)*w2
             return
         elseif(outZ .ge. inZ(inK)) then
             w1 = (outZ-inZ(inK-1))/(inZ(inK)-inZ(inK-1))
             w2 = (outZ-inZ(inK))  /(inZ(inK)-inZ(inK-1))
             outV = inV(inK)*w1 -inV(inK-1)* w2
             return
         else
            do k = 2, inK
             if((inZ(k) .ge. outZ).and.(inZ(k-1) .le. outZ) ) then
                k1  = k-1
                k2 = k
                w1 = (outZ-inZ(k1))/(inZ(k2)-inZ(k1))
                w2 = (inZ(k2)-outZ)/(inZ(k2)-inZ(k1))
                outV = inV(k2)*w1 + inV(k1)*w2
                return
             end if
            end do
         endif
      end subroutine interpLayer

      subroutine lsm_wrf_input(did,vegtyp,soltyp,ix,jx)
         implicit none
         integer did, leng
         parameter(leng=100)
         integer :: i,j, nn, ix,jx
         integer, dimension(ix,jx) :: soltyp, vegtyp
         real, dimension(leng) :: xdum1, MAXSMC,refsmc,wltsmc


         where(soltyp == 14) VEGTYP = 16
         where(VEGTYP == 16 ) soltyp = 14

         RT_DOMAIN(did)%VEGTYP = vegtyp

!      input OV_ROUGH from OVROUGH.TBL
#ifdef MPP_LAND
       if(my_id .eq. IO_id) then
#endif

#ifndef NCEP_WCOSS
       open(71,file="HYDRO.TBL", form="formatted")
!read OV_ROUGH first
          read(71,*) nn
          read(71,*)
          do i = 1, nn
             read(71,*) RT_DOMAIN(did)%OV_ROUGH(i)
          end do
!read parameter for LKSAT
          read(71,*) nn
          read(71,*)
          do i = 1, nn
             read(71,*) xdum1(i), MAXSMC(i),refsmc(i),wltsmc(i)
          end do
       close(71)

#else
      open(13, form="formatted")
!read OV_ROUGH first
          read(13,*) nn
          read(13,*)
          do i = 1, nn
             read(13,*) RT_DOMAIN(did)%OV_ROUGH(i)
          end do
!read parameter for LKSAT
          read(13,*) nn
          read(13,*)
          do i = 1, nn
             read(13,*) xdum1(i), MAXSMC(i),refsmc(i),wltsmc(i)
          end do
       close(13)
#endif
#ifdef MPP_LAND
       endif
       call mpp_land_bcast_real(leng,RT_DOMAIN(did)%OV_ROUGH)
       call mpp_land_bcast_real(leng,xdum1)
       call mpp_land_bcast_real(leng,MAXSMC)
       call mpp_land_bcast_real(leng,refsmc)
       call mpp_land_bcast_real(leng,wltsmc)
#endif

       rt_domain(did)%lksat = 0.0
       do j = 1, RT_DOMAIN(did)%jx
             do i = 1, RT_DOMAIN(did)%ix
                rt_domain(did)%lksat(i,j) = xdum1(soltyp(i,j) ) * 1000.0
                IF(rt_domain(did)%VEGTYP(i,j) == 1 ) THEN   ! urban
                    rt_domain(did)%SMCMAX1(i,j) = 0.45
                    rt_domain(did)%SMCREF1(i,j) = 0.42
                    rt_domain(did)%SMCWLT1(i,j) = 0.40
                else
                    rt_domain(did)%SMCMAX1(i,j) = MAXSMC(soltyp(I,J))
                    rt_domain(did)%SMCREF1(i,j) = refsmc(soltyp(I,J))
                    rt_domain(did)%SMCWLT1(i,j) = wltsmc(soltyp(I,J))
                ENDIF
             end do
       end do


      end subroutine lsm_wrf_input

      subroutine  checkSoil(did)
          implicit none
          integer :: did
          where(rt_domain(did)%smc(:,:,1) <=0) RT_DOMAIN(did)%VEGTYP = 16
          where(rt_domain(did)%sh2ox(:,:,1) <=0) RT_DOMAIN(did)%VEGTYP = 16
          where(rt_domain(did)%smc(:,:,1) >=100) RT_DOMAIN(did)%VEGTYP = 16
          where(rt_domain(did)%sh2ox(:,:,1) >=100) RT_DOMAIN(did)%VEGTYP = 16
      end subroutine checkSoil

end module module_wrf_HYDRO
