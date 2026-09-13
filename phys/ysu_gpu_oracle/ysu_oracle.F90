program ysu_oracle
  use ccpp_kind_types, only: kind_phys
  use bl_ysu_ref, only: bl_ysu_run_ref
  use bl_ysu, only: bl_ysu_run
  use, intrinsic :: iso_fortran_env, only: int32, int64, error_unit
  use, intrinsic :: ieee_arithmetic, only: ieee_is_finite
  implicit none

  integer, parameter :: its=1, ite=64, kts=1, kte=60, kms=1, kme=61, nmix=3
  integer, parameter :: nprofiles=26, noutputs=21
  integer, parameter :: bits_kind=merge(int32,int64,storage_size(0._kind_phys)==32)
  real(kind_phys), parameter :: cp=1004.5, g=9.81, rd=287.04, rv=461.5, xlv=2.5e6
  real(kind_phys), parameter :: rovcp=rd/cp, rovg=rd/g, ep1=rv/rd-1., ep2=rd/rv, karman=0.4
  real(kind_phys), parameter :: dt=30., sentinel=-12345.25

  type inputs
    real(kind_phys) :: ux(its:ite,kts:kte), vx(its:ite,kts:kte), tx(its:ite,kts:kte)
    real(kind_phys) :: qvx(its:ite,kts:kte), qcx(its:ite,kts:kte), qix(its:ite,kts:kte)
    real(kind_phys) :: qmix(its:ite,kts:kte,nmix), p2d(its:ite,kts:kte), p2di(its:ite,kms:kme)
    real(kind_phys) :: pi2d(its:ite,kts:kte), dz8w2d(its:ite,kts:kte), rthraten(its:ite,kts:kte)
    real(kind_phys) :: psfcpa(its:ite), znt(its:ite), ust(its:ite), psim(its:ite), psih(its:ite)
    real(kind_phys) :: xland(its:ite), hfx(its:ite), qfx(its:ite), wspd(its:ite), br(its:ite)
    real(kind_phys) :: u10(its:ite), v10(its:ite), uox(its:ite), vox(its:ite)
    real(kind_phys) :: ctopo(its:ite), ctopo2(its:ite), frcurb(its:ite)
    real(kind_phys) :: a_u(its:ite,kts:kte), a_v(its:ite,kts:kte), a_t(its:ite,kts:kte)
    real(kind_phys) :: a_q(its:ite,kts:kte), a_e(its:ite,kts:kte)
    real(kind_phys) :: b_u(its:ite,kts:kte), b_v(its:ite,kts:kte), b_t(its:ite,kts:kte)
    real(kind_phys) :: b_q(its:ite,kts:kte), b_e(its:ite,kts:kte)
    real(kind_phys) :: sfk(its:ite,kts:kte), vlk(its:ite,kts:kte)
    real(kind_phys) :: dlu(its:ite,kts:kte), dlg(its:ite,kts:kte)
  end type

  type outputs
    real(kind_phys) :: rublten(its:ite,kts:kte), rvblten(its:ite,kts:kte), rthblten(its:ite,kts:kte)
    real(kind_phys) :: rqvblten(its:ite,kts:kte), rqcblten(its:ite,kts:kte), rqiblten(its:ite,kts:kte)
    real(kind_phys) :: rqmixblten(its:ite,kts:kte,nmix)
    real(kind_phys) :: exch_hx(its:ite,kts:kte), exch_mx(its:ite,kts:kte)
    real(kind_phys) :: hpbl(its:ite), wstar(its:ite), delta(its:ite), u10(its:ite), v10(its:ite)
    real(kind_phys) :: dusfc(its:ite), dvsfc(its:ite), dtsfc(its:ite), dqsfc(its:ite)
    integer :: kpbl2d(its:ite), errflg
    character(len=128) :: errmsg
  end type

  character(len=12), parameter :: names(noutputs) = [character(len=12) :: &
    'rublten','rvblten','rthblten','rqvblten','rqcblten','rqiblten','rqmixblten', &
    'exch_hx','exch_mx','hpbl','kpbl2d','wstar','delta','u10','v10', &
    'dusfc','dvsfc','dtsfc','dqsfc','errflg','errmsg']
  type(inputs) :: initial
  type(inputs), target :: in_ref, in_new
  type(outputs), target :: out_ref, out_new
  integer(int64) :: seed=24681357_int64
  integer :: nelem(noutputs), ndiff(noutputs), first_bad(noutputs)
  integer :: clouds, topdown, profile, j
  logical :: flag_qc, flag_qi, any_failed, enabled(23)

  call make_inputs(initial)
  any_failed=.false.
  do clouds=1,0,-1
    flag_qc=clouds==1
    flag_qi=clouds==1
    do topdown=0,1
      write(*,'(a,l1,a,l1,a,i0)') 'flag_qc=',flag_qc,' flag_qi=',flag_qi, &
        ' ysu_topdown_pblmix=',topdown
      nelem=0
      ndiff=0
      first_bad=0
      do profile=1,nprofiles
        ! 1: all optionals, BEP off; 2: all optionals, BEP on;
        ! 3: no optionals, BEP on; 4:26: omit each optional individually.
        enabled=.true.
        if(profile==3) enabled=.false.
        if(profile>=4) enabled(profile-3)=.false.
        in_ref=initial
        in_new=initial
        call reset_outputs(out_ref,initial)
        call reset_outputs(out_new,initial)
        call invoke(.true.,in_ref,out_ref)
        call invoke(.false.,in_new,out_new)
        call compare_outputs(out_ref,out_new)
      enddo
      write(*,'(a)') 'NAME nelem ndiff first_bad_index'
      do j=1,noutputs
        write(*,'(a,3(1x,i0))') trim(names(j)),nelem(j),ndiff(j),first_bad(j)
      enddo
      if(any(ndiff/=0)) then
        write(*,'(a)') 'ORACLE: FAIL'
        any_failed=.true.
      else
        write(*,'(a)') 'ORACLE: PASS'
      endif
    enddo
  enddo
  if(any_failed) stop 1

