!WRF:MEDIATION_LAYER:couple_uncouple_utility

SUBROUTINE couple_or_uncouple_em ( grid , config_flags , couple &
!
#include "dummy_new_args.inc"
!
                 )


!  #undef DM_PARALLEL

! Driver layer modules
   USE module_domain, ONLY : domain, get_ijk_from_grid
   USE module_configure, ONLY : grid_config_rec_type
   USE module_driver_constants
   USE module_machine
   USE module_tiles
#ifdef DM_PARALLEL
   USE module_dm, ONLY : local_communicator, mytask, ntasks, ntasks_x, ntasks_y, local_communicator_periodic
   USE module_comm_dm, ONLY : halo_em_couple_a_sub,halo_em_couple_b_sub,period_em_couple_a_sub,period_em_couple_b_sub
#else
   USE module_dm
#endif
   USE module_bc
! Mediation layer modules
! Registry generated module
   USE module_state_description

   IMPLICIT NONE

   !  Subroutine interface block.

   TYPE(domain) , TARGET         :: grid

   !  Definitions of dummy arguments to solve
#include "dummy_new_decl.inc"

   !  WRF state bcs
   TYPE (grid_config_rec_type) , INTENT(IN)          :: config_flags

   LOGICAL, INTENT(   IN) :: couple

   ! Local data

   INTEGER                         :: k_start , k_end
   INTEGER                         :: ids , ide , jds , jde , kds , kde , &
                                      ims , ime , jms , jme , kms , kme , &
                                      ips , ipe , jps , jpe , kps , kpe

   INTEGER                         :: i,j,k, im
   INTEGER                         :: num_3d_c, num_3d_m, num_3d_s
   REAL                            :: mu_factor

#ifndef WRF_OPENACC
   REAL, DIMENSION(grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33) :: mutf_2, muth_2, muut_2, muvt_2, muwt_2
#endif

!  De-reference dimension information stored in the grid data structure.
   IF ( .NOT. grid%active_this_task ) RETURN

   CALL get_ijk_from_grid (  grid ,                   &
                             ids, ide, jds, jde, kds, kde,    &
                             ims, ime, jms, jme, kms, kme,    &
                             ips, ipe, jps, jpe, kps, kpe    )

   num_3d_m        = num_moist
   num_3d_c        = num_chem
   num_3d_s        = num_scalar

   !  couple or uncouple mass-point variables
   !  first, compute mu or its reciprical as necessary

!   write(6,*) ' in couple '
!   write(6,*) ' x,y memory ', grid%sm31,grid%em31,grid%sm33,grid%em33
!   write(6,*) ' x,y patch ', ips, ipe, jps, jpe


!   if(couple) then
!      write(6,*) ' coupling variables for grid ',grid%id
!      write(6,*) ' ips, ipe, jps, jpe ',ips,ipe,jps,jpe
!   else
!      write(6,*) ' uncoupling variables for grid ',grid%id
!      write(6,*) ' ips, ipe, jps, jpe ',ips,ipe,jps,jpe
!      write(6,*) ' x, y, size ',size(mu_2,1),size(mu_2,2)
!   end if


   ! Apply boundary conditions to mub, mu_1, and mu_2 before coupling or
   ! uncoupling. The u and v mass factors use neighboring mass points.
   CALL set_physical_bc2d( grid%mub, 't',  &
                             config_flags,           &
                             ids,ide, jds,jde,   & ! domain dims
                             ims,ime, jms,jme,   & ! memory dims
                             ips,ipe, jps,jpe,   & ! patch  dims
                             ips,ipe, jps,jpe   )
   CALL set_physical_bc2d( grid%mu_1, 't',  &
                             config_flags,           &
                             ids,ide, jds,jde,   & ! domain dims
                             ims,ime, jms,jme,   & ! memory dims
                             ips,ipe, jps,jpe,   & ! patch  dims
                             ips,ipe, jps,jpe   )
   CALL set_physical_bc2d( grid%mu_2, 't',  &
                             config_flags,           &
                             ids,ide, jds,jde,   & ! domain dims
                             ims,ime, jms,jme,   & ! memory dims
                             ips,ipe, jps,jpe,   & ! patch  dims
                             ips,ipe, jps,jpe   )


#ifdef DM_PARALLEL
# include "HALO_EM_COUPLE_A.inc"
# include "PERIOD_EM_COUPLE_A.inc"
#ifdef WRF_OPENACC
!$acc wait(1)
#endif
#endif

   !  computations go out one row and column to avoid having to communicate before solver

