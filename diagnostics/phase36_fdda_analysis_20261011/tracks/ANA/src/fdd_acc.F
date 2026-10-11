
#ifdef WRF_OPENACC
!--------------------------------------------------------------------------------------------------------------
! Phase 36: analysis (grid) nudging grid_fdda = 1 on the GPU (grid_sfdda = 0).  Same algorithm and arithmetic
! order as fddagd; the host stack arrays wpbl / wzfac / rho_air become a module work array (wpbl), an inline
! level factor (wzfac depends on k only) and a scalar (rho_air).  All loops async(1) on the device.
!--------------------------------------------------------------------------------------------------------------
   SUBROUTINE fddagd_acc( dt, xtime, curr_mins2, id, analysis_interval, end_fdda_hour, end_fdda_hour_sfc, &
               if_no_pbl_nudging_uv, if_no_pbl_nudging_t, if_no_pbl_nudging_q, &
               if_zfac_uv, k_zfac_uv, if_zfac_t, k_zfac_t, if_zfac_q, k_zfac_q, &
               guv, gt, gq, if_ramping, dtramp_min, &
               u3d, v3d, th3d, qv3d, p3d, &
               u_ndg_old, v_ndg_old, t_ndg_old, q_ndg_old, &
               u_ndg_new, v_ndg_new, t_ndg_new, q_ndg_new, &
               RUNDGDTEN, RVNDGDTEN, RTHNDGDTEN, RQVNDGDTEN, RMUNDGDTEN, HFX_FDDA, dz8w, &
               pblh, ht, z_at_w, &
               ids,ide, jds,jde, kds,kde, ims,ime, jms,jme, kms,kme, its,ite, jts,jte, kts,kte )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: analysis_interval, end_fdda_hour, end_fdda_hour_sfc, id
   INTEGER, INTENT(IN) :: if_no_pbl_nudging_uv, if_no_pbl_nudging_t, if_no_pbl_nudging_q
   INTEGER, INTENT(IN) :: if_zfac_uv, k_zfac_uv, if_zfac_t, k_zfac_t, if_zfac_q, k_zfac_q, if_ramping
   REAL,    INTENT(IN) :: dt, xtime, curr_mins2, guv, gt, gq, dtramp_min
   INTEGER, INTENT(IN) :: ids,ide, jds,jde, kds,kde, ims,ime, jms,jme, kms,kme, its,ite, jts,jte, kts,kte
   REAL, DIMENSION( ims:ime, kms:kme, jms:jme ), INTENT(IN) :: u3d, v3d, th3d, qv3d, p3d, dz8w, z_at_w
   REAL, DIMENSION( ims:ime, kms:kme, jms:jme ), INTENT(IN) :: u_ndg_old, v_ndg_old, t_ndg_old, q_ndg_old, &
                                                               u_ndg_new, v_ndg_new, t_ndg_new, q_ndg_new
   REAL, DIMENSION( ims:ime, kms:kme, jms:jme ), INTENT(INOUT) :: RUNDGDTEN, RVNDGDTEN, RTHNDGDTEN, RQVNDGDTEN, HFX_FDDA
   REAL, DIMENSION( ims:ime, jms:jme ), INTENT(INOUT) :: RMUNDGDTEN
   REAL, DIMENSION( ims:ime, jms:jme ), INTENT(IN) :: pblh, ht
   INTEGER :: itsu, jtsv, itf, jtf, ktf, dbg_level, i0, j0, k0
   REAL :: xtime_old, xtime_new, coef, tfac, actual_end_fdda_min, actual_end_fdda_min_sfc
   LOGICAL, EXTERNAL :: wrf_dm_on_monitor
   CHARACTER (LEN=256) :: message

   actual_end_fdda_min = end_fdda_hour*60.0
   actual_end_fdda_min_sfc = end_fdda_hour*60.0
   IF( if_ramping == 1 .AND. dtramp_min > 0.0 ) &
       actual_end_fdda_min = end_fdda_hour*60.0 + ABS(dtramp_min)
       actual_end_fdda_min_sfc = end_fdda_hour_sfc*60.0 + ABS(dtramp_min)   ! as fddagd: outside the IF
   IF( ( xtime > actual_end_fdda_min ) .AND. ( xtime > actual_end_fdda_min_sfc ) ) THEN
     CALL fdd_zero( RUNDGDTEN, RVNDGDTEN, RTHNDGDTEN, RQVNDGDTEN, RMUNDGDTEN, &
                    its,ite,jts,jte,kts,kte, ims,ime,jms,jme,kms,kme )
     RETURN
   ENDIF
   IF( analysis_interval <= 0 )CALL wrf_error_fatal('In grid FDDA, gfdda_interval_m must be > 0')
   xtime_old = FLOOR(curr_mins2/analysis_interval) * analysis_interval * 1.0
   xtime_new = xtime_old + analysis_interval
   coef = (curr_mins2-xtime_old)/(xtime_new-xtime_old)
   dbg_level = 0
   IF ( wrf_dm_on_monitor()) THEN
     CALL get_wrf_debug_level( dbg_level )
     IF( curr_mins2-xtime_old < 0.5*dt/60.0 ) THEN
       IF( xtime < end_fdda_hour*60.0 ) THEN
         WRITE(message,'(a,i1,a,f10.3,a)') 'D0',id,' Analysis nudging read in new data at time = ', xtime, ' min.'
         CALL wrf_message( TRIM(message) )
         WRITE(message,'(a,i1,a,2f8.2,a)') 'D0',id,' Analysis nudging bracketing times = ', xtime_old, xtime_new, ' min.'
         CALL wrf_message( TRIM(message) )
       ENDIF
     ENDIF
   ENDIF

   jtsv=MAX0(jts,jds+1)
   itsu=MAX0(its,ids+1)
   jtf=MIN0(jte,jde-1)
   ktf=MIN0(kte,kde-1)
   itf=MIN0(ite,ide-1)

   IF ( ALLOCATED(fdd_wpbl) ) THEN
     IF ( LBOUND(fdd_wpbl,1) /= its .OR. UBOUND(fdd_wpbl,1) /= ite .OR. LBOUND(fdd_wpbl,2) /= kts .OR. &
          UBOUND(fdd_wpbl,2) /= kte .OR. LBOUND(fdd_wpbl,3) /= jts .OR. UBOUND(fdd_wpbl,3) /= jte ) DEALLOCATE(fdd_wpbl)
   ENDIF
   IF ( .NOT. ALLOCATED(fdd_wpbl) ) ALLOCATE( fdd_wpbl(its:ite,kts:kte,jts:jte,4) )
   CALL fdd_fill( fdd_wpbl, its,ite,kts,kte,jts,jte )
   IF( if_no_pbl_nudging_uv == 1 ) &
     CALL fdd_w_uv_pbl( fdd_wpbl(its,kts,jts,1), fdd_wpbl(its,kts,jts,2), pblh, ht, z_at_w, &
                        its,itf,itsu,jts,jtf,jtsv,kts,ktf, ims,ime,jms,jme,kms,kme, ite,jte,kte )
   IF( if_no_pbl_nudging_t == 1 ) &
     CALL fdd_w_mass_pbl( fdd_wpbl(its,kts,jts,3), pblh, ht, z_at_w, its,itf,jts,jtf,kts,ktf, &
                          ims,ime,jms,jme,kms,kme, ite,jte,kte )
   IF( if_no_pbl_nudging_q == 1 ) &
     CALL fdd_w_mass_pbl( fdd_wpbl(its,kts,jts,4), pblh, ht, z_at_w, its,itf,jts,jtf,kts,ktf, &
                          ims,ime,jms,jme,kms,kme, ite,jte,kte )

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
       IF( dtramp_min > 0.0 ) coef = 0.0
     ELSE
       tfac = 0.0
     ENDIF
   ENDIF

   CALL fdd_tend_uv( RUNDGDTEN, u_ndg_old, u_ndg_new, u3d, fdd_wpbl(its,kts,jts,1), guv, tfac, coef, &
                     if_zfac_uv, k_zfac_uv, itsu,itf,jts,jtf,kts,ktf, ims,ime,jms,jme,kms,kme, its,ite,jts,jte,kte )
   CALL fdd_tend_uv( RVNDGDTEN, v_ndg_old, v_ndg_new, v3d, fdd_wpbl(its,kts,jts,2), guv, tfac, coef, &
                     if_zfac_uv, k_zfac_uv, its,itf,jtsv,jtf,kts,ktf, ims,ime,jms,jme,kms,kme, its,ite,jts,jte,kte )
   CALL fdd_tend_tq( RTHNDGDTEN, RQVNDGDTEN, HFX_FDDA, t_ndg_old, t_ndg_new, q_ndg_old, q_ndg_new, th3d, qv3d, p3d, dz8w, &
                     fdd_wpbl(its,kts,jts,3), fdd_wpbl(its,kts,jts,4), gt, gq, tfac, coef, &
                     if_zfac_t, k_zfac_t, if_zfac_q, k_zfac_q, its,itf,jts,jtf,kts,ktf, ims,ime,jms,jme,kms,kme, ite,jte,kte )

   IF ( wrf_dm_on_monitor() .AND. dbg_level .GE. 10 ) THEN
     !$acc wait(1)
     i0 = (ite-its)/2+its
     j0 = (jte-jts)/2+jts
     k0 = (kte-kts)/2+kts
     WRITE(message,'(a,i1,a,f7.2,a,i4,a,i4,a,i4,a,f7.2,a,f4.2,a,f7.2,a,f4.2,a,f4.2 )') &
      '    D0',id,' At xtime=',xtime,' FDDA sample pot. temp. analysis (i=',i0,', j=',j0,' k=', &
      k0,') = (t_ndg_old=', t_ndg_old(i0,k0,j0),') * ',1.0-coef,' + (t_ndg_new=', &
      t_ndg_new(i0,k0,j0),') * ',coef, ' where tfac=',tfac
     CALL wrf_message( TRIM(message) )
   END IF
   END SUBROUTINE fddagd_acc

   SUBROUTINE fdd_zero( a, b, c, d, m, its,ite,jts,jte,kts,kte, ims,ime,jms,jme,kms,kme )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: its,ite,jts,jte,kts,kte, ims,ime,jms,jme,kms,kme
   REAL, DIMENSION(ims:ime,kms:kme,jms:jme), INTENT(INOUT) :: a, b, c, d
   REAL, DIMENSION(ims:ime,jms:jme), INTENT(INOUT) :: m
   INTEGER :: i, j, k
   !$acc parallel loop gang vector collapse(3) async(1)
   DO j = jts, jte
   DO k = kts, kte
   DO i = its, ite
     a(i,k,j) = 0.0
     b(i,k,j) = 0.0
     c(i,k,j) = 0.0
     d(i,k,j) = 0.0
     IF( k .EQ. kts ) m(i,j) = 0.
   ENDDO
   ENDDO
   ENDDO
   END SUBROUTINE fdd_zero

   SUBROUTINE fdd_fill( w, its,ite,kts,kte,jts,jte )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: its,ite,kts,kte,jts,jte
   REAL, DIMENSION(its:ite,kts:kte,jts:jte,4), INTENT(INOUT) :: w
   INTEGER :: i, j, k, n
   !$acc parallel loop gang vector collapse(4) async(1)
   DO n = 1, 4
   DO j = jts, jte
   DO k = kts, kte
   DO i = its, ite
     w(i,k,j,n) = 1.0
   ENDDO
   ENDDO
   ENDDO
   ENDDO
   END SUBROUTINE fdd_fill

   SUBROUTINE fdd_w_uv_pbl( w1, w2, pblh, ht, z_at_w, its,itf,itsu,jts,jtf,jtsv,kts,ktf, &
                            ims,ime,jms,jme,kms,kme, ite,jte,kte )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: its,itf,itsu,jts,jtf,jtsv,kts,ktf, ims,ime,jms,jme,kms,kme, ite,jte,kte
   REAL, DIMENSION(its:ite,kts:kte,jts:jte), INTENT(INOUT) :: w1, w2
   REAL, DIMENSION(ims:ime,jms:jme), INTENT(IN) :: pblh, ht
   REAL, DIMENSION(ims:ime,kms:kme,jms:jme), INTENT(IN) :: z_at_w
   INTEGER :: i, j, k, kpbl
   REAL :: zpbl, zagl_bot, zagl_top
   !$acc parallel loop gang vector collapse(2) private(kpbl,zpbl,zagl_bot,zagl_top) async(1)
   DO j=jts,jtf
   DO i=itsu,itf
     kpbl = 1
     zpbl = 0.5 * ( pblh(i-1,j) + pblh(i,j) )
     !$acc loop seq
     DO k=kts,ktf
       zagl_bot = 0.5 * ( z_at_w(i-1,k,  j)-ht(i-1,j) + z_at_w(i,k,  j)-ht(i,j) )
       zagl_top = 0.5 * ( z_at_w(i-1,k+1,j)-ht(i-1,j) + z_at_w(i,k+1,j)-ht(i,j) )
       IF( zpbl >= zagl_bot .AND. zpbl < zagl_top ) THEN
         kpbl = k
         EXIT
       ENDIF
     ENDDO
     !$acc loop seq
     DO k=kts,ktf
       IF( k <= kpbl   ) w1(i, k, j) = 0.0
       IF( k == kpbl+1 ) w1(i, k, j) = 0.1
       IF( k >  kpbl+1 ) w1(i, k, j) = 1.0
     ENDDO
   ENDDO
   ENDDO
   !$acc parallel loop gang vector collapse(2) private(kpbl,zpbl,zagl_bot,zagl_top) async(1)
   DO i=its,itf
   DO j=jtsv,jtf
     kpbl = 1
     zpbl = 0.5 * ( pblh(i,j-1) + pblh(i,j) )
     !$acc loop seq
     DO k=kts,ktf
       zagl_bot = 0.5 * ( z_at_w(i,k,  j-1)-ht(i,j-1) + z_at_w(i,k,  j)-ht(i,j) )
       zagl_top = 0.5 * ( z_at_w(i,k+1,j-1)-ht(i,j-1) + z_at_w(i,k+1,j)-ht(i,j) )
       IF( zpbl >= zagl_bot .AND. zpbl < zagl_top ) THEN
         kpbl = k
         EXIT
       ENDIF
     ENDDO
     !$acc loop seq
     DO k=kts,ktf
       IF( k <= kpbl   ) w2(i, k, j) = 0.0
       IF( k == kpbl+1 ) w2(i, k, j) = 0.1
       IF( k >  kpbl+1 ) w2(i, k, j) = 1.0
     ENDDO
   ENDDO
   ENDDO
   END SUBROUTINE fdd_w_uv_pbl

   SUBROUTINE fdd_w_mass_pbl( w, pblh, ht, z_at_w, its,itf,jts,jtf,kts,ktf, ims,ime,jms,jme,kms,kme, ite,jte,kte )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: its,itf,jts,jtf,kts,ktf, ims,ime,jms,jme,kms,kme, ite,jte,kte
   REAL, DIMENSION(its:ite,kts:kte,jts:jte), INTENT(INOUT) :: w
   REAL, DIMENSION(ims:ime,jms:jme), INTENT(IN) :: pblh, ht
   REAL, DIMENSION(ims:ime,kms:kme,jms:jme), INTENT(IN) :: z_at_w
   INTEGER :: i, j, k, kpbl
   REAL :: zpbl, zagl_bot, zagl_top
   !$acc parallel loop gang vector collapse(2) private(kpbl,zpbl,zagl_bot,zagl_top) async(1)
   DO j=jts,jtf
   DO i=its,itf
     kpbl = 1
     zpbl = pblh(i,j)
     !$acc loop seq
     DO k=kts,ktf
       zagl_bot = z_at_w(i,k,  j)-ht(i,j)
       zagl_top = z_at_w(i,k+1,j)-ht(i,j)
       IF( zpbl >= zagl_bot .AND. zpbl < zagl_top ) THEN
         kpbl = k
         EXIT
       ENDIF
     ENDDO
     !$acc loop seq
     DO k=kts,ktf
       IF( k <= kpbl   ) w(i, k, j) = 0.0
       IF( k == kpbl+1 ) w(i, k, j) = 0.1
       IF( k >  kpbl+1 ) w(i, k, j) = 1.0
     ENDDO
   ENDDO
   ENDDO
   END SUBROUTINE fdd_w_mass_pbl

