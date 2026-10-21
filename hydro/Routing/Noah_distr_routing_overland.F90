!DJG ------------------------------------------------
!DJG   SUBROUTINE OverlandRouting
!DJG ------------------------------------------------

!subroutine OverlandRouting (DT, DTRT_TER, rt_option, ixrt, jxrt,LAKE_MSKRT, &
    !           INFXSUBRT, RETDEPRT,OVROUGHRT,SOXRT, SOYRT, SFCHEADSUBRT,DHRT, &
    !           CH_NETRT, QSTRMVOLRT,LAKE_INFLORT,QBDRYRT, &
    !           QSTRMVOLTRT,QBDRYTRT, LAKE_INFLOTRT, q_sfcflx_x,q_sfcflx_y, &
    !           dist, SO8RT, SO8RT_D, &
    !           SMCTOT2,suminfxs1,suminfxsrt,smctot1,dsmctot )


subroutine OverlandRouting( &
    ovrt_data, & ! overland data structure
    DT, &
    DTRT_TER, &
    rt_option, &
    ixrt, &       ! routing grid x size
    jxrt, &      ! routing grid y size
    q_sfcflx_x, &! accumulated x flux
    q_sfcflx_y  &! accumulated y flux
    )
#ifdef MPP_LAND
    use module_mpp_land, only:  mpp_land_max_int1,  sum_real1, my_id, io_id, numprocs
    use overland_data
#endif
    implicit none

    type (overland_struct), intent(inout) :: ovrt_data
    REAL, INTENT(IN) :: DT, DTRT_TER
    integer, INTENT(IN) :: ixrt, jxrt, rt_option
    !REAL, INTENT(out), DIMENSION(IXRT,JXRT)   :: SFCHEADSUBRT  ! moved into overland_data%control
    real, dimension(IXRT,JXRT), intent(inout) :: q_sfcflx_x,q_sfcflx_y

    ! REMOVED VARIABLES
    !INTEGER, INTENT(INOUT), DIMENSION(IXRT,JXRT) :: LAKE_MSKRT

    !REAL, INTENT(IN), DIMENSION(IXRT,JXRT)   :: INFXSUBRT,  &
        !          RETDEPRT,OVROUGHRT,SOXRT, SOYRT
    !REAL, INTENT(OUT), DIMENSION(IXRT,JXRT) :: SFCHEADSUBRT,DHRT
    !INTEGER, INTENT(IN), DIMENSION(IXRT,JXRT) :: CH_NETRT
    !REAL, INTENT(INOUT), DIMENSION(IXRT,JXRT) :: QSTRMVOLRT,LAKE_INFLORT,QBDRYRT, &
        !         QSTRMVOLTRT,QBDRYTRT, LAKE_INFLOTRT, q_sfcflx_x,q_sfcflx_y

    !REAL, INTENT(IN), DIMENSION(IXRT,JXRT,9):: dist
    !REAL, INTENT(IN), DIMENSION(IXRT,JXRT,8)  :: SO8RT
    !INTEGER SO8RT_D(IXRT,JXRT,3)

    integer  :: i,j


    !real            :: smctot2,smctot1,dsmctot
    !real            :: suminfxsrt,suminfxs1
    ! local variable
    real            :: chan_in1,chan_in2
    real            :: lake_in1,lake_in2
    real            :: qbdry1,qbdry2
    integer :: sfcrt_flag



    !DJG Third, Call Overland Flow Routing Routine...
#ifdef HYDRO_D
    print *, "Beginning OV_routing..."
    print *, "Routing method is ",rt_option, " direction."
#endif

    !DJG debug...OV Routing...
    ovrt_data%mass_balance%pre_infiltration_excess = 0.
    chan_in1=0.
    lake_in1=0.
    qbdry1=0.
    do i=1,IXRT
        do j=1,JXRT
            ovrt_data%mass_balance%pre_infiltration_excess = &
                ovrt_data%mass_balance%pre_infiltration_excess + ( ovrt_data%control%infiltration_excess(I,J)/float(IXRT*JXRT) )
            chan_in1 = chan_in1 + ( ovrt_data%streams_and_lakes%surface_water_to_channel(I,J)/float(IXRT*JXRT) )
            lake_in1 = lake_in1 + ( ovrt_data%streams_and_lakes%surface_water_to_lake(I,J)/float(IXRT*JXRT) )
            qbdry1 = qbdry1 + ( ovrt_data%control%boundary_flux(I,J)/float(IXRT*JXRT) )
        end do
    end do

#ifdef MPP_LAND
    ! not tested
    CALL sum_real1(ovrt_data%mass_balance%pre_infiltration_excess)
    CALL sum_real1(chan_in1)
    CALL sum_real1(lake_in1)
    CALL sum_real1(qbdry1)
    ovrt_data%mass_balance%pre_infiltration_excess = ovrt_data%mass_balance%pre_infiltration_excess/float(numprocs)
    chan_in1 = chan_in1/float(numprocs)
    lake_in1 = lake_in1/float(numprocs)
    qbdry1 = qbdry1/float(numprocs)
#endif


    !DJG.7.20.2007 - Global check for infxs>retdep & skip if not...(set sfcrt_flag)
    !DJG.7.20.2007 - this check will skip ov rtng when no flow is present...

    sfcrt_flag = 0

    do j=1,jxrt
        do i=1,ixrt
            if( ovrt_data%control%infiltration_excess(i,j) .gt. ovrt_data%properties%retention_depth(i,j) ) then
                sfcrt_flag = 1
                exit
            end if
        end do
        if(sfcrt_flag .eq. 1) exit
    end do

#ifdef MPP_LAND
    call mpp_land_max_int1(sfcrt_flag)
#endif
    !DJG.7.20.2007 - Global check for infxs>retdep & skip if not...(IF)

    if (sfcrt_flag.eq.1) then  !If/then for sfc_rt check...
#ifdef HYDRO_D
        write(6,*) "calling OV_RTNG "
#endif
        CALL OV_RTNG(           &
            ovrt_data, &
            DT,                   &
            DTRT_TER,             &
            IXRT,                 &
            JXRT,                 &
            rt_option,            &
            q_sfcflx_x,           &
            q_sfcflx_y)
    else
        ovrt_data%control%surface_water_head_routing = ovrt_data%control%infiltration_excess
#ifdef HYDRO_D
        print *, "No water to route overland..."
#endif
    end if  !Endif for sfc_rt check...

    !DJG.7.20.2007 - Global check for infxs>retdep & skip if not...(ENDIF)

#ifdef HYDRO_D
    print *, "OV routing called and returned..."
#endif

    !DJG Debug...OV Routing...
    ovrt_data%mass_balance%post_infiltration_excess = 0.
    chan_in2=0.
    lake_in2=0.
    qbdry2=0.
    do i=1,IXRT
        do j=1,JXRT
            ovrt_data%mass_balance%post_infiltration_excess = &
                ovrt_data%mass_balance%post_infiltration_excess + (ovrt_data%control%surface_water_head_routing(I,J)/float(IXRT*JXRT))
            chan_in2=chan_in2 + (ovrt_data%streams_and_lakes%surface_water_to_channel(I,J)/float(IXRT*JXRT))
            lake_in2=lake_in2 + (ovrt_data%streams_and_lakes%surface_water_to_lake(I,J)/float(IXRT*JXRT))
            qbdry2=qbdry2 + (ovrt_data%control%boundary_flux(I,J)/float(IXRT*JXRT))
        end do
    end do
#ifdef MPP_LAND
    ! not tested
    CALL sum_real1(ovrt_data%mass_balance%post_infiltration_excess)
    CALL sum_real1(chan_in2)
    CALL sum_real1(lake_in2)
    CALL sum_real1(qbdry2)
    ovrt_data%mass_balance%post_infiltration_excess = ovrt_data%mass_balance%post_infiltration_excess/float(numprocs)
    chan_in2 = chan_in2/float(numprocs)
    lake_in2 = lake_in2/float(numprocs)
    qbdry2 = qbdry2/float(numprocs)
#endif

#ifdef HYDRO_D
#ifdef MPP_LAND
    if(my_id .eq. IO_id) then
#endif
        print *, "OV Routing Mass Bal: "
        print *, "WB_OV!InfxsDiff", ovrt_data%mass_balance%post_infiltration_excess - ovrt_data%mass_balance%pre_infiltration_excess
        print *, "WB_OV!Infxs1", ovrt_data%mass_balance%pre_infiltration_excess
        print *, "WB_OV!Infxs2", ovrt_data%mass_balance%post_infiltration_excess
        print *, "WB_OV!ChaninDiff", chan_in2-chan_in1
        print *, "WB_OV!Chanin1", chan_in1
        print *, "WB_OV!Chanin2", chan_in2
        print *, "WB_OV!LakeinDiff", lake_in2-lake_in1
        print *, "WB_OV!Lakein1", lake_in1
        print *, "WB_OV!Lakein2", lake_in2
        print *, "WB_OV!QbdryDiff", qbdry2-qbdry1
        print *, "WB_OV!Qbdry1", qbdry1
        print *, "WB_OV!Qbdry2", qbdry2
        print *, "WB_OV!Residual", (ovrt_data%mass_balance%post_infiltration_excess - ovrt_data%mass_balance%pre_infiltration_excess)&
            -(chan_in2-chan_in1) -(lake_in2 - lake_in1) - (qbdry2 - qbdry1)
#ifdef MPP_LAND
    endif
#endif
#endif


end subroutine OverlandRouting

!DJG ------------------------------------------------
!DJG   SUBROUTINE OV_RTNG
!DJG ------------------------------------------------

!SUBROUTINE OV_RTNG(DT,DTRT_TER,IXRT,JXRT,INFXSUBRT,      &
    !  SFCHEADSUBRT,DHRT,CH_NETRT,RETDEPRT,OVROUGHRT,      &
    !  QSTRMVOLRT,QBDRYRT,QSTRMVOLTRT,QBDRYTRT,SOXRT,     &
    !  SOYRT,dist,LAKE_MSKRT,LAKE_INFLORT,LAKE_INFLOTRT,  &
    !  SO8RT,SO8RT_D,rt_option,q_sfcflx_x,q_sfcflx_y)

subroutine ov_rtng( &
        ovrt_data, &
        DT, &
        DTRT_TER, &
        IXRT, &
        JXRT, &
        rt_option, &
        q_sfcflx_x, &
        q_sfcflx_y &
        )

    !yyww
#ifdef MPP_LAND
    use module_mpp_land, only: left_id,down_id,right_id, &
        up_id,mpp_land_com_real, my_id, &
        mpp_land_sync
