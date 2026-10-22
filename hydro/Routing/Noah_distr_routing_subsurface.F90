subroutine subsurfaceRouting ( subrt_data, subrt_static, subrt_input, subrt_output)
#ifdef MPP_LAND
    use module_mpp_land, only:  mpp_land_com_real, mpp_land_com_integer
    use module_subsurface_data
    use module_subsurface_static_data
    use module_subsurface_input
    use module_subsurface_output
#endif
    implicit none
    type (subsurface_struct), intent(inout) :: subrt_data
    type (subsurface_static_interface), intent(inout) :: subrt_static
    type (subsurface_input_interface), intent(inout) :: subrt_input
    type (subsurface_output_interface), intent(inout) :: subrt_output
    !integer, INTENT(IN) :: ixrt, jxrt , nsoil, rt_option
    !REAL, INTENT(IN)                          :: DT
    !real,INTENT(IN), DIMENSION(NSOIL)      :: SLDPTH
    !REAL, INTENT(IN), DIMENSION(IXRT,JXRT) :: sub_resid
    !real,INTENT(INOUT), DIMENSION(subrt_static%IXRT,subrt_static%JXRT)::INFXSUBRT
    !real,INTENT(INOUT) :: QSUBBDRYTRT
    !REAL, INTENT(OUT), DIMENSION(IXRT,JXRT)   :: QSUBBDRYRT, QSUBRT
    !REAL, INTENT(INOUT), DIMENSION(IXRT,JXRT,NSOIL) :: SMCRT, SMCWLTRT, SMCMAXRT, SMCREFRT


    !INTEGER :: SO8RT_D(IXRT,JXRT,3)
    !REAL :: SO8RT(IXRT,JXRT,8)
    !REAL, INTENT(IN)                          :: dist(ixrt,jxrt,9)
    !  -----local array ----------
    !REAL, DIMENSION(IXRT,JXRT)   :: ZWATTABLRT
    REAL, DIMENSION(subrt_static%ixrt,subrt_static%jxrt)   :: CWATAVAIL
    INTEGER, DIMENSION(subrt_static%ixrt,subrt_static%jxrt) :: SATLYRCHK

    CWATAVAIL = 0.
    CALL FINDZWAT(subrt_static%ixrt,subrt_static%jxrt,subrt_static%NSOIL, &
        subrt_data%grid_transform%smcrt, &
        subrt_data%grid_transform%smcmaxrt, &
        subrt_data%grid_transform%smcrefrt, &
        subrt_data%grid_transform%smcwltrt, subrt_data%properties%zsoil,SATLYRCHK,subrt_data%properties%zwattablrt, &
        CWATAVAIL,subrt_data%properties%sldpth)
#ifdef MPP_LAND
    call MPP_LAND_COM_REAL(subrt_data%properties%zwattablrt,subrt_static%ixrt,subrt_static%jxrt,99)
    call MPP_LAND_COM_REAL(CWATAVAIL,subrt_static%ixrt,subrt_static%jxrt,99)
    call MPP_LAND_COM_INTEGER(SATLYRCHK,subrt_static%ixrt,subrt_static%jxrt,99)
#endif


    !DJG Second, Call subsurface routing routine...
#ifdef HYDRO_D
    print *, "Beginning SUB_routing..."
    print *, "Routing method is ",subrt_static%rt_option, " direction."
#endif

    !!!! Find saturated layer depth...
    ! Loop through domain to determine sat. layers and assign wat tbl depth...
    !    and water available for subsfc routing (CWATAVAIL)...
    ! This subroutine returns: ZWATTABLRT, CWATAVAIL and SATLYRCHK


    CALL SUBSFC_RTNG( subrt_data, subrt_static, subrt_input, subrt_output, CWATAVAIL, SATLYRCHK)

#ifdef HYDRO_D
    print *, "SUBROUTE routing called and returned..."
#endif

end subroutine subsurfaceRouting

!DJG ------------------------------------------------
!DJG   SUBROUTINE SUBSFC_RTNG
!DJG ------------------------------------------------

SUBROUTINE SUBSFC_RTNG(subrt_data, subrt_static, subrt_input, subrt_output, CWATAVAIL, SATLYRCHK)

    !       use module_mpp_land, only: write_restart_rt_3, write_restart_rt_2, &
        !            my_id
#ifdef MPP_LAND
    use module_mpp_land, only: MPP_LAND_COM_REAL, sum_real1, &
        my_id, io_id, numprocs
    use module_subsurface_data
    use module_subsurface_static_data
    use module_subsurface_input
    use module_subsurface_output
    use module_hydro_stop, only:HYDRO_stop
#endif
    IMPLICIT NONE

    !DJG -------- DECLARATIONS ------------------------

    type (subsurface_struct), intent(inout) :: subrt_data
    type (subsurface_static_interface), intent(inout) :: subrt_static
    type (subsurface_input_interface), intent(inout) :: subrt_input
    type (subsurface_output_interface), intent(inout) :: subrt_output

    !INTEGER, INTENT(IN) :: IXRT,JXRT,NSOIL
    !INTEGER, INTENT(IN) :: IXRT,JXRT

    !REAL, INTENT(IN), DIMENSION(IXRT,JXRT)    :: SOXRT
    !REAL, INTENT(IN), DIMENSION(IXRT,JXRT)    :: SOYRT
    !REAL, INTENT(IN), DIMENSION(IXRT,JXRT)    :: LATKSATRT
    !REAL, INTENT(IN), DIMENSION(IXRT,JXRT)    :: SOLDEPRT

    !REAL, INTENT(IN), DIMENSION(IXRT,JXRT)   :: ZWATTABLRT
    REAL, INTENT(IN), DIMENSION(subrt_static%ixrt,subrt_static%jxrt)   :: CWATAVAIL
    INTEGER, INTENT(IN), DIMENSION(subrt_static%ixrt,subrt_static%jxrt) :: SATLYRCHK


    !REAL, INTENT(OUT), DIMENSION(IXRT,JXRT)   :: QSUBRT
    !REAL, INTENT(OUT), DIMENSION(IXRT,JXRT)   :: QSUBBDRYRT

    !REAL, INTENT(IN)                          :: dist(ixrt,jxrt,9)
    !REAL, INTENT(IN)                          :: DT
    !REAL, INTENT(IN), DIMENSION(subrt_static%nsoil)        :: ZSOIL
    !REAL, INTENT(IN), DIMENSION(subrt_static%nsoil) 	  :: SLDPTH
    !REAL, INTENT(INOUT)                       :: QSUBBDRYTRT
    !REAL, INTENT(INOUT), DIMENSION(IXRT,JXRT) :: INFXSUBRT
    !REAL, INTENT(INOUT), DIMENSION(IXRT,JXRT,subrt_static%nsoil) :: SMCMAXRT
    !REAL, INTENT(INOUT), DIMENSION(IXRT,JXRT,subrt_static%nsoil) :: SMCREFRT
    !REAL, INTENT(INOUT), DIMENSION(IXRT,JXRT,subrt_static%nsoil) :: SMCRT
    !REAL, INTENT(INOUT), DIMENSION(IXRT,JXRT,subrt_static%nsoil) :: SMCWLTRT

    REAL, DIMENSION(subrt_static%IXRT,subrt_static%JXRT)	:: ywtmp
    !DJG Local Variables

    INTEGER	:: I,J,KK
    !djg        INTEGER, DIMENSION(IXRT,JXRT) :: SATLYRCHK

    REAL 	:: GRDAREA
    REAL	:: SUBFLO
    REAL	:: WATAVAIL

    !INTEGER :: SO8RT_D(IXRT,JXRT,3)
    !REAL :: SO8RT(IXRT,JXRT,8)
    !INTEGER, INTENT(IN)  ::  rt_option
    integer  ::  index

    INTEGER :: DT_STEPS             !-- number of timestep in routing
    REAL :: SUBDT                !-- subsurface routing timestep
    INTEGER :: KRT                  !-- routing counter
    REAL, DIMENSION(subrt_static%IXRT,subrt_static%JXRT,subrt_static%nsoil) :: SMCTMP  !--temp store of SMC
    REAL, DIMENSION(subrt_static%IXRT,subrt_static%JXRT) :: ZWATTABLRTTMP ! temp store of ZWAT
    REAL, DIMENSION(subrt_static%IXRT,subrt_static%JXRT) :: INFXSUBRTTMP ! temp store of infilx
    !djg        REAL, DIMENSION(IXRT,JXRT) :: CWATAVAIL ! temp specif. of wat avial



    !DJG Debug Variables...
    REAL :: qsubchk,qsubbdrytmp
    REAL :: junk1,junk2,junk3,junk5,junk6,junk7
    INTEGER, PARAMETER :: double=8
    REAL (KIND=double) :: smctot1a,smctot2a
    INTEGER :: kx,count

#ifdef HYDRO_D
    ! ADCHANGE: Water balance variables
    real   :: smctot1,smctot2
    real   :: suminfxsrt1,suminfxsrt2
    real   :: qbdry1,qbdry2
    real   :: sumqsubrt1, sumqsubrt2
#endif

    !DJG -----------------------------------------------------------------
    !DJG  SUBSURFACE ROUTING LOOP
    !DJG    - SUBSURFACE ROUTING RUN ON NOAH TIMESTEP
    !DJG    - SUBSURFACE ROUITNG ONLY PERFORMED ON SATURATED LAYERS
    !DJG -----------------------------------------------------------------

    !Z. Cui -----------------------------------------------------------------
    !Move SUBDT initialization up to avoid crash when HYDRO_D is defined
    SUBDT = subrt_static%dt                !-- initialize the routing timestep to DT
    !Z. Cui -----------------------------------------------------------------
