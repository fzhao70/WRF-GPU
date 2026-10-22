
!WRF:MEDIATION_LAYER:FIRE_MODEL
! Routines dealing with the atmosphere

module module_fr_fire_atm

use module_model_constants, only: cp,xlv
use module_fr_fire_util
use module_state_description, only: num_tracer 
use module_state_description, only: p_fire_smoke

! phase 47 round 3: Truncated Gaussian (fire_sfc_flx=1, fire_smk_scheme=1) device path.
! Persistent scratch for the TG proportions; the device path is the default, environment variable
! WRF_FIRE_TG_HOST (any value) selects the (fixed) host path for comparison runs.
real, allocatable, dimension(:,:,:), save :: fs_prop_h, fs_prop_s
integer, save :: tg_dev_state = -1

contains

logical function fire_tg_device()
implicit none
integer :: ll
character(len=8) :: v
if(tg_dev_state.lt.0)then
    v=' '
    call get_environment_variable('WRF_FIRE_TG_HOST',v,length=ll)
    if(ll.gt.0)then
        tg_dev_state=0
    else
        tg_dev_state=1
    endif
endif
fire_tg_device=(tg_dev_state.eq.1)
end function fire_tg_device

! DME subroutine for passive tracers
subroutine add_fire_tracer_emissions(    &
       tracer_opt,dt,dx,dy,              &
       ifms,ifme,jfms,jfme,              &
       ifts,ifte,jtfs,jfte,              &
       ids,ide,kds,kde,jds,jde,          &
       ims,ime,kms,kme,jms,jme,          &
       its,ite,kts,kte,jts,jte,          &
       rho,dz8w,                         &
       burnt_area_dt,fgip,               &
       tracer,fire_tracer_smoke,         &
       fire_smk_scheme,fire_smk_peak,fire_smk_ext,fire_tg_ub,zs,z_at_w  & !for Truncated Gaussian dist. 
)

implicit none
! arguments
integer,intent(in)::tracer_opt
real,intent(in)::fire_tracer_smoke
real,intent(in)::dt,dx,dy
integer,intent(in)::ifms,ifme,jfms,jfme,ifts,ifte,jtfs,jfte,ids,ide,kds,kde,jds,jde,ims,ime,kms,kme,jms,jme,its,ite,kts,kte,jts,jte
real,intent(in)::rho(ims:ime,kms:kme,jms:jme),dz8w(ims:ime,kms:kme,jms:jme)
real,intent(in),dimension(ifms:ifme,jfms:jfme)::burnt_area_dt,fgip
real,intent(inout)::tracer(ims:ime,kms:kme,jms:jme,num_tracer)

integer, intent(in) :: fire_smk_scheme !switch for smoke release
real, intent(in) :: fire_smk_peak !peak smoke release height for TG
real, intent(in) :: fire_smk_ext  !smoke extinction depth for TG
real, intent(in) :: fire_tg_ub    !upper bound of TG
real, intent(in), dimension( ims:ime,kms:kme,jms:jme ) :: z_at_w ! m abv sealvl
real, intent(in), dimension( ims:ime,jms:jme ) :: zs  ! topography (m abv sealvl)

! local
integer::isz1,jsz1,isz2,jsz2,ir,jr
integer::i,j,ibase,jbase,i_f,ioff,j_f,joff
real::avgw,emis,conv
integer :: i_st,i_en,j_st,j_en

!local for TG
integer :: k,k_st,k_en
real, dimension(its:ite,kts:kte,jts:jte) :: prop_smk

isz1 = ite-its+1
jsz1 = jte-jts+1
isz2 = ifte-ifts+1
jsz2 = jfte-jtfs+1
ir=isz2/isz1
jr=jsz2/jsz1
avgw = 1.0/(ir*jr)

! --- set loop indicies
i_st = MAX(its,ids+1)
i_en = MIN(ite,ide-2)
j_st = MAX(jts,jds+1)
j_en = MIN(jte,jde-2)

! --- check if TG used: init prop_smk
if (fire_smk_scheme .eq. 1) then
   k_st = kts
   k_en = MIN(kte,kde-1)
   if (num_tracer > 0 .and. fire_tg_device()) then
      ! phase 47: device TG smoke release (same statements as the host path below)
      call add_fire_tracer_emissions_tg_d(                &
             dx,dy,ifms,ifme,jfms,jfme,ifts,ifte,jtfs,jfte, &
             ids,ide,kds,kde,jds,jde,ims,ime,kms,kme,jms,jme,its,ite,kts,kte,jts,jte, &
             rho,dz8w,burnt_area_dt,fgip,                    &
             tracer(ims,kms,jms,p_fire_smoke),fire_tracer_smoke, &
             fire_smk_peak,fire_tg_ub,fire_smk_ext,z_at_w,zs)
      return
   end if
   call tg_dist(ims,ime, kms,kme, jms,jme, its,ite, kts,kte, jts,jte, &
                i_st,i_en, j_st,j_en, k_st,k_en, dz8w, &
                fire_smk_peak,fire_tg_ub,fire_smk_ext,z_at_w,zs, &
                prop_smk)
end if

do j=j_st,j_en
    jbase=jtfs+jr*(j-jts)
    do i=i_st,i_st
       ibase=ifts+ir*(i-its)
       do joff=0,jr-1
           j_f=joff+jbase
           do ioff=0,ir-1
               i_f=ioff+ibase
               if (num_tracer > 0)then
                  if (fire_smk_scheme .eq. 0)then
                     emis=avgw*fire_tracer_smoke*burnt_area_dt(i_f,j_f)*fgip(i_f,j_f)*1000/(rho(i,kts,j)*dz8w(i,kts,j)) ! g_smoke/kg_air
                     tracer(i,kts,j,p_fire_smoke)=tracer(i,kts,j,p_fire_smoke)+emis
                  
                  else if (fire_smk_scheme .eq. 1)then
                     do k = k_st,k_en
                        emis=prop_smk(i,k,j)*avgw*fire_tracer_smoke*burnt_area_dt(i_f,j_f)*fgip(i_f,j_f)*1000/(rho(i,k,j)*dz8w(i,k,j)) ! g_smoke/kg_air
                        tracer(i,k,j,p_fire_smoke)=tracer(i,k,j,p_fire_smoke)+emis
                     end do
                  else
                     call wrf_error_fatal('Invalid fire smoke release option: check fire_smk_scheme namelist option')
                  end if
               end if
           enddo
       enddo
    enddo
