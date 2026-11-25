!=================================================================================================================
 module mp_wsm6_effectrad
 use ccpp_kind_types,only: kind_phys


 use mp_wsm6,only: alpha,n0s,n0smax,pidn0s,pidnc


 implicit none
 private
 public:: mp_wsm6_effectRad_run,     &
          mp_wsm6_effectrad_init,    &
          mp_wsm6_effectRad_finalize

!--- GPU port (async): persistent scratch for ni,rqc,rqi,rni,rqs of mp_wsm6_effectRad_body (formerly
!    automatic arrays, freed on every return while queue-1 kernels could still use them).
 real(kind=kind_phys),allocatable,dimension(:,:,:),save:: wsm6re_scr2d


 contains


!=================================================================================================================
!>\section arg_table_mp_wsm6_effectRad_init
!!\html\include mp_wsm6_effectRad_init.html
!!
 subroutine mp_wsm6_effectRad_init(errmsg,errflg)
!=================================================================================================================

!output arguments:
 character(len=*),intent(out):: errmsg
 integer,intent(out):: errflg

!-----------------------------------------------------------------------------------------------------------------

 errmsg = 'mp_wsm6_effectRad_init OK'
 errflg = 0

 end subroutine mp_wsm6_effectRad_init

!=================================================================================================================
!>\section arg_table_mp_wsm6_effectRad_finalize
!!\html\include mp_wsm6_effectRad_finalize.html
!!
 subroutine mp_wsm6_effectRad_finalize(errmsg,errflg)
!=================================================================================================================

!output arguments:
 character(len=*),intent(out):: errmsg
 integer,intent(out):: errflg

!-----------------------------------------------------------------------------------------------------------------

 errmsg = 'mp_wsm6_effectRad_finalize OK'
 errflg = 0

 end subroutine mp_wsm6_effectRad_finalize

!=================================================================================================================
!>\section arg_table_mp_wsm6_effectRad_run
!!\html\include mp_wsm6_effectRad_run.html
!!
 subroutine mp_wsm6_effectRad_run(do_microp_re,t,qc,qi,qs,rho,qmin,t0c,re_qc_bg,re_qi_bg,re_qs_bg, &
                                  re_qc_max,re_qi_max,re_qs_max,re_qc,re_qi,re_qs,its,ite,kts,kte, &
                                  errmsg,errflg)
!=================================================================================================================
!  GPU port (async): thin wrapper. Keeps the scheme's work arrays in persistent module scratch and passes them
!  to mp_wsm6_effectRad_body (the scheme, unchanged apart from these arrays now being dummy arguments), so no
!  memory used by the queued queue-1 kernels is freed on return.
!=================================================================================================================

!..Sub arguments
 logical,intent(in):: do_microp_re
 integer,intent(in):: its,ite,kts,kte
 real(kind=kind_phys),intent(in):: qmin
 real(kind=kind_phys),intent(in):: t0c
 real(kind=kind_phys),intent(in):: re_qc_bg,re_qi_bg,re_qs_bg
 real(kind=kind_phys),intent(in):: re_qc_max,re_qi_max,re_qs_max
 real(kind=kind_phys),dimension(its:,:),intent(in)::  t
 real(kind=kind_phys),dimension(its:,:),intent(in)::  qc
 real(kind=kind_phys),dimension(its:,:),intent(in)::  qi
 real(kind=kind_phys),dimension(its:,:),intent(in)::  qs
 real(kind=kind_phys),dimension(its:,:),intent(in)::  rho
 real(kind=kind_phys),dimension(its:,:),intent(inout):: re_qc
 real(kind=kind_phys),dimension(its:,:),intent(inout):: re_qi
 real(kind=kind_phys),dimension(its:,:),intent(inout):: re_qs

!...Output arguments:
 character(len=*),intent(out):: errmsg
 integer,intent(out):: errflg

