!wrf:model_layer:physics
!
! Code contributed by Gonzalo Miguez-Macho, Univ. de Santiago de Compostela, Galicia, Spain
!
! Added capability to spectrally nudge water vapor mixing ratio, and added
! user-definable lid for nudging potential temperature and water vapor mixing
! ratio. (Tanya Spero, U.S. Environmental Protection Agency -- October 2017)
!
! Changed logic for determining next nudging time to rely on minutes elapsed
! since restart (CURR_MINS2) rather than on minutes since initialization
! (XTIME). The REAL variable, XTIME, will become imprecise after 1 X 2^24
! minutes (just under 32 years of continuous simulation). Cannot remove all
! reliance on XTIME because actual end time is in absolute minutes. Using XTIME
! results in spectral nudging analyses ingested at the wrong times, beginning
! 23 years and 3.5 months into a continous simulation. Purposefully not
! modifying the ramping function because pragmatically we will not get
! very large XTIME values in any situation where the off-ramp for nudging would
! be used. (Tanya Spero, U.S. Environmental Protection Agency -- June 2024)

MODULE module_fdda_spnudging

#ifdef DM_PARALLEL
  USE module_dm , ONLY : ntasks_x, ntasks_y, local_communicator_x, local_communicator_y, data_order_xzy
#endif
  USE module_wrf_error , ONLY : wrf_err_message
#if defined( WRF_OPENACC ) && defined( DM_PARALLEL ) && ! defined( STUBMPI )
! Phase 33: work arrays of spectral_nudging_acc (allocatable: managed memory under -gpu=mem:managed)
  REAL, ALLOCATABLE, SAVE :: spn_wpbl(:,:,:,:), spn_wzfac(:,:)
  REAL(KIND=8), ALLOCATABLE, SAVE :: spn_bx(:,:), spn_by(:,:)
! Gather buffers: static (not managed) host arrays with a device copy.  The partial coefficients are copied
! to the host (update self), gathered on the host, copied back (update device).  Managed buffers made MPI
! fault them to the host every call; passing the device copy to GPU-aware Cray MPICH (host_data) failed in
! its intra-node large-message path (MPIDI_CRAY_Common_lmt_export_mem: Invalid count).
  INTEGER, PARAMETER :: SPN_NSBUF = 2097152, SPN_NRBUF = 8388608
  REAL(KIND=8), SAVE :: spn_sbuf(SPN_NSBUF), spn_rbuf(SPN_NRBUF)
  !$acc declare create(spn_sbuf, spn_rbuf)
  INTEGER, SAVE :: spn_bx_key(4) = 0, spn_by_key(4) = 0
#endif

CONTAINS
!
!-------------------------------------------------------------------
!
   SUBROUTINE spectral_nudging(grid,itimestep,dt,xtime,curr_mins2, &
               id,analysis_interval, end_fdda_hour, &
               if_no_pbl_nudging_uv, if_no_pbl_nudging_t, if_no_pbl_nudging_ph,if_no_pbl_nudging_q,&
               if_zfac_uv, k_zfac_uv, dk_zfac_uv, & 
               if_zfac_t, k_zfac_t, dk_zfac_t, &
               if_zfac_ph, k_zfac_ph, dk_zfac_ph, &
               if_zfac_q, k_zfac_q, dk_zfac_q, ktrop, &
               guv, gt, gph, gq, if_ramping, dtramp_min, xwavenum, ywavenum, &
               u3d,v3d,th3d,ph3d,qv3d,                 &
               u_ndg_old,v_ndg_old,t_ndg_old,ph_ndg_old,q_ndg_old,       &
               u_ndg_new,v_ndg_new,t_ndg_new,ph_ndg_new,q_ndg_new,       &
               RUNDGDTEN,RVNDGDTEN,RTHNDGDTEN,RPHNDGDTEN,RQVNDGDTEN,&
               pblh, ht, z, z_at_w,                             &
               ids,ide, jds,jde, kds,kde,                           &
               ims,ime, jms,jme, kms,kme,                           &
               i_start,i_end, j_start,j_end, kts,kte, num_tiles, &
               ips,ipe,jps,jpe,kps,kpe,                   &
               imsx,imex,jmsx,jmex,kmsx,kmex,                    &
               ipsx,ipex,jpsx,jpex,kpsx,kpex,                   &
               imsy,imey,jmsy,jmey,kmsy,kmey,                    &
               ipsy,ipey,jpsy,jpey,kpsy,kpey                   )



   USE module_state_description
   USE module_domain, ONLY : domain

!-------------------------------------------------------------------
   implicit none
!-------------------------------------------------------------------
!-- u3d         3d u-velocity staggered on u points
!-- v3d         3d v-velocity staggered on v points
!-- th3d        3d potential temperature (k)
!-- ph3d        3d perturbation geopotential
!-- qv3d        3d water vapor mixing ratio
!-- rundgdten   staggered u tendency due to
!               spectral nudging (m/s/s)
!-- rvndgdten   staggered v tendency due to
!               spectral nudging (m/s/s)
!-- rthndgdten  theta tendency due to
!               spectral nudging (K/s)
!-- phndgdten  ph tendency due to
!               spectral nudging (m2/s2/s)
!-- qvndgdten   qv tendency due to
!               spectral nudging (kg/kg/s)
!-- ids         start index for i in domain
!-- ide         end index for i in domain
!-- jds         start index for j in domain
!-- jde         end index for j in domain
!-- kds         start index for k in domain
!-- kde         end index for k in domain
!-- ims         start index for i in memory
!-- ime         end index for i in memory
!-- jms         start index for j in memory
!-- jme         end index for j in memory
!-- kms         start index for k in memory
!-- kme         end index for k in memory
!-- its         start index for i in tile
!-- ite         end index for i in tile
!-- jts         start index for j in tile
!-- jte         end index for j in tile
!-- kts         start index for k in tile
!-- kte         end index for k in tile
!-------------------------------------------------------------------
!
   TYPE(domain) , TARGET          :: grid

   INTEGER,  INTENT(IN)   ::      itimestep, analysis_interval, end_fdda_hour

   INTEGER,  INTENT(IN)   ::      if_no_pbl_nudging_uv, if_no_pbl_nudging_t, &
                                  if_no_pbl_nudging_ph, if_no_pbl_nudging_q
   INTEGER,  INTENT(IN)   ::      if_zfac_uv, if_zfac_t, if_zfac_ph, if_zfac_q
   INTEGER,  INTENT(IN)   ::      k_zfac_uv,  k_zfac_t, k_zfac_ph, k_zfac_q
   INTEGER,  INTENT(IN)   ::      dk_zfac_uv,  dk_zfac_t, dk_zfac_ph, dk_zfac_q
   INTEGER,  INTENT(IN)   ::      ktrop
   INTEGER,  INTENT(IN)   ::      if_ramping
   INTEGER,  INTENT(IN)   ::      xwavenum,ywavenum

   INTEGER , INTENT(IN)   ::      id
   REAL,     INTENT(IN)   ::      DT, xtime, dtramp_min, curr_mins2

   INTEGER,  INTENT(IN)   ::      ids,ide, jds,jde, kds,kde, &
                                  ims,ime, jms,jme, kms,kme, &
                                  kts,kte, num_tiles,        &
                                  ips,ipe,jps,jpe,kps,kpe,   &
                                  imsx,imex,jmsx,jmex,kmsx,kmex,   &
                                  ipsx,ipex,jpsx,jpex,kpsx,kpex,   &
                                  imsy,imey,jmsy,jmey,kmsy,kmey,   &
                                  ipsy,ipey,jpsy,jpey,kpsy,kpey 

   INTEGER, DIMENSION(num_tiles), INTENT(IN) ::                   &
  &                                    i_start,i_end,j_start,j_end
 
   REAL,     DIMENSION( ims:ime, kms:kme, jms:jme ), &
             INTENT(IN)   ::                  ph3d, &
                                              qv3d, &
                                              th3d, &
                                                 z, &
                                            z_at_w

   REAL,     DIMENSION( ims:ime, kms:kme, jms:jme ), &
             INTENT(INOUT)   ::           rundgdten, &
                                          rvndgdten, &
                                         rthndgdten, &
                                         rphndgdten, &
                                         rqvndgdten


   REAL,     DIMENSION( ims:ime, kms:kme, jms:jme ), &
             INTENT(INOUT)   ::           u_ndg_old, &
                                          v_ndg_old, &
                                          t_ndg_old, &
                                          ph_ndg_old, &
                                          q_ndg_old, &
                                          u_ndg_new, &
                                          v_ndg_new, &
                                          t_ndg_new, &
                                          ph_ndg_new, &
                                          q_ndg_new

   REAL,     DIMENSION( ims:ime, kms:kme, jms:jme ), &
             INTENT(IN)   ::                    u3d, &
                                                v3d

   REAL,  DIMENSION( ims:ime, jms:jme ), INTENT(IN) :: pblh, &
                                                         ht

   REAL, INTENT(IN)    :: guv, gt ,gph, gq

   INTEGER             :: its,ite, jts,jte,ij
   INTEGER             :: i, j, k, itsu, jtsv, itf, jtf, ktf, i0, k0, j0
   REAL                :: xtime_old, xtime_new, coef, val_analysis
   INTEGER             :: kpbl, dbg_level

   REAL                :: zpbl, zagl, zagl_bot, zagl_top, tfac, actual_end_fdda_min
   REAL, DIMENSION( ips:ipe, kps:kpe, jps:jpe, 5 ) :: wpbl  ! 1: u, 2: v, 3: t, 4: ph, 5: q
   REAL, DIMENSION( kps:kpe, 5 )                   :: wzfac ! 1: u, 2: v, 3: t, 4: ph, 5: q

   LOGICAL , EXTERNAL  :: wrf_dm_on_monitor

   CHARACTER (LEN=256) :: wrf_err_message

#if  ! ( NMM_CORE == 1 )

      DO ij = 1 , num_tiles
          its=i_start(ij)
          ite=i_end(ij)
          jts=j_start(ij)
          jte=j_end(ij)
      ENDDO
!GMM default values for vertical coefficients, set here
   wpbl(:,:,:,:) = 1.0
   wzfac(:,:) = 1.0

 !$OMP PARALLEL DO   &
 !$OMP PRIVATE ( ij, i,j,k ) ! only for part of the calculation.
 DO ij = 1 , num_tiles
     DO j = jts, jte
     DO k = kts, kte
     DO i = its, ite
       RUNDGDTEN(i,k,j) = 0.0
       RVNDGDTEN(i,k,j) = 0.0
       RTHNDGDTEN(i,k,j) = 0.0
       RPHNDGDTEN(i,k,j) = 0.0
       RQVNDGDTEN(i,k,j) = 0.0
     ENDDO
     ENDDO
     ENDDO
 ENDDO
 !$OMP END PARALLEL DO

 actual_end_fdda_min = end_fdda_hour*60.0
 IF( if_ramping == 1 .AND. dtramp_min > 0.0 ) &
       actual_end_fdda_min = end_fdda_hour*60.0 + ABS(dtramp_min)
 IF( xtime > actual_end_fdda_min ) RETURN

 !$OMP PARALLEL DO   &
 !$OMP PRIVATE ( ij, i,j,k ) ! only for part of the calculation. 
 !GMM Transpose and filtering needs to be done on patch
 
 DO ij = 1 , num_tiles

!  actual_end_fdda_min = end_fdda_hour*60.0
!  IF( if_ramping == 1 .AND. dtramp_min > 0.0 ) &
!      actual_end_fdda_min = end_fdda_hour*60.0 + ABS(dtramp_min)

   xtime_old = FLOOR(curr_mins2/analysis_interval) * analysis_interval * 1.0
   xtime_new = xtime_old + analysis_interval
   coef = (curr_mins2-xtime_old)/(xtime_new-xtime_old)

   IF ( wrf_dm_on_monitor()) THEN

     CALL get_wrf_debug_level( dbg_level )

     IF( curr_mins2-xtime_old < 0.5*dt/60.0 ) THEN

       IF( xtime < end_fdda_hour*60.0 ) THEN
         WRITE(wrf_err_message,FMT='(a,i2.2,a,f15.3,a)') &
          'D',id,' Spectral nudging read in new data at time = ', xtime, ' min.'
         CALL wrf_message( TRIM(wrf_err_message) )
         WRITE(wrf_err_message,FMT='(a,i2.2,a,2(f15.3,1x),a)') &
          'D',id,' Spectral nudging bracketing times = ', xtime_old, xtime_new, ' min.'
         CALL wrf_message( TRIM(wrf_err_message) )
       ENDIF

       actual_end_fdda_min = end_fdda_hour*60.0
       IF( if_ramping == 1 .AND. dtramp_min > 0.0 ) &
           actual_end_fdda_min = end_fdda_hour*60.0 + ABS(dtramp_min)

       IF( dbg_level .GE. 10 .AND. xtime <= actual_end_fdda_min ) THEN