enddo

end subroutine add_fire_tracer_emissions

!
!***
!

SUBROUTINE fire_tendency( &
    ids,ide, kds,kde, jds,jde,   & ! dimensions
    ims,ime, kms,kme, jms,jme,   &
    its,ite, kts,kte, jts,jte,   &
    grnhfx,grnqfx,canhfx,canqfx, & ! heat fluxes summed up to  atm grid
    alfg,alfc,z1can,             & ! coeffients, properties, geometry
    fire_sfc_flx,fire_heat_peak,fire_tg_ub,  & !options for heat release
    zs,z_at_w,dz8w,mu,c1h,c2h,rho, &
    rthfrten,rqvfrten)             ! theta and Qv tendencies

! This routine is atmospheric physics
! it does NOT go into module_fr_fire_phys because it is not related to fire physical processes

! --- this routine takes fire generated heat and moisture fluxes and
!     calculates their influence on the theta and water vapor
! --- note that these tendencies are valid at the Arakawa-A location

   IMPLICIT NONE

! --- incoming variables

   INTEGER , INTENT(in) :: ids,ide, kds,kde, jds,jde, &
                           ims,ime, kms,kme, jms,jme, &
                           its,ite, kts,kte, jts,jte

   REAL, INTENT(in), DIMENSION( ims:ime,jms:jme ) :: grnhfx,grnqfx  ! W/m^2
   REAL, INTENT(in), DIMENSION( ims:ime,jms:jme ) :: canhfx,canqfx  ! W/m^2
   REAL, INTENT(in), DIMENSION( ims:ime,jms:jme ) :: zs  ! topography (m abv sealvl)
   REAL, INTENT(in), DIMENSION( ims:ime,jms:jme ) :: mu  ! dry air mass (Pa)
   REAL, INTENT(in), DIMENSION( kms:kme         ) :: c1h, c2h ! Hybrid coordinate weights

   REAL, INTENT(in), DIMENSION( ims:ime,kms:kme,jms:jme ) :: z_at_w ! m abv sealvl
   REAL, INTENT(in), DIMENSION( ims:ime,kms:kme,jms:jme ) :: dz8w   ! dz across w-lvl
   REAL, INTENT(in), DIMENSION( ims:ime,kms:kme,jms:jme ) :: rho    ! density

   REAL, INTENT(in) :: alfg ! extinction depth surface fire heat (m)
   REAL, INTENT(in) :: alfc ! extinction depth crown  fire heat (m)
   REAL, INTENT(in) :: z1can    ! height of crown fire heat release (m)
   INTEGER, INTENT(in) :: fire_sfc_flx  !switch for the heat release scheme
   REAL, INTENT(in) :: fire_heat_peak   !peak heat release height for TG
   REAL, INTENT(in) :: fire_tg_ub       !upper bound for TG

! --- outgoing variables

   REAL, INTENT(out), DIMENSION( ims:ime,kms:kme,jms:jme ) ::   &
       rthfrten, & ! theta tendency from fire (in mass units)
       rqvfrten    ! Qv tendency from fire (in mass units)
! --- local variables

   INTEGER :: i,j,k
   INTEGER :: i_st,i_en, j_st,j_en, k_st,k_en

   REAL :: cp_i
   REAL :: rho_i
   REAL :: xlv_i
   REAL :: z_w
   REAL :: fact_g, fact_c
   REAL :: alfg_i, alfc_i

   REAL, DIMENSION( its:ite,kts:kte,jts:jte ) :: prop_heat !proportion of heat to be released fro TG dist.

   REAL, DIMENSION( its:ite,kts:kte,jts:jte ) :: hfx,qfx
   
!!   character(len=128)::msg

        if (fire_sfc_flx .eq. 1) then
           if (fire_tg_device()) then
              ! phase 47: device TG heat release (same statements as the host path below)
              call fire_tendency_tg_d( &
                   ids,ide, kds,kde, jds,jde,   &
                   ims,ime, kms,kme, jms,jme,   &
                   its,ite, kts,kte, jts,jte,   &
                   grnhfx,grnqfx,canhfx,canqfx, &
                   alfg,alfc,z1can,             &
                   fire_heat_peak,fire_tg_ub,   &
                   zs,z_at_w,dz8w,mu,c1h,c2h,rho, &
                   rthfrten,rqvfrten)
              return
           end if
        end if

        do j=jts,jte
            do k=kts,min(kte+1,kde)
               do i=its,ite
                   rthfrten(i,k,j)=0.
                   rqvfrten(i,k,j)=0.
               enddo
            enddo
        enddo


! --- set some local constants
   

   cp_i = 1./cp     ! inverse of specific heat
   xlv_i = 1./xlv   ! inverse of latent heat
   alfg_i = 1./alfg
   alfc_i = 1./alfc

!!write(msg,'(8e11.3)')cp,cp_i,xlv,xlv_i,alfg,alfc,z1can
!!call message(msg)

   call print_2d_stats(its,ite,jts,jte,ims,ime,jms,jme,grnhfx,'fire_tendency:grnhfx')
   call print_2d_stats(its,ite,jts,jte,ims,ime,jms,jme,grnqfx,'fire_tendency:grnqfx')

