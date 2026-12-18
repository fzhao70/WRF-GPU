  module wrf_mod

    use, intrinsic :: iso_fortran_env, only : REAL64
    use constants_mod, only : CP, XLV
    use coupling_mod, only : Interp_horizontal, Calc_fire_wind
    use emis_mod, only : Calc_smoke_aod
    use interp_mod, only : HINTERP_NEAREST, HINTERP_BILINEAR
    use namelist_mod, only : namelist_t
    use proj_lc_mod, only : proj_lc_t
    use stderrout_mod, only : Stop_simulation, Print_message

    implicit none

    private

    public :: Interp_wrf2dvar_to_cfbm, Interp_wrfwinds_to_cfbm, Provide_atm_feedback
      ! phase 60 GPU port (stages 3 and 6): device coupling, selected at run time
    public :: Cfbm_coupling_on_device, Init_cfbm_interp_tables, Interp_wrf2dvars_to_cfbm_d, &
        Interp_wrfwinds_to_cfbm_d, Interp_wrf10mwinds_to_cfbm_d, Provide_atm_feedback_d, &
        cfbm_tab_i, cfbm_tab_j, cfbm_tab_di, cfbm_tab_dj

      ! phase 60 GPU port: cached path selection
    logical, save :: cpl_dev_checked = .false., cpl_dev_selected = .true.

      ! phase 60 GPU port (stage 3): WRF -> fire interpolation tables of the device coupling, built on the host
      ! by Init_cfbm_interp_tables at the first device-coupling call of a run (also after a restart; they
      ! are not in restart files). Per fire cell of every tile: cfbm_tab_i/j = nearest i_in, j_in or bilinear
      ! i0, j0; cfbm_tab_di/dj = bilinear di, dj (REAL64). Module variables, not state_fire_t components:
      ! CFBM runs one fire domain, and leaving state_fire_t (inside TYPE(domain)) unchanged keeps every
      ! other module's interface as built. The call site passes them as actual arguments.
    integer, dimension(:, :), allocatable, save :: cfbm_tab_i, cfbm_tab_j
    real(REAL64), dimension(:, :), allocatable, save :: cfbm_tab_di, cfbm_tab_dj
    integer, dimension(15), save :: cfbm_tab_key = 0

  contains

    subroutine Interp_wrf2dvar_to_cfbm (wrfatm2dvar, ims, ime, jms, jme, ifms, ifme, jfms, jfme, ifps, ifpe, jfps, jfpe, &
        lats_in, lons_in, proj, vals_out)

      implicit none

      integer, intent (in) :: ims, ime, jms, jme, &
                              ifms, ifme, jfms, jfme, &
                              ifps, ifpe, jfps, jfpe
      real, dimension(ims:ime, jms:jme), intent (in) :: wrfatm2dvar
      real, dimension(ifms:ifme, jfms:jfme), intent (in) :: lats_in, lons_in
      type (proj_lc_t), intent (in) :: proj
      real, dimension(ifms:ifme, jfms:jfme), intent (in out) :: vals_out

      integer :: i, j, i_wrf, j_wrf
      real :: i_real, j_real


      do j = jfps, jfpe
        do i = ifps, ifpe
          call proj%Calc_ij (lats_in(i, j), lons_in(i, j), i_real, j_real)
          i_wrf = min (max (ims, nint (i_real)), ime)
          j_wrf = min (max (jms, nint (j_real)), jme)
          vals_out(i, j) = wrfatm2dvar(i_wrf, j_wrf)
        end do
      end do

    end subroutine Interp_wrf2dvar_to_cfbm

    subroutine Interp_wrfwinds_to_cfbm (u_phy, v_phy, z_at_w, ims, ime, kms, kme, jms, jme, ids, ide, jds, jde, &
        ifms, ifme, jfms, jfme, kfds, kfde, num_tiles, i_start, i_end, j_start, j_end, lats_in, lons_in, proj, z0f, zsf, &
        fire_lsm_zcoupling, fire_lsm_zcoupling_ref, fire_wind_height, u_out, v_out, hinterp_opt)

      implicit none

      integer, intent (in) :: ims, ime, kms, kme, jms, jme, ids, ide, jds, jde, &
                              ifms, ifme, jfms, jfme, &
                              kfds, kfde, num_tiles, hinterp_opt
      integer, dimension (num_tiles), intent (in) :: i_start, i_end, j_start, j_end
      logical, intent (in) :: fire_lsm_zcoupling
      real, dimension(ims:ime, kms:kme, jms:jme), intent (in) :: u_phy, v_phy, z_at_w
      real, dimension(ifms:ifme, jfms:jfme), intent (in) :: lats_in, lons_in, z0f
      real, dimension(ifms:ifme, jfms:jfme), intent (in) :: zsf ! Fire-grid terrain elevation above sea level (m)
      type (proj_lc_t), intent (in) :: proj
      real, intent (in) :: fire_wind_height, fire_lsm_zcoupling_ref
      real, dimension(ifms:ifme, jfms:jfme), intent (in out) :: u_out, v_out

      integer :: k, ij, ifts, ifte, jfts, jfte
      real, dimension(:, :, :), allocatable :: u_fire, v_fire, z_fire


      ! Match Calc_fire_wind's common profile shape and logical vertical limits.
      allocate (u_fire(ifms:ifme, jfms:jfme, kfds:kfde))
      allocate (v_fire(ifms:ifme, jfms:jfme, kfds:kfde))
      allocate (z_fire(ifms:ifme, jfms:jfme, kfds:kfde))

      ! Map winds and interface heights over fire tiles before sampling profiles.
      ! Interp_profile consumes mass winds through kfde-2 and interfaces through
      ! kfde-1. Do not read unused vertical storage, which WRF may not initialize.
      do k = kfds, kfde - 2
        call Interp_horizontal (u_phy(:, k, :), proj, ims, ime, jms, jme, ids, ide, jds, jde, ifms, ifme, jfms, jfme, &
            num_tiles, i_start, i_end, j_start, j_end, hinterp_opt, lats_in, lons_in, u_fire(:, :, k))
        call Interp_horizontal (v_phy(:, k, :), proj, ims, ime, jms, jme, ids, ide, jds, jde, ifms, ifme, jfms, jfme, &
            num_tiles, i_start, i_end, j_start, j_end, hinterp_opt, lats_in, lons_in, v_fire(:, :, k))
      end do
      do k = kfds, kfde - 1
        call Interp_horizontal (z_at_w(:, k, :), proj, ims, ime, jms, jme, ids, ide, jds, jde, ifms, ifme, jfms, jfme, &
            num_tiles, i_start, i_end, j_start, j_end, hinterp_opt, lats_in, lons_in, z_fire(:, :, k))
      end do

      !$OMP PARALLEL DO   &
      !$OMP PRIVATE (ij, ifts, ifte, jfts, jfte)
      do ij = 1, num_tiles
        ifts = i_start(ij)
        ifte = i_end(ij)
        jfts = j_start(ij)
        jfte = j_end(ij)

        ! Restrict intent(out) to this tile so other tiles and halos are preserved.
        call Calc_fire_wind (u_fire, v_fire, z_fire, z0f, ifms, ifme, jfms, jfme, kfds, kfde, &
            fire_lsm_zcoupling, fire_lsm_zcoupling_ref, fire_wind_height, &
            ifts, ifte, jfts, jfte, ifts, ifte, jfts, jfte, &
            u_out(ifts:ifte, jfts:jfte), v_out(ifts:ifte, jfts:jfte), cap_winds = .false.)
      end do
      !$OMP END PARALLEL DO

    end subroutine  Interp_wrfwinds_to_cfbm

    subroutine Provide_atm_feedback (config_flags, &
            ifms, ifme, jfms, jfme,                &
            ifts, ifte, jfts, jfte,                &
            ifps, ifpe, jfps, jfpe,                &
            ids, ide, kds, kde, jds, jde,          &
            ims, ime, kms, kme, jms, jme,          &
            its, ite, kts, kte, jts, jte,          &
            sr_x, sr_y,                            &
            emis_smoke, smoke_tracer, tracer_opt,  &
            p_phy, t_phy, qv,                      &
            aod5502d_smoke,                        &
            fgrnhfx, fgrnqfx,                      &
            grnhfx, grnqfx, canhfx, canqfx,        &
            grnsmk,                                &
            alfg, alfc, z1can,                     &
            rho, dz8w, z_at_w,                     &
            mu, c1h, c2h,                          &
            rthfrten, rqvfrten)

      implicit none

      type (namelist_t), intent (in) :: config_flags
      integer, intent (in) :: ifms, ifme, jfms, jfme,       &
                              ifps, ifpe, jfps, jfpe,       &
                              ids, ide, kds, kde, jds, jde, &
                              ims, ime, kms, kme, jms, jme, &
                              its, ite, kts, kte, jts, jte, &
                              ifts, ifte, jfts, jfte, sr_x, sr_y

      real, dimension(ifms:ifme, jfms:jfme), intent (in) :: emis_smoke
      real, dimension(ims:ime, kms:kme, jms:jme), intent (in out), optional :: smoke_tracer
      integer, intent (in) :: tracer_opt
      real, dimension(ifms:ifme, jfms:jfme), intent (in) :: fgrnhfx, fgrnqfx
      real, dimension(ims:ime, kms:kme, jms:jme), intent (in) :: rho, dz8w, z_at_w, p_phy, t_phy, qv
      real, intent(in), dimension(ims:ime, jms:jme) :: mu   ! dry air mass (pa)
      real, intent(in), dimension(kms:kme) :: c1h, c2h      ! hybrid coordinate weights
      real, intent(in) :: alfg                              ! extinction depth surface fire heat (m)
      real, intent(in) :: alfc                              ! extinction depth crown  fire heat (m)
      real, intent(in) :: z1can                             ! height of crown fire heat release (m)
      real, dimension(ims:ime, jms:jme), intent (out) :: grnhfx, grnqfx, canhfx, canqfx, grnsmk, aod5502d_smoke
      real, intent(out), dimension(ims:ime, kms:kme, jms:jme) ::   &
           rthfrten, & ! theta tendency from fire (in mass units)
           rqvfrten    ! Qv tendency from fire (in mass units)

      logical, parameter :: DEBUG_LOCAL = .true.
      integer :: i, j, ibase, jbase, i_f, j_f, ioff, joff
      real :: avgw, convert_kg_m2_to_g_kg


      if (DEBUG_LOCAL) call Check_dims (its, ite, jts, jte, ifts, ifte, jfts, jfte, sr_x, sr_y)

      avgw = 1.0 / (sr_x * sr_y)
      do j = max (jds + 1, jts), min (jte, jde - 2)
        jbase = jfts + sr_y * (j - jts)
        do i = max (ids + 1, its), min (ite, ide - 2)
          ibase = ifts + sr_x * (i - its)
          canqfx(i, j) = 0.0
          canhfx(i, j) = 0.0
          grnsmk(i, j) = 0.0
          grnhfx(i, j) = 0.0
          grnqfx(i, j) = 0.0
          convert_kg_m2_to_g_kg = 1000.0 / (rho(i, kts, j) * dz8w(i, kts, j))
          do joff = 0, sr_y - 1
            j_f = joff + jbase
            do ioff = 0, sr_x - 1
              i_f = ioff + ibase
              grnsmk(i, j) = grnsmk(i, j) + emis_smoke(i_f, j_f)
              grnhfx(i, j) = grnhfx(i, j) + fgrnhfx(i_f, j_f) ! * config_flags%fire_atm_feedback
              grnqfx(i, j) = grnqfx(i, j) + fgrnqfx(i_f, j_f) ! * config_flags%fire_atm_feedback
            end do
          end do
          grnhfx(i, j) = grnhfx(i, j) * avgw
          grnqfx(i, j) = grnqfx(i, j) * avgw
          grnsmk(i, j) = grnsmk(i, j) * convert_kg_m2_to_g_kg * avgw
          if (tracer_opt == 3) smoke_tracer(i, kts, j) = smoke_tracer(i, kts, j) + grnsmk(i, j)
        end do
      end do

      call Fire_tendency (               &
            ids,ide - 1,kds,kde,jds,jde - 1,     & ! dimensions
            ims,ime,kms,kme,jms,jme,     &
            its,min (ite, ide-1),kts,kte,jts,min (jte, jde - 1),     &
            grnhfx,grnqfx,canhfx,canqfx, & ! heat fluxes summed up to  atm grid
            alfg,alfc,z1can,             & ! coeffients, properties, geometry
            z_at_w,dz8w,mu,c1h,c2h,rho,  &
            config_flags%fire_atm_feedback, &
            rthfrten,rqvfrten)             ! theta and Qv tendencies

      if (tracer_opt == 3) call Calc_smoke_aod (dz8w, p_phy, t_phy, qv, rho, smoke_tracer, aod5502d_smoke, &
           ids, ide, kds, kde, jds, jde,          &
           ims, ime, kms, kme, jms, jme,          &
           its, ite, kts, kte, jts, jte)

    contains

      subroutine Check_dims (its, ite, jts, jte, ifts, ifte, jfts, jfte, sr_x, sr_y)

        use, intrinsic :: iso_fortran_env, only : OUTPUT_UNIT

        implicit none

        integer, intent (in) :: its, ite, jts, jte, ifts, ifte, jfts, jfte, sr_x, sr_y

        integer :: isz1, jsz1, isz2, jsz2, ir, jr
        logical, parameter :: DEBUG_LOCAL = .false.


        isz1 = ite - its + 1
        jsz1 = jte - jts + 1
        isz2 = ifte - ifts + 1
        jsz2 = jfte - jfts + 1
        ir = isz2 / isz1
        jr = jsz2 / jsz1

        if (DEBUG_LOCAL) write (OUTPUT_UNIT, *) 'its, ite, jts, jte =', its, ite, jts, jte
        if (DEBUG_LOCAL) write (OUTPUT_UNIT, *) 'ifts, ifte, jfts, jfte =', ifts, ifte, jfts, jfte 
        if (DEBUG_LOCAL) write (OUTPUT_UNIT, *) 'isz1, jsz1, isz2, jsz2 =', isz1, jsz1, isz2, jsz2
        if (DEBUG_LOCAL) write (OUTPUT_UNIT, *) 'ir, jz =', ir, jr

        if (ir /= sr_x .or. jr /= sr_y) call Stop_simulation ('Tile dims do not preserve fire/atm ratio')

      end subroutine Check_dims

    end subroutine Provide_atm_feedback

    subroutine Fire_tendency(   &
        ids,ide, kds,kde, jds,jde,   & ! dimensions
        ims,ime, kms,kme, jms,jme,   &
        its,ite, kts,kte, jts,jte,   &
        grnhfx,grnqfx,canhfx,canqfx, & ! heat fluxes summed up to  atm grid
        alfg,alfc,z1can,             & ! coeffients, properties, geometry
        z_at_w,dz8w,mu,c1h,c2h,rho,  &
        fire_atm_feedback,           &
        rthfrten,rqvfrten)             ! theta and Qv tendencies

    ! This routine is atmospheric physics

    ! --- this routine takes fire generated heat and moisture fluxes and
    !     calculates their influence on the theta and water vapor
    ! --- note that these tendencies are valid at the Arakawa-A location

      use, intrinsic :: iso_fortran_env, only : OUTPUT_UNIT
      implicit none

    ! --- incoming variables

      integer, intent (in) :: ids, ide, kds, kde, jds, jde, &
                              ims, ime, kms, kme, jms, jme, &
                              its, ite, kts, kte, jts, jte

      real, intent(in), dimension(ims:ime, jms:jme) :: grnhfx,grnqfx  ! w/m^2
      real, intent(in), dimension(ims:ime, jms:jme) :: canhfx,canqfx  ! w/m^2
      real, intent(in), dimension(ims:ime, jms:jme) :: mu             ! dry air mass (pa)
      real, intent(in), dimension(kms:kme) :: c1h, c2h       ! hybrid coordinate weights

      real, intent(in), dimension(ims:ime, kms:kme, jms:jme) :: z_at_w ! m abv sealvl
      real, intent(in), dimension(ims:ime, kms:kme, jms:jme) :: dz8w   ! dz across w-lvl
      real, intent(in), dimension(ims:ime, kms:kme, jms:jme) :: rho    ! density

      real, intent(in) :: alfg     ! extinction depth surface fire heat (m)
      real, intent(in) :: alfc     ! extinction depth crown  fire heat (m)
      real, intent(in) :: z1can    ! height of crown fire heat release (m)

      real, intent(in) :: fire_atm_feedback

    ! --- outgoing variables

      real, intent(out), dimension(ims:ime, kms:kme, jms:jme) ::   &
           rthfrten, & ! theta tendency from fire (in mass units)
           rqvfrten    ! Qv tendency from fire (in mass units)
    ! --- local variables

      integer :: i,j,k
      integer :: i_st,i_en, j_st,j_en, k_st,k_en

      real :: cp_i
      real :: rho_i
      real :: xlv_i
      real :: z_w
      real :: fact_g, fact_c
      real :: alfg_i, alfc_i

      real, dimension( its:ite,kts:kte,jts:jte ) :: hfx,qfx