!        Find the mid point of the tile and print out the sample values
         i0 = (ite-its)/2+its
         j0 = (jte-jts)/2+jts 

         IF( guv > 0.0 ) THEN
           DO k = kts, kte
             WRITE(wrf_err_message,'(a,i1,a,3i4,a,f10.4,a,f10.4)') &
               '    D0',id,' sample analysis values at i,k,j=', i0, k, j0, &
               ' u_ndg_old=', u_ndg_old(i0,k,j0), ' u_ndg_new=', u_ndg_new(i0,k,j0)
             CALL wrf_message( TRIM(wrf_err_message) )
           ENDDO
           DO k = kts, kte
             WRITE(wrf_err_message,'(a,i1,a,3i4,a,f10.4,a,f10.4)') &
               '    D0',id,' sample analysis values at i,k,j=', i0, k, j0, &
               ' v_ndg_old=', v_ndg_old(i0,k,j0), ' v_ndg_new=', v_ndg_new(i0,k,j0)
             CALL wrf_message( TRIM(wrf_err_message) )
           ENDDO
         ENDIF

         IF( gt > 0.0 ) THEN
           DO k = kts, kte
             WRITE(wrf_err_message,'(a,i1,a,3i4,a,f10.4,a,f10.4)') &
               '    D0',id,' sample analysis values at i,k,j=', i0, k, j0, &
               ' t_ndg_old=', t_ndg_old(i0,k,j0), ' t_ndg_new=', t_ndg_new(i0,k,j0)
             CALL wrf_message( TRIM(wrf_err_message) )
           ENDDO
         ENDIF

         IF( gph > 0.0 ) THEN
           DO k = kts, kte
             WRITE(wrf_err_message,'(a,i1,a,3i4,a,f10.4,a,f10.4)') &
               '    D0',id,' sample analysis values at i,k,j=', i0, k, j0, &
               ' ph_ndg_old=', ph_ndg_old(i0,k,j0), ' ph_ndg_new=', ph_ndg_new(i0,k,j0)
             CALL wrf_message( TRIM(wrf_err_message) )
           ENDDO
         ENDIF

         IF( gq > 0.0 ) THEN
           DO k = kts, kte
             WRITE(wrf_err_message,'(a,i1,a,3i4,a,f10.4,a,f10.4)') &
               '    D0',id,' sample analysis values at i,k,j=', i0, k, j0, &
               ' q_ndg_old=', q_ndg_old(i0,k,j0), ' q_ndg_new=', q_ndg_new(i0,k,j0)
             CALL wrf_message( TRIM(wrf_err_message) )
           ENDDO
         ENDIF

       ENDIF
     ENDIF
   ENDIF

   jtsv=MAX0(jts,jds+1)
   itsu=MAX0(its,ids+1)

   jtf=MIN0(jte,jde-1)
   ktf=MIN0(kte,kde-1)
   itf=MIN0(ite,ide-1)
!
! If the user-defined namelist switches (if_no_pbl_nudging_uv, if_no_pbl_nudging_t, 
! if_no_pbl_nudging_ph swithes) are set to 1, compute the weighting function, wpbl(:,k,:,:), 
! based on the PBL depth.  wpbl = 1 above the PBL and wpbl = 0 in the PBL.  If all 
! the switche are set to zero, wpbl = 1 (default value).
!
!GMM If those are set to zero, then check if the user-defined namelist switches (if_zfac_uv, if_zfac_t,
! if_zfac_ph swithes) are set to 1, compute the weighting function, wzfac(k,:),
! based on the namelist specified k values (k_zfac_uv, k_zfac_t and k_zfac_ph) 
! below which analysis nudging is turned off (wzfac = 1 above k_zfac_x and = 0 in below k_zfac_x).
!  The strength of nudging increases linearly from k_zfac to kzfac + dk_zfac 
! (dk_zfac_uv, dk_zfac_t and kd_zfac_ph are also set in the namelist, default value is 1).
!If all switches are set to zero, wzfac = 1 (default value).
!
! TLS: The above conditions also apply to Qv. (October 2017)
! TLS: Allow user-definable lid (KTROP, via the namelist) that can be used to
!      restrict nudging of potential temperature and water vapor mixing ratio
!      above a layer.  Nudging of both theta and Qv will be at 0.5 strength
!      at the user-defined layer and will be 0.0 above that layer.  Setting
!      KTROP=0 will allow nudging to the top of the model.  U, V, andd PHI are
!      not affected by KTROP.  KTROP is separate from the PBL and ZFAC options.
!      Using KTROP with the PBL restriction can effectively limit nudging of
!      theta and Qv to the free troposphere.  Ideally KTROP will be refined or
!      supplemented with the space and time varying tropopause.  The lower limit
!      for KTROP is arbitrarily set to the index of the middle layer of the
!      number of layers in a given simulation.  (October 2017)

   IF( if_no_pbl_nudging_uv == 1 ) THEN

     DO j=jts,jtf 
     DO i=itsu,itf

       kpbl = 1
       zpbl = 0.5 * ( pblh(i-1,j) + pblh(i,j) )

       loop_ku: DO k=kts,ktf 
         zagl_bot = 0.5 * ( z_at_w(i-1,k,  j)-ht(i-1,j) + z_at_w(i,k,  j)-ht(i,j) )
         zagl_top = 0.5 * ( z_at_w(i-1,k+1,j)-ht(i-1,j) + z_at_w(i,k+1,j)-ht(i,j) )
         IF( zpbl >= zagl_bot .AND. zpbl < zagl_top ) THEN
           kpbl = k
           EXIT loop_ku
         ENDIF
       ENDDO loop_ku

       DO k=kts,ktf
          wpbl(i, k, j, 1) = max ( min ( float(k-kpbl) / float(dk_zfac_uv) , 1. ) , 0.)
       ENDDO

     ENDDO
     ENDDO

     DO i=its,itf
     DO j=jtsv,jtf

       kpbl = 1
       zpbl = 0.5 * ( pblh(i,j-1) + pblh(i,j) )

       loop_kv: DO k=kts,ktf
         zagl_bot = 0.5 * ( z_at_w(i,k,  j-1)-ht(i,j-1) + z_at_w(i,k,  j)-ht(i,j) )
         zagl_top = 0.5 * ( z_at_w(i,k+1,j-1)-ht(i,j-1) + z_at_w(i,k+1,j)-ht(i,j) )
         IF( zpbl >= zagl_bot .AND. zpbl < zagl_top ) THEN
           kpbl = k
           EXIT loop_kv
         ENDIF
       ENDDO loop_kv

       DO k=kts,ktf
          wpbl(i, k, j, 2) = max ( min ( float(k-kpbl) / float(dk_zfac_uv) , 1. ) , 0.)
       ENDDO

     ENDDO
     ENDDO

   ELSEIF( if_zfac_uv == 1 ) THEN

     DO j=jts,jte
     DO k=kts,ktf
     DO i=its,ite
          wpbl(i, k, j, 1) = max ( min ( float(k-k_zfac_uv) / float(dk_zfac_uv) , 1. ) , 0.)
          wpbl(i, k, j, 2) = wpbl(i, k, j, 1)
     ENDDO
     ENDDO
     ENDDO

   ENDIF


   IF( if_no_pbl_nudging_t == 1 ) THEN
   
     DO j=jts,jtf
     DO i=its,itf

       kpbl = 1
       zpbl = pblh(i,j)
        
       loop_kt: DO k=kts,ktf
         zagl_bot = z_at_w(i,k,  j)-ht(i,j)
         zagl_top = z_at_w(i,k+1,j)-ht(i,j)
         IF( zpbl >= zagl_bot .AND. zpbl < zagl_top ) THEN
           kpbl = k
           EXIT loop_kt
         ENDIF
       ENDDO loop_kt

       DO k=kts,ktf
          wpbl(i, k, j, 3) = max ( min ( float(k-kpbl) / float(dk_zfac_t) , 1. ) , 0.)
       ENDDO 
        
     ENDDO
     ENDDO

   ELSEIF( if_zfac_t == 1 ) THEN

     DO j=jts,jtf
     DO k=kts,ktf
     DO i=its,itf
          wpbl(i, k, j, 3) = max ( min ( float(k-k_zfac_t) / float(dk_zfac_t) , 1. ) , 0.)
     ENDDO
     ENDDO
     ENDDO

   ENDIF


!~~~Restricting nudging of temperature above a level KTROP to consider
!~~~deficiencies and gradients in temperature above tropopause.
     IF ( ktrop > 0 ) THEN

       DO j=jts,jtf
       DO i=its,itf
           wpbl(i, ktrop, j, 3) = wpbl(i, ktrop, j, 3) * 0.5
       ENDDO
       ENDDO

       DO j=jts,jtf
       DO k=ktrop+1,ktf
       DO i=its,itf
            wpbl(i, k, j, 3) = 0.0
       ENDDO
       ENDDO
       ENDDO

     ENDIF
!~~~End KTROP mods for potential temperature


   IF( if_no_pbl_nudging_ph == 1 ) THEN
   
     DO j=jts,jtf
     DO i=its,itf

       kpbl = 1
       zpbl = pblh(i,j)
          
       loop_kph: DO k=kts,kte
         zagl = z_at_w(i,k,  j)-ht(i,j)
         IF( zpbl >= zagl) THEN
           kpbl = k
           EXIT loop_kph
         ENDIF
       ENDDO loop_kph

       DO k=kts,kte
          wpbl(i, k, j, 4) = max ( min ( float(k-kpbl) / float(dk_zfac_ph) , 1. ) , 0.)
       ENDDO 
            
     ENDDO  
     ENDDO
        
   ELSEIF( if_zfac_ph == 1 ) THEN

     DO j=jts,jtf
     DO k=kts,kte
     DO i=its,itf
          wpbl(i, k, j, 4) = max ( min ( float(k-k_zfac_ph) / float(dk_zfac_ph) , 1. ) , 0.)
     ENDDO
     ENDDO
     ENDDO

   ENDIF


   IF( if_no_pbl_nudging_q == 1 ) THEN

     DO j=jts,jtf
     DO i=its,itf

       kpbl = 1
       zpbl = pblh(i,j)

       loop_kq: DO k=kts,ktf
         zagl_bot = z_at_w(i,k,  j)-ht(i,j)
         zagl_top = z_at_w(i,k+1,j)-ht(i,j)
         IF( zpbl >= zagl_bot .AND. zpbl < zagl_top ) THEN
           kpbl = k
           EXIT loop_kq
         ENDIF
       ENDDO loop_kq

       DO k=kts,ktf
          wpbl(i, k, j, 5) = max ( min ( float(k-kpbl) / float(dk_zfac_q) , 1. ) , 0.)
       ENDDO

     ENDDO
     ENDDO

   ELSEIF( if_zfac_q == 1 ) THEN

     DO j=jts,jtf
     DO k=kts,ktf
     DO i=its,itf
          wpbl(i, k, j, 5) = max ( min ( float(k-k_zfac_q) / float(dk_zfac_q) , 1. ) , 0.)
     ENDDO
     ENDDO
     ENDDO

   ENDIF

!~~~Restricting nudging of moisture above a level KTROP to consider
!~~~deficiencies in moisture above tropopause.
     IF ( ktrop > 0 ) THEN

       DO j=jts,jtf
       DO i=its,itf
           wpbl(i, ktrop, j, 5) = wpbl(i, ktrop, j, 5) * 0.5
       ENDDO
       ENDDO

       DO j=jts,jtf
       DO k=ktrop+1,ktf
       DO i=its,itf
            wpbl(i, k, j, 5) = 0.0
       ENDDO
       ENDDO
       ENDDO

     ENDIF
!~~~End KTROP mods for water vapor mixing ratio



! If if_ramping and dtramp_min are defined by user, comput a time weighting function, tfac, 
! for analysis nudging so that at the end of the nudging period (which has to be at a 
! analysis time) we ramp down the nudging coefficient, based on the use-defined sign of dtramp_min.
!
! When dtramp_min is negative, ramping ends at end_fdda_hour and starts at 
! end_fdda_hour-ABS(dtramp_min).  
!
! When dtramp_min is positive, ramping starts at end_fdda_hour and ends at 
! end_fdda_hour+ABS(dtramp_min). In this case, the obs values are extrapolated using 
! the obs tendency saved from the previous FDDA wondow.  More specifically for extrapolation, 
! coef (see codes below) is recalculated to reflect extrapolation during the ramping period.
!
   tfac = 1.0

   IF( if_ramping == 1 .AND. ABS(dtramp_min) > 0.0 ) THEN
 
     IF( dtramp_min <= 0.0 ) THEN
       actual_end_fdda_min = end_fdda_hour*60.0
     ELSE
       actual_end_fdda_min = end_fdda_hour*60.0 + dtramp_min
     ENDIF

     IF( xtime < actual_end_fdda_min-ABS(dtramp_min) )THEN 
       tfac = 1.0
     ELSEIF( xtime >= actual_end_fdda_min-ABS(dtramp_min) .AND. xtime <= actual_end_fdda_min )THEN
       tfac = ( actual_end_fdda_min - xtime ) / ABS(dtramp_min)
       IF( dtramp_min > 0.0 ) coef = (curr_mins2-xtime_old+analysis_interval)/analysis_interval
     ELSE                                                     
       tfac = 0.0
     ENDIF

   ENDIF                                                  

   ENDDO
   !$OMP END PARALLEL DO