! --- set loop indicies : note that

   i_st = MAX(its,ids+1)
   i_en = MIN(ite,ide-1)
   k_st = kts
   k_en = MIN(kte,kde-1)
   j_st = MAX(jts,jds+1)
   j_en = MIN(jte,jde-1)

! --- check if TG is used, and create proportion
   if (fire_sfc_flx .eq. 1) then !Truncated Gaussian scheme
      call tg_dist(ims,ime, kms,kme, jms,jme, its,ite, kts,kte, jts,jte, &
                   i_st,i_en, j_st,j_en, k_st,k_en, dz8w, &
                   fire_heat_peak,fire_tg_ub,alfg,z_at_w,zs, &
                   prop_heat)
   end if

! --- distribute fluxes
   DO j = j_st,j_en
      DO k = k_st,k_en
         DO i = i_st,i_en
            if (fire_sfc_flx .eq. 0) then
                ! --- set z (in meters above ground)
                z_w = z_at_w(i,k,j) - zs(i,j) ! should be zero when k=k_st

                ! --- heat flux
                fact_g = cp_i * EXP( - alfg_i * z_w )
                IF ( z_w < z1can ) THEN
                   fact_c = cp_i
                ELSE
                   fact_c = cp_i * EXP( - alfc_i * (z_w - z1can) )
                END IF
                hfx(i,k,j) = fact_g * grnhfx(i,j) + fact_c * canhfx(i,j)

!!              write(msg,2)i,k,j,z_w,grnhfx(i,j),hfx(i,k,j)
!!2             format('hfx:',3i4,6e11.3)
!!              call message(msg)

                ! --- vapor flux

                fact_g = xlv_i * EXP( - alfg_i * z_w )
                IF (z_w < z1can) THEN
                   fact_c = xlv_i
                ELSE
                   fact_c = xlv_i * EXP( - alfc_i * (z_w - z1can) )
                END IF
                qfx(i,k,j) = fact_g * grnqfx(i,j) + fact_c * canqfx(i,j)
            
!!              if(hfx(i,k,j).ne.0. .or. qfx(i,k,j) .ne. 0.)then
!!                  write(msg,1)i,k,j,hfx(i,k,j),qfx(i,k,j)
!!1                 format('tend:',3i6,2e11.3)
!!                  call message(msg)
!               endif
            else if (fire_sfc_flx .eq. 1) then !Truncated Gaussian scheme
               ! upstream fix: z_w was never set here (uninitialised); same definition as fire_sfc_flx=0
               z_w = z_at_w(i,k,j) - zs(i,j)
               ! heat flux
               fact_g = prop_heat(i,k,j) * cp_i
               IF ( z_w < z1can ) THEN
                  fact_c = cp_i
               ELSE
                  fact_c = cp_i * prop_heat(i,k,j)
               END IF
               hfx(i,k,j) = fact_g * grnhfx(i,j) + fact_c * canhfx(i,j) ! upstream fix: canhfx (was canqfx)
            
               ! vapor flux
               fact_g = prop_heat(i,k,j) * xlv_i
               IF (z_w < z1can) THEN
                  fact_c = xlv_i
               ELSE
                  fact_c = xlv_i * prop_heat(i,k,j)
               END IF
               qfx(i,k,j) = fact_g * grnqfx(i,j) + fact_c * canqfx(i,j)

            else
               call wrf_error_fatal('Invalid fire heat release option: check fire_sfc_flx namelist option')
            end if

         END DO
      END DO
   END DO

! --- add flux divergence to tendencies
!
!   multiply by dry air mass (mu) to eliminate the need to
!   call sr. calculate_phy_tend (in dyn_em/module_em.F)

   DO j = j_st,j_en
      DO k = k_st,k_en-1
         DO i = i_st,i_en

            rho_i = 1./rho(i,k,j)

            rthfrten(i,k,j) = - (c1h(k)*mu(i,j)+c2h(k)) * rho_i * (hfx(i,k+1,j)-hfx(i,k,j)) / dz8w(i,k,j)
            rqvfrten(i,k,j) = - (c1h(k)*mu(i,j)+c2h(k)) * rho_i * (qfx(i,k+1,j)-qfx(i,k,j)) / dz8w(i,k,j)

         END DO
      END DO
   END DO

   call print_3d_stats(its,ite,kts,kte,jts,jte,ims,ime,kms,kme,jms,jme,rthfrten,'fire_tendency:rthfrten')
   call print_3d_stats(its,ite,kts,kte,jts,jte,ims,ime,kms,kme,jms,jme,rqvfrten,'fire_tendency:rqvfrten')

   RETURN

END SUBROUTINE fire_tendency

