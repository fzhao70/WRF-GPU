 module module_mp_wsm6
 use ccpp_kind_types,only: kind_phys

 use mp_wsm6,only: mp_wsm6_run,refl10cm_wsm6
 use mp_wsm6_effectrad,only: mp_wsm6_effectRad_run


 implicit none
 private
 public:: wsm6


 contains


!=================================================================================================================
 subroutine wsm6(th,q,qc,qr,qi,qs,qg,den,pii,p,delz,                 &
                 delt,g,cpd,cpv,rd,rv,t0c,ep1,ep2,qmin,              &
                 xls,xlv0,xlf0,den0,denr,cliq,cice,psat,             &
                 rain,rainncv,snow,snowncv,graupel,graupelncv,sr,    &
                 refl_10cm,diagflag,do_radar_ref,                    &
                 has_reqc,has_reqi,has_reqs,                         &
                 re_qc_bg,re_qi_bg,re_qs_bg,                         &
                 re_qc_max,re_qi_max,re_qs_max,                      &
                 re_cloud,re_ice,re_snow,                            &
                 ids,ide,jds,jde,kds,kde,                            &
                 ims,ime,jms,jme,kms,kme,                            &
                 its,ite,jts,jte,kts,kte,                            &
                 errmsg,errflg                                       &
#if(WRF_CHEM == 1)
                 ,wetscav_on,evapprod,rainprod                       &
#endif
                )
!=================================================================================================================

!--- input arguments:
 logical,intent(in),optional:: diagflag

 integer,intent(in):: ids,ide,jds,jde,kds,kde, &
                      ims,ime,jms,jme,kms,kme, &
                      its,ite,jts,jte,kts,kte

 integer,intent(in):: has_reqc,has_reqi,has_reqs
 integer,intent(in),optional:: do_radar_ref

 real(kind=kind_phys),intent(in):: &
    delt,g,rd,rv,t0c,den0,cpd,cpv,ep1,ep2,qmin,xls,xlv0,xlf0, &
    cliq,cice,psat,denr

 real(kind=kind_phys),intent(in):: &
    re_qc_bg,re_qi_bg,re_qs_bg,re_qc_max,re_qi_max,re_qs_max

 real(kind=kind_phys),intent(in),dimension(ims:ime,kms:kme,jms:jme ):: &
    den, &
    pii, &
    p,   &
    delz

!inout arguments:
 real(kind=kind_phys),intent(inout),dimension(ims:ime,jms:jme):: &
    rain,rainncv,sr

 real(kind=kind_phys),intent(inout),dimension(ims:ime,jms:jme),optional:: &
    snow,snowncv

 real(kind=kind_phys),intent(inout),dimension(ims:ime,jms:jme),optional:: &
    graupel,graupelncv

 real(kind=kind_phys),intent(inout),dimension(ims:ime,kms:kme,jms:jme):: &
    th, &
    q,  &
    qc, &
    qi, &
    qr, &
    qs, &
    qg

 real(kind=kind_phys),intent(inout),dimension(ims:ime,kms:kme,jms:jme):: &
    re_cloud, &
    re_ice,   &
    re_snow

 real(kind=kind_phys),intent(inout),dimension(ims:ime,kms:kme,jms:jme),optional:: &
    refl_10cm

#if(WRF_CHEM == 1) 
 logical,intent(in):: wetscav_on
 real(kind=kind_phys),intent(inout),dimension(ims:ime,kms:kme,jms:jme ):: &
    rainprod,evapprod
 real(kind=kind_phys),allocatable,dimension(:,:):: rainprod_hv,evapprod_hv
#endif

!output arguments:
 character(len=*),intent(out):: errmsg
 integer,intent(out):: errflg

!local variables and arrays:
 logical:: do_microp_re,l_snow,l_graupel
 integer:: i,j,k,ic
 integer:: ni,nk,nj,nchunk,njchunk,ncol,ncolc,jstart,jend