#ifdef WRF_OPENACC
   CALL couple_or_uncouple_em_acc ( couple,                                                         &
          ( config_flags%nested .or. config_flags%specified .or. config_flags%polar ),             &
          config_flags%periodic_x,                                                                  &
          ids, ide, jds, jde, ims, ime, jms, jme, kms, kme, ips, ipe, jps, jpe, kps, kpe,         &
          grid%c1f, grid%c2f, grid%c1h, grid%c2h, grid%mub, grid%mu_2,                              &
          grid%msfty, grid%msfuy, grid%msfvx,                                                       &
          grid%ph_2, grid%w_2, grid%t_2, grid%u_2, grid%v_2,                                        &
          moist, num_3d_m, chem, num_3d_c, scalar, num_3d_s, tracer, num_tracer )
#else
   IF( couple ) THEN

!     write(6,*) ' coupling: setting mu arrays '

     DO j = max(jds,jps),min(jde-1,jpe)
     DO k = kps,kpe
     DO i = max(ids,ips),min(ide-1,ipe)
       mutf_2(i,k,j) = (grid%c1f(k)*grid%Mub(i,j)+grid%c2f(k)) + (grid%c1f(k)*grid%Mu_2(i,j))
       muwt_2(i,k,j) = ((grid%c1f(k)*grid%Mub(i,j)+grid%c2f(k)) + (grid%c1f(k)*grid%Mu_2(i,j)))/grid%msfty(i,j) ! w coupled with y
     ENDDO
     ENDDO
     ENDDO

     DO j = max(jds,jps),min(jde-1,jpe)
     DO k = kps,kpe-1
     DO i = max(ids,ips),min(ide-1,ipe)
       muth_2(i,k,j) = (grid%c1h(k)*grid%mub(i,j)+grid%c2h(k)) + (grid%c1h(k)*grid%mu_2(i,j))
     ENDDO
     ENDDO
     ENDDO

!  need boundary condition fixes for u and v ???

!     write(6,*) ' coupling: setting muv and muv arrays '

     DO j = max(jds,jps),min(jde-1,jpe)
     DO k = kps,kpe-1
     DO i = max(ids,ips),min(ide-1,ipe)
       muut_2(i,k,j) = 0.5*((grid%c1h(k)*grid%mub(i,j)+grid%c2h(k))+(grid%c1h(k)*grid%mub(i-1,j)+grid%c2h(k)) + (grid%c1h(k)*grid%mu_2(i,j)) + (grid%c1h(k)*grid%mu_2(i-1,j)))/grid%msfuy(i,j) ! u coupled with y
       muvt_2(i,k,j) = 0.5*((grid%c1h(k)*grid%mub(i,j)+grid%c2h(k))+(grid%c1h(k)*grid%mub(i,j-1)+grid%c2h(k)) + (grid%c1h(k)*grid%mu_2(i,j)) + (grid%c1h(k)*grid%mu_2(i,j-1)))/grid%msfvx(i,j) ! v coupled with x
     ENDDO
     ENDDO
     ENDDO

     IF ( config_flags%nested .or. config_flags%specified .or. config_flags%polar ) THEN

       IF ( jpe .eq. jde ) THEN
         j = jde
         DO k = kps,kpe-1
         DO i = max(ids,ips),min(ide-1,ipe)
           muvt_2(i,k,j) = ((grid%c1h(k)*grid%mub(i,j-1)+grid%c2h(k)) + (grid%c1h(k)*grid%mu_2(i,j-1)))/grid%msfvx(i,j) ! v coupled with x
         ENDDO
         ENDDO
       ENDIF
       IF ( ipe .eq. ide .AND. .NOT. config_flags%periodic_x ) THEN
         i = ide
         DO j = max(jds,jps),min(jde-1,jpe)
         DO k = kps,kpe-1
           muut_2(i,k,j) = ((grid%c1h(k)*grid%mub(i-1,j)+grid%c2h(k)) + (grid%c1h(k)*grid%mu_2(i-1,j)))/grid%msfuy(i,j) ! u coupled with y
         ENDDO
         ENDDO
       ENDIF

     ELSE

       IF ( jpe .eq. jde ) THEN
         j = jde
         DO k = kps,kpe-1
         DO i = max(ids,ips),min(ide-1,ipe)
           muvt_2(i,k,j) = 0.5*((grid%c1h(k)*grid%mub(i,j)+grid%c2h(k))+(grid%c1h(k)*grid%mub(i,j-1)+grid%c2h(k)) + (grid%c1h(k)*grid%mu_2(i,j)) + (grid%c1h(k)*grid%mu_2(i,j-1)))/grid%msfvx(i,j) ! v coupled with x
         ENDDO
         ENDDO
       ENDIF
       IF ( ipe .eq. ide ) THEN
         i = ide       
         DO j = max(jds,jps),min(jde-1,jpe)
         DO k = kps,kpe-1
           muut_2(i,k,j) = 0.5*((grid%c1h(k)*grid%mub(i,j)+grid%c2h(k))+(grid%c1h(k)*grid%mub(i-1,j)+grid%c2h(k)) + (grid%c1h(k)*grid%mu_2(i,j)) + (grid%c1h(k)*grid%mu_2(i-1,j)))/grid%msfuy(i,j) ! u coupled with y
         ENDDO
         ENDDO
       ENDIF

     END IF

   ELSE
   