SUBROUTINE tg_dist(ims,ime, kms,kme, jms,jme, its,ite, kts,kte, jts,jte, &
                   i_st,i_en, j_st,j_en, k_st,k_en, dz8w, &
                   fire_peak_hgt,fire_tg_ub,fire_ext_depth,z_at_w,zs, &
                   prop)
   !!!! Truncated Gaussian Distribution Subroutine for Heat and Smoke Release
   !!!! Developed by: Kasra Shamsaei (Univ. of Nevada, Reno) and Tim Juliano (NCAR/RAL)
   !!!! Supervised by: Branko Kosovic (NCAR/RAL)

   IMPLICIT NONE

   INTEGER, INTENT(in) :: ims,ime, kms,kme, jms,jme
   INTEGER, INTENT(in) :: its,ite, kts,kte, jts,jte  ! bounds of prop as declared by the callers
   INTEGER, INTENT(in) :: i_st,i_en, j_st,j_en, k_st,k_en     !loop indices
   REAL, INTENT(in), DIMENSION( ims:ime,kms:kme,jms:jme ) :: dz8w   ! dz across w-lvl
   REAL, INTENT(in) :: fire_peak_hgt    !peak heat release height for Truncated Gaussian scheme
   REAL, INTENT(in) :: fire_tg_ub       !upper bound for the Truncated Gaussian scheme
   REAL, INTENT(in) :: fire_ext_depth   !extinction depth surface fire heat (m)
   REAL, INTENT(in), DIMENSION( ims:ime,kms:kme,jms:jme ) :: z_at_w ! m abv sealvl
   REAL, INTENT(in), DIMENSION( ims:ime,jms:jme ) :: zs  ! topography (m abv sealvl)
   ! upstream fix: was (i_st:i_en,k_st:k_en,j_st:j_en) while the callers pass (its:ite,kts:kte,jts:jte)
   REAL, INTENT(out), DIMENSION( its:ite,kts:kte,jts:jte ) :: prop !proportion of heat or smoke to be released

   ! --- local for Truncated Gaussian
   INTEGER :: i,j,k

   REAL, PARAMETER :: acoef = 167./148., bcoef = 11./109., fire_tg_lb = 0.
   REAL :: xia, xib
   REAL :: phi_a, phi_b
   REAL :: xi
   REAL :: dz
   REAL :: z_w
   REAL :: prop_temp

   xia = (fire_tg_lb-fire_peak_hgt)/(0.5*fire_ext_depth)
   xib = (fire_tg_ub-fire_peak_hgt)/(0.5*fire_ext_depth)

   phi_a = 0.5*(1.+tanh(acoef*xia+bcoef*(xia**3)))
   phi_b = 0.5*(1.+tanh(acoef*xib+bcoef*(xib**3)))

   DO j = j_st,j_en
      DO k = k_st,k_en
         DO i = i_st,i_en

            ! upstream fix: z_w was never set (uninitialised); height above ground of w level k
            z_w = z_at_w(i,k,j) - zs(i,j)
            xi=(z_w-fire_peak_hgt)/(0.5*fire_ext_depth)

            prop_temp = 0.5*(acoef+3.*bcoef*(xi**2))/(0.5*fire_ext_depth)*(1.-(tanh(acoef*xi+bcoef*(xi**3)))**2)
            prop_temp = prop_temp / (phi_b-phi_a)
   
            !discretize the continuous function
            if (k .eq. k_st) then
               dz = 0.5 * dz8w(i,k,j)
            else if (k .eq. k_en) then
               dz = 0.5 * dz8w(i,k-1,j)
            else
               dz = 0.5 * (dz8w(i,k,j) + dz8w(i,k-1,j))
            end if

            prop(i,k,j) = prop_temp * dz

         END DO
      END DO
   END DO

END SUBROUTINE tg_dist

!
!***
!

!
!***
! phase 47 GPU port: device versions (OpenACC, async(1), default(present)); see module_fr_fire_util
!***
!

subroutine add_fire_tracer_emissions_d(    &
       tracer_opt,dt,dx,dy,              &
       ifms,ifme,jfms,jfme,              &
       ifts,ifte,jtfs,jfte,              &
       ids,ide,kds,kde,jds,jde,          &
       ims,ime,kms,kme,jms,jme,          &
       its,ite,kts,kte,jts,jte,          &
       rho,dz8w,                         &
       burnt_area_dt,fgip,               &
       tracer_smoke,fire_tracer_smoke    &
)
implicit none
!*** purpose: device version of add_fire_tracer_emissions for fire_smk_scheme=0 and num_tracer>0 (both
! checked by the caller). tracer_smoke is tracer(:,:,:,p_fire_smoke) passed as a 3-D array (the caller
! passes the element tracer(ims,kms,jms,p_fire_smoke)). Upstream loop "do i=i_st,i_st" kept bug-for-bug:
! only the first column of each row emits. One thread per row j, the ir*jr sum in the host order.
! arguments
integer,intent(in)::tracer_opt
real,intent(in)::fire_tracer_smoke
real,intent(in)::dt,dx,dy
integer,intent(in)::ifms,ifme,jfms,jfme,ifts,ifte,jtfs,jfte,ids,ide,kds,kde,jds,jde,ims,ime,kms,kme,jms,jme,its,ite,kts,kte,jts,jte
real,intent(in)::rho(ims:ime,kms:kme,jms:jme),dz8w(ims:ime,kms:kme,jms:jme)
real,intent(in),dimension(ifms:ifme,jfms:jfme)::burnt_area_dt,fgip
real,intent(inout)::tracer_smoke(ims:ime,kms:kme,jms:jme)

! local
integer::isz1,jsz1,isz2,jsz2,ir,jr
integer::i,j,ibase,jbase,i_f,ioff,j_f,joff
real::avgw,emis,conv,fts_l
integer :: i_st,i_en,j_st,j_en

isz1 = ite-its+1
jsz1 = jte-jts+1
isz2 = ifte-ifts+1
jsz2 = jfte-jtfs+1
ir=isz2/isz1
jr=jsz2/jsz1
avgw = 1.0/(ir*jr)

! --- set loop indicies
i_st = MAX(its,ids+1)
i_en = MIN(ite,ide-2)
j_st = MAX(jts,jds+1)
j_en = MIN(jte,jde-2)

fts_l=fire_tracer_smoke
!$acc parallel loop gang vector default(present) private(i,jbase,ibase,joff,j_f,ioff,i_f,emis) async(1)
do j=j_st,j_en
    jbase=jtfs+jr*(j-jts)
!$acc loop seq
    do i=i_st,i_st
       ibase=ifts+ir*(i-its)
!$acc loop seq
       do joff=0,jr-1
           j_f=joff+jbase