#ifdef HYDRO_D
    ! ADCHANGE: START Initial water balance variables
    ! ALL VARS in MM
    suminfxsrt1 = 0.
    qbdry1 = 0.
    smctot1 = 0.
    sumqsubrt1 = 0.
    do i=1,subrt_static%IXRT
        do j=1,subrt_static%JXRT
            suminfxsrt1 = suminfxsrt1 + subrt_input%infiltration_excess(I,J) / float(subrt_static%IXRT*subrt_static%JXRT)
            qbdry1 = qbdry1 + subrt_data%state%qsubbdryrt(i,j) / subrt_data%properties%distance_to_neighbor(i,j,9)*SUBDT*1000. / float(subrt_static%IXRT*subrt_static%JXRT)
            sumqsubrt1 = sumqsubrt1 + subrt_data%state%qsubrt(i,j) / subrt_data%properties%distance_to_neighbor(i,j,9)*SUBDT*1000. / float(subrt_static%IXRT*subrt_static%JXRT)
            do kk=1,subrt_static%nsoil
                smctot1 = smctot1 + subrt_data%grid_transform%smcrt(I,J,KK)*subrt_data%properties%sldpth(KK)*1000. / float(subrt_static%IXRT*subrt_static%JXRT)
            end do
        end do
    end do

#ifdef MPP_LAND
    ! not tested
    CALL sum_real1(suminfxsrt1)
    CALL sum_real1(qbdry1)
    CALL sum_real1(sumqsubrt1)
    CALL sum_real1(smctot1)
    suminfxsrt1 = suminfxsrt1/float(numprocs)
    qbdry1 = qbdry1/float(numprocs)
    sumqsubrt1 = sumqsubrt1/float(numprocs)
    smctot1 = smctot1/float(numprocs)
#endif
    ! END Initial water balance variables
#endif


    !yw GRDAREA=DXRT*DXRT
    ! GRDAREA=subrt_data%properties%distance_to_neighbor(i,j,9)


    !DJG debug subsfc...
    subflo = 0.0

    !DJG Set up mass balance checks...
    !         CWATAVAIL = 0.            !-- initialize subsurface watavail


    !!!! Find saturated layer depth...
    ! Loop through domain to determine sat. layers and assign wat tbl depth...
    !    and water available for subsfc routing (CWATAVAIL)...
    !
    !   This function call appears to have been moved to SubsurfaceRouting()
    !
    !
    !         CALL FINDZWAT(IXRT,JXRT,subrt_static%nsoil,SMCRT,SMCMAXRT,SMCREFRT, &
        !                             SMCWLTRT,ZSOIL,SATLYRCHK,subrt_data%properties%zwattablrt, &
        !                             CWATAVAIL,SLDPTH)




    !DJG debug variable...

    !DJG Courant check temp variable setup...
    ZWATTABLRTTMP = subrt_data%properties%zwattablrt !-- temporary storage of water table level




    !!!! Call subsurface routing subroutine...
#ifdef HYDRO_D
    print *, "calling subsurface routing subroutine...Opt. ",subrt_static%rt_option
#endif

    ! ADCHANGE: IMPORTANT!
    ! 2D subsurface option currently has bug so forcing to option 1 in this routine to
    ! allow users to still have option to use 2d overland (both are controlled by same
    ! rt_option flag). Remove this hard-coded option when rt_option=2 is fixed for subsurface.
    !     if(subrt_static%rt_option .eq. 1) then
    CALL ROUTE_SUBSURFACE1(subrt_data%properties%distance_to_neighbor, &
                           subrt_data%properties%zwattablrt, &
                           subrt_data%properties%lksatrt, subrt_data%properties%nexprt, &
                           subrt_data%properties%soldeprt, &
                           subrt_static%IXRT, subrt_static%JXRT, &
                           subrt_data%properties%surface_slope, &
                           subrt_data%properties%max_surface_slope_index, &
                           CWATAVAIL, SUBDT, &
                           subrt_data%state%qsubbdryrt, subrt_data%state%qsubbdrytrt, &
                           subrt_data%state%qsubrt)
    !     else
    !        CALL ROUTE_SUBSURFACE2(subrt_data%properties%distance_to_neighbor,subrt_data%properties%zwattablrt, &
        !               subrt_data%state%qsubrt, subrt_data%properties%surface_slope_x, subrt_data%properties%surface_slope_y, &
        !               subrt_data%properties%lksatrt, subrt_data%properties%soldeprt, subrt_static%IXRT, subrt_static%JXRT, subrt_data%state%qsubbdryrt, subrt_data%state%qsubbdrytrt, &
        !               CWATAVAIL,SUBDT)
    !     end if

#ifdef HYDRO_D
    write(6,*) "finish calling ROUTE_SUBSURFACE ", subrt_static%rt_option
#endif


    !!!! Update soil moisture fields with subsurface flow...

    !!!! Loop through subsurface routing domain...
    DO I=1,subrt_static%IXRT
        DO J=1,subrt_static%JXRT

            !!DJG Check for courant condition violation...put limit on qsub
            !!DJG QSUB HAS units of m^3/s SUBFLO has units of m

            ! ADCHANGE: Moved this constraint to the ROUTE_SUBSURFACE routines
            !IF (CWATAVAIL(i,j).le.ABS(qsubrt(i,j))/subrt_data%properties%distance_to_neighbor(i,j,9)*SUBDT) THEN
            !  subrt_data%state%qsubrt(i,j) = -1.0*CWATAVAIL(i,j)
            !  SUBFLO = subrt_data%state%qsubrt(i,j)  !Units of qsubrt converted via CWATAVAIL
            !ELSE
            SUBFLO = subrt_data%state%qsubrt(i,j) / subrt_data%properties%distance_to_neighbor(i,j,9) * SUBDT !Convert qsubrt from m^3/s to m
            !END IF

            WATAVAIL = 0.  !Initialize to 0. for every cell...


            !!DJG Begin loop through soil profile to adjust soil water content
            !!DJG based on subsfc flow (SUBFLO)...

            IF (SUBFLO.GT.0) THEN ! Increase soil moist for +SUBFLO (Inflow)

                ! Loop through soil layers from bottom to top
                DO KK=subrt_static%nsoil,1,-1


                    ! Check for saturated layers
                    IF (subrt_data%grid_transform%smcrt(I,J,KK) .GE. subrt_data%grid_transform%smcmaxrt(I,J,KK)) THEN
                        IF (subrt_data%grid_transform%smcrt(I,J,KK) .GT. subrt_data%grid_transform%smcmaxrt(I,J,KK)) THEN
                            print *, "FATAL ERROR: Subsfc acct. SMCMAX exceeded...", &
                                subrt_data%grid_transform%smcrt(I,J,KK), subrt_data%grid_transform%smcmaxrt(I,J,KK),KK,i,j
                            call hydro_stop("In SUBSFC_RTNG() - SMCMAX exceeded")
                        ELSE
                        END IF
                    ELSE
                        WATAVAIL = (subrt_data%grid_transform%smcmaxrt(I,J,KK)-subrt_data%grid_transform%smcrt(I,J,KK))*subrt_data%properties%sldpth(KK)
                        IF (WATAVAIL.GE.SUBFLO) THEN
                            subrt_data%grid_transform%smcrt(I,J,KK) = subrt_data%grid_transform%smcrt(I,J,KK) + SUBFLO/subrt_data%properties%sldpth(KK)
                            SUBFLO = 0.
                        ELSE
                            SUBFLO = SUBFLO - WATAVAIL
                            subrt_data%grid_transform%smcrt(I,J,KK) = subrt_data%grid_transform%smcmaxrt(I,J,KK)
                        END IF
                    END IF

                    IF (SUBFLO.EQ.0.) EXIT
                    !                IF (SUBFLO.EQ.0.) goto 669

                END DO      ! END DO FOR SOIL LAYERS

                669           continue

                ! If all layers sat. add remaining subflo to infilt. excess...
                IF (KK.eq.0.AND.SUBFLO.gt.0.) then
                    subrt_input%infiltration_excess(I,J) = subrt_input%infiltration_excess(I,J) + SUBFLO*1000.    !Units = mm
                    SUBFLO=0.
                END IF

                !DJG Error trap...
                if (subflo.ne.0.) then
#ifdef HYDRO_D
                    print *, "Subflo (+) not expired...:",subflo, i, j, kk, subrt_data%grid_transform%smcrt(i,j,1), &
                        subrt_data%grid_transform%smcrt(i,j,2), subrt_data%grid_transform%smcrt(i,j,3), &
                        subrt_data%grid_transform%smcrt(i,j,4), subrt_data%grid_transform%smcrt(i,j,5), &
                        subrt_data%grid_transform%smcrt(i,j,6), subrt_data%grid_transform%smcrt(i,j,7), &
                        subrt_data%grid_transform%smcrt(i,j,8), "SMCMAX", subrt_data%grid_transform%smcmaxrt(i,j,1)
