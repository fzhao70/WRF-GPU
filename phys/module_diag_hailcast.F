#if (NMM_CORE == 1)
MODULE module_diag_hailcast
CONTAINS
   SUBROUTINE diag_hailcast_stub
   END SUBROUTINE diag_hailcast_stub
END MODULE module_diag_hailcast
#else

MODULE module_diag_hailcast

  ! Phase 44 HAIL GPU port (OpenACC): the driver loops run as device kernels and hailstone_driver runs one
  ! active column (hailcast_wdur > 900 s) per GPU thread with all helpers as routine seq. Persistent
  ! device scratch below replaces the driver's automatic arrays (host stack) and hailstone_driver's
  ! nz-sized automatic arrays (per-thread device malloc). Arithmetic is unchanged.
  INTEGER, PARAMETER, PRIVATE :: HC_NV = 18          ! column arrays per active column in hc_pool
  REAL,    ALLOCATABLE, PRIVATE, SAVE :: hc_wdur_prev(:,:), hc_wup_prev(:,:)
  REAL,    ALLOCATABLE, PRIVATE, SAVE :: hc_pool(:,:,:)   ! (nz, HC_NV, active-column slot)
  INTEGER, ALLOCATABLE, PRIVATE, SAVE :: hc_rowoff(:), hc_list(:)
  ! v4: device counter for the active-column compaction; per-domain flag 'mean/max/std may be stale'
  INTEGER, ALLOCATABLE, PRIVATE, SAVE :: hc_cnt(:)
  LOGICAL, PRIVATE, SAVE :: hc_stale(64) = .TRUE.
  ! v5: the hailstone kernels (prep, embryo, results) and mean/max/std run on their own async queue HC_Q and the
  ! driver returns without waiting for them; hc_pending = work queued on HC_Q that nobody has waited for yet.
  ! Every consumer of hailcast_dhail1..5 / hailcast_diam_* and of the hc_* scratch calls hailcast_wait first
  ! (the next driver call, share/output_wrf.F, share/input_wrf.F, med_shutdown_io; see HAZARDS.md).
  INTEGER, PARAMETER, PRIVATE :: HC_Q = 44
  LOGICAL, PRIVATE, SAVE :: hc_pending = .FALSE.
  ! v3 (embryo-parallel): per slot KBAS, flags of the 5 embryos; ZBAS, ht, wdur, 5 embryo diameters
  INTEGER, ALLOCATABLE, PRIVATE, SAVE :: hc_kbas(:), hc_flag(:,:)
  REAL,    ALLOCATABLE, PRIVATE, SAVE :: hc_aux(:,:), hc_dh(:,:)
!$acc declare create(hc_wdur_prev, hc_wup_prev, hc_pool, hc_rowoff, hc_list, hc_kbas, hc_flag, hc_aux, hc_dh, hc_cnt)

CONTAINS

  SUBROUTINE hailcast_diagnostic_driver (   grid , config_flags     &
                             , moist                             &
                             , rho  &
                             , ids, ide, jds, jde, kds, kde      &
                             , ims, ime, jms, jme, kms, kme      &
                             , ips, ipe, jps, jpe, kps, kpe      &
                             , its, ite, jts, jte                &
                             , k_start, k_end                    &
                             , dt, itimestep                     &
                             , haildt,curr_secs                  &
                             , haildtacttime                     )

    USE module_domain, ONLY : domain , domain_clock_get
    USE module_configure, ONLY : grid_config_rec_type, model_config_rec
    USE module_state_description
    USE module_model_constants
    USE module_utility
    USE module_streams, ONLY: history_alarm, auxhist2_alarm
#ifdef DM_PARALLEL
    USE module_dm, ONLY: wrf_dm_sum_real, wrf_dm_maxval
#endif

    IMPLICIT NONE

    TYPE ( domain ), INTENT(INOUT) :: grid
    TYPE ( grid_config_rec_type ), INTENT(IN) :: config_flags

    INTEGER, INTENT(IN) :: ids, ide, jds, jde, kds, kde,        &
                           ims, ime, jms, jme, kms, kme,        &
                           ips, ipe, jps, jpe, kps, kpe
    INTEGER             :: k_start , k_end, its, ite, jts, jte

    REAL, DIMENSION( ims:ime, kms:kme, jms:jme , num_moist),    &
         INTENT(IN   ) ::                                moist

    REAL, DIMENSION( ims:ime, kms:kme, jms:jme ),               &
         INTENT(IN   ) ::                                 rho

    REAL,       INTENT(IN   ),OPTIONAL    ::     haildt
    REAL,       INTENT(IN   ),OPTIONAL    ::     curr_secs
    REAL, DIMENSION( ims:ime, jms:jme ),               &
         INTENT(INOUT),OPTIONAL    ::     haildtacttime
    INTEGER,    INTENT(IN   )             ::     itimestep
    REAL,       INTENT(IN   )             ::     dt


    ! Local
    ! -----
    CHARACTER*512 :: message
    CHARACTER*256 :: timestr 
    INTEGER :: i,j,k,nz
    INTEGER :: i_start, i_end, j_start, j_end
    ! Phase 44 HAIL: the 3-D copies qr, qs, qg, qv, qc, qi, ptot are gone (the column gather reads moist and
    ! pb+p directly); wup_mask_prev/wdur_prev are the persistent module arrays hc_wup_prev/hc_wdur_prev.
    REAL :: dhail1,dhail2,dhail3,dhail4,dhail5
    INTEGER :: ni, nj, nact, nslot, s, l, kk, cnt, c
    REAL :: dtl, csec, hdt, mx, htl, wdurl
    
    ! Timing
    ! ------
    TYPE(WRFU_Time) :: hist_time, aux2_time, CurrTime, StartTime
    TYPE(WRFU_TimeInterval) :: dtint, histint, aux2int
    LOGICAL :: is_after_history_dump, is_output_timestep, is_first_timestep
    LOGICAL :: doing_adapt_dt, run_param, decided
    INTEGER :: stephail, itimestep_basezero


    ! v5: the previous call's hailstone kernels (queue HC_Q) read hc_pool/hc_list and write dhail1..5 and
    ! diam_*; finish them before anything below reallocates the scratch or touches those fields.
    CALL hailcast_wait()

    ! Chirp the routine name for debugging purposes
    ! ---------------------------------------------
    write ( message, * ) 'inside hailcast_diagnostics_driver'
    CALL wrf_debug( 100 , message )

    ! Get timing info 
    ! Want to know if when the last history output was
    ! Check history and auxhist2 alarms to check last ring time and how often
    ! they are set to ring
    ! -----------------------------------------------------------------------
    CALL WRFU_ALARMGET( grid%alarms( HISTORY_ALARM ), prevringtime=hist_time, &
         ringinterval=histint)
    CALL WRFU_ALARMGET( grid%alarms( AUXHIST2_ALARM ), prevringtime=aux2_time, &
         ringinterval=aux2int)

    ! Get domain clock
    ! ----------------
    CALL domain_clock_get ( grid, current_time=CurrTime, &
         simulationStartTime=StartTime, &            
         current_timestr=timestr, time_step=dtint )

    ! Set some booleans for use later
    ! Following uses an overloaded .lt.
    ! ---------------------------------
    is_after_history_dump = ( Currtime .lt. hist_time + dtint )

    ! Following uses an overloaded .ge.
    ! ---------------------------------
    is_output_timestep = (Currtime .ge. hist_time + histint - dtint .or. &
                         Currtime .ge. aux2_time + aux2int - dtint )
    write ( message, * ) 'is output timestep? ', is_output_timestep
    CALL wrf_debug( 100 , message )

    ! Following uses an overloaded .eq.
    ! ---------------------------------
    is_first_timestep = ( Currtime .eq. StartTime + dtint )
        

    ! Phase 44 HAIL v4: the kernels run in the hc_dev_* routines below on explicit-shape dummies. A compute
    ! construct that names grid% makes NVHPC copy the 667 KB domain structure to and from the device for every
    ! kernel (v3: 6-12 kernels x 2 x 667 KB per step, about 1.5 ms). Queue 1; the host waits for the active-column
    ! count and at the end.

    ! We need to do some neighboring gridpoint comparisons for the updraft
    ! duration calculations; set i,j start and end values so we don't go off 
    ! the edges of the domain.  Updraft duration on domain edges will always be 0.
    ! ----------------------------------------------------------------------
    i_start = its
    i_end   = ite
    j_start = jts
    j_end   = jte

    IF ( config_flags%open_xs .OR. config_flags%specified .OR. &
         config_flags%nested) i_start = MAX( ids+1, its )
    IF ( config_flags%open_xe .OR. config_flags%specified .OR. &
         config_flags%nested) i_end   = MIN( ide-2, ite )  !-1
    IF ( config_flags%open_ys .OR. config_flags%specified .OR. &
         config_flags%nested) j_start = MAX( jds+1, jts )
    IF ( config_flags%open_ye .OR. config_flags%specified .OR. &
         config_flags%nested) j_end   = MIN( jde-2, jte )  !-1
    IF ( config_flags%periodic_x ) i_start = its
    IF ( config_flags%periodic_x ) i_end = ite
    

    ! Phase 44 HAIL: persistent memory-sized copies (were automatic arrays on the host stack)
    IF ( ALLOCATED(hc_wdur_prev) ) THEN
       IF ( LBOUND(hc_wdur_prev,1) /= ims .OR. UBOUND(hc_wdur_prev,1) /= ime .OR. &
            LBOUND(hc_wdur_prev,2) /= jms .OR. UBOUND(hc_wdur_prev,2) /= jme ) &
          DEALLOCATE(hc_wdur_prev, hc_wup_prev)
    ENDIF
    IF ( .NOT. ALLOCATED(hc_wdur_prev) ) ALLOCATE(hc_wdur_prev(ims:ime,jms:jme), hc_wup_prev(ims:ime,jms:jme))
    ni = ite - its + 1
    nj = jte - jts + 1
    IF ( ALLOCATED(hc_list) ) THEN
       IF ( SIZE(hc_list) < ni*nj ) DEALLOCATE(hc_list)
    ENDIF
    IF ( .NOT. ALLOCATED(hc_list) ) ALLOCATE(hc_list(ni*nj))
    IF ( .NOT. ALLOCATED(hc_cnt) ) ALLOCATE(hc_cnt(1))

    ! Only run the scheme every "haildt" seconds as set in the namelist.
    ! Code borrowed from module_pbl_driver, although here haildt is
    ! in seconds, not minutes (bldt is in minutes).
    ! ---------------------------------------------------

    ! Are we using adaptive timestepping?
    csec = 0.
    hdt = 0.
    doing_adapt_dt = .FALSE.
    IF ( (config_flags%use_adaptive_time_step) .and. &
        ( (.not. grid%nested) .or. &
        ( (grid%nested) .and. (abs(grid%dtbc) < 0.0001) ) ) )THEN
       doing_adapt_dt = .TRUE.
       !170519 - bug fix RAS 
       !Change haildtacttime to an array so can be set individually
       ! by gridpoint to account for quilted processes 
       ! (v4: done in hc_dev_mask)
       csec = CURR_SECS
       hdt = haildt
     END IF
       
    dtl = grid%dt
    nact = 0
    CALL hc_dev_mask( grid%w_2, grid%hailcast_wup_mask, grid%hailcast_wdur, haildtacttime,         &
                      grid%hailcast_dhail1, grid%hailcast_dhail2, grid%hailcast_dhail3,             &
                      grid%hailcast_dhail4, grid%hailcast_dhail5,                                   &
                      is_after_history_dump, doing_adapt_dt, csec, hdt, dtl,                        &
                      ids, ide, jds, jde, ims, ime, kms, kme, jms, jme, its, ite, jts, jte,         &
                      i_start, i_end, j_start, j_end, k_start, k_end, nact )

    !  Calculate STEPHAIL 
    stephail = NINT(haildt / dt)      
    stephail = MAX(stephail,1)

    ! itimestep starts at 1 - we want it to start at 0 so correctly
    ! divisibile by stephail.
    itimestep_basezero = itimestep -1 


    !  Do we run through this scheme or not?
    !    Test 1:  If this is the initial model time, then yes.
    !                ITIMESTEP=1
    !    Test 2:  If the user asked for hailcast to be run every time step, then yes.
    !                HAILDT=0  or STEPHAIL=1
    !    Test 3:  If not adaptive dt, and this is on the requested hail frequency,
    !    then yes.
    !                MOD(ITIMESTEP,STEPHAIL)=0
    !    Test 4:  If using adaptive dt and the current time is past the last
    !    requested activate hailcast time, then yes.
    !                CURR_SECS >= HAILDTACTTIME

    !  If we do run through the scheme, we set the flag run_param to TRUE and we set
    !  the decided flag to TRUE.  The decided flag says that one of these tests was 
    !  able to say "yes", run the scheme. We only proceed to other tests if the 
    !  previous tests all have left decided as FALSE. If we set run_param to TRUE 
    !  and this is adaptive time stepping, we set the time to the next hailcast run.

    run_param = .FALSE.
    decided = .FALSE.
    IF ( ( .NOT. decided ) .AND. &
         ( itimestep_basezero .EQ. 0 ) ) THEN
       run_param   = .TRUE.
       decided     = .TRUE.
    END IF

    IF ( PRESENT(haildt) )THEN
       IF ( ( .NOT. decided ) .AND. &
            ( ( haildt .EQ. 0. ) .OR. ( stephail .EQ. 1 ) ) ) THEN
          run_param   = .TRUE.
          decided     = .TRUE.
       END IF
    ELSE
       IF ( ( .NOT. decided ) .AND. &
                                    ( stephail .EQ. 1 )   ) THEN
          run_param   = .TRUE.
          decided     = .TRUE.
       END IF
    END IF

    IF ( ( .NOT. decided ) .AND. &
         ( .NOT. doing_adapt_dt ) .AND. &
         ( MOD(itimestep_basezero,stephail) .EQ. 0 ) ) THEN
       run_param   = .TRUE.
       decided     = .TRUE.
    END IF

    !170519 - bug fix RAS 
    !Changed haildtacttime to an array so can be set individually
    ! by gridpoint to account for quilted processes 
    ! Phase 44 HAIL: nested so that the host reads haildtacttime (a managed array, device resident) only
    ! when tests 1-3 did not decide and dt is adaptive (haildt > 0 with adaptive dt); same decision.
    ! (v4: hc_dev_mask has waited for queue 1, so the host read sees the init above)
     IF ( ( .NOT. decided ) .AND. &
        ( doing_adapt_dt ) ) THEN
     IF ( curr_secs .GE. haildtacttime(i_start, j_start) ) THEN
      run_param   = .TRUE.
      decided     = .TRUE.
      csec = curr_secs
      hdt = haildt
      CALL hc_dev_settime( haildtacttime, csec, hdt, ims, ime, jms, jme, i_start, i_end, j_start, j_end )
     END IF
    END IF

    write ( message, * ) 'timestep to run HAILCAST? ', run_param
    CALL wrf_debug( 100 , message )

    IF (run_param) THEN
        nz = k_end - k_start
        IF ( nact > 0 ) THEN
          IF ( ALLOCATED(hc_pool) ) THEN
             IF ( SIZE(hc_pool,3) < nact .OR. SIZE(hc_pool,1) /= nz ) &
                DEALLOCATE(hc_pool, hc_kbas, hc_flag, hc_aux, hc_dh)
          ENDIF
          IF ( .NOT. ALLOCATED(hc_pool) ) THEN
             nslot = MAX( nact + nact/4, 256 )
             ALLOCATE(hc_pool(nz, HC_NV, nslot))
             ALLOCATE(hc_kbas(nslot), hc_flag(5,nslot), hc_aux(3,nslot), hc_dh(5,nslot))
          ENDIF
          ! v5: the gather snapshots every model input of the hailstone kernels (t_phy, z, pb+p, rho, moist, w_2,
          ! ht, wdur) into hc_pool/hc_aux on queue 1 (= the synchronous stream), so later model work on that
          ! stream is ordered after it; the kernels on HC_Q read only the snapshot.
          CALL hc_dev_gather( grid%t_phy, grid%z, grid%pb, grid%p, rho, moist, grid%w_2, grid%ht,        &
                              grid%hailcast_wdur, ims, ime, kms, kme, jms, jme, its, jts, ni, nz, nact )
        ENDIF
        ! mean/max/std: recomputed only when dhail1..5 may have changed since the last computation for this
        ! domain (reset, active columns, first call); otherwise the stored values equal the recomputation.
        IF ( nact > 0 .OR. is_after_history_dump .OR. hc_stale(grid%id) ) THEN
          ! v5: HC_Q starts after everything queued on queue 1 so far (mask/reset, gather); device-side wait