!
! Compute 3-D nudging tendencies for u, v
!
!
!GMM Fist calculate differences between model variables and analysis values,
!then filter in the x and y direction all wave numbers higher than
! xwavenum and ywavenum, as specified in the namelist.
!If either xwavenum or ywavenum are not specified,
! default values are zero, and spectral nudging is turned off
!Then use the filtered differences to calculate the spectral nudging tendencies

IF(guv > 0. ) then

 !$OMP PARALLEL DO   &
 !$OMP PRIVATE ( ij, i,j,k )
 DO ij = 1 , num_tiles

   DO j=jts,jte
   DO k=kts,ktf
   DO i=its,ite
     val_analysis = u_ndg_old(i,k,j) *( 1.0 - coef ) + u_ndg_new(i,k,j) * coef
     
     grid%dif_analysis(i,k,j) = val_analysis - u3d(i,k,j)

   ENDDO
   ENDDO
   ENDDO
 
 ENDDO
 !$OMP END PARALLEL DO

!Filter

#if ( defined( DM_PARALLEL ) && ( ! defined( STUBMPI ) ) )
# include "XPOSE_SPECTRAL_NUDGING_z2x.inc"

     CALL spectral_nudging_filter_3dx( grid%dif_xxx, xwavenum,    &
                                ids, ide, jds, jde, kds, kde,         &
                                imsx, imex, jmsx, jmex, kmsx, kmex,     &
                                ipsx, ipex, jpsx, jpex, kpsx, MIN(kde-1,kpex) ) 

# include "XPOSE_SPECTRAL_NUDGING_x2y.inc"

     CALL spectral_nudging_filter_3dy( grid%dif_yyy, ywavenum,    &
                                ids, ide, jds, jde, kds, kde,         &
                                imsy, imey, jmsy, jmey, kmsy, kmey,     &
                                ipsy, ipey, jpsy, jpey, kpsy, MIN(kde-1,kpey) )

# include "XPOSE_SPECTRAL_NUDGING_y2z.inc"


#else
     CALL spectral_nudging_filter_3dx( grid%dif_analysis, xwavenum,     &
                                ids, ide, jds, jde, kds, kde,       &
                                ims, ime, jms, jme, kms, kme,       &
                                ips, ipe, jps, jpe, kps, MIN(kde-1,kpe) )

     CALL spectral_nudging_filter_3dy( grid%dif_analysis, ywavenum,      &
                                ids, ide, jds, jde, kds, kde,       &
                                ims, ime, jms, jme, kms, kme,       &
                                ips, ipe, jps, jpe, kps, MIN(kde-1,kpe) )
#endif

! Calculate tendency

 !$OMP PARALLEL DO   &
 !$OMP PRIVATE ( ij, i,j,k )
 DO ij = 1 , num_tiles

   DO j=jts,jte
   DO k=kts,ktf
   DO i=its,ite
     RUNDGDTEN(i,k,j) = guv * wpbl(i,k,j,1) * wzfac(k,1) * tfac * &
                        grid%dif_analysis(i,k,j)
   ENDDO
   ENDDO
   ENDDO


!
! Now V component
!

   DO j=jts,jte
   DO k=kts,ktf
   DO i=its,ite
     val_analysis = v_ndg_old(i,k,j) *( 1.0 - coef ) + v_ndg_new(i,k,j) * coef

     grid%dif_analysis(i,k,j) = val_analysis - v3d(i,k,j)

   ENDDO
   ENDDO
   ENDDO

 ENDDO
 !$OMP END PARALLEL DO

!
! Filter
!
#if ( defined( DM_PARALLEL ) && ( ! defined( STUBMPI ) ) )
# include "XPOSE_SPECTRAL_NUDGING_z2x.inc"
     CALL spectral_nudging_filter_3dx( grid%dif_xxx, xwavenum,     &
                                ids, ide, jds, jde, kds, kde,         &
                                imsx, imex, jmsx, jmex, kmsx, kmex,     &
                                ipsx, ipex, jpsx, jpex, kpsx, MIN(kde-1,kpex) )

# include "XPOSE_SPECTRAL_NUDGING_x2y.inc"
     CALL spectral_nudging_filter_3dy( grid%dif_yyy, ywavenum,   &
                                ids, ide, jds, jde, kds, kde-1,         &
                                imsy, imey, jmsy, jmey, kmsy, kmey,     &
                                ipsy, ipey, jpsy, jpey, kpsy, MIN(kde-1,kpey) )

# include "XPOSE_SPECTRAL_NUDGING_y2z.inc"


#else
     CALL spectral_nudging_filter_3dx( grid%dif_analysis, xwavenum,    &
                                ids, ide, jds, jde, kds, kde,       &
                                ims, ime, jms, jme, kms, kme,       &
                                ips, ipe, jps, jpe, kps, MIN(kde-1,kpe) )

     CALL spectral_nudging_filter_3dy( grid%dif_analysis, ywavenum,    &
                                ids, ide, jds, jde, kds, kde,       &
                                ims, ime, jms, jme, kms, kme,       &
                                ips, ipe, jps, jpe, kps, MIN(kde-1,kpe) )
#endif

! Calculate tendency

 !$OMP PARALLEL DO   &
 !$OMP PRIVATE ( ij, i,j,k )
 DO ij = 1 , num_tiles

   DO j=jts,jte
   DO k=kts,ktf
   DO i=its,ite
     RVNDGDTEN(i,k,j) = guv * wpbl(i,k,j,2) * wzfac(k,2) * tfac * &
                        grid%dif_analysis(i,k,j)
   ENDDO
   ENDDO
   ENDDO

 ENDDO
 !$OMP END PARALLEL DO

ENDIF

IF(gt > 0. ) then

 !$OMP PARALLEL DO   &
 !$OMP PRIVATE ( ij, i,j,k )
 DO ij = 1 , num_tiles

   DO j=jts,jte
   DO k=kts,ktf
   DO i=its,ite
     val_analysis = t_ndg_old(i,k,j) *( 1.0 - coef ) + t_ndg_new(i,k,j) * coef

     grid%dif_analysis(i,k,j) = val_analysis - th3d(i,k,j) + 300.

   ENDDO
   ENDDO
   ENDDO

 ENDDO
 !$OMP END PARALLEL DO

!Filter

#if ( defined( DM_PARALLEL ) && ( ! defined( STUBMPI ) ) )
# include "XPOSE_SPECTRAL_NUDGING_z2x.inc"

     CALL spectral_nudging_filter_3dx( grid%dif_xxx, xwavenum,    &
                                ids, ide, jds, jde, kds, kde,         &
                                imsx, imex, jmsx, jmex, kmsx, kmex,     &
                                ipsx, ipex, jpsx, jpex, kpsx, MIN(kde-1,kpex) )

# include "XPOSE_SPECTRAL_NUDGING_x2y.inc"

     CALL spectral_nudging_filter_3dy( grid%dif_yyy, ywavenum,    &
                                ids, ide, jds, jde, kds, kde,         &
                                imsy, imey, jmsy, jmey, kmsy, kmey,     &
                                ipsy, ipey, jpsy, jpey, kpsy, MIN(kde-1,kpey) )

# include "XPOSE_SPECTRAL_NUDGING_y2z.inc"


#else
     CALL spectral_nudging_filter_3dx( grid%dif_analysis, xwavenum,     &
                                ids, ide, jds, jde, kds, kde,       &
                                ims, ime, jms, jme, kms, kme,       &
                                ips, ipe, jps, jpe, kps, MIN(kde-1,kpe) )

     CALL spectral_nudging_filter_3dy( grid%dif_analysis, ywavenum,      &
                                ids, ide, jds, jde, kds, kde,       &
                                ims, ime, jms, jme, kms, kme,       &
                                ips, ipe, jps, jpe, kps, MIN(kde-1,kpe) )
#endif

! Calculate tendency

 !$OMP PARALLEL DO   &
 !$OMP PRIVATE ( ij, i,j,k )
 DO ij = 1 , num_tiles

   DO j=jts,jte
   DO k=kts,ktf
   DO i=its,ite
     RTHNDGDTEN(i,k,j) = gt * wpbl(i,k,j,3) * wzfac(k,3) * tfac * &
                        grid%dif_analysis(i,k,j)
   ENDDO
   ENDDO
   ENDDO

 ENDDO
 !$OMP END PARALLEL DO

ENDIF

IF(gph > 0. ) then

 !$OMP PARALLEL DO   &
 !$OMP PRIVATE ( ij, i,j,k )
 DO ij = 1 , num_tiles

   DO j=jts,jte
   DO k=kts,kte
   DO i=its,ite
     val_analysis = ph_ndg_old(i,k,j) *( 1.0 - coef ) + ph_ndg_new(i,k,j) * coef

     grid%dif_analysis(i,k,j) = val_analysis - ph3d(i,k,j)

   ENDDO
   ENDDO
   ENDDO

 ENDDO
 !$OMP END PARALLEL DO

!Filter

#if ( defined( DM_PARALLEL ) && ( ! defined( STUBMPI ) ) )
# include "XPOSE_SPECTRAL_NUDGING_z2x.inc"

     CALL spectral_nudging_filter_3dx( grid%dif_xxx, xwavenum,    &
                                ids, ide, jds, jde, kds, kde,         &
                                imsx, imex, jmsx, jmex, kmsx, kmex,     &
                                ipsx, ipex, jpsx, jpex, kpsx, kpex  )

# include "XPOSE_SPECTRAL_NUDGING_x2y.inc"

     CALL spectral_nudging_filter_3dy( grid%dif_yyy, ywavenum,    &
                                ids, ide, jds, jde, kds, kde,         &
                                imsy, imey, jmsy, jmey, kmsy, kmey,     &
                                ipsy, ipey, jpsy, jpey, kpsy, kpey  )

# include "XPOSE_SPECTRAL_NUDGING_y2z.inc"


#else
     CALL spectral_nudging_filter_3dx( grid%dif_analysis, xwavenum,     &
                                ids, ide, jds, jde, kds, kde,       &
                                ims, ime, jms, jme, kms, kme,       &
                                ips, ipe, jps, jpe, kps, kpe )

     CALL spectral_nudging_filter_3dy( grid%dif_analysis, ywavenum,      &
                                ids, ide, jds, jde, kds, kde,       &
                                ims, ime, jms, jme, kms, kme,       &
                                ips, ipe, jps, jpe, kps, kpe  )
#endif

! Calculate tendency

 !$OMP PARALLEL DO   &
 !$OMP PRIVATE ( ij, i,j,k )
 DO ij = 1 , num_tiles

   DO j=jts,jte
   DO k=kts,kte
   DO i=its,ite
     RPHNDGDTEN(i,k,j) = gph * wpbl(i,k,j,4) * wzfac(k,4) * tfac * &
                        grid%dif_analysis(i,k,j)
   ENDDO
   ENDDO
   ENDDO

 ENDDO
 !$OMP END PARALLEL DO

ENDIF


IF(gq > 0. ) then

 !$OMP PARALLEL DO   &
 !$OMP PRIVATE ( ij, i,j,k )
 DO ij = 1 , num_tiles

   DO j=jts,jte
   DO k=kts,kte
   DO i=its,ite
     val_analysis = q_ndg_old(i,k,j) *( 1.0 - coef ) + q_ndg_new(i,k,j) * coef

     grid%dif_analysis(i,k,j) = val_analysis - qv3d(i,k,j)

   ENDDO
   ENDDO
   ENDDO

 ENDDO
 !$OMP END PARALLEL DO

!Filter

#ifdef DM_PARALLEL
# include "XPOSE_SPECTRAL_NUDGING_z2x.inc"

     CALL spectral_nudging_filter_3dx( grid%dif_xxx, xwavenum,    &
                                ids, ide, jds, jde, kds, kde,         &
                                imsx, imex, jmsx, jmex, kmsx, kmex,     &
                                ipsx, ipex, jpsx, jpex, kpsx, kpex  )