#endif
                end if


            ELSE IF (SUBFLO.LT.0) THEN    ! Decrease soil moist for -SUBFLO (Drainage)


                !DJG loop from satlyr back down and subtract out subflo as necess...
                !    now set to SMCREF, 8/24/07
                !DJG and then using unsat cond as opposed to Ksat...

                DO KK=SATLYRCHK(I,J),subrt_static%nsoil
                    WATAVAIL = (subrt_data%grid_transform%smcrt(I,J,KK) - subrt_data%grid_transform%smcrefrt(I,J,KK)) * subrt_data%properties%sldpth(KK)
                    IF (WATAVAIL.GE.ABS(SUBFLO)) THEN
                        !?yw mod                 IF (WATAVAIL.GE.(ABS(SUBFLO)+0.000001) ) THEN
                        subrt_data%grid_transform%smcrt(I,J,KK) = subrt_data%grid_transform%smcrt(I,J,KK) + SUBFLO/subrt_data%properties%sldpth(KK)
                        SUBFLO=0.
                    ELSE     ! Since subflo is small on a time-step following is unlikely...
                        subrt_data%grid_transform%smcrt(I,J,KK) = subrt_data%grid_transform%smcrefrt(I,J,KK)
                        SUBFLO=SUBFLO+WATAVAIL
                    END IF
                    IF (SUBFLO.EQ.0.) EXIT
                    !                IF (SUBFLO.EQ.0.) goto 668

                END DO  ! END DO FOR SOIL LAYERS
                668        continue


                !DJG Error trap...
                if(abs(subflo) .le. 1.E-7 )  subflo = 0.0  !truncate residual to 1E-7 prec.

                if (subflo.ne.0.) then
#ifdef HYDRO_D
                    print *, "Subflo (-) not expired:",i,j,subflo,CWATAVAIL(i,j)
                    print *, "zwatabl = ", subrt_data%properties%zwattablrt(i,j)
                    print *, "QSUBRT(I,J)=",subrt_data%state%qsubrt(i,j)
                    print *, "WATAVAIL = ",WATAVAIL, "kk=",kk
                    print *
#endif
                end if



            END IF  ! end if for +/- SUBFLO soil moisture accounting...




        END DO        ! END DO X dim
    END DO          ! END DO Y dim
    !!!! End loop through subsurface routing domain...

#ifdef MPP_LAND
    do i = 1, subrt_static%nsoil
        call MPP_LAND_COM_REAL(subrt_data%grid_transform%smcrt(:,:,i),subrt_static%IXRT,subrt_static%JXRT,99)
    end DO
#endif

#ifdef HYDRO_D
    ! ADCHANGE: START Final water balance variables
    ! ALL VARS in MM
    suminfxsrt2 = 0.
    qbdry2 = 0.
    smctot2 = 0.
    sumqsubrt2 = 0.
    do i=1,subrt_static%IXRT
        do j=1,subrt_static%JXRT
            suminfxsrt2 = suminfxsrt2 + subrt_input%infiltration_excess(I,J) / float(subrt_static%IXRT*subrt_static%JXRT)  !
            qbdry2 = qbdry2 + subrt_data%state%qsubbdryrt(i,j)/subrt_data%properties%distance_to_neighbor(i,j,9)*SUBDT*1000. / float(subrt_static%IXRT*subrt_static%JXRT)
            sumqsubrt2 = sumqsubrt2 + subrt_data%state%qsubrt(i,j)/subrt_data%properties%distance_to_neighbor(i,j,9)*SUBDT*1000. / float(subrt_static%IXRT*subrt_static%JXRT)
            do kk=1,subrt_static%nsoil
                smctot2 = smctot2 + subrt_data%grid_transform%smcrt(I,J,KK)*subrt_data%properties%sldpth(KK)*1000. / float(subrt_static%IXRT*subrt_static%JXRT)
            end do
        end do
    end do

#ifdef MPP_LAND
    ! not tested
    CALL sum_real1(suminfxsrt2)
    CALL sum_real1(qbdry2)
    CALL sum_real1(sumqsubrt2)
    CALL sum_real1(smctot2)
    suminfxsrt2 = suminfxsrt2/float(numprocs)
    qbdry2 = qbdry2/float(numprocs)
    sumqsubrt2 = sumqsubrt2/float(numprocs)
    smctot2 = smctot2/float(numprocs)
#endif

#ifdef MPP_LAND
    if (my_id .eq. IO_id) then
#endif
        print *, "SUBSFC Routing Mass Bal: "
        print *, "WB_SUB!QsubDiff", sumqsubrt2-sumqsubrt1
        print *, "WB_SUB!Qsub1", sumqsubrt1
        print *, "WB_SUB!Qsub2", sumqsubrt2
        print *, "WB_SUB!InfxsDiff", suminfxsrt2-suminfxsrt1
        print *, "WB_SUB!Infxs1", suminfxsrt1
        print *, "WB_SUB!Infxs2", suminfxsrt2
        print *, "WB_SUB!QbdryDiff", qbdry2-qbdry1
        print *, "WB_SUB!Qbdry1", qbdry1
        print *, "WB_SUB!Qbdry2", qbdry2
        print *, "WB_SUB!SMCDiff", smctot2-smctot1
        print *, "WB_SUB!SMC1", smctot1
        print *, "WB_SUB!SMC2", smctot2
        print *, "WB_SUB!Residual", sumqsubrt1 - ( (suminfxsrt2-suminfxsrt1) &
            + (smctot2-smctot1) )
#ifdef MPP_LAND
    endif
#endif
    ! END Final water balance variables
#endif


    !DJG ----------------------------------------------------------------
END SUBROUTINE SUBSFC_RTNG
!DJG ----------------------------------------------------------------


!DJG ------------------------------------------------------------------------
!DJG  SUBSURFACE FINDZWAT
!DJG ------------------------------------------------------------------------
SUBROUTINE FINDZWAT(IXRT,JXRT,NSOIL,SMCRT,SMCMAXRT,SMCREFRT, &
        SMCWLTRT,ZSOIL,SATLYRCHK,ZWATTABLRT,CWATAVAIL,&
        SLDPTH)

    IMPLICIT NONE

    !DJG -------- DECLARATIONS ------------------------

    INTEGER, INTENT(IN) :: IXRT,JXRT,NSOIL
    REAL, INTENT(IN), DIMENSION(IXRT,JXRT,NSOIL) :: SMCMAXRT
    REAL, INTENT(IN), DIMENSION(IXRT,JXRT,NSOIL) :: SMCREFRT
    REAL, INTENT(IN), DIMENSION(IXRT,JXRT,NSOIL) :: SMCRT
    REAL, INTENT(IN), DIMENSION(IXRT,JXRT,NSOIL) :: SMCWLTRT
    REAL, INTENT(IN), DIMENSION(NSOIL)        :: ZSOIL
    REAL, INTENT(IN), DIMENSION(NSOIL)        :: SLDPTH
    REAL, INTENT(OUT), DIMENSION(IXRT,JXRT)   :: ZWATTABLRT
    REAL, INTENT(OUT), DIMENSION(IXRT,JXRT)   :: CWATAVAIL
    INTEGER, INTENT(OUT), DIMENSION(IXRT,JXRT) :: SATLYRCHK

    !DJG Local Variables
    INTEGER :: KK,i,j

    !!!! Find saturated layer depth...
    ! Loop through domain to determine sat. layers and assign wat tbl depth...


    SATLYRCHK = 0  !set flag for sat. layers
    CWATAVAIL = 0.  !set wat avail for subsfc rtng = 0.

    DO J=1,JXRT
        DO I=1,IXRT

            ! Loop through soil layers from bottom to top
            DO KK=NSOIL,1,-1

                ! Check for saturated layers
                ! Add additional logical check to ensure water is 'available' for routing,
                !  (i.e. not 'frozen' or otherwise immobile)
                !                IF (SMCRT(I,J,KK).GE.SMCMAXRT(I,J,KK).AND.SMCMAXRT(I,J,KK) &
                    !                  .GT.SMCWLTRT(I,J,KK)) THEN
                IF ( (SMCRT(I,J,KK).GE.SMCREFRT(I,J,KK)).AND.(SMCREFRT(I,J,KK) &
                        .GT.SMCWLTRT(I,J,KK)) ) THEN
                    ! Add additional check to ensure saturation from bottom up only...8/8/05
                    IF((SATLYRCHK(I,J).EQ.KK+1) .OR. (KK.EQ.NSOIL) ) SATLYRCHK(I,J) = KK
                END IF

            END DO


            ! Designate ZWATTABLRT based on highest sat. layer and
            ! Define amount of water avail for subsfc routing on each gridcell (CWATAVAIL)
            !  note: using a 'field capacity' value of SMCREF as lower limit...

            IF (SATLYRCHK(I,J).ne.0) then
                IF (SATLYRCHK(I,J).ne.1) then  ! soil column is partially sat.
                    ZWATTABLRT(I,J) = -ZSOIL(SATLYRCHK(I,J)-1)
                    !DJG 2/16/2016 fix                  DO KK=SATLYRCHK(I,J),NSOIL
                    !old                   CWATAVAIL(I,J) = (SMCRT(I,J,SATLYRCHK(I,J))-&
                        !old                                    SMCREFRT(I,J,SATLYRCHK(I,J))) * &
                        !old                                    (ZSOIL(SATLYRCHK(I,J)-1)-ZSOIL(NSOIL))
                    !DJG 2/16/2016 fix                    CWATAVAIL(I,J) = CWATAVAIL(I,J)+(SMCRT(I,J,KK)- &
                        !DJG 2/16/2016 fix                                     SMCREFRT(I,J,KK))*SLDPTH(KK)
                    !DJG 2/16/2016 fix                  END DO


                ELSE  ! soil column is fully saturated to sfc.
                    ZWATTABLRT(I,J) = 0.
                    !DJG 2/16/2016 fix                  DO KK=SATLYRCHK(I,J),NSOIL
                    !DJG 2/16/2016 fix                    CWATAVAIL(I,J) = (SMCRT(I,J,KK)-SMCREFRT(I,J,KK))*SLDPTH(KK)
                    !DJG 2/16/2016 fix                  END DO
                END IF
                !DJG 2/16/2016 fix accumulation of CWATAVAIL...
                DO KK=SATLYRCHK(I,J),NSOIL
                    CWATAVAIL(I,J) = CWATAVAIL(I,J)+(SMCRT(I,J,KK)- &
                        SMCREFRT(I,J,KK))*SLDPTH(KK)
                END DO
            ELSE  ! no saturated layers...
                ZWATTABLRT(I,J) = -ZSOIL(NSOIL)
                SATLYRCHK(I,J) = NSOIL + 1
            END IF

        END DO
    END DO


    !DJG ----------------------------------------------------------------