!-----------------------------------------------------------------------------------------------------------------

 if(.not. do_microp_re) return

 if (allocated(wsm6re_scr2d)) then
    if (any(lbound(wsm6re_scr2d) /= (/ its,kts,1 /)) .or. &
        any(ubound(wsm6re_scr2d) /= (/ ite,kte,5 /))) then
       !$acc wait(1)
       !$acc exit data delete(wsm6re_scr2d)
       deallocate(wsm6re_scr2d)
    end if
 end if
 if (.not. allocated(wsm6re_scr2d)) then
    allocate(wsm6re_scr2d(its:ite,kts:kte,5))
    !$acc enter data create(wsm6re_scr2d)
 end if

 call mp_wsm6_effectRad_body(do_microp_re,t,qc,qi,qs,rho,qmin,t0c,re_qc_bg,re_qi_bg,re_qs_bg, &
                             re_qc_max,re_qi_max,re_qs_max,re_qc,re_qi,re_qs,its,ite,kts,kte,  &
                             errmsg,errflg,wsm6re_scr2d(:,:,1),wsm6re_scr2d(:,:,2),            &
                             wsm6re_scr2d(:,:,3),wsm6re_scr2d(:,:,4),wsm6re_scr2d(:,:,5))

 end subroutine mp_wsm6_effectRad_run

!=================================================================================================================
 subroutine mp_wsm6_effectRad_body(do_microp_re,t,qc,qi,qs,rho,qmin,t0c,re_qc_bg,re_qi_bg,re_qs_bg, &
                                  re_qc_max,re_qi_max,re_qs_max,re_qc,re_qi,re_qs,its,ite,kts,kte, &
                                  errmsg,errflg,ni,rqc,rqi,rni,rqs)
!=================================================================================================================
!  Compute radiation effective radii of cloud water, ice, and snow for
!  single-moment microphysics.
!  These are entirely consistent with microphysics assumptions, not
!  constant or otherwise ad hoc as is internal to most radiation
!  schemes.
!  Coded and implemented by Soo ya Bae, KIAPS, January 2015.
!-----------------------------------------------------------------------------------------------------------------


!..Sub arguments
 logical,intent(in):: do_microp_re
 integer,intent(in):: its,ite,kts,kte
 real(kind=kind_phys),intent(in):: qmin
 real(kind=kind_phys),intent(in):: t0c
 real(kind=kind_phys),intent(in):: re_qc_bg,re_qi_bg,re_qs_bg
 real(kind=kind_phys),intent(in):: re_qc_max,re_qi_max,re_qs_max
 real(kind=kind_phys),dimension(its:,:),intent(in)::  t
 real(kind=kind_phys),dimension(its:,:),intent(in)::  qc
 real(kind=kind_phys),dimension(its:,:),intent(in)::  qi
 real(kind=kind_phys),dimension(its:,:),intent(in)::  qs
 real(kind=kind_phys),dimension(its:,:),intent(in)::  rho
 real(kind=kind_phys),dimension(its:,:),intent(inout):: re_qc
 real(kind=kind_phys),dimension(its:,:),intent(inout):: re_qi
 real(kind=kind_phys),dimension(its:,:),intent(inout):: re_qs

!...Output arguments:
 character(len=*),intent(out):: errmsg
 integer,intent(out):: errflg

!..Local variables
 integer:: i,k
 integer:: inu_c
 real(kind=kind_phys),dimension(its:ite,kts:kte):: ni
 real(kind=kind_phys),dimension(its:ite,kts:kte):: rqc
 real(kind=kind_phys),dimension(its:ite,kts:kte):: rqi
 real(kind=kind_phys),dimension(its:ite,kts:kte):: rni
 real(kind=kind_phys),dimension(its:ite,kts:kte):: rqs
 real(kind=kind_phys):: temp
 real(kind=kind_phys):: lamdac
 real(kind=kind_phys):: supcol,n0sfac,lamdas
 real(kind=kind_phys):: diai      ! diameter of ice in m
!..Minimum microphys values
 real(kind=kind_phys),parameter:: R1 = 1.E-12
 real(kind=kind_phys),parameter:: R2 = 1.E-6