!      write (OUTPUT_UNIT, *) 'pajm: its, ite, jts, jte, kts, kte = ', its, ite, jts, jte, kts, kte
!      write (OUTPUT_UNIT, *) 'pajm: ids, ide, jds, jde, kds, kde = ', ids, ide, jds, jde, kds, kde
!      write (OUTPUT_UNIT, *) 'pajm: alfg,alfc,z1can = ', alfg,alfc,z1can

      do j=jts,jte
        do k=kts,min(kte+1,kde)
          do i=its,ite
            rthfrten(i,k,j)=0.
            rqvfrten(i,k,j)=0.
          enddo
        enddo
      enddo

      if (fire_atm_feedback <= 0.0) return

    ! --- set some local constants

      cp_i = 1.0 / CP     ! inverse of specific heat
      xlv_i = 1.0 / XLV   ! inverse of latent heat
      alfg_i = 1./alfg
      alfc_i = 1./alfc

    ! --- set loop indicies : note that

      i_st = MAX(its,ids+1)
      i_en = MIN(ite,ide-1)
      k_st = kts
      k_en = MIN(kte,kde-1)
      j_st = MAX(jts,jds+1)
      j_en = MIN(jte,jde-1)
    ! --- distribute fluxes

      do j = j_st,j_en
        do k = k_st,k_en
          do i = i_st,i_en

            ! --- set z (in meters above ground)

            z_w = z_at_w(i,k,j) - z_at_w(i, 1, j)

            ! --- heat flux

            fact_g = cp_i * EXP( - alfg_i * z_w )
            if ( z_w < z1can ) then
                   fact_c = cp_i
            else
                   fact_c = cp_i * EXP( - alfc_i * (z_w - z1can) )
            end if
            hfx(i,k,j) = fact_g * grnhfx(i,j) * fire_atm_feedback+ fact_c * canhfx(i,j)

            ! --- vapor flux

            fact_g = xlv_i * EXP( - alfg_i * z_w )
            if (z_w < z1can) then
                   fact_c = xlv_i
            else
                   fact_c = xlv_i * EXP( - alfc_i * (z_w - z1can) )
            end if
            qfx(i,k,j) = fact_g * grnqfx(i,j) * fire_atm_feedback + fact_c * canqfx(i,j)