!$acc loop seq
           do ioff=0,ir-1
               i_f=ioff+ibase
               ! num_tracer > 0 and fire_smk_scheme = 0 (checked by the caller)
               emis=avgw*fts_l*burnt_area_dt(i_f,j_f)*fgip(i_f,j_f)*1000/(rho(i,kts,j)*dz8w(i,kts,j)) ! g_smoke/kg_air
               tracer_smoke(i,kts,j)=tracer_smoke(i,kts,j)+emis
           enddo
       enddo
    enddo
enddo

end subroutine add_fire_tracer_emissions_d

!
!***
!

SUBROUTINE fire_tendency_d( &
    ids,ide, kds,kde, jds,jde,   & ! dimensions
    ims,ime, kms,kme, jms,jme,   &
    its,ite, kts,kte, jts,jte,   &
    grnhfx,grnqfx,canhfx,canqfx, & ! heat fluxes summed up to  atm grid
    alfg,alfc,z1can,             & ! coeffients, properties, geometry
    fire_sfc_flx,fire_heat_peak,fire_tg_ub,  & !options for heat release
    zs,z_at_w,dz8w,mu,c1h,c2h,rho, &
    rthfrten,rqvfrten)             ! theta and Qv tendencies

! phase 47: device version of fire_tendency for fire_sfc_flx=0 (checked by the caller);
! hfx, qfx -> persistent scratch fs_hfx, fs_qfx

   IMPLICIT NONE

   INTEGER , INTENT(in) :: ids,ide, kds,kde, jds,jde, &
                           ims,ime, kms,kme, jms,jme, &
                           its,ite, kts,kte, jts,jte
   REAL, INTENT(in), DIMENSION( ims:ime,jms:jme ) :: grnhfx,grnqfx  ! W/m^2
   REAL, INTENT(in), DIMENSION( ims:ime,jms:jme ) :: canhfx,canqfx  ! W/m^2
   REAL, INTENT(in), DIMENSION( ims:ime,jms:jme ) :: zs  ! topography (m abv sealvl)
   REAL, INTENT(in), DIMENSION( ims:ime,jms:jme ) :: mu  ! dry air mass (Pa)
   REAL, INTENT(in), DIMENSION( kms:kme         ) :: c1h, c2h ! Hybrid coordinate weights
   REAL, INTENT(in), DIMENSION( ims:ime,kms:kme,jms:jme ) :: z_at_w ! m abv sealvl
   REAL, INTENT(in), DIMENSION( ims:ime,kms:kme,jms:jme ) :: dz8w   ! dz across w-lvl
   REAL, INTENT(in), DIMENSION( ims:ime,kms:kme,jms:jme ) :: rho    ! density
   REAL, INTENT(in) :: alfg ! extinction depth surface fire heat (m)
   REAL, INTENT(in) :: alfc ! extinction depth crown  fire heat (m)
   REAL, INTENT(in) :: z1can    ! height of crown fire heat release (m)
   INTEGER, INTENT(in) :: fire_sfc_flx  !switch for the heat release scheme
   REAL, INTENT(in) :: fire_heat_peak   !peak heat release height for TG
   REAL, INTENT(in) :: fire_tg_ub       !upper bound for TG
   REAL, INTENT(out), DIMENSION( ims:ime,kms:kme,jms:jme ) ::   &
       rthfrten, & ! theta tendency from fire (in mass units)
       rqvfrten    ! Qv tendency from fire (in mass units)

   call fire_scratch3d(fs_hfx,its,ite,kts,kte,jts,jte)
   call fire_scratch3d(fs_qfx,its,ite,kts,kte,jts,jte)
   call fire_tendency_dw( &
    ids,ide, kds,kde, jds,jde,   &
    ims,ime, kms,kme, jms,jme,   &
    its,ite, kts,kte, jts,jte,   &
    grnhfx,grnqfx,canhfx,canqfx, &
    alfg,alfc,z1can,             &
    zs,z_at_w,dz8w,mu,c1h,c2h,rho, &
    rthfrten,rqvfrten,fs_hfx,fs_qfx)

END SUBROUTINE fire_tendency_d

SUBROUTINE fire_tendency_dw( &
    ids,ide, kds,kde, jds,jde,   & ! dimensions
    ims,ime, kms,kme, jms,jme,   &
    its,ite, kts,kte, jts,jte,   &
    grnhfx,grnqfx,canhfx,canqfx, & ! heat fluxes summed up to  atm grid
    alfg,alfc,z1can,             & ! coeffients, properties, geometry
    zs,z_at_w,dz8w,mu,c1h,c2h,rho, &
    rthfrten,rqvfrten,hfx,qfx)     ! theta and Qv tendencies, scratch

   IMPLICIT NONE

   INTEGER , INTENT(in) :: ids,ide, kds,kde, jds,jde, &
                           ims,ime, kms,kme, jms,jme, &
                           its,ite, kts,kte, jts,jte
   REAL, INTENT(in), DIMENSION( ims:ime,jms:jme ) :: grnhfx,grnqfx  ! W/m^2
   REAL, INTENT(in), DIMENSION( ims:ime,jms:jme ) :: canhfx,canqfx  ! W/m^2
   REAL, INTENT(in), DIMENSION( ims:ime,jms:jme ) :: zs  ! topography (m abv sealvl)
   REAL, INTENT(in), DIMENSION( ims:ime,jms:jme ) :: mu  ! dry air mass (Pa)
   REAL, INTENT(in), DIMENSION( kms:kme         ) :: c1h, c2h ! Hybrid coordinate weights
   REAL, INTENT(in), DIMENSION( ims:ime,kms:kme,jms:jme ) :: z_at_w ! m abv sealvl
   REAL, INTENT(in), DIMENSION( ims:ime,kms:kme,jms:jme ) :: dz8w   ! dz across w-lvl
   REAL, INTENT(in), DIMENSION( ims:ime,kms:kme,jms:jme ) :: rho    ! density
   REAL, INTENT(in) :: alfg ! extinction depth surface fire heat (m)
   REAL, INTENT(in) :: alfc ! extinction depth crown  fire heat (m)
   REAL, INTENT(in) :: z1can    ! height of crown fire heat release (m)
   REAL, INTENT(out), DIMENSION( ims:ime,kms:kme,jms:jme ) ::   &
       rthfrten, & ! theta tendency from fire (in mass units)
       rqvfrten    ! Qv tendency from fire (in mass units)
   REAL, DIMENSION( its:ite,kts:kte,jts:jte ), INTENT(inout) :: hfx,qfx