!$acc wait(1) async(HC_Q)
          IF ( nact > 0 ) &
          CALL hc_dev_hail( grid%hailcast_dhail1, grid%hailcast_dhail2,                                  &
                            grid%hailcast_dhail3, grid%hailcast_dhail4, grid%hailcast_dhail5,              &
                            ims, ime, jms, jme, its, jts, ni, nz, nact )
          CALL hc_dev_stats( grid%hailcast_dhail1, grid%hailcast_dhail2, grid%hailcast_dhail3,           &
                             grid%hailcast_dhail4, grid%hailcast_dhail5, grid%hailcast_diam_mean,        &
                             grid%hailcast_diam_max, grid%hailcast_diam_std,                             &
                             ims, ime, jms, jme, its, ite, jts, jte )
          hc_pending = .TRUE.
          hc_stale(grid%id) = .FALSE.
        ENDIF
    ELSE
        IF ( is_after_history_dump ) hc_stale(grid%id) = .TRUE.
    END IF
    ! v5: wait for queue 1 only (mask, settime, gather): host code after the return may write the gathered inputs.
    ! The HC_Q kernels keep running; hailcast_wait() is the consumer-side wait.
!$acc wait(1)

END SUBROUTINE hailcast_diagnostic_driver

  ! ---------------------------------------------------------------------------------------------------------------
  ! Phase 44 HAIL v4 device routines (queue 1). Bodies are the v3 kernels with grid%x -> dummy x.
  SUBROUTINE hc_dev_mask( w_2, wup_mask, wdur, acttime, dh1, dh2, dh3, dh4, dh5,                     &
                          reset, adapt, csec, hdt, dtl,                                               &
                          ids, ide, jds, jde, ims, ime, kms, kme, jms, jme, its, ite, jts, jte,       &
                          i_start, i_end, j_start, j_end, k_start, k_end, nact )
    IMPLICIT NONE
    INTEGER, INTENT(IN) :: ids, ide, jds, jde, ims, ime, kms, kme, jms, jme, its, ite, jts, jte
    INTEGER, INTENT(IN) :: i_start, i_end, j_start, j_end, k_start, k_end
    REAL, DIMENSION( ims:ime, kms:kme, jms:jme ), INTENT(IN) :: w_2
    REAL, DIMENSION( ims:ime, jms:jme ), INTENT(INOUT) :: wup_mask, wdur, acttime, dh1, dh2, dh3, dh4, dh5
    LOGICAL, INTENT(IN) :: reset, adapt
    REAL, INTENT(IN) :: csec, hdt, dtl
    INTEGER, INTENT(OUT) :: nact
    INTEGER :: i, j, k, l, c, s, ni, i0, j0
    REAL :: mx
    ni = ite - its + 1
    i0 = MAX( its-1 , ids )
    j0 = MAX( jts-1 , jds )
!$acc parallel loop gang vector collapse(2) async(1)
    DO j = MAX( jts-1 , jds ), MIN( jte+1 , jde-1 )
        DO i = MAX( its-1 , ids ), MIN( ite+1 , ide-1)
            hc_wdur_prev(i,j) = wdur(i,j)
            hc_wup_prev(i,j) = wup_mask(i,j)
            IF ( i == i0 .AND. j == j0 ) hc_cnt(1) = 0
        ENDDO
    ENDDO
    nact = 0
!$acc parallel loop gang vector collapse(2) private(k, l, c, s, mx) reduction(+:nact) async(1)
    DO j = jts, jte
      DO i = its, ite
        ! After each history dump, reset max/min value arrays
        IF ( reset ) THEN
           dh1(i,j) = 0.
           dh2(i,j) = 0.
           dh3(i,j) = 0.
           dh4(i,j) = 0.
           dh5(i,j) = 0.
        ENDIF
        ! Determine updraft mask (where updraft greater than some threshold)
        wup_mask(i,j) = 0
        wdur(i,j) = 0
!$acc loop seq
        DO k = k_start, k_end
          IF ( w_2(i,k,j) .ge. 10. ) THEN
              wup_mask(i,j) = 1
          ENDIF
        ENDDO
        ! Determine updraft duration (interior points i_start..i_end, j_start..j_end)
        IF ( i .GE. i_start .AND. i .LE. i_end .AND. j .GE. j_start .AND. j .LE. j_end ) THEN
        mx = hc_wup_prev(i-1,j-1)
!$acc loop seq
        DO c = j-1, j+1
!$acc loop seq
          DO l = i-1, i+1
            mx = MAX( mx, hc_wup_prev(l,c) )
          ENDDO
        ENDDO
        IF ( (wup_mask(i,j).eq.1) .OR.                 &
           (mx.eq.1) ) THEN
             mx = hc_wdur_prev(i-1,j-1)
!$acc loop seq
             DO c = j-1, j+1
!$acc loop seq
               DO l = i-1, i+1
                 mx = MAX( mx, hc_wdur_prev(l,c) )
               ENDDO
             ENDDO
             wdur(i,j) =                                 &
                  mx + dtl
        ENDIF
          ! adaptive dt: haildtacttime init
          IF ( adapt ) THEN
            IF ( acttime(i,j) .eq. 0. ) THEN
                acttime(i,j) = csec + hdt
            END IF
          ENDIF
        ENDIF
        ! active column list (slot order is irrelevant: each slot writes only its own (i,j))
        IF ( wdur(i,j) .gt. 900 ) THEN
          nact = nact + 1
!$acc atomic capture
          hc_cnt(1) = hc_cnt(1) + 1
          s = hc_cnt(1)
!$acc end atomic
          hc_list(s) = (j-jts)*ni + (i-its)
        ENDIF
      ENDDO
    ENDDO
!$acc wait(1)
  END SUBROUTINE hc_dev_mask

  SUBROUTINE hc_dev_settime( acttime, csec, hdt, ims, ime, jms, jme, i_start, i_end, j_start, j_end )
    IMPLICIT NONE
    INTEGER, INTENT(IN) :: ims, ime, jms, jme, i_start, i_end, j_start, j_end
    REAL, DIMENSION( ims:ime, jms:jme ), INTENT(INOUT) :: acttime
    REAL, INTENT(IN) :: csec, hdt
    INTEGER :: i, j
!$acc parallel loop gang vector collapse(2) async(1)
      DO j = j_start, j_end
         DO i = i_start, i_end
            acttime(i,j) = csec + hdt
         ENDDO
      ENDDO
  END SUBROUTINE hc_dev_settime

  ! v5: gather of the model inputs into the pool (queue 1, in stream order with the model); was the first half
  ! of hc_dev_hail's first kernel in v4 (same statements).
  SUBROUTINE hc_dev_gather( t_phy, z, pb, p, rho, moist, w_2, ht, wdur,                              &
                            ims, ime, kms, kme, jms, jme, its, jts, ni, nz, nact )
    USE module_state_description, ONLY : num_moist, P_QV, P_QI, P_QC, P_QR, P_QS, P_QG
    IMPLICIT NONE
    INTEGER, INTENT(IN) :: ims, ime, kms, kme, jms, jme, its, jts, ni, nz, nact
    REAL, DIMENSION( ims:ime, kms:kme, jms:jme ), INTENT(IN) :: t_phy, z, pb, p, rho, w_2
    REAL, DIMENSION( ims:ime, kms:kme, jms:jme, num_moist ), INTENT(IN) :: moist
    REAL, DIMENSION( ims:ime, jms:jme ), INTENT(IN) :: ht, wdur
    INTEGER :: i, j, k, kk, l, s
    REAL :: htl, wdurl
!$acc parallel loop gang vector vector_length(32) private(i, j, k, kk, l, htl, wdurl) async(1)
          DO s = 1, nact
            l = hc_list(s)
            j = jts + l/ni
            i = its + MOD(l, ni)
!$acc loop seq
            DO k = 1, nz
              kk = kms + k - 1
              hc_pool(k, 1,s) = t_phy(i,kk,j)
              hc_pool(k, 2,s) = z(i,kk,j)
              hc_pool(k, 3,s) = pb(i,kk,j)+p(i,kk,j)
              hc_pool(k, 4,s) = rho(i,kk,j)
              hc_pool(k, 5,s) = moist(i,kk,j,P_QV)
              hc_pool(k, 6,s) = moist(i,kk,j,P_QI)
              hc_pool(k, 7,s) = moist(i,kk,j,P_QC)
              hc_pool(k, 8,s) = moist(i,kk,j,P_QR)
              hc_pool(k, 9,s) = moist(i,kk,j,P_QS)
              hc_pool(k,10,s) = moist(i,kk,j,P_QG)
              hc_pool(k,11,s) = w_2(i,kk,j)
            ENDDO
            htl = ht(i,j)
            wdurl = wdur(i,j)
            hc_aux(2,s) = htl
            hc_aux(3,s) = wdurl
          ENDDO
  END SUBROUTINE hc_dev_gather

  ! v5: prep, embryo and result kernels on queue HC_Q; they read only hc_pool, hc_aux, hc_kbas, hc_list,
  ! hc_flag, hc_dh and dhail1..5 (no model input).
  SUBROUTINE hc_dev_hail( dh1, dh2, dh3, dh4, dh5,                                                    &
                          ims, ime, jms, jme, its, jts, ni, nz, nact )
    IMPLICIT NONE
    INTEGER, INTENT(IN) :: ims, ime, jms, jme, its, jts, ni, nz, nact
    REAL, DIMENSION( ims:ime, jms:jme ), INTENT(INOUT) :: dh1, dh2, dh3, dh4, dh5
    INTEGER :: i, j, l, s, c
    REAL :: htl, wdurl, dhail1, dhail2, dhail3, dhail4, dhail5
!$acc parallel loop gang vector vector_length(32) &
!$acc& private(htl, wdurl, dhail1, dhail2, dhail3, dhail4, dhail5, c) async(HC_Q)
          DO s = 1, nact
            htl = hc_aux(2,s)
            wdurl = hc_aux(3,s)

            ! v3: column part of hailstone_driver (profiles into the scratch slots, KBAS, ZBAS)
              CALL hailstone_prep ( hc_pool(1, 1,s), &
                                      hc_pool(1, 2,s),     &
                                      htl,     &
                                      hc_pool(1, 3,s),     &
                                      hc_pool(1, 4,s),   &
                                      hc_pool(1, 5,s),    &
                                      hc_pool(1, 6,s),    &
                                      hc_pool(1, 7,s),    &
                                      hc_pool(1, 8,s),    &
                                      hc_pool(1, 9,s),    &
                                      hc_pool(1,10,s),    &
                                      hc_pool(1,11,s),   &
                                      wdurl,          &
                                      nz,                 &
                                      dhail1, dhail2,     &
                                      dhail3, dhail4,     &
                                      dhail5,             &
                                      hc_pool(1,12,s), hc_pool(1,13,s), hc_pool(1,14,s), &
                                      hc_pool(1,15,s), hc_pool(1,16,s), hc_pool(1,17,s), &
                                      hc_pool(1,18,s), c, hc_aux(1,s) )
            hc_kbas(s) = c
          ENDDO

          ! v3: one thread per (column, embryo); adjacent threads share a column
!$acc parallel loop gang vector vector_length(64) private(s, l, htl, wdurl, dhail1, c) async(HC_Q)
          DO l = 1, 5*nact
            s = (l-1)/5 + 1
            htl = hc_aux(2,s)
            wdurl = hc_aux(3,s)
              CALL hailstone_embryo ( hc_pool(1, 1,s), &
                                      hc_pool(1, 2,s),     &
                                      htl,     &
                                      hc_pool(1, 3,s),     &
                                      hc_pool(1, 4,s),   &
                                      hc_pool(1, 5,s),    &
                                      hc_pool(1, 6,s),    &
                                      hc_pool(1, 7,s),    &
                                      hc_pool(1, 8,s),    &
                                      hc_pool(1, 9,s),    &
                                      hc_pool(1,10,s),    &
                                      hc_pool(1,11,s),   &
                                      wdurl,          &
                                      nz,                 &
                                      dhail2, dhail3,     &
                                      dhail4, dhail5,     &
                                      dhail5,             &
                                      hc_pool(1,12,s), hc_pool(1,13,s), hc_pool(1,14,s), &
                                      hc_pool(1,15,s), hc_pool(1,16,s), hc_pool(1,17,s), &
                                      hc_pool(1,18,s), hc_kbas(s), hc_aux(1,s), &
                                      l-5*(s-1), dhail1, c )
            hc_dh(l-5*(s-1),s) = dhail1
            hc_flag(l-5*(s-1),s) = c
          ENDDO

          ! v3: results; a column with any flagged embryo re-runs the sequential hailstone_driver
!$acc parallel loop gang vector vector_length(32) private(i, j, l, htl, wdurl, dhail1, dhail2, dhail3, dhail4, dhail5) async(HC_Q)
          DO s = 1, nact
            l = hc_list(s)
            j = jts + l/ni
            i = its + MOD(l, ni)
            IF ( hc_flag(1,s)+hc_flag(2,s)+hc_flag(3,s)+hc_flag(4,s)+hc_flag(5,s) > 0 ) THEN
              htl = hc_aux(2,s)
              wdurl = hc_aux(3,s)
              CALL hailstone_driver ( hc_pool(1, 1,s), &
                                      hc_pool(1, 2,s),     &
                                      htl,     &
                                      hc_pool(1, 3,s),     &
                                      hc_pool(1, 4,s),   &
                                      hc_pool(1, 5,s),    &
                                      hc_pool(1, 6,s),    &
                                      hc_pool(1, 7,s),    &
                                      hc_pool(1, 8,s),    &
                                      hc_pool(1, 9,s),    &
                                      hc_pool(1,10,s),    &
                                      hc_pool(1,11,s),   &
                                      wdurl,          &
                                      nz,                 &
                                      dhail1, dhail2,     &
                                      dhail3, dhail4,     &
                                      dhail5,             &
                                      hc_pool(1,12,s), hc_pool(1,13,s), hc_pool(1,14,s), &
                                      hc_pool(1,15,s), hc_pool(1,16,s), hc_pool(1,17,s), &
                                      hc_pool(1,18,s)     )
            ELSE
              dhail1 = hc_dh(1,s)
              dhail2 = hc_dh(2,s)
              dhail3 = hc_dh(3,s)
              dhail4 = hc_dh(4,s)
              dhail5 = hc_dh(5,s)
            ENDIF
              IF (dhail1 .gt. dh1(i,j)) THEN
                  dh1(i,j) = dhail1
              ENDIF
              IF (dhail2 .gt. dh2(i,j)) THEN
                  dh2(i,j) = dhail2
              ENDIF
              IF (dhail3 .gt. dh3(i,j)) THEN
                  dh3(i,j) = dhail3
              ENDIF
              IF (dhail4 .gt. dh4(i,j)) THEN
                  dh4(i,j) = dhail4
              ENDIF
              IF (dhail5 .gt. dh5(i,j)) THEN
                  dh5(i,j) = dhail5
              ENDIF
          ENDDO
  END SUBROUTINE hc_dev_hail

  SUBROUTINE hc_dev_stats( dh1, dh2, dh3, dh4, dh5, dmean, dmax, dstd, ims, ime, jms, jme, its, ite, jts, jte )
    IMPLICIT NONE
    INTEGER, INTENT(IN) :: ims, ime, jms, jme, its, ite, jts, jte
    REAL, DIMENSION( ims:ime, jms:jme ), INTENT(IN) :: dh1, dh2, dh3, dh4, dh5
    REAL, DIMENSION( ims:ime, jms:jme ), INTENT(INOUT) :: dmean, dmax, dstd
    INTEGER :: i, j