contains

  function uniform() result(x)
    real(kind_phys) :: x
    ! Park-Miller recurrence, using int64 so the product cannot overflow.
    seed=modulo(48271_int64*seed,2147483647_int64)
    x=real(seed,kind_phys)/2147483647._kind_phys
  end function

  subroutine make_inputs(a)
    type(inputs), intent(out) :: a
    integer :: i,k,n
    real(kind_phys) :: z,zm,tbase,ubase,vbase,lapse,water,cloud,urban
    do i=its,ite
      a%xland(i)=real(1+mod(i,2),kind_phys)
      a%psfcpa(i)=98000.+3000.*uniform()
      a%ust(i)=0.05+0.95*uniform()
      a%znt(i)=0.0001+0.9999*uniform()
      if(a%xland(i)==2.) a%znt(i)=0.0001+0.002*uniform()
      ! Stable and convective columns occur over both land and water.
      if(mod(i,4)<2) then
        a%hfx(i)=100.+400.*uniform()
        a%br(i)=-0.02-0.15*uniform()
        lapse=0.0105
      else
        a%hfx(i)=-10.-90.*uniform()
        a%br(i)=0.02+0.2*uniform()
        lapse=0.005
      endif
      a%qfx(i)=5.e-4*uniform()
      a%psim(i)=4.+2.*uniform()
      a%psih(i)=4.+2.*uniform()
      a%uox(i)=0.5*(uniform()-0.5)
      a%vox(i)=0.5*(uniform()-0.5)
      a%ctopo(i)=1.+0.8*uniform()
      a%ctopo2(i)=0.5+0.5*uniform()
      a%frcurb(i)=0.1+0.7*uniform()
      tbase=295.+7.*uniform()
      ubase=-8.+16.*uniform()
      vbase=-8.+16.*uniform()
      water=0.010+0.008*uniform()
      z=0.
      a%p2di(i,1)=a%psfcpa(i)
      do k=kts,kte
        a%dz8w2d(i,k)=25.+4.*real(k-1,kind_phys)+12.*uniform()
        zm=z+0.5*a%dz8w2d(i,k)
        a%tx(i,k)=tbase-lapse*min(zm,450.)-0.006*max(zm-450.,0.)
        a%p2d(i,k)=a%psfcpa(i)*exp(-zm/8000.)
        z=z+a%dz8w2d(i,k)
        a%p2di(i,k+1)=a%psfcpa(i)*exp(-z/8000.)
        a%pi2d(i,k)=(a%p2d(i,k)/100000.)**rovcp
        a%qvx(i,k)=water*exp(-zm/2200.)
        cloud=0.
        if(zm>250. .and. zm<1400.) cloud=0.0003*(0.5+uniform())
        a%qcx(i,k)=cloud
        a%qix(i,k)=0.
        if(a%tx(i,k)<268. .and. a%tx(i,k)>248.) a%qix(i,k)=0.00005*uniform()
        a%ux(i,k)=ubase+4.*sin(zm/1600.)+0.2*(uniform()-0.5)
        a%vx(i,k)=vbase+3.*cos(zm/1800.)+0.2*(uniform()-0.5)
        a%rthraten(i,k)=-1.e-5
        if(cloud>0.) a%rthraten(i,k)=-2.e-4*(0.5+uniform())
        do n=1,nmix
          a%qmix(i,k,n)=real(n,kind_phys)*1.e-6*(0.5+uniform())*exp(-zm/4000.)
        enddo
        urban=exp(-zm/80.)
        a%a_u(i,k)=-0.001*urban
        a%a_v(i,k)=-0.0012*urban
        a%a_t(i,k)=-0.0001*urban
        a%a_q(i,k)=-0.0002*urban
        a%a_e(i,k)=-0.0001*urban
        a%b_u(i,k)=0.0002*urban
        a%b_v(i,k)=-0.0001*urban
        a%b_t(i,k)=0.002*urban
        a%b_q(i,k)=1.e-6*urban
        a%b_e(i,k)=0.0001*urban
        a%sfk(i,k)=1.-0.1*urban
        a%vlk(i,k)=1.-0.2*urban
        a%dlu(i,k)=10.+20.*urban
        a%dlg(i,k)=15.+20.*urban
      enddo
      a%wspd(i)=max(sqrt(a%ux(i,1)**2+a%vx(i,1)**2),0.5)
      a%u10(i)=0.85*a%ux(i,1)
      a%v10(i)=0.85*a%vx(i,1)
    enddo
    if(any(a%tx<200.) .or. any(a%tx>310.) .or. &
       any(a%tx(:,2:kte)>=a%tx(:,1:kte-1))) error stop 'invalid temperature'
    if(any(a%p2di(:,2:kme)>=a%p2di(:,1:kme-1))) error stop 'invalid pressure'
    if(any(a%qvx<0.) .or. any(a%qvx>0.02)) error stop 'invalid water vapor'
    if(any(abs(a%ux)>20.) .or. any(abs(a%vx)>20.)) error stop 'invalid wind'
    if(any(a%dz8w2d<20.) .or. any(a%dz8w2d>500.)) error stop 'invalid dz'
  end subroutine

  subroutine reset_outputs(b,a)
    type(outputs), intent(out) :: b
    type(inputs), intent(in) :: a
    b%rublten=sentinel
    b%rvblten=sentinel
    b%rthblten=sentinel
    b%rqvblten=sentinel
    b%rqcblten=sentinel
    b%rqiblten=sentinel
    b%rqmixblten=sentinel
    b%exch_hx=sentinel
    b%exch_mx=sentinel
    b%hpbl=sentinel
    b%kpbl2d=-12345
    b%wstar=sentinel
    b%delta=sentinel
    b%u10=a%u10
    b%v10=a%v10
    b%dusfc=sentinel
    b%dvsfc=sentinel
    b%dtsfc=sentinel
    b%dqsfc=sentinel
    b%errflg=-12345
    b%errmsg='unwritten'
  end subroutine

  subroutine invoke(reference,a,b)
    logical, intent(in) :: reference
    type(inputs), target, intent(in) :: a
    type(outputs), target, intent(inout) :: b
    real(kind_phys), pointer :: dusfc(:),dvsfc(:),dtsfc(:),dqsfc(:),uox(:),vox(:),ctopo(:),ctopo2(:),frcurb(:)
    real(kind_phys), pointer :: a_u(:,:),a_v(:,:),a_t(:,:),a_q(:,:),a_e(:,:)
    real(kind_phys), pointer :: b_u(:,:),b_v(:,:),b_t(:,:),b_q(:,:),b_e(:,:)
    real(kind_phys), pointer :: sfk(:,:),vlk(:,:),dlu(:,:),dlg(:,:)
    dusfc=>b%dusfc
    dvsfc=>b%dvsfc
    dtsfc=>b%dtsfc
    dqsfc=>b%dqsfc
    uox=>a%uox
    vox=>a%vox
    ctopo=>a%ctopo
    ctopo2=>a%ctopo2
    a_u=>a%a_u
    a_v=>a%a_v
    a_t=>a%a_t
    a_q=>a%a_q
    a_e=>a%a_e
    b_u=>a%b_u
    b_v=>a%b_v
    b_t=>a%b_t
    b_q=>a%b_q
    b_e=>a%b_e
    sfk=>a%sfk
    vlk=>a%vlk
    dlu=>a%dlu
    dlg=>a%dlg
    frcurb=>a%frcurb
    ! An unassociated pointer actual is absent for a nonpointer OPTIONAL dummy.
    if(.not.enabled(1)) nullify(dusfc)
    if(.not.enabled(2)) nullify(dvsfc)
    if(.not.enabled(3)) nullify(dtsfc)
    if(.not.enabled(4)) nullify(dqsfc)
    if(.not.enabled(5)) nullify(uox)
    if(.not.enabled(6)) nullify(vox)
    if(.not.enabled(7)) nullify(ctopo)
    if(.not.enabled(8)) nullify(ctopo2)
    if(.not.enabled(9)) nullify(a_u)
    if(.not.enabled(10)) nullify(a_v)
    if(.not.enabled(11)) nullify(a_t)
    if(.not.enabled(12)) nullify(a_q)
    if(.not.enabled(13)) nullify(a_e)
    if(.not.enabled(14)) nullify(b_u)
    if(.not.enabled(15)) nullify(b_v)
    if(.not.enabled(16)) nullify(b_t)
    if(.not.enabled(17)) nullify(b_q)
    if(.not.enabled(18)) nullify(b_e)
    if(.not.enabled(19)) nullify(sfk)
    if(.not.enabled(20)) nullify(vlk)
    if(.not.enabled(21)) nullify(dlu)
    if(.not.enabled(22)) nullify(dlg)
    if(.not.enabled(23)) nullify(frcurb)
    if(reference) then
      call bl_ysu_run_ref(ux=a%ux,vx=a%vx,tx=a%tx,qvx=a%qvx,qcx=a%qcx,qix=a%qix,nmix=nmix,qmix=a%qmix, &
        p2d=a%p2d,p2di=a%p2di,pi2d=a%pi2d,f_qc=flag_qc,f_qi=flag_qi, &
        utnp=b%rublten,vtnp=b%rvblten,ttnp=b%rthblten,qvtnp=b%rqvblten,qctnp=b%rqcblten,qitnp=b%rqiblten, &
        qmixtnp=b%rqmixblten,cp=cp,g=g,rovcp=rovcp,rd=rd,rovg=rovg,ep1=ep1,ep2=ep2,karman=karman,xlv=xlv,rv=rv, &
        dz8w2d=a%dz8w2d,psfcpa=a%psfcpa,znt=a%znt,ust=a%ust,hpbl=b%hpbl, &
        dusfc=dusfc,dvsfc=dvsfc,dtsfc=dtsfc,dqsfc=dqsfc,psim=a%psim,psih=a%psih,xland=a%xland, &
        hfx=a%hfx,qfx=a%qfx,wspd=a%wspd,br=a%br,dt=dt,kpbl1d=b%kpbl2d,exch_hx=b%exch_hx,exch_mx=b%exch_mx, &
        wstar=b%wstar,delta=b%delta,u10=b%u10,v10=b%v10,uox=uox,vox=vox,rthraten=a%rthraten, &
        ysu_topdown_pblmix=topdown==1,ctopo=ctopo,ctopo2=ctopo2, &
        a_u=a_u,a_v=a_v,a_t=a_t,a_q=a_q,a_e=a_e,b_u=b_u,b_v=b_v,b_t=b_t,b_q=b_q,b_e=b_e, &
        sfk=sfk,vlk=vlk,dlu=dlu,dlg=dlg,frcurb=frcurb,flag_bep=profile/=1, &
        its=its,ite=ite,kte=kte,kme=kme,errmsg=b%errmsg,errflg=b%errflg)
    else
      call bl_ysu_run(ux=a%ux,vx=a%vx,tx=a%tx,qvx=a%qvx,qcx=a%qcx,qix=a%qix,nmix=nmix,qmix=a%qmix, &
        p2d=a%p2d,p2di=a%p2di,pi2d=a%pi2d,f_qc=flag_qc,f_qi=flag_qi, &
        utnp=b%rublten,vtnp=b%rvblten,ttnp=b%rthblten,qvtnp=b%rqvblten,qctnp=b%rqcblten,qitnp=b%rqiblten, &
        qmixtnp=b%rqmixblten,cp=cp,g=g,rovcp=rovcp,rd=rd,rovg=rovg,ep1=ep1,ep2=ep2,karman=karman,xlv=xlv,rv=rv, &
        dz8w2d=a%dz8w2d,psfcpa=a%psfcpa,znt=a%znt,ust=a%ust,hpbl=b%hpbl, &
        dusfc=dusfc,dvsfc=dvsfc,dtsfc=dtsfc,dqsfc=dqsfc,psim=a%psim,psih=a%psih,xland=a%xland, &
        hfx=a%hfx,qfx=a%qfx,wspd=a%wspd,br=a%br,dt=dt,kpbl1d=b%kpbl2d,exch_hx=b%exch_hx,exch_mx=b%exch_mx, &
        wstar=b%wstar,delta=b%delta,u10=b%u10,v10=b%v10,uox=uox,vox=vox,rthraten=a%rthraten, &
        ysu_topdown_pblmix=topdown==1,ctopo=ctopo,ctopo2=ctopo2, &
        a_u=a_u,a_v=a_v,a_t=a_t,a_q=a_q,a_e=a_e,b_u=b_u,b_v=b_v,b_t=b_t,b_q=b_q,b_e=b_e, &
        sfk=sfk,vlk=vlk,dlu=dlu,dlg=dlg,frcurb=frcurb,flag_bep=profile/=1, &
        its=its,ite=ite,kte=kte,kme=kme,errmsg=b%errmsg,errflg=b%errflg)
    endif
  end subroutine

  subroutine compare_outputs(a,b)
    type(outputs), intent(in) :: a,b
    integer :: c
    call compare_real(1,reshape(a%rublten,[ite*kte]),reshape(b%rublten,[ite*kte]))
    call compare_real(2,reshape(a%rvblten,[ite*kte]),reshape(b%rvblten,[ite*kte]))
    call compare_real(3,reshape(a%rthblten,[ite*kte]),reshape(b%rthblten,[ite*kte]))
    call compare_real(4,reshape(a%rqvblten,[ite*kte]),reshape(b%rqvblten,[ite*kte]))
    call compare_real(5,reshape(a%rqcblten,[ite*kte]),reshape(b%rqcblten,[ite*kte]))
    call compare_real(6,reshape(a%rqiblten,[ite*kte]),reshape(b%rqiblten,[ite*kte]))
    call compare_real(7,reshape(a%rqmixblten,[ite*kte*nmix]),reshape(b%rqmixblten,[ite*kte*nmix]))
    call compare_real(8,reshape(a%exch_hx,[ite*kte]),reshape(b%exch_hx,[ite*kte]))
    call compare_real(9,reshape(a%exch_mx,[ite*kte]),reshape(b%exch_mx,[ite*kte]))
    call compare_real(10,a%hpbl,b%hpbl)
    call record(11,a%kpbl2d/=b%kpbl2d)
    call compare_real(12,a%wstar,b%wstar)
    call compare_real(13,a%delta,b%delta)
    call compare_real(14,a%u10,b%u10)
    call compare_real(15,a%v10,b%v10)
    call compare_real(16,a%dusfc,b%dusfc)
    call compare_real(17,a%dvsfc,b%dvsfc)
    call compare_real(18,a%dtsfc,b%dtsfc)
    call compare_real(19,a%dqsfc,b%dqsfc)
    call record(20,[a%errflg/=b%errflg .or. a%errflg/=0])
    call record(21,[(a%errmsg(c:c)/=b%errmsg(c:c),c=1,len(a%errmsg))])
  end subroutine

  subroutine compare_real(id,a,b)
    integer, intent(in) :: id
    real(kind_phys), intent(in) :: a(:),b(:)
    integer(bits_kind) :: ia(size(a)),ib(size(b))
    ia=transfer(a,ia)
    ib=transfer(b,ib)
    ! Signed zeros and every mantissa bit count; identical NaNs cannot pass.
    call record(id,ia/=ib .or. .not.ieee_is_finite(a) .or. .not.ieee_is_finite(b))
  end subroutine

  subroutine record(id,bad)
    integer, intent(in) :: id
    logical, intent(in) :: bad(:)
    integer :: m
    if(first_bad(id)==0 .and. any(bad)) then
      do m=1,size(bad)
        if(.not.bad(m)) cycle
        first_bad(id)=nelem(id)+m
        write(error_unit,'(a,a,a,i0,a,i0)') 'DIFF ',trim(names(id)), &
          ' profile=',profile,' local_flat_index=',m
        exit
      enddo
    endif
    nelem(id)=nelem(id)+size(bad)
    ndiff(id)=ndiff(id)+count(bad)
  end subroutine
end program