!--- GPU port: target number of (column x level) points handled by one call to
!    mp_wsm6_run.  The (i,j) plane is flattened into a single column index so the
!    whole scheme runs as a few large device kernels instead of one small kernel
!    per j-slab; chunking in j keeps the slab scratch inside mp_wsm6_run bounded.
 integer,parameter:: nck_target = 2000000

 real(kind=kind_phys),dimension(kts:kte):: qv1d,t1d,p1d,qr1d,qs1d,qg1d,dBZ
 real(kind=kind_phys),dimension(kts:kte):: den1d,qc1d,qi1d,re_qc,re_qi,re_qs

 real(kind=kind_phys),allocatable,dimension(:),save:: rainncv_hv,rain_hv,sr_hv
 real(kind=kind_phys),allocatable,dimension(:),save:: snowncv_hv,snow_hv
 real(kind=kind_phys),allocatable,dimension(:),save:: graupelncv_hv,graupel_hv
 real(kind=kind_phys),allocatable,dimension(:,:),save:: t_hv,den_hv,p_hv,delz_hv
 real(kind=kind_phys),allocatable,dimension(:,:),save:: qv_hv,qc_hv,qi_hv,qr_hv,qs_hv,qg_hv
 real(kind=kind_phys),allocatable,dimension(:,:),save:: re_qc_hv,re_qi_hv,re_qs_hv

!-----------------------------------------------------------------------------------------------------------------

 l_snow    = present(snow) .and. present(snowncv)
 l_graupel = present(graupel) .and. present(graupelncv)

 do_microp_re = .false.
 if(has_reqc == 1 .and. has_reqi == 1 .and. has_reqs == 1) do_microp_re = .true.

 ni = ite-its+1
 nk = kte-kts+1
 njchunk = max(1,nck_target/max(ni*nk,1))
 njchunk = min(njchunk,jte-jts+1)
 nj     = jte-jts+1
 nchunk = (nj+njchunk-1)/njchunk
 njchunk = (nj+nchunk-1)/nchunk
 ncolc = ni*njchunk

!--- GPU port (async): the chunk kernels run on queue 1 and the host does not wait between chunks, so
!    the chunk buffers (all of size ncolc, the same for every chunk) are persistent (save): allocated at
!    the first call and reused by every chunk and call, never freed while kernels are queued.  Every
!    element a chunk reads is written by that chunk first, so reusing the buffers changes no value.
 if(allocated(t_hv)) then
    if(size(t_hv,1) /= ncolc .or. lbound(t_hv,2) /= kts .or. ubound(t_hv,2) /= kte) then
!$acc wait(1)
       deallocate(rain_hv,rainncv_hv,sr_hv,snow_hv,snowncv_hv,graupel_hv,graupelncv_hv)
       deallocate(t_hv,den_hv,p_hv,delz_hv,qv_hv,qc_hv,qi_hv,qr_hv,qs_hv,qg_hv)
       if(allocated(re_qc_hv)) deallocate(re_qc_hv,re_qi_hv,re_qs_hv)
    endif
 endif
 if(.not. allocated(t_hv)) then
    allocate(rain_hv(ncolc),rainncv_hv(ncolc),sr_hv(ncolc))
    allocate(snow_hv(ncolc),snowncv_hv(ncolc))
    allocate(graupel_hv(ncolc),graupelncv_hv(ncolc))
    allocate(t_hv(ncolc,kts:kte),den_hv(ncolc,kts:kte),p_hv(ncolc,kts:kte),delz_hv(ncolc,kts:kte))
    allocate(qv_hv(ncolc,kts:kte),qc_hv(ncolc,kts:kte),qi_hv(ncolc,kts:kte))
    allocate(qr_hv(ncolc,kts:kte),qs_hv(ncolc,kts:kte),qg_hv(ncolc,kts:kte))
 endif
 if(do_microp_re .and. .not. allocated(re_qc_hv)) then
    allocate(re_qc_hv(ncolc,kts:kte),re_qi_hv(ncolc,kts:kte),re_qs_hv(ncolc,kts:kte))
 endif
#if(WRF_CHEM == 1)
 allocate(rainprod_hv(ncolc,kts:kte),evapprod_hv(ncolc,kts:kte))
#endif

 j_chunk_loop: do jstart = jts,jte,njchunk

    jend = min(jstart+njchunk-1,jte)
    ncol = ni*(jend-jstart+1)