!     write(6,*) ' uncoupling: setting mu arrays '

     DO j = max(jds,jps),min(jde-1,jpe)
     DO k = kps,kpe
     DO i = max(ids,ips),min(ide-1,ipe)
       mutf_2(i,k,j) = 1./((grid%c1f(k)*grid%Mub(i,j)+grid%c2f(k)) + (grid%c1f(k)*grid%Mu_2(i,j)))
       muwt_2(i,k,j) = grid%msfty(i,j)/((grid%c1f(k)*grid%Mub(i,j)+grid%c2f(k)) + (grid%c1f(k)*grid%Mu_2(i,j))) ! w coupled with y
     ENDDO
     ENDDO
     ENDDO

     DO j = max(jds,jps),min(jde-1,jpe)
     DO k = kps,kpe-1
     DO i = max(ids,ips),min(ide-1,ipe)
       muth_2(i,k,j) = 1./((grid%c1h(k)*grid%mub(i,j)+grid%c2h(k)) + (grid%c1h(k)*grid%mu_2(i,j)))
     ENDDO
     ENDDO
     ENDDO

!     write(6,*) ' uncoupling: setting muv arrays '

     DO j = max(jds,jps),min(jde-1,jpe)
     DO k = kps,kpe-1
     DO i = max(ids,ips),min(ide-1,ipe)
       muut_2(i,k,j) = 2.*grid%msfuy(i,j)/((grid%c1h(k)*grid%mub(i,j)+grid%c2h(k))+(grid%c1h(k)*grid%mub(i-1,j)+grid%c2h(k)) + (grid%c1h(k)*grid%mu_2(i,j)) + (grid%c1h(k)*grid%mu_2(i-1,j))) ! u coupled with y
     ENDDO
     ENDDO
     ENDDO

     DO j = max(jds,jps),min(jde-1,jpe)
     DO k = kps,kpe-1
     DO i = max(ids,ips),min(ide-1,ipe)
       muvt_2(i,k,j) = 2.*grid%msfvx(i,j)/((grid%c1h(k)*grid%mub(i,j)+grid%c2h(k))+(grid%c1h(k)*grid%mub(i,j-1)+grid%c2h(k)) + (grid%c1h(k)*grid%mu_2(i,j)) + (grid%c1h(k)*grid%mu_2(i,j-1))) ! v coupled with x
     ENDDO
     ENDDO
     ENDDO

     IF ( config_flags%nested .or. config_flags%specified .or. config_flags%polar ) THEN

       IF ( jpe .eq. jde ) THEN
         j = jde
         DO k = kps,kpe-1
         DO i = max(ids,ips),min(ide-1,ipe)
           muvt_2(i,k,j) = grid%msfvx(i,j)/((grid%c1h(k)*grid%mub(i,j-1)+grid%c2h(k)) + (grid%c1h(k)*grid%mu_2(i,j-1))) ! v coupled with x
         ENDDO
         ENDDO
       ENDIF
       IF ( ipe .eq. ide .AND. .NOT. config_flags%periodic_x ) THEN
         i = ide
         DO j = max(jds,jps),min(jde-1,jpe)
         DO k = kps,kpe-1
           muut_2(i,k,j) = grid%msfuy(i,j)/((grid%c1h(k)*grid%mub(i-1,j)+grid%c2h(k)) + (grid%c1h(k)*grid%mu_2(i-1,j))) ! u coupled with y
         ENDDO
         ENDDO
       ENDIF

     ELSE

       IF ( jpe .eq. jde ) THEN
         j = jde
         DO k = kps,kpe-1
         DO i = max(ids,ips),min(ide-1,ipe)
           muvt_2(i,k,j) = 2.*grid%msfvx(i,j)/((grid%c1h(k)*grid%mub(i,j)+grid%c2h(k))+(grid%c1h(k)*grid%mub(i,j-1)+grid%c2h(k)) + (grid%c1h(k)*grid%mu_2(i,j)) + (grid%c1h(k)*grid%mu_2(i,j-1))) ! v coupled with x
         ENDDO
         ENDDO
       ENDIF
       IF ( ipe .eq. ide ) THEN
         i = ide       
         DO j = max(jds,jps),min(jde-1,jpe)
         DO k = kps,kpe-1
           muut_2(i,k,j) = 2.*grid%msfuy(i,j)/((grid%c1h(k)*grid%mub(i,j)+grid%c2h(k))+(grid%c1h(k)*grid%mub(i-1,j)+grid%c2h(k)) + (grid%c1h(k)*grid%mu_2(i,j)) + (grid%c1h(k)*grid%mu_2(i-1,j))) ! u coupled with y
         ENDDO
         ENDDO
       ENDIF

     END IF

   END IF

   !  couple/uncouple mu point variables

   !$OMP PARALLEL DO   &
   !$OMP PRIVATE ( i,j,k,im )
   DO j = max(jds,jps),min(jde-1,jpe)

     DO k = kps,kpe
     DO i = max(ids,ips),min(ide-1,ipe)
       grid%ph_2(i,k,j) = grid%ph_2(i,k,j)*mutf_2(i,k,j)
       grid%w_2(i,k,j)  =  grid%w_2(i,k,j)*muwt_2(i,k,j)
     ENDDO
     ENDDO

     DO k = kps,kpe-1
     DO i = max(ids,ips),min(ide-1,ipe)
       grid%t_2(i,k,j)  =  grid%t_2(i,k,j)*muth_2(i,k,j)
     ENDDO
     ENDDO

     IF (num_3d_m >= PARAM_FIRST_SCALAR )  THEN
       DO im = PARAM_FIRST_SCALAR, num_3d_m
         DO k = kps,kpe-1
         DO i = max(ids,ips),min(ide-1,ipe)
           moist(i,k,j,im)  =  moist(i,k,j,im)*muth_2(i,k,j)
         ENDDO
         ENDDO
       ENDDO
     END IF

     IF (num_3d_c >= PARAM_FIRST_SCALAR )  THEN
       DO im = PARAM_FIRST_SCALAR, num_3d_c
         DO k = kps,kpe-1
         DO i = max(ids,ips),min(ide-1,ipe)
           chem(i,k,j,im)  =  chem(i,k,j,im)*muth_2(i,k,j)
         ENDDO
         ENDDO
       ENDDO
     END IF

     IF (num_3d_s >= PARAM_FIRST_SCALAR )  THEN
       DO im = PARAM_FIRST_SCALAR, num_3d_s
         DO k = kps,kpe-1
         DO i = max(ids,ips),min(ide-1,ipe)
           scalar(i,k,j,im)  =  scalar(i,k,j,im)*muth_2(i,k,j)
         ENDDO
         ENDDO
       ENDDO
     END IF

     IF (num_tracer >= PARAM_FIRST_SCALAR )  THEN
       DO im = PARAM_FIRST_SCALAR, num_tracer
         DO k = kps,kpe-1
         DO i = max(ids,ips),min(ide-1,ipe)
           tracer(i,k,j,im)  =  tracer(i,k,j,im)*muth_2(i,k,j)
         ENDDO
         ENDDO
       ENDDO
     END IF