! --- local variables

   INTEGER :: i,j,k
   INTEGER :: i_st,i_en, j_st,j_en, k_st,k_en, k_z

   REAL :: cp_i
   REAL :: rho_i
   REAL :: xlv_i
   REAL :: z_w
   REAL :: fact_g, fact_c
   REAL :: alfg_i, alfc_i, z1can_l

        k_z=min(kte+1,kde)
!$acc parallel loop gang vector collapse(3) default(present) async(1)
        do j=jts,jte
            do k=kts,k_z
               do i=its,ite
                   rthfrten(i,k,j)=0.
                   rqvfrten(i,k,j)=0.
               enddo
            enddo
        enddo


! --- set some local constants
   
   cp_i = 1./cp     ! inverse of specific heat
   xlv_i = 1./xlv   ! inverse of latent heat
   alfg_i = 1./alfg
   alfc_i = 1./alfc
   z1can_l = z1can

   call print_2d_stats_d(its,ite,jts,jte,ims,ime,jms,jme,grnhfx,'fire_tendency:grnhfx')
   call print_2d_stats_d(its,ite,jts,jte,ims,ime,jms,jme,grnqfx,'fire_tendency:grnqfx')

! --- set loop indicies : note that

   i_st = MAX(its,ids+1)
   i_en = MIN(ite,ide-1)
   k_st = kts
   k_en = MIN(kte,kde-1)
   j_st = MAX(jts,jds+1)
   j_en = MIN(jte,jde-1)

! --- distribute fluxes (fire_sfc_flx=0)
!$acc parallel loop gang vector collapse(3) default(present) private(z_w,fact_g,fact_c) async(1)
   DO j = j_st,j_en
      DO k = k_st,k_en
         DO i = i_st,i_en
                ! --- set z (in meters above ground)
                z_w = z_at_w(i,k,j) - zs(i,j) ! should be zero when k=k_st

                ! --- heat flux
                fact_g = cp_i * EXP( - alfg_i * z_w )
                IF ( z_w < z1can_l ) THEN
                   fact_c = cp_i
                ELSE
                   fact_c = cp_i * EXP( - alfc_i * (z_w - z1can_l) )
                END IF
                hfx(i,k,j) = fact_g * grnhfx(i,j) + fact_c * canhfx(i,j)

                ! --- vapor flux

                fact_g = xlv_i * EXP( - alfg_i * z_w )
                IF (z_w < z1can_l) THEN
                   fact_c = xlv_i
                ELSE
                   fact_c = xlv_i * EXP( - alfc_i * (z_w - z1can_l) )
                END IF
                qfx(i,k,j) = fact_g * grnqfx(i,j) + fact_c * canqfx(i,j)
         END DO
      END DO
   END DO

! --- add flux divergence to tendencies
!
!   multiply by dry air mass (mu) to eliminate the need to
!   call sr. calculate_phy_tend (in dyn_em/module_em.F)

!$acc parallel loop gang vector collapse(3) default(present) private(rho_i) async(1)
   DO j = j_st,j_en
      DO k = k_st,k_en-1
         DO i = i_st,i_en

            rho_i = 1./rho(i,k,j)

            rthfrten(i,k,j) = - (c1h(k)*mu(i,j)+c2h(k)) * rho_i * (hfx(i,k+1,j)-hfx(i,k,j)) / dz8w(i,k,j)
            rqvfrten(i,k,j) = - (c1h(k)*mu(i,j)+c2h(k)) * rho_i * (qfx(i,k+1,j)-qfx(i,k,j)) / dz8w(i,k,j)

         END DO
      END DO
   END DO

   call print_3d_stats_d(its,ite,kts,kte,jts,jte,ims,ime,kms,kme,jms,jme,rthfrten,'fire_tendency:rthfrten')
   call print_3d_stats_d(its,ite,kts,kte,jts,jte,ims,ime,kms,kme,jms,jme,rqvfrten,'fire_tendency:rqvfrten')

END SUBROUTINE fire_tendency_dw

!
!***
! phase 47 round 3: Truncated Gaussian device versions
!***
!

subroutine tg_dist_d(ims,ime, kms,kme, jms,jme, its,ite, kts,kte, jts,jte, &
                   i_st,i_en, j_st,j_en, k_st,k_en, dz8w, &
                   fire_peak_hgt,fire_tg_ub,fire_ext_depth,z_at_w,zs, &
                   prop)
   ! device version of tg_dist: same statements per point; phi_a, phi_b on the host (as tg_dist)
   IMPLICIT NONE
   INTEGER, INTENT(in) :: ims,ime, kms,kme, jms,jme
   INTEGER, INTENT(in) :: its,ite, kts,kte, jts,jte
   INTEGER, INTENT(in) :: i_st,i_en, j_st,j_en, k_st,k_en
   REAL, INTENT(in), DIMENSION( ims:ime,kms:kme,jms:jme ) :: dz8w
   REAL, INTENT(in) :: fire_peak_hgt, fire_tg_ub, fire_ext_depth
   REAL, INTENT(in), DIMENSION( ims:ime,kms:kme,jms:jme ) :: z_at_w
   REAL, INTENT(in), DIMENSION( ims:ime,jms:jme ) :: zs
   REAL, INTENT(inout), DIMENSION( its:ite,kts:kte,jts:jte ) :: prop

   INTEGER :: i,j,k
   REAL, PARAMETER :: acoef = 167./148., bcoef = 11./109., fire_tg_lb = 0.
   REAL :: xia, xib, phi_a, phi_b, xi, dz, z_w, prop_temp
   REAL :: peak_l, ext_l

   xia = (fire_tg_lb-fire_peak_hgt)/(0.5*fire_ext_depth)
   xib = (fire_tg_ub-fire_peak_hgt)/(0.5*fire_ext_depth)
   phi_a = 0.5*(1.+tanh(acoef*xia+bcoef*(xia**3)))
   phi_b = 0.5*(1.+tanh(acoef*xib+bcoef*(xib**3)))
   peak_l = fire_peak_hgt
   ext_l = fire_ext_depth