!$acc parallel loop gang vector collapse(2) async(HC_Q)
        DO j = jts, jte !jms, jme
          DO i = its, ite !ims, ime
            !mean
            dmean(i,j)=(dh1(i,j)+&
                 dh2(i,j) +dh3(i,j)+&
                 dh4(i,j) +dh5(i,j))/5.
            !max
            dmax(i,j)=MAX(dh1(i,j),&
                 dh2(i,j), dh3(i,j),&
                 dh4(i,j), dh5(i,j))
            !sample standard deviation
            dstd(i,j) = SQRT( ( &
              (dh1(i,j)-dmean(i,j))**2.+&
              (dh2(i,j)-dmean(i,j))**2.+&
              (dh3(i,j)-dmean(i,j))**2.+&
              (dh4(i,j)-dmean(i,j))**2.+&
              (dh5(i,j)-dmean(i,j))**2.)&
              / 4.0)
          ENDDO
        ENDDO

  END SUBROUTINE hc_dev_stats

  ! v5: consumer-side wait for the queue-HC_Q kernels (no-op when nothing is pending).
  SUBROUTINE hailcast_wait()
    IMPLICIT NONE
    IF ( hc_pending ) THEN
!$acc wait(HC_Q)
       hc_pending = .FALSE.
    ENDIF
  END SUBROUTINE hailcast_wait

!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!
!!!! Hailstone driver, adapted from hailstone subroutine in HAILCAST
!!!!  Inputs:
!!!!    1-d (nz)
!!!!     TCA          temperature (K) 
!!!!     h1d          height above sea level (m) 
!!!!     PA           total pressure (Pa)
!!!!     rho1d        density (kg/m3)
!!!!     RA           vapor mixing ratio (kg/kg)
!!!!     qi1d         cloud ice mixing ratio (kg/kg)
!!!!     qc1d         cloud water mixing ratio (kg/kg)
!!!!     qr1d         rain water mixing ratio (kg/kg)
!!!!     qg1d         graupel mixing ratio (kg/kg)
!!!!     qs1d         snow mixing ratio (kg/kg)
!!!!     VUU          updraft speed at each level (m/s)
!!!!    Float
!!!!     ht         terrain height (m)
!!!!     wdur       duration of any updraft > 10 m/s within 1 surrounding 
!!!!                 gridpoint 
!!!!    Integer
!!!!     nz         number of vertical levels
!!!!
!!!!  Output:
!!!!     dhail      hail diameter in mm 
!!!!                1st-5th rank-ordered hail diameters returned
!!!!
!!!!  13 Aug 2013 .................................Becky Adams-Selin AER
!!!!     adapted from hailstone subroutine in SPC's HAILCAST
!!!!  18 Mar 2014 .................................Becky Adams-Selin AER
!!!!     added variable rime layer density, per Ziegler et al. (1983)
!!!!  4 Jun 2014 ..................................Becky Adams-Selin AER
!!!!     removed initial embryo size dependency on microphysics scheme
!!!!  5 Jun 2014 ..................................Becky Adams-Selin AER
!!!!     used smaller initial embryo sizes
!!!!  25 Jun 2015..................................Becky Adams-Selin AER
!!!!     Significant revamping.  Fixed units bug in HEATBUD that caused
!!!!     hailstone temperature instabilities.  Similar issue fixed in BREAKUP
!!!!     subroutine.  Removed graupel from ice content.  Changed initial
!!!!     embryo size and location to better match literature.  Added
!!!!     enhanced melting when hailstone collides with liquid water
!!!!     in regions above freezing.  Final diameter returned is ice diameter
!!!!     only. Added hailstone temperature averaging over previous timesteps 
!!!!     to decrease initial temperature instability at small embyro diameters.  
!!!!  3 Sep 2015...................................Becky Adams-Selin AER
!!!!    Insert embryos at -13C; interpret pressure and other variables to
!!!!    that exact temperature level.
!!!! 16 Nov 2015...................................Becky Adams-Selin AER
!!!!     Hailstone travels horizontally through updraft instead of being
!!!!     locked in the center.
!!!!  9 Jul 2016...................................Becky Adams-Selin AER
!!!!     Uses an adiabatic liquid cloud water profile generated from
!!!!     the saturation vapor pressure using the model temperature
!!!!     profile.
!!!! 04 Feb 2017...................................Becky Adams-Selin AER
!!!!     Added adaptive time-stepping option.  
!!!!     ***Don't set any higher than 60 seconds***
!!!! 06 May 2017...................................Becky Adams-Selin AER
!!!!     Bug fixes for some memory issues in the adiabatic liquid
!!!!     water profile code.
!!!! 23 Apr 2019...................................Becky Adams-Selin AER
!!!!	 Added check to make sure embryo spends at least some time in 
!!!!     cloud before returning a positive hail diameter.
!!!! 16 Dec 2022...................................Becky Adams-Selin AER
!!!!	 Consolodate a number of bug fixes, including fixing behavior
!!!!     of haildt when tiling is used, and non-SI units errors in 
!!!!     HEATBUD subroutine.
!!!!    
!!!! See Adams-Selin and Ziegler 2016, MWR for further documentation.
!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
  SUBROUTINE hailstone_driver ( TCA, h1d, ht, PA, rho1d,&
                                RA, qi1d,qc1d,qr1d,qs1d,qg1d,   &
                                VUU, wdur,                          &
                                nz,dhail1,dhail2,dhail3,dhail4,     &
                                dhail5,                             &
                                RIA, RWA, VUU_pert,                 &
                                RWA_adiabat, RWA_new, ESVA, RSA     )
!$acc routine seq
    ! Phase 44 HAIL: RIA, RWA, VUU_pert, RWA_adiabat, RWA_new, ESVA, RSA were nz-sized automatic arrays
    ! (per-thread device malloc); they are now caller-provided scratch (hc_pool). Body unchanged.
    IMPLICIT NONE
    INTEGER, INTENT(IN ) :: nz

    REAL, DIMENSION( nz ),             &
         INTENT(IN   ) ::                                  TCA  & ! temperature (K)
                                              ,          rho1d  &
                                              ,            h1d  &
                                              ,             PA  & ! pressure (Pa)
                                              ,             RA  & ! vapor mixing ratio (kg/kg)
                                              ,            VUU  & ! updraft speed (m/s)
                                              , qi1d,qc1d,qr1d  &
                                              , qs1d,qg1d

    REAL, INTENT(IN   ) ::                                  ht  &
                                              ,           wdur
    
    !Output: 1st-5th rank-ordered hail diameters returned
    REAL, INTENT(INOUT) ::                              dhail1 & ! hail diameter (mm);
                                              ,         dhail2 &
                                              ,         dhail3 &
                                              ,         dhail4 &
                                              ,         dhail5
    !Local variables
    REAL ZBAS, TBAS, WBASP     ! height, temp, pressure of cloud base
    REAL RBAS                  ! mix ratio of cloud base
    REAL cwitot                ! total cloud water, ice mix ratio
    INTEGER KBAS               ! k of cloud base
    REAL tk_embryo             ! temperature at which initial embryo is inserted
    REAL ZFZL, TFZL, WFZLP     ! height, temp, pressure of embryo start point
    REAL RFZL                  ! mix ratio of embryo start point
    REAL VUFZL, DENSAFZL       ! updraft speed, density of embryo start point
    INTEGER KFZL               ! k of embryo start point
    INTEGER nofroze            ! keeps track if hailstone has ever been frozen
    INTEGER CLOUDON            ! use to zero out cloud water, ice once past updraft duration
    REAL RTIME                 ! real updraft duration (sec)
    REAL TAU, TAU_1, TAU_2     ! upper time limit of simulation (sec)
    REAL delTAU                ! difference between TAU_2 and TAU_1 (sec)
    REAL g                     ! gravity (m/s)
    REAL r_d                   ! constant
    !hailstone parameters
    REAL*8 DD, D, D_ICE        ! hail diameter (m)
    REAL VT                    ! terminal velocity (m/s)
    REAL V                     ! actual stone velocity (m/s)
    REAL TS                    ! hailstone temperature (K)
    !HAILSTONE temperature differencing
    REAL TSm1, TSm2            ! hailstone temperature at previous 3 timesteps
    ! Phase 44 HAIL: VOLATILE works around an NVHPC 25.9 device-code defect: at -O1/-O2 the GPU build of the time
    ! loop below lets HEATBUD see stale TSm1/TSm2 (the values set at embryo start instead of the end-of-iteration
    ! update), e.g. 2.583 K = 0.4 x 6.4575 K in TS at iteration 2 of embryo 3; -O0 and the host are correct.
    ! VOLATILE changes no arithmetic (host results unchanged; see RESULT.md).
    VOLATILE :: TSm1, TSm2
    REAL FW                    ! fraction of stone that is liquid
    REAL WATER                 ! mass of stone that is liquid
    REAL CRIT                  ! critical water mass allowed on stone surface
    REAL DENSE                 ! hailstone density (kg/m3)
    INTEGER ITYPE              ! wet (2) or dry (1) growth regime
    !1-d column arrays of updraft parameters
    REAL, DIMENSION( nz ), INTENT(INOUT) ::  &
      RIA, &                   ! frozen content mix ratio (kg/kg)
      RWA, &                   ! liquid content mix ratio (kg/kg)
      VUU_pert                 ! perturbed updraft profile (m/s)
    !1-d column arrays of updraft characteristics for adiabatic water profile
    REAL, DIMENSION( nz ), INTENT(INOUT) :: &
      RWA_adiabat, &           ! adiabatic liquid content mixing ratio (kg/kg)
      RWA_new, &
      ESVA, &                  ! saturation vapor pressure
      RSA                      ! saturation mixing ratio
    !in-cloud updraft parameters at location of hailstone
    REAL P                     ! in-cloud pressure (Pa)
    REAL RS                    ! in-cloud saturation mixing ratio 
    REAL RI, RW                ! ice, liquid water mix. ratio (kg/kg)
    REAL XI, XW                ! ice, liquid water content (kg/m3 air)
    REAL PC                    ! in-cloud fraction of frozen water
    REAL TC                    ! in-cloud temperature (K)
    REAL VU                    ! in-cloud updraft speed (m/s)
    REAL VUMAX                 ! in-cloud updraft speed read from WRF (max allowed)
    REAL VUCORE                ! perturbed in-cloud updraft speed
    REAL DENSA                 ! in-cloud updraft density (kg/m3)
    REAL Z                     ! height of hailstone (m)
    REAL DELRW                 ! diff in sat vap. dens. between hail and air (kg/m3)
    REAL, DIMENSION(5) :: dhails     !hail diameters from 5 different embryo size
    !mean sub-cloud layer variables
    REAL TLAYER,RLAYER,PLAYER  ! mean sub-cloud temp, mix ratio, pres
    REAL TSUM,RSUM,PSUM        ! sub-cloud layer T, R, P sums
    REAL LDEPTH                ! layer depth
    !internal function variables
    REAL GM,GM1,GMW,GMI,DGM,DGMW,DGMI,DGMV,DI,ANU,RE,AE
    REAL dum, icefactor, adiabatic_factor
      
    REAL sec, secdel           ! time step, increment in seconds
    INTEGER i, j, k, IFOUT, ind(1)
    LOGICAL mono
    INTEGER kmono


    !secdel = 0.05
    ! Phase 44 HAIL v4: PA strictly decreasing -> INTERPX uses bisection (same I as the linear search)
    mono = .TRUE.
    DO kmono = 1, nz-1
       IF (.NOT. (PA(kmono+1) .LT. PA(kmono))) mono = .FALSE.
    ENDDO
    secdel = 5.0
    g=9.81
    r_d = 287.
    ! Phase 44 HAIL v5: the original reads these locals before any assignment on some embryo-1 paths
    ! (GOTO 400: sec, D; INTERPP/INTERP with IFOUT = 1: WFZLP, ZFZL, RFZL, VUFZL, DENSAFZL, RI, RW; GOTO 100
    ! before the first TERMINL/MASSAGR: VT, GM; NaN RE in MASSAGR: AE). On the host they are stack garbage,
    ! on the GPU whatever the register held, which with the v5 concurrent queue varied run to run
    ! (24 h repeat test). Defined as 0; no path that assigns them first is affected.
    sec = 0.
    D = 0.
    WFZLP = 0.
    ZFZL = 0.
    RFZL = 0.
    VUFZL = 0.
    DENSAFZL = 0.
    RI = 0.
    RW = 0.
    VT = 0.
    GM = 0.
    AE = 0.
            
    !!!!!!!!!!!!!!!! 1. UPDRAFT PROPERTIES !!!!!!!!!!!!!!!!!!!!!!!
    !!!              DEFINE UPDRAFT PROPERTIES                 !!!
    !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!   Upper limit of simulation in seconds
    TAU = 7200.    !simulation ends

    !Set initial updraft strength - you could reduce to simulate the embryo
    ! hovering around the edges of the updraft, as in Heymsfield and Musil (1982)
    DO i=1,nz
       VUU_pert(i) = VUU(i) * 1.
    ENDDO

      
!   Initialize diameters to 0.
    DO i=1,5
       dhails(i) = 0.
    ENDDO