!            if ((grnhfx(i,j) * fire_atm_feedback >0.) .and. (k == 1)) then
!              write (OUTPUT_UNIT, *) 'masih: grnhfx, grnqfx', grnhfx(i,j), grnqfx(i,j)
!              write (OUTPUT_UNIT, *) 'masih: hfx, qfx', hfx(i,1,j), qfx(i,1,j), hfx(i,1,j), qfx(i,1,j)
!            end if

          end do
        end do
      end do
    ! --- add flux divergence to tendencies
    !
    !   multiply by dry air mass (mu) to eliminate the need to
    !   call sr. calculate_phy_tend (in dyn_em/module_em.F)

      do j = j_st,j_en
        do k = k_st,k_en-1
          do i = i_st,i_en

            rho_i = 1./rho(i,k,j)

            rthfrten(i,k,j) = - (c1h(k)*mu(i,j)+c2h(k)) * rho_i * (hfx(i,k+1,j)-hfx(i,k,j)) / dz8w(i,k,j)
            rqvfrten(i,k,j) = - (c1h(k)*mu(i,j)+c2h(k)) * rho_i * (qfx(i,k+1,j)-qfx(i,k,j)) / dz8w(i,k,j)

          end do
        end do
      end do

      return

    end subroutine Fire_tendency

    !------------------------------------------------------------------------------------------------
    ! phase 60 GPU port (OpenACC) of the WRF <-> CFBM coupling (stage 3: atmosphere -> fire,
    ! stage 6: fire -> atmosphere). Conventions (as the stage 4 level set): every compute construct is
    ! async(1) default(present); kernels see only dummy arrays and local scalars (the call site passes
    ! grid% components as actual arguments); routine seq procedures take scalars by VALUE; no array
    ! sections or automatic arrays in device code; device routines are statement copies of the host
    ! routines above, which are unchanged and run when WRF_CFBM_HOST or WRF_CFBM_HOST_COUPLING is set.
    ! The call site drains queue 1 (!$acc wait(1)) before host code reads a device result.
    !------------------------------------------------------------------------------------------------

    function Cfbm_coupling_on_device () result (return_value)

      ! .true. (device coupling) unless WRF_CFBM_HOST (everything CFBM on the host) or
      ! WRF_CFBM_HOST_COUPLING (only this coupling group on the host) is set (non-empty). Read once
      ! and cached; same test as Cfbm_ls_on_device (level_set_mod) for WRF_CFBM_HOST.
      ! Built without OpenACC (neither WRF_OPENACC, defined by the WRF build, nor _OPENACC, defined by the
      ! compiler when it preprocesses with OpenACC on): .false., so that the upstream host routines run.

      implicit none

      logical :: return_value

#if defined(WRF_OPENACC) || defined(_OPENACC)
      integer :: ll1, ll2
      character (len = 8) :: v


      if (.not. cpl_dev_checked) then
        v = ' '
        ll1 = 0
        call get_environment_variable ('WRF_CFBM_HOST', v, length = ll1)
        v = ' '
        ll2 = 0
        call get_environment_variable ('WRF_CFBM_HOST_COUPLING', v, length = ll2)
        cpl_dev_selected = (ll1 == 0 .and. ll2 == 0)
        cpl_dev_checked = .true.
        if (cpl_dev_selected) then
          call Print_message ('CFBM: coupling runs on the device (set WRF_CFBM_HOST_COUPLING=1 for the host path)')
        else if (ll1 /= 0) then
          call Print_message ('CFBM: coupling runs on the host (WRF_CFBM_HOST is set)')
        else
          call Print_message ('CFBM: coupling runs on the host (WRF_CFBM_HOST_COUPLING is set)')
        end if
      end if

      return_value = cpl_dev_selected
#else
      return_value = .false.