END SUBROUTINE FINDZWAT
!DJG ----------------------------------------------------------------

!===================================================================================================
! Subroutine Name:
!   subroutine ROUTE_SUBSURFACE1
! Author(s)/Contact(s):
!   D. Gochis <gochis><ucar><edu>
! Abstract:
!   Calculates single direction (steepest slope) subsurface flow
! History Log:
!   3/27/03 -Created, DG.
!   1/05/04 -Modified, DG.
!   1/07/19 -Modified, AD.
! Usage:
! Parameters:
! Input Files:
! Output Files:
! Condition codes:
! User controllable options: None.
! Notes:
!  - Adapted from Wigmosta, 1994
!  - Returns qsub=DQSUB which in turn becomes SUBFLO in head calc.
!===================================================================================================
SUBROUTINE ROUTE_SUBSURFACE1(dist, z, latksat, nexp, soldep, &
                             XX, YY, SO8RT, SO8RT_D, &
                             CWATAVAIL, SUBDT, QSUBDRY, QSUBDRYT, qsub)
#ifdef MPP_LAND
   use module_mpp_land, only: left_id, down_id, right_id, up_id, &
                              mpp_land_com_real8, my_id, mpp_land_com_real
#endif
   use module_hydro_stop, only:HYDRO_stop

   implicit none

   ! Passed variables
   integer, intent(in) :: XX,YY
   ! Passed arrays
   real, intent(in), dimension(XX,YY,9)    :: dist ! distance to neighbor cells (m)
   real, intent(in), dimension(XX,YY)      :: z ! depth to water table (m)
   real, intent(in), dimension(XX,YY)      :: latksat
                                              ! lateral saturated hydraulic conductivity (m/s)
   real, intent(in), dimension(XX,YY)      :: nexp ! latksat decay coefficient
   real, intent(in), dimension(XX,YY)      :: soldep ! soil depth (m)
   real, intent(in), dimension(XX,YY,8)    :: SO8RT ! terrain slope in all directions (m/m)
   integer, intent(in), dimension(XX,YY,3) :: SO8RT_D ! steepest terrain slope cell (i, j, index)
   real, intent(in), dimension(XX,YY)      :: CWATAVAIL ! water available for routing (m)
   real, intent(in)                        :: SUBDT ! subsurface routing timestep (s)
   real, intent(inout), dimension(XX,YY)   :: QSUBDRY ! subsurface flow at domain boundary (m3/s)
   real, intent(inout)                     :: QSUBDRYT
                                              ! total subsurface flow outside of domain (m3/s)
   real, intent(out), dimension(XX,YY)     :: qsub ! subsurface flow outside of cell (m3/s)

   ! Local variables
   integer :: i, j ! indices for local loops
   integer :: IXX0, JYY0, index ! i, j, and direction index for steepest slope neighbor
   real    :: beta ! total head slope (m/m)
   real    :: hh ! interim variable for subsurface solution per DHSVM (dimensionless)
   real    :: gamma ! interim variable for subsurface solution per DHSVM (m3/s)
   real    :: ksat ! saturated hydraulic conductivity (m/s)
   real    :: qqsub ! net subsurface flow out of cell (m3/s?)
   real    :: waterToRoute ! total water to route from cell (m)
   ! Local arrays
   real*8, DIMENSION(XX,YY) :: qsub_tmp, QSUBDRY_tmp ! temp trackers for fluxes (m3/s)
   ! Local parameters
   real :: tmp_dist(9)

   ! Initialize temp variables
   qsub_tmp = 0.
   QSUBDRY_tmp = 0.

#ifdef HYDRO_D
   write(6,*) "call subsurface routing xx= , yy =", yy, xx
#endif

   do j=2,YY-1 ! start j loop

      do i=2,XX-1 ! start i loop

         if (i.ge.2.AND.i.le.XX-1.AND.j.ge.2.AND.j.le.YY-1) then !if grdcl chk
            ! check for boundary grid point?

            ! Set initial guess values for steepest slope neighbor based on terrain
            IXX0 = SO8RT_D(i,j,1)
            JYY0 = SO8RT_D(i,j,2)
            index = SO8RT_D(i,j,3)
            !beta = -1.0

            ! ADCHANGE: Always call routine to check for steepest elev+head slope
            ! Updates IXX0, JYY0, index, and beta for steepest slope neighbor.
            ! Note that beta will be -1 if steepest slope cannot be found.
            tmp_dist = dist(i,j,:)
            call GETSUB8(i, j, XX, YY, Z, so8rt, tmp_dist, &
                         IXX0, JYY0, index, beta)

            if (dist(i,j,index) .le. 0) then
                write(6,*) "FATAL ERROR: dist(i,j,index) is <= zero "
                call hydro_stop("In ROUTE_SUBSURFACE1() - dist(i,j,index) is <= zero ")
            endif
            if (soldep(i,j) .eq. 0) then
                call hydro_stop("In ROUTE_SUBSURFACE1() - soldep is = zero")
            endif

            if (beta .gt. 0) then            !if-then for flux calc
               if (beta .lt. 1E-20 ) then
#ifdef HYDRO_D
                  print*, "Message: beta need to be reset to 1E-20. beta = ",beta
#endif
                  beta = 1E-20
               endif

               ! Do the rest if the lowest grid can be found.
               hh = ( 1 - ( z(i,j) / soldep(i,j) ) ) ** nexp(i,j)
               ksat = latksat(i,j)

               if (hh .lt. 0.) then
                  print *, "hsub<0 at gridcell...", i,j,hh,z(i+1,j),z(i,j), &
                       soldep(i,j)
                  call hydro_stop("In ROUTE_SUBSURFACE1() - hsub<0 at gridcell ")
               endif

               ! Calculate flux from cell
               ! AD_NOTE: gamma and qqsub are negative when flow is out of cell
               gamma = -1.0 * ( (dist(i,j,index) * ksat * soldep(i,j)) / nexp(i,j) ) * beta
               qqsub = gamma * hh

               ! AD_NOTE: Moved this water available constraint from outside qsub calc loop
               ! to inside to better account for adjustments to adjacent cells.
               ! Calculate total water to route (where dist(i,j,9) is cell area):
               waterToRoute = ABS(qqsub) / dist(i,j,9) * SUBDT
               if ( (qqsub .le. 0.0) .and. (CWATAVAIL(i,j) .lt. waterToRoute) ) THEN
                  qqsub = -1.0 * CWATAVAIL(i,j) * dist(i,j,9) / SUBDT
               endif

               ! Remove from cell qsub to track net fluxes over full i, j loop
               ! (remember: qqsub is negative when flow is out of cell!)
               qsub(i,j) = qsub(i,j) + qqsub
               ! Add to neighbor cell qsub to track net fluxes over full i, j loop
               qsub_tmp(ixx0,jyy0) = qsub_tmp(ixx0,jyy0) - qqsub

               !DJG Error Checks...
               if (qqsub .gt. 0) then
                  print*, "FATAL ERROR: qqsub should be negative, qqsub =",qqsub,&
                     "gamma=",gamma,"hh=",hh,"beta=",beta,&
                     "so8RT=",so8RT(i,j,index),"latksat=",ksat, &
                     "tan(beta)=",tan(beta),i,j,z(i,j),z(IXX0,JYY0)
                  print*, "ixx0=",ixx0, "jyy0=",jyy0
                  print*, "soldep =", soldep(i,j), "nexp=",nexp(i,j)
                  call hydro_stop("In ROUTE_SUBSURFACE1() - qqsub should be negative")
               endif

               ! Make boundary adjustments if cells are on edge of local domain
#ifdef MPP_LAND
               if ( ((ixx0.eq.XX).and.(right_id .lt. 0)) .or. &
                  ((ixx0.eq.1) .and.(left_id  .lt. 0)) .or. &
                  ((jyy0.eq.1) .and.(down_id  .lt. 0)) .or. &
                  ((JYY0.eq.YY).and.(up_id    .lt. 0)) ) then
#else
               if ((ixx0.eq.1).or.(ixx0.eq.xx).or.(jyy0.eq.1).or.(jyy0.eq.yy)) then
#endif
                  ! If on edge, move flux tracking BACK from neighbor cell qsub and into
                  ! boundary qsub (note: qsubdry is negative and qqsub is negative, so we
                  ! are making it a bigger sink here)
                  qsub_tmp(ixx0,jyy0) = qsub_tmp(ixx0,jyy0) + qqsub
                  QSUBDRY_tmp(ixx0,jyy0) = QSUBDRY_tmp(ixx0,jyy0) + qqsub
                  ! Add to total BOUNDARY qsub
                  QSUBDRYT = QSUBDRYT + qqsub
               endif

            endif  ! end if for flux calc

         endif   ! end if for gridcell check

      end do  ! end i loop

   end do   ! end j loop