!   Cap updraft lifetime at 2000 sec.
    IF (wdur .GT. 2000) THEN
        RTIME  = 2000.
    ELSE
        RTIME = wdur
    ENDIF

 
    !!!!!!!!!!!!!!!! 2. INITIAL EMBRYO !!!!!!!!!!!!!!!!!!!!!!!!!!!
    !!!       FIND PROPERTIES OF INITIAL EMBRYO LOCATION       !!!
    !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
    !Find the cloud base for end-of-algorithm purposes.
    KBAS=nz
    !KFZL=nz
    DO k=1,nz
         cwitot = qi1d(k) + qc1d(k)
         !No longer include graupel in in-cloud ice amounts
         !RIA(k) = qi1d(k) + qs1d(k) + qg1d(k)
         RIA(k) = qi1d(k) + qs1d(k)
         !RWA(k) = qc1d(k) + qr1d(k)
         RWA(k) = qc1d(k)
         !IF ((RIA(k) .ge. 0.0001) .and. (TCA(k).lt.260.155) .and. &
         !    (k .lt. KFZL)) THEN
         !   KFZL = k
         !ENDIF
         IF ((cwitot .ge. 1.E-12) .and. (k .lt. KBAS)) THEN
            KBAS = k
         ENDIF
    ENDDO
    !QC - our embryo can't start below the cloud base.
    !IF (KFZL .lt. KBAS) THEN
    !   KFZL = KBAS
    !ENDIF

    !Pull heights, etc. of these levels out of 1-d arrays.
    ZBAS = h1d(KBAS)
    TBAS = TCA(KBAS)
    WBASP = PA(KBAS)
    RBAS = RA(KBAS)


    !At coarser resolutions WRF underestimates liquid water aloft.
    !A fairer estimate is of the adiabatic liquid water profile, or 
    !the difference between the saturation mixing ratio at each level
    !and the cloud base water vapor mixing ratio
    DO k=1,nz
        RWA_new(k) = RWA(k)
        IF (k.LT.KBAS) THEN
           RWA_adiabat(k) = 0.
           CYCLE
       ENDIF
       !saturation vapor pressure
       !ESVA(k) = 6.112*exp((2.453E6/461)*(1./273. - 1./TCA(k))) !hPa
       ESVA(k) = 611.2*exp(17.67*(TCA(k)-273.155)/(TCA(k)-29.655)) !Pa
       !saturation vapor mixing ratio
       RSA(k) = 0.62197 * ESVA(k) / (PA(k) - ESVA(k))
       !Up above -31, start converting to ice, entirely by -38
       !(Rosenfeld and Woodley 2000)
       IF (TCA(k).gt.242.155) THEN
           icefactor = 1.
       ELSE IF ((TCA(k).LE.242.155).AND.(TCA(k).GT.235.155)) THEN
           icefactor = (1-(242.155-TCA(k))/7.)
       ELSE
           icefactor = 0.
       ENDIF
       !Don't want any negative liquid water values
       IF (RBAS.GT.RSA(k)) THEN
          RWA_adiabat(k) = (RBAS - RSA(k))*icefactor
       ELSE
          RWA_adiabat(k) = RWA(k)
       ENDIF
       !Remove cloud liquid water outputted at previous lower levels
       ! -- bug fix 170506 -- !
       IF (k.eq.KBAS) THEN
          RWA_new(k) = RWA_adiabat(k)
       ELSE IF ((k.ge.KBAS+1).AND.(RWA_adiabat(k).ge.1.E-12)) THEN
          RWA_new(k) = RWA_adiabat(k)*(h1d(k)-h1d(k-1)) - RWA_new(k-1)
          IF (RWA_new(k).LT.0) RWA_new(k) = 0.
       ENDIF
    ENDDO
    !remove the height factor from RWA_new
    DO k=KBAS+1,nz  !bug fix, ensure index start 1 higher
       RWA_new(k) = RWA_new(k) / (h1d(k)-h1d(k-1))
    ENDDO



    !!!!!!!!!!!!!!!! 3. INITIAL EMBRYO SIZE  !!!!!!!!!!!!!!!!!!!!!
    !!!      SET CONSTANT RANGE OF INITIAL EMBRYO SIZES        !!!
    !!!                     START LOOP                         !!!
    !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
    ! See Adams-Selin and Ziegler 2016 MWR for explanation of why
    ! these sizes were picked.
    !Run each initial embryo size perturbation
    DO i=1,5
      SELECT CASE (i)   
        CASE (1)
        !Initial hail embryo diameter in m, at cloud base
          DD = 5.E-3
          tk_embryo = 265.155  !-8C
        CASE (2)
          DD = 7.5E-3
          tk_embryo = 265.155  !-8C
        CASE (3)  
          DD = 5.E-3
          tk_embryo = 260.155  !-13C
        CASE (4)
          DD = 7.5E-3
          tk_embryo = 260.155  !-13C
        CASE (5)
          tk_embryo = 260.155  !-13C
          DD = 1.E-2
      END SELECT


      RTIME = 2000.
      IF (wdur .LT. RTIME) RTIME = wdur

      TFZL = tk_embryo
      CALL INTERPP(PA, WFZLP, TCA, tk_embryo, IFOUT, nz)
      CALL INTERPX(h1d, ZFZL, WFZLP, IFOUT, PA, nz, mono)
      CALL INTERPX(RA,  RFZL, WFZLP, IFOUT, PA, nz, mono)
      CALL INTERPX(VUU_pert, VUFZL, WFZLP, IFOUT, PA, nz, mono)
      CALL INTERPX(rho1d, DENSAFZL, WFZLP, IFOUT, PA, nz, mono)

      !Check if height of cloud base is above embryo insertion point
      !RAS-20190423-!
      IF (ZFZL < ZBAS-1000) GOTO 400
     

      !Begin hail simulation time (seconds)
      sec = 0.
 

      !!!!!!!!!!!!!!!!!!  4. INITIAL PARAMETERS    !!!!!!!!!!!!!!!!!
      !!!          PUT INITIAL PARAMETERS IN VARIABLES           !!!
      !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
      !Set initial values for parameters at freezing level
      P = WFZLP
      RS = RFZL
      TC = TFZL
      VU = VUFZL  
      Z = ZFZL - ht
      LDEPTH = Z
      DENSA = DENSAFZL

      !Set initial hailstone parameters
      nofroze=1 !Set test for embryo: 0 for never been frozen; 1 frozen
      TS = TC
      TSm1 = TS
      TSm2 = TS      
      D = DD   !hailstone diameter in m
      FW = 0.0
      DENSE = 500.  !kg/m3  
      ITYPE=1.  !Assume starts in dry growth.
      CLOUDON=1  !we'll eventually turn cloud "off" once updraft past time limit

      !Start time loop.
      DO WHILE (sec .lt. TAU)
         sec = sec + secdel
         
         !!!!!!!!!!!!!!!!!!  5. CALCULATE PARAMETERS  !!!!!!!!!!!!!!!!!
         !!!              CALCULATE UPDRAFT PROPERTIES              !!!
         !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
         !Intepolate vertical velocity to our new pressure level
         CALL INTERPX(VUU_pert,VUMAX,P,IFOUT,PA,nz, mono)
         !print *, 'INTERP VU: ', VU, P
         
         !Outside pressure levels?  If so, exit loop
         IF (IFOUT.EQ.1) GOTO 100
                  
         !Sine wave multiplier on updraft strength
         IF (SEC .GT. 0.0 .AND. SEC .LT. RTIME) THEN
            VUCORE = VUMAX * (0.5*SIN((3.14159*SEC)/(RTIME))+0.5)*1.2
            VU = VUCORE      
         ELSEIF (SEC .GE. RTIME) THEN
            VU = 0.0
            CLOUDON = 0
         ENDIF
         
         !Calculate terminal velocity of the hailstone 
         ! (use previous values)
         CALL TERMINL(DENSA,DENSE,D,VT,TC)
         
         !Actual velocity of hailstone (upwards positive)
         V = VU - VT
         
         !Use hydrostatic eq'n to calc height of next level
         P = P - DENSA*g*V*secdel
         Z = Z + V*secdel

         !Interpolate cloud temp, qvapor at new p-level
         CALL INTERPX(TCA,TC,P,IFOUT,PA,nz, mono)
         CALL INTERPX(RA,RS,P,IFOUT,PA,nz, mono)
         
         !New density of in-cloud air
         DENSA=P/(r_d*(1.+0.609*RS/(1.+RS))*TC)
         
         !Interpolate liquid, frozen water mix ratio at new level
         CALL INTERPX(RIA,RI,P,IFOUT,PA,nz, mono)
         CALL INTERPX(RWA_new,RW,P,IFOUT,PA,nz, mono)
         XI = RI * DENSA * CLOUDON
         XW = RW * DENSA * CLOUDON
         IF( (XW+XI).GT.0) THEN
           PC = XI / (XW+XI)
         ELSE
           PC = 1.
         ENDIF
         
          
        ! SATURATION VAPOUR DENSITY DIFFERENCE BETWTEEN STONE AND CLOUD
        CALL VAPORCLOSE(DELRW,PC,TS,TC,ITYPE)
      
        
        !!!!!!!!!!!!!!!!!!  6. STONE'S MASS GROWTH !!!!!!!!!!!!!!!!!!!!
        CALL MASSAGR(D,GM,GM1,GMW,GMI,DGM,DGMW,DGMI,DGMV,DI,ANU,RE,AE,&
                 TC,TS,P,DENSE,DENSA,FW,VT,XW,XI,secdel,ITYPE,DELRW) 


        !!!!!!!!!!!!!!!!!!  7. HEAT BUDGET OF HAILSTONE !!!!!!!!!!!!!!!
        CALL HEATBUD(TS,TSm1,TSm2,FW,TC,VT,DELRW,D,DENSA,GM1,GM,DGM,DGMW,  & 
                     DGMV,DGMI,GMW,GMI,DI,ANU,RE,AE,secdel,ITYPE,P)

 
        !!!!! 8. TEST DIAMETER OF STONE AND HEIGHT ABOVE GROUND !!!!!!!
        !!!  TEST IF DIAMETER OF STONE IS GREATER THAN CRITICAL LIMIT, IF SO  
        !!!  BREAK UP 
        WATER=FW*GM  !KG
        ! CRTICAL MASS CAPABLE OF BEING "SUPPORTED" ON THE STONE'S SURFACE 
        CRIT = 2.0E-4
        IF (WATER.GT.CRIT)THEN
           CALL BREAKUP(DENSE,D,GM,FW,CRIT)
        ENDIF
        
        !!! Has stone reached below cloud base?
        !IF (Z .LE. 0) GOTO 200
        IF (Z .LE. ZBAS) GOTO 200

        !calculate ice-only diameter size
        D_ICE = ( (6*GM*(1.-FW)) / (3.141592654*DENSE) )**0.33333333 

        !Has the stone entirely melted and it's below the freezing level?  
        IF ((D_ICE .LT. 1.E-8) .AND. (TC.GT.273.155)) GOTO 300

        !move values to previous timestep value
        TSm1 = TS
        TSm2 = TSm1
        
      ENDDO  !end cloud lifetime loop

100   CONTINUE !outside pressure levels in model
200   CONTINUE !stone reached surface
300   CONTINUE !stone has entirely melted and is below freezing level

      !!!!!!!!!!!!!!!!!! 9. MELT STONE BELOW CLOUD !!!!!!!!!!!!!!!!!!!!
      !Did the stone shoot out the top of the storm? 
      !Then let's assume it's lost in the murky "outside storm" world.
      IF (P.lt.PA(nz)) THEN
         D=0.0
      !Is the stone entirely water? Then set D=0 and exit.
      ELSE IF(ABS(FW - 1.0).LT.0.001) THEN
         D=0.0
      ELSE IF (Z.GT.0) THEN
         !If still frozen, then use melt routine to melt below cloud
         ! based on mean below-cloud conditions.
        
         !Calculate mean sub-cloud layer conditions
         TSUM = 0.
         RSUM = 0.
         PSUM = 0.
         DO k=1,KBAS
            TSUM = TSUM + TCA(k)
            PSUM = PSUM + PA(k)
            RSUM = RSUM + RA(k)
         ENDDO
         TLAYER = TSUM / KBAS
         PLAYER = PSUM / KBAS
         RLAYER = RSUM / KBAS
         
         !MELT is expecting a hailstone of only ice.  At the surface
         !we're only interested in the actual ice diameter of the hailstone,
         !so let's shed any excess water now.
         D_ICE = ( (6*GM*(1.-FW)) / (3.141592654*DENSE) )**0.33333333 
         D = D_ICE  
         CALL MELT(D,TLAYER,PLAYER,RLAYER,LDEPTH,VT,TS,DENSE)

      ENDIF !end check for melting call
      
      !RAS - 20190423 - !
      400   CONTINUE !Check for if embryo insertion point is below cloud base

      !Require embryo to have stayed aloft for at least some time
      IF (sec.LT.60) D = 0.

      !Check to make sure something hasn't gone horribly wrong
      IF (D.GT.0.254) D = 0.  !just consider missing for now if > 10 in
      
      !assign hail size in mm for output
      dhails(i) = D * 1000

    ENDDO  !end embryo size loop
  
    
    dhail1 = dhails(1)
    dhail2 = dhails(2)
    dhail3 = dhails(3)
    dhail4 = dhails(4)
    dhail5 = dhails(5)
 
  END SUBROUTINE hailstone_driver


  SUBROUTINE hailstone_prep ( TCA, h1d, ht, PA, rho1d,&
                                RA, qi1d,qc1d,qr1d,qs1d,qg1d,   &
                                VUU, wdur,                          &
                                nz,dhail1,dhail2,dhail3,dhail4,     &
                                dhail5,                             &
                                RIA, RWA, VUU_pert,                 &
                                RWA_adiabat, RWA_new, ESVA, RSA, KBASo, ZBASo )