# include "XPOSE_SPECTRAL_NUDGING_x2y.inc"

     CALL spectral_nudging_filter_3dy( grid%dif_yyy, ywavenum,    &
                                ids, ide, jds, jde, kds, kde,         &
                                imsy, imey, jmsy, jmey, kmsy, kmey,     &
                                ipsy, ipey, jpsy, jpey, kpsy, kpey  )

# include "XPOSE_SPECTRAL_NUDGING_y2z.inc"


#else
     CALL spectral_nudging_filter_3dx( grid%dif_analysis, xwavenum,     &
                                ids, ide, jds, jde, kds, kde,       &
                                ims, ime, jms, jme, kms, kme,       &
                                ips, ipe, jps, jpe, kps, kpe )

     CALL spectral_nudging_filter_3dy( grid%dif_analysis, ywavenum,      &
                                ids, ide, jds, jde, kds, kde,       &
                                ims, ime, jms, jme, kms, kme,       &
                                ips, ipe, jps, jpe, kps, kpe  )
#endif

! Calculate tendency

 !$OMP PARALLEL DO   &
 !$OMP PRIVATE ( ij, i,j,k )
 DO ij = 1 , num_tiles

   DO j=jts,jte
   DO k=kts,kte
   DO i=its,ite
     RQVNDGDTEN(i,k,j) = gq * wpbl(i,k,j,5) * wzfac(k,5) * tfac * &
                        grid%dif_analysis(i,k,j)
   ENDDO
   ENDDO
   ENDDO

 ENDDO
 !$OMP END PARALLEL DO

ENDIF


#endif

   END SUBROUTINE spectral_nudging

!------------------------------------------------------------------------------

SUBROUTINE spectral_nudging_filter_3dx( f, nwave,            &
                            ids, ide, jds, jde, kds, kde,    &
                            ims, ime, jms, jme, kms, kme,    &
                            its, ite, jts, jte, kts, kte )

  IMPLICIT NONE

  INTEGER ,       INTENT(IN   ) :: nwave
  INTEGER ,       INTENT(IN   ) :: ids, ide, jds, jde, kds, kde, &
                                   ims, ime, jms, jme, kms, kme, &
                                   its, ite, jts, jte, kts, kte

  REAL , DIMENSION( ims:ime , kms:kme, jms:jme ) , INTENT(INOUT) ::  f

  REAL , DIMENSION(1:ide-ids+1,1:kte-kts+1) :: sheet
  INTEGER ::  i, j, j_end, k, nx, ny

  ! Variables will stay in domain form since this routine is meaningless
  ! unless tile extent is the same as domain extent in E/W direction, i.e.,
  ! the processor has access to all grid points in E/W direction.
  ! There may be other ways of doing FFTs, but we haven't learned them yet...

  ! Check to make sure we have full access to all E/W points
  IF ((its /= ids) .OR. (ite /= ide)) THEN
     WRITE ( wrf_err_message , * ) 'module_spectral_nudging: 3d: (its /= ids) or (ite /= ide)',its,ids,ite,ide
     CALL wrf_error_fatal ( TRIM( wrf_err_message ) )
  END IF


  nx = ide-ids+1 
  ny = kte-kts+1 ! we can filter extra level for variables that are non-Z-staggered
  j_end = MIN(jte, jde-1)
  IF (j_end == jde-1) j_end = jde
  DO j = jts, j_end

        DO k=kts,kte
        DO i=ids,ide-1
           sheet(i-ids+1,k-kts+1) = f(i,k,j)
        END DO
           sheet(ide,k-kts+1) = 0.
        END DO

        CALL spectralnudgingfilterfft2dncar(nx,ny,nwave,sheet)

        DO k=kts,kte
           DO i=ids,ide
              f(i,k,j) = sheet(i-ids+1,k-kts+1)
           END DO
        END DO
  END DO ! outer j (latitude) loop

END SUBROUTINE spectral_nudging_filter_3dx
!------------------------------------------------------------------------------

SUBROUTINE spectral_nudging_filter_3dy( f, nwave,   &
                            ids, ide, jds, jde, kds, kde,    &
                            ims, ime, jms, jme, kms, kme,    &
                            its, ite, jts, jte, kts, kte )

  IMPLICIT NONE

  INTEGER ,       INTENT(IN   ) :: nwave
  INTEGER ,       INTENT(IN   ) :: ids, ide, jds, jde, kds, kde, &
                                   ims, ime, jms, jme, kms, kme, &
                                   its, ite, jts, jte, kts, kte

  REAL , DIMENSION( ims:ime , kms:kme, jms:jme ) , INTENT(INOUT) ::  f

  REAL , DIMENSION(1:jde-jds+1,1:kte-kts+1) :: sheet
  INTEGER ::  i, j, i_end, k, nx, ny

  ! Variables will stay in domain form since this routine is meaningless
  ! unless tile extent is the same as domain extent in S/N direction, i.e.,
  ! the processor has access to all grid points in S/N direction.
  ! There may be other ways of doing FFTs, but we haven't learned them yet...

  ! Check to make sure we have full access to all S/N points
  IF ((jts /= jds) .OR. (jte /= jde)) THEN
     WRITE ( wrf_err_message , * ) 'module_spectral_nudging: 3d: (jts /= jds) or (jte /= jde)',jts,jds,jte,jde
     CALL wrf_error_fatal ( TRIM( wrf_err_message ) )
  END IF


  nx = jde-jds+1
  ny = kte-kts+1 ! we can filter extra level for variables that are non-Z-staggered
  i_end = MIN(ite, ide-1)
  IF (i_end == ide-1) i_end = ide
  DO i = its, i_end

        DO k=kts,kte
        DO j=jds,jde
           sheet(j-jds+1,k-kts+1) = f(i,k,j)
        END DO
           sheet(jde,k-kts+1) = 0.
        END DO

        CALL spectralnudgingfilterfft2dncar(nx,ny,nwave,sheet)

        DO k=kts,kte
           DO j=jds,jde
              f(i,k,j) = sheet(j-jds+1,k-kts+1)
           END DO
        END DO
  END DO ! outer i (longitude) loop

END SUBROUTINE spectral_nudging_filter_3dy

!------------------------------------------------------------------------------

SUBROUTINE spectralnudgingfilterfft2dncar(nx,ny,nwave,fin)
  IMPLICIT NONE
  INTEGER , INTENT(IN) :: nx, ny, nwave
  REAL , DIMENSION(nx,ny), INTENT(INOUT) :: fin

  INTEGER :: i, j
  REAL, dimension(nx,ny) :: fp

  INTEGER :: lensave, ier, nh, n1
  INTEGER :: lot, jump, n, inc, lenr, lensav, lenwrk
  REAL, DIMENSION(nx+15) :: wsave
  REAL, DIMENSION(nx,ny) :: work
  



!  we are following the naming convention of the fftpack5 routines

  n = nx
  lot = ny
  lensav = n+15
  inc = 1
  lenr = nx*ny
  jump = nx
  lenwrk = lenr

!  forward transform
!  initialize coefficients, place in wsave
!   (should place this in init and save wsave at program start)

  call rfftmi(n,wsave,lensav,ier)
  IF(ier /= 0) THEN
    write(wrf_err_message,*) ' error in rfftmi ',ier
    CALL wrf_message(TRIM(wrf_err_message))
  END IF

!  do the forward transform

  call rfftmf( lot, jump, n, inc, fin, lenr, wsave, lensav, work, lenwrk, ier )
  IF(ier /= 0) THEN
    write(wrf_err_message,*) ' error in rfftmf ',ier
    CALL wrf_message(TRIM(wrf_err_message))
  END IF

      nh = min(max(1 + 2*nwave,0),n)


! filter all waves with wavenumber larger than nwave

  fp = 1.

  DO j=1,ny
     DO i=nh+1,n
         fp(i,j) = 0.
     ENDDO
  ENDDO

  DO j=1,ny
    DO i=1,nx
      fin(i,j) = fp(i,j)*fin(i,j)
    ENDDO
  ENDDO

!  do the backward transform

  call rfftmb( lot, jump, n, inc, fin, lenr, wsave, lensav, work, lenwrk, ier )
  IF(ier /= 0) THEN
    write(wrf_err_message,*) ' error in rfftmb ',ier
    CALL wrf_message(TRIM(wrf_err_message))
  END IF

END SUBROUTINE spectralnudgingfilterfft2dncar

!-------------------------------------------------------------------

   SUBROUTINE fddaspnudginginit(id,rundgdten,rvndgdten,rthndgdten,rphndgdten,rqvndgdten, &
               run_hours,  &
               if_no_pbl_nudging_uv, if_no_pbl_nudging_t, if_no_pbl_nudging_ph, &
               if_no_pbl_nudging_q, &
               if_zfac_uv, k_zfac_uv, dk_zfac_uv, &
               if_zfac_t, k_zfac_t, dk_zfac_t, &
               if_zfac_ph, k_zfac_ph, dk_zfac_ph, &               
               if_zfac_q, k_zfac_q, dk_zfac_q, ktrop, &
               guv, gt, gph, gq, if_ramping, dtramp_min, end_fdda_hour, &
               xwavenum,ywavenum,                          &
                      restart, allowed_to_read,                    &
                      ids, ide, jds, jde, kds, kde,                &
                      ims, ime, jms, jme, kms, kme,                &
                      its, ite, jts, jte, kts, kte                 )
!-------------------------------------------------------------------
   IMPLICIT NONE