#endif

    end function Cfbm_coupling_on_device

    subroutine Init_cfbm_interp_tables (proj, ims, ime, jms, jme, ids, ide, jds, jde, &
        ifms, ifme, jfms, jfme, num_tiles, i_start, i_end, j_start, j_end, hinterp_opt, lats_in, lons_in)

      ! Host. Builds the module tables cfbm_tab_* (Calc_interp_tables) on the first call, and again only
      ! if any key item differs from the call that built them (source bounds, hinterp_opt, fire memory
      ! and tile bounds, the bits of lat/lon of the first tile cell: guards against a second fire grid);
      ! otherwise returns at once. Called with the arguments the host path passes to Interp_horizontal
      ! (ids, ide - 1, jds, jde - 1 at the call site).

      implicit none

      type (proj_lc_t), intent (in) :: proj
      integer, intent (in) :: ims, ime, jms, jme, ids, ide, jds, jde, ifms, ifme, jfms, jfme, num_tiles, hinterp_opt
      integer, dimension (num_tiles), intent (in) :: i_start, i_end, j_start, j_end
      real, dimension(ifms:ifme, jfms:jfme), intent (in) :: lats_in, lons_in

      integer, dimension(15) :: key


      if (hinterp_opt /= HINTERP_NEAREST .and. hinterp_opt /= HINTERP_BILINEAR) &
          call Stop_simulation ('The horizontal interpolation option selected does not exist.')

      key = [max (ims, ids), min (ime, ide), max (jms, jds), min (jme, jde), hinterp_opt, &
          ifms, ifme, jfms, jfme, num_tiles, i_start(1), j_start(1), i_end(num_tiles), &
          transfer (lats_in(i_start(1), j_start(1)), 0), transfer (lons_in(i_start(1), j_start(1)), 0)]

      if (allocated (cfbm_tab_i)) then
        if (all (key == cfbm_tab_key)) return
        !$acc wait(1)
        !$acc exit data delete(cfbm_tab_i, cfbm_tab_j, cfbm_tab_di, cfbm_tab_dj)
        deallocate (cfbm_tab_i, cfbm_tab_j, cfbm_tab_di, cfbm_tab_dj)
      end if
      allocate (cfbm_tab_i(ifms:ifme, jfms:jfme), cfbm_tab_j(ifms:ifme, jfms:jfme))
      allocate (cfbm_tab_di(ifms:ifme, jfms:jfme), cfbm_tab_dj(ifms:ifme, jfms:jfme))

      call Calc_interp_tables (proj, ims, ime, jms, jme, ids, ide, jds, jde, &
          ifms, ifme, jfms, jfme, num_tiles, i_start, i_end, j_start, j_end, hinterp_opt, &
          lats_in, lons_in, cfbm_tab_i, cfbm_tab_j, cfbm_tab_di, cfbm_tab_dj)

      !$acc enter data copyin(cfbm_tab_i, cfbm_tab_j, cfbm_tab_di, cfbm_tab_dj)
      cfbm_tab_key = key

    end subroutine Init_cfbm_interp_tables

    subroutine Calc_interp_tables (proj_data_in, ims, ime, jms, jme, ids, ide, jds, jde, &
        ifms, ifme, jfms, jfme, num_tiles, i_start, i_end, j_start, j_end, hinterp_opt, &
        lats_out, lons_out, tab_i, tab_j, tab_di, tab_dj)

      ! Host. Per fire cell of every tile, what the loops of interp_mod Interp_horizontal_nearest /
      ! Interp_horizontal_bilinear compute from proj%Calc_ij (same statements, same Calc_ij):
      ! nearest i_in, j_in -> tab_i, tab_j; bilinear i0, j0, di, dj -> tab_i, tab_j, tab_di, tab_dj.
      ! hinterp_opt is HINTERP_NEAREST or HINTERP_BILINEAR (checked by the caller). Cells outside the
      ! tiles are 0 and never read.

      implicit none

      type (proj_lc_t), intent (in) :: proj_data_in
      integer, intent (in) :: ifms, ifme, jfms, jfme, ims, ime, jms, jme, ids, ide, jds, jde, num_tiles, hinterp_opt
      integer, dimension (num_tiles), intent (in) :: i_start, i_end, j_start, j_end
      real, dimension (ifms:ifme, jfms:jfme), intent (in) :: lats_out, lons_out
      integer, dimension (ifms:ifme, jfms:jfme), intent (out) :: tab_i, tab_j
      real(REAL64), dimension (ifms:ifme, jfms:jfme), intent (out) :: tab_di, tab_dj

      integer :: ij, ifts, ifte, jfts, jfte
      integer :: i, j, i_in, j_in, i0, j0, ilo, ihi, jlo, jhi
      real :: i_real, j_real
      real(REAL64) :: di, dj


      tab_i = 0
      tab_j = 0
      tab_di = 0.0_REAL64
      tab_dj = 0.0_REAL64

      ilo = max (ims, ids)
      ihi = min (ime, ide)
      jlo = max (jms, jds)
      jhi = min (jme, jde)

      do ij = 1, num_tiles
        ifts = i_start(ij)
        ifte = i_end(ij)
        jfts = j_start(ij)
        jfte = j_end(ij)
        do j = jfts, jfte
          do i = ifts, ifte
            call proj_data_in%Calc_ij (lats_out(i, j), lons_out(i, j), i_real, j_real)
            if (hinterp_opt == HINTERP_NEAREST) then
              i_in = min (max (ilo, nint (i_real)), ihi)
              j_in = min (max (jlo, nint (j_real)), jhi)
              tab_i(i, j) = i_in
              tab_j(i, j) = j_in
            else
              i0 = max (ilo, min (ihi - 1, int (floor (i_real))))
              j0 = max (jlo, min (jhi - 1, int (floor (j_real))))
              di = max (0.0_REAL64, min (1.0_REAL64, real(i_real, REAL64) - i0))
              dj = max (0.0_REAL64, min (1.0_REAL64, real(j_real, REAL64) - j0))
              tab_i(i, j) = i0
              tab_j(i, j) = j0
              tab_di(i, j) = di
              tab_dj(i, j) = dj
            end if
          end do
        end do
      end do

    end subroutine Calc_interp_tables

    function Hinterp_pt_d (data_in, ims, ime, jms, jme, hinterp_opt, ihi, jhi, i0, j0, di, dj) result (return_value)

      ! device: value at one fire cell. Nearest: the assignment of Interp_horizontal_nearest (i0, j0 =
      ! i_in, j_in). Bilinear: the i1/j1 and data_out statements of Interp_horizontal_bilinear.

      !$acc routine seq

      implicit none

      integer, value :: ims, ime, jms, jme, hinterp_opt, ihi, jhi, i0, j0
      real(REAL64), value :: di, dj
      real, dimension(ims:ime, jms:jme), intent (in) :: data_in
      real :: return_value

      integer :: i1, j1


      if (hinterp_opt == HINTERP_NEAREST) then
        return_value = data_in(i0, j0)
      else
          ! A one-cell source extent reduces interpolation to that cell.
        i1 = min (i0 + 1, ihi)
        j1 = min (j0 + 1, jhi)
          ! Accumulate in double precision before rounding the mapped field.
        return_value = (1.0_REAL64 - di) * (1.0_REAL64 - dj) * data_in(i0, j0) + &
            di * (1.0_REAL64 - dj) * data_in(i1, j0) + &
            (1.0_REAL64 - di) * dj * data_in(i0, j1) + &
            di * dj * data_in(i1, j1)
      end if

    end function Hinterp_pt_d

    function Hinterp_sum_pt_d (data_a, data_b, ims, ime, jms, jme, hinterp_opt, ihi, jhi, i0, j0, di, dj) &
        result (return_value)

      ! device: as Hinterp_pt_d for the field data_a + data_b. The host passes the array expression
      ! (grid%rainc + grid%rainnc), a default-real temporary; each corner sum is formed here in a
      ! default-real local, then the same interpolation statement is applied.

      !$acc routine seq

      implicit none

      integer, value :: ims, ime, jms, jme, hinterp_opt, ihi, jhi, i0, j0
      real(REAL64), value :: di, dj
      real, dimension(ims:ime, jms:jme), intent (in) :: data_a, data_b
      real :: return_value

      integer :: i1, j1
      real :: d00, d10, d01, d11


      if (hinterp_opt == HINTERP_NEAREST) then
        d00 = data_a(i0, j0) + data_b(i0, j0)
        return_value = d00
      else
        i1 = min (i0 + 1, ihi)
        j1 = min (j0 + 1, jhi)
        d00 = data_a(i0, j0) + data_b(i0, j0)
        d10 = data_a(i1, j0) + data_b(i1, j0)
        d01 = data_a(i0, j1) + data_b(i0, j1)
        d11 = data_a(i1, j1) + data_b(i1, j1)
        return_value = (1.0_REAL64 - di) * (1.0_REAL64 - dj) * d00 + &
            di * (1.0_REAL64 - dj) * d10 + &
            (1.0_REAL64 - di) * dj * d01 + &
            di * dj * d11
      end if

    end function Hinterp_sum_pt_d

    function Hinterp_lev_pt_d (data_in, ims, ime, kms, kme, jms, jme, k, hinterp_opt, ihi, jhi, i0, j0, di, dj) &
        result (return_value)

      ! device: as Hinterp_pt_d for level k of a 3-D atmosphere array (host: data_in(:, k, :) passed to
      ! Interp_horizontal, a copy of the same values).

      !$acc routine seq

      implicit none

      integer, value :: ims, ime, kms, kme, jms, jme, k, hinterp_opt, ihi, jhi, i0, j0
      real(REAL64), value :: di, dj
      real, dimension(ims:ime, kms:kme, jms:jme), intent (in) :: data_in
      real :: return_value

      integer :: i1, j1


      if (hinterp_opt == HINTERP_NEAREST) then
        return_value = data_in(i0, k, j0)
      else
        i1 = min (i0 + 1, ihi)
        j1 = min (j0 + 1, jhi)
        return_value = (1.0_REAL64 - di) * (1.0_REAL64 - dj) * data_in(i0, k, j0) + &
            di * (1.0_REAL64 - dj) * data_in(i1, k, j0) + &
            (1.0_REAL64 - di) * dj * data_in(i0, k, j1) + &
            di * dj * data_in(i1, k, j1)
      end if

    end function Hinterp_lev_pt_d

    subroutine Interp_wrf2dvars_to_cfbm_d (znt, t2, q2, psfc, rainc, rainnc, ims, ime, jms, jme, ids, ide, jds, jde, &
        ifms, ifme, jfms, jfme, num_tiles, i_start, i_end, j_start, j_end, hinterp_opt, &
        tab_i, tab_j, tab_di, tab_dj, fz0, fire_t2, fire_q2, fire_psfc, fire_rain)

      ! device copy of the five Interp_horizontal calls of the call site (znt, t2, q2, psfc,
      ! rainc + rainnc), one kernel per tile. The per-cell projection is replaced by the table.

      implicit none

      integer, intent (in) :: ims, ime, jms, jme, ids, ide, jds, jde, ifms, ifme, jfms, jfme, num_tiles, hinterp_opt
      integer, dimension (num_tiles), intent (in) :: i_start, i_end, j_start, j_end
      real, dimension(ims:ime, jms:jme), intent (in) :: znt, t2, q2, psfc, rainc, rainnc
      integer, dimension(ifms:ifme, jfms:jfme), intent (in) :: tab_i, tab_j
      real(REAL64), dimension(ifms:ifme, jfms:jfme), intent (in) :: tab_di, tab_dj
      real, dimension(ifms:ifme, jfms:jfme), intent (in out) :: fz0, fire_t2, fire_q2, fire_psfc, fire_rain

      integer :: ij, ifts, ifte, jfts, jfte, i, j, i0, j0, ihi, jhi
      real(REAL64) :: di, dj


      if (hinterp_opt /= HINTERP_NEAREST .and. hinterp_opt /= HINTERP_BILINEAR) &
          call Stop_simulation ('The horizontal interpolation option selected does not exist.')

      ihi = min (ime, ide)
      jhi = min (jme, jde)

      do ij = 1, num_tiles
        ifts = i_start(ij)
        ifte = i_end(ij)
        jfts = j_start(ij)
        jfte = j_end(ij)

        !$acc parallel loop gang vector collapse(2) async(1) default(present) private(i0, j0, di, dj)
        do j = jfts, jfte
          do i = ifts, ifte
            i0 = tab_i(i, j)
            j0 = tab_j(i, j)
            di = tab_di(i, j)
            dj = tab_dj(i, j)
            fz0(i, j) = Hinterp_pt_d (znt, ims, ime, jms, jme, hinterp_opt, ihi, jhi, i0, j0, di, dj)
            fire_t2(i, j) = Hinterp_pt_d (t2, ims, ime, jms, jme, hinterp_opt, ihi, jhi, i0, j0, di, dj)
            fire_q2(i, j) = Hinterp_pt_d (q2, ims, ime, jms, jme, hinterp_opt, ihi, jhi, i0, j0, di, dj)
            fire_psfc(i, j) = Hinterp_pt_d (psfc, ims, ime, jms, jme, hinterp_opt, ihi, jhi, i0, j0, di, dj)
            fire_rain(i, j) = Hinterp_sum_pt_d (rainc, rainnc, ims, ime, jms, jme, hinterp_opt, ihi, jhi, i0, j0, di, dj)
          end do
        end do
      end do

    end subroutine Interp_wrf2dvars_to_cfbm_d

    subroutine Interp_wrf10mwinds_to_cfbm_d (u10, v10, ims, ime, jms, jme, ids, ide, jds, jde, &
        ifms, ifme, jfms, jfme, num_tiles, i_start, i_end, j_start, j_end, hinterp_opt, &
        tab_i, tab_j, tab_di, tab_dj, nfuel_cat, n_waf, waf_cat, uf, vf)

      ! device copy of wind_vinterp_opt = 1 (VINTERP_WINDS_FROM_10M_WINDS): Interp_horizontal of u10
      ! and v10, then state_fire_t%Apply_wafs (waf_cat = fuels%waf), per cell in one kernel per tile.

      implicit none

      integer, intent (in) :: ims, ime, jms, jme, ids, ide, jds, jde, ifms, ifme, jfms, jfme, num_tiles, hinterp_opt, n_waf
      integer, dimension (num_tiles), intent (in) :: i_start, i_end, j_start, j_end
      real, dimension(ims:ime, jms:jme), intent (in) :: u10, v10
      integer, dimension(ifms:ifme, jfms:jfme), intent (in) :: tab_i, tab_j
      real(REAL64), dimension(ifms:ifme, jfms:jfme), intent (in) :: tab_di, tab_dj
      real, dimension(ifms:ifme, jfms:jfme), intent (in) :: nfuel_cat
      real, dimension(n_waf), intent (in) :: waf_cat
      real, dimension(ifms:ifme, jfms:jfme), intent (in out) :: uf, vf

      integer :: ij, ifts, ifte, jfts, jfte, i, j, i0, j0, ihi, jhi
      real(REAL64) :: di, dj
      real :: waf, utmp, vtmp


      if (hinterp_opt /= HINTERP_NEAREST .and. hinterp_opt /= HINTERP_BILINEAR) &
          call Stop_simulation ('The horizontal interpolation option selected does not exist.')

      ihi = min (ime, ide)
      jhi = min (jme, jde)

      do ij = 1, num_tiles
        ifts = i_start(ij)
        ifte = i_end(ij)
        jfts = j_start(ij)
        jfte = j_end(ij)

        !$acc parallel loop gang vector collapse(2) async(1) default(present) private(i0, j0, di, dj, waf, utmp, vtmp)
        do j = jfts, jfte
          do i = ifts, ifte
            i0 = tab_i(i, j)
            j0 = tab_j(i, j)
            di = tab_di(i, j)
            dj = tab_dj(i, j)
            utmp = Hinterp_pt_d (u10, ims, ime, jms, jme, hinterp_opt, ihi, jhi, i0, j0, di, dj)
            vtmp = Hinterp_pt_d (v10, ims, ime, jms, jme, hinterp_opt, ihi, jhi, i0, j0, di, dj)
              ! Apply_wafs
            waf = waf_cat(int (nfuel_cat(i, j)))
            uf(i, j) = waf * utmp
            vf(i, j) = waf * vtmp
          end do
        end do
      end do

    end subroutine Interp_wrf10mwinds_to_cfbm_d

    subroutine Interp_wrfwinds_to_cfbm_d (u_phy, v_phy, z_at_w, ims, ime, kms, kme, jms, jme, ids, ide, jds, jde, &
        ifms, ifme, jfms, jfme, kfds, kfde, num_tiles, i_start, i_end, j_start, j_end, hinterp_opt, &
        tab_i, tab_j, tab_di, tab_dj, z0f, fire_lsm_zcoupling, fire_lsm_zcoupling_ref, fire_wind_height, u_out, v_out)

      ! device copy of Interp_wrfwinds_to_cfbm (wind_vinterp_opt = 0): Interp_horizontal of u_phy, v_phy
      ! (levels kfds:kfde-2) and z_at_w (kfds:kfde-1), then Calc_fire_wind (cap_winds = .false.) ->
      ! Interp_profile per fire cell. Fused, one kernel per tile, without the fire-grid 3-D arrays: each
      ! cell interpolates horizontally (same statement, same table) only the levels the vertical search
      ! of Interp_profile reads, when it reads them. altw/hgt (automatic arrays in Interp_profile) become
      ! rolling scalars. Interp_profile receives the profiles as assumed-shape u3d(i, j, :), so its
      ! uin(k) is fire level kfds - 1 + k; that mapping is kept (lev = kfds - 1 + k; kfds = 1 in WRF).
      ! logfwh and fire_wind_height_local do not depend on the cell; they are formed on the host with
      ! the Interp_profile statements and passed in.

      implicit none

      integer, intent (in) :: ims, ime, kms, kme, jms, jme, ids, ide, jds, jde, &
                              ifms, ifme, jfms, jfme, kfds, kfde, num_tiles, hinterp_opt
      integer, dimension (num_tiles), intent (in) :: i_start, i_end, j_start, j_end
      real, dimension(ims:ime, kms:kme, jms:jme), intent (in) :: u_phy, v_phy, z_at_w
      integer, dimension(ifms:ifme, jfms:jfme), intent (in) :: tab_i, tab_j
      real(REAL64), dimension(ifms:ifme, jfms:jfme), intent (in) :: tab_di, tab_dj
      real, dimension(ifms:ifme, jfms:jfme), intent (in) :: z0f
      logical, intent (in) :: fire_lsm_zcoupling
      real, intent (in) :: fire_wind_height, fire_lsm_zcoupling_ref
      real, dimension(ifms:ifme, jfms:jfme), intent (in out) :: u_out, v_out

      real, parameter :: VK_KAPPA = 0.4
      integer :: ij, ifts, ifte, jfts, jfte, i, j, i0, j0, ihi, jhi, k, kdmax
      real(REAL64) :: di, dj
      real :: logfwh, fire_wind_height_local
      real :: z0fl, altw_b, altw_k, altw_k1, ht, hgt_prev, loght, loglast, logz0, uout, vout, &
          uk, vk, ukm1, vkm1, uf_temp, vf_temp, wsf, wsf1, z0fc, ust_d


      if (hinterp_opt /= HINTERP_NEAREST .and. hinterp_opt /= HINTERP_BILINEAR) &
          call Stop_simulation ('The horizontal interpolation option selected does not exist.')

      ihi = min (ime, ide)
      jhi = min (jme, jde)

        ! max layer to interpolate from, can be less
      kdmax = kfde - 2

        ! extrapolate mid-flame height from fire_lsm_zcoupling_ref?
      if (fire_lsm_zcoupling) then
        logfwh = log (fire_lsm_zcoupling_ref)
        fire_wind_height_local = fire_lsm_zcoupling_ref
      else
        logfwh = log (fire_wind_height)
        fire_wind_height_local = fire_wind_height
      end if

      do ij = 1, num_tiles
        ifts = i_start(ij)
        ifte = i_end(ij)
        jfts = j_start(ij)
        jfte = j_end(ij)

        !$acc parallel loop gang vector collapse(2) async(1) default(present) &
        !$acc private(i0, j0, di, dj, k, z0fl, altw_b, altw_k, altw_k1, ht, hgt_prev, loght, loglast, logz0, uout, vout, &
        !$acc         uk, vk, ukm1, vkm1, uf_temp, vf_temp, wsf, wsf1, z0fc, ust_d)
        do j = jfts, jfte
          do i = ifts, ifte
            i0 = tab_i(i, j)
            j0 = tab_j(i, j)
            di = tab_di(i, j)
            dj = tab_dj(i, j)
            z0fl = z0f(i, j)

              ! interpolate u
            if (fire_wind_height_local > z0fl)then
                ! altitude of the bottom w-point, altw(kfds)
              altw_b = Hinterp_lev_pt_d (z_at_w, ims, ime, kms, kme, jms, jme, kfds - 1 + kfds, hinterp_opt, &
                  ihi, jhi, i0, j0, di, dj)
              altw_k = altw_b
              hgt_prev = 0.0
              !$acc loop seq
              do k = kfds, kdmax
                  ! altw(k + 1)
                altw_k1 = Hinterp_lev_pt_d (z_at_w, ims, ime, kms, kme, jms, jme, kfds - 1 + k + 1, hinterp_opt, &
                    ihi, jhi, i0, j0, di, dj)
                  ! height of the mass point above the ground, hgt(k)
                ht = 0.5 * (altw_k + altw_k1) - altw_b
                if (ht >= fire_wind_height_local) then
                    ! found layer k this point is in
                  loght = log(ht)
                  if (k == kfds) then
                      ! first layer, log linear interpolation from 0 at zr
                    logz0 = log(z0fl)
                    uk = Hinterp_lev_pt_d (u_phy, ims, ime, kms, kme, jms, jme, kfds - 1 + k, hinterp_opt, &
                        ihi, jhi, i0, j0, di, dj)
                    vk = Hinterp_lev_pt_d (v_phy, ims, ime, kms, kme, jms, jme, kfds - 1 + k, hinterp_opt, &
                        ihi, jhi, i0, j0, di, dj)
                    uout = uk * (logfwh - logz0) / (loght - logz0)
                    vout = vk * (logfwh - logz0) / (loght - logz0)
                  else
                      ! log linear interpolation
                    loglast = log (hgt_prev)
                    ukm1 = Hinterp_lev_pt_d (u_phy, ims, ime, kms, kme, jms, jme, kfds - 1 + k - 1, hinterp_opt, &
                        ihi, jhi, i0, j0, di, dj)
                    uk = Hinterp_lev_pt_d (u_phy, ims, ime, kms, kme, jms, jme, kfds - 1 + k, hinterp_opt, &
                        ihi, jhi, i0, j0, di, dj)
                    vkm1 = Hinterp_lev_pt_d (v_phy, ims, ime, kms, kme, jms, jme, kfds - 1 + k - 1, hinterp_opt, &
                        ihi, jhi, i0, j0, di, dj)
                    vk = Hinterp_lev_pt_d (v_phy, ims, ime, kms, kme, jms, jme, kfds - 1 + k, hinterp_opt, &
                        ihi, jhi, i0, j0, di, dj)
                    uout = ukm1 + (uk - ukm1) * (logfwh - loglast) / (loght - loglast)
                    vout = vkm1 + (vk - vkm1) * (logfwh - loglast) / (loght - loglast)
                  end if
                  exit
                end if
                if (k == kdmax) then
                    ! last layer, still not high enough
                  uout = Hinterp_lev_pt_d (u_phy, ims, ime, kms, kme, jms, jme, kfds - 1 + k, hinterp_opt, &
                      ihi, jhi, i0, j0, di, dj)
                  vout = Hinterp_lev_pt_d (v_phy, ims, ime, kms, kme, jms, jme, kfds - 1 + k, hinterp_opt, &
                      ihi, jhi, i0, j0, di, dj)
                end if
                hgt_prev = ht
                altw_k = altw_k1
              end do
            else
                ! roughness higher than the fire wind height
              uout = 0.0
              vout = 0.0
            end if

              ! Extrapol wind to target height
            if (fire_lsm_zcoupling) then
              uf_temp = uout
              vf_temp = vout
              wsf = max (sqrt (uf_temp ** 2.0 + vf_temp ** 2.0), 0.1)
              z0fc = z0fl
              ust_d = wsf * VK_KAPPA / log(fire_lsm_zcoupling_ref / z0fc)
              wsf1 = (ust_d / VK_KAPPA) * log((fire_wind_height + z0fc) / z0fc)
              uout = wsf1 * uf_temp / wsf
              vout = wsf1 * vf_temp / wsf
            end if

            u_out(i, j) = uout
            v_out(i, j) = vout
          end do
        end do
      end do

    end subroutine Interp_wrfwinds_to_cfbm_d

    subroutine Provide_atm_feedback_d (fire_atm_feedback, &
            ifms, ifme, jfms, jfme,                &
            ifts, ifte, jfts, jfte,                &
            ifps, ifpe, jfps, jfpe,                &
            ids, ide, kds, kde, jds, jde,          &
            ims, ime, kms, kme, jms, jme,          &
            its, ite, kts, kte, jts, jte,          &
            sr_x, sr_y,                            &
            emis_smoke, smoke_tracer, tracer_opt,  &
            p_phy, t_phy, qv,                      &
            aod5502d_smoke,                        &
            fgrnhfx, fgrnqfx,                      &
            grnhfx, grnqfx, canhfx, canqfx,        &
            grnsmk,                                &
            alfg, alfc, z1can,                     &
            rho, dz8w, z_at_w,                     &
            mu, c1h, c2h,                          &
            rthfrten, rqvfrten)

      ! device copy of Provide_atm_feedback (one tile). Same arguments, except config_flags (only
      ! config_flags%fire_atm_feedback was read: passed as a scalar) and smoke_tracer (not optional;
      ! read and written only when tracer_opt == 3, as in the host routine).

      implicit none

      real, intent (in) :: fire_atm_feedback
      integer, intent (in) :: ifms, ifme, jfms, jfme,       &
                              ifps, ifpe, jfps, jfpe,       &
                              ids, ide, kds, kde, jds, jde, &
                              ims, ime, kms, kme, jms, jme, &
                              its, ite, kts, kte, jts, jte, &
                              ifts, ifte, jfts, jfte, sr_x, sr_y

      real, dimension(ifms:ifme, jfms:jfme), intent (in) :: emis_smoke
      real, dimension(ims:ime, kms:kme, jms:jme), intent (in out) :: smoke_tracer
      integer, intent (in) :: tracer_opt
      real, dimension(ifms:ifme, jfms:jfme), intent (in) :: fgrnhfx, fgrnqfx
      real, dimension(ims:ime, kms:kme, jms:jme), intent (in) :: rho, dz8w, z_at_w, p_phy, t_phy, qv
      real, intent(in), dimension(ims:ime, jms:jme) :: mu   ! dry air mass (pa)
      real, intent(in), dimension(kms:kme) :: c1h, c2h      ! hybrid coordinate weights
      real, intent(in) :: alfg                              ! extinction depth surface fire heat (m)
      real, intent(in) :: alfc                              ! extinction depth crown  fire heat (m)
      real, intent(in) :: z1can                             ! height of crown fire heat release (m)
      real, dimension(ims:ime, jms:jme), intent (in out) :: grnhfx, grnqfx, canhfx, canqfx, grnsmk, aod5502d_smoke
      real, intent(in out), dimension(ims:ime, kms:kme, jms:jme) ::   &
           rthfrten, & ! theta tendency from fire (in mass units)
           rqvfrten    ! Qv tendency from fire (in mass units)

      logical, parameter :: DEBUG_LOCAL = .true.
      integer :: i, j, ibase, jbase, i_f, j_f, ioff, joff
      real :: avgw, convert_kg_m2_to_g_kg


      if (DEBUG_LOCAL) call Check_dims_d (its, ite, jts, jte, ifts, ifte, jfts, jfte, sr_x, sr_y)

      avgw = 1.0 / (sr_x * sr_y)
      !$acc parallel loop gang vector collapse(2) async(1) default(present) &
      !$acc private(ibase, jbase, i_f, j_f, ioff, joff, convert_kg_m2_to_g_kg)
      do j = max (jds + 1, jts), min (jte, jde - 2)
        do i = max (ids + 1, its), min (ite, ide - 2)
          jbase = jfts + sr_y * (j - jts)
          ibase = ifts + sr_x * (i - its)
          canqfx(i, j) = 0.0
          canhfx(i, j) = 0.0
          grnsmk(i, j) = 0.0
          grnhfx(i, j) = 0.0
          grnqfx(i, j) = 0.0
          convert_kg_m2_to_g_kg = 1000.0 / (rho(i, kts, j) * dz8w(i, kts, j))
          !$acc loop seq
          do joff = 0, sr_y - 1
            j_f = joff + jbase
            !$acc loop seq
            do ioff = 0, sr_x - 1
              i_f = ioff + ibase
              grnsmk(i, j) = grnsmk(i, j) + emis_smoke(i_f, j_f)
              grnhfx(i, j) = grnhfx(i, j) + fgrnhfx(i_f, j_f) ! * config_flags%fire_atm_feedback
              grnqfx(i, j) = grnqfx(i, j) + fgrnqfx(i_f, j_f) ! * config_flags%fire_atm_feedback
            end do
          end do
          grnhfx(i, j) = grnhfx(i, j) * avgw
          grnqfx(i, j) = grnqfx(i, j) * avgw
          grnsmk(i, j) = grnsmk(i, j) * convert_kg_m2_to_g_kg * avgw
          if (tracer_opt == 3) smoke_tracer(i, kts, j) = smoke_tracer(i, kts, j) + grnsmk(i, j)
        end do
      end do

      call Fire_tendency_d (               &
            ids,ide - 1,kds,kde,jds,jde - 1,     & ! dimensions
            ims,ime,kms,kme,jms,jme,     &
            its,min (ite, ide-1),kts,kte,jts,min (jte, jde - 1),     &
            grnhfx,grnqfx,canhfx,canqfx, & ! heat fluxes summed up to  atm grid
            alfg,alfc,z1can,             & ! coeffients, properties, geometry
            z_at_w,dz8w,mu,c1h,c2h,rho,  &
            fire_atm_feedback, &
            rthfrten,rqvfrten)             ! theta and Qv tendencies

      if (tracer_opt == 3) call Calc_smoke_aod_d (dz8w, p_phy, t_phy, qv, rho, smoke_tracer, aod5502d_smoke, &
           ids, ide, kds, kde, jds, jde,          &
           ims, ime, kms, kme, jms, jme,          &
           its, ite, kts, kte, jts, jte)

    contains

      subroutine Check_dims_d (its, ite, jts, jte, ifts, ifte, jfts, jfte, sr_x, sr_y)

        ! host; copy of Check_dims (internal to Provide_atm_feedback)

        use, intrinsic :: iso_fortran_env, only : OUTPUT_UNIT

        implicit none

        integer, intent (in) :: its, ite, jts, jte, ifts, ifte, jfts, jfte, sr_x, sr_y

        integer :: isz1, jsz1, isz2, jsz2, ir, jr
        logical, parameter :: DEBUG_LOCAL = .false.


        isz1 = ite - its + 1
        jsz1 = jte - jts + 1
        isz2 = ifte - ifts + 1
        jsz2 = jfte - jfts + 1
        ir = isz2 / isz1
        jr = jsz2 / jsz1

        if (DEBUG_LOCAL) write (OUTPUT_UNIT, *) 'its, ite, jts, jte =', its, ite, jts, jte
        if (DEBUG_LOCAL) write (OUTPUT_UNIT, *) 'ifts, ifte, jfts, jfte =', ifts, ifte, jfts, jfte
        if (DEBUG_LOCAL) write (OUTPUT_UNIT, *) 'isz1, jsz1, isz2, jsz2 =', isz1, jsz1, isz2, jsz2
        if (DEBUG_LOCAL) write (OUTPUT_UNIT, *) 'ir, jz =', ir, jr

        if (ir /= sr_x .or. jr /= sr_y) call Stop_simulation ('Tile dims do not preserve fire/atm ratio')

      end subroutine Check_dims_d

    end subroutine Provide_atm_feedback_d

    subroutine Fire_tendency_d(   &
        ids,ide, kds,kde, jds,jde,   & ! dimensions
        ims,ime, kms,kme, jms,jme,   &
        its,ite, kts,kte, jts,jte,   &
        grnhfx,grnqfx,canhfx,canqfx, & ! heat fluxes summed up to  atm grid
        alfg,alfc,z1can,             & ! coeffients, properties, geometry
        z_at_w,dz8w,mu,c1h,c2h,rho,  &
        fire_atm_feedback,           &
        rthfrten,rqvfrten)             ! theta and Qv tendencies

      ! device copy of Fire_tendency. The automatic arrays hfx, qfx become per-column rolling scalars:
      ! one thread per (i, j) runs k = k_st, k_en with the host statements for hfx(i,k,j), qfx(i,k,j),
      ! and writes the divergence of level k - 1 (host second loop, k = k_st, k_en - 1) as soon as
      ! hfx/qfx of level k exist.

      implicit none

    ! --- incoming variables

      integer, intent (in) :: ids, ide, kds, kde, jds, jde, &
                              ims, ime, kms, kme, jms, jme, &
                              its, ite, kts, kte, jts, jte

      real, intent(in), dimension(ims:ime, jms:jme) :: grnhfx,grnqfx  ! w/m^2
      real, intent(in), dimension(ims:ime, jms:jme) :: canhfx,canqfx  ! w/m^2
      real, intent(in), dimension(ims:ime, jms:jme) :: mu             ! dry air mass (pa)
      real, intent(in), dimension(kms:kme) :: c1h, c2h       ! hybrid coordinate weights

      real, intent(in), dimension(ims:ime, kms:kme, jms:jme) :: z_at_w ! m abv sealvl
      real, intent(in), dimension(ims:ime, kms:kme, jms:jme) :: dz8w   ! dz across w-lvl
      real, intent(in), dimension(ims:ime, kms:kme, jms:jme) :: rho    ! density

      real, intent(in) :: alfg     ! extinction depth surface fire heat (m)
      real, intent(in) :: alfc     ! extinction depth crown  fire heat (m)
      real, intent(in) :: z1can    ! height of crown fire heat release (m)

      real, intent(in) :: fire_atm_feedback

    ! --- outgoing variables

      real, intent(in out), dimension(ims:ime, kms:kme, jms:jme) ::   &
           rthfrten, & ! theta tendency from fire (in mass units)
           rqvfrten    ! Qv tendency from fire (in mass units)
    ! --- local variables

      integer :: i,j,k
      integer :: i_st,i_en, j_st,j_en, k_st,k_en

      real :: cp_i
      real :: rho_i
      real :: xlv_i
      real :: z_w
      real :: fact_g, fact_c
      real :: alfg_i, alfc_i

      real :: hfx_k, qfx_k, hfx_km1, qfx_km1
      real :: negzero


      !$acc parallel loop gang vector collapse(3) async(1) default(present)
      do j=jts,jte
        do k=kts,min(kte+1,kde)
          do i=its,ite
            rthfrten(i,k,j)=0.
            rqvfrten(i,k,j)=0.
          enddo
        enddo
      enddo

      if (fire_atm_feedback <= 0.0) return
      negzero = sign (0.0, -1.0)

    ! --- set some local constants

      cp_i = 1.0 / CP     ! inverse of specific heat
      xlv_i = 1.0 / XLV   ! inverse of latent heat
      alfg_i = 1./alfg
      alfc_i = 1./alfc

    ! --- set loop indicies : note that

      i_st = MAX(its,ids+1)
      i_en = MIN(ite,ide-1)
      k_st = kts
      k_en = MIN(kte,kde-1)
      j_st = MAX(jts,jds+1)
      j_en = MIN(jte,jde-1)

    ! --- distribute fluxes, add flux divergence to tendencies
    !
    !   multiply by dry air mass (mu) to eliminate the need to
    !   call sr. calculate_phy_tend (in dyn_em/module_em.F)

      !$acc parallel loop gang vector collapse(2) async(1) default(present) &
      !$acc private(k, z_w, fact_g, fact_c, rho_i, hfx_k, qfx_k, hfx_km1, qfx_km1)
      do j = j_st,j_en
        do i = i_st,i_en
            ! phase 60 (stage 12): exact early-out. With the four fluxes zero, hfx_k and qfx_k are the same signed zero
            ! at every level (fact_g, fact_c >= +0, fire_atm_feedback > 0), so every difference is +0 and every
            ! tendency below is -(positive * positive * (+0) / positive) = -0.0: store that constant.
          if (grnhfx(i,j) == 0.0 .and. grnqfx(i,j) == 0.0 .and. canhfx(i,j) == 0.0 .and. canqfx(i,j) == 0.0) then
            !$acc loop seq
            do k = k_st + 1, k_en
              rthfrten(i,k-1,j) = negzero
              rqvfrten(i,k-1,j) = negzero
            end do
            cycle
          end if
          hfx_km1 = 0.0
          qfx_km1 = 0.0
          !$acc loop seq
          do k = k_st,k_en

            ! --- set z (in meters above ground)

            z_w = z_at_w(i,k,j) - z_at_w(i, 1, j)

            ! --- heat flux

            fact_g = cp_i * EXP( - alfg_i * z_w )
            if ( z_w < z1can ) then
                   fact_c = cp_i
            else
                   fact_c = cp_i * EXP( - alfc_i * (z_w - z1can) )
            end if
            hfx_k = fact_g * grnhfx(i,j) * fire_atm_feedback+ fact_c * canhfx(i,j)

            ! --- vapor flux

            fact_g = xlv_i * EXP( - alfg_i * z_w )
            if (z_w < z1can) then
                   fact_c = xlv_i
            else
                   fact_c = xlv_i * EXP( - alfc_i * (z_w - z1can) )
            end if
            qfx_k = fact_g * grnqfx(i,j) * fire_atm_feedback + fact_c * canqfx(i,j)

            ! --- divergence of level k - 1: host (hfx(i,k+1,j)-hfx(i,k,j)) at k - 1

            if (k > k_st) then

              rho_i = 1./rho(i,k-1,j)

              rthfrten(i,k-1,j) = - (c1h(k-1)*mu(i,j)+c2h(k-1)) * rho_i * (hfx_k-hfx_km1) / dz8w(i,k-1,j)
              rqvfrten(i,k-1,j) = - (c1h(k-1)*mu(i,j)+c2h(k-1)) * rho_i * (qfx_k-qfx_km1) / dz8w(i,k-1,j)

            end if

            hfx_km1 = hfx_k
            qfx_km1 = qfx_k

          end do
        end do
      end do

      return

    end subroutine Fire_tendency_d

    pure function Calc_rh_d (p, t, qv) result (rh)

      ! device copy of emis_mod Calc_rh

      !$acc routine seq

      implicit none

      real, value :: p, t, qv
      real :: rh

      real, parameter :: PQ0 = 379.90516, A2 = 17.2693882, A3= 273.16, A4 = 35.86, RHMIN = 1.0, RHMAX = 100.0
      real :: q, qs


      q = qv / (1.0 + qv)
      qs = PQ0 / p * exp (A2 * (t - A3) / (t - A4))
      rh = 100.0 * q / qs
      rh = max (min (rh, RHMAX), RHMIN)

    end function Calc_rh_d

    subroutine Calc_smoke_aod_d (dz8w, p_phy, t_phy, qv, rho, smoke_tracer, aod5502d_smoke, &
        ids, ide, kds, kde, jds, jde,          &
        ims, ime, kms, kme, jms, jme,          &
        its, ite, kts, kte, jts, jte)

      ! device copy of emis_mod Calc_smoke_aod (DEBUG_LOCAL print dropped: a .false. parameter)

      implicit none

      integer, intent (in) :: ids, ide, kds, kde, jds, jde, &
                              ims, ime, kms, kme, jms, jme, &
                              its, ite, kts, kte, jts, jte
      real, dimension(ims:ime, kms:kme, jms:jme), intent (in) :: dz8w, p_phy, t_phy, qv, rho, smoke_tracer
      real, dimension(ims:ime, jms:jme), intent (in out) ::  aod5502d_smoke

                                   ! 4.0 abs + 0.5 scattering [m2 g-1]
      real, parameter :: MASS_EXT_COEF = 4.5, RH_CRIT = 0.3, RH_MAX = 0.95, CONVERT_PERCENT_TO_UNITLESS = 0.01
      real :: rh, augm_ext_coef
      integer :: i, k, j


      !$acc parallel loop gang vector collapse(2) async(1) default(present) private(k, rh, augm_ext_coef)
      Loop_j_aod : do j = jts, min (jte, jde - 1)
        Loop_i_aod : do i = its, min (ite, ide - 1)
          aod5502d_smoke(i, j) = 0.0
          !$acc loop seq
          Loop_k_aod : do k = kts, min (kte, kde - 1)
              ! phase 60 (stage 12): exact early-out. A level without smoke adds +-0 (finite coefficient, rho, dz8w)
              ! to the column sum, which leaves the sum unchanged: skip its relative humidity and power.
            if (smoke_tracer(i, k, j) == 0.0) cycle Loop_k_aod
            rh = CONVERT_PERCENT_TO_UNITLESS * Calc_rh_d (p_phy(i, k, j), t_phy(i, k, j), qv(i, k, j))
            rh = min (rh, RH_MAX)
            if (rh > RH_CRIT) then
              augm_ext_coef = MASS_EXT_COEF * ((1.0 - RH_CRIT) / (1.0 - rh)) ** 0.18
            else
              augm_ext_coef = MASS_EXT_COEF
            end if                                      !  [m2 g-1]        [g smoke kg-1 air]     [kg air m-3]    [m]
            aod5502d_smoke(i, j) = aod5502d_smoke(i, j) + augm_ext_coef * smoke_tracer(i, k, j) * rho(i, k, j) * dz8w(i, k, j)
          end do Loop_k_aod
        end do Loop_i_aod
      end do Loop_j_aod

    end subroutine Calc_smoke_aod_d

  end module wrf_mod