#ifdef MPP_LAND
   call MPP_LAND_COM_REAL8(qsub_tmp,XX,YY,1)
   call MPP_LAND_COM_REAL8(QSUBDRY_tmp,XX,YY,1)
#endif

   ! Sum grids to get net of self and neighbor fluxes after looping through all cells
   ! (i.e., net of out-flux from one cell and in-flux from its neighbor cell)
   qsub = qsub + qsub_tmp
   QSUBDRY = QSUBDRY + QSUBDRY_tmp


#ifdef MPP_LAND
   call MPP_LAND_COM_REAL(qsub,XX,YY,99)
   call MPP_LAND_COM_REAL(QSUBDRY,XX,YY,99)
#endif

   return

end subroutine ROUTE_SUBSURFACE1

!===================================================================================================



!DJG ----------------------------------------------------------------
!DJG     SUBROUTINE ROUTE_SUBSURFACE2
!DJG ----------------------------------------------------------------

SUBROUTINE ROUTE_SUBSURFACE2(                                 &
        dist,z,qsub,sox,soy,                                   &
        latksat,soldep,XX,YY,QSUBDRY,QSUBDRYT,CWATAVAIL,   &
        SUBDT)

    !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
    !
    !  Subroutine to route subsurface flow through the watershed
    !DJG ----------------------------------------------------------------
    !
    !  Called from: main.f (Noah_router_driver)
    !
    !  Returns: qsub=DQSUB   which in turn becomes SUBFLO in head calc.
    !
    !  Created:    D. Gochis                           3/27/03
    !              Adaptded from Wigmosta, 1994
    !
    !  Modified:   D. Gochis                           1/05/04
    !
    !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
#ifdef MPP_LAND
    use module_mpp_land, only: left_id,down_id,right_id,&
        up_id,mpp_land_com_real,MPP_LAND_UB_COM, &
        MPP_LAND_LR_COM,mpp_land_com_integer
#endif
    use module_hydro_stop, only:HYDRO_stop

    IMPLICIT NONE


    !! Declare Passed variables

    INTEGER, INTENT(IN) :: XX,YY

    !! Declare passed arrays

    REAL, INTENT(IN), DIMENSION(XX,YY) :: z
    REAL, INTENT(IN), DIMENSION(XX,YY) :: sox
    REAL, INTENT(IN), DIMENSION(XX,YY) :: soy
    REAL, INTENT(IN), DIMENSION(XX,YY) :: latksat
    REAL, INTENT(IN), DIMENSION(XX,YY) :: CWATAVAIL
    REAL, INTENT(IN), DIMENSION(XX,YY) :: soldep
    REAL, INTENT(OUT), DIMENSION(XX,YY) :: qsub
    REAL, INTENT(INOUT), DIMENSION(XX,YY) :: QSUBDRY
    REAL, INTENT(INOUT) :: QSUBDRYT
    REAL, INTENT(IN) :: SUBDT
    real, intent(in), dimension(xx,yy,9) :: dist

    !!! Declare Local Variables

    REAL :: dzdx,dzdy,beta,gamma
    REAL :: qqsub,hh,ksat, gsize

    INTEGER :: i,j
    !!! Initialize variables
    REAL, PARAMETER :: nexp=1.0      ! local power law exponent
    qsub = 0.                        ! initialize flux = 0. !DJG 5 May 2014

    !yw        soldep = 2.


    ! Begin Subsurface routing

    !!! Loop to route water in x-direction
    do j=1,YY
        do i=1,XX
            ! check for boundary grid point?
            if (i.eq.XX) GOTO 998
            gsize = dist(i,j,3)

            dzdx= (z(i,j) - z(i+1,j))/gsize
            beta=sox(i,j) + dzdx + 1E-30
            if (abs(beta) .lt. 1E-20) beta=1E-20
            if (beta.lt.0) then
                !yw            hh=(1-(z(i+1,j)/soldep(i,j)))**nexp
                hh=(1-(z(i+1,j)/soldep(i+1,j)))**nexp
                ! Change later to use mean Ksat of two cells
                ksat=latksat(i+1,j)
            else
                hh=(1-(z(i,j)/soldep(i,j)))**nexp
                ksat=latksat(i,j)
            end if

            if (hh .lt. 0.) then
                print *, "hsub<0 at gridcell...", i,j,hh,z(i+1,j),z(i,j), &
                    soldep(i,j),nexp
                call hydro_stop("In ROUTE_SUBSURFACE2() - hsub<0 at gridcell")
            end if

            !Err. tan slope          gamma=-1.*((gsize*ksat*soldep(i,j))/nexp)*tan(beta)
            !AD_CHANGE: beta is already a slope so no tan (consistent with ROUTE_SUBSURFACE1)
            gamma=-1.*((gsize*ksat*soldep(i,j))/nexp)*beta
            !DJG lacks tan(beta) of original Wigmosta version          gamma=-1.*((gsize*ksat*soldep(i,j))/nexp)*beta

            qqsub = gamma * hh
            qsub(i,j) = qsub(i,j) + qqsub
            qsub(i+1,j) = qsub(i+1,j) - qqsub

            ! Boundary adjustments
#ifdef MPP_LAND
            if ((i.eq.1).AND.(beta.lt.0.).and.(left_id.lt.0)) then
#else
                if ((i.eq.1).AND.(beta.lt.0.)) then
#endif
                    qsub(i,j) = qsub(i,j) - qqsub
                    QSUBDRY(i,j) = QSUBDRY(i,j) - qqsub
                    QSUBDRYT = QSUBDRYT - qqsub
#ifdef MPP_LAND
                else if ((i.eq.(xx-1)).AND.(beta.gt.0.) &
                        .and.(right_id.lt.0) ) then
#else
                else if ((i.eq.(xx-1)).AND.(beta.gt.0.)) then
#endif
                    qsub(i+1,j) = qsub(i+1,j) + qqsub
                    QSUBDRY(i+1,j) = QSUBDRY(i+1,j) + qqsub
                    QSUBDRYT = QSUBDRYT + qqsub
                end if

                998       continue

                !! End loop to route sfc water in x-direction
        end do
    end do

#ifdef MPP_LAND
    call MPP_LAND_LR_COM(qsub,XX,YY,99)
    call MPP_LAND_LR_COM(QSUBDRY,XX,YY,99)
#endif


    !!! Loop to route water in y-direction
    do j=1,YY
        do i=1,XX
            ! check for boundary grid point?
            if (j.eq.YY) GOTO 999
            gsize = dist(i,j,1)

            dzdy= (z(i,j) - z(i,j+1))/gsize
            beta=soy(i,j) + dzdy + 1E-30
            if (abs(beta) .lt. 1E-20) beta=1E-20
            if (beta.lt.0) then
                !yw            hh=(1-(z(i,j+1)/soldep(i,j)))**nexp
                hh=(1-(z(i,j+1)/soldep(i,j+1)))**nexp
                ksat=latksat(i,j+1)
            else
                hh=(1-(z(i,j)/soldep(i,j)))**nexp
                ksat=latksat(i,j)
            end if

            if (hh .lt. 0.) GOTO 999

            !Err. tan slope          gamma=-1.*((gsize*ksat*soldep(i,j))/nexp)*tan(beta)
            gamma=-1.*((gsize*ksat*soldep(i,j))/nexp)*beta

            qqsub = gamma * hh
            qsub(i,j) = qsub(i,j) + qqsub
            qsub(i,j+1) = qsub(i,j+1) - qqsub

            ! Boundary adjustments

#ifdef MPP_LAND
            if ((j.eq.1).AND.(beta.lt.0.).and.(down_id.lt.0)) then
#else
            if ((j.eq.1).AND.(beta.lt.0.)) then
#endif
                qsub(i,j) = qsub(i,j) - qqsub
                QSUBDRY(i,j) = QSUBDRY(i,j) - qqsub
                QSUBDRYT = QSUBDRYT - qqsub
#ifdef MPP_LAND
            else if ((j.eq.(yy-1)).AND.(beta.gt.0.)  &
                .and. (up_id.lt.0) ) then
#else
            else if ((j.eq.(yy-1)).AND.(beta.gt.0.)) then
#endif
                qsub(i,j+1) = qsub(i,j+1) + qqsub
                QSUBDRY(i,j+1) = QSUBDRY(i,j+1) + qqsub
                QSUBDRYT = QSUBDRYT + qqsub
            end if

            999       continue

                !! End loop to route sfc water in y-direction
        end do
    end do

#ifdef MPP_LAND
    call MPP_LAND_UB_COM(qsub,XX,YY,99)
    call MPP_LAND_UB_COM(QSUBDRY,XX,YY,99)
#endif

    return
    !DJG------------------------------------------------------------
end subroutine ROUTE_SUBSURFACE2
!DJG------------------------------------------------------------