!-------------------------------------------------------------------
!
   INTEGER , INTENT(IN)         ::  id
   LOGICAL, INTENT(IN)          ::  restart, allowed_to_read
   INTEGER, INTENT(IN)          ::  ids, ide, jds, jde, kds, kde, &
                                    ims, ime, jms, jme, kms, kme, &
                                    its, ite, jts, jte, kts, kte
   REAL, DIMENSION( ims:ime , kms:kme , jms:jme ), INTENT(OUT) :: &
                                                       rundgdten, &
                                                       rvndgdten, &
                                                      rthndgdten, &
                                                      rphndgdten, &
                                                      rqvndgdten
   INTEGER,  INTENT(IN)   ::      run_hours
   INTEGER,  INTENT(IN)   ::      if_no_pbl_nudging_uv, if_no_pbl_nudging_t, &
                                  if_no_pbl_nudging_ph, if_no_pbl_nudging_q,  end_fdda_hour
   INTEGER,  INTENT(IN)   ::      if_zfac_uv, if_zfac_t, if_zfac_ph, if_zfac_q
   INTEGER,  INTENT(IN)   ::      k_zfac_uv,  k_zfac_t,  k_zfac_ph, k_zfac_q
   INTEGER,  INTENT(IN)   ::      dk_zfac_uv,  dk_zfac_t,  dk_zfac_ph, dk_zfac_q
   INTEGER,  INTENT(IN)   ::      ktrop
   INTEGER,  INTENT(IN)   ::      if_ramping
   INTEGER,  INTENT(IN)   ::      xwavenum,ywavenum
   REAL,     INTENT(IN)   ::      dtramp_min
   REAL, INTENT(IN)       ::      guv, gt, gph, gq
   REAL                   ::      actual_end_fdda_min

   INTEGER :: i, j, k

   LOGICAL , EXTERNAL     ::      wrf_dm_on_monitor

   CHARACTER (LEN=256) :: wrf_err_message

   IF ( wrf_dm_on_monitor() ) THEN

     IF( guv > 0.0) THEN
       WRITE(wrf_err_message,'(a,i1,a,e12.4,a,i4,a,i4)') &
           'D0',id,' Spectral nudging for wind is turned on and Guv= ', guv,' xwave= ',xwavenum,' ywavenum= ',ywavenum
       CALL wrf_message(TRIM(wrf_err_message))
     ELSE IF( guv < 0.0 ) THEN
       CALL wrf_error_fatal('In grid FDDA, Guv must be positive.')
     ELSE
       WRITE(wrf_err_message,'(a,i1,a,e12.4)') &
           'D0',id,' Spectral nudging for wind is turned off and Guv= ', guv
       CALL wrf_message(TRIM(wrf_err_message))
     ENDIF

     IF( gt > 0.0) THEN
       WRITE(wrf_err_message,'(a,i1,a,e12.4,a,i4,a,i4)') &
           'D0',id,' Spectral nudging for temperature is turned on and Gt= ', gt,' xwave= ',xwavenum,' ywavenum= ',ywavenum
       CALL wrf_message(TRIM(wrf_err_message))
     ELSE IF( gt < 0.0 ) THEN
       CALL wrf_error_fatal('In grid FDDA, Gt must be positive.')
     ELSE
       WRITE(wrf_err_message,'(a,i1,a,e12.4)') &
           'D0',id,' Spectral nudging for temperature is turned off and Gt= ', gt
       CALL wrf_message(TRIM(wrf_err_message))
     ENDIF

     IF( gph > 0.0) THEN
       WRITE(wrf_err_message,'(a,i1,a,e12.4,a,i4,a,i4)') &
         'D0',id,' Spectral nudging for geopotential is turned on and Gph= ', gph,' xwave= ',xwavenum,' ywavenum= ',ywavenum
       CALL wrf_message(TRIM(wrf_err_message))
     ELSE IF( gph < 0.0 ) THEN
       CALL wrf_error_fatal('In grid FDDA, Gph must be positive.')
     ELSE
       WRITE(wrf_err_message,'(a,i1,a,e12.4)') &
         'D0',id,' Spectral nudging for geopotential is turned off and Gph= ', gph
       CALL wrf_message(TRIM(wrf_err_message))
     ENDIF

     IF( gq > 0.0) THEN
       WRITE(wrf_err_message,'(a,i1,a,e12.4,a,i4,a,i4)') &
         'D0',id,' Spectral nudging for water vapor mixing ratio is turned on and Gq= ', gq,' xwave= ',xwavenum,' ywavenum= ',ywavenum
       CALL wrf_message(TRIM(wrf_err_message))
     ELSE IF( gq < 0.0 ) THEN
       CALL wrf_error_fatal('In grid FDDA, Gq must be positive.')
     ELSE
       WRITE(wrf_err_message,'(a,i1,a,e12.4)') &
         'D0',id,' Spectral nudging for water vapor mixing ratio is turned off and Gq= ', gq
       CALL wrf_message(TRIM(wrf_err_message))
     ENDIF

     IF( guv > 0.0 .AND. if_no_pbl_nudging_uv == 1 ) THEN
        WRITE(wrf_err_message,'(a,i1,a)') &
           'D0',id,' Spectral nudging for wind is turned off within the PBL.'
        CALL wrf_message(TRIM(wrf_err_message))
             IF( dk_zfac_uv < 1 ) CALL wrf_error_fatal('In spectral nudging, dk_zfac_uv must be greater or equal than 1.')
     ELSEIF( guv > 0.0 .AND. if_zfac_uv == 1 ) THEN
        WRITE(wrf_err_message,'(a,i1,a,i3)') &
           'D0',id,' Spectral nudging for wind is turned off below layer', k_zfac_uv
        CALL wrf_message(TRIM(wrf_err_message))
             IF( dk_zfac_uv < 1 ) CALL wrf_error_fatal('In spectral nudging, dk_zfac_uv must  be greater or equal than 1.')       
     ENDIF


     IF( gt > 0.0 .AND. if_no_pbl_nudging_t == 1 ) THEN
        WRITE(wrf_err_message,'(a,i1,a)') &
           'D0',id,' Spectral nudging for temperature is turned off within the PBL.'
        CALL wrf_message(TRIM(wrf_err_message))
             IF( dk_zfac_t < 1 ) CALL wrf_error_fatal('In spectral nudging, dk_zfac_t must be greater or equal than 1.')
     ELSEIF( gt > 0.0 .AND. if_zfac_t == 1 ) THEN
        WRITE(wrf_err_message,'(a,i1,a,i3)') &
           'D0',id,' Spectral nudging for temperature is turned off below layer', k_zfac_t
        CALL wrf_message(TRIM(wrf_err_message))
            IF( dk_zfac_t < 1 ) CALL wrf_error_fatal('In spectral nudging, dk_zfac_t must be greater or equal than 1.')
     ENDIF


     IF( gph > 0.0 .AND. if_no_pbl_nudging_ph == 1 ) THEN
        WRITE(wrf_err_message,'(a,i1,a)') &
         'D0',id,' Spectral nudging for geopotential is turned off within the PBL.'
        CALL wrf_message(TRIM(wrf_err_message))
            IF( dk_zfac_ph < 1 ) CALL wrf_error_fatal('In spectral nudging, dk_zfac_ph must be greater or equal than 1.')
     ELSEIF( gph > 0.0 .AND. if_zfac_ph == 1 ) THEN
        WRITE(wrf_err_message,'(a,i1,a,i3)') &
          'D0',id,' Spectral nudging for geopotential is turned off below layer', &
           k_zfac_ph
        CALL wrf_message(TRIM(wrf_err_message))
            IF( dk_zfac_ph < 1 ) CALL wrf_error_fatal('In spectral nudging, dk_zfac_ph must be greater or equal than 1.')
     ENDIF

     IF( gq > 0.0 .AND. if_no_pbl_nudging_q == 1 ) THEN
        WRITE(wrf_err_message,'(a,i1,a)') &
           'D0',id,' Spectral nudging for water vapor mixing ratio is turned off within the PBL.'
        CALL wrf_message(TRIM(wrf_err_message))
             IF( dk_zfac_t < 1 ) CALL wrf_error_fatal('In spectral nudging, dk_zfac_t must be greater or equal than 1.')
     ELSEIF( gq > 0.0 .AND. if_zfac_q == 1 ) THEN
        WRITE(wrf_err_message,'(a,i1,a,i3)') &
           'D0',id,' Spectral nudging for water vapor mixing ratio is turned off below layer', k_zfac_q
        CALL wrf_message(TRIM(wrf_err_message))
            IF( dk_zfac_q < 1 ) CALL wrf_error_fatal('In spectral nudging, dk_zfac_q must be greater or equal than 1.')
     ENDIF


     IF( ktrop > 0 .AND. ktrop < NINT(FLOAT(kde) * 0.5) ) THEN
        WRITE(wrf_err_message,'(a,i3)') &
          'Tropopause layer for nudging restriction seems too low. KTROP set to:', ktrop
        CALL wrf_message(TRIM(wrf_err_message))
     ENDIF


     IF ( ktrop > FLOAT(kde) ) THEN
       CALL wrf_error_fatal('KTROP is set above the model top.')
     ENDIF


     IF( if_ramping == 1 .AND. ABS(dtramp_min) > 0.0 ) THEN
       IF( dtramp_min <= 0.0 ) THEN
         actual_end_fdda_min = end_fdda_hour*60.0
       ELSE
         actual_end_fdda_min = end_fdda_hour*60.0 + ABS(dtramp_min)
       ENDIF

       IF( actual_end_fdda_min <= run_hours*60. ) THEN
          WRITE(wrf_err_message,'(a,i1,a)') &
            'D0',id,' Spectral nudging is ramped down near the end of the nudging period,'
          CALL wrf_message(TRIM(wrf_err_message))

          WRITE(wrf_err_message,'(a,f6.2,a,f6.2,a)') &
             '      starting at ', (actual_end_fdda_min - ABS(dtramp_min))/60.0,&
             'h, ending at ', actual_end_fdda_min/60.0,'h.'
          CALL wrf_message(TRIM(wrf_err_message))
       ENDIF
     ENDIF

   ENDIF

   IF(.not.restart) THEN
     DO j = jts,jte
     DO k = kts,kte
     DO i = its,ite
        rundgdten(i,k,j) = 0.
        rvndgdten(i,k,j) = 0.
        rthndgdten(i,k,j) = 0.
        rphndgdten(i,k,j) = 0.
        rqvndgdten(i,k,j) = 0.
     ENDDO
     ENDDO
     ENDDO
   ENDIF

   END SUBROUTINE fddaspnudginginit
!-------------------------------------------------------------------


#if defined( WRF_OPENACC ) && defined( DM_PARALLEL ) && ! defined( STUBMPI )
   SUBROUTINE spectral_nudging_acc(grid,itimestep,dt,xtime,curr_mins2, &
               id,analysis_interval, end_fdda_hour, &
               if_no_pbl_nudging_uv, if_no_pbl_nudging_t, if_no_pbl_nudging_ph,if_no_pbl_nudging_q,&
               if_zfac_uv, k_zfac_uv, dk_zfac_uv, & 
               if_zfac_t, k_zfac_t, dk_zfac_t, &
               if_zfac_ph, k_zfac_ph, dk_zfac_ph, &
               if_zfac_q, k_zfac_q, dk_zfac_q, ktrop, &
               guv, gt, gph, gq, if_ramping, dtramp_min, xwavenum, ywavenum, &
               u3d,v3d,th3d,ph3d,qv3d,                 &
               u_ndg_old,v_ndg_old,t_ndg_old,ph_ndg_old,q_ndg_old,       &
               u_ndg_new,v_ndg_new,t_ndg_new,ph_ndg_new,q_ndg_new,       &
               RUNDGDTEN,RVNDGDTEN,RTHNDGDTEN,RPHNDGDTEN,RQVNDGDTEN,&
               pblh, ht, z, z_at_w,                             &
               ids,ide, jds,jde, kds,kde,                           &
               ims,ime, jms,jme, kms,kme,                           &
               i_start,i_end, j_start,j_end, kts,kte, num_tiles, &
               ips,ipe,jps,jpe,kps,kpe,                   &
               imsx,imex,jmsx,jmex,kmsx,kmex,                    &
               ipsx,ipex,jpsx,jpex,kpsx,kpex,                   &
               imsy,imey,jmsy,jmey,kmsy,kmey,                    &
               ipsy,ipey,jpsy,jpey,kpsy,kpey                   )



   USE module_state_description
   USE module_domain, ONLY : domain

!-------------------------------------------------------------------
   implicit none
!-------------------------------------------------------------------
!-- u3d         3d u-velocity staggered on u points
!-- v3d         3d v-velocity staggered on v points
!-- th3d        3d potential temperature (k)
!-- ph3d        3d perturbation geopotential
!-- qv3d        3d water vapor mixing ratio
!-- rundgdten   staggered u tendency due to
!               spectral nudging (m/s/s)
!-- rvndgdten   staggered v tendency due to
!               spectral nudging (m/s/s)
!-- rthndgdten  theta tendency due to
!               spectral nudging (K/s)
!-- phndgdten  ph tendency due to
!               spectral nudging (m2/s2/s)
!-- qvndgdten   qv tendency due to
!               spectral nudging (kg/kg/s)
!-- ids         start index for i in domain
!-- ide         end index for i in domain
!-- jds         start index for j in domain
!-- jde         end index for j in domain
!-- kds         start index for k in domain
!-- kde         end index for k in domain
!-- ims         start index for i in memory
!-- ime         end index for i in memory
!-- jms         start index for j in memory
!-- jme         end index for j in memory
!-- kms         start index for k in memory
!-- kme         end index for k in memory
!-- its         start index for i in tile
!-- ite         end index for i in tile
!-- jts         start index for j in tile
!-- jte         end index for j in tile
!-- kts         start index for k in tile
!-- kte         end index for k in tile
!-------------------------------------------------------------------
!
   TYPE(domain) , TARGET          :: grid

   INTEGER,  INTENT(IN)   ::      itimestep, analysis_interval, end_fdda_hour

   INTEGER,  INTENT(IN)   ::      if_no_pbl_nudging_uv, if_no_pbl_nudging_t, &
                                  if_no_pbl_nudging_ph, if_no_pbl_nudging_q
   INTEGER,  INTENT(IN)   ::      if_zfac_uv, if_zfac_t, if_zfac_ph, if_zfac_q
   INTEGER,  INTENT(IN)   ::      k_zfac_uv,  k_zfac_t, k_zfac_ph, k_zfac_q
   INTEGER,  INTENT(IN)   ::      dk_zfac_uv,  dk_zfac_t, dk_zfac_ph, dk_zfac_q
   INTEGER,  INTENT(IN)   ::      ktrop
   INTEGER,  INTENT(IN)   ::      if_ramping
   INTEGER,  INTENT(IN)   ::      xwavenum,ywavenum

   INTEGER , INTENT(IN)   ::      id
   REAL,     INTENT(IN)   ::      DT, xtime, dtramp_min, curr_mins2

   INTEGER,  INTENT(IN)   ::      ids,ide, jds,jde, kds,kde, &
                                  ims,ime, jms,jme, kms,kme, &
                                  kts,kte, num_tiles,        &
                                  ips,ipe,jps,jpe,kps,kpe,   &
                                  imsx,imex,jmsx,jmex,kmsx,kmex,   &
                                  ipsx,ipex,jpsx,jpex,kpsx,kpex,   &
                                  imsy,imey,jmsy,jmey,kmsy,kmey,   &
                                  ipsy,ipey,jpsy,jpey,kpsy,kpey 

   INTEGER, DIMENSION(num_tiles), INTENT(IN) ::                   &
  &                                    i_start,i_end,j_start,j_end
 
   REAL,     DIMENSION( ims:ime, kms:kme, jms:jme ), &
             INTENT(IN)   ::                  ph3d, &
                                              qv3d, &
                                              th3d, &
                                                 z, &
                                            z_at_w

   REAL,     DIMENSION( ims:ime, kms:kme, jms:jme ), &
             INTENT(INOUT)   ::           rundgdten, &
                                          rvndgdten, &
                                         rthndgdten, &
                                         rphndgdten, &
                                         rqvndgdten


   REAL,     DIMENSION( ims:ime, kms:kme, jms:jme ), &
             INTENT(INOUT)   ::           u_ndg_old, &
                                          v_ndg_old, &
                                          t_ndg_old, &
                                          ph_ndg_old, &
                                          q_ndg_old, &
                                          u_ndg_new, &
                                          v_ndg_new, &
                                          t_ndg_new, &
                                          ph_ndg_new, &
                                          q_ndg_new

   REAL,     DIMENSION( ims:ime, kms:kme, jms:jme ), &
             INTENT(IN)   ::                    u3d, &
                                                v3d

   REAL,  DIMENSION( ims:ime, jms:jme ), INTENT(IN) :: pblh, &
                                                         ht

   REAL, INTENT(IN)    :: guv, gt ,gph, gq

   INTEGER             :: its,ite, jts,jte,ij
   INTEGER             :: i, j, k, itsu, jtsv, itf, jtf, ktf, i0, k0, j0
   REAL                :: xtime_old, xtime_new, coef, val_analysis
   INTEGER             :: kpbl, dbg_level

   REAL                :: zpbl, zagl, zagl_bot, zagl_top, tfac, actual_end_fdda_min

   LOGICAL , EXTERNAL  :: wrf_dm_on_monitor

   CHARACTER (LEN=256) :: wrf_err_message