#endif
    use overland_data
    IMPLICIT NONE

    !DJG --------DECLARATIONS----------------------------

    type (overland_struct), intent(inout) :: ovrt_data
    INTEGER, INTENT(IN)			:: IXRT,JXRT
    REAL, INTENT(IN)			:: DT,DTRT_TER
    integer, intent(in) :: rt_option

    !INTEGER, INTENT(IN), DIMENSION(IXRT,JXRT) :: CH_NETRT
    !INTEGER, INTENT(IN), DIMENSION(IXRT,JXRT) :: LAKE_MSKRT
    !REAL, INTENT(IN), DIMENSION(IXRT,JXRT)	:: INFXSUBRT
    !REAL, INTENT(IN), DIMENSION(IXRT,JXRT)	:: SOXRT
    !REAL, INTENT(IN), DIMENSION(IXRT,JXRT)	:: SOYRT
    !REAL, INTENT(IN), DIMENSION(IXRT,JXRT,9):: dist
    !REAL, INTENT(INOUT), DIMENSION(IXRT,JXRT)	:: RETDEPRT
    !REAL, INTENT(IN), DIMENSION(IXRT,JXRT)	:: OVROUGHRT

    !REAL, INTENT(OUT), DIMENSION(IXRT,JXRT)	:: SFCHEADSUBRT
    !REAL, INTENT(OUT), DIMENSION(IXRT,JXRT)	:: DHRT

    !REAL, INTENT(INOUT), DIMENSION(IXRT,JXRT) :: QSTRMVOLRT
    !REAL, INTENT(INOUT), DIMENSION(IXRT,JXRT) :: LAKE_INFLORT
    !REAL, INTENT(INOUT), DIMENSION(IXRT,JXRT) :: QBDRYRT
    REAL, INTENT(INOUT), DIMENSION(IXRT,JXRT) :: q_sfcflx_x,q_sfcflx_y
    !REAL, INTENT(INOUT)     :: QSTRMVOLTRT,QBDRYTRT,LAKE_INFLOTRT
    !REAL, INTENT(IN), DIMENSION(IXRT,JXRT,8)  :: SO8RT

    !DJG Local Variables

    INTEGER :: KRT,I,J,ct

    REAL, DIMENSION(IXRT,JXRT)	:: INFXS_FRAC
    REAL	:: DT_FRAC,SUM_INFXS,sum_head
    !INTEGER SO8RT_D(IXRT,JXRT,3), rt_option

    !DJG ----------------------------------------------------------------------
    ! DJG BEGIN 1-D or 2-D OVERLAND FLOW ROUTING LOOP
    !DJG ---------------------------------------------------------------------
    !DJG  Loop over 'routing time step'
    !DJG  Compute the number of time steps based on NOAH DT and routing DTRT_TER

    DT_FRAC=INT(DT/DTRT_TER)

#ifdef HYDRO_D
    write(6,*) "OV_RTNG  DT_FRAC, DT, DTRT_TER",DT_FRAC, DT, DTRT_TER
    write(6,*) "IXRT, JXRT = ",ixrt,jxrt
#endif

    !DJG NOTE: Applying all infiltration excess water at once then routing
    !DJG       Pre-existing SFHEAD gets combined with Precip. in the
    !DJG       calculation of INFXS1 during subroutine SRT.f.
    !DJG debug


    !DJG Assign all infiltration excess to surface head...
    ovrt_data%control%surface_water_head_routing=ovrt_data%control%infiltration_excess

    !DJG Divide infiltration excess over all routing time-steps
    !	     INFXS_FRAC=INFXSUBRT/(DT/DTRT_TER)

    !DJG Set flux accumulation fields to 0. before each loop...
    q_sfcflx_x = 0.
    q_sfcflx_y = 0.
    ct =0


    !DJG Execute routing time-step loop...


    DO KRT=1,DT_FRAC

        DO J=1,JXRT
            DO I=1,IXRT

                !DJG Removed 4_29_05, sfhead now updated in route_overland subroutine...
                !           SFCHEADSUBRT(I,J)=SFCHEADSUBRT(I,J)+DHRT(I,J)
                !!           SFCHEADSUBRT(I,J)=SFCHEADSUBRT(I,J)+DHRT(I,J)+INFXS_FRAC(I,J)
                !           DHRT(I,J)=0.

                !DJG ERROR Check...

                IF (ovrt_data%control%surface_water_head_routing(I,J).lt.0.) THEN
#ifdef HYDRO_D
                    print *, "ywcheck 2 ERROR!!!: Neg. Surface Head Value at (i,j):",    &
                        i,j,ovrt_data%control%surface_water_head_routing(I,J)
                    print *, "RETDEPRT(I,J) = ",ovrt_data%properties%retention_depth(I,J), "KRT=",KRT
                    print *, "INFXSUBRT(i,j)=",ovrt_data%control%infiltration_excess(i,j)
                    print *, "jxrt=",jxrt," ixrt=",ixrt