!$acc routine seq
    ! Phase 44 HAIL v3: hailstone_driver up to the embryo loop (generated by gen_v3.py; statements unchanged)
    IMPLICIT NONE
    INTEGER, INTENT(IN ) :: nz

    REAL, DIMENSION( nz ),             &
         INTENT(IN   ) ::                                  TCA  & ! temperature (K)
                                              ,          rho1d  &
                                              ,            h1d  &
                                              ,             PA  & ! pressure (Pa)
                                              ,             RA  & ! vapor mixing ratio (kg/kg)
                                              ,            VUU  & ! updraft speed (m/s)
                                              , qi1d,qc1d,qr1d  &
                                              , qs1d,qg1d

    REAL, INTENT(IN   ) ::                                  ht  &
                                              ,           wdur
    
    !Output: 1st-5th rank-ordered hail diameters returned
    REAL, INTENT(INOUT) ::                              dhail1 & ! hail diameter (mm);
                                              ,         dhail2 &
                                              ,         dhail3 &
                                              ,         dhail4 &
                                              ,         dhail5
    !Local variables
    REAL ZBAS, TBAS, WBASP     ! height, temp, pressure of cloud base
    REAL RBAS                  ! mix ratio of cloud base
    REAL cwitot                ! total cloud water, ice mix ratio
    INTEGER KBAS               ! k of cloud base
    REAL tk_embryo             ! temperature at which initial embryo is inserted
    REAL ZFZL, TFZL, WFZLP     ! height, temp, pressure of embryo start point
    REAL RFZL                  ! mix ratio of embryo start point
    REAL VUFZL, DENSAFZL       ! updraft speed, density of embryo start point
    INTEGER KFZL               ! k of embryo start point
    INTEGER nofroze            ! keeps track if hailstone has ever been frozen
    INTEGER CLOUDON            ! use to zero out cloud water, ice once past updraft duration
    REAL RTIME                 ! real updraft duration (sec)
    REAL TAU, TAU_1, TAU_2     ! upper time limit of simulation (sec)
    REAL delTAU                ! difference between TAU_2 and TAU_1 (sec)
    REAL g                     ! gravity (m/s)
    REAL r_d                   ! constant
    !hailstone parameters
    REAL*8 DD, D, D_ICE        ! hail diameter (m)
    REAL VT                    ! terminal velocity (m/s)
    REAL V                     ! actual stone velocity (m/s)
    REAL TS                    ! hailstone temperature (K)
    !HAILSTONE temperature differencing
    REAL TSm1, TSm2            ! hailstone temperature at previous 3 timesteps
    ! Phase 44 HAIL: VOLATILE works around an NVHPC 25.9 device-code defect: at -O1/-O2 the GPU build of the time
    ! loop below lets HEATBUD see stale TSm1/TSm2 (the values set at embryo start instead of the end-of-iteration
    ! update), e.g. 2.583 K = 0.4 x 6.4575 K in TS at iteration 2 of embryo 3; -O0 and the host are correct.
    ! VOLATILE changes no arithmetic (host results unchanged; see RESULT.md).
    VOLATILE :: TSm1, TSm2
    REAL FW                    ! fraction of stone that is liquid
    REAL WATER                 ! mass of stone that is liquid
    REAL CRIT                  ! critical water mass allowed on stone surface
    REAL DENSE                 ! hailstone density (kg/m3)
    INTEGER ITYPE              ! wet (2) or dry (1) growth regime
    !1-d column arrays of updraft parameters
    REAL, DIMENSION( nz ), INTENT(INOUT) ::  &
      RIA, &                   ! frozen content mix ratio (kg/kg)
      RWA, &                   ! liquid content mix ratio (kg/kg)
      VUU_pert                 ! perturbed updraft profile (m/s)
    !1-d column arrays of updraft characteristics for adiabatic water profile
    REAL, DIMENSION( nz ), INTENT(INOUT) :: &
      RWA_adiabat, &           ! adiabatic liquid content mixing ratio (kg/kg)
      RWA_new, &
      ESVA, &                  ! saturation vapor pressure
      RSA                      ! saturation mixing ratio
    !in-cloud updraft parameters at location of hailstone
    REAL P                     ! in-cloud pressure (Pa)
    REAL RS                    ! in-cloud saturation mixing ratio 
    REAL RI, RW                ! ice, liquid water mix. ratio (kg/kg)
    REAL XI, XW                ! ice, liquid water content (kg/m3 air)
    REAL PC                    ! in-cloud fraction of frozen water
    REAL TC                    ! in-cloud temperature (K)
    REAL VU                    ! in-cloud updraft speed (m/s)
    REAL VUMAX                 ! in-cloud updraft speed read from WRF (max allowed)
    REAL VUCORE                ! perturbed in-cloud updraft speed
    REAL DENSA                 ! in-cloud updraft density (kg/m3)
    REAL Z                     ! height of hailstone (m)
    REAL DELRW                 ! diff in sat vap. dens. between hail and air (kg/m3)
    REAL, DIMENSION(5) :: dhails     !hail diameters from 5 different embryo size
    !mean sub-cloud layer variables
    REAL TLAYER,RLAYER,PLAYER  ! mean sub-cloud temp, mix ratio, pres
    REAL TSUM,RSUM,PSUM        ! sub-cloud layer T, R, P sums
    REAL LDEPTH                ! layer depth
    !internal function variables
    REAL GM,GM1,GMW,GMI,DGM,DGMW,DGMI,DGMV,DI,ANU,RE,AE
    REAL dum, icefactor, adiabatic_factor
      
    REAL sec, secdel           ! time step, increment in seconds
    INTEGER i, j, k, IFOUT, ind(1)


    INTEGER, INTENT(OUT) :: KBASo
    REAL, INTENT(OUT) :: ZBASo

    !secdel = 0.05
    secdel = 5.0
    g=9.81
    r_d = 287.
            
    !!!!!!!!!!!!!!!! 1. UPDRAFT PROPERTIES !!!!!!!!!!!!!!!!!!!!!!!
    !!!              DEFINE UPDRAFT PROPERTIES                 !!!
    !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!   Upper limit of simulation in seconds
    TAU = 7200.    !simulation ends

    !Set initial updraft strength - you could reduce to simulate the embryo
    ! hovering around the edges of the updraft, as in Heymsfield and Musil (1982)
    DO i=1,nz
       VUU_pert(i) = VUU(i) * 1.
    ENDDO

      
!   Initialize diameters to 0.
    DO i=1,5
       dhails(i) = 0.
    ENDDO

!   Cap updraft lifetime at 2000 sec.
    IF (wdur .GT. 2000) THEN
        RTIME  = 2000.
    ELSE
        RTIME = wdur
    ENDIF

 
    !!!!!!!!!!!!!!!! 2. INITIAL EMBRYO !!!!!!!!!!!!!!!!!!!!!!!!!!!
    !!!       FIND PROPERTIES OF INITIAL EMBRYO LOCATION       !!!
    !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
    !Find the cloud base for end-of-algorithm purposes.
    KBAS=nz
    !KFZL=nz
    DO k=1,nz
         cwitot = qi1d(k) + qc1d(k)
         !No longer include graupel in in-cloud ice amounts
         !RIA(k) = qi1d(k) + qs1d(k) + qg1d(k)
         RIA(k) = qi1d(k) + qs1d(k)
         !RWA(k) = qc1d(k) + qr1d(k)
         RWA(k) = qc1d(k)
         !IF ((RIA(k) .ge. 0.0001) .and. (TCA(k).lt.260.155) .and. &
         !    (k .lt. KFZL)) THEN
         !   KFZL = k
         !ENDIF
         IF ((cwitot .ge. 1.E-12) .and. (k .lt. KBAS)) THEN
            KBAS = k
         ENDIF
    ENDDO
    !QC - our embryo can't start below the cloud base.
    !IF (KFZL .lt. KBAS) THEN
    !   KFZL = KBAS
    !ENDIF

    !Pull heights, etc. of these levels out of 1-d arrays.
    ZBAS = h1d(KBAS)
    TBAS = TCA(KBAS)
    WBASP = PA(KBAS)
    RBAS = RA(KBAS)


    !At coarser resolutions WRF underestimates liquid water aloft.
    !A fairer estimate is of the adiabatic liquid water profile, or 
    !the difference between the saturation mixing ratio at each level
    !and the cloud base water vapor mixing ratio
    DO k=1,nz
        RWA_new(k) = RWA(k)
        IF (k.LT.KBAS) THEN
           RWA_adiabat(k) = 0.
           CYCLE
       ENDIF
       !saturation vapor pressure
       !ESVA(k) = 6.112*exp((2.453E6/461)*(1./273. - 1./TCA(k))) !hPa
       ESVA(k) = 611.2*exp(17.67*(TCA(k)-273.155)/(TCA(k)-29.655)) !Pa
       !saturation vapor mixing ratio
       RSA(k) = 0.62197 * ESVA(k) / (PA(k) - ESVA(k))
       !Up above -31, start converting to ice, entirely by -38
       !(Rosenfeld and Woodley 2000)
       IF (TCA(k).gt.242.155) THEN
           icefactor = 1.
       ELSE IF ((TCA(k).LE.242.155).AND.(TCA(k).GT.235.155)) THEN
           icefactor = (1-(242.155-TCA(k))/5.)
       ELSE
           icefactor = 0.
       ENDIF
       !Don't want any negative liquid water values
       IF (RBAS.GT.RSA(k)) THEN
          RWA_adiabat(k) = (RBAS - RSA(k))*icefactor
       ELSE
          RWA_adiabat(k) = RWA(k)
       ENDIF
       !Remove cloud liquid water outputted at previous lower levels
       ! -- bug fix 170506 -- !
       IF (k.eq.KBAS) THEN
          RWA_new(k) = RWA_adiabat(k)
       ELSE IF ((k.ge.KBAS+1).AND.(RWA_adiabat(k).ge.1.E-12)) THEN
          RWA_new(k) = RWA_adiabat(k)*(h1d(k)-h1d(k-1)) - RWA_new(k-1)
          IF (RWA_new(k).LT.0) RWA_new(k) = 0.
       ENDIF
    ENDDO
    !remove the height factor from RWA_new
    DO k=KBAS+1,nz  !bug fix, ensure index start 1 higher
       RWA_new(k) = RWA_new(k) / (h1d(k)-h1d(k-1))
    ENDDO



    KBASo = KBAS
    ZBASo = ZBAS
  END SUBROUTINE hailstone_prep


  SUBROUTINE hailstone_embryo ( TCA, h1d, ht, PA, rho1d,&
                                RA, qi1d,qc1d,qr1d,qs1d,qg1d,   &
                                VUU, wdur,                          &
                                nz,dhail1,dhail2,dhail3,dhail4,     &
                                dhail5,                             &
                                RIA, RWA, VUU_pert,                 &
                                RWA_adiabat, RWA_new, ESVA, RSA, KBASi, ZBASi, ie, dhe, flg )