!$acc parallel loop gang vector collapse(3) default(present) private(xi,dz,z_w,prop_temp) async(1)
   DO j = j_st,j_en
      DO k = k_st,k_en
         DO i = i_st,i_en
            z_w = z_at_w(i,k,j) - zs(i,j)
            xi=(z_w-peak_l)/(0.5*ext_l)
            prop_temp = 0.5*(acoef+3.*bcoef*(xi**2))/(0.5*ext_l)*(1.-(tanh(acoef*xi+bcoef*(xi**3)))**2)
            prop_temp = prop_temp / (phi_b-phi_a)
            if (k .eq. k_st) then
               dz = 0.5 * dz8w(i,k,j)
            else if (k .eq. k_en) then
               dz = 0.5 * dz8w(i,k-1,j)
            else
               dz = 0.5 * (dz8w(i,k,j) + dz8w(i,k-1,j))
            end if
            prop(i,k,j) = prop_temp * dz
         END DO
      END DO
   END DO
end subroutine tg_dist_d

subroutine add_fire_tracer_emissions_tg_d(    &
       dx,dy,                            &
       ifms,ifme,jfms,jfme,              &
       ifts,ifte,jtfs,jfte,              &
       ids,ide,kds,kde,jds,jde,          &
       ims,ime,kms,kme,jms,jme,          &
       its,ite,kts,kte,jts,jte,          &
       rho,dz8w,                         &
       burnt_area_dt,fgip,               &
       tracer_smoke,fire_tracer_smoke,   &
       fire_smk_peak,fire_tg_ub,fire_smk_ext,z_at_w,zs)
implicit none
! device version of add_fire_tracer_emissions for fire_smk_scheme=1, num_tracer>0 (checked by the caller).
! Upstream loop "do i=i_st,i_st" kept as in the scheme 0 path (only the first column of each row emits).
! One thread per (j,k); the ir*jr sum in the host order.
real,intent(in)::dx,dy
real,intent(in)::fire_tracer_smoke,fire_smk_peak,fire_smk_ext,fire_tg_ub
integer,intent(in)::ifms,ifme,jfms,jfme,ifts,ifte,jtfs,jfte,ids,ide,kds,kde,jds,jde,ims,ime,kms,kme,jms,jme,its,ite,kts,kte,jts,jte
real,intent(in)::rho(ims:ime,kms:kme,jms:jme),dz8w(ims:ime,kms:kme,jms:jme)
real,intent(in),dimension(ifms:ifme,jfms:jfme)::burnt_area_dt,fgip
real,intent(inout)::tracer_smoke(ims:ime,kms:kme,jms:jme)
real, intent(in), dimension( ims:ime,kms:kme,jms:jme ) :: z_at_w
real, intent(in), dimension( ims:ime,jms:jme ) :: zs

integer::isz1,jsz1,isz2,jsz2,ir,jr
integer::i,j,k,ibase,jbase,i_f,ioff,j_f,joff
real::avgw,emis,fts_l
integer :: i_st,i_en,j_st,j_en,k_st,k_en

isz1 = ite-its+1
jsz1 = jte-jts+1
isz2 = ifte-ifts+1
jsz2 = jfte-jtfs+1
ir=isz2/isz1
jr=jsz2/jsz1
avgw = 1.0/(ir*jr)

i_st = MAX(its,ids+1)
i_en = MIN(ite,ide-2)
j_st = MAX(jts,jds+1)
j_en = MIN(jte,jde-2)
k_st = kts
k_en = MIN(kte,kde-1)

call fire_scratch3d(fs_prop_s,its,ite,kts,kte,jts,jte)
call tg_dist_d(ims,ime, kms,kme, jms,jme, its,ite, kts,kte, jts,jte, &
               i_st,i_en, j_st,j_en, k_st,k_en, dz8w, &
               fire_smk_peak,fire_tg_ub,fire_smk_ext,z_at_w,zs, &
               fs_prop_s)

fts_l=fire_tracer_smoke
!$acc parallel loop gang vector collapse(2) default(present) private(i,jbase,ibase,joff,j_f,ioff,i_f,emis) async(1)
do j=j_st,j_en
  do k = k_st,k_en
    jbase=jtfs+jr*(j-jts)
!$acc loop seq
    do i=i_st,i_st
       ibase=ifts+ir*(i-its)
!$acc loop seq
       do joff=0,jr-1
           j_f=joff+jbase
!$acc loop seq
           do ioff=0,ir-1
               i_f=ioff+ibase
               emis=fs_prop_s(i,k,j)*avgw*fts_l*burnt_area_dt(i_f,j_f)*fgip(i_f,j_f)*1000/(rho(i,k,j)*dz8w(i,k,j)) ! g_smoke/kg_air
               tracer_smoke(i,k,j)=tracer_smoke(i,k,j)+emis
           enddo
       enddo
    enddo
  enddo
enddo

end subroutine add_fire_tracer_emissions_tg_d