#ifdef MPP_LAND
!===================================================================================================
! phase 49 (HYDRT): device path of subsurfaceRouting (SUBRTSWCRT = 1; rt_option 1 = steepest descent,
! the only option SUBSFC_RTNG runs). Selected in SubsurfaceRouting_drv (Noah_distr_routing.F90).
! Same statement sequence as subsurfaceRouting -> FINDZWAT -> SUBSFC_RTNG -> ROUTE_SUBSURFACE1:
!   FINDZWAT_dev       : one thread per fine column (collapse(2)), layer loops sequential.
!   ROUTE_SUBSURFACE1_dev: donor kernel (per cell: GETSUB8 inlined, qqsub, own qsub(i,j)) + receiver
!                        GATHER kernel for qsub_tmp / QSUBDRY_tmp (real*8) in the serial donor order;
!                        QSUBDRYT summed on the host in serial order over the only cells that can
!                        contribute (donors next to the patch edge, packed by the donor kernel).
!   SUBSFC_UPDATE_dev  : soil-moisture update loop, one thread per fine column.
! Locals CWATAVAIL / SATLYRCHK -> persistent allocatable scratch (managed). hydro_stop -> first bad cell
! in serial order via reduction(min), message + hydro_stop on the host. HYDRO_D builds use the host path.
! ZWATTABLRTTMP (written, never read) is not kept.
!===================================================================================================
subroutine subsurfaceRouting_dev ( subrt_data, subrt_static, subrt_input, subrt_output)
    use module_mpp_land, only:  mpp_land_com_grp_dev, hdv_nil4, hdv_nil8, hdv_nili
    use module_subsurface_data
    use module_subsurface_static_data
    use module_subsurface_input
    use module_subsurface_output
    implicit none
    type (subsurface_struct), intent(inout) :: subrt_data
    type (subsurface_static_interface), intent(inout) :: subrt_static
    type (subsurface_input_interface), intent(inout) :: subrt_input
    type (subsurface_output_interface), intent(inout) :: subrt_output

    real,    allocatable, dimension(:,:), save :: CWATAVAIL
    integer, allocatable, dimension(:,:), save :: SATLYRCHK
    integer :: ixrt, jxrt, nsoil, i
    REAL :: SUBDT

    ixrt  = subrt_static%ixrt
    jxrt  = subrt_static%jxrt
    nsoil = subrt_static%NSOIL
    if (allocated(CWATAVAIL)) then
       if (size(CWATAVAIL,1) .ne. ixrt .or. size(CWATAVAIL,2) .ne. jxrt) deallocate(CWATAVAIL, SATLYRCHK)
    end if
    if (.not. allocated(CWATAVAIL)) allocate(CWATAVAIL(ixrt,jxrt), SATLYRCHK(ixrt,jxrt))

    ! CWATAVAIL = 0. and SATLYRCHK = 0 are done per cell inside FINDZWAT_dev (every cell is visited)
    CALL FINDZWAT_dev(ixrt, jxrt, nsoil, &
        subrt_data%grid_transform%smcrt, &
        subrt_data%grid_transform%smcmaxrt, &
        subrt_data%grid_transform%smcrefrt, &
        subrt_data%grid_transform%smcwltrt, subrt_data%properties%zsoil, SATLYRCHK, subrt_data%properties%zwattablrt, &
        CWATAVAIL, subrt_data%properties%sldpth)
    ! FIX49: zwattablrt and SATLYRCHK in one coalesced device halo exchange. The CWATAVAIL halo of the
    ! host routine is not done here: CWATAVAIL is local to this routine and its only reader,
    ! ROUTE_SUBSURFACE1_dev, reads it at the donor cell i=2..XX-1, j=2..YY-1 only (never a halo line).
    call MPP_LAND_COM_GRP_DEV(ixrt, jxrt, 99, 1,subrt_data%properties%zwattablrt, 0,hdv_nil4, 0,hdv_nil4, &
                              0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil8, 0,hdv_nil8, 1,SATLYRCHK)

    !Z. Cui: SUBDT initialisation as in SUBSFC_RTNG
    SUBDT = subrt_static%dt                !-- initialize the routing timestep to DT

    CALL ROUTE_SUBSURFACE1_dev(subrt_data%properties%distance_to_neighbor, &
                           subrt_data%properties%zwattablrt, &
                           subrt_data%properties%lksatrt, subrt_data%properties%nexprt, &
                           subrt_data%properties%soldeprt, &
                           ixrt, jxrt, &
                           subrt_data%properties%surface_slope, &
                           subrt_data%properties%max_surface_slope_index, &
                           CWATAVAIL, SUBDT, &
                           subrt_data%state%qsubbdryrt, subrt_data%state%qsubbdrytrt, &
                           subrt_data%state%qsubrt)

    CALL SUBSFC_UPDATE_dev(ixrt, jxrt, nsoil, &
                           subrt_data%grid_transform%smcrt, &
                           subrt_data%grid_transform%smcmaxrt, &
                           subrt_data%grid_transform%smcrefrt, &
                           subrt_data%properties%sldpth, &
                           subrt_data%state%qsubrt, &
                           subrt_data%properties%distance_to_neighbor, &
                           SATLYRCHK, subrt_input%infiltration_excess, SUBDT)

    ! FIX49: all nsoil layers of smcrt in one coalesced device halo exchange
    call MPP_LAND_COM_GRP_DEV(ixrt, jxrt, 99, nsoil,subrt_data%grid_transform%smcrt, 0,hdv_nil4, 0,hdv_nil4, &
                              0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil8, 0,hdv_nil8, 0,hdv_nili)

end subroutine subsurfaceRouting_dev

!---------------------------------------------------------------------------------------------------
SUBROUTINE FINDZWAT_dev(IXRT,JXRT,NSOIL,SMCRT,SMCMAXRT,SMCREFRT, &
        SMCWLTRT,ZSOIL,SATLYRCHK,ZWATTABLRT,CWATAVAIL,&
        SLDPTH)
    IMPLICIT NONE
    INTEGER, INTENT(IN) :: IXRT,JXRT,NSOIL
    REAL, INTENT(IN), DIMENSION(IXRT,JXRT,NSOIL) :: SMCMAXRT
    REAL, INTENT(IN), DIMENSION(IXRT,JXRT,NSOIL) :: SMCREFRT
    REAL, INTENT(IN), DIMENSION(IXRT,JXRT,NSOIL) :: SMCRT
    REAL, INTENT(IN), DIMENSION(IXRT,JXRT,NSOIL) :: SMCWLTRT
    REAL, INTENT(IN), DIMENSION(NSOIL)        :: ZSOIL
    REAL, INTENT(IN), DIMENSION(NSOIL)        :: SLDPTH
    REAL, INTENT(OUT), DIMENSION(IXRT,JXRT)   :: ZWATTABLRT
    REAL, INTENT(OUT), DIMENSION(IXRT,JXRT)   :: CWATAVAIL
    INTEGER, INTENT(OUT), DIMENSION(IXRT,JXRT) :: SATLYRCHK
    INTEGER :: KK,i,j

    !$acc parallel loop gang vector collapse(2) default(present) async(1) private(KK)
    DO J=1,JXRT
        DO I=1,IXRT

            SATLYRCHK(I,J) = 0  !set flag for sat. layers
            CWATAVAIL(I,J) = 0.  !set wat avail for subsfc rtng = 0.

            ! Loop through soil layers from bottom to top
            !$acc loop seq
            DO KK=NSOIL,1,-1
                IF ( (SMCRT(I,J,KK).GE.SMCREFRT(I,J,KK)).AND.(SMCREFRT(I,J,KK) &
                        .GT.SMCWLTRT(I,J,KK)) ) THEN
                    IF((SATLYRCHK(I,J).EQ.KK+1) .OR. (KK.EQ.NSOIL) ) SATLYRCHK(I,J) = KK
                END IF
            END DO

            IF (SATLYRCHK(I,J).ne.0) then
                IF (SATLYRCHK(I,J).ne.1) then  ! soil column is partially sat.
                    ZWATTABLRT(I,J) = -ZSOIL(SATLYRCHK(I,J)-1)
                ELSE  ! soil column is fully saturated to sfc.
                    ZWATTABLRT(I,J) = 0.
                END IF
                !$acc loop seq
                DO KK=SATLYRCHK(I,J),NSOIL
                    CWATAVAIL(I,J) = CWATAVAIL(I,J)+(SMCRT(I,J,KK)- &
                        SMCREFRT(I,J,KK))*SLDPTH(KK)
                END DO
            ELSE  ! no saturated layers...
                ZWATTABLRT(I,J) = -ZSOIL(NSOIL)
                SATLYRCHK(I,J) = NSOIL + 1
            END IF

        END DO
    END DO
    !$acc wait(1)
END SUBROUTINE FINDZWAT_dev