!..Mass power law relations:  mass = am*D**bm
 real(kind=kind_phys),parameter:: bm_r = 3.0
 real(kind=kind_phys),parameter:: obmr = 1.0/bm_r
 real(kind=kind_phys),parameter:: nc0  = 3.E8

!-----------------------------------------------------------------------------------------------------------------

 if(.not. do_microp_re) return

!--- initialization of effective radii of cloud water, cloud ice, and snow to background values:
!--- GPU port (async): ni,rqc,rqi,rni,rqs are persistent module scratch made present by the wrapper (enter
!    data create), so the former data create region is gone.
!$acc parallel loop gang vector collapse(2) async(1)
 do k = kts,kte
   do i = its,ite
      re_qc(i,k) = re_qc_bg
      re_qi(i,k) = re_qi_bg
      re_qs(i,k) = re_qs_bg
   enddo
 enddo

!--- computation of effective radii:
!--- GPU port (async): the has_qc/has_qi/has_qs reduction guards are gone. Each guarded loop below
!    skips (CYCLE) exactly the points whose test made the flag .false., so with no such point the loop
!    is a no-op: running it unconditionally gives the same re_qc/re_qi/re_qs, and no host read of a
!    device reduction (a stream sync) is needed.
!$acc parallel loop gang vector collapse(2) private(temp) async(1)
 do k = kts,kte
   do i = its,ite
     ! for cloud
     rqc(i,k) = max(R1,qc(i,k)*rho(i,k))
     ! for ice
     rqi(i,k) = max(R1,qi(i,k)*rho(i,k))
     temp = (rho(i,k)*max(qi(i,k),qmin))
     temp = sqrt(sqrt(temp*temp*temp))
     ni(i,k) = min(max(5.38e7*temp,1.e3),1.e6)
     rni(i,k)= max(R2,ni(i,k)*rho(i,k))
     ! for snow
     rqs(i,k) = max(R1,qs(i,k)*rho(i,k))
   enddo
 enddo

!$acc parallel loop gang vector collapse(2) private(lamdac) async(1)
   do k = kts,kte
     do i = its,ite
       if (rqc(i,k).le.R1) CYCLE
       lamdac = (pidnc*nc0/rqc(i,k))**obmr
       re_qc(i,k) =  max(2.51E-6,min(1.5*(1.0/lamdac),re_qc_max))
     enddo
   enddo

!$acc parallel loop gang vector collapse(2) private(diai) async(1)
   do k = kts,kte
     do i = its,ite
       if (rqi(i,k).le.R1 .or. rni(i,k).le.R2) CYCLE
       diai = 11.9*sqrt(rqi(i,k)/ni(i,k))
       re_qi(i,k) = max(10.01E-6,min(0.75*0.163*diai,re_qi_max))
     enddo
   enddo

!$acc parallel loop gang vector collapse(2) private(supcol,n0sfac,lamdas) async(1)
   do i = its,ite
     do k = kts,kte
       if (rqs(i,k).le.R1) CYCLE
       supcol = t0c-t(i,k)
       n0sfac = max(min(exp(alpha*supcol),n0smax/n0s),1.)
       lamdas = sqrt(sqrt(pidn0s*n0sfac/rqs(i,k)))
       re_qs(i,k) = max(25.E-6,min(0.5*(1./lamdas),re_qs_max))
     enddo
   enddo

!--- limit effective radii of cloud water, cloud ice, and snow to maximum values:
!$acc parallel loop gang vector collapse(2) async(1)
 do k = kts,kte
   do i = its,ite
      re_qc(i,k) = max(re_qc_bg,min(re_qc(i,k),re_qc_max))
      re_qi(i,k) = max(re_qi_bg,min(re_qi(i,k),re_qi_max))
      re_qs(i,k) = max(re_qs_bg,min(re_qs(i,k),re_qs_max))
   enddo
 enddo
!--- GPU port (async): no wait here; the caller (wsm6) drains queue 1 once, after its chunk loop.

 errmsg = 'mp_wsm6_effectRad_run OK'
 errflg = 0

 end subroutine mp_wsm6_effectRad_body

!=================================================================================================================
 end module mp_wsm6_effectrad
!=================================================================================================================