!  do u and v

     DO k = kps,kpe-1
     DO i = max(ids,ips),min(ide,ipe)
       grid%u_2(i,k,j)  =  grid%u_2(i,k,j)*muut_2(i,k,j)
     ENDDO
     ENDDO

   ENDDO   ! j loop
   !$OMP END PARALLEL DO

   !$OMP PARALLEL DO   &
   !$OMP PRIVATE ( i,j,k )
   DO j = max(jds,jps),min(jde,jpe)
     DO k = kps,kpe-1
     DO i = max(ids,ips),min(ide-1,ipe)
       grid%v_2(i,k,j)  =  grid%v_2(i,k,j)*muvt_2(i,k,j)
     ENDDO
     ENDDO
   ENDDO
   !$OMP END PARALLEL DO
#endif

   IF ( config_flags%periodic_x .OR. config_flags%periodic_y ) THEN
     CALL set_physical_bc3d( grid%ph_1, 'w',        &
                             config_flags,                   &
                             ids,ide, jds,jde, kds,kde,  & ! domain dims
                             ims,ime, jms,jme, kms,kme,  & ! memory dims
                             ips,ipe, jps,jpe, kps,kpe,  & ! patch  dims
                             ips,ipe, jps,jpe, kps,kpe )
     CALL set_physical_bc3d( grid%ph_2, 'w',        &
                             config_flags,                   &
                             ids,ide, jds,jde, kds,kde,  & ! domain dims
                             ims,ime, jms,jme, kms,kme,  & ! memory dims
                             ips,ipe, jps,jpe, kps,kpe,  & ! patch  dims
                             ips,ipe, jps,jpe, kps,kpe )
     CALL set_physical_bc3d( grid%w_1, 'w',        &
                             config_flags,                   &
                             ids,ide, jds,jde, kds,kde,  & ! domain dims
                             ims,ime, jms,jme, kms,kme,  & ! memory dims
                             ips,ipe, jps,jpe, kps,kpe,  & ! patch  dims
                             ips,ipe, jps,jpe, kps,kpe )
     CALL set_physical_bc3d( grid%w_2, 'w',        &
                             config_flags,                   &
                             ids,ide, jds,jde, kds,kde,  & ! domain dims
                             ims,ime, jms,jme, kms,kme,  & ! memory dims
                             ips,ipe, jps,jpe, kps,kpe,  & ! patch  dims
                             ips,ipe, jps,jpe, kps,kpe )
     CALL set_physical_bc3d( grid%t_1, 't',        &
                             config_flags,                   &
                             ids,ide, jds,jde, kds,kde,  & ! domain dims
                             ims,ime, jms,jme, kms,kme,  & ! memory dims
                             ips,ipe, jps,jpe, kps,kpe,  & ! patch  dims
                             ips,ipe, jps,jpe, kps,kpe )
     CALL set_physical_bc3d( grid%t_2, 't',        &
                             config_flags,                   &
                             ids,ide, jds,jde, kds,kde,  & ! domain dims
                             ims,ime, jms,jme, kms,kme,  & ! memory dims
                             ips,ipe, jps,jpe, kps,kpe,  & ! patch  dims
                             ips,ipe, jps,jpe, kps,kpe )
     CALL set_physical_bc3d( grid%u_1, 'u',        &
                             config_flags,                   &
                             ids,ide, jds,jde, kds,kde,  & ! domain dims
                             ims,ime, jms,jme, kms,kme,  & ! memory dims
                             ips,ipe, jps,jpe, kps,kpe,  & ! patch  dims
                             ips,ipe, jps,jpe, kps,kpe )
     CALL set_physical_bc3d( grid%u_2, 'u',        &
                             config_flags,                   &
                             ids,ide, jds,jde, kds,kde,  & ! domain dims
                             ims,ime, jms,jme, kms,kme,  & ! memory dims
                             ips,ipe, jps,jpe, kps,kpe,  & ! patch  dims
                             ips,ipe, jps,jpe, kps,kpe )
     CALL set_physical_bc3d( grid%v_1, 'v',        &
                             config_flags,                   &
                             ids,ide, jds,jde, kds,kde,  & ! domain dims
                             ims,ime, jms,jme, kms,kme,  & ! memory dims
                             ips,ipe, jps,jpe, kps,kpe,  & ! patch  dims
                             ips,ipe, jps,jpe, kps,kpe )
     CALL set_physical_bc3d( grid%v_2, 'v',        &
                             config_flags,                   &
                             ids,ide, jds,jde, kds,kde,  & ! domain dims
                             ims,ime, jms,jme, kms,kme,  & ! memory dims
                             ips,ipe, jps,jpe, kps,kpe,  & ! patch  dims
                             ips,ipe, jps,jpe, kps,kpe )

     IF (num_3d_m >= PARAM_FIRST_SCALAR) THEN
       DO im = PARAM_FIRST_SCALAR , num_3d_m

     CALL set_physical_bc3d( moist(ims,kms,jms,im), 'p',        &
                             config_flags,                   &
                             ids,ide, jds,jde, kds,kde,  & ! domain dims
                             ims,ime, jms,jme, kms,kme,  & ! memory dims
                             ips,ipe, jps,jpe, kps,kpe,  & ! patch  dims
                             ips,ipe, jps,jpe, kps,kpe )
       ENDDO
     ENDIF


     IF (num_3d_c >= PARAM_FIRST_SCALAR) THEN
       DO im = PARAM_FIRST_SCALAR , num_3d_c

     CALL set_physical_bc3d( chem(ims,kms,jms,im), 'p',        &
                             config_flags,                   &
                             ids,ide, jds,jde, kds,kde,  & ! domain dims
                             ims,ime, jms,jme, kms,kme,  & ! memory dims
                             ips,ipe, jps,jpe, kps,kpe,  & ! patch  dims
                             ips,ipe, jps,jpe, kps,kpe )
     ENDDO
     ENDIF

     IF (num_3d_s >= PARAM_FIRST_SCALAR) THEN
       DO im = PARAM_FIRST_SCALAR , num_3d_s

     CALL set_physical_bc3d( scalar(ims,kms,jms,im), 'p',        &
                             config_flags,                   &
                             ids,ide, jds,jde, kds,kde,  & ! domain dims
                             ims,ime, jms,jme, kms,kme,  & ! memory dims
                             ips,ipe, jps,jpe, kps,kpe,  & ! patch  dims
                             ips,ipe, jps,jpe, kps,kpe )
     ENDDO
     ENDIF

     IF (num_tracer >= PARAM_FIRST_SCALAR) THEN
       DO im = PARAM_FIRST_SCALAR , num_tracer

     CALL set_physical_bc3d( tracer(ims,kms,jms,im), 'p',        &
                             config_flags,                   &
                             ids,ide, jds,jde, kds,kde,  & ! domain dims
                             ims,ime, jms,jme, kms,kme,  & ! memory dims
                             ips,ipe, jps,jpe, kps,kpe,  & ! patch  dims
                             ips,ipe, jps,jpe, kps,kpe )
     ENDDO
     ENDIF

   ENDIF