!---------------------------------------------------------------------------------------------------
SUBROUTINE ROUTE_SUBSURFACE1_dev(dist, z, latksat, nexp, soldep, &
                             XX, YY, SO8RT, SO8RT_D, &
                             CWATAVAIL, SUBDT, QSUBDRY, QSUBDRYT, qsub)
   use module_mpp_land, only: left_id, down_id, right_id, up_id, &
                              mpp_land_com_grp_dev, hdv_nil4, hdv_nil8, hdv_nili
   use module_hydro_stop, only:HYDRO_stop
   implicit none
   integer, intent(in) :: XX,YY
   real, intent(in), dimension(XX,YY,9)    :: dist ! distance to neighbor cells (m)
   real, intent(in), dimension(XX,YY)      :: z ! depth to water table (m)
   real, intent(in), dimension(XX,YY)      :: latksat
   real, intent(in), dimension(XX,YY)      :: nexp ! latksat decay coefficient
   real, intent(in), dimension(XX,YY)      :: soldep ! soil depth (m)
   real, intent(in), dimension(XX,YY,8)    :: SO8RT ! terrain slope in all directions (m/m)
   integer, intent(in), dimension(XX,YY,3) :: SO8RT_D ! steepest terrain slope cell (i, j, index)
   real, intent(in), dimension(XX,YY)      :: CWATAVAIL ! water available for routing (m)
   real, intent(in)                        :: SUBDT ! subsurface routing timestep (s)
   real, intent(inout), dimension(XX,YY)   :: QSUBDRY ! subsurface flow at domain boundary (m3/s)
   real, intent(inout)                     :: QSUBDRYT
   real, intent(out), dimension(XX,YY)     :: qsub ! subsurface flow outside of cell (m3/s)

   real*8,  allocatable, dimension(:,:), save :: qsub_tmp, QSUBDRY_tmp ! temp trackers for fluxes (m3/s)
   real,    allocatable, dimension(:,:), save :: dq      ! donor flux qqsub
   integer, allocatable, dimension(:,:), save :: dcode   ! donor target code (1..9) + 16 if boundary
   real,    allocatable, dimension(:),   save :: pval    ! edge-donor fluxes, packed in serial order
   integer, allocatable, dimension(:),   save :: pflg
   integer :: i, j, firstbad, fcode, np

   if (allocated(dq)) then
      if (size(dq,1) .ne. XX .or. size(dq,2) .ne. YY) &
         deallocate(qsub_tmp, QSUBDRY_tmp, dq, dcode, pval, pflg)
   end if
   if (.not. allocated(dq)) then
      np = 2*XX + 2*YY
      allocate(qsub_tmp(XX,YY), QSUBDRY_tmp(XX,YY), dq(XX,YY), dcode(XX,YY), pval(np), pflg(np))
   end if

   call hyd_rs1_donor_k(dist, z, latksat, nexp, soldep, XX, YY, SO8RT, SO8RT_D, CWATAVAIL, SUBDT, qsub, &
                    dq, dcode, pval, pflg, left_id, right_id, down_id, up_id, firstbad)
   call hyd_rs1_gather_k(XX, YY, dq, dcode, qsub_tmp, QSUBDRY_tmp)
   !$acc wait(1)

   if (firstbad .ne. huge(0)) then
      fcode = mod(firstbad, 8)
      j = (firstbad/8) / XX + 1
      i = mod(firstbad/8, XX) + 1
      if (fcode .eq. 1) then
         write(6,*) "FATAL ERROR: dist(i,j,index) is <= zero "
         call hydro_stop("In ROUTE_SUBSURFACE1() - dist(i,j,index) is <= zero ")
      else if (fcode .eq. 2) then
         call hydro_stop("In ROUTE_SUBSURFACE1() - soldep is = zero")
      else if (fcode .eq. 3) then
         print *, "hsub<0 at gridcell...", i,j,z(i+1,j),z(i,j), soldep(i,j)
         call hydro_stop("In ROUTE_SUBSURFACE1() - hsub<0 at gridcell ")
      else
         print*, "FATAL ERROR: qqsub should be negative, qqsub =",dq(i,j), i,j,z(i,j)
         print*, "soldep =", soldep(i,j), "nexp=",nexp(i,j)
         call hydro_stop("In ROUTE_SUBSURFACE1() - qqsub should be negative")
      end if
   end if

   ! Add to total BOUNDARY qsub in the serial (j, then i) donor order. Only donors next to the patch
   ! edge (j=2, j=YY-1, i=2, i=XX-1) can reach a boundary cell; all other donors add nothing.
   do j = 2, YY-1
      if (j .eq. 2 .or. j .eq. YY-1) then
         np = 0
         if (j .ne. 2) np = XX
         do i = 2, XX-1
            if (pflg(np+i) .ne. 0) QSUBDRYT = QSUBDRYT + pval(np+i)
         end do
      else
         if (pflg(2*XX+j) .ne. 0) QSUBDRYT = QSUBDRYT + pval(2*XX+j)
         if (XX-1 .gt. 2) then
            if (pflg(2*XX+YY+j) .ne. 0) QSUBDRYT = QSUBDRYT + pval(2*XX+YY+j)
         end if
      end if
   end do

   ! FIX49: qsub_tmp and QSUBDRY_tmp (sum mode) in one coalesced device halo exchange
   call MPP_LAND_COM_GRP_DEV(XX, YY, 1, 0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil4, &
                             0,hdv_nil4, 1,qsub_tmp, 1,QSUBDRY_tmp, 0,hdv_nili)

   ! Sum grids to get net of self and neighbor fluxes after looping through all cells
   call hyd_rs1_final_k(XX, YY, qsub, qsub_tmp, QSUBDRY, QSUBDRY_tmp)

   ! FIX49: qsub and QSUBDRY in one coalesced device halo exchange
   call MPP_LAND_COM_GRP_DEV(XX, YY, 99, 1,qsub, 1,QSUBDRY, 0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil4, &
                             0,hdv_nil4, 0,hdv_nil8, 0,hdv_nil8, 0,hdv_nili)

end subroutine ROUTE_SUBSURFACE1_dev

! donor kernel: statements of the ROUTE_SUBSURFACE1 (i,j) loop body with GETSUB8/GETSUB8DIR inlined
! (same neighbour order N, NE, E, SE, S, SW, W, NW and the same expressions); the scatter-adds into
! qsub_tmp/QSUBDRY_tmp and the QSUBDRYT update are recorded per donor (dq, dcode, pval/pflg).
SUBROUTINE hyd_rs1_donor_k(dist, z, latksat, nexp, soldep, XX, YY, SO8RT, SO8RT_D, CWATAVAIL, SUBDT, qsub, &
                       dq, dcode, pval, pflg, lid, rid, dnid, upid, firstbad)
   implicit none
   integer, intent(in) :: XX,YY, lid, rid, dnid, upid
   real, intent(in), dimension(XX,YY,9)    :: dist
   real, intent(in), dimension(XX,YY)      :: z, latksat, nexp, soldep, CWATAVAIL
   real, intent(in), dimension(XX,YY,8)    :: SO8RT
   integer, intent(in), dimension(XX,YY,3) :: SO8RT_D
   real, intent(in)                        :: SUBDT
   real, dimension(XX,YY)                  :: qsub
   real, dimension(XX,YY)                  :: dq
   integer, dimension(XX,YY)               :: dcode
   real, dimension(2*XX+2*YY)              :: pval
   integer, dimension(2*XX+2*YY)           :: pflg
   integer, intent(out)                    :: firstbad

   integer, parameter, dimension(8) :: ndi = (/ 0,  1,  1,  1,  0, -1, -1, -1 /)
   integer, parameter, dimension(8) :: ndj = (/ 1,  1,  0, -1, -1, -1,  0,  1 /)
   integer :: i, j, IXX0, JYY0, index, neighIndx, neighI, neighJ, code, edge, mybad, lin
   real    :: beta, hh, gamma, ksat, qqsub, waterToRoute, dzdx, nbeta

   firstbad = huge(0)
   !$acc parallel loop gang vector collapse(2) default(present) async(1) reduction(min:firstbad) &
   !$acc   private(IXX0, JYY0, index, neighIndx, neighI, neighJ, code, edge, mybad, lin, &
   !$acc           beta, hh, gamma, ksat, qqsub, waterToRoute, dzdx, nbeta)
   do j=2,YY-1 ! start j loop
      do i=2,XX-1 ! start i loop
         mybad = huge(0)
         lin = (j-1)*XX + (i-1)
         code = 0
         edge = 0
         qqsub = 0.

         ! Set initial guess values for steepest slope neighbor based on terrain
         IXX0 = SO8RT_D(i,j,1)
         JYY0 = SO8RT_D(i,j,2)
         index = SO8RT_D(i,j,3)

         ! GETSUB8 (inlined): maxneighSlp = -1, then GETSUB8DIR for the 8 neighbours in order
         beta = -1
         !$acc loop seq
         do neighIndx = 1, 8
            neighI = i + ndi(neighIndx)
            neighJ = j + ndj(neighIndx)
            dzdx = ( z(i,j) - z(neighI,neighJ) ) / dist(i,j,neighIndx)
            nbeta = SO8RT(i,j,neighIndx) - dzdx
            if ( beta < nbeta ) then
               IXX0 = neighI
               JYY0 = neighJ
               beta = nbeta
               index = neighIndx
            end if
         end do

         if (dist(i,j,index) .le. 0) then
            if (mybad .eq. huge(0)) mybad = lin*8 + 1
         endif
         if (soldep(i,j) .eq. 0) then
            if (mybad .eq. huge(0)) mybad = lin*8 + 2
         endif

         if (beta .gt. 0) then            !if-then for flux calc
            if (beta .lt. 1E-20 ) then
               beta = 1E-20
            endif

            ! Do the rest if the lowest grid can be found.
            hh = ( 1 - ( z(i,j) / soldep(i,j) ) ) ** nexp(i,j)
            ksat = latksat(i,j)

            if (hh .lt. 0.) then
               if (mybad .eq. huge(0)) mybad = lin*8 + 3
            endif

            ! Calculate flux from cell
            gamma = -1.0 * ( (dist(i,j,index) * ksat * soldep(i,j)) / nexp(i,j) ) * beta
            qqsub = gamma * hh

            waterToRoute = ABS(qqsub) / dist(i,j,9) * SUBDT
            if ( (qqsub .le. 0.0) .and. (CWATAVAIL(i,j) .lt. waterToRoute) ) THEN
               qqsub = -1.0 * CWATAVAIL(i,j) * dist(i,j,9) / SUBDT
            endif

            ! Remove from cell qsub to track net fluxes over full i, j loop
            qsub(i,j) = qsub(i,j) + qqsub
            ! neighbour (ixx0,jyy0) receives -qqsub: recorded as target code (gathered later)
            code = (JYY0-j+1)*3 + (IXX0-i+1) + 1

            if (qqsub .gt. 0) then
               if (mybad .eq. huge(0)) mybad = lin*8 + 4
            endif

            ! Make boundary adjustments if cells are on edge of local domain
            if ( ((ixx0.eq.XX).and.(rid .lt. 0)) .or. &
               ((ixx0.eq.1) .and.(lid  .lt. 0)) .or. &
               ((jyy0.eq.1) .and.(dnid  .lt. 0)) .or. &
               ((JYY0.eq.YY).and.(upid    .lt. 0)) ) then
               edge = 1
               code = code + 16
            endif

         endif  ! end if for flux calc

         dq(i,j) = qqsub
         dcode(i,j) = code
         if (j .eq. 2) then
            pval(i) = qqsub
            pflg(i) = edge
         end if
         if (j .eq. YY-1) then
            pval(XX+i) = qqsub
            pflg(XX+i) = edge
         end if
         if (i .eq. 2) then
            pval(2*XX+j) = qqsub
            pflg(2*XX+j) = edge
         end if
         if (i .eq. XX-1) then
            pval(2*XX+YY+j) = qqsub
            pflg(2*XX+YY+j) = edge
         end if
         firstbad = min(firstbad, mybad)

      end do  ! end i loop
   end do   ! end j loop