!--------------------------------------------------------------------------------------------------------------
! Phase 33: GPU spectral nudging body (follows the declarations copied from spectral_nudging).
! Same algorithm as spectral_nudging except the filter: the FFT along x and y (fftpack5, with the
! z2x/x2y/y2z transposes) is replaced by the exact projection onto the kept wavenumbers
! (DC + cos/sin m = 1..xwavenum along x, then the same with ywavenum along y), computed in double
! precision on the device with partial sums per rank and MPI_Allgather across the row/column
! (sums in fixed rank order: reproducible).  The padded zero at i = ide (j = jde) of the fftpack sheet
! is kept: n = ide-ids+1 (jde-jds+1) and only i <= ide-1 (j <= jde-1) contribute.  Equal to the FFT
! filter in exact arithmetic; differs at round-off.
!--------------------------------------------------------------------------------------------------------------
#if  ! ( NMM_CORE == 1 )
      DO ij = 1 , num_tiles
          its=i_start(ij)
          ite=i_end(ij)
          jts=j_start(ij)
          jte=j_end(ij)
      ENDDO

   IF ( ALLOCATED(spn_wzfac) ) THEN
     IF ( LBOUND(spn_wzfac,1) /= kps .OR. UBOUND(spn_wzfac,1) /= kpe ) DEALLOCATE(spn_wzfac)
   ENDIF
   IF ( .NOT. ALLOCATED(spn_wzfac) ) THEN
     ALLOCATE( spn_wzfac(kps:kpe,5) )
     spn_wzfac(:,:) = 1.0
   ENDIF
   IF ( ALLOCATED(spn_wpbl) ) THEN
     IF ( LBOUND(spn_wpbl,1) /= ips .OR. UBOUND(spn_wpbl,1) /= ipe .OR. LBOUND(spn_wpbl,2) /= kps .OR. &
          UBOUND(spn_wpbl,2) /= kpe .OR. LBOUND(spn_wpbl,3) /= jps .OR. UBOUND(spn_wpbl,3) /= jpe ) DEALLOCATE(spn_wpbl)
   ENDIF
   IF ( .NOT. ALLOCATED(spn_wpbl) ) ALLOCATE( spn_wpbl(ips:ipe,kps:kpe,jps:jpe,5) )

   CALL spn_zero( RUNDGDTEN,  its,ite,jts,jte,kts,kte, ims,ime,jms,jme,kms,kme )
   CALL spn_zero( RVNDGDTEN,  its,ite,jts,jte,kts,kte, ims,ime,jms,jme,kms,kme )
   CALL spn_zero( RTHNDGDTEN, its,ite,jts,jte,kts,kte, ims,ime,jms,jme,kms,kme )
   CALL spn_zero( RPHNDGDTEN, its,ite,jts,jte,kts,kte, ims,ime,jms,jme,kms,kme )
   CALL spn_zero( RQVNDGDTEN, its,ite,jts,jte,kts,kte, ims,ime,jms,jme,kms,kme )

   actual_end_fdda_min = end_fdda_hour*60.0
   IF( if_ramping == 1 .AND. dtramp_min > 0.0 ) &
       actual_end_fdda_min = end_fdda_hour*60.0 + ABS(dtramp_min)
   IF( xtime > actual_end_fdda_min ) RETURN

   xtime_old = FLOOR(curr_mins2/analysis_interval) * analysis_interval * 1.0
   xtime_new = xtime_old + analysis_interval
   coef = (curr_mins2-xtime_old)/(xtime_new-xtime_old)

   IF ( wrf_dm_on_monitor()) THEN
     CALL get_wrf_debug_level( dbg_level )
     IF( curr_mins2-xtime_old < 0.5*dt/60.0 ) THEN
       IF( xtime < end_fdda_hour*60.0 ) THEN
         WRITE(wrf_err_message,FMT='(a,i2.2,a,f15.3,a)') &
          'D',id,' Spectral nudging read in new data at time = ', xtime, ' min.'
         CALL wrf_message( TRIM(wrf_err_message) )
         WRITE(wrf_err_message,FMT='(a,i2.2,a,2f15.3,a)') &
          'D',id,' Spectral nudging bracketing times = ', xtime_old, xtime_new, ' min.'
         CALL wrf_message( TRIM(wrf_err_message) )
       ENDIF
     ENDIF
   ENDIF

   jtsv=MAX0(jts,jds+1)
   itsu=MAX0(its,ids+1)
   jtf=MIN0(jte,jde-1)
   ktf=MIN0(kte,kde-1)
   itf=MIN0(ite,ide-1)

   CALL spn_fill( spn_wpbl, 1.0, ips,ipe,kps,kpe,jps,jpe )
   IF( if_no_pbl_nudging_uv == 1 ) THEN
     CALL spn_w_uv_pbl( spn_wpbl(ips,kps,jps,1), spn_wpbl(ips,kps,jps,2), pblh, ht, z_at_w, dk_zfac_uv, &
                        its,itf,itsu,jts,jtf,jtsv,kts,ktf, ims,ime,jms,jme,kms,kme, ips,ipe,jps,jpe,kps,kpe )
   ELSEIF( if_zfac_uv == 1 ) THEN
     CALL spn_w_zfac( spn_wpbl(ips,kps,jps,1), k_zfac_uv, dk_zfac_uv, its,ite,jts,jte,kts,ktf, ips,ipe,jps,jpe,kps,kpe )
     CALL spn_w_zfac( spn_wpbl(ips,kps,jps,2), k_zfac_uv, dk_zfac_uv, its,ite,jts,jte,kts,ktf, ips,ipe,jps,jpe,kps,kpe )
   ENDIF
   IF( if_no_pbl_nudging_t == 1 ) THEN
     CALL spn_w_mass_pbl( spn_wpbl(ips,kps,jps,3), pblh, ht, z_at_w, dk_zfac_t, &
                          its,itf,jts,jtf,kts,ktf, ims,ime,jms,jme,kms,kme, ips,ipe,jps,jpe,kps,kpe )
   ELSEIF( if_zfac_t == 1 ) THEN
     CALL spn_w_zfac( spn_wpbl(ips,kps,jps,3), k_zfac_t, dk_zfac_t, its,itf,jts,jtf,kts,ktf, ips,ipe,jps,jpe,kps,kpe )
   ENDIF
   IF ( ktrop > 0 ) CALL spn_w_ktrop( spn_wpbl(ips,kps,jps,3), ktrop, its,itf,jts,jtf,ktf, ips,ipe,jps,jpe,kps,kpe )
   IF( if_no_pbl_nudging_ph == 1 ) THEN
     CALL spn_w_ph_pbl( spn_wpbl(ips,kps,jps,4), pblh, ht, z_at_w, dk_zfac_ph, &
                        its,itf,jts,jtf,kts,kte, ims,ime,jms,jme,kms,kme, ips,ipe,jps,jpe,kps,kpe )
   ELSEIF( if_zfac_ph == 1 ) THEN
     CALL spn_w_zfac( spn_wpbl(ips,kps,jps,4), k_zfac_ph, dk_zfac_ph, its,itf,jts,jtf,kts,kte, ips,ipe,jps,jpe,kps,kpe )
   ENDIF
   IF( if_no_pbl_nudging_q == 1 ) THEN
     CALL spn_w_mass_pbl( spn_wpbl(ips,kps,jps,5), pblh, ht, z_at_w, dk_zfac_q, &
                          its,itf,jts,jtf,kts,ktf, ims,ime,jms,jme,kms,kme, ips,ipe,jps,jpe,kps,kpe )
   ELSEIF( if_zfac_q == 1 ) THEN
     CALL spn_w_zfac( spn_wpbl(ips,kps,jps,5), k_zfac_q, dk_zfac_q, its,itf,jts,jtf,kts,ktf, ips,ipe,jps,jpe,kps,kpe )
   ENDIF
   IF ( ktrop > 0 ) CALL spn_w_ktrop( spn_wpbl(ips,kps,jps,5), ktrop, its,itf,jts,jtf,ktf, ips,ipe,jps,jpe,kps,kpe )

   tfac = 1.0
   IF( if_ramping == 1 .AND. ABS(dtramp_min) > 0.0 ) THEN
     IF( dtramp_min <= 0.0 ) THEN
       actual_end_fdda_min = end_fdda_hour*60.0
     ELSE
       actual_end_fdda_min = end_fdda_hour*60.0 + dtramp_min
     ENDIF
     IF( xtime < actual_end_fdda_min-ABS(dtramp_min) )THEN
       tfac = 1.0
     ELSEIF( xtime >= actual_end_fdda_min-ABS(dtramp_min) .AND. xtime <= actual_end_fdda_min )THEN
       tfac = ( actual_end_fdda_min - xtime ) / ABS(dtramp_min)
       IF( dtramp_min > 0.0 ) coef = (curr_mins2-xtime_old+analysis_interval)/analysis_interval
     ELSE
       tfac = 0.0
     ENDIF
   ENDIF

   IF( guv > 0. ) THEN
     CALL spn_dif( grid%dif_analysis, u_ndg_old, u_ndg_new, u3d, coef, 0, its,ite,jts,jte,kts,ktf, ims,ime,jms,jme,kms,kme )
     CALL spn_filter( grid%dif_analysis, xwavenum, ywavenum, ids,ide,jds,jde, ims,ime,jms,jme,kms,kme, its,ite,jts,jte,kts,ktf )
     CALL spn_tend( RUNDGDTEN, guv, spn_wpbl(ips,kps,jps,1), spn_wzfac(kps,1), tfac, grid%dif_analysis, &
                    its,ite,jts,jte,kts,ktf, ims,ime,jms,jme,kms,kme, ips,ipe,jps,jpe,kps,kpe )
     CALL spn_dif( grid%dif_analysis, v_ndg_old, v_ndg_new, v3d, coef, 0, its,ite,jts,jte,kts,ktf, ims,ime,jms,jme,kms,kme )
     CALL spn_filter( grid%dif_analysis, xwavenum, ywavenum, ids,ide,jds,jde, ims,ime,jms,jme,kms,kme, its,ite,jts,jte,kts,ktf )
     CALL spn_tend( RVNDGDTEN, guv, spn_wpbl(ips,kps,jps,2), spn_wzfac(kps,2), tfac, grid%dif_analysis, &
                    its,ite,jts,jte,kts,ktf, ims,ime,jms,jme,kms,kme, ips,ipe,jps,jpe,kps,kpe )
   ENDIF
   IF( gt > 0. ) THEN
     CALL spn_dif( grid%dif_analysis, t_ndg_old, t_ndg_new, th3d, coef, 1, its,ite,jts,jte,kts,ktf, ims,ime,jms,jme,kms,kme )
     CALL spn_filter( grid%dif_analysis, xwavenum, ywavenum, ids,ide,jds,jde, ims,ime,jms,jme,kms,kme, its,ite,jts,jte,kts,ktf )
     CALL spn_tend( RTHNDGDTEN, gt, spn_wpbl(ips,kps,jps,3), spn_wzfac(kps,3), tfac, grid%dif_analysis, &
                    its,ite,jts,jte,kts,ktf, ims,ime,jms,jme,kms,kme, ips,ipe,jps,jpe,kps,kpe )
   ENDIF
   IF( gph > 0. ) THEN
     CALL spn_dif( grid%dif_analysis, ph_ndg_old, ph_ndg_new, ph3d, coef, 0, its,ite,jts,jte,kts,kte, ims,ime,jms,jme,kms,kme )
     CALL spn_filter( grid%dif_analysis, xwavenum, ywavenum, ids,ide,jds,jde, ims,ime,jms,jme,kms,kme, &
                      its,ite,jts,jte,kts,MIN(kte,kde-1) )
     CALL spn_tend( RPHNDGDTEN, gph, spn_wpbl(ips,kps,jps,4), spn_wzfac(kps,4), tfac, grid%dif_analysis, &
                    its,ite,jts,jte,kts,kte, ims,ime,jms,jme,kms,kme, ips,ipe,jps,jpe,kps,kpe )
   ENDIF
   IF( gq > 0. ) THEN
     CALL spn_dif( grid%dif_analysis, q_ndg_old, q_ndg_new, qv3d, coef, 0, its,ite,jts,jte,kts,kte, ims,ime,jms,jme,kms,kme )
     CALL spn_filter( grid%dif_analysis, xwavenum, ywavenum, ids,ide,jds,jde, ims,ime,jms,jme,kms,kme, &
                      its,ite,jts,jte,kts,MIN(kte,kde-1) )
     CALL spn_tend( RQVNDGDTEN, gq, spn_wpbl(ips,kps,jps,5), spn_wzfac(kps,5), tfac, grid%dif_analysis, &
                    its,ite,jts,jte,kts,kte, ims,ime,jms,jme,kms,kme, ips,ipe,jps,jpe,kps,kpe )
   ENDIF