!--- pack (i,j) -> flat column index, on the device:
!$acc parallel loop gang vector collapse(3) private(ic) async(1)
    do j = jstart,jend
       do k = kts,kte
          do i = its,ite
             ic = (j-jstart)*ni + (i-its+1)
             den_hv(ic,k)  = den(i,k,j)
             p_hv(ic,k)    = p(i,k,j)
             delz_hv(ic,k) = delz(i,k,j)
             t_hv(ic,k)  = th(i,k,j)*pii(i,k,j)
             qv_hv(ic,k) = q(i,k,j)
             qc_hv(ic,k) = qc(i,k,j)
             qi_hv(ic,k) = qi(i,k,j)
             qr_hv(ic,k) = qr(i,k,j)
             qs_hv(ic,k) = qs(i,k,j)
             qg_hv(ic,k) = qg(i,k,j)
          enddo
       enddo
    enddo
!$acc parallel loop gang vector collapse(2) async(1)
    do k = kts,kte
       do ic = ncol+1,ncolc
          den_hv(ic,k) = den_hv(ncol,k)
          p_hv(ic,k) = p_hv(ncol,k)
          delz_hv(ic,k) = delz_hv(ncol,k)
          t_hv(ic,k) = t_hv(ncol,k)
          qv_hv(ic,k) = qv_hv(ncol,k)
          qc_hv(ic,k) = qc_hv(ncol,k)
          qi_hv(ic,k) = qi_hv(ncol,k)
          qr_hv(ic,k) = qr_hv(ncol,k)
          qs_hv(ic,k) = qs_hv(ncol,k)
          qg_hv(ic,k) = qg_hv(ncol,k)
       enddo
    enddo

!$acc parallel loop gang vector collapse(2) private(ic) async(1)
    do j = jstart,jend
       do i = its,ite
          ic = (j-jstart)*ni + (i-its+1)
          rain_hv(ic) = rain(i,j)
          if(l_snow)    snow_hv(ic)    = snow(i,j)
          if(l_graupel) graupel_hv(ic) = graupel(i,j)
       enddo
    enddo
!$acc parallel loop gang vector async(1)
    do ic = ncol+1,ncolc
       rain_hv(ic) = rain_hv(ncol)
       if(l_snow)    snow_hv(ic)    = snow_hv(ncol)
       if(l_graupel) graupel_hv(ic) = graupel_hv(ncol)
    enddo

!--- call to cloud microphysics scheme:
    call mp_wsm6_run(t=t_hv,q=qv_hv,qc=qc_hv,qi=qi_hv,qr=qr_hv,qs=qs_hv,qg=qg_hv, &
                 den=den_hv,p=p_hv,delz=delz_hv,delt=delt,g=g,cpd=cpd,cpv=cpv,    &
                 rd=rd,rv=rv,t0c=t0c,ep1=ep1,ep2=ep2,qmin=qmin,xls=xls,xlv0=xlv0, &
                 xlf0=xlf0,den0=den0,denr=denr,cliq=cliq,cice=cice,psat=psat,     &
                 rain=rain_hv,rainncv=rainncv_hv,sr=sr_hv,snow=snow_hv,           &
                 snowncv=snowncv_hv,graupel=graupel_hv,graupelncv=graupelncv_hv,  &
                 its=1,ite=ncolc,kts=kts,kte=kte,errmsg=errmsg,errflg=errflg       &
#if(WRF_CHEM == 1)
                 ,rainprod2d=rainprod_hv,evapprod2d=evapprod_hv                   &
#endif
                    )

!--- unpack, on the device:
!$acc parallel loop gang vector collapse(3) private(ic) async(1)
    do j = jstart,jend
       do k = kts,kte
          do i = its,ite
             ic = (j-jstart)*ni + (i-its+1)
             th(i,k,j) = t_hv(ic,k)/pii(i,k,j)
             q(i,k,j)  = qv_hv(ic,k)
             qc(i,k,j) = qc_hv(ic,k)
             qi(i,k,j) = qi_hv(ic,k)
             qr(i,k,j) = qr_hv(ic,k)
             qs(i,k,j) = qs_hv(ic,k)
             qg(i,k,j) = qg_hv(ic,k)
          enddo
       enddo
    enddo

!$acc parallel loop gang vector collapse(2) private(ic) async(1)
    do j = jstart,jend
       do i = its,ite
          ic = (j-jstart)*ni + (i-its+1)
          rain(i,j)    = rain_hv(ic)
          rainncv(i,j) = rainncv_hv(ic)
          sr(i,j)      = sr_hv(ic)
          if(l_snow) then
             snow(i,j)    = snow_hv(ic)
             snowncv(i,j) = snowncv_hv(ic)
          endif
          if(l_graupel) then
             graupel(i,j)    = graupel_hv(ic)
             graupelncv(i,j) = graupelncv_hv(ic)
          endif
       enddo
    enddo