!$acc routine seq
    ! Phase 44 HAIL v3: embryo ie of hailstone_driver's embryo loop (generated by gen_v3.py; statements unchanged, flag lines added)
    IMPLICIT NONE
    INTEGER, INTENT(IN ) :: nz

    REAL, DIMENSION( nz ),             &
         INTENT(IN   ) ::                                  TCA  & ! temperature (K)
                                              ,          rho1d  &
                                              ,            h1d  &
                                              ,             PA  & ! pressure (Pa)
                                              ,             RA  & ! vapor mixing ratio (kg/kg)
                                              ,            VUU  & ! updraft speed (m/s)
                                              , qi1d,qc1d,qr1d  &
                                              , qs1d,qg1d

    REAL, INTENT(IN   ) ::                                  ht  &
                                              ,           wdur
    
    !Output: 1st-5th rank-ordered hail diameters returned
    REAL, INTENT(INOUT) ::                              dhail1 & ! hail diameter (mm);
                                              ,         dhail2 &
                                              ,         dhail3 &
                                              ,         dhail4 &
                                              ,         dhail5
    !Local variables
    REAL ZBAS, TBAS, WBASP     ! height, temp, pressure of cloud base
    REAL RBAS                  ! mix ratio of cloud base
    REAL cwitot                ! total cloud water, ice mix ratio
    INTEGER KBAS               ! k of cloud base
    REAL tk_embryo             ! temperature at which initial embryo is inserted
    REAL ZFZL, TFZL, WFZLP     ! height, temp, pressure of embryo start point
    REAL RFZL                  ! mix ratio of embryo start point
    REAL VUFZL, DENSAFZL       ! updraft speed, density of embryo start point
    INTEGER KFZL               ! k of embryo start point
    INTEGER nofroze            ! keeps track if hailstone has ever been frozen
    INTEGER CLOUDON            ! use to zero out cloud water, ice once past updraft duration
    REAL RTIME                 ! real updraft duration (sec)
    REAL TAU, TAU_1, TAU_2     ! upper time limit of simulation (sec)
    REAL delTAU                ! difference between TAU_2 and TAU_1 (sec)
    REAL g                     ! gravity (m/s)
    REAL r_d                   ! constant
    !hailstone parameters
    REAL*8 DD, D, D_ICE        ! hail diameter (m)
    REAL VT                    ! terminal velocity (m/s)
    REAL V                     ! actual stone velocity (m/s)
    REAL TS                    ! hailstone temperature (K)
    !HAILSTONE temperature differencing
    REAL TSm1, TSm2            ! hailstone temperature at previous 3 timesteps
    ! Phase 44 HAIL: VOLATILE works around an NVHPC 25.9 device-code defect: at -O1/-O2 the GPU build of the time
    ! loop below lets HEATBUD see stale TSm1/TSm2 (the values set at embryo start instead of the end-of-iteration
    ! update), e.g. 2.583 K = 0.4 x 6.4575 K in TS at iteration 2 of embryo 3; -O0 and the host are correct.
    ! VOLATILE changes no arithmetic (host results unchanged; see RESULT.md).
    VOLATILE :: TSm1, TSm2
    REAL FW                    ! fraction of stone that is liquid
    REAL WATER                 ! mass of stone that is liquid
    REAL CRIT                  ! critical water mass allowed on stone surface
    REAL DENSE                 ! hailstone density (kg/m3)
    INTEGER ITYPE              ! wet (2) or dry (1) growth regime
    !1-d column arrays of updraft parameters
    REAL, DIMENSION( nz ), INTENT(INOUT) ::  &
      RIA, &                   ! frozen content mix ratio (kg/kg)
      RWA, &                   ! liquid content mix ratio (kg/kg)
      VUU_pert                 ! perturbed updraft profile (m/s)
    !1-d column arrays of updraft characteristics for adiabatic water profile
    REAL, DIMENSION( nz ), INTENT(INOUT) :: &
      RWA_adiabat, &           ! adiabatic liquid content mixing ratio (kg/kg)
      RWA_new, &
      ESVA, &                  ! saturation vapor pressure
      RSA                      ! saturation mixing ratio
    !in-cloud updraft parameters at location of hailstone
    REAL P                     ! in-cloud pressure (Pa)
    REAL RS                    ! in-cloud saturation mixing ratio 
    REAL RI, RW                ! ice, liquid water mix. ratio (kg/kg)
    REAL XI, XW                ! ice, liquid water content (kg/m3 air)
    REAL PC                    ! in-cloud fraction of frozen water
    REAL TC                    ! in-cloud temperature (K)
    REAL VU                    ! in-cloud updraft speed (m/s)
    REAL VUMAX                 ! in-cloud updraft speed read from WRF (max allowed)
    REAL VUCORE                ! perturbed in-cloud updraft speed
    REAL DENSA                 ! in-cloud updraft density (kg/m3)
    REAL Z                     ! height of hailstone (m)
    REAL DELRW                 ! diff in sat vap. dens. between hail and air (kg/m3)
    REAL, DIMENSION(5) :: dhails     !hail diameters from 5 different embryo size
    !mean sub-cloud layer variables
    REAL TLAYER,RLAYER,PLAYER  ! mean sub-cloud temp, mix ratio, pres
    REAL TSUM,RSUM,PSUM        ! sub-cloud layer T, R, P sums
    REAL LDEPTH                ! layer depth
    !internal function variables
    REAL GM,GM1,GMW,GMI,DGM,DGMW,DGMI,DGMV,DI,ANU,RE,AE
    REAL dum, icefactor, adiabatic_factor
      
    REAL sec, secdel           ! time step, increment in seconds
    INTEGER i, j, k, IFOUT, ind(1)
    LOGICAL mono
    INTEGER kmono


    INTEGER, INTENT(IN) :: KBASi, ie
    REAL, INTENT(IN) :: ZBASi
    REAL, INTENT(OUT) :: dhe
    INTEGER, INTENT(OUT) :: flg
    INTEGER flag_l
    LOGICAL riset, rwset, vtset

    ! Phase 44 HAIL v4: PA strictly decreasing -> INTERPX uses bisection (same I as the linear search)
    mono = .TRUE.
    DO kmono = 1, nz-1
       IF (.NOT. (PA(kmono+1) .LT. PA(kmono))) mono = .FALSE.
    ENDDO
    secdel = 5.0
    g=9.81
    r_d = 287.
    TAU = 7200.    !simulation ends
    KBAS = KBASi
    ZBAS = ZBASi
    flag_l = 0
    riset = .FALSE.
    rwset = .FALSE.
    vtset = .FALSE.
    i = ie
      SELECT CASE (i)   
        CASE (1)
        !Initial hail embryo diameter in m, at cloud base
          DD = 5.E-3
          tk_embryo = 265.155  !-8C
        CASE (2)
          DD = 7.5E-3
          tk_embryo = 265.155  !-8C
        CASE (3)  
          DD = 5.E-3
          tk_embryo = 260.155  !-13C
        CASE (4)
          DD = 7.5E-3
          tk_embryo = 260.155  !-13C
        CASE (5)
          tk_embryo = 260.155  !-13C
          DD = 1.E-2
      END SELECT


      RTIME = 2000.
      IF (wdur .LT. RTIME) RTIME = wdur

      TFZL = tk_embryo
      CALL INTERPP(PA, WFZLP, TCA, tk_embryo, IFOUT, nz)
      IF (IFOUT.EQ.1) flag_l = 1
      CALL INTERPX(h1d, ZFZL, WFZLP, IFOUT, PA, nz, mono)
      IF (IFOUT.EQ.1) flag_l = 1
      CALL INTERPX(RA,  RFZL, WFZLP, IFOUT, PA, nz, mono)
      IF (IFOUT.EQ.1) flag_l = 1
      CALL INTERPX(VUU_pert, VUFZL, WFZLP, IFOUT, PA, nz, mono)
      IF (IFOUT.EQ.1) flag_l = 1
      CALL INTERPX(rho1d, DENSAFZL, WFZLP, IFOUT, PA, nz, mono)
      IF (IFOUT.EQ.1) flag_l = 1

      !Check if height of cloud base is above embryo insertion point
      !RAS-20190423-!
      IF (ZFZL < ZBAS-1000) flag_l = 1
      IF (ZFZL < ZBAS-1000) GOTO 400
     

      !Begin hail simulation time (seconds)
      sec = 0.
 

      !!!!!!!!!!!!!!!!!!  4. INITIAL PARAMETERS    !!!!!!!!!!!!!!!!!
      !!!          PUT INITIAL PARAMETERS IN VARIABLES           !!!
      !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
      !Set initial values for parameters at freezing level
      P = WFZLP
      RS = RFZL
      TC = TFZL
      VU = VUFZL  
      Z = ZFZL - ht
      LDEPTH = Z
      DENSA = DENSAFZL

      !Set initial hailstone parameters
      nofroze=1 !Set test for embryo: 0 for never been frozen; 1 frozen
      TS = TC
      TSm1 = TS
      TSm2 = TS      
      D = DD   !hailstone diameter in m
      FW = 0.0
      DENSE = 500.  !kg/m3  
      ITYPE=1.  !Assume starts in dry growth.
      CLOUDON=1  !we'll eventually turn cloud "off" once updraft past time limit

      !Start time loop.
      DO WHILE (sec .lt. TAU)
         sec = sec + secdel
         
         !!!!!!!!!!!!!!!!!!  5. CALCULATE PARAMETERS  !!!!!!!!!!!!!!!!!
         !!!              CALCULATE UPDRAFT PROPERTIES              !!!
         !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
         !Intepolate vertical velocity to our new pressure level
         CALL INTERPX(VUU_pert,VUMAX,P,IFOUT,PA,nz, mono)
         !print *, 'INTERP VU: ', VU, P
         
         !Outside pressure levels?  If so, exit loop
         IF ((IFOUT.EQ.1) .AND. (.NOT. vtset)) flag_l = 1
         IF (IFOUT.EQ.1) GOTO 100
                  
         !Sine wave multiplier on updraft strength
         IF (SEC .GT. 0.0 .AND. SEC .LT. RTIME) THEN
            VUCORE = VUMAX * (0.5*SIN((3.14159*SEC)/(RTIME))+0.5)*1.2
            VU = VUCORE      
         ELSEIF (SEC .GE. RTIME) THEN
            VU = 0.0
            CLOUDON = 0
         ENDIF
         
         !Calculate terminal velocity of the hailstone 
         ! (use previous values)
         CALL TERMINL(DENSA,DENSE,D,VT,TC)
         vtset = .TRUE.
         
         !Actual velocity of hailstone (upwards positive)
         V = VU - VT
         
         !Use hydrostatic eq'n to calc height of next level
         P = P - DENSA*g*V*secdel
         Z = Z + V*secdel

         !Interpolate cloud temp, qvapor at new p-level
         CALL INTERPX(TCA,TC,P,IFOUT,PA,nz, mono)
         CALL INTERPX(RA,RS,P,IFOUT,PA,nz, mono)
         
         !New density of in-cloud air
         DENSA=P/(r_d*(1.+0.609*RS/(1.+RS))*TC)
         
         !Interpolate liquid, frozen water mix ratio at new level
         CALL INTERPX(RIA,RI,P,IFOUT,PA,nz, mono)
         IF ((IFOUT.EQ.1) .AND. (.NOT. riset)) flag_l = 1
         IF (IFOUT.EQ.0) riset = .TRUE.
         CALL INTERPX(RWA_new,RW,P,IFOUT,PA,nz, mono)
         IF ((IFOUT.EQ.1) .AND. (.NOT. rwset)) flag_l = 1
         IF (IFOUT.EQ.0) rwset = .TRUE.
         XI = RI * DENSA * CLOUDON
         XW = RW * DENSA * CLOUDON
         IF( (XW+XI).GT.0) THEN
           PC = XI / (XW+XI)
         ELSE
           PC = 1.
         ENDIF
         
          
        ! SATURATION VAPOUR DENSITY DIFFERENCE BETWTEEN STONE AND CLOUD
        CALL VAPORCLOSE(DELRW,PC,TS,TC,ITYPE)
      
        
        !!!!!!!!!!!!!!!!!!  6. STONE'S MASS GROWTH !!!!!!!!!!!!!!!!!!!!
        CALL MASSAGR(D,GM,GM1,GMW,GMI,DGM,DGMW,DGMI,DGMV,DI,ANU,RE,AE,&
                 TC,TS,P,DENSE,DENSA,FW,VT,XW,XI,secdel,ITYPE,DELRW) 
        IF (.NOT. (RE .EQ. RE)) flag_l = 1


        !!!!!!!!!!!!!!!!!!  7. HEAT BUDGET OF HAILSTONE !!!!!!!!!!!!!!!
        CALL HEATBUD(TS,TSm1,TSm2,FW,TC,VT,DELRW,D,DENSA,GM1,GM,DGM,DGMW,  & 
                     DGMV,DGMI,GMW,GMI,DI,ANU,RE,AE,secdel,ITYPE,P)

 
        !!!!! 8. TEST DIAMETER OF STONE AND HEIGHT ABOVE GROUND !!!!!!!
        !!!  TEST IF DIAMETER OF STONE IS GREATER THAN CRITICAL LIMIT, IF SO  
        !!!  BREAK UP 
        WATER=FW*GM  !KG
        ! CRTICAL MASS CAPABLE OF BEING "SUPPORTED" ON THE STONE'S SURFACE 
        CRIT = 2.0E-4
        IF (WATER.GT.CRIT)THEN
           CALL BREAKUP(DENSE,D,GM,FW,CRIT)
        ENDIF
        
        !!! Has stone reached below cloud base?
        !IF (Z .LE. 0) GOTO 200
        IF (Z .LE. ZBAS) GOTO 200

        !calculate ice-only diameter size
        D_ICE = ( (6*GM*(1.-FW)) / (3.141592654*DENSE) )**0.33333333 

        !Has the stone entirely melted and it's below the freezing level?  
        IF ((D_ICE .LT. 1.E-8) .AND. (TC.GT.273.155)) GOTO 300

        !move values to previous timestep value
        TSm1 = TS
        TSm2 = TSm1
        
      ENDDO  !end cloud lifetime loop

100   CONTINUE !outside pressure levels in model
200   CONTINUE !stone reached surface
300   CONTINUE !stone has entirely melted and is below freezing level

      !!!!!!!!!!!!!!!!!! 9. MELT STONE BELOW CLOUD !!!!!!!!!!!!!!!!!!!!
      !Did the stone shoot out the top of the storm? 
      !Then let's assume it's lost in the murky "outside storm" world.
      IF (P.lt.PA(nz)) THEN
         D=0.0
      !Is the stone entirely water? Then set D=0 and exit.
      ELSE IF(ABS(FW - 1.0).LT.0.001) THEN
         D=0.0
      ELSE IF (Z.GT.0) THEN
         !If still frozen, then use melt routine to melt below cloud
         ! based on mean below-cloud conditions.
        
         !Calculate mean sub-cloud layer conditions
         TSUM = 0.
         RSUM = 0.
         PSUM = 0.
         DO k=1,KBAS
            TSUM = TSUM + TCA(k)
            PSUM = PSUM + PA(k)
            RSUM = RSUM + RA(k)
         ENDDO
         TLAYER = TSUM / KBAS
         PLAYER = PSUM / KBAS
         RLAYER = RSUM / KBAS
         
         !MELT is expecting a hailstone of only ice.  At the surface
         !we're only interested in the actual ice diameter of the hailstone,
         !so let's shed any excess water now.
         D_ICE = ( (6*GM*(1.-FW)) / (3.141592654*DENSE) )**0.33333333 
         D = D_ICE  
         CALL MELT(D,TLAYER,PLAYER,RLAYER,LDEPTH,VT,TS,DENSE)

      ENDIF !end check for melting call
      
      !RAS - 20190423 - !
      400   CONTINUE !Check for if embryo insertion point is below cloud base

      !Require embryo to have stayed aloft for at least some time
      IF (sec.LT.60) D = 0.

      !Check to make sure something hasn't gone horribly wrong
      IF (D.GT.0.254) D = 0.  !just consider missing for now if > 10 in
      
      !assign hail size in mm for output
      dhails(i) = D * 1000

    dhe = dhails(i)
    flg = flag_l
  END SUBROUTINE hailstone_embryo


  SUBROUTINE INTERPP(PA,PVAL,TA,TVAL,IFOUT,ITEL)
!$acc routine seq
  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
  !!!!
  !!!! INTERP: to linearly interpolate value of pval at temperature tval
  !!!!   between two levels of pressure array pa and temperatures ta
  !!!!
  !!!! INPUT: PA    1D array of pressure, to be interpolated
  !!!!        TA    1D array of temperature
  !!!!        TVAL  temperature value at which we want to calculate pressure
  !!!!        IFOUT set to 0 if TVAL outside range of TA
  !!!!        ITEL  number of vertical levels
  !!!! OUTPUT: PVAL interpolated pressure variable at temperature tval
  !!!!
  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
      IMPLICIT NONE
      
      REAL PVAL, TVAL
      REAL, DIMENSION( ITEL) :: TA, PA
      INTEGER ITEL, IFOUT
      !local variables
      INTEGER I
      REAL FRACT
      
      IFOUT=1
      
      DO I=1,ITEL-1
         IF ( (TVAL .LT. TA(I) .AND. TVAL .GE. TA(I+1)) .or.  &   ! dT/dz < 0
              (TVAL .GT. TA(I) .AND. TVAL .LE. TA(I+1)) ) THEN    ! dT/dz > 0

            FRACT = (TA(I) - TVAL) / (TA(I) - TA(I+1))
            !.... compute the pressure value pval at temperature tval
            PVAL = ((1.0 - FRACT) * PA(I)) + (FRACT * PA(I+1))
          
            !End loop
            IFOUT=0
            EXIT
         ENDIF
      ENDDO
      
  END SUBROUTINE INTERPP



  SUBROUTINE INTERP(AA,A,P,IFOUT,PA,ITEL)
!$acc routine seq
  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
  !!!!
  !!!! INTERP: to linearly interpolate values of A at level P
  !!!!   between two levels of AA (at levels PA)
  !!!!
  !!!! INPUT: AA    1D array of variable
  !!!!        PA    1D array of pressure
  !!!!        P     new pressure level we want to calculate A at
  !!!!        IFOUT set to 0 if P outside range of PA
  !!!!        ITEL  number of vertical levels
  !!!! OUTPUT: A    variable at pressure level P
  !!!!
  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
      IMPLICIT NONE
      
      REAL A, P
      REAL, DIMENSION( ITEL) :: AA, PA
      INTEGER ITEL, IFOUT
      !local variables
      INTEGER I
      REAL PDIFF, VDIFF, RDIFF, VERH, ADIFF
      
      IFOUT=1
      
      DO I=1,ITEL-1
        IF (P.LE.PA(I) .AND. P.GT.PA(I+1)) THEN
          !Calculate ratio between vdiff and pdiff
          PDIFF = PA(I)-PA(I+1)
          VDIFF = PA(I)-P
          VERH = VDIFF/PDIFF     
          
          !Calculate the difference between the 2 A values
          RDIFF = AA(I+1) - AA(I)
          
          !Calculate new value
          A = AA(I) + RDIFF*VERH
          
          !End loop
          IFOUT=0
          EXIT
        ENDIF
      ENDDO
      
  END SUBROUTINE INTERP


  SUBROUTINE INTERPX(AA,A,P,IFOUT,PA,ITEL,MONO)
!$acc routine seq
  ! Phase 44 HAIL v4: INTERPB (bisection) when PA is strictly decreasing (MONO), else the original INTERP.
      IMPLICIT NONE
      REAL A, P
      REAL, DIMENSION( ITEL) :: AA, PA
      INTEGER ITEL, IFOUT
      LOGICAL MONO
      IF (MONO) THEN
         CALL INTERPB(AA,A,P,IFOUT,PA,ITEL)
      ELSE
         CALL INTERP(AA,A,P,IFOUT,PA,ITEL)
      ENDIF
  END SUBROUTINE INTERPX


  SUBROUTINE INTERPB(AA,A,P,IFOUT,PA,ITEL)
!$acc routine seq
  ! Phase 44 HAIL v4: INTERP for strictly decreasing PA. Bisection keeps P.LE.PA(LO) and P.GT.PA(HI) and ends with
  ! HI = LO+1, the only I with P.LE.PA(I) .AND. P.GT.PA(I+1); no such I (P outside (PA(ITEL), PA(1)] or NaN) ->
  ! IFOUT=1 and A unchanged, as INTERP. A is computed by INTERP's statements.
      IMPLICIT NONE
      REAL A, P
      REAL, DIMENSION( ITEL) :: AA, PA
      INTEGER ITEL, IFOUT
      !local variables
      INTEGER I, LO, HI, MID
      REAL PDIFF, VDIFF, RDIFF, VERH, ADIFF

      IFOUT=1
      IF (.NOT. (P.LE.PA(1) .AND. P.GT.PA(ITEL))) RETURN
      LO = 1
      HI = ITEL
      DO WHILE (HI - LO .GT. 1)
         MID = (LO + HI) / 2
         IF (P.LE.PA(MID)) THEN
            LO = MID
         ELSE
            HI = MID
         ENDIF
      ENDDO
      I = LO

          !Calculate ratio between vdiff and pdiff
          PDIFF = PA(I)-PA(I+1)
          VDIFF = PA(I)-P
          VERH = VDIFF/PDIFF     
          
          !Calculate the difference between the 2 A values
          RDIFF = AA(I+1) - AA(I)
          
          !Calculate new value
          A = AA(I) + RDIFF*VERH
          
          !End loop
          IFOUT=0

  END SUBROUTINE INTERPB
      

  SUBROUTINE TERMINL(DENSA,DENSE,D,VT,TC)