#endif
   END SUBROUTINE spectral_nudging_acc

!--------------------------------------------------------------------------------------------------------------
   SUBROUTINE spn_zero( a, its,ite,jts,jte,kts,kte, ims,ime,jms,jme,kms,kme )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: its,ite,jts,jte,kts,kte, ims,ime,jms,jme,kms,kme
   REAL, DIMENSION(ims:ime,kms:kme,jms:jme), INTENT(INOUT) :: a
   INTEGER :: i, j, k
   !$acc parallel loop gang vector collapse(3) async(1)
   DO j = jts, jte
   DO k = kts, kte
   DO i = its, ite
     a(i,k,j) = 0.0
   ENDDO
   ENDDO
   ENDDO
   END SUBROUTINE spn_zero

   SUBROUTINE spn_fill( w, val, ips,ipe,kps,kpe,jps,jpe )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: ips,ipe,kps,kpe,jps,jpe
   REAL, INTENT(IN) :: val
   REAL, DIMENSION(ips:ipe,kps:kpe,jps:jpe,5), INTENT(INOUT) :: w
   INTEGER :: i, j, k, n
   !$acc parallel loop gang vector collapse(4) async(1)
   DO n = 1, 5
   DO j = jps, jpe
   DO k = kps, kpe
   DO i = ips, ipe
     w(i,k,j,n) = val
   ENDDO
   ENDDO
   ENDDO
   ENDDO
   END SUBROUTINE spn_fill

   SUBROUTINE spn_w_uv_pbl( w1, w2, pblh, ht, z_at_w, dk, its,itf,itsu,jts,jtf,jtsv,kts,ktf, &
                            ims,ime,jms,jme,kms,kme, ips,ipe,jps,jpe,kps,kpe )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: dk, its,itf,itsu,jts,jtf,jtsv,kts,ktf, ims,ime,jms,jme,kms,kme, ips,ipe,jps,jpe,kps,kpe
   REAL, DIMENSION(ips:ipe,kps:kpe,jps:jpe), INTENT(INOUT) :: w1, w2
   REAL, DIMENSION(ims:ime,jms:jme), INTENT(IN) :: pblh, ht
   REAL, DIMENSION(ims:ime,kms:kme,jms:jme), INTENT(IN) :: z_at_w
   INTEGER :: i, j, k, kpbl
   REAL :: zpbl, zagl_bot, zagl_top
   !$acc parallel loop gang vector collapse(2) private(kpbl,zpbl,zagl_bot,zagl_top) async(1)
   DO j = jts, jtf
   DO i = itsu, itf
     kpbl = 1
     zpbl = 0.5 * ( pblh(i-1,j) + pblh(i,j) )
     !$acc loop seq
     DO k = kts, ktf
       zagl_bot = 0.5 * ( z_at_w(i-1,k,  j)-ht(i-1,j) + z_at_w(i,k,  j)-ht(i,j) )
       zagl_top = 0.5 * ( z_at_w(i-1,k+1,j)-ht(i-1,j) + z_at_w(i,k+1,j)-ht(i,j) )
       IF( zpbl >= zagl_bot .AND. zpbl < zagl_top ) THEN
         kpbl = k
         EXIT
       ENDIF
     ENDDO
     !$acc loop seq
     DO k = kts, ktf
       w1(i,k,j) = max ( min ( float(k-kpbl) / float(dk) , 1. ) , 0.)
     ENDDO
   ENDDO
   ENDDO
   !$acc parallel loop gang vector collapse(2) private(kpbl,zpbl,zagl_bot,zagl_top) async(1)
   DO i = its, itf
   DO j = jtsv, jtf
     kpbl = 1
     zpbl = 0.5 * ( pblh(i,j-1) + pblh(i,j) )
     !$acc loop seq
     DO k = kts, ktf
       zagl_bot = 0.5 * ( z_at_w(i,k,  j-1)-ht(i,j-1) + z_at_w(i,k,  j)-ht(i,j) )
       zagl_top = 0.5 * ( z_at_w(i,k+1,j-1)-ht(i,j-1) + z_at_w(i,k+1,j)-ht(i,j) )
       IF( zpbl >= zagl_bot .AND. zpbl < zagl_top ) THEN
         kpbl = k
         EXIT
       ENDIF
     ENDDO
     !$acc loop seq
     DO k = kts, ktf
       w2(i,k,j) = max ( min ( float(k-kpbl) / float(dk) , 1. ) , 0.)
     ENDDO
   ENDDO
   ENDDO
   END SUBROUTINE spn_w_uv_pbl

   SUBROUTINE spn_w_mass_pbl( w, pblh, ht, z_at_w, dk, its,itf,jts,jtf,kts,ktf, &
                              ims,ime,jms,jme,kms,kme, ips,ipe,jps,jpe,kps,kpe )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: dk, its,itf,jts,jtf,kts,ktf, ims,ime,jms,jme,kms,kme, ips,ipe,jps,jpe,kps,kpe
   REAL, DIMENSION(ips:ipe,kps:kpe,jps:jpe), INTENT(INOUT) :: w
   REAL, DIMENSION(ims:ime,jms:jme), INTENT(IN) :: pblh, ht
   REAL, DIMENSION(ims:ime,kms:kme,jms:jme), INTENT(IN) :: z_at_w
   INTEGER :: i, j, k, kpbl
   REAL :: zpbl, zagl_bot, zagl_top
   !$acc parallel loop gang vector collapse(2) private(kpbl,zpbl,zagl_bot,zagl_top) async(1)
   DO j = jts, jtf
   DO i = its, itf
     kpbl = 1
     zpbl = pblh(i,j)
     !$acc loop seq
     DO k = kts, ktf
       zagl_bot = z_at_w(i,k,  j)-ht(i,j)
       zagl_top = z_at_w(i,k+1,j)-ht(i,j)
       IF( zpbl >= zagl_bot .AND. zpbl < zagl_top ) THEN
         kpbl = k
         EXIT
       ENDIF
     ENDDO
     !$acc loop seq
     DO k = kts, ktf
       w(i,k,j) = max ( min ( float(k-kpbl) / float(dk) , 1. ) , 0.)
     ENDDO
   ENDDO
   ENDDO
   END SUBROUTINE spn_w_mass_pbl

   SUBROUTINE spn_w_ph_pbl( w, pblh, ht, z_at_w, dk, its,itf,jts,jtf,kts,kte, &
                            ims,ime,jms,jme,kms,kme, ips,ipe,jps,jpe,kps,kpe )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: dk, its,itf,jts,jtf,kts,kte, ims,ime,jms,jme,kms,kme, ips,ipe,jps,jpe,kps,kpe
   REAL, DIMENSION(ips:ipe,kps:kpe,jps:jpe), INTENT(INOUT) :: w
   REAL, DIMENSION(ims:ime,jms:jme), INTENT(IN) :: pblh, ht
   REAL, DIMENSION(ims:ime,kms:kme,jms:jme), INTENT(IN) :: z_at_w
   INTEGER :: i, j, k, kpbl
   REAL :: zpbl, zagl
   !$acc parallel loop gang vector collapse(2) private(kpbl,zpbl,zagl) async(1)
   DO j = jts, jtf
   DO i = its, itf
     kpbl = 1
     zpbl = pblh(i,j)
     !$acc loop seq
     DO k = kts, kte
       zagl = z_at_w(i,k,  j)-ht(i,j)
       IF( zpbl >= zagl) THEN
         kpbl = k
         EXIT
       ENDIF
     ENDDO
     !$acc loop seq
     DO k = kts, kte
       w(i,k,j) = max ( min ( float(k-kpbl) / float(dk) , 1. ) , 0.)
     ENDDO
   ENDDO
   ENDDO
   END SUBROUTINE spn_w_ph_pbl

   SUBROUTINE spn_w_zfac( w, kz, dk, its,ite,jts,jte,kts,kend, ips,ipe,jps,jpe,kps,kpe )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: kz, dk, its,ite,jts,jte,kts,kend, ips,ipe,jps,jpe,kps,kpe
   REAL, DIMENSION(ips:ipe,kps:kpe,jps:jpe), INTENT(INOUT) :: w
   INTEGER :: i, j, k
   !$acc parallel loop gang vector collapse(3) async(1)
   DO j = jts, jte
   DO k = kts, kend
   DO i = its, ite
     w(i,k,j) = max ( min ( float(k-kz) / float(dk) , 1. ) , 0.)
   ENDDO
   ENDDO
   ENDDO
   END SUBROUTINE spn_w_zfac

   SUBROUTINE spn_w_ktrop( w, ktrop, its,itf,jts,jtf,ktf, ips,ipe,jps,jpe,kps,kpe )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: ktrop, its,itf,jts,jtf,ktf, ips,ipe,jps,jpe,kps,kpe
   REAL, DIMENSION(ips:ipe,kps:kpe,jps:jpe), INTENT(INOUT) :: w
   INTEGER :: i, j, k
   !$acc parallel loop gang vector collapse(2) async(1)
   DO j = jts, jtf
   DO i = its, itf
     w(i,ktrop,j) = w(i,ktrop,j) * 0.5
     !$acc loop seq
     DO k = ktrop+1, ktf
       w(i,k,j) = 0.0
     ENDDO
   ENDDO
   ENDDO
   END SUBROUTINE spn_w_ktrop

   SUBROUTINE spn_dif( dif, aold, anew, model, coef, iadd, its,ite,jts,jte,kts,kend, ims,ime,jms,jme,kms,kme )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: iadd, its,ite,jts,jte,kts,kend, ims,ime,jms,jme,kms,kme
   REAL, INTENT(IN) :: coef
   REAL, DIMENSION(ims:ime,kms:kme,jms:jme), INTENT(INOUT) :: dif
   REAL, DIMENSION(ims:ime,kms:kme,jms:jme), INTENT(IN) :: aold, anew, model
   INTEGER :: i, j, k
   REAL :: val_analysis
   IF ( iadd == 1 ) THEN
     !$acc parallel loop gang vector collapse(3) private(val_analysis) async(1)
     DO j = jts, jte
     DO k = kts, kend
     DO i = its, ite
       val_analysis = aold(i,k,j) *( 1.0 - coef ) + anew(i,k,j) * coef
       dif(i,k,j) = val_analysis - model(i,k,j) + 300.
     ENDDO
     ENDDO
     ENDDO
   ELSE
     !$acc parallel loop gang vector collapse(3) private(val_analysis) async(1)
     DO j = jts, jte
     DO k = kts, kend
     DO i = its, ite
       val_analysis = aold(i,k,j) *( 1.0 - coef ) + anew(i,k,j) * coef
       dif(i,k,j) = val_analysis - model(i,k,j)
     ENDDO
     ENDDO
     ENDDO
   ENDIF
   END SUBROUTINE spn_dif

   SUBROUTINE spn_tend( ten, g, w, wz, tfac, dif, its,ite,jts,jte,kts,kend, &
                        ims,ime,jms,jme,kms,kme, ips,ipe,jps,jpe,kps,kpe )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: its,ite,jts,jte,kts,kend, ims,ime,jms,jme,kms,kme, ips,ipe,jps,jpe,kps,kpe
   REAL, INTENT(IN) :: g, tfac
   REAL, DIMENSION(ims:ime,kms:kme,jms:jme), INTENT(INOUT) :: ten
   REAL, DIMENSION(ims:ime,kms:kme,jms:jme), INTENT(IN) :: dif
   REAL, DIMENSION(ips:ipe,kps:kpe,jps:jpe), INTENT(IN) :: w
   REAL, DIMENSION(kps:kpe), INTENT(IN) :: wz
   INTEGER :: i, j, k
   !$acc parallel loop gang vector collapse(3) async(1)
   DO j = jts, jte
   DO k = kts, kend
   DO i = its, ite
     ten(i,k,j) = g * w(i,k,j) * wz(k) * tfac * dif(i,k,j)
   ENDDO
   ENDDO
   ENDDO
   END SUBROUTINE spn_tend