#if(WRF_CHEM == 1)
    if(wetscav_on) then
       do j = jstart,jend
       do k = kts,kte
          do i = its, ite
             ic = (j-jstart)*ni + (i-its+1)
             rainprod(i,k,j) = rainprod_hv(ic,k)
             evapprod(i,k,j) = evapprod_hv(ic,k)
          enddo
        enddo
        enddo
     else
       do j = jstart,jend
       do k = kts,kte
          do i = its, ite
             rainprod(i,k,j) = 0.
             evapprod(i,k,j) = 0.
          enddo
        enddo
        enddo
     endif
#endif

!--- call to computation of effective radii for cloud water, cloud ice, and snow.
!    mp_wsm6_effectRad_run returns immediately when do_microp_re is .false., leaving
!    re_cloud/re_ice/re_snow untouched, so the whole block is skipped in that case
!    (this is what avoids dragging the slab arrays back to the host every step).
     if(do_microp_re) then
!$acc parallel loop gang vector collapse(3) private(ic) async(1)
        do j = jstart,jend
        do k = kts,kte
           do i = its,ite
              ic = (j-jstart)*ni + (i-its+1)
              t_hv(ic,k) = th(i,k,j)*pii(i,k,j)
              re_qc_hv(ic,k) = re_cloud(i,k,j)
              re_qi_hv(ic,k) = re_ice(i,k,j)
              re_qs_hv(ic,k) = re_snow(i,k,j)
           enddo
        enddo
        enddo
!$acc parallel loop gang vector collapse(2) async(1)
        do k = kts,kte
           do ic = ncol+1,ncolc
              t_hv(ic,k) = t_hv(ncol,k)
              re_qc_hv(ic,k) = re_qc_hv(ncol,k)
              re_qi_hv(ic,k) = re_qi_hv(ncol,k)
              re_qs_hv(ic,k) = re_qs_hv(ncol,k)
           enddo
        enddo

        call  mp_wsm6_effectRad_run(do_microp_re,t_hv,qc_hv,qi_hv,qs_hv,den_hv,qmin,t0c, &
                      re_qc_bg,re_qi_bg,re_qs_bg,re_qc_max,re_qi_max,re_qs_max,re_qc_hv, &
                      re_qi_hv,re_qs_hv,1,ncolc,kts,kte,errmsg,errflg)

!$acc parallel loop gang vector collapse(3) private(ic) async(1)
        do j = jstart,jend
        do k = kts,kte
           do i = its,ite
              ic = (j-jstart)*ni + (i-its+1)
              re_cloud(i,k,j) = re_qc_hv(ic,k)
              re_ice(i,k,j)   = re_qi_hv(ic,k)
              re_snow(i,k,j)  = re_qs_hv(ic,k)
           enddo
        enddo
        enddo
     endif

 enddo j_chunk_loop

!--- GPU port (async): the one drain of queue 1 for the whole call (all chunks: pack, mp_wsm6_run,
!    unpack, effective radii), before any host code can read th/q/qc/.../rain.
!$acc wait(1)

#if(WRF_CHEM == 1)
 deallocate(rainprod_hv,evapprod_hv)
#endif

!--- diagnostic radar reflectivity: table-based, still on the host (off the
!    prognostic path; only executed when diagflag/do_radar_ref request it).
 if (diagflag .and. do_radar_ref == 1) then
    do j = jts,jte
       do i=its,ite
          do k=kts,kte
             t1d(k)=th(i,k,j)*pii(i,k,j)
             p1d(k)=p(i,k,j)
             qv1d(k)=q(i,k,j)
             qr1d(k)=qr(i,k,j)
             qs1d(k)=qs(i,k,j)
             qg1d(k)=qg(i,k,j)
          enddo
          call refl10cm_wsm6 (qv1d,qr1d,qs1d,qg1d,t1d,p1d,dBZ,kts,kte)
          do k = kts, kte
             refl_10cm(i,k,j) = MAX(-35., dBZ(k))
          enddo
       enddo
    enddo
 endif

 end subroutine wsm6

!=================================================================================================================
 end module module_mp_wsm6
!=================================================================================================================
