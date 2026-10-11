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
   IF ( .NOT. ALLOCATED(spn_wzfac) ) ALLOCATE( spn_wzfac(kps:kpe,5) )
   spn_wzfac(:,:) = 1.0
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
     IF ( ALLOCATED(spn_cx) ) THEN
       IF ( SIZE(spn_cx) /= nc*(k2-k1+1)*(jte-jts+1) ) DEALLOCATE( spn_cx, spn_cxall )
     ENDIF
     IF ( .NOT. ALLOCATED(spn_cx) ) ALLOCATE( spn_cx(0:nc-1,k1:k2,jts:jte), spn_cxall(0:nc-1,k1:k2,jts:jte,0:ntasks_x-1) )
     CALL spn_part_x( f, spn_bx, spn_cx, nc, its,ite,jts,jte,k1,k2, ims,ime,jms,jme,kms,kme )
     cnt = nc*(k2-k1+1)*(jte-jts+1)
     !$acc wait(1)
     CALL MPI_Allgather( spn_cx, cnt, MPI_DOUBLE_PRECISION, spn_cxall, cnt, MPI_DOUBLE_PRECISION, local_communicator_x, ierr )
     CALL spn_recon_x( f, spn_bx, spn_cxall, nc, n, ntasks_x, its,ite,jts,jte,k1,k2, ims,ime,jms,jme,kms,kme )
   ENDIF
   ! y direction: lines (k,i), sum over j, ranks of local_communicator_y
   n  = jde-jds+1
   nc = MAX( 1+2*nwy, 0 )
   IF ( nc == 0 ) THEN
     CALL spn_zero( f, its,ite,jts,jte,k1,k2, ims,ime,jms,jme,kms,kme )
   ELSE IF ( nc < n ) THEN
     CALL spn_basis( spn_by, spn_by_key, nc, n, jds, jts, jte )
     IF ( ALLOCATED(spn_cy) ) THEN
       IF ( SIZE(spn_cy) /= nc*(k2-k1+1)*(ite-its+1) ) DEALLOCATE( spn_cy, spn_cyall )
     ENDIF
     IF ( .NOT. ALLOCATED(spn_cy) ) ALLOCATE( spn_cy(0:nc-1,k1:k2,its:ite), spn_cyall(0:nc-1,k1:k2,its:ite,0:ntasks_y-1) )
     CALL spn_part_y( f, spn_by, spn_cy, nc, its,ite,jts,jte,k1,k2, ims,ime,jms,jme,kms,kme )
     cnt = nc*(k2-k1+1)*(ite-its+1)
     !$acc wait(1)
     CALL MPI_Allgather( spn_cy, cnt, MPI_DOUBLE_PRECISION, spn_cyall, cnt, MPI_DOUBLE_PRECISION, local_communicator_y, ierr )
     CALL spn_recon_y( f, spn_by, spn_cyall, nc, n, ntasks_y, its,ite,jts,jte,k1,k2, ims,ime,jms,jme,kms,kme )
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
   SUBROUTINE spn_recon_x( f, b, cg, nc, n, np, its,ite,jts,jte,k1,k2, ims,ime,jms,jme,kms,kme )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: nc, n, np, its,ite,jts,jte,k1,k2, ims,ime,jms,jme,kms,kme
   REAL, DIMENSION(ims:ime,kms:kme,jms:jme), INTENT(INOUT) :: f
   REAL(KIND=8), DIMENSION(its:ite,0:nc-1), INTENT(IN) :: b
   REAL(KIND=8), DIMENSION(0:nc-1,k1:k2,jts:jte,0:np-1), INTENT(IN) :: cg
   INTEGER :: i, j, k, cc, p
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
       cs = 0.0D0
       !$acc loop seq
       DO p = 0, np-1
         cs = cs + cg(cc,k,j,p)
       ENDDO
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

   SUBROUTINE spn_recon_y( f, b, cg, nc, n, np, its,ite,jts,jte,k1,k2, ims,ime,jms,jme,kms,kme )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: nc, n, np, its,ite,jts,jte,k1,k2, ims,ime,jms,jme,kms,kme
   REAL, DIMENSION(ims:ime,kms:kme,jms:jme), INTENT(INOUT) :: f
   REAL(KIND=8), DIMENSION(jts:jte,0:nc-1), INTENT(IN) :: b
   REAL(KIND=8), DIMENSION(0:nc-1,k1:k2,its:ite,0:np-1), INTENT(IN) :: cg
   INTEGER :: i, j, k, cc, p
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
       cs = 0.0D0
       !$acc loop seq
       DO p = 0, np-1
         cs = cs + cg(cc,k,i,p)
       ENDDO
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