#endif
                END IF

                !DJG Remove surface water from channel cells
                !DJG Channel inflo cells specified as nonzeros from CH_NET
                !DJG 9/16/04  Channel Extractions Removed until stream model implemented...



                !yw            IF (CH_NETRT(I,J).ne.-9999) THEN
                IF (ovrt_data%streams_and_lakes%CH_NETRT(I,J).ge.0) THEN
                    ct = ct +1

                    !DJG Temporary test to up the retention depth of channel grid cells to 'soak'
                    !more water into valleys....set retdep = retdep*100 (=5 mm)

                    !	     RETDEPRT(I,J) = RETDEPRT(I,J) * 100.0    !DJG TEMP HARDWIRE!!!!
                    !	     RETDEPRT(I,J) = 10.0    !DJG TEMP HARDWIRE!!!!

                    ! AD hardwire to force channel retention depth to be 5mm.
                    ovrt_data%properties%retention_depth(I,J) = 5.0

                    IF (ovrt_data%control%surface_water_head_routing(I,J) .GT. ovrt_data%properties%retention_depth(I,J)) THEN
                        !!               QINFLO(CH_NET(I,J)=QINFLO(CH_NET(I,J)+SFCHEAD(I,J) - RETDEPRT(I,J)
                        ovrt_data%streams_and_lakes%accumulated_surface_water_to_channel = ovrt_data%streams_and_lakes%accumulated_surface_water_to_channel + &
                            (ovrt_data%control%surface_water_head_routing(I,J) - ovrt_data%properties%retention_depth(I,J))
                        ovrt_data%streams_and_lakes%surface_water_to_channel(I,J) = ovrt_data%streams_and_lakes%surface_water_to_channel(I,J) + &
                            (ovrt_data%control%surface_water_head_routing(I,J) - ovrt_data%properties%retention_depth(I,J))

                        ! if(QSTRMVOLRT(I,J) .gt. 0) then
                        !     print *, "QSTRVOL GT 0", QSTRMVOLRT(I,J),I,J
                        !  endif

                        ovrt_data%control%surface_water_head_routing(I,J) = ovrt_data%properties%retention_depth(I,J)
                    END IF
                END IF

                !DJG Lake inflow withdrawl from surface head...(4/29/05)


                IF (ovrt_data%streams_and_lakes%lake_mask(I,J) .gt. 0) THEN
                    IF (ovrt_data%control%surface_water_head_routing(I,J) .GT. ovrt_data%properties%retention_depth(I,J)) THEN
                        ovrt_data%streams_and_lakes%accumulated_surface_water_to_lake = ovrt_data%streams_and_lakes%accumulated_surface_water_to_lake + &
                            (ovrt_data%control%surface_water_head_routing(I,J) - ovrt_data%properties%retention_depth(I,J))
                        ovrt_data%streams_and_lakes%surface_water_to_lake(I,J) = ovrt_data%streams_and_lakes%surface_water_to_lake(I,J) + &
                            (ovrt_data%control%surface_water_head_routing(I,J)- ovrt_data%properties%retention_depth(I,J))
                        ovrt_data%control%surface_water_head_routing(I,J) = ovrt_data%properties%retention_depth(I,J)
                    END IF
                END IF



            END DO
        END DO

        !yw check         call MPP_LAND_COM_REAL(QSTRMVOLRT,IXRT,JXRT,99)
        !DJG----------------------------------------------------------------------
        !DJG CALL OVERLAND FLOW ROUTING SUBROUTINE
        !DJG----------------------------------------------------------------------

        !DJG Debug...


        if(rt_option .eq. 1) then
            CALL ROUTE_OVERLAND1(DTRT_TER, &
                ovrt_data%properties%distance_to_neighbor, &
                ovrt_data%control%surface_water_head_routing, &
                ovrt_data%control%DHRT, &
                ovrt_data%properties%surface_slope_x,   &
                ovrt_data%properties%surface_slope_y, &
                ovrt_data%properties%retention_depth, &
                ovrt_data%properties%roughness, &
                IXRT, JXRT, &
                ovrt_data%control%boundary_flux, &
                ovrt_data%control%boundary_flux_total,    &
                ovrt_data%properties%surface_slope, &
                ovrt_data%properties%max_surface_slope_index, &
                q_sfcflx_x, q_sfcflx_y)
        else
            CALL ROUTE_OVERLAND2(DTRT_TER, &
                ovrt_data%properties%distance_to_neighbor, &
                ovrt_data%control%surface_water_head_routing, &
                ovrt_data%control%DHRT, &
                ovrt_data%properties%surface_slope_x, &
                ovrt_data%properties%surface_slope_y, &
                ovrt_data%properties%retention_depth, &
                ovrt_data%properties%roughness, &
                IXRT, JXRT, &
                ovrt_data%control%boundary_flux, &
                ovrt_data%control%boundary_flux_total,  &
                q_sfcflx_x,q_sfcflx_y)
        end if

    END DO          ! END routing time steps

#ifdef HYDRO_D
    print *, "End of OV_routing call..."
#endif

    !----------------------------------------------------------------------
    ! END OVERLAND FLOW ROUTING LOOP
    !     CHANNEL ROUTING TO FOLLOW
    !----------------------------------------------------------------------

    !DJG ----------------------------------------------------------------
END SUBROUTINE OV_RTNG

!DJG ----------------------------------------------------------------

!DJG     SUBROUTINE ROUTE_OVERLAND1
!DJG ----------------------------------------------------------------

SUBROUTINE ROUTE_OVERLAND1(dt,                                &
        &          gsize,h,qsfc,sox,soy,                                   &
        &     retent_dep,dist_rough,XX,YY,QBDRY,QBDRYT,SO8RT,SO8RT_D,      &
        &     q_sfcflx_x,q_sfcflx_y)
    !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
    !
    !  Subroutine to route excess rainfall over the watershed
    !     using a 2d diffusion routing scheme.
    !
    !  Called from: main.f
    !
    !      Will try to formulate this to be called from NOAH
    !
    !  Returns: qsfc=DQOV   which in turn becomes DH in head calc.
    !
    !  Created:  Adaptded from CASC2D source code
    !  NOTE: dh from original code has been replaced by qsfc
    !        dhh replaced by qqsfc
    !
    !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!

#ifdef MPP_LAND
    use module_mpp_land, only: left_id,down_id,right_id, &
        up_id,mpp_land_com_real, my_id, mpp_land_com_real8,&
        mpp_land_sync
#endif

    IMPLICIT NONE


    !! Declare Passed variables

    INTEGER, INTENT(IN) :: XX,YY
    REAL, INTENT(IN) :: dt, gsize(xx,yy,9)

    !! Declare passed arrays

    REAL, INTENT(INOUT), DIMENSION(XX,YY) :: h
    REAL, INTENT(IN), DIMENSION(XX,YY) :: qsfc
    REAL, INTENT(IN), DIMENSION(XX,YY) :: sox
    REAL, INTENT(IN), DIMENSION(XX,YY) :: soy
    REAL, INTENT(IN), DIMENSION(XX,YY) :: retent_dep
    REAL, INTENT(IN), DIMENSION(XX,YY) :: dist_rough
    REAL, INTENT(INOUT), DIMENSION(XX,YY) :: QBDRY
    REAL, INTENT(INOUT), DIMENSION(XX,YY) :: q_sfcflx_x, q_sfcflx_y
    REAL, INTENT(INOUT) :: QBDRYT
    REAL, INTENT(IN), DIMENSION(XX,YY,8) :: SO8RT
    REAL*8, DIMENSION(XX,YY) :: QBDRY_tmp, DH
    REAL*8, DIMENSION(XX,YY) :: DH_tmp
    REAL, DIMENSION(XX,YY) :: edge_adjust ! mm

    !!! Declare Local Variables

    REAL :: dhdx,dhdy,alfax,alfay
    REAL :: hh53,qqsfc,hh,dt_new,hmax
    REAL :: sfx,sfy
    REAL :: tmp_adjust

    INTEGER :: i,j
    REAL IXX8,IYY8
    INTEGER  IXX0,JYY0,index, SO8RT_D(XX,YY,3)
    REAL :: tmp_gsize, hsum, tmp_gsize_arr(9)

    !!! Initialize variables



    !!! Begin Routing of Excess Rainfall over the Watershed

    DH=0.
    DH_tmp=0.
    QBDRY_tmp =0.

    !!! Loop to route water
    do j=2,YY-1
        do i=2,XX-1
            if (h(I,J).GT.retent_dep(I,J)) then
                IXX0 = SO8RT_D(i,j,1)
                JYY0 = SO8RT_D(i,j,2)
                index = SO8RT_D(i,j,3)
                tmp_gsize = 1.0/gsize(i,j,index)
                sfx = so8RT(i,j,index)-(h(IXX0,JYY0)-h(i,j))*0.001*tmp_gsize
                hmax = h(i,j)*0.001  !Specify max head for mass flux limit...
                if(sfx .lt. 1E-20) then
                    tmp_gsize_arr = gsize(i,j,:)
                    call GETMAX8DIR(IXX0,JYY0,I,J,H,RETENT_DEP,so8rt,tmp_gsize_arr,sfx,XX,YY)
                end if
                if(IXX0 > 0) then  ! do the rest if the lowest grid can be found.
                    if(sfx .lt. 1E-20) then
#ifdef HYDRO_D
                        print*, "Message: sfx reset to 1E-20. sfx =",sfx
                        print*, "i,j,index,IXX0,JYY0",i,j,index,IXX0,JYY0
                        print*, "so8RT(i,j,index), h(IXX0,JYY0), h(i,j), gsize(i,j,index) ", &
                            so8RT(i,j,index), h(IXX0,JYY0), h(i,j), gsize(i,j,index)
#endif
                        sfx = 1E-20
                    end if
                    alfax = sqrt(sfx) / dist_rough(i,j)
                    hh=(h(i,j)-retent_dep(i,j)) * 0.001
                    hh53=hh**(5./3.)

                    ! Calculate q-flux...
                    qqsfc = alfax*hh53*dt * tmp_gsize

                    !Courant check (simple mass limit on overland flow)...
                    if (qqsfc.ge.(hmax*dt*tmp_gsize)) qqsfc = hmax*dt*tmp_gsize

                    ! Accumulate directional fluxes on routing subgrid...
                    if (IXX0.gt.i) then
                        q_sfcflx_x(I,J) = q_sfcflx_x(I,J) + qqsfc * &
                            (1.0 - 0.5 * (ABS(j-JYY0)))
                    else if (IXX0.lt.i) then
                        q_sfcflx_x(I,J) = q_sfcflx_x(I,J) - 1.0 * &
                            qqsfc * (1.0 - 0.5 * (ABS(j-JYY0)))
                    else
                        q_sfcflx_x(I,J) = q_sfcflx_x(I,J) + 0.
                    end if
                    if (JYY0.gt.j) then
                        q_sfcflx_y(I,J) = q_sfcflx_y(I,J) + qqsfc * &
                            (1.0 - 0.5 * (ABS(i-IXX0)))
                    elseif (JYY0.lt.j) then
                        q_sfcflx_y(I,J) = q_sfcflx_y(I,J) - 1.0 * &
                            qqsfc * (1.0 - 0.5 * (ABS(i-IXX0)))
                    else
                        q_sfcflx_y(I,J) = q_sfcflx_y(I,J) + 0.
                    end if

                    !DJG put adjustment in for (h) due to qqsfc

                    !yw changed as following:
                    tmp_adjust=qqsfc*1000

                    if((h(i,j) - tmp_adjust) <0 )  then
#ifdef HYDRO_D
                        print*, "Error Warning: surface head is negative:  ",i,j,ixx0,jyy0, &
                            h(i,j) - tmp_adjust
#endif
                        tmp_adjust = h(i,j)
                    end if
                    DH(i,j) = DH(i,j)-tmp_adjust
                    DH_tmp(ixx0,jyy0) = DH_tmp(ixx0,jyy0) + tmp_adjust
                    !yw end change

                    !DG Boundary adjustments here
                    !DG Constant Flux Condition
#ifdef MPP_LAND
                    if( ((ixx0.eq.XX).and.(right_id .lt. 0)) .or. &
                            ((ixx0.eq.1) .and.(left_id  .lt. 0)) .or. &
                            ((jyy0.eq.1) .and.(down_id  .lt. 0)) .or. &
                            ((JYY0.eq.YY).and.(up_id    .lt. 0)) ) then
                        !QBDRY_tmp(IXX0,JYY0)=QBDRY_tmp(IXX0,JYY0) - qqsfc*1000.
#else
                        if ((ixx0.eq.XX).or.(ixx0.eq.1).or.(jyy0.eq.1)   &
                                .or.(JYY0.eq.YY )) then
                            !QBDRY(IXX0,JYY0)=QBDRY(IXX0,JYY0) - qqsfc*1000.
#endif
                            QBDRY_tmp(IXX0,JYY0)=QBDRY_tmp(IXX0,JYY0) - qqsfc*1000.
                            QBDRYT=QBDRYT - qqsfc
                            DH_tmp(IXX0,JYY0)= DH_tmp(IXX0,JYY0)-tmp_adjust

                        end if
                    end if

                    !! End loop to route sfc water
                end if

        end do
    end do

#ifdef MPP_LAND
    ! use double precision to solve the underflow problem.
    call MPP_LAND_COM_REAL8(DH_tmp,XX,YY,1)
    call MPP_LAND_COM_REAL8(QBDRY_tmp,XX,YY,1)
#endif
    QBDRY = QBDRY + QBDRY_tmp
    DH = DH+DH_tmp

#ifdef MPP_LAND
    call MPP_LAND_COM_REAL8(DH,XX,YY,99)
    call MPP_LAND_COM_REAL(QBDRY,XX,YY,99)
#endif

    H = H + DH

!!! Scrape the outermost edges
edge_adjust = 0.0
do j=1,YY,YY-1
   do i=1,XX
#ifdef MPP_LAND
      if( ((i.eq.XX).and.(right_id .lt. 0)) .or. &
          ((i.eq.1) .and.(left_id  .lt. 0)) .or. &
          ((j.eq.1) .and.(down_id  .lt. 0)) .or. &
          ((j.eq.YY).and.(up_id    .lt. 0)) ) then
#else
          if ((i.eq.XX).or.(i.eq.1).or.(j.eq.1)   &
               .or.(j.eq.YY )) then
#endif
              if (h(i,j) .GT. retent_dep(i,j)) then
                 edge_adjust(i,j) = h(i,j) - retent_dep(i,j) ! positive mm
              end if

          end if
   end do
end do

do i=1,XX,XX-1
   do j=1,YY
#ifdef MPP_LAND
      if( ((i.eq.XX).and.(right_id .lt. 0)) .or. &
          ((i.eq.1) .and.(left_id  .lt. 0)) .or. &
          ((j.eq.1) .and.(down_id  .lt. 0)) .or. &
          ((j.eq.YY).and.(up_id    .lt. 0)) ) then
#else
          if ((i.eq.XX).or.(i.eq.1).or.(j.eq.1)   &
               .or.(j.eq.YY )) then
#endif
              if (h(i,j) .GT. retent_dep(i,j)) then
                 edge_adjust(i,j) = h(i,j) - retent_dep(i,j) ! positive mm
              end if

          end if
   end do
end do


#ifdef MPP_LAND
    call MPP_LAND_COM_REAL(edge_adjust,XX,YY,99)
#endif
    QBDRY = QBDRY - edge_adjust ! making this negative term more negative
    H = H - edge_adjust ! making this positive term less positive
!!! End outermost edge scrape

    return

    !DJG ----------------------------------------------------------------------
end subroutine ROUTE_OVERLAND1

!DJG ----------------------------------------------------------------------

!DJG     SUBROUTINE ROUTE_OVERLAND2
!DJG ----------------------------------------------------------------

SUBROUTINE ROUTE_OVERLAND2 (dt,                               &
        &          dist,h,qsfc,sox,soy,                                   &
        &          retent_dep,dist_rough,XX,YY,QBDRY,QBDRYT,               &
        &          q_sfcflx_x,q_sfcflx_y)

    !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
    !
    !  Subroutine to route excess rainfall over the watershed
    !     using a 2d diffusion routing scheme.
    !
    !  Called from: main.f
    !
    !      Will try to formulate this to be called from NOAH
    !
    !  Returns: qsfc=DQOV   which in turn becomes DH in head calc.
    !
    !  Created:  Adaptded from CASC2D source code
    !  NOTE: dh from original code has been replaced by qsfc
    !        dhh replaced by qqsfc
    !
    !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
#ifdef MPP_LAND
    use module_mpp_land, only: left_id,down_id,right_id,&
        up_id,mpp_land_com_real,MPP_LAND_UB_COM, &
        MPP_LAND_LR_COM,mpp_land_com_integer
#endif

    IMPLICIT NONE


    !! Declare Passed variables

    real :: gsize
    INTEGER, INTENT(IN) :: XX,YY
    REAL, INTENT(IN) :: dt , dist(XX,YY,9)

    !! Declare passed arrays

    REAL, INTENT(INOUT), DIMENSION(XX,YY) :: h
    REAL, INTENT(INOUT), DIMENSION(XX,YY) :: qsfc
    REAL, INTENT(IN), DIMENSION(XX,YY) :: sox
    REAL, INTENT(IN), DIMENSION(XX,YY) :: soy
    REAL, INTENT(IN), DIMENSION(XX,YY) :: retent_dep
    REAL, INTENT(IN), DIMENSION(XX,YY) :: dist_rough
    REAL, INTENT(INOUT), DIMENSION(XX,YY) :: QBDRY
    REAL, INTENT(INOUT), DIMENSION(XX,YY) :: q_sfcflx_x,q_sfcflx_y
    REAL, INTENT(INOUT) :: QBDRYT
    REAL  :: DH(XX,YY)

    !!! Declare Local Variables

    REAL :: dhdx,dhdy,alfax,alfay
    REAL :: hh53,qqsfc,hh,dt_new
    REAL :: sfx,sfy
    REAL :: tmp_adjust

    INTEGER :: i,j

    !!! Initialize variables




    !!! Begin Routing of Excess Rainfall over the Watershed


    DH = 0
    !!! Loop to route water in x-direction
    do j=1,YY
        do i=1,XX
            ! check for boundary gridpoint?
            if (i.eq.XX) GOTO 998
            gsize = dist(i,j,3)

            ! check for detention storage?
            if (h(i,j).lt.retent_dep(i,j).AND.     &
                h(i+1,j).lt.retent_dep(i+1,j)) GOTO 998

            dhdx = (h(i+1,j)/1000. - h(i,j)/1000.) / gsize  ! gisze-(m),h-(mm)

            sfx = (sox(i,j)-dhdx+1E-30)
            if (abs(sfx).lt.1E-20) sfx=1E-20
            alfax = ((abs(sfx))**0.5)/dist_rough(i,j)
            if (sfx.lt.0.) then
                hh=(h(i+1,j)-retent_dep(i+1,j))/1000.
            else
                hh=(h(i,j)-retent_dep(i,j))/1000.
            end if

            if ((retent_dep(i,j).gt.0.).AND.(hh.le.0.)) GOTO 998
            if (hh.lt.0.) then
                GOTO 998
            end if

            hh53=hh**(5./3.)

            ! Calculate q-flux... (units (m))
            qqsfc = (sfx/abs(sfx))*alfax*hh53*dt/gsize
            q_sfcflx_x(I,J) = q_sfcflx_x(I,J) + qqsfc

            !DJG put adjustment in for (h) due to qqsfc

            !yw changed as following:
            tmp_adjust=qqsfc*1000
            if(tmp_adjust .le. 0 ) GOTO 998
            if((h(i,j) - tmp_adjust) <0 )  then
#ifdef HYDRO_D
                print*, "WARNING: surface head is negative:  ",i,j
#endif
                tmp_adjust = h(i,j)
            end if
            if((h(i+1,j) + tmp_adjust) <0) then
#ifdef HYDRO_D
                print*, "WARNING: surface head is negative: ",i+1,j
#endif
                tmp_adjust = -1*h(i+1,j)
            end if
            Dh(i,j) = Dh(i,j)-tmp_adjust
            Dh(i+1,j) = Dh(i+1,j) + tmp_adjust
            !yw end change



            !DG Boundary adjustments here
            !DG Constant Flux Condition
#ifdef MPP_LAND
            if ((i.eq.1).AND.(sfx.lt.0).and. &
                    (left_id .lt. 0) ) then
#else
                if ((i.eq.1).AND.(sfx.lt.0)) then
#endif
                    Dh(i,j) = Dh(i,j) + qqsfc*1000.
                    QBDRY(I,J)=QBDRY(I,J) + qqsfc*1000.
                    QBDRYT=QBDRYT + qqsfc*1000.
#ifdef MPP_LAND
                else if ( (i.eq.(XX-1)).AND.(sfx.gt.0) &
                        .and. (right_id .lt. 0) ) then
#else
                else if ((i.eq.(XX-1)).AND.(sfx.gt.0)) then
#endif
                    tmp_adjust = qqsfc*1000.
                    if(h(i+1,j).lt.tmp_adjust) tmp_adjust = h(i+1,j)
                    Dh(i+1,j) = Dh(i+1,j) - tmp_adjust
                    !DJG Re-assign h(i+1) = 0.0 when <0.0 (from rounding/truncation error)
                    QBDRY(I+1,J)=QBDRY(I+1,J) - tmp_adjust
                    QBDRYT=QBDRYT - tmp_adjust
                end if


                998     continue

                !! End loop to route sfc water in x-direction
        end do
    end do

    H = H + DH
#ifdef MPP_LAND
    call MPP_LAND_LR_COM(H,XX,YY,99)
    call MPP_LAND_LR_COM(QBDRY,XX,YY,99)
#endif


    DH = 0
    !!!! Loop to route water in y-direction
    do j=1,YY
        do i=1,XX

            !! check for boundary grid point?
            if (j.eq.YY) GOTO 999
            gsize = dist(i,j,1)


            !! check for detention storage?
            if (h(i,j).lt.retent_dep(i,j).AND.     &
                h(i,j+1).lt.retent_dep(i,j+1)) GOTO 999

            dhdy = (h(i,j+1)/1000. - h(i,j)/1000.) / gsize

            sfy = (soy(i,j)-dhdy+1E-30)
            if (abs(sfy).lt.1E-20) sfy=1E-20
            alfay = ((abs(sfy))**0.5)/dist_rough(i,j)
            if (sfy.lt.0.) then
                hh=(h(i,j+1)-retent_dep(i,j+1))/1000.
            else
                hh=(h(i,j)-retent_dep(i,j))/1000.
            end if

            if ((retent_dep(i,j).gt.0.).AND.(hh.le.0.)) GOTO 999
            if (hh.lt.0.) then
                GOTO 999
            end if

            hh53=hh**(5./3.)

            ! Calculate q-flux...
            qqsfc = (sfy/abs(sfy))*alfay*hh53*dt / gsize
            q_sfcflx_y(I,J) = q_sfcflx_y(I,J) + qqsfc


            !DJG put adjustment in for (h) due to qqsfc
            !yw	  h(i,j) = h(i,j)-qqsfc*1000.
            !yw          h(i,j+1) = h(i,j+1) + qqsfc*1000.
            !yw changed as following:
            tmp_adjust=qqsfc*1000
            if(tmp_adjust .le. 0 ) GOTO 999

            if((h(i,j) - tmp_adjust) <0 )  then
#ifdef HYDRO_D
                print *, "WARNING: surface head is negative:  ",i,j
#endif
                tmp_adjust = h(i,j)
            end if
            if((h(i,j+1) + tmp_adjust) <0) then
#ifdef HYDRO_D
                print *, "WARNING: surface head is negative: ",i,j+1
#endif
                tmp_adjust = -1*h(i,j+1)
            end if
            Dh(i,j) = Dh(i,j)-tmp_adjust
            Dh(i,j+1) = Dh(i,j+1) + tmp_adjust
            !yw end change

            !qsfc(i,j) = qsfc(i,j)-qqsfc
            !qsfc(i,j+1) = qsfc(i,j+1) + qqsfc
            !!DG Boundary adjustments here
            !!DG Constant Flux Condition
#ifdef MPP_LAND
            if ((j.eq.1).AND.(sfy.lt.0)   &
                    .and. (down_id .lt. 0) ) then
#else
                if ((j.eq.1).AND.(sfy.lt.0)) then
#endif
                    Dh(i,j) = Dh(i,j) + qqsfc*1000.
                    QBDRY(I,J)=QBDRY(I,J) + qqsfc*1000.
                    QBDRYT=QBDRYT + qqsfc*1000.
#ifdef MPP_LAND
                else if ((j.eq.(YY-1)).AND.(sfy.gt.0) &
                        .and. (up_id .lt. 0) ) then
#else
                else if ((j.eq.(YY-1)).AND.(sfy.gt.0)) then
#endif
                    tmp_adjust = qqsfc*1000.
                    if(h(i,j+1).lt.tmp_adjust) tmp_adjust = h(i,j+1)
                    Dh(i,j+1) = Dh(i,j+1) - tmp_adjust
                    !DJG Re-assign h(j+1) = 0.0 when <0.0 (from rounding/truncation error)
                    QBDRY(I,J+1)=QBDRY(I,J+1) - tmp_adjust
                    QBDRYT=QBDRYT - tmp_adjust
                end if

                999     continue

                !!!! End loop to route sfc water in y-direction
        end do
    end do

    H = H +DH
#ifdef MPP_LAND
    call MPP_LAND_UB_COM(H,XX,YY,99)
    call MPP_LAND_UB_COM(QBDRY,XX,YY,99)
#endif
    return

    !DJG ----------------------------------------------------------------------
end subroutine ROUTE_OVERLAND2

#ifdef MPP_LAND
!===================================================================================================
! phase 49 (HYDRT): device path of OverlandRouting for rt_option = 1 (ROUTE_OVERLAND1, steepest
! descent). Selected in OverlandRouting_drv (Noah_distr_routing.F90).
! phase 49 round 3 (H7OVN): rt_option = 2 (ROUTE_OVERLAND2, x then y 2-D diffusive sweeps) also runs here
! (ROUTE_OVERLAND2_dev at the end of this block).
! Same statement sequence as OverlandRouting -> OV_RTNG -> ROUTE_OVERLAND1. Grid sweeps are kernels;
! the DT/DTRT_TER sub-step loop stays a host loop. Scatter-adds into DH_tmp / QBDRY_tmp (real*8) become a
! receiver gather in the serial donor order (bitwise identical); QBDRYT (real) is summed on the host in
! the serial order over the edge donors (identical). Write-only diagnostic scalars
! (mass_balance%pre/post_infiltration_excess, chan_in/lake_in/qbdry 1/2, accumulated_surface_water_to_
! channel/lake) are deterministic per-row partial sums (row = the original inner loop) combined in row
! order on the host: not bitwise equal to the serial sum, and never read by the model.
! GETMAX8DIR/GET8DIR are inlined (same neighbour order and expressions; no device calls).
!===================================================================================================
subroutine OverlandRouting_dev( &
    ovrt_data, & ! overland data structure
    DT, &
    DTRT_TER, &
    rt_option, &
    ixrt, &       ! routing grid x size
    jxrt, &      ! routing grid y size
    q_sfcflx_x, &! accumulated x flux
    q_sfcflx_y  &! accumulated y flux
    )
    use module_mpp_land, only:  mpp_land_max_int1,  sum_real1, my_id, io_id, numprocs
    use overland_data
    implicit none

    type (overland_struct), intent(inout) :: ovrt_data
    REAL, INTENT(IN) :: DT, DTRT_TER
    integer, INTENT(IN) :: ixrt, jxrt, rt_option
    real, dimension(IXRT,JXRT), intent(inout) :: q_sfcflx_x,q_sfcflx_y

    integer  :: i,j
    real            :: chan_in1,chan_in2
    real            :: lake_in1,lake_in2
    real            :: qbdry1,qbdry2
    integer :: sfcrt_flag
    real, allocatable, dimension(:,:), save :: part

    if (allocated(part)) then
       if (size(part,1) .ne. ixrt) deallocate(part)
    end if
    if (.not. allocated(part)) allocate(part(ixrt,4))

    !DJG debug...OV Routing...
    call hyd_ovr_mb_partials_k(ixrt, jxrt, ovrt_data%control%infiltration_excess, &
         ovrt_data%streams_and_lakes%surface_water_to_channel, ovrt_data%streams_and_lakes%surface_water_to_lake, &
         ovrt_data%control%boundary_flux, part)
    ovrt_data%mass_balance%pre_infiltration_excess = 0.
    chan_in1=0.
    lake_in1=0.
    qbdry1=0.
    do i=1,IXRT
        ovrt_data%mass_balance%pre_infiltration_excess = &
            ovrt_data%mass_balance%pre_infiltration_excess + part(i,1)
        chan_in1 = chan_in1 + part(i,2)
        lake_in1 = lake_in1 + part(i,3)
        qbdry1 = qbdry1 + part(i,4)
    end do

    ! not tested
    CALL sum_real1(ovrt_data%mass_balance%pre_infiltration_excess)
    CALL sum_real1(chan_in1)
    CALL sum_real1(lake_in1)
    CALL sum_real1(qbdry1)
    ovrt_data%mass_balance%pre_infiltration_excess = ovrt_data%mass_balance%pre_infiltration_excess/float(numprocs)
    chan_in1 = chan_in1/float(numprocs)
    lake_in1 = lake_in1/float(numprocs)
    qbdry1 = qbdry1/float(numprocs)

    !DJG.7.20.2007 - Global check for infxs>retdep & skip if not...(set sfcrt_flag)
    call hyd_ovr_sfcrt_flag_k(ixrt, jxrt, ovrt_data%control%infiltration_excess, &
         ovrt_data%properties%retention_depth, sfcrt_flag)

    call mpp_land_max_int1(sfcrt_flag)

    if (sfcrt_flag.eq.1) then  !If/then for sfc_rt check...
        CALL OV_RTNG_dev(           &
            ovrt_data, &
            DT,                   &
            DTRT_TER,             &
            IXRT,                 &
            JXRT,                 &
            rt_option,            &
            q_sfcflx_x,           &
            q_sfcflx_y)
    else
        call hyd_ovr_copy2_k(ixrt, jxrt, ovrt_data%control%infiltration_excess, &
             ovrt_data%control%surface_water_head_routing)
    end if  !Endif for sfc_rt check...

    !DJG Debug...OV Routing...
    call hyd_ovr_mb_partials_k(ixrt, jxrt, ovrt_data%control%surface_water_head_routing, &
         ovrt_data%streams_and_lakes%surface_water_to_channel, ovrt_data%streams_and_lakes%surface_water_to_lake, &
         ovrt_data%control%boundary_flux, part)
    ovrt_data%mass_balance%post_infiltration_excess = 0.
    chan_in2=0.
    lake_in2=0.
    qbdry2=0.
    do i=1,IXRT
        ovrt_data%mass_balance%post_infiltration_excess = &
            ovrt_data%mass_balance%post_infiltration_excess + part(i,1)
        chan_in2 = chan_in2 + part(i,2)
        lake_in2 = lake_in2 + part(i,3)
        qbdry2 = qbdry2 + part(i,4)
    end do
    ! not tested
    CALL sum_real1(ovrt_data%mass_balance%post_infiltration_excess)
    CALL sum_real1(chan_in2)
    CALL sum_real1(lake_in2)
    CALL sum_real1(qbdry2)
    ovrt_data%mass_balance%post_infiltration_excess = ovrt_data%mass_balance%post_infiltration_excess/float(numprocs)
    chan_in2 = chan_in2/float(numprocs)
    lake_in2 = lake_in2/float(numprocs)
    qbdry2 = qbdry2/float(numprocs)

end subroutine OverlandRouting_dev

! per-i partial sums over j (the inner loop of the original i/j mass-balance loops)
subroutine hyd_ovr_mb_partials_k(ixrt, jxrt, a1, a2, a3, a4, part)
    implicit none
    integer, intent(in) :: ixrt, jxrt
    real, intent(in), dimension(ixrt,jxrt) :: a1, a2, a3, a4
    real, dimension(ixrt,4) :: part
    integer :: i, j
    real :: p1, p2, p3, p4
    !$acc parallel loop gang vector default(present) async(1) private(p1, p2, p3, p4)
    do i = 1, ixrt
        p1 = 0.
        p2 = 0.
        p3 = 0.
        p4 = 0.
        !$acc loop seq
        do j = 1, jxrt
            p1 = p1 + ( a1(I,J)/float(IXRT*JXRT) )
            p2 = p2 + ( a2(I,J)/float(IXRT*JXRT) )
            p3 = p3 + ( a3(I,J)/float(IXRT*JXRT) )
            p4 = p4 + ( a4(I,J)/float(IXRT*JXRT) )
        end do
        part(i,1) = p1
        part(i,2) = p2
        part(i,3) = p3
        part(i,4) = p4
    end do
    !$acc wait(1)
end subroutine hyd_ovr_mb_partials_k

! any cell with infiltration_excess > retention_depth (order-free OR -> reduction(max))
subroutine hyd_ovr_sfcrt_flag_k(ixrt, jxrt, infx, retdep, sfcrt_flag)
    implicit none
    integer, intent(in) :: ixrt, jxrt
    real, intent(in), dimension(ixrt,jxrt) :: infx, retdep
    integer, intent(out) :: sfcrt_flag
    integer :: i, j
    sfcrt_flag = 0
    !$acc parallel loop gang vector collapse(2) default(present) async(1) reduction(max:sfcrt_flag)
    do j=1,jxrt
        do i=1,ixrt
            if( infx(i,j) .gt. retdep(i,j) ) sfcrt_flag = 1
        end do
    end do
    !$acc wait(1)
end subroutine hyd_ovr_sfcrt_flag_k

! b = a
subroutine hyd_ovr_copy2_k(ixrt, jxrt, a, b)
    implicit none
    integer, intent(in) :: ixrt, jxrt
    real, intent(in), dimension(ixrt,jxrt) :: a
    real, dimension(ixrt,jxrt) :: b
    integer :: i, j
    !$acc parallel loop gang vector collapse(2) default(present) async(1)
    do j=1,jxrt
        do i=1,ixrt
            b(i,j) = a(i,j)
        end do
    end do
    !$acc wait(1)
end subroutine hyd_ovr_copy2_k

!---------------------------------------------------------------------------------------------------
subroutine ov_rtng_dev( &
        ovrt_data, &
        DT, &
        DTRT_TER, &
        IXRT, &
        JXRT, &
        rt_option, &
        q_sfcflx_x, &
        q_sfcflx_y &
        )
    use overland_data
    IMPLICIT NONE
    type (overland_struct), intent(inout) :: ovrt_data
    INTEGER, INTENT(IN)			:: IXRT,JXRT
    REAL, INTENT(IN)			:: DT,DTRT_TER
    integer, intent(in) :: rt_option
    REAL, INTENT(INOUT), DIMENSION(IXRT,JXRT) :: q_sfcflx_x,q_sfcflx_y

    INTEGER :: KRT,J
    REAL	:: DT_FRAC
    real,    allocatable, dimension(:), save :: pch, plk
    integer, allocatable, dimension(:), save :: fch, flk

    if (allocated(pch)) then
       if (size(pch) .ne. jxrt) deallocate(pch, plk, fch, flk)
    end if
    if (.not. allocated(pch)) allocate(pch(jxrt), plk(jxrt), fch(jxrt), flk(jxrt))

    DT_FRAC=INT(DT/DTRT_TER)

    !DJG Assign all infiltration excess to surface head...
    !DJG Set flux accumulation fields to 0. before each loop...
    call hyd_ovr_init_k(ixrt, jxrt, ovrt_data%control%infiltration_excess, &
         ovrt_data%control%surface_water_head_routing, q_sfcflx_x, q_sfcflx_y)

    DO KRT=1,DT_FRAC

        ! channel / lake capture (per cell); the two accumulated scalars are summed per row j (in i
        ! order, the original inner loop) and the row partials are added in j order here.
        call hyd_ovr_capture_k(ixrt, jxrt, ovrt_data%control%surface_water_head_routing, &
             ovrt_data%streams_and_lakes%CH_NETRT, ovrt_data%streams_and_lakes%lake_mask, &
             ovrt_data%properties%retention_depth, &
             ovrt_data%streams_and_lakes%surface_water_to_channel, &
             ovrt_data%streams_and_lakes%surface_water_to_lake, pch, plk, fch, flk)
        do J = 1, JXRT
            if (fch(J) .ne. 0) ovrt_data%streams_and_lakes%accumulated_surface_water_to_channel = &
                ovrt_data%streams_and_lakes%accumulated_surface_water_to_channel + pch(J)
            if (flk(J) .ne. 0) ovrt_data%streams_and_lakes%accumulated_surface_water_to_lake = &
                ovrt_data%streams_and_lakes%accumulated_surface_water_to_lake + plk(J)
        end do

        ! H7OVN (phase 49 round 3): rt_option 2 -> ROUTE_OVERLAND2_dev (same branch as OV_RTNG)
        if(rt_option .eq. 1) then
        CALL ROUTE_OVERLAND1_dev(DTRT_TER, &
            ovrt_data%properties%distance_to_neighbor, &
            ovrt_data%control%surface_water_head_routing, &
            ovrt_data%control%DHRT, &
            ovrt_data%properties%surface_slope_x,   &
            ovrt_data%properties%surface_slope_y, &
            ovrt_data%properties%retention_depth, &
            ovrt_data%properties%roughness, &
            IXRT, JXRT, &
            ovrt_data%control%boundary_flux, &
            ovrt_data%control%boundary_flux_total,    &
            ovrt_data%properties%surface_slope, &
            ovrt_data%properties%max_surface_slope_index, &
            q_sfcflx_x, q_sfcflx_y)
        else
            CALL ROUTE_OVERLAND2_dev(DTRT_TER, &
                ovrt_data%properties%distance_to_neighbor, &
                ovrt_data%control%surface_water_head_routing, &
                ovrt_data%control%DHRT, &
                ovrt_data%properties%surface_slope_x, &
                ovrt_data%properties%surface_slope_y, &
                ovrt_data%properties%retention_depth, &
                ovrt_data%properties%roughness, &
                IXRT, JXRT, &
                ovrt_data%control%boundary_flux, &
                ovrt_data%control%boundary_flux_total,  &
                q_sfcflx_x,q_sfcflx_y)
        end if
        ! H7OVN end

    END DO          ! END routing time steps

END SUBROUTINE OV_RTNG_dev

subroutine hyd_ovr_init_k(ixrt, jxrt, infx, swhr, qx, qy)
    implicit none
    integer, intent(in) :: ixrt, jxrt
    real, intent(in), dimension(ixrt,jxrt) :: infx
    real, dimension(ixrt,jxrt) :: swhr, qx, qy
    integer :: i, j
    !$acc parallel loop gang vector collapse(2) default(present) async(1)
    do j=1,jxrt
        do i=1,ixrt
            swhr(i,j) = infx(i,j)
            qx(i,j) = 0.
            qy(i,j) = 0.
        end do
    end do
    !$acc wait(1)
end subroutine hyd_ovr_init_k

! OV_RTNG cell loop (channel and lake capture). One thread per row j, cells in i order.
subroutine hyd_ovr_capture_k(ixrt, jxrt, h, ch_netrt, lake_mask, retdep, swc, swl, pch, plk, fch, flk)
    implicit none
    integer, intent(in) :: ixrt, jxrt
    real, dimension(ixrt,jxrt) :: h, retdep, swc, swl
    integer, intent(in), dimension(ixrt,jxrt) :: ch_netrt, lake_mask
    real, dimension(jxrt) :: pch, plk
    integer, dimension(jxrt) :: fch, flk
    integer :: i, j, fc, fl
    real :: pc, pl
    !$acc parallel loop gang vector default(present) async(1) private(fc, fl, pc, pl)
    DO J=1,JXRT
        pc = 0.
        pl = 0.
        fc = 0
        fl = 0
        !$acc loop seq
        DO I=1,IXRT
            IF (CH_NETRT(I,J).ge.0) THEN
                ! AD hardwire to force channel retention depth to be 5mm.
                retdep(I,J) = 5.0
                IF (h(I,J) .GT. retdep(I,J)) THEN
                    pc = pc + (h(I,J) - retdep(I,J))
                    fc = 1
                    swc(I,J) = swc(I,J) + (h(I,J) - retdep(I,J))
                    h(I,J) = retdep(I,J)
                END IF
            END IF

            !DJG Lake inflow withdrawl from surface head...(4/29/05)
            IF (lake_mask(I,J) .gt. 0) THEN
                IF (h(I,J) .GT. retdep(I,J)) THEN
                    pl = pl + (h(I,J) - retdep(I,J))
                    fl = 1
                    swl(I,J) = swl(I,J) + (h(I,J)- retdep(I,J))
                    h(I,J) = retdep(I,J)
                END IF
            END IF
        END DO
        pch(J) = pc
        plk(J) = pl
        fch(J) = fc
        flk(J) = fl
    END DO
    !$acc wait(1)
end subroutine hyd_ovr_capture_k

!---------------------------------------------------------------------------------------------------
SUBROUTINE ROUTE_OVERLAND1_dev(dt,                                &
        &          gsize,h,qsfc,sox,soy,                                   &
        &     retent_dep,dist_rough,XX,YY,QBDRY,QBDRYT,SO8RT,SO8RT_D,      &
        &     q_sfcflx_x,q_sfcflx_y)
    use module_mpp_land, only: left_id,down_id,right_id, &
        up_id, mpp_land_com_real_dev, mpp_land_com_grp_dev, hdv_nil4, hdv_nil8, hdv_nili
    IMPLICIT NONE
    INTEGER, INTENT(IN) :: XX,YY
    REAL, INTENT(IN) :: dt, gsize(xx,yy,9)
    REAL, INTENT(INOUT), DIMENSION(XX,YY) :: h
    REAL, INTENT(IN), DIMENSION(XX,YY) :: qsfc
    REAL, INTENT(IN), DIMENSION(XX,YY) :: sox
    REAL, INTENT(IN), DIMENSION(XX,YY) :: soy
    REAL, INTENT(IN), DIMENSION(XX,YY) :: retent_dep
    REAL, INTENT(IN), DIMENSION(XX,YY) :: dist_rough
    REAL, INTENT(INOUT), DIMENSION(XX,YY) :: QBDRY
    REAL, INTENT(INOUT), DIMENSION(XX,YY) :: q_sfcflx_x, q_sfcflx_y
    REAL, INTENT(INOUT) :: QBDRYT
    REAL, INTENT(IN), DIMENSION(XX,YY,8) :: SO8RT
    INTEGER, INTENT(IN), DIMENSION(XX,YY,3) :: SO8RT_D

    REAL*8,  allocatable, DIMENSION(:,:), save :: QBDRY_tmp, DH, DH_tmp
    REAL,    allocatable, DIMENSION(:,:), save :: edge_adjust ! mm
    REAL,    allocatable, DIMENSION(:,:), save :: tadj, qqv   ! donor tmp_adjust, qqsfc
    INTEGER, allocatable, DIMENSION(:,:), save :: dcode       ! donor target code (1..9) + 16 if boundary
    REAL,    allocatable, DIMENSION(:),   save :: pval        ! edge-donor qqsfc, packed in serial order
    INTEGER, allocatable, DIMENSION(:),   save :: pflg
    integer :: i, j, np

    if (allocated(DH)) then
       if (size(DH,1) .ne. XX .or. size(DH,2) .ne. YY) &
          deallocate(QBDRY_tmp, DH, DH_tmp, edge_adjust, tadj, qqv, dcode, pval, pflg)
    end if
    if (.not. allocated(DH)) then
       np = 2*XX + 2*YY
       allocate(QBDRY_tmp(XX,YY), DH(XX,YY), DH_tmp(XX,YY), edge_adjust(XX,YY), &
                tadj(XX,YY), qqv(XX,YY), dcode(XX,YY), pval(np), pflg(np))
    end if

    !!! Loop to route water (donor kernel), then receiver gather of DH_tmp / QBDRY_tmp
    call hyd_ro1_donor_k(dt, gsize, h, retent_dep, dist_rough, XX, YY, SO8RT, SO8RT_D, &
                         q_sfcflx_x, q_sfcflx_y, DH, tadj, qqv, dcode, pval, pflg, &
                         left_id, right_id, down_id, up_id)
    call hyd_ro1_gather_k(XX, YY, tadj, qqv, dcode, DH, DH_tmp, QBDRY_tmp)
    !$acc wait(1)

    ! QBDRYT = QBDRYT - qqsfc in the serial (j, then i) donor order over the edge donors
    do j = 2, YY-1
       if (j .eq. 2 .or. j .eq. YY-1) then
          np = 0
          if (j .ne. 2) np = XX
          do i = 2, XX-1
             if (pflg(np+i) .ne. 0) QBDRYT=QBDRYT - pval(np+i)
          end do
       else
          if (pflg(2*XX+j) .ne. 0) QBDRYT=QBDRYT - pval(2*XX+j)
          if (XX-1 .gt. 2) then
             if (pflg(2*XX+YY+j) .ne. 0) QBDRYT=QBDRYT - pval(2*XX+YY+j)
          end if
       end if
    end do

    ! use double precision to solve the underflow problem.
    ! FIX49: DH_tmp and QBDRY_tmp (sum mode) in one coalesced device halo exchange
    call MPP_LAND_COM_GRP_DEV(XX, YY, 1, 0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil4, &
                              0,hdv_nil4, 1,DH_tmp, 1,QBDRY_tmp, 0,hdv_nili)

    call hyd_ro1_sum_k(XX, YY, QBDRY, QBDRY_tmp, DH, DH_tmp)

    ! FIX49: DH (real*8) and QBDRY (real) in one coalesced device halo exchange
    call MPP_LAND_COM_GRP_DEV(XX, YY, 99, 1,QBDRY, 0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil4, &
                              0,hdv_nil4, 1,DH, 0,hdv_nil8, 0,hdv_nili)

    !!! H = H + DH, then scrape the outermost edges
    call hyd_ro1_edge_k(XX, YY, h, DH, retent_dep, edge_adjust, left_id, right_id, down_id, up_id)

    call MPP_LAND_COM_REAL_DEV(edge_adjust,XX,YY,99)

    call hyd_ro1_scrape_k(XX, YY, QBDRY, h, edge_adjust)

end subroutine ROUTE_OVERLAND1_dev

! donor kernel: ROUTE_OVERLAND1 (i,j) loop body; GETMAX8DIR/GET8DIR inlined.
SUBROUTINE hyd_ro1_donor_k(dt, gsize, h, retent_dep, dist_rough, XX, YY, SO8RT, SO8RT_D, &
                           q_sfcflx_x, q_sfcflx_y, DH, tadj, qqv, dcode, pval, pflg, lid, rid, dnid, upid)
    IMPLICIT NONE
    INTEGER, INTENT(IN) :: XX, YY, lid, rid, dnid, upid
    REAL, INTENT(IN) :: dt, gsize(xx,yy,9)
    REAL, INTENT(IN), DIMENSION(XX,YY) :: h, retent_dep, dist_rough
    REAL, INTENT(IN), DIMENSION(XX,YY,8) :: SO8RT
    INTEGER, INTENT(IN), DIMENSION(XX,YY,3) :: SO8RT_D
    REAL, DIMENSION(XX,YY) :: q_sfcflx_x, q_sfcflx_y
    REAL*8, DIMENSION(XX,YY) :: DH
    REAL, DIMENSION(XX,YY) :: tadj, qqv
    INTEGER, DIMENSION(XX,YY) :: dcode
    REAL, DIMENSION(2*XX+2*YY) :: pval
    INTEGER, DIMENSION(2*XX+2*YY) :: pflg

    integer, parameter, dimension(8) :: odi = (/ 0,  1,  1,  1,  0, -1, -1, -1 /)
    integer, parameter, dimension(8) :: odj = (/ 1,  1,  0, -1, -1, -1,  0,  1 /)
    REAL :: alfax, hh53, qqsfc, hh, hmax, sfx, tmp_adjust, tmp_gsize, gsfx
    INTEGER :: i, j, IXX0, JYY0, index, k, IXX8, JYY8, code, edge

    !$acc parallel loop gang vector collapse(2) default(present) async(1) &
    !$acc   private(alfax, hh53, qqsfc, hh, hmax, sfx, tmp_adjust, tmp_gsize, gsfx, IXX0, JYY0, index, k, &
    !$acc           IXX8, JYY8, code, edge)
    do j=2,YY-1
        do i=2,XX-1
            DH(i,j) = 0.
            code = 0
            edge = 0
            qqsfc = 0.
            tmp_adjust = 0.
            if (h(I,J).GT.retent_dep(I,J)) then
                IXX0 = SO8RT_D(i,j,1)
                JYY0 = SO8RT_D(i,j,2)
                index = SO8RT_D(i,j,3)
                tmp_gsize = 1.0/gsize(i,j,index)
                sfx = so8RT(i,j,index)-(h(IXX0,JYY0)-h(i,j))*0.001*tmp_gsize
                hmax = h(i,j)*0.001  !Specify max head for mass flux limit...
                if(sfx .lt. 1E-20) then
                    ! GETMAX8DIR(IXX0,JYY0,I,J,H,RETENT_DEP,so8rt,gsize(i,j,:),sfx,XX,YY) inlined
                    IXX0 = -1
                    sfx = 0
                    if (.not. (h(I,J).LE.retent_dep(I,J))) then
                        !$acc loop seq
                        do k = 1, 8
                            IXX8 = I + odi(k)
                            JYY8 = J + odj(k)
                            ! GET8DIR
                            gsfx = so8rt(i,j,k)-(h(IXX8,JYY8)-h(i,j))*0.001/gsize(i,j,k)
                            if (gsfx .gt. 0) then
                                if (sfx < gsfx) then
                                    IXX0 = IXX8
                                    JYY0 = JYY8
                                    sfx = gsfx
                                end if
                            end if
                        end do
                    end if
                end if
                if(IXX0 > 0) then  ! do the rest if the lowest grid can be found.
                    if(sfx .lt. 1E-20) then
                        sfx = 1E-20
                    end if
                    alfax = sqrt(sfx) / dist_rough(i,j)
                    hh=(h(i,j)-retent_dep(i,j)) * 0.001
                    hh53=hh**(5./3.)

                    ! Calculate q-flux...
                    qqsfc = alfax*hh53*dt * tmp_gsize

                    !Courant check (simple mass limit on overland flow)...
                    if (qqsfc.ge.(hmax*dt*tmp_gsize)) qqsfc = hmax*dt*tmp_gsize

                    ! Accumulate directional fluxes on routing subgrid...
                    if (IXX0.gt.i) then
                        q_sfcflx_x(I,J) = q_sfcflx_x(I,J) + qqsfc * &
                            (1.0 - 0.5 * (ABS(j-JYY0)))
                    else if (IXX0.lt.i) then
                        q_sfcflx_x(I,J) = q_sfcflx_x(I,J) - 1.0 * &
                            qqsfc * (1.0 - 0.5 * (ABS(j-JYY0)))
                    else
                        q_sfcflx_x(I,J) = q_sfcflx_x(I,J) + 0.
                    end if
                    if (JYY0.gt.j) then
                        q_sfcflx_y(I,J) = q_sfcflx_y(I,J) + qqsfc * &
                            (1.0 - 0.5 * (ABS(i-IXX0)))
                    elseif (JYY0.lt.j) then
                        q_sfcflx_y(I,J) = q_sfcflx_y(I,J) - 1.0 * &
                            qqsfc * (1.0 - 0.5 * (ABS(i-IXX0)))
                    else
                        q_sfcflx_y(I,J) = q_sfcflx_y(I,J) + 0.
                    end if

                    !yw changed as following:
                    tmp_adjust=qqsfc*1000

                    if((h(i,j) - tmp_adjust) <0 )  then
                        tmp_adjust = h(i,j)
                    end if
                    DH(i,j) = DH(i,j)-tmp_adjust
                    ! DH_tmp(ixx0,jyy0) = DH_tmp(ixx0,jyy0) + tmp_adjust -> target code, gathered later
                    code = (JYY0-j+1)*3 + (IXX0-i+1) + 1

                    !DG Boundary adjustments here
                    if( ((ixx0.eq.XX).and.(rid .lt. 0)) .or. &
                            ((ixx0.eq.1) .and.(lid  .lt. 0)) .or. &
                            ((jyy0.eq.1) .and.(dnid  .lt. 0)) .or. &
                            ((JYY0.eq.YY).and.(upid    .lt. 0)) ) then
                        edge = 1
                        code = code + 16
                    end if
                end if
            end if
            tadj(i,j) = tmp_adjust
            qqv(i,j) = qqsfc
            dcode(i,j) = code
            if (j .eq. 2) then
                pval(i) = qqsfc
                pflg(i) = edge
            end if
            if (j .eq. YY-1) then
                pval(XX+i) = qqsfc
                pflg(XX+i) = edge
            end if
            if (i .eq. 2) then
                pval(2*XX+j) = qqsfc
                pflg(2*XX+j) = edge
            end if
            if (i .eq. XX-1) then
                pval(2*XX+YY+j) = qqsfc
                pflg(2*XX+YY+j) = edge
            end if
        end do
    end do
END SUBROUTINE hyd_ro1_donor_k

! receiver gather (serial donor order, see hyd_rs1_gather_k): per donor targeting (p,q)
!   DH_tmp + tmp_adjust; if boundary: QBDRY_tmp - qqsfc*1000. and DH_tmp - tmp_adjust.
! Also DH = 0. for the outer ring (the donor kernel initialises the interior).
SUBROUTINE hyd_ro1_gather_k(XX, YY, tadj, qqv, dcode, DH, DH_tmp, QBDRY_tmp)
    IMPLICIT NONE
    INTEGER, INTENT(IN) :: XX, YY
    REAL, INTENT(IN), DIMENSION(XX,YY) :: tadj, qqv
    INTEGER, INTENT(IN), DIMENSION(XX,YY) :: dcode
    REAL*8, DIMENSION(XX,YY) :: DH, DH_tmp, QBDRY_tmp
    integer :: p, q, di, dj, i, j, c
    real*8  :: acc, accq

    !$acc parallel loop gang vector collapse(2) default(present) async(1) private(di, dj, i, j, c, acc, accq)
    do q = 1, YY
        do p = 1, XX
            if (p .eq. 1 .or. p .eq. XX .or. q .eq. 1 .or. q .eq. YY) DH(p,q) = 0.
            acc  = 0.
            accq = 0.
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
                    acc = acc + tadj(i,j)
                    if (c .ge. 16) then
                        accq = accq - qqv(i,j)*1000.
                        acc  = acc - tadj(i,j)
                    end if
                end do
            end do
            DH_tmp(p,q)    = acc
            QBDRY_tmp(p,q) = accq
        end do
    end do
END SUBROUTINE hyd_ro1_gather_k

! QBDRY = QBDRY + QBDRY_tmp ; DH = DH+DH_tmp
SUBROUTINE hyd_ro1_sum_k(XX, YY, QBDRY, QBDRY_tmp, DH, DH_tmp)
    IMPLICIT NONE
    INTEGER, INTENT(IN) :: XX, YY
    REAL, DIMENSION(XX,YY) :: QBDRY
    REAL*8, DIMENSION(XX,YY) :: QBDRY_tmp, DH, DH_tmp
    integer :: i, j
    !$acc parallel loop gang vector collapse(2) default(present) async(1)
    do j = 1, YY
        do i = 1, XX
            QBDRY(i,j) = QBDRY(i,j) + QBDRY_tmp(i,j)
            DH(i,j) = DH(i,j)+DH_tmp(i,j)
        end do
    end do
    !$acc wait(1)
END SUBROUTINE hyd_ro1_sum_k

! H = H + DH; edge_adjust = 0.0; outer-edge scrape amounts (both edge loops of the original; each
! perimeter cell gets the same idempotent assignment, so one sweep over all cells is equivalent)
SUBROUTINE hyd_ro1_edge_k(XX, YY, h, DH, retent_dep, edge_adjust, lid, rid, dnid, upid)
    IMPLICIT NONE
    INTEGER, INTENT(IN) :: XX, YY, lid, rid, dnid, upid
    REAL, DIMENSION(XX,YY) :: h, edge_adjust
    REAL*8, INTENT(IN), DIMENSION(XX,YY) :: DH
    REAL, INTENT(IN), DIMENSION(XX,YY) :: retent_dep
    integer :: i, j
    !$acc parallel loop gang vector collapse(2) default(present) async(1)
    do j = 1, YY
        do i = 1, XX
            H(i,j) = H(i,j) + DH(i,j)
            edge_adjust(i,j) = 0.0
            if( ((i.eq.XX).and.(rid .lt. 0)) .or. &
                ((i.eq.1) .and.(lid  .lt. 0)) .or. &
                ((j.eq.1) .and.(dnid  .lt. 0)) .or. &
                ((j.eq.YY).and.(upid    .lt. 0)) ) then
                if (j .eq. 1 .or. j .eq. YY .or. i .eq. 1 .or. i .eq. XX) then
                    if (h(i,j) .GT. retent_dep(i,j)) then
                        edge_adjust(i,j) = h(i,j) - retent_dep(i,j) ! positive mm
                    end if
                end if
            end if
        end do
    end do
    !$acc wait(1)
END SUBROUTINE hyd_ro1_edge_k

! QBDRY = QBDRY - edge_adjust ; H = H - edge_adjust
SUBROUTINE hyd_ro1_scrape_k(XX, YY, QBDRY, h, edge_adjust)
    IMPLICIT NONE
    INTEGER, INTENT(IN) :: XX, YY
    REAL, DIMENSION(XX,YY) :: QBDRY, h
    REAL, INTENT(IN), DIMENSION(XX,YY) :: edge_adjust
    integer :: i, j
    !$acc parallel loop gang vector collapse(2) default(present) async(1)
    do j = 1, YY
        do i = 1, XX
            QBDRY(i,j) = QBDRY(i,j) - edge_adjust(i,j) ! making this negative term more negative
            H(i,j) = H(i,j) - edge_adjust(i,j) ! making this positive term less positive
        end do
    end do
    !$acc wait(1)
END SUBROUTINE hyd_ro1_scrape_k

!===================================================================================================
! H7OVN (phase 49 round 3): device path of ROUTE_OVERLAND2 (rt_option = 2, 2-D diffusive routing:
! an x sweep over the edges (i,i+1), H = H + DH, LR halo of H and QBDRY, then a y sweep over the
! edges (j,j+1), H = H + DH, UB halo of H and QBDRY). Same statements as ROUTE_OVERLAND2.
! The serial scatter Dh(i,j) - tmp_adjust / Dh(i+1,j) + tmp_adjust (and the boundary corrections)
! becomes: edge kernel (one thread per edge = per loop iteration; h is not changed during a sweep, so
! iterations are independent apart from the DH / QBDRY / QBDRYT updates) storing per edge
! act (reached the Dh update), ead (tmp_adjust of that update), btyp (1 = left/down boundary branch,
! 2 = right/up boundary branch) and bval (qqsfc resp. the boundary tmp_adjust); cell kernel (one thread
! per cell) applying, in the serial order, first the edge (i-1,i) (the earlier iteration) then the edge
! (i,i+1): DH starts at 0 and gets exactly the original operations in the original order -> bitwise
! identical DH, H and QBDRY (each QBDRY cell gets at most one update per sweep). QBDRYT (scalar) is
! replayed on the host in the serial (j, then i) order from the packed boundary-edge values.
! GOTO 998/999 -> exit from a one-trip loop (same control flow).
!===================================================================================================
SUBROUTINE ROUTE_OVERLAND2_dev (dt,                               &
        &          dist,h,qsfc,sox,soy,                                   &
        &          retent_dep,dist_rough,XX,YY,QBDRY,QBDRYT,               &
        &          q_sfcflx_x,q_sfcflx_y)
    use module_mpp_land, only: left_id,down_id,right_id, up_id, &
        mpp_land_com_grp_dev, hdv_nil4, hdv_nil8, hdv_nili
    IMPLICIT NONE
    INTEGER, INTENT(IN) :: XX,YY
    REAL, INTENT(IN) :: dt , dist(XX,YY,9)
    REAL, INTENT(INOUT), DIMENSION(XX,YY) :: h
    REAL, INTENT(INOUT), DIMENSION(XX,YY) :: qsfc
    REAL, INTENT(IN), DIMENSION(XX,YY) :: sox
    REAL, INTENT(IN), DIMENSION(XX,YY) :: soy
    REAL, INTENT(IN), DIMENSION(XX,YY) :: retent_dep
    REAL, INTENT(IN), DIMENSION(XX,YY) :: dist_rough
    REAL, INTENT(INOUT), DIMENSION(XX,YY) :: QBDRY
    REAL, INTENT(INOUT), DIMENSION(XX,YY) :: q_sfcflx_x,q_sfcflx_y
    REAL, INTENT(INOUT) :: QBDRYT

    REAL,    allocatable, DIMENSION(:,:), save :: ead, bval    ! per edge: tmp_adjust, boundary value
    INTEGER, allocatable, DIMENSION(:,:), save :: act, btyp    ! per edge: Dh update reached, boundary branch
    REAL,    allocatable, DIMENSION(:,:), save :: pv           ! packed boundary-edge values (nmx,4)
    INTEGER, allocatable, DIMENSION(:,:), save :: pf           ! packed boundary-edge flags  (nmx,4)
    integer :: i, nmx
    ! serial accumulator for the QBDRYT replay: VOLATILE keeps -O2 from vectorising (reassociating) the
    ! conditional sums below (checked with -Minfo=vect); same additions in the same order as the original
    REAL, VOLATILE :: qbt

    nmx = max(XX,YY)
    if (allocated(ead)) then
       if (size(ead,1) .ne. XX .or. size(ead,2) .ne. YY) deallocate(ead, bval, act, btyp, pv, pf)
    end if
    if (.not. allocated(ead)) allocate(ead(XX,YY), bval(XX,YY), act(XX,YY), btyp(XX,YY), &
                                       pv(nmx,4), pf(nmx,4))

    !!! Loop to route water in x-direction (edge kernel), DH gather + H = H + DH (cell kernel)
    call hyd_ro2_xedge_k(dt, dist, h, sox, retent_dep, dist_rough, XX, YY, q_sfcflx_x, &
                         ead, act, btyp, bval, pv, pf, nmx, left_id, right_id)
    call hyd_ro2_xcell_k(XX, YY, h, QBDRY, ead, act, btyp, bval)
    !$acc wait(1)

    ! QBDRYT updates of the x loop in the serial (j, then i) order: only i = 1 (branch 1) and
    ! i = XX-1 (branch 2) can contribute
    qbt = QBDRYT
    if (XX .ge. 2) then
       do i = 1, YY
          if (pf(i,1) .ne. 0) qbt=qbt + pv(i,1)*1000.
          if (pf(i,2) .ne. 0) qbt=qbt - pv(i,2)
       end do
    end if
    QBDRYT = qbt

    ! MPP_LAND_LR_COM(H,XX,YY,99) ; MPP_LAND_LR_COM(QBDRY,XX,YY,99): one LR-only device exchange
    call MPP_LAND_COM_GRP_DEV(XX, YY, 99, 1,h, 1,QBDRY, 0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil4, &
                              0,hdv_nil4, 0,hdv_nil8, 0,hdv_nil8, 0,hdv_nili, 1)

    !!!! Loop to route water in y-direction
    call hyd_ro2_yedge_k(dt, dist, h, soy, retent_dep, dist_rough, XX, YY, q_sfcflx_y, &
                         ead, act, btyp, bval, pv, pf, nmx, down_id, up_id)
    call hyd_ro2_ycell_k(XX, YY, h, QBDRY, ead, act, btyp, bval)
    !$acc wait(1)

    ! QBDRYT updates of the y loop in the serial (j, then i) order: row j = 1 (branch 1), then row
    ! j = YY-1 (branch 2); when YY-1 = 1 both come from the same row, per i
    qbt = QBDRYT
    if (YY .ge. 2) then
       do i = 1, XX
          if (pf(i,3) .ne. 0) qbt=qbt + pv(i,3)*1000.
          if (YY-1 .eq. 1) then
             if (pf(i,4) .ne. 0) qbt=qbt - pv(i,4)
          end if
       end do
       if (YY-1 .gt. 1) then
          do i = 1, XX
             if (pf(i,4) .ne. 0) qbt=qbt - pv(i,4)
          end do
       end if
    end if
    QBDRYT = qbt

    ! MPP_LAND_UB_COM(H,XX,YY,99) ; MPP_LAND_UB_COM(QBDRY,XX,YY,99): one UB-only device exchange
    call MPP_LAND_COM_GRP_DEV(XX, YY, 99, 1,h, 1,QBDRY, 0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil4, &
                              0,hdv_nil4, 0,hdv_nil8, 0,hdv_nil8, 0,hdv_nili, 2)

end subroutine ROUTE_OVERLAND2_dev

! x sweep, one thread per iteration (i,j), i = 1..XX-1 (i = XX: GOTO 998 in the original)
SUBROUTINE hyd_ro2_xedge_k(dt, dist, h, sox, retent_dep, dist_rough, XX, YY, q_sfcflx_x, &
                           ead, act, btyp, bval, pv, pf, nmx, lid, rid)
    IMPLICIT NONE
    INTEGER, INTENT(IN) :: XX, YY, nmx, lid, rid
    REAL, INTENT(IN) :: dt, dist(XX,YY,9)
    REAL, INTENT(IN), DIMENSION(XX,YY) :: h, sox, retent_dep, dist_rough
    REAL, DIMENSION(XX,YY) :: q_sfcflx_x, ead, bval
    INTEGER, DIMENSION(XX,YY) :: act, btyp
    REAL, DIMENSION(nmx,4) :: pv
    INTEGER, DIMENSION(nmx,4) :: pf
    REAL :: gsize, dhdx, sfx, alfax, hh, hh53, qqsfc, tmp_adjust, ea, bv
    INTEGER :: i, j, once, ac, bt

    !$acc parallel loop gang vector collapse(2) default(present) async(1) &
    !$acc   private(gsize, dhdx, sfx, alfax, hh, hh53, qqsfc, tmp_adjust, ea, bv, once, ac, bt)
    do j=1,YY
        do i=1,XX-1
            ac = 0
            bt = 0
            ea = 0.
            bv = 0.
            !$acc loop seq
            do once = 1, 1
                gsize = dist(i,j,3)

                ! check for detention storage?
                if (h(i,j).lt.retent_dep(i,j).AND.     &
                    h(i+1,j).lt.retent_dep(i+1,j)) exit

                dhdx = (h(i+1,j)/1000. - h(i,j)/1000.) / gsize  ! gisze-(m),h-(mm)

                sfx = (sox(i,j)-dhdx+1E-30)
                if (abs(sfx).lt.1E-20) sfx=1E-20
                alfax = ((abs(sfx))**0.5)/dist_rough(i,j)
                if (sfx.lt.0.) then
                    hh=(h(i+1,j)-retent_dep(i+1,j))/1000.
                else
                    hh=(h(i,j)-retent_dep(i,j))/1000.
                end if

                if ((retent_dep(i,j).gt.0.).AND.(hh.le.0.)) exit
                if (hh.lt.0.) then
                    exit
                end if

                hh53=hh**(5./3.)

                ! Calculate q-flux... (units (m))
                qqsfc = (sfx/abs(sfx))*alfax*hh53*dt/gsize
                q_sfcflx_x(I,J) = q_sfcflx_x(I,J) + qqsfc

                !yw changed as following:
                tmp_adjust=qqsfc*1000
                if(tmp_adjust .le. 0 ) exit
                if((h(i,j) - tmp_adjust) <0 )  then
                    tmp_adjust = h(i,j)
                end if
                if((h(i+1,j) + tmp_adjust) <0) then
                    tmp_adjust = -1*h(i+1,j)
                end if
                ! Dh(i,j) = Dh(i,j)-tmp_adjust ; Dh(i+1,j) = Dh(i+1,j) + tmp_adjust  (cell kernel)
                ac = 1
                ea = tmp_adjust

                !DG Boundary adjustments here
                !DG Constant Flux Condition
                if ((i.eq.1).AND.(sfx.lt.0).and. &
                        (lid .lt. 0) ) then
                    ! Dh(i,j) + qqsfc*1000. ; QBDRY(I,J) + qqsfc*1000. ; QBDRYT + qqsfc*1000.
                    bt = 1
                    bv = qqsfc
                else if ( (i.eq.(XX-1)).AND.(sfx.gt.0) &
                        .and. (rid .lt. 0) ) then
                    tmp_adjust = qqsfc*1000.
                    if(h(i+1,j).lt.tmp_adjust) tmp_adjust = h(i+1,j)
                    ! Dh(i+1,j) - tmp_adjust ; QBDRY(I+1,J) - tmp_adjust ; QBDRYT - tmp_adjust
                    bt = 2
                    bv = tmp_adjust
                end if
            end do
            act(i,j)  = ac
            ead(i,j)  = ea
            btyp(i,j) = bt
            bval(i,j) = bv
            if (i .eq. 1) then
                pf(j,1) = 0
                if (bt .eq. 1) pf(j,1) = 1
                pv(j,1) = bv
            end if
            if (i .eq. XX-1) then
                pf(j,2) = 0
                if (bt .eq. 2) pf(j,2) = 1
                pv(j,2) = bv
            end if
        end do
    end do
END SUBROUTINE hyd_ro2_xedge_k

! x sweep DH per cell in the serial order (iteration i-1, then iteration i), then H = H + DH
SUBROUTINE hyd_ro2_xcell_k(XX, YY, h, QBDRY, ead, act, btyp, bval)
    IMPLICIT NONE
    INTEGER, INTENT(IN) :: XX, YY
    REAL, DIMENSION(XX,YY) :: h, QBDRY
    REAL, INTENT(IN), DIMENSION(XX,YY) :: ead, bval
    INTEGER, INTENT(IN), DIMENSION(XX,YY) :: act, btyp
    REAL :: d
    integer :: i, j, im
    !$acc parallel loop gang vector collapse(2) default(present) async(1) private(d, im)
    do j = 1, YY
        do i = 1, XX
            d = 0
            im = max(i-1, 1)   ! = i-1 where used (i >= 2); keeps the access range inside the array
            if (i .ge. 2) then
                if (act(im,j) .ne. 0) then
                    d = d + ead(im,j)
                    if (btyp(im,j) .eq. 2) then
                        d = d - bval(im,j)
                        QBDRY(i,j) = QBDRY(i,j) - bval(im,j)
                    end if
                end if
            end if
            if (i .le. XX-1) then
                if (act(i,j) .ne. 0) then
                    d = d-ead(i,j)
                    if (btyp(i,j) .eq. 1) then
                        d = d + bval(i,j)*1000.
                        QBDRY(i,j)=QBDRY(i,j) + bval(i,j)*1000.
                    end if
                end if
            end if
            h(i,j) = h(i,j) + d
        end do
    end do
END SUBROUTINE hyd_ro2_xcell_k

! y sweep, one thread per iteration (i,j), j = 1..YY-1 (j = YY: GOTO 999 in the original)
SUBROUTINE hyd_ro2_yedge_k(dt, dist, h, soy, retent_dep, dist_rough, XX, YY, q_sfcflx_y, &
                           ead, act, btyp, bval, pv, pf, nmx, dnid, upid)
    IMPLICIT NONE
    INTEGER, INTENT(IN) :: XX, YY, nmx, dnid, upid
    REAL, INTENT(IN) :: dt, dist(XX,YY,9)
    REAL, INTENT(IN), DIMENSION(XX,YY) :: h, soy, retent_dep, dist_rough
    REAL, DIMENSION(XX,YY) :: q_sfcflx_y, ead, bval
    INTEGER, DIMENSION(XX,YY) :: act, btyp
    REAL, DIMENSION(nmx,4) :: pv
    INTEGER, DIMENSION(nmx,4) :: pf
    REAL :: gsize, dhdy, sfy, alfay, hh, hh53, qqsfc, tmp_adjust, ea, bv
    INTEGER :: i, j, once, ac, bt

    !$acc parallel loop gang vector collapse(2) default(present) async(1) &
    !$acc   private(gsize, dhdy, sfy, alfay, hh, hh53, qqsfc, tmp_adjust, ea, bv, once, ac, bt)
    do j=1,YY-1
        do i=1,XX
            ac = 0
            bt = 0
            ea = 0.
            bv = 0.
            !$acc loop seq
            do once = 1, 1
                gsize = dist(i,j,1)

                !! check for detention storage?
                if (h(i,j).lt.retent_dep(i,j).AND.     &
                    h(i,j+1).lt.retent_dep(i,j+1)) exit

                dhdy = (h(i,j+1)/1000. - h(i,j)/1000.) / gsize

                sfy = (soy(i,j)-dhdy+1E-30)
                if (abs(sfy).lt.1E-20) sfy=1E-20
                alfay = ((abs(sfy))**0.5)/dist_rough(i,j)
                if (sfy.lt.0.) then
                    hh=(h(i,j+1)-retent_dep(i,j+1))/1000.
                else
                    hh=(h(i,j)-retent_dep(i,j))/1000.
                end if

                if ((retent_dep(i,j).gt.0.).AND.(hh.le.0.)) exit
                if (hh.lt.0.) then
                    exit
                end if

                hh53=hh**(5./3.)

                ! Calculate q-flux...
                qqsfc = (sfy/abs(sfy))*alfay*hh53*dt / gsize
                q_sfcflx_y(I,J) = q_sfcflx_y(I,J) + qqsfc

                !yw changed as following:
                tmp_adjust=qqsfc*1000
                if(tmp_adjust .le. 0 ) exit

                if((h(i,j) - tmp_adjust) <0 )  then
                    tmp_adjust = h(i,j)
                end if
                if((h(i,j+1) + tmp_adjust) <0) then
                    tmp_adjust = -1*h(i,j+1)
                end if
                ! Dh(i,j) = Dh(i,j)-tmp_adjust ; Dh(i,j+1) = Dh(i,j+1) + tmp_adjust  (cell kernel)
                ac = 1
                ea = tmp_adjust

                !!DG Boundary adjustments here
                !!DG Constant Flux Condition
                if ((j.eq.1).AND.(sfy.lt.0)   &
                        .and. (dnid .lt. 0) ) then
                    ! Dh(i,j) + qqsfc*1000. ; QBDRY(I,J) + qqsfc*1000. ; QBDRYT + qqsfc*1000.
                    bt = 1
                    bv = qqsfc
                else if ((j.eq.(YY-1)).AND.(sfy.gt.0) &
                        .and. (upid .lt. 0) ) then
                    tmp_adjust = qqsfc*1000.
                    if(h(i,j+1).lt.tmp_adjust) tmp_adjust = h(i,j+1)
                    ! Dh(i,j+1) - tmp_adjust ; QBDRY(I,J+1) - tmp_adjust ; QBDRYT - tmp_adjust
                    bt = 2
                    bv = tmp_adjust
                end if
            end do
            act(i,j)  = ac
            ead(i,j)  = ea
            btyp(i,j) = bt
            bval(i,j) = bv
            if (j .eq. 1) then
                pf(i,3) = 0
                if (bt .eq. 1) pf(i,3) = 1
                pv(i,3) = bv
            end if
            if (j .eq. YY-1) then
                pf(i,4) = 0
                if (bt .eq. 2) pf(i,4) = 1
                pv(i,4) = bv
            end if
        end do
    end do
END SUBROUTINE hyd_ro2_yedge_k

! y sweep DH per cell in the serial order (iteration j-1, then iteration j), then H = H + DH
SUBROUTINE hyd_ro2_ycell_k(XX, YY, h, QBDRY, ead, act, btyp, bval)
    IMPLICIT NONE
    INTEGER, INTENT(IN) :: XX, YY
    REAL, DIMENSION(XX,YY) :: h, QBDRY
    REAL, INTENT(IN), DIMENSION(XX,YY) :: ead, bval
    INTEGER, INTENT(IN), DIMENSION(XX,YY) :: act, btyp
    REAL :: d
    integer :: i, j, jm
    !$acc parallel loop gang vector collapse(2) default(present) async(1) private(d, jm)
    do j = 1, YY
        do i = 1, XX
            d = 0
            jm = max(j-1, 1)   ! = j-1 where used (j >= 2); keeps the access range inside the array
            if (j .ge. 2) then
                if (act(i,jm) .ne. 0) then
                    d = d + ead(i,jm)
                    if (btyp(i,jm) .eq. 2) then
                        d = d - bval(i,jm)
                        QBDRY(i,j) = QBDRY(i,j) - bval(i,jm)
                    end if
                end if
            end if
            if (j .le. YY-1) then
                if (act(i,j) .ne. 0) then
                    d = d-ead(i,j)
                    if (btyp(i,j) .eq. 1) then
                        d = d + bval(i,j)*1000.
                        QBDRY(i,j)=QBDRY(i,j) + bval(i,j)*1000.
                    end if
                end if
            end if
            h(i,j) = h(i,j) + d
        end do
    end do
END SUBROUTINE hyd_ro2_ycell_k
! H7OVN end
#endif