#ifdef DM_PARALLEL
# include "HALO_EM_COUPLE_B.inc"
# include "PERIOD_EM_COUPLE_B.inc"
#ifdef WRF_OPENACC
!$acc wait(1)
#endif
#endif

END SUBROUTINE couple_or_uncouple_em

#ifdef WRF_OPENACC
SUBROUTINE couple_or_uncouple_em_acc ( couple, bdy_special, periodic_x,                            &
           ids, ide, jds, jde, ims, ime, jms, jme, kms, kme, ips, ipe, jps, jpe, kps, kpe,       &
           c1f, c2f, c1h, c2h, mub, mu_2, msfty, msfuy, msfvx,                                  &
           ph_2, w_2, t_2, u_2, v_2,                                                            &
           moist, n_moist, chem, n_chem, scalar, n_scalar, tracer, n_tracer )
   USE module_state_description, ONLY : PARAM_FIRST_SCALAR
   USE module_ysu_gpu_workspace, ONLY : ysu_mul_rounded
   IMPLICIT NONE

   ! Evaluation order reproduces the host -O2 code of the original loops (S0 object).
   ! General u/v: ((B + round(c1h*mu_2(i,j))) + c1h*mu_2(i-1 or j-1)) + A.
   ! Uncouple muth: 1/(A + round(c1h*mu_2)).

   LOGICAL, INTENT(IN) :: couple, bdy_special, periodic_x
   INTEGER, INTENT(IN) :: ids, ide, jds, jde, ims, ime, jms, jme, kms, kme, &
                          ips, ipe, jps, jpe, kps, kpe
   INTEGER, INTENT(IN) :: n_moist, n_chem, n_scalar, n_tracer
   REAL, INTENT(IN) :: c1f(kms:kme), c2f(kms:kme), c1h(kms:kme), c2h(kms:kme)
   REAL, INTENT(IN) :: mub(ims:ime,jms:jme), mu_2(ims:ime,jms:jme), &
                       msfty(ims:ime,jms:jme), msfuy(ims:ime,jms:jme), msfvx(ims:ime,jms:jme)
   REAL, INTENT(INOUT) :: ph_2(ims:ime,kms:kme,jms:jme), w_2(ims:ime,kms:kme,jms:jme), &
                          t_2(ims:ime,kms:kme,jms:jme), u_2(ims:ime,kms:kme,jms:jme), &
                          v_2(ims:ime,kms:kme,jms:jme)
   REAL, INTENT(INOUT) :: moist(ims:ime,kms:kme,jms:jme,n_moist), &
                          chem(ims:ime,kms:kme,jms:jme,n_chem), &
                          scalar(ims:ime,kms:kme,jms:jme,n_scalar), &
                          tracer(ims:ime,kms:kme,jms:jme,n_tracer)

   LOGICAL :: cpl, bspec, perx
   INTEGER :: i, j, k, im, jbs, jbe1, jbev, ibs, ibe1, ibeu
   INTEGER :: ide_l, jde_l, kps_l, kpe_l, pfs
   INTEGER :: n_moist_l, n_chem_l, n_scalar_l, n_tracer_l
   REAL :: fm, fw, fh, fu, fv, rc1, rm2

   cpl = couple
   bspec = bdy_special
   perx = periodic_x
   jbs = max(jds,jps)
   jbe1 = min(jde-1,jpe)
   jbev = min(jde,jpe)
   ibs = max(ids,ips)
   ibe1 = min(ide-1,ipe)
   ibeu = min(ide,ipe)
   ide_l = ide
   jde_l = jde
   kps_l = kps
   kpe_l = kpe
   pfs = PARAM_FIRST_SCALAR
   n_moist_l = n_moist
   n_chem_l = n_chem
   n_scalar_l = n_scalar
   n_tracer_l = n_tracer

   !$acc parallel loop gang vector collapse(3) async(1) private(fm,fw)
   DO j = jbs,jbe1
   DO k = kps_l,kpe_l
   DO i = ibs,ibe1
     IF (cpl) THEN
       fm = (c1f(k)*mub(i,j)+c2f(k)) + (c1f(k)*mu_2(i,j))
       fw = ((c1f(k)*mub(i,j)+c2f(k)) + (c1f(k)*mu_2(i,j)))/msfty(i,j)
     ELSE
       fm = 1./((c1f(k)*mub(i,j)+c2f(k)) + (c1f(k)*mu_2(i,j)))
       fw = msfty(i,j)/((c1f(k)*mub(i,j)+c2f(k)) + (c1f(k)*mu_2(i,j)))
     END IF
     ph_2(i,k,j) = ph_2(i,k,j)*fm
     w_2(i,k,j) = w_2(i,k,j)*fw
   END DO
   END DO
   END DO

   !$acc parallel loop gang vector collapse(3) async(1) private(fh,rc1,rm2)
   DO j = jbs,jbe1
   DO k = kps_l,kpe_l-1
   DO i = ibs,ibe1
     IF (cpl) THEN
       fh = (c1h(k)*mub(i,j)+c2h(k)) + (c1h(k)*mu_2(i,j))
     ELSE
       ! ysu_mul_rounded reproduces the separately rounded host product c1h(k)*mu_2(i,j).
       rc1 = c1h(k)
       rm2 = mu_2(i,j)
       fh = 1./((c1h(k)*mub(i,j)+c2h(k)) + ysu_mul_rounded(rc1, rm2))
     END IF
     t_2(i,k,j) = t_2(i,k,j)*fh
   END DO
   END DO
   END DO

   IF (n_moist >= pfs) THEN
     !$acc parallel loop gang vector collapse(4) async(1) private(fh,rc1,rm2)
     DO im = pfs,n_moist_l
     DO j = jbs,jbe1
     DO k = kps_l,kpe_l-1
     DO i = ibs,ibe1
       IF (cpl) THEN
         fh = (c1h(k)*mub(i,j)+c2h(k)) + (c1h(k)*mu_2(i,j))
       ELSE
         rc1 = c1h(k)
         rm2 = mu_2(i,j)
         fh = 1./((c1h(k)*mub(i,j)+c2h(k)) + ysu_mul_rounded(rc1, rm2))
       END IF
       moist(i,k,j,im) = moist(i,k,j,im)*fh
     END DO
     END DO
     END DO
     END DO
   END IF

   IF (n_chem >= pfs) THEN
     !$acc parallel loop gang vector collapse(4) async(1) private(fh,rc1,rm2)
     DO im = pfs,n_chem_l
     DO j = jbs,jbe1
     DO k = kps_l,kpe_l-1
     DO i = ibs,ibe1
       IF (cpl) THEN
         fh = (c1h(k)*mub(i,j)+c2h(k)) + (c1h(k)*mu_2(i,j))
       ELSE
         rc1 = c1h(k)
         rm2 = mu_2(i,j)
         fh = 1./((c1h(k)*mub(i,j)+c2h(k)) + ysu_mul_rounded(rc1, rm2))
       END IF
       chem(i,k,j,im) = chem(i,k,j,im)*fh
     END DO
     END DO
     END DO
     END DO
   END IF

   IF (n_scalar >= pfs) THEN
     !$acc parallel loop gang vector collapse(4) async(1) private(fh,rc1,rm2)
     DO im = pfs,n_scalar_l
     DO j = jbs,jbe1
     DO k = kps_l,kpe_l-1
     DO i = ibs,ibe1
       IF (cpl) THEN
         fh = (c1h(k)*mub(i,j)+c2h(k)) + (c1h(k)*mu_2(i,j))
       ELSE
         rc1 = c1h(k)
         rm2 = mu_2(i,j)
         fh = 1./((c1h(k)*mub(i,j)+c2h(k)) + ysu_mul_rounded(rc1, rm2))
       END IF
       scalar(i,k,j,im) = scalar(i,k,j,im)*fh
     END DO
     END DO
     END DO
     END DO
   END IF

   IF (n_tracer >= pfs) THEN
     !$acc parallel loop gang vector collapse(4) async(1) private(fh,rc1,rm2)
     DO im = pfs,n_tracer_l
     DO j = jbs,jbe1
     DO k = kps_l,kpe_l-1
     DO i = ibs,ibe1
       IF (cpl) THEN
         fh = (c1h(k)*mub(i,j)+c2h(k)) + (c1h(k)*mu_2(i,j))
       ELSE
         rc1 = c1h(k)
         rm2 = mu_2(i,j)
         fh = 1./((c1h(k)*mub(i,j)+c2h(k)) + ysu_mul_rounded(rc1, rm2))
       END IF
       tracer(i,k,j,im) = tracer(i,k,j,im)*fh
     END DO
     END DO
     END DO
     END DO
   END IF

   !$acc parallel loop gang vector collapse(3) async(1) private(fu,rc1,rm2)
   DO j = jbs,jbe1
   DO k = kps_l,kpe_l-1
   DO i = ibs,ibeu
     IF (i == ide_l .AND. bspec .AND. .NOT. perx) THEN
       IF (cpl) THEN
         fu = ((c1h(k)*mub(i-1,j)+c2h(k)) + (c1h(k)*mu_2(i-1,j)))/msfuy(i,j)
       ELSE
         fu = msfuy(i,j)/((c1h(k)*mub(i-1,j)+c2h(k)) + (c1h(k)*mu_2(i-1,j)))
       END IF
     ELSE
       IF (cpl) THEN
         rc1 = c1h(k)
         rm2 = mu_2(i,j)
         fu = 0.5*((((c1h(k)*mub(i-1,j)+c2h(k)) + ysu_mul_rounded(rc1, rm2)) + c1h(k)*mu_2(i-1,j)) + (c1h(k)*mub(i,j)+c2h(k)))/msfuy(i,j)
       ELSE
         rc1 = c1h(k)
         rm2 = mu_2(i,j)
         fu = 2.*msfuy(i,j)/((((c1h(k)*mub(i-1,j)+c2h(k)) + ysu_mul_rounded(rc1, rm2)) + c1h(k)*mu_2(i-1,j)) + (c1h(k)*mub(i,j)+c2h(k)))
       END IF
     END IF
     u_2(i,k,j) = u_2(i,k,j)*fu
   END DO
   END DO
   END DO

   !$acc parallel loop gang vector collapse(3) async(1) private(fv,rc1,rm2)
   DO j = jbs,jbev
   DO k = kps_l,kpe_l-1
   DO i = ibs,ibe1
     IF (j == jde_l .AND. bspec) THEN
       IF (cpl) THEN
         fv = ((c1h(k)*mub(i,j-1)+c2h(k)) + (c1h(k)*mu_2(i,j-1)))/msfvx(i,j)
       ELSE
         fv = msfvx(i,j)/((c1h(k)*mub(i,j-1)+c2h(k)) + (c1h(k)*mu_2(i,j-1)))
       END IF
     ELSE
       IF (cpl) THEN
         rc1 = c1h(k)
         rm2 = mu_2(i,j)
         fv = 0.5*((((c1h(k)*mub(i,j-1)+c2h(k)) + ysu_mul_rounded(rc1, rm2)) + c1h(k)*mu_2(i,j-1)) + (c1h(k)*mub(i,j)+c2h(k)))/msfvx(i,j)
       ELSE
         rc1 = c1h(k)
         rm2 = mu_2(i,j)
         fv = 2.*msfvx(i,j)/((((c1h(k)*mub(i,j-1)+c2h(k)) + ysu_mul_rounded(rc1, rm2)) + c1h(k)*mu_2(i,j-1)) + (c1h(k)*mub(i,j)+c2h(k)))
       END IF
     END IF
     v_2(i,k,j) = v_2(i,k,j)*fv
   END DO
   END DO
   END DO

   !$acc wait(1)
   RETURN
END SUBROUTINE couple_or_uncouple_em_acc

#endif
LOGICAL FUNCTION cd_feedback_mask( pig, ips_save, ipe_save , pjg, jps_save, jpe_save, xstag, ystag )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: pig, ips_save, ipe_save , pjg, jps_save, jpe_save
   LOGICAL, INTENT(IN) :: xstag, ystag

   INTEGER ioff, joff, spec_zone

   CALL nl_get_spec_zone( 1, spec_zone )
   ioff = 0 ; joff = 0
   IF ( xstag  ) ioff = 1
   IF ( ystag  ) joff = 1

   cd_feedback_mask = ( pig .ge. ips_save+spec_zone        .and.      &
                           pjg .ge. jps_save+spec_zone        .and.      &
                           pig .le. ipe_save-spec_zone  +ioff .and.      &
                           pjg .le. jpe_save-spec_zone  +joff           )


END FUNCTION cd_feedback_mask