SUBROUTINE fire_tendency_tg_d( &
    ids,ide, kds,kde, jds,jde,   &
    ims,ime, kms,kme, jms,jme,   &
    its,ite, kts,kte, jts,jte,   &
    grnhfx,grnqfx,canhfx,canqfx, &
    alfg,alfc,z1can,             &
    fire_heat_peak,fire_tg_ub,   &
    zs,z_at_w,dz8w,mu,c1h,c2h,rho, &
    rthfrten,rqvfrten)

! phase 47 round 3: device version of fire_tendency for fire_sfc_flx=1 (Truncated Gaussian)

   IMPLICIT NONE

   INTEGER , INTENT(in) :: ids,ide, kds,kde, jds,jde, &
                           ims,ime, kms,kme, jms,jme, &
                           its,ite, kts,kte, jts,jte
   REAL, INTENT(in), DIMENSION( ims:ime,jms:jme ) :: grnhfx,grnqfx
   REAL, INTENT(in), DIMENSION( ims:ime,jms:jme ) :: canhfx,canqfx
   REAL, INTENT(in), DIMENSION( ims:ime,jms:jme ) :: zs
   REAL, INTENT(in), DIMENSION( ims:ime,jms:jme ) :: mu
   REAL, INTENT(in), DIMENSION( kms:kme         ) :: c1h, c2h
   REAL, INTENT(in), DIMENSION( ims:ime,kms:kme,jms:jme ) :: z_at_w
   REAL, INTENT(in), DIMENSION( ims:ime,kms:kme,jms:jme ) :: dz8w
   REAL, INTENT(in), DIMENSION( ims:ime,kms:kme,jms:jme ) :: rho
   REAL, INTENT(in) :: alfg, alfc, z1can
   REAL, INTENT(in) :: fire_heat_peak, fire_tg_ub
   REAL, INTENT(out), DIMENSION( ims:ime,kms:kme,jms:jme ) ::   &
       rthfrten, rqvfrten

   INTEGER :: i,j,k
   INTEGER :: i_st,i_en, j_st,j_en, k_st,k_en, k_z
   REAL :: cp_i, xlv_i, rho_i, z_w, fact_g, fact_c, z1can_l

   k_z=min(kte+1,kde)
!$acc parallel loop gang vector collapse(3) default(present) async(1)
   do j=jts,jte
      do k=kts,k_z
         do i=its,ite
            rthfrten(i,k,j)=0.
            rqvfrten(i,k,j)=0.
         enddo
      enddo
   enddo

   cp_i = 1./cp
   xlv_i = 1./xlv
   z1can_l = z1can

   call print_2d_stats_d(its,ite,jts,jte,ims,ime,jms,jme,grnhfx,'fire_tendency:grnhfx')
   call print_2d_stats_d(its,ite,jts,jte,ims,ime,jms,jme,grnqfx,'fire_tendency:grnqfx')

   i_st = MAX(its,ids+1)
   i_en = MIN(ite,ide-1)
   k_st = kts
   k_en = MIN(kte,kde-1)
   j_st = MAX(jts,jds+1)
   j_en = MIN(jte,jde-1)

   call fire_scratch3d(fs_hfx,its,ite,kts,kte,jts,jte)
   call fire_scratch3d(fs_qfx,its,ite,kts,kte,jts,jte)
   call fire_scratch3d(fs_prop_h,its,ite,kts,kte,jts,jte)
   call tg_dist_d(ims,ime, kms,kme, jms,jme, its,ite, kts,kte, jts,jte, &
                  i_st,i_en, j_st,j_en, k_st,k_en, dz8w, &
                  fire_heat_peak,fire_tg_ub,alfg,z_at_w,zs, &
                  fs_prop_h)

!$acc parallel loop gang vector collapse(3) default(present) private(z_w,fact_g,fact_c) async(1)
   DO j = j_st,j_en
      DO k = k_st,k_en
         DO i = i_st,i_en
            z_w = z_at_w(i,k,j) - zs(i,j)
            ! heat flux
            fact_g = fs_prop_h(i,k,j) * cp_i
            IF ( z_w < z1can_l ) THEN
               fact_c = cp_i
            ELSE
               fact_c = cp_i * fs_prop_h(i,k,j)
            END IF
            fs_hfx(i,k,j) = fact_g * grnhfx(i,j) + fact_c * canhfx(i,j)

            ! vapor flux
            fact_g = fs_prop_h(i,k,j) * xlv_i
            IF (z_w < z1can_l) THEN
               fact_c = xlv_i
            ELSE
               fact_c = xlv_i * fs_prop_h(i,k,j)
            END IF
            fs_qfx(i,k,j) = fact_g * grnqfx(i,j) + fact_c * canqfx(i,j)
         END DO
      END DO
   END DO

!$acc parallel loop gang vector collapse(3) default(present) private(rho_i) async(1)
   DO j = j_st,j_en
      DO k = k_st,k_en-1
         DO i = i_st,i_en
            rho_i = 1./rho(i,k,j)
            rthfrten(i,k,j) = - (c1h(k)*mu(i,j)+c2h(k)) * rho_i * (fs_hfx(i,k+1,j)-fs_hfx(i,k,j)) / dz8w(i,k,j)
            rqvfrten(i,k,j) = - (c1h(k)*mu(i,j)+c2h(k)) * rho_i * (fs_qfx(i,k+1,j)-fs_qfx(i,k,j)) / dz8w(i,k,j)
         END DO
      END DO
   END DO

   call print_3d_stats_d(its,ite,kts,kte,jts,jte,ims,ime,kms,kme,jms,jme,rthfrten,'fire_tendency:rthfrten')
   call print_3d_stats_d(its,ite,kts,kte,jts,jte,ims,ime,kms,kme,jms,jme,rqvfrten,'fire_tendency:rqvfrten')

END SUBROUTINE fire_tendency_tg_d

end module module_fr_fire_atm