!$acc routine seq
  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
  !!!!
  !!!! INTERP: Calculate terminal velocity of the hailstone
  !!!!
  !!!! INPUT: DENSA  density of updraft air (kg/m3)
  !!!!        DENSE  density of hailstone
  !!!!        D      diameter of hailstone (m)
  !!!!        TC     updraft temperature (K)
  !!!! OUTPUT:VT     hailstone terminal velocity (m/s)
  !!!!
  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
      IMPLICIT NONE
      
      REAL*8 D
      REAL DENSA, DENSE, TC, VT
      REAL GMASS, GX, RE, W, Y
      REAL, PARAMETER :: PI = 3.141592654, G = 9.78956
      REAL ANU
      
      !Mass of stone in kg
      GMASS = (DENSE * PI * (D**3.)) / 6.
      
      !Dynamic viscosity
      ANU = (0.00001718)*(273.155+120.)/(TC+120.)*(TC/273.155)**(1.5)
      
      !CALC THE BEST NUMBER, X AND REYNOLDS NUMBER, RE 
      GX=(8.0*GMASS*G*DENSA)/(PI*(ANU*ANU))
      RE=(GX/0.6)**0.5

      !SELECT APPROPRIATE EQUATIONS FOR TERMINAL VELOCITY DEPENDING ON 
      !THE BEST NUMBER.  Follows RH87 pg. 2762, but fixes an error in their (B1).
      IF (GX.LT.550) THEN
        W=LOG10(GX)
        Y= -1.7095 + 1.33438*W - 0.11591*(W**2.0)      
        RE=10**Y
        VT=ANU*RE/(D*DENSA)
      ELSE IF (GX.GE.550.AND.GX.LT.1800) THEN
        W=LOG10(GX)
        Y= -1.81391 + 1.34671*W - 0.12427*(W**2.0) + 0.0063*(W**3.0)
        RE=10**Y
        VT=ANU*RE/(D*DENSA)
      ELSE IF (GX.GE.1800.AND.GX.LT.3.45E08) THEN
        RE=0.4487*(GX**0.5536)
        VT=ANU*RE/(D*DENSA)
      ELSE 
        RE=(GX/0.6)**0.5
        VT=ANU*RE/(D*DENSA)
      ENDIF
      
  END SUBROUTINE TERMINL   

   
   
  SUBROUTINE VAPORCLOSE(DELRW,PC,TS,TC,ITYPE)
!$acc routine seq
  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
  !!!  VAPORCLOSE: CALC THE DIFFERENCE IN SATURATION VAPOUR DENSITY 
  !!!  BETWEEN THAT OVER THE HAILSTONE'S SURFACE AND THE IN-CLOUD 
  !!!  AIR, DEPENDS ON THE WATER/ICE RATIO OF THE UPDRAFT, 
  !!!  AND IF THE STONE IS IN WET OR DRY GROWTH REGIME
  !!!
  !!!  INPUT:  PC    fraction of updraft water that is frozen
  !!!          TS    temperature of hailstone (K)
  !!!          TC    temperature of updraft air (K)
  !!!          ITYPE wet (2) or dry (1) growth regime
  !!!  OUTPUT: DELRW difference in sat vap. dens. between hail and air
  !!!          (kg/m3)
  !!!
  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!

      IMPLICIT NONE
      REAL DELRW, PC, TS, TC
      INTEGER ITYPE
      !local variables
      REAL RV, ALV, ALS, RATIO
      REAL ESAT, RHOKOR, ESATW, RHOOMGW, ESATI, RHOOMGI, RHOOMG
      ! Phase 44 HAIL: was DATA RV/461.48/,ALV/2500000./,ALS/2836050./ (implicit SAVE; same values)
      RV = 461.48
      ALV = 2500000.
      ALS = 2836050.

      !!!  FOR HAILSTONE:  FIRST TEST IF STONE IS IN WET OR DRY GROWTH
      RATIO = 1./273.155
      IF(ITYPE.EQ.2) THEN !!WET GROWTH
        ESAT=611.*EXP(ALV/RV*(RATIO-1./TS))
      ELSE  !!DRY GROWTH
        ESAT=611.*EXP(ALS/RV*(RATIO-1./TS))
      ENDIF
      RHOKOR=ESAT/(RV*TS)
      
      !!!  NOW FOR THE AMBIENT/IN-CLOUD CONDITIONS 
      ESATW=611.*EXP(ALV/RV*(RATIO-1./TC))
      RHOOMGW=ESATW/(RV*TC)
      ESATI=611.*EXP(ALS/RV*(RATIO-1./TC))
      RHOOMGI=ESATI/(RV*TC)
      !RHOOMG=PC*(RHOOMGI-RHOOMGW)+RHOOMGW
      RHOOMG = RHOOMGI  !done as in hailtraj.f

      !!!  CALC THE DIFFERENCE(KG/M3): <0 FOR CONDENSATION, 
      !!!  >0 FOR EVAPORATION
      DELRW=(RHOKOR-RHOOMG) 

  END SUBROUTINE VAPORCLOSE
     
      

  SUBROUTINE MASSAGR(D,GM,GM1,GMW,GMI,DGM,DGMW,DGMI,DGMV,DI,ANU,RE,AE,& 
                 TC,TS,P,DENSE,DENSA,FW,VT,XW,XI,SEKDEL,ITYPE,DELRW) 
!$acc routine seq
  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
  !!! CALC THE STONE'S INCREASE IN MASS 
  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
            
      IMPLICIT NONE
      REAL*8 D
      REAL GM,GM1,GMW,GMI,DGM,DGMW,DGMI,DI,ANU,RE,AE,  &
                 TC,TS,P,DENSE,DENSA,FW,VT,XW,XI,SEKDEL,DELRW
      INTEGER ITYPE 
      !local variables
      REAL PI, D0, GMW2, GMI2, EW, EI,DGMV
      REAL DENSEL, DENSELI, DENSELW 
      REAL DC !MEAN CLOUD DROPLET DIAMETER (MICRONS, 1E-6M)
      REAL VOLL, VOLT !VOLUME OF NEW LAYER, TOTAL (M3)
      REAL VOL1, DGMW_NOSOAK, SOAK, SOAKM
      REAL DENSAC, E, AFACTOR, NS, TSCELSIUS, VIMP, W
      PI=3.141592654

      !!!  CALCULATE THE DIFFUSIVITY DI (m2/s)
      D0=0.226*1.E-4  ! change to m2/s, not cm2/s
      DI=D0*(TC/273.155)**1.81*(100000./P)
  
      !!!  COLLECTION EFFICIENCY FOR WATER AND ICE 
      !EW=1.0      
      !!!!   IF TS WARMER THAN -5C THEN ACCRETE ALL THE ICE (EI=1.0) 
      !!!!   OTHERWISE EI=0.21      
      !IF(TS.GE.268.15)THEN
      !  EI=1.00
      !ELSE
      !  EI=0.21
      !ENDIF

      !!!  COLLECTION EFFICIENCY FOR WATER AND ICE 
      EW=1.0      
      !!!  Linear function for ice accretion efficiency
      IF (TC .GE. 273.155) THEN
         EI=1.00
      ELSE IF (TC.GE.233.155) THEN
         EI= 1.0 - ( (273.155 - TS) / 40. )
      ELSE  !cooler than -40C
         EI = 0.0
      ENDIF

      !!!  CALCULATE THE VENTILATION COEFFICIENT - NEEDED FOR GROWTH FROM VAPOR
      !The coefficients in the ventilation coefficient equations have been 
      !experimentally derived, and are expecting cal-C-g units.  Do some conversions.
      DENSAC = DENSA * (1.E3) * (1.E-6)
      !dynamic viscosity 
      ANU=1.717E-5*(393.0/(TC+120.0))*(TC/273.155)**1.5  !RAS units fix to agree with Roger and Yau ps. 102
      !!!  CALCULATE THE REYNOLDS NUMBER - unitless
      RE=D*VT*DENSAC/ANU   
      E=(0.60)**(0.333333333)*(RE**0.50) !ventilation coefficient vapor (fv)
      !!!   SELECT APPROPRIATE VALUES OF AE ACCORDING TO RE
      IF(RE.LT.6000.0)THEN
         AE=0.78+0.308*E
      ELSEIF(RE.GE.6000.0.AND.RE.LT.20000.0)THEN
         !RAS 190713
         AE=0.5*0.76*E !bug fix to match RasmussenHeymsfield1987
      ELSEIF(RE.GE.20000.0) THEN
         AE = 0.5*(0.57+9.0E-6*RE)*E !bug fix to match RasmussenHeymsfield1987
      ENDIF


      !!!  CALC HAILSTONE'S MASS (GM), MASS OF WATER (GMW) AND THE  
      !!!  MASS OF ICE IN THE STONE (GMI)
      GM=PI/6.*(D**3.)*DENSE
      GMW=FW*GM
      GMI=GM-GMW
  
      !!!  STORE THE MASS
      GM1=GM
      
      !!! NEW MASS GROWTH CALCULATIONS WITH VARIABLE RIME 
      !!! LAYER DENSITY BASED ON ZIEGLER ET AL. (1983)
      
      !!! CALCULATE INCREASE IN MASS DUE INTERCEPTED CLD WATER, USE
      !!! ORIGINAL DIAMETER
      GMW2=GMW+SEKDEL*(PI/4.*D**2.*VT*XW*EW)
      DGMW=GMW2-GMW 
      GMW=GMW2

      !!!  CALCULATE THE INCREASE IN MASS DUE INTERCEPTED CLOUD ICE
      GMI2=GMI+SEKDEL*(PI/4.*D**2.*VT*XI*EI)
      DGMI=GMI2-GMI 
      GMI=GMI2
  
      !!! CALCULATE INCREASE IN MASS DUE TO SUBLIMATION/CONDENSATION OF 
      !!! WATER VAPOR
      DGMV = SEKDEL*2*PI*D*AE*DI*DELRW
      IF (DGMV .LT. 0) DGMV=0

      !!!  CALCULATE THE TOTAL MASS CHANGE 
      DGM=DGMW+DGMI+DGMV
      !Dummy arguments in the event of no water, vapor, or ice growth
      DENSELW = 900.
      DENSELI = 700.
      !!! CALCULATE DENSITY OF NEW LAYER, DEPENDS ON FW AND ITYPE
      IF (ITYPE.EQ.1) THEN !DRY GROWTH
          !If hailstone encountered supercooled water, calculate new layer density 
          ! using Macklin form
          IF ((DGMW.GT.0).OR.(DGMV.GT.0)) THEN
             !MEAN CLOUD DROPLET RADIUS, ASSUME CLOUD DROPLET CONC OF 3E8 M-3 (300 CM-3)
             DC = (0.74*XW / (3.14159*1000.*3.E8))**0.33333333 * 1.E6 !MICRONS
             !!! FIND THE STOKES NUMBER  (rasmussen heymsfield 1985)
             NS = 2*VT*100.*(DC*1.E-4)**2. / (9*ANU*D*50)  !need hail radius in cm
             !!! FIND IMPACT VELOCITY (rasmussen heymsfield 1985)
             !W = LOG10(NS) - bug fix 20221216 - RAS !
             IF (NS.LT.0.1)THEN
                W=-1.
             ELSE
                W = LOG10(NS)
             ENDIF
             IF (RE.GT.200) THEN
                IF (NS.LT.0.1) THEN
                   VIMP = 0.0
                ELSEIF ((NS.GE.0.1).AND.(NS.LE.10)) THEN
                   VIMP = (0.356 + 0.4738*W - 0.1233*W**2. &
                           -0.1618*W**3. + 0.0807*W**4.)*VT
                ELSEIF (NS.GT.10) THEN
                   VIMP = 0.63*VT
                ENDIF
             ELSEIF ((RE.GT.65).AND.(RE.LE.200)) THEN
                IF (NS.LT.0.1) THEN
                   VIMP = 0.0
                ELSEIF ((NS.GE.0.1).AND.(NS.LE.10)) THEN
                   VIMP = (0.3272 + 0.4907*W - 0.09452*W**2. &
                           -0.1906*W**3. + 0.07105*W**4.)*VT
                ELSEIF (NS.GT.10) THEN
                   VIMP = 0.61*VT
                ENDIF
             ELSEIF ((RE.GT.20).AND.(RE.LE.65)) THEN
                IF (NS.LT.0.1) THEN
                   VIMP = 0.0
                ELSEIF ((NS.GE.0.1).AND.(NS.LE.10)) THEN
                   VIMP = (0.2927 + 0.5085*W - 0.03453*W**2. &
                           -0.2184*W**3. + 0.03595*W**4.)*VT
                ELSEIF (NS.GT.10) THEN
                   VIMP = 0.59*VT
                ENDIF
             ELSEIF (RE.LE.20) THEN
                IF (NS.LT.0.4) THEN
                   VIMP = 0.0
                ELSEIF ((NS.GE.0.4).AND.(NS.LE.10)) THEN
                   VIMP = (0.1701 + 0.7246*W + 0.2257*W**2. &
                           -1.13*W**3. + 0.5756*W**4.)*VT
                ELSEIF (NS.GT.10) THEN
                   VIMP = 0.57*VT
                ENDIF
             ENDIF
              
             !RIME LAYER DENSITY, HEYMSFIELD AND PFLAUM 1985 FORM
             TSCELSIUS = TS - 273.16 
             AFACTOR = -DC*VIMP/TSCELSIUS
             IF ((TSCELSIUS.LE.-5.).OR.(AFACTOR.GE.-1.60)) THEN
                 DENSELW = 0.30*(AFACTOR)**0.44
             ELSE
                 DENSELW = EXP(-0.03115 - 1.7030*AFACTOR + &
                               0.9116*AFACTOR**2. - 0.1224*AFACTOR**3.)
             ENDIF

             DENSELW = DENSELW * 1000. !KG M-3
             !BOUND POSSIBLE DENSITIES
             IF (DENSELW.LT.100) DENSELW=100
             IF (DENSELW.GT.900) DENSELW=900
             !WRITE(12,*) 'MASSAGR, PFLAUM, MACKLIN: ', DENSELW, &
             !             MACKLIN_DENSELW
          ENDIF
          IF (DGMI.GT.0) THEN
             !Ice collection main source of growth, so set new density layer
             DENSELI = 700.
          ENDIF
          
          !All liquid water contributes to growth, none is soaked into center.
          DGMW_NOSOAK = DGMW  !All liquid water contributes to growth,
                              ! none of it is soaked into center.

      ELSE !WET GROWTH
          !Collected liquid water can soak into the stone before freezing,
          ! increasing mass and density but leaving volume constant.
          !Volume of current drop, before growth 
          VOL1 = GM/DENSE
          !Difference b/w mass of stone if density is 900 kg/m3, and
          ! current mass
          SOAK = 900*VOL1 - GM
          !Liquid mass available
          SOAKM = DGMW
          !Soak up as much liquid as we can, up to a density of 900 kg/m3
          IF (SOAKM.GT.SOAK) SOAKM=SOAK
          GM = GM+SOAKM  !Mass of current drop, plus soaking
          !New density of current drop, including soaking but before growth
          DENSE = GM/VOL1 
          !Mass increment of liquid water growth that doesn't
          ! include the liquid water we just soaked into the stone.
          DGMW_NOSOAK = DGMW - SOAKM
          
          !Whatever growth does occur has high density
          DENSELW = 900.  !KG M-3
          DENSELI = 900.
         
      ENDIF

      !!!VOLUME OF NEW LAYER
      !VOLL = (DGM) / DENSEL
      !VOLL = (DGMI+DGMV+DGMW_NOSOAK) / DENSEL
      !VOLL = (DGMI) / DENSELI + (DGMW_NOSOAK+DGMV) / DENSELW
      IF (DGMI.LE.0) THEN
         VOLL = (DGMW_NOSOAK+DGMV) / DENSELW
      ELSE IF (DGMW.LE.0) THEN
         VOLL = (DGMI) / DENSELI
      ELSE
         VOLL = (DGMI) / DENSELI + (DGMW_NOSOAK+DGMV) / DENSELW
      ENDIF

      !!!NEW TOTAL VOLUME, DENSITY, DIAMETER
      VOLT = VOLL + GM/DENSE
      !DENSE = (GM+DGM) / VOLT
      DENSE = (GM+DGMI+DGMV+DGMW_NOSOAK) / VOLT
      !D=D+SEKDEL*0.5*VT/DENSE*(XW*EW+XI*EI)      
      GM = GM+DGMI+DGMW_NOSOAK+DGMV
      D = ( (6*GM) / (PI*DENSE) )**0.33333333 

  END SUBROUTINE MASSAGR



  SUBROUTINE HEATBUD(TS,TSm1,TSm2,FW,TC,VT,DELRW,D,DENSA,GM1,GM,DGM,DGMW,     &
                     DGMV,DGMI,GMW,GMI,DI,ANU,RE,AE,SEKDEL,ITYPE,P)