! u (or v) tendency; the level factor wzfac of fddagd inline (it depends on k only)
   SUBROUTINE fdd_tend_uv( ten, aold, anew, model, w, g, tfac, coef, izf, kz, is,ie,js,je,kts,ktf, &
                           ims,ime,jms,jme,kms,kme, its,ite,jts,jte,kte )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: izf, kz, is,ie,js,je,kts,ktf, ims,ime,jms,jme,kms,kme, its,ite,jts,jte,kte
   REAL, INTENT(IN) :: g, tfac, coef
   REAL, DIMENSION(ims:ime,kms:kme,jms:jme), INTENT(INOUT) :: ten
   REAL, DIMENSION(ims:ime,kms:kme,jms:jme), INTENT(IN) :: aold, anew, model
   REAL, DIMENSION(its:ite,kts:kte,jts:jte), INTENT(IN) :: w
   INTEGER :: i, j, k
   REAL :: val_analysis, wz
   !$acc parallel loop gang vector collapse(3) private(val_analysis,wz) async(1)
   DO j=js,je
   DO k=kts,ktf
   DO i=is,ie
     wz = 1.0
     IF( izf == 1 ) THEN
       IF( k <= kz   ) wz = 0.0
       IF( k == kz+1 ) wz = 0.1
       IF( k >  kz+1 ) wz = 1.0
     ENDIF
     val_analysis = aold(i,k,j) *( 1.0 - coef ) + anew(i,k,j) * coef
     ten(i,k,j) = ten(i,k,j) + g * w(i,k,j) * wz * tfac * ( val_analysis - model(i,k,j) )
   ENDDO
   ENDDO
   ENDDO
   END SUBROUTINE fdd_tend_uv

   SUBROUTINE fdd_tend_tq( rth, rqv, hfx, told, tnew, qold, qnew, th3d, qv3d, p3d, dz8w, wt, wq, gt, gq, tfac, coef, &
                           izt, kzt, izq, kzq, its,itf,jts,jtf,kts,ktf, ims,ime,jms,jme,kms,kme, ite,jte,kte )
   IMPLICIT NONE
   INTEGER, INTENT(IN) :: izt, kzt, izq, kzq, its,itf,jts,jtf,kts,ktf, ims,ime,jms,jme,kms,kme, ite,jte,kte
   REAL, INTENT(IN) :: gt, gq, tfac, coef
   REAL, DIMENSION(ims:ime,kms:kme,jms:jme), INTENT(INOUT) :: rth, rqv, hfx
   REAL, DIMENSION(ims:ime,kms:kme,jms:jme), INTENT(IN) :: told, tnew, qold, qnew, th3d, qv3d, p3d, dz8w
   REAL, DIMENSION(its:ite,kts:kte,jts:jte), INTENT(IN) :: wt, wq
   INTEGER :: i, j, k
   REAL :: val_analysis, wzt, wzq, rho_air
   !$acc parallel loop gang vector collapse(3) private(val_analysis,wzt,wzq,rho_air) async(1)
   DO j=jts,jtf
   DO k=kts,ktf
   DO i=its,itf
     wzt = 1.0
     IF( izt == 1 ) THEN
       IF( k <= kzt   ) wzt = 0.0
       IF( k == kzt+1 ) wzt = 0.1
       IF( k >  kzt+1 ) wzt = 1.0
     ENDIF
     wzq = 1.0
     IF( izq == 1 ) THEN
       IF( k <= kzq   ) wzq = 0.0
       IF( k == kzq+1 ) wzq = 0.1
       IF( k >  kzq+1 ) wzq = 1.0
     ENDIF
     val_analysis = told(i,k,j) *( 1.0 - coef ) + tnew(i,k,j) * coef
     rth(i,k,j) = rth(i,k,j) +   gt * wt(i,k,j) * wzt * tfac * &
                          ( val_analysis - th3d(i,k,j) + 300.0 )
     rho_air = p3d(i,k,j)/(287.0*th3d(i,k,j))
     hfx(i,k,j) = rho_air*1004.0*rth(i,k,j)*dz8w(i,k,j)
     val_analysis = qold(i,k,j) *( 1.0 - coef ) + qnew(i,k,j) * coef
     rqv(i,k,j) = rqv(i,k,j) + gq * wq(i,k,j) * wzq * tfac * &
                          ( val_analysis - qv3d(i,k,j) )
   ENDDO
   ENDDO
   ENDDO
   END SUBROUTINE fdd_tend_tq
#endif