!--------------------------------------------------------------------------------------------------------------
! Low-wavenumber filter of f(its:ite,k1:k2,jts:jte) along x then y (see spectral_nudging_acc).
   SUBROUTINE spn_filter( f, nwx, nwy, ids,ide,jds,jde, ims,ime,jms,jme,kms,kme, its,ite,jts,jte,k1,k2 )
   IMPLICIT NONE
   INCLUDE 'mpif.h'
   INTEGER, INTENT(IN) :: nwx, nwy, ids,ide,jds,jde, ims,ime,jms,jme,kms,kme, its,ite,jts,jte,k1,k2
   REAL, DIMENSION(ims:ime,kms:kme,jms:jme), INTENT(INOUT) :: f
   INTEGER :: n, nc, cnt, ierr
   ! x direction: lines (k,j), sum over i, ranks of local_communicator_x
   n  = ide-ids+1
   nc = MAX( 1+2*nwx, 0 )
   IF ( nc == 0 ) THEN
     CALL spn_zero( f, its,ite,jts,jte,k1,k2, ims,ime,jms,jme,kms,kme )
   ELSE IF ( nc < n ) THEN
     CALL spn_basis( spn_bx, spn_bx_key, nc, n, ids, its, ite )
     cnt = nc*(k2-k1+1)*(jte-jts+1)
     CALL spn_bufcheck( cnt, ntasks_x )
     CALL spn_part_x( f, spn_bx, spn_sbuf, nc, its,ite,jts,jte,k1,k2, ims,ime,jms,jme,kms,kme )
     !$acc update self(spn_sbuf(1:cnt)) async(1)
     !$acc wait(1)
     CALL MPI_Allgather( spn_sbuf, cnt, MPI_DOUBLE_PRECISION, spn_rbuf, cnt, MPI_DOUBLE_PRECISION, local_communicator_x, ierr )
     !$acc update device(spn_rbuf(1:cnt*ntasks_x)) async(1)
     CALL spn_presum( spn_rbuf, spn_sbuf, cnt, ntasks_x )
     CALL spn_recon_x( f, spn_bx, spn_sbuf, nc, n, its,ite,jts,jte,k1,k2, ims,ime,jms,jme,kms,kme )
   ENDIF
   ! y direction: lines (k,i), sum over j, ranks of local_communicator_y
   n  = jde-jds+1
   nc = MAX( 1+2*nwy, 0 )
   IF ( nc == 0 ) THEN
     CALL spn_zero( f, its,ite,jts,jte,k1,k2, ims,ime,jms,jme,kms,kme )
   ELSE IF ( nc < n ) THEN
     CALL spn_basis( spn_by, spn_by_key, nc, n, jds, jts, jte )
     cnt = nc*(k2-k1+1)*(ite-its+1)
     CALL spn_bufcheck( cnt, ntasks_y )
     CALL spn_part_y( f, spn_by, spn_sbuf, nc, its,ite,jts,jte,k1,k2, ims,ime,jms,jme,kms,kme )
     !$acc update self(spn_sbuf(1:cnt)) async(1)
     !$acc wait(1)
     CALL MPI_Allgather( spn_sbuf, cnt, MPI_DOUBLE_PRECISION, spn_rbuf, cnt, MPI_DOUBLE_PRECISION, local_communicator_y, ierr )
     !$acc update device(spn_rbuf(1:cnt*ntasks_y)) async(1)
     CALL spn_presum( spn_rbuf, spn_sbuf, cnt, ntasks_y )
     CALL spn_recon_y( f, spn_by, spn_sbuf, nc, n, its,ite,jts,jte,k1,k2, ims,ime,jms,jme,kms,kme )
   ENDIF
   END SUBROUTINE spn_filter

! Basis b(l,c) for the local index range l = ls..le of a line of length n starting at ds:
! c = 0: 1;  c = 2m-1: cos(2 pi m (l-ds)/n);  c = 2m: sin(2 pi m (l-ds)/n),  m = 1..(nc-1)/2.
   SUBROUTINE spn_basis( b, key, nc, n, ds, ls, le )
   IMPLICIT NONE
   REAL(KIND=8), ALLOCATABLE, DIMENSION(:,:), INTENT(INOUT) :: b
   INTEGER, DIMENSION(4), INTENT(INOUT) :: key
   INTEGER, INTENT(IN) :: nc, n, ds, ls, le
   INTEGER :: l, m
   REAL(KIND=8) :: twopi, ang
   IF ( ALLOCATED(b) ) THEN
     IF ( key(1) == nc .AND. key(2) == n .AND. key(3) == ls .AND. key(4) == le ) RETURN
     DEALLOCATE( b )
   ENDIF
   ALLOCATE( b(ls:le,0:nc-1) )
   twopi = 2.0D0 * ACOS(-1.0D0)
   DO l = ls, le
     b(l,0) = 1.0D0
     DO m = 1, (nc-1)/2
       ang = twopi * DBLE( MOD( m*(l-ds), n ) ) / DBLE( n )
       b(l,2*m-1) = COS( ang )
       b(l,2*m)   = SIN( ang )
     ENDDO
   ENDDO
   key = (/ nc, n, ls, le /)
   END SUBROUTINE spn_basis

   SUBROUTINE spn_bufcheck( cnt, np )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: cnt, np
   IF ( cnt > SPN_NSBUF .OR. cnt*np > SPN_NRBUF ) THEN
     WRITE(wrf_err_message,*) 'spectral_nudging_acc: gather buffer too small: need ', cnt, cnt*np, &
                              ' have ', SPN_NSBUF, SPN_NRBUF, ' (raise SPN_NSBUF/SPN_NRBUF)'
     CALL wrf_error_fatal( TRIM(wrf_err_message) )
   ENDIF
   END SUBROUTINE spn_bufcheck

! Sum of the gathered partial coefficients over ranks p = 0..np-1 in rank order (reproducible).
   SUBROUTINE spn_presum( r, c, m, np )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: m, np
   REAL(KIND=8), DIMENSION(m,0:np-1), INTENT(IN) :: r
   REAL(KIND=8), DIMENSION(m), INTENT(OUT) :: c
   INTEGER :: l, p
   REAL(KIND=8) :: cs
   !$acc parallel loop gang vector private(cs) async(1)
   DO l = 1, m
     cs = 0.0D0
     !$acc loop seq
     DO p = 0, np-1
       cs = cs + r(l,p)
     ENDDO
     c(l) = cs
   ENDDO
   END SUBROUTINE spn_presum

! Partial projection coefficients of this rank, one thread per coefficient, sequential sum (reproducible).
! x: cx(cc,k,j) = sum_{i=its..ite} f(i,k,j) bx(i,cc)
   SUBROUTINE spn_part_x( f, b, c, nc, its,ite,jts,jte,k1,k2, ims,ime,jms,jme,kms,kme )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: nc, its,ite,jts,jte,k1,k2, ims,ime,jms,jme,kms,kme
   REAL, DIMENSION(ims:ime,kms:kme,jms:jme), INTENT(IN) :: f
   REAL(KIND=8), DIMENSION(its:ite,0:nc-1), INTENT(IN) :: b
   REAL(KIND=8), DIMENSION(0:nc-1,k1:k2,jts:jte), INTENT(OUT) :: c
   INTEGER :: i, j, k, cc
   REAL(KIND=8) :: s
   !$acc parallel loop gang vector collapse(3) private(s) async(1)
   DO j = jts, jte
   DO k = k1, k2
   DO cc = 0, nc-1
     s = 0.0D0
     !$acc loop seq
     DO i = its, ite
       s = s + DBLE( f(i,k,j) ) * b(i,cc)
     ENDDO
     c(cc,k,j) = s
   ENDDO
   ENDDO
   ENDDO
   END SUBROUTINE spn_part_x

! y: cy(cc,k,i) = sum_{j=jts..jte} f(i,k,j) by(j,cc)
   SUBROUTINE spn_part_y( f, b, c, nc, its,ite,jts,jte,k1,k2, ims,ime,jms,jme,kms,kme )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: nc, its,ite,jts,jte,k1,k2, ims,ime,jms,jme,kms,kme
   REAL, DIMENSION(ims:ime,kms:kme,jms:jme), INTENT(IN) :: f
   REAL(KIND=8), DIMENSION(jts:jte,0:nc-1), INTENT(IN) :: b
   REAL(KIND=8), DIMENSION(0:nc-1,k1:k2,its:ite), INTENT(OUT) :: c
   INTEGER :: i, j, k, cc
   REAL(KIND=8) :: s
   !$acc parallel loop gang vector collapse(3) private(s) async(1)
   DO i = its, ite
   DO k = k1, k2
   DO cc = 0, nc-1
     s = 0.0D0
     !$acc loop seq
     DO j = jts, jte
       s = s + DBLE( f(i,k,j) ) * b(j,cc)
     ENDDO
     c(cc,k,i) = s
   ENDDO
   ENDDO
   ENDDO
   END SUBROUTINE spn_part_y

! Filtered field from the gathered partial coefficients cg(cc,k,line,p), p = 0..np-1 summed in rank order:
! f = sum_cc w_cc C_cc b_cc,  w_0 = 1/n,  w_cc = 2/n (cc > 0).
   SUBROUTINE spn_recon_x( f, b, cg, nc, n, its,ite,jts,jte,k1,k2, ims,ime,jms,jme,kms,kme )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: nc, n, its,ite,jts,jte,k1,k2, ims,ime,jms,jme,kms,kme
   REAL, DIMENSION(ims:ime,kms:kme,jms:jme), INTENT(INOUT) :: f
   REAL(KIND=8), DIMENSION(its:ite,0:nc-1), INTENT(IN) :: b
   REAL(KIND=8), DIMENSION(0:nc-1,k1:k2,jts:jte), INTENT(IN) :: cg   ! summed over ranks (spn_presum)
   INTEGER :: i, j, k, cc
   REAL(KIND=8) :: s, cs, w0, w1
   w0 = 1.0D0 / DBLE(n)
   w1 = 2.0D0 / DBLE(n)
   !$acc parallel loop gang vector collapse(3) private(s,cs) async(1)
   DO j = jts, jte
   DO k = k1, k2
   DO i = its, ite
     s = 0.0D0
     !$acc loop seq
     DO cc = 0, nc-1
       cs = cg(cc,k,j)
       IF ( cc == 0 ) THEN
         s = s + w0 * cs * b(i,cc)
       ELSE
         s = s + w1 * cs * b(i,cc)
       ENDIF
     ENDDO
     f(i,k,j) = REAL( s )
   ENDDO
   ENDDO
   ENDDO
   END SUBROUTINE spn_recon_x

   SUBROUTINE spn_recon_y( f, b, cg, nc, n, its,ite,jts,jte,k1,k2, ims,ime,jms,jme,kms,kme )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: nc, n, its,ite,jts,jte,k1,k2, ims,ime,jms,jme,kms,kme
   REAL, DIMENSION(ims:ime,kms:kme,jms:jme), INTENT(INOUT) :: f
   REAL(KIND=8), DIMENSION(jts:jte,0:nc-1), INTENT(IN) :: b
   REAL(KIND=8), DIMENSION(0:nc-1,k1:k2,its:ite), INTENT(IN) :: cg   ! summed over ranks (spn_presum)
   INTEGER :: i, j, k, cc
   REAL(KIND=8) :: s, cs, w0, w1
   w0 = 1.0D0 / DBLE(n)
   w1 = 2.0D0 / DBLE(n)
   !$acc parallel loop gang vector collapse(3) private(s,cs) async(1)
   DO j = jts, jte
   DO k = k1, k2
   DO i = its, ite
     s = 0.0D0
     !$acc loop seq
     DO cc = 0, nc-1
       cs = cg(cc,k,i)
       IF ( cc == 0 ) THEN
         s = s + w0 * cs * b(j,cc)
       ELSE
         s = s + w1 * cs * b(j,cc)
       ENDIF
     ENDDO
     f(i,k,j) = REAL( s )
   ENDDO
   ENDDO
   ENDDO
   END SUBROUTINE spn_recon_y
#endif

END MODULE module_fdda_spnudging