!$acc routine seq
  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
  !!! CALCULATE HAILSTONE'S HEAT BUDGET 
  !!! See Rasmussen and Heymsfield 1987; JAS
  !!! Original Hailcast's variable units
  !!! TS - Celsius
  !!! FW - unitless, between 0 and 1
  !!! TC - Celsius
  !!! VT - m/s
  !!! D  - m
  !!! DELRW - g/cm3 (per comment)
  !!! DENSA - g/cm3 (per comment)
  !!! GM1, DMG, DGMW, DGMV, DGMI, GMW, GMI - should all be kg
  !!! DI - cm2 / sec
  !!! P  - hPa
  !!! Original HAILCAST HEATBUD subroutine uses c-g-s units, so do some conversions
  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
      IMPLICIT NONE
      REAL*8 D
      REAL TS,TSm1,TSm2,FW,TC,VT,DELRW,DENSA,GM1,GM,DGM,DGMW,DGMV,  &
                    DGMI,GMW,GMI,DI,ANU,RE,AE,SEKDEL,P
      INTEGER ITYPE
      
      REAL RV, RD, G, PI, ALF, ALV, ALS, CI, CW, AK
      REAL H, AH, TCC, TSC, DELRWC, DENSAC, TDIFF
      REAL DCM, GMC, DGMWC, DGMIC, GM1C, DGMC
      REAL DMLT
      REAL TSCm1, TSCm2
      ! Phase 44 HAIL: were DATA statements (implicit SAVE; same values)
      RV = 461.48
      RD = 287.04
      G = 9.78956
      PI = 3.141592654
      ALF = 79.7
      ALV = 597.3
      ALS = 677.0
      CI = 0.5
      CW = 1.
      
      !Convert values to non-SI units here to match all the constants
      TSC = TS - 273.155
      TSCm1 = TSm1 - 273.155
      TSCm2 = TSm2 - 273.155
      TCC = TC - 273.155
      DELRWC = DELRW * (1.E3) * (1.E-6)
      DENSAC = DENSA * (1.E3) * (1.E-6)
      !DI still in cm2/sec
      DCM = D * 100.  !m to cm
      GMC = GM * 1000.  !kg to g
      GM1C = GM1 * 1000.  !kg to g
      DGMWC = DGMW * 1000.  !kg to g
      DGMIC = DGMI * 1000.  !kg to g
      DGMC = DGM * 1000. !kg to g


      !!!  CALCULATE THE CONSTANTS 
      AK=(5.8+0.0184*TCC)*1.E-5  !thermal conductivity - cal/(cm*sec*K)
      !dynamic viscosity - calculated in MASSAGR
      !ANU=1.717E-5*(393.0/(TC+120.0))*(TC/273.155)**1.5

      !!!  CALCULATE THE REYNOLDS NUMBER - unitless
      !RE=D*VT*DENSAC/ANU  - calculated in MASSAGR  
      
      H=(0.71)**(0.333333333)*(RE**0.50) !ventilation coefficient heat (fh)
      !E=(0.60)**(0.333333333)*(RE**0.50) !ventilation coefficient vapor (fv)

      !!!   SELECT APPROPRIATE VALUES OF AH AND AE ACCORDING TO RE
      IF(RE.LT.6000.0)THEN
         AH=0.78+0.308*H
         !AE=0.78+0.308*E
      ELSEIF(RE.GE.6000.0.AND.RE.LT.20000.0)THEN
        !RAS 190713
        AH=0.5*0.76*H !bug fix to match RasmussenHeymsfield1987
      ELSEIF(RE.GE.20000.0) THEN
         !RAS 190713
        AH=0.5*(0.57+9.0E-6*RE)*H !bug fix to match RasmussenHeymsfield1987
         !AE=(0.57+9.0E-6*RE)*E  calculated in MASSAGR
      ENDIF

      !!!  FOR DRY GROWTH FW=0, CALCULATE NEW TS, ITIPE=1 
      !!!  FOR WET GROWTH TS=0, CALCULATE NEW FW, ITIPE=2


      IF(ITYPE.EQ.1) THEN
      !!!  DRY GROWTH; CALC NEW TEMP OF THE STONE 
         !Original Hailcast algorithm (no time differencing)
         !TSC=TSC-TSC*DGM/GM1+SEKDEL/(GM1*CI)*                &
         !   (2.*PI*D*(AH*AK*(TCC-TSC)-AE*ALS*DI*DELRWC)+     &
         !   DGMW/SEKDEL*(ALF+CW*TCC)+DGMI/SEKDEL*CI*TCC)
         !units fix
         TSC=0.6*(TSC-TSC*DGMC/GM1C+SEKDEL/(GM1C*CI)*                &
            (2.*PI*DCM*(AH*AK*(TCC-TSC)-AE*ALS*DI*DELRWC)+     &
            DGMWC/SEKDEL*(ALF+CW*TCC)+DGMIC/SEKDEL*CI*TCC)) + &
            0.2*TSCm1 + 0.2*TSCm2
     
         TS = TSC+273.155
         IF (TS.GE.273.155) THEN 
            TS=273.155
         ENDIF
         TDIFF = ABS(TS-273.155)         
         IF (TDIFF.LE.1.E-6) ITYPE=2  !NOW IN WET GROWTH
     
      ELSE IF (ITYPE.EQ.2) THEN
      !!!  WET GROWTH; CALC NEW FW          
         
         IF (TCC.LT.0.) THEN
            !Original Hailcast algorithm
            !FW=FW-FW*DGM/GM1+SEKDEL/(GM1*ALF)*               &
            !    (2.*PI*D*(AH*AK*TCC-AE*ALV*DI*DELRWC)+          &
            !    DGMW/SEKDEL*(ALF+CW*TCC)+DGMI/SEKDEL*CI*TCC)
            !units fixed
            FW = FW-FW*DGMC/GMC+SEKDEL/(GMC*ALF)*               &
                 (2.*PI*DCM*(AH*AK*TCC-AE*ALV*DI*DELRWC)+          &
                 DGMWC/SEKDEL*(ALF+CW*TCC)+DGMIC/SEKDEL*CI*TCC)
         ELSE
            !Calculate decrease in ice mass due to melting
            !!Bug fix 28Jul2021 RAS - non-SI units
            !More non-SI units -  fixed 20220307 RAS
            ! Extra SEKDEL in the calculation - 20221102 RAS
            DMLT = SEKDEL  / ALF * (2.*PI*DCM*AH*AK*TCC + 2.*PI*DCM*AE*ALV*DI*DELRWC + &
                    DGMWC/SEKDEL*CW*TCC) 
            FW = (FW*GM1C + DMLT + DGMWC) / GMC
         ENDIF
         
         IF(FW.GT.1.)FW=1.
         IF(FW.LT.0.)FW=0.

         !IF ALL OUR ACCRETED WATER WAS FROZEN, WE ARE BACK IN DRY GROWTH
         IF(FW.LE.1.E-6) THEN
            ITYPE=1  
         ENDIF
         
      ENDIF

  END SUBROUTINE HEATBUD


  
  SUBROUTINE BREAKUP(DENSE,D,GM,FW,CRIT)
!$acc routine seq
  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
  !!!  TEST IF AMOUNT OF WATER ON SURFACE EXCEEDS CRTICAL LIMIT- 
  !!!  IF SO INVOKE SHEDDING SCHEME 
  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!

      IMPLICIT NONE
      REAL*8 D
      REAL DENSE, GM, FW, CRIT
      !local variables
      REAL WATER, GMI, WAT, PI
      ! Phase 44 HAIL: was DATA PI/3.141592654/ (implicit SAVE; same value)
      PI = 3.141592654

      WATER=FW*GM  !KG
      !GMI=(GM-WATER) !KG
      !REMAIN = CRIT*GM

      ! CALC CRTICAL MASS CAPABLE OF BEING "SUPPORTED" ON THE STONE'S 
      ! SURFACE 
      !CRIT=0.268+0.1389*GMI 
      !CRIT=0.268*1.E-3 + 0.1389*1.E-3*GMI  !mass now in kg instead of g
      !CRIT = 1.0E-10
      !CRIT - now passed from main subroutine

      WAT=WATER-CRIT
      GM=GM-WAT
      FW=(CRIT)/GM
    
      IF(FW.GT.1.0) FW=1.0
      IF(FW.LT.0.0) FW=0.0

      ! RECALCULATE DIAMETER AFTER SHEDDING 
      ! Assume density remains the same
      D=(6.*GM/(PI*DENSE))**(0.333333333)
  END SUBROUTINE BREAKUP
  
  
  SUBROUTINE MELT(D,TLAYER,PLAYER,RLAYER,LDEPTH,VT,TS,DENSE)
!$acc routine seq
  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
  !!!  This is a spherical hail melting estimate based on the Goyer 
  !!!  et al. (1969) eqn (3).  The depth of the warm layer, estimated 
  !!!  terminal velocity, and mean temperature of the warm layer are 
  !!!  used.  DRB.  11/17/2003.
  !!!
  !!!  Incorporated some known variables into the subroutine
  !!!  to use instead of constants (VT, TS, DENSE).  RAS 10/2/2019
  !!!
  !!!  Note - this subroutine assumes melted water is immediately
  !!!   shed.  Possibly not the most accurate assumption.
  !!!
  !!!  INPUT:  TLAYER   mean sub-cloud layer temperature (K)
  !!!          PLAYER   mean sub-cloud layer pressure (Pa)
  !!!          RLAYER   mean sub-cloud layer mixing ratio (kg/kg)
  !!!          VT       terminal velocity of stone (m/s)
  !!!  OUTPUT: D        diameter (m)
  !!!          
  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
      IMPLICIT NONE

      REAL*8 D
      REAL TLAYER, PLAYER, RLAYER, LDEPTH, VT, TS, DENSE
      REAL eenv, delta, ewet, de, der, wetold, wetbulb, wetbulbk
      REAL tdclayer, tclayer, eps, b, hplayer
      REAL*8 a
      REAL sd, lt, ka, lf, lv, t0, dv, pi, rv, rhoice, &
           tres, re, delt, esenv, rhosenv, essfc, rhosfc, dsig, &
           dmdt, mass, massorg, newmass, gamma, r, rho
      INTEGER wcnt
      
      !Convert temp to Celsius, calculate dewpoint in celsius
      eps = 0.622
      tclayer = TLAYER - 273.155
      a = 2.53E11
      b = 5.42E3
      tdclayer = b / LOG(a*eps / (rlayer*player))
      hplayer = player / 100.
      
      !Calculate partial vapor pressure
      eenv = (player*rlayer) / (rlayer+eps)
      eenv = eenv / 100.  !convert to mb
      
      !Estimate wet bulb temperature (C)
      gamma = 6.6E-4*player
      delta = (4098.0*eenv)/((tdclayer+237.7)*(tdclayer+237.7))
      wetbulb = ((gamma*tclayer)+(delta*tdclayer))/(gamma+delta)
      
      !Iterate to get exact wet bulb
      wcnt = 0
      DO WHILE (wcnt .lt. 11)
        ewet = 6.108*(exp((17.27*wetbulb)/(237.3 + wetbulb))) 
        de = (0.0006355*hplayer*(tclayer-wetbulb))-(ewet-eenv)
        der= (ewet*(.0091379024 - (6106.396/(273.155+wetbulb)**2))) &
             - (0.0006355*hplayer)
        wetold = wetbulb
        wetbulb = wetbulb - de/der
        wcnt = wcnt + 1
        IF ((abs(wetbulb-wetold)/wetbulb.gt.0.0001)) THEN
           EXIT
        ENDIF
      ENDDO
      
      wetbulbk = wetbulb + 273.155  !convert to K
      ka = .02 ! thermal conductivity of air
      lf = 3.34e5 ! latent heat of melting/fusion
      lv = 2.5e6  ! latent heat of vaporization
      t0 = 273.155 ! temp of ice/water melting interface
      dv = 0.25e-4 ! diffusivity of water vapor (m2/s)
      pi = 3.1415927
      rv = 1004. - 287. ! gas constant for water vapor
      !rhoice = 917.0 ! density of ice (kg/m**3)
      rhoice = DENSE  ! we know the stone density, let's use it
      r = D/2. ! radius of stone (m)
      
      !Compute residence time in warm layer
      tres = LDEPTH / VT
        
      !Calculate dmdt based on eqn (3) of Goyer et al. (1969)
      !Reynolds number...from pg 317 of Atmo Physics (Salby 1996)
      !Just use the density of air at 850 mb...close enough.
      !rho = 85000./(287.*TLAYER)
      rho = player/(287.*TLAYER)  !we have the layer pressure, just use it
      !units fix - r is now in meters, not mm. Plus we need D, not r. RAS 20220308
      re = rho*r*2*VT/1.7e-5
      
      !Temperature difference between environment and hailstone surface
      !We know the stone surface temperature, let's use it
      delt = wetbulb - (TS - 273.155) !again, wet bulb is in C

      !Difference in vapor density of air stream and equil vapor
      !density at the sfc of the hailstone
      esenv = 610.8*(exp((17.27*wetbulb)/  &
               (237.3 + wetbulb))) ! es environment in Pa
      rhosenv = esenv/(rv*wetbulbk)
      essfc = 610.8*(exp((17.27*(t0-273.155))/  &
               (237.3 + (t0-273.155)))) ! es environment in Pa
      rhosfc = essfc/(rv*t0)
      dsig = rhosenv - rhosfc

      !Calculate new mass growth
      dmdt = (-1.7*pi*r*(re**0.5)/lf)*((ka*delt)+((lv-lf)*dv*dsig))
      IF (dmdt.gt.0.) dmdt = 0
      mass = dmdt*tres ! < 0
      
      !Find the new hailstone diameter
      massorg = 1.33333333*pi*r*r*r*rhoice
      newmass = massorg + mass
      if (newmass.lt.0.0) newmass = 0.0
      D = 2.*(0.75*newmass/(pi*rhoice))**0.333333333
  END SUBROUTINE MELT

  
END MODULE module_diag_hailcast

#endif

! Phase 44 HAIL v5: external entry for the framework (share/output_wrf.F, share/input_wrf.F,
! share/mediation_wrfmain.F med_shutdown_io), which cannot USE a phys module: waits for HAILCAST work
! still queued on its async queue (dhail1..5, diam_*). No-op when HAILCAST is off or nothing is pending.
SUBROUTINE wrf_hailcast_wait
#if (NMM_CORE != 1)
  USE module_diag_hailcast, ONLY : hailcast_wait
  CALL hailcast_wait()
#endif
END SUBROUTINE wrf_hailcast_wait