END SUBROUTINE hyd_rs1_donor_k

! receiver gather: qsub_tmp(p,q) / QSUBDRY_tmp(p,q) start from 0 and take, in the serial donor order
! (j ascending, then i ascending: (p-1,q-1),(p,q-1),(p+1,q-1),(p-1,q),(p,q),(p+1,q),(p-1,q+1),(p,q+1),
! (p+1,q+1)), exactly the operations the serial loop applied to element (p,q):
!   qsub_tmp - qqsub, and for a boundary target also qsub_tmp + qqsub and QSUBDRY_tmp + qqsub.
! Donors are only i=2..XX-1, j=2..YY-1 and every target is one of the 8 neighbours -> identical sums.
SUBROUTINE hyd_rs1_gather_k(XX, YY, dq, dcode, qsub_tmp, QSUBDRY_tmp)
   implicit none
   integer, intent(in) :: XX, YY
   real, intent(in), dimension(XX,YY)    :: dq
   integer, intent(in), dimension(XX,YY) :: dcode
   real*8, dimension(XX,YY)              :: qsub_tmp, QSUBDRY_tmp
   integer :: p, q, di, dj, i, j, c
   real*8  :: acc, accb

   !$acc parallel loop gang vector collapse(2) default(present) async(1) private(di, dj, i, j, c, acc, accb)
   do q = 1, YY
      do p = 1, XX
         acc  = 0.
         accb = 0.
         !$acc loop seq
         do dj = -1, 1
            !$acc loop seq
            do di = -1, 1
               i = p + di
               j = q + dj
               if (i .lt. 2 .or. i .gt. XX-1 .or. j .lt. 2 .or. j .gt. YY-1) cycle
               c = dcode(i,j)
               if (c .eq. 0) cycle
               if (mod(c,16) .ne. (1-dj)*3 + (1-di) + 1) cycle
               acc = acc - dq(i,j)
               if (c .ge. 16) then
                  acc  = acc + dq(i,j)
                  accb = accb + dq(i,j)
               end if
            end do
         end do
         qsub_tmp(p,q)    = acc
         QSUBDRY_tmp(p,q) = accb
      end do
   end do
END SUBROUTINE hyd_rs1_gather_k

SUBROUTINE hyd_rs1_final_k(XX, YY, qsub, qsub_tmp, QSUBDRY, QSUBDRY_tmp)
   implicit none
   integer, intent(in) :: XX, YY
   real, dimension(XX,YY)               :: qsub, QSUBDRY
   real*8, intent(in), dimension(XX,YY) :: qsub_tmp, QSUBDRY_tmp
   integer :: i, j
   !$acc parallel loop gang vector collapse(2) default(present) async(1)
   do j = 1, YY
      do i = 1, XX
         qsub(i,j) = qsub(i,j) + qsub_tmp(i,j)
         QSUBDRY(i,j) = QSUBDRY(i,j) + QSUBDRY_tmp(i,j)
      end do
   end do
   !$acc wait(1)
END SUBROUTINE hyd_rs1_final_k

!---------------------------------------------------------------------------------------------------
! soil moisture update of SUBSFC_RTNG (loop DO I / DO J, cells independent), one thread per column.
SUBROUTINE SUBSFC_UPDATE_dev(IXRT, JXRT, NSOIL, smcrt, smcmaxrt, smcrefrt, sldpth, qsubrt, dist, &
                             SATLYRCHK, infiltration_excess, SUBDT)
    use module_hydro_stop, only:HYDRO_stop
    IMPLICIT NONE
    INTEGER, INTENT(IN) :: IXRT, JXRT, NSOIL
    REAL, DIMENSION(IXRT,JXRT,NSOIL) :: smcrt
    REAL, INTENT(IN), DIMENSION(IXRT,JXRT,NSOIL) :: smcmaxrt, smcrefrt
    REAL, INTENT(IN), DIMENSION(NSOIL) :: sldpth
    REAL, INTENT(IN), DIMENSION(IXRT,JXRT) :: qsubrt
    REAL, INTENT(IN), DIMENSION(IXRT,JXRT,9) :: dist
    INTEGER, INTENT(IN), DIMENSION(IXRT,JXRT) :: SATLYRCHK
    REAL, DIMENSION(IXRT,JXRT) :: infiltration_excess
    REAL, INTENT(IN) :: SUBDT
    INTEGER :: I, J, KK, firstbad, mybad
    REAL    :: SUBFLO, WATAVAIL

    firstbad = huge(0)
    !$acc parallel loop gang vector collapse(2) default(present) async(1) private(KK, SUBFLO, WATAVAIL, mybad) &
    !$acc   reduction(min:firstbad)
    DO I=1,IXRT
        DO J=1,JXRT
            mybad = huge(0)

            SUBFLO = qsubrt(i,j) / dist(i,j,9) * SUBDT !Convert qsubrt from m^3/s to m

            WATAVAIL = 0.  !Initialize to 0. for every cell...

            IF (SUBFLO.GT.0) THEN ! Increase soil moist for +SUBFLO (Inflow)

                ! Loop through soil layers from bottom to top
                !$acc loop seq
                DO KK=NSOIL,1,-1

                    ! Check for saturated layers
                    IF (smcrt(I,J,KK) .GE. smcmaxrt(I,J,KK)) THEN
                        IF (smcrt(I,J,KK) .GT. smcmaxrt(I,J,KK)) THEN
                            if (mybad .eq. huge(0)) mybad = (I-1)*JXRT + (J-1)
                        ELSE
                        END IF
                    ELSE
                        WATAVAIL = (smcmaxrt(I,J,KK)-smcrt(I,J,KK))*sldpth(KK)
                        IF (WATAVAIL.GE.SUBFLO) THEN
                            smcrt(I,J,KK) = smcrt(I,J,KK) + SUBFLO/sldpth(KK)
                            SUBFLO = 0.
                        ELSE
                            SUBFLO = SUBFLO - WATAVAIL
                            smcrt(I,J,KK) = smcmaxrt(I,J,KK)
                        END IF
                    END IF

                    IF (SUBFLO.EQ.0.) EXIT

                END DO      ! END DO FOR SOIL LAYERS

                ! If all layers sat. add remaining subflo to infilt. excess...
                IF (KK.eq.0.AND.SUBFLO.gt.0.) then
                    infiltration_excess(I,J) = infiltration_excess(I,J) + SUBFLO*1000.    !Units = mm
                    SUBFLO=0.
                END IF

            ELSE IF (SUBFLO.LT.0) THEN    ! Decrease soil moist for -SUBFLO (Drainage)

                !$acc loop seq
                DO KK=SATLYRCHK(I,J),NSOIL
                    WATAVAIL = (smcrt(I,J,KK) - smcrefrt(I,J,KK)) * sldpth(KK)
                    IF (WATAVAIL.GE.ABS(SUBFLO)) THEN
                        smcrt(I,J,KK) = smcrt(I,J,KK) + SUBFLO/sldpth(KK)
                        SUBFLO=0.
                    ELSE     ! Since subflo is small on a time-step following is unlikely...
                        smcrt(I,J,KK) = smcrefrt(I,J,KK)
                        SUBFLO=SUBFLO+WATAVAIL
                    END IF
                    IF (SUBFLO.EQ.0.) EXIT
                END DO  ! END DO FOR SOIL LAYERS

                !DJG Error trap...
                if(abs(subflo) .le. 1.E-7 )  subflo = 0.0  !truncate residual to 1E-7 prec.

            END IF  ! end if for +/- SUBFLO soil moisture accounting...

            firstbad = min(firstbad, mybad)
        END DO        ! END DO X dim
    END DO          ! END DO Y dim
    !$acc wait(1)

    if (firstbad .ne. huge(0)) then
        I = firstbad / JXRT + 1
        J = mod(firstbad, JXRT) + 1
        print *, "FATAL ERROR: Subsfc acct. SMCMAX exceeded... (GPU path, i,j)", i, j
        call hydro_stop("In SUBSFC_RTNG() - SMCMAX exceeded")
    end if
END SUBROUTINE SUBSFC_UPDATE_dev
#endif
