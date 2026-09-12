program wrapper_oracle
  use ccpp_kind_types, only: kind_phys
  use module_bl_ysu_ref, only: ysu_ref
  use module_bl_ysu, only: ysu
  use module_bl_ysu_ref_tracers, only: ysu_ref_tracers
  use module_bl_ysu_tracers, only: ysu_tracers
  use, intrinsic :: iso_fortran_env, only: int32, int64, error_unit, output_unit
  use, intrinsic :: ieee_arithmetic, only: ieee_is_finite
  implicit none

  integer, parameter :: ims=-2, ime=35, jms=-2, jme=35, kms=1, kme=61
  integer, parameter :: its=1, ite=32, jts=1, jte=32, kts=1, kte=60, ntracers=3
  integer, parameter :: nx=ime-ims+1, ny=jme-jms+1, nz=kme-kms+1
  integer, parameter :: n2=nx*ny, n3=nx*nz*ny, noutputs=15
  integer, parameter :: ntile=(ite-its+1)*(kte-kts+1)*(jte-jts+1)
  integer, parameter :: bits_kind=merge(int32,int64,storage_size(0._kind_phys)==32)
  real(kind_phys), parameter :: cp=1004.5, g=9.81, rd=287.04, rv=461.5, xlv=2.5e6
  real(kind_phys), parameter :: rovcp=rd/cp, rovg=rd/g, ep1=rv/rd-1., ep2=rd/rv, karman=0.4
  real(kind_phys), parameter :: dt=30., poison=-7777., sentinel=-12345.25

  ! Allocating the enclosing objects allocates all full-memory array storage.
  ! Arrays retain WRF's (i,k,j) order and explicit negative horizontal bounds.
  type inputs
    real(kind_phys) :: u3d(ims:ime,kms:kme,jms:jme), v3d(ims:ime,kms:kme,jms:jme)
    real(kind_phys) :: t3d(ims:ime,kms:kme,jms:jme), qv3d(ims:ime,kms:kme,jms:jme)
    real(kind_phys) :: qc3d(ims:ime,kms:kme,jms:jme), qi3d(ims:ime,kms:kme,jms:jme)
    real(kind_phys) :: p3d(ims:ime,kms:kme,jms:jme), p3di(ims:ime,kms:kme,jms:jme)
    real(kind_phys) :: pi3d(ims:ime,kms:kme,jms:jme), dz8w(ims:ime,kms:kme,jms:jme)
    real(kind_phys) :: rthraten(ims:ime,kms:kme,jms:jme)
    real(kind_phys) :: qmix(ims:ime,kms:kme,jms:jme,ntracers)
    real(kind_phys) :: psfc(ims:ime,jms:jme), znt(ims:ime,jms:jme), ust(ims:ime,jms:jme)
    real(kind_phys) :: psim(ims:ime,jms:jme), psih(ims:ime,jms:jme), xland(ims:ime,jms:jme)
    real(kind_phys) :: hfx(ims:ime,jms:jme), qfx(ims:ime,jms:jme), wspd(ims:ime,jms:jme)
    real(kind_phys) :: br(ims:ime,jms:jme), u10(ims:ime,jms:jme), v10(ims:ime,jms:jme)
    real(kind_phys) :: uoce(ims:ime,jms:jme), voce(ims:ime,jms:jme)
    real(kind_phys) :: ctopo(ims:ime,jms:jme), ctopo2(ims:ime,jms:jme), frcurb(ims:ime,jms:jme)
    ! BEP is always off; these still exercise true/false optional presence.
    real(kind_phys) :: bep(ims:ime,kms:kme,jms:jme)
  end type

  type outputs
    real(kind_phys) :: rublten(ims:ime,kms:kme,jms:jme), rvblten(ims:ime,kms:kme,jms:jme)
    real(kind_phys) :: rthblten(ims:ime,kms:kme,jms:jme), rqvblten(ims:ime,kms:kme,jms:jme)
    real(kind_phys) :: rqcblten(ims:ime,kms:kme,jms:jme), rqiblten(ims:ime,kms:kme,jms:jme)
    real(kind_phys) :: rqmixblten(ims:ime,kms:kme,jms:jme,ntracers)
    real(kind_phys) :: exch_h(ims:ime,kms:kme,jms:jme), exch_m(ims:ime,kms:kme,jms:jme)
    real(kind_phys) :: hpbl(ims:ime,jms:jme), wstar(ims:ime,jms:jme), delta(ims:ime,jms:jme)
    real(kind_phys) :: u10(ims:ime,jms:jme), v10(ims:ime,jms:jme)
    integer :: kpbl2d(ims:ime,jms:jme), errflg
    character(len=128) :: errmsg
  end type

  character(len=12), parameter :: names(noutputs) = [character(len=12) :: &
    'rublten','rvblten','rthblten','rqvblten','rqcblten','rqiblten','rqmixblten', &
    'exch_h','exch_m','hpbl','kpbl2d','wstar','delta','u10','v10']
  type(inputs), allocatable, target :: initial, in_ref, in_new
  type(outputs), allocatable, target :: out_ref, out_new
  integer(int64) :: seed=24681357_int64
  integer :: nelem(noutputs), ndiff(noutputs), first_bad(noutputs)
  integer :: profile, topdown, trial, nmix, id
  logical :: flag_qc, flag_qi, bep_present, any_failed, status_failed, smoke_ok
  logical :: excluded(noutputs)

  allocate(initial,in_ref,in_new,out_ref,out_new)
  if(storage_size(0._kind_phys)/=storage_size(0_bits_kind)) error stop 'real/integer size mismatch'
  call make_inputs(initial)
  any_failed=.false.
  write(*,'(a)') 'P5 coverage: P1-P4 each run nmix=0 (native) and nmix=3 (test-only tracer storage probes).'
  do profile=1,4
    flag_qc=profile<=2
    flag_qi=flag_qc
    topdown=mod(profile-1,2)
    bep_present=mod(profile,2)==1
    write(*,'(a,i0,a,l1,a,l1,a,i0,a,l1)') 'P',profile,': flag_qc=',flag_qc, &
      ' flag_qi=',flag_qi,' ysu_topdown_pblmix=',topdown, &
      ' ctopo/ctopo2=present BEP_optionals=',bep_present
    excluded=.false.
    excluded(5)=.not.flag_qc
    excluded(6)=.not.flag_qi
    if(excluded(5)) write(*,'(a)') &
      'rqcblten EXCLUDED (flag_qc=F: reference wrapper leaves rqcblten_hv uninitialized)'
    if(excluded(6)) write(*,'(a)') &
      'rqiblten EXCLUDED (flag_qi=F: reference wrapper leaves rqiblten_hv uninitialized)'
    flush(output_unit)
    nelem=0
    ndiff=0
    first_bad=0
    status_failed=.false.
    do trial=1,2
      nmix=(trial-1)*ntracers
      in_ref=initial
      in_new=initial
      call reset_outputs(out_ref,initial)
      call reset_outputs(out_new,initial)
      call invoke(.true.,in_ref,out_ref,.true.)
      call invoke(.false.,in_new,out_new,.true.)
      call compare_outputs(out_ref,out_new)
      if(out_ref%errflg/=0 .or. out_new%errflg/=0 .or. out_ref%errmsg/=out_new%errmsg) then
        write(error_unit,'(a,i0,a,i0,2(1x,i0),2(1x,a))') 'STATUS P',profile,' nmix=',nmix, &
          out_ref%errflg,out_new%errflg,trim(out_ref%errmsg),trim(out_new%errmsg)
        status_failed=.true.
      endif
    enddo
    write(*,'(a)') 'NAME nelem ndiff first_bad_index'
    do id=1,noutputs
      if(excluded(id)) then
        write(*,'(a,a,i0,a,i0)') trim(names(id)),' ZERO-CHECK nelem=',nelem(id),' nbad=',ndiff(id)
      else
        write(*,'(a,3(1x,i0))') trim(names(id)),nelem(id),ndiff(id),first_bad(id)
      endif
    enddo
    if(any(ndiff/=0) .or. status_failed) then
      write(*,'(a)') 'WRAPPER: FAIL'
      any_failed=.true.
    else
      write(*,'(a)') 'WRAPPER: PASS'
    endif
  enddo

  ! The original wrapper dereferences both optionals unconditionally. Never
  ! invoke it in this absence profile. All cloud outputs are enabled here.
  profile=6
  nmix=0
  flag_qc=.true.
  flag_qi=.true.
  topdown=1
  bep_present=.false.
  write(*,'(a)') 'P6: SMOKE ONLY, new native wrapper, ctopo/ctopo2=absent, nmix=0, clouds=T, topdown=1'
  in_new=initial
  call reset_outputs(out_new,initial)
  call invoke(.false.,in_new,out_new,.false.)
  smoke_ok=finite_tile(out_new)
  if(smoke_ok) then
    write(*,'(a)') 'P6 SMOKE: PASS (completed; every tile output element finite; no identity claim)'
  else
    write(*,'(a)') 'P6 SMOKE: FAIL (nonfinite tile output)'
    any_failed=.true.
  endif
  if(any_failed) stop 1

contains

  function uniform() result(x)
    real(kind_phys) :: x
    ! Fixed Park-Miller recurrence: the int64 product cannot overflow.
    seed=modulo(48271_int64*seed,2147483647_int64)
    x=real(seed,kind_phys)/2147483647._kind_phys
  end function

  subroutine make_inputs(a)
    type(inputs), intent(out) :: a
    integer :: i,j,k,n,column
    real(kind_phys) :: z,zm,tbase,ubase,vbase,lapse,water,cloud
    a%u3d=poison
    a%v3d=poison
    a%t3d=poison
    a%qv3d=poison
    a%qc3d=poison
    a%qi3d=poison
    a%p3d=poison
    a%p3di=poison
    a%pi3d=poison
    a%dz8w=poison
    a%rthraten=poison
    a%qmix=poison
    a%psfc=poison
    a%znt=poison
    a%ust=poison
    a%psim=poison
    a%psih=poison
    a%xland=poison
    a%hfx=poison
    a%qfx=poison
    a%wspd=poison
    a%br=poison
    a%u10=poison
    a%v10=poison
    a%uoce=poison
    a%voce=poison
    a%ctopo=poison
    a%ctopo2=poison
    a%frcurb=poison
    a%bep=poison
    do j=jts,jte
      do i=its,ite
        column=i-its+1+(j-jts)*(ite-its+1)
        a%xland(i,j)=real(1+mod(column,2),kind_phys)
        a%psfc(i,j)=98000.+3000.*uniform()
        a%ust(i,j)=0.05+0.95*uniform()
        a%znt(i,j)=0.0001+0.9999*uniform()
        if(a%xland(i,j)==2.) a%znt(i,j)=0.0001+0.002*uniform()
        if(mod(column,4)<2) then
          a%hfx(i,j)=100.+400.*uniform()
          a%br(i,j)=-0.02-0.15*uniform()
          lapse=0.0105
        else
          a%hfx(i,j)=-10.-90.*uniform()
          a%br(i,j)=0.02+0.2*uniform()
          lapse=0.005
        endif
        a%qfx(i,j)=5.e-4*uniform()
        a%psim(i,j)=4.+2.*uniform()
        a%psih(i,j)=4.+2.*uniform()
        a%uoce(i,j)=0.5*(uniform()-0.5)
        a%voce(i,j)=0.5*(uniform()-0.5)
        a%ctopo(i,j)=1.+0.8*uniform()
        a%ctopo2(i,j)=0.5+0.5*uniform()
        a%frcurb(i,j)=0.1+0.7*uniform()
        tbase=295.+7.*uniform()
        ubase=-8.+16.*uniform()
        vbase=-8.+16.*uniform()
        water=0.010+0.008*uniform()
        z=0.
        a%p3di(i,kts,j)=a%psfc(i,j)
        do k=kts,kte
          a%dz8w(i,k,j)=25.+4.*real(k-1,kind_phys)+12.*uniform()
          zm=z+0.5*a%dz8w(i,k,j)
          a%t3d(i,k,j)=tbase-lapse*min(zm,450.)-0.006*max(zm-450.,0.)
          a%p3d(i,k,j)=a%psfc(i,j)*exp(-zm/8000.)
          z=z+a%dz8w(i,k,j)
          ! k=kte+1 is a required interface, not vertical poison storage.
          a%p3di(i,k+1,j)=a%psfc(i,j)*exp(-z/8000.)
          a%pi3d(i,k,j)=(a%p3d(i,k,j)/100000.)**rovcp
          a%qv3d(i,k,j)=water*exp(-zm/2200.)
          cloud=0.
          if(zm>250. .and. zm<1400.) cloud=0.0003*(0.5+uniform())
          a%qc3d(i,k,j)=cloud
          a%qi3d(i,k,j)=0.
          if(a%t3d(i,k,j)<268. .and. a%t3d(i,k,j)>248.) a%qi3d(i,k,j)=0.00005*uniform()
          a%u3d(i,k,j)=ubase+4.*sin(zm/1600.)+0.2*(uniform()-0.5)
          a%v3d(i,k,j)=vbase+3.*cos(zm/1800.)+0.2*(uniform()-0.5)
          a%rthraten(i,k,j)=-1.e-5
          if(cloud>0.) a%rthraten(i,k,j)=-2.e-4*(0.5+uniform())
          do n=1,ntracers
            a%qmix(i,k,j,n)=real(n,kind_phys)*1.e-6*(0.5+uniform())*exp(-zm/4000.)
          enddo
          a%bep(i,k,j)=0.001*exp(-zm/80.)
        enddo
        a%wspd(i,j)=max(sqrt(a%u3d(i,1,j)**2+a%v3d(i,1,j)**2),0.5)
        a%u10(i,j)=0.85*a%u3d(i,1,j)
        a%v10(i,j)=0.85*a%v3d(i,1,j)
        if(any(a%t3d(i,kts:kte,j)<200.) .or. any(a%t3d(i,kts:kte,j)>310.) .or. &
           any(a%t3d(i,2:kte,j)>=a%t3d(i,1:kte-1,j))) error stop 'invalid temperature'
        if(any(a%p3di(i,2:kme,j)>=a%p3di(i,1:kme-1,j))) error stop 'invalid pressure'
        if(any(a%qv3d(i,kts:kte,j)<0.) .or. any(a%qv3d(i,kts:kte,j)>0.02)) error stop 'invalid vapor'
        if(any(abs(a%u3d(i,kts:kte,j))>20.) .or. any(abs(a%v3d(i,kts:kte,j))>20.)) error stop 'invalid wind'
        if(any(a%dz8w(i,kts:kte,j)<20.) .or. any(a%dz8w(i,kts:kte,j)>500.)) error stop 'invalid dz'
      enddo
    enddo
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
    b%exch_h=sentinel
    b%exch_m=sentinel
    b%hpbl=sentinel
    b%kpbl2d=-12345
    b%wstar=sentinel
    b%delta=sentinel
    b%u10=a%u10
    b%v10=a%v10
    b%errflg=-12345
    b%errmsg='unwritten'
  end subroutine

  subroutine invoke(reference,a,b,topo_present)
    logical, intent(in) :: reference,topo_present
    type(inputs), target, intent(in) :: a
    type(outputs), target, intent(inout) :: b
    procedure(ysu), pointer :: native_call
    procedure(ysu_tracers), pointer :: tracer_call
    real(kind_phys), pointer :: ctopo(:,:),ctopo2(:,:),frcurb(:,:),bep(:,:,:)
    ctopo=>a%ctopo
    ctopo2=>a%ctopo2
    bep=>a%bep
    frcurb=>a%frcurb
    ! An unassociated pointer is absent for a nonpointer OPTIONAL dummy.
    if(.not.topo_present) nullify(ctopo,ctopo2)
    if(.not.bep_present) nullify(bep,frcurb)
    if(nmix==0) then
      native_call=>ysu
      if(reference) native_call=>ysu_ref
      call native_call(u3d=a%u3d,v3d=a%v3d,t3d=a%t3d,qv3d=a%qv3d,qc3d=a%qc3d,qi3d=a%qi3d, &
        p3d=a%p3d,p3di=a%p3di,pi3d=a%pi3d, &
        rublten=b%rublten,rvblten=b%rvblten,rthblten=b%rthblten, &
        rqvblten=b%rqvblten,rqcblten=b%rqcblten,rqiblten=b%rqiblten,flag_qc=flag_qc,flag_qi=flag_qi, &
        cp=cp,g=g,rovcp=rovcp,rd=rd,rovg=rovg,ep1=ep1,ep2=ep2,karman=karman,xlv=xlv,rv=rv, &
        dz8w=a%dz8w,psfc=a%psfc,znt=a%znt,ust=a%ust,hpbl=b%hpbl,psim=a%psim,psih=a%psih, &
        xland=a%xland,hfx=a%hfx,qfx=a%qfx,wspd=a%wspd,br=a%br,dt=dt,kpbl2d=b%kpbl2d, &
        exch_h=b%exch_h,exch_m=b%exch_m,wstar=b%wstar,delta=b%delta,u10=b%u10,v10=b%v10, &
        uoce=a%uoce,voce=a%voce,rthraten=a%rthraten,ysu_topdown_pblmix=topdown,ctopo=ctopo,ctopo2=ctopo2, &
        idiff=0,flag_bep=.false.,frc_urb2d=frcurb,a_u_bep=bep,a_v_bep=bep,a_t_bep=bep,a_q_bep=bep, &
        a_e_bep=bep,b_u_bep=bep,b_v_bep=bep,b_t_bep=bep,b_q_bep=bep,b_e_bep=bep, &
        dlg_bep=bep,dl_u_bep=bep,sf_bep=bep,vl_bep=bep, &
        ids=1,ide=33,jds=1,jde=33,kds=1,kde=61, &
        ims=ims,ime=ime,jms=jms,jme=jme,kms=kms,kme=kme, &
        its=its,ite=ite,jts=jts,jte=jte,kts=kts,kte=kte,errmsg=b%errmsg,errflg=b%errflg)
    else
      tracer_call=>ysu_tracers
      if(reference) tracer_call=>ysu_ref_tracers
      call tracer_call(u3d=a%u3d,v3d=a%v3d,t3d=a%t3d,qv3d=a%qv3d,qc3d=a%qc3d,qi3d=a%qi3d, &
        p3d=a%p3d,p3di=a%p3di,pi3d=a%pi3d, &
        rublten=b%rublten,rvblten=b%rvblten,rthblten=b%rthblten, &
        rqvblten=b%rqvblten,rqcblten=b%rqcblten,rqiblten=b%rqiblten,flag_qc=flag_qc,flag_qi=flag_qi, &
        cp=cp,g=g,rovcp=rovcp,rd=rd,rovg=rovg,ep1=ep1,ep2=ep2,karman=karman,xlv=xlv,rv=rv, &
        dz8w=a%dz8w,psfc=a%psfc,znt=a%znt,ust=a%ust,hpbl=b%hpbl,psim=a%psim,psih=a%psih, &
        xland=a%xland,hfx=a%hfx,qfx=a%qfx,wspd=a%wspd,br=a%br,dt=dt,kpbl2d=b%kpbl2d, &
        exch_h=b%exch_h,exch_m=b%exch_m,wstar=b%wstar,delta=b%delta,u10=b%u10,v10=b%v10, &
        uoce=a%uoce,voce=a%voce,rthraten=a%rthraten,ysu_topdown_pblmix=topdown,ctopo=ctopo,ctopo2=ctopo2, &
        idiff=0,flag_bep=.false.,frc_urb2d=frcurb,a_u_bep=bep,a_v_bep=bep,a_t_bep=bep,a_q_bep=bep, &
        a_e_bep=bep,b_u_bep=bep,b_v_bep=bep,b_t_bep=bep,b_q_bep=bep,b_e_bep=bep, &
        dlg_bep=bep,dl_u_bep=bep,sf_bep=bep,vl_bep=bep, &
        ids=1,ide=33,jds=1,jde=33,kds=1,kde=61, &
        ims=ims,ime=ime,jms=jms,jme=jme,kms=kms,kme=kme, &
        its=its,ite=ite,jts=jts,jte=jte,kts=kts,kte=kte,errmsg=b%errmsg,errflg=b%errflg, &
        qmix=a%qmix,rqmixblten=b%rqmixblten)
    endif
  end subroutine

  subroutine compare_outputs(a,b)
    type(outputs), intent(in) :: a,b
    logical :: bad(n2)
    integer :: m
    call compare_real(1,reshape(a%rublten,[n3]),reshape(b%rublten,[n3]))
    call compare_real(2,reshape(a%rvblten,[n3]),reshape(b%rvblten,[n3]))
    call compare_real(3,reshape(a%rthblten,[n3]),reshape(b%rthblten,[n3]))
    call compare_real(4,reshape(a%rqvblten,[n3]),reshape(b%rqvblten,[n3]))
    if(flag_qc) then
      call compare_real(5,reshape(a%rqcblten,[n3]),reshape(b%rqcblten,[n3]))
    else
      call check_zero(5,reshape(b%rqcblten(its:ite,kts:kte,jts:jte),[ntile]))
    endif
    if(flag_qi) then
      call compare_real(6,reshape(a%rqiblten,[n3]),reshape(b%rqiblten,[n3]))
    else
      call check_zero(6,reshape(b%rqiblten(its:ite,kts:kte,jts:jte),[ntile]))
    endif
    call compare_real(7,reshape(a%rqmixblten(:,:,:,1:nmix),[n3*nmix]), &
                        reshape(b%rqmixblten(:,:,:,1:nmix),[n3*nmix]))
    call compare_real(8,reshape(a%exch_h,[n3]),reshape(b%exch_h,[n3]))
    call compare_real(9,reshape(a%exch_m,[n3]),reshape(b%exch_m,[n3]))
    call compare_real(10,reshape(a%hpbl,[n2]),reshape(b%hpbl,[n2]))
    bad=reshape(a%kpbl2d/=b%kpbl2d,[n2])
    if(any(bad)) then
      m=first_true(bad)
      call location(11,m)
      write(error_unit,'(a,i0,a,i0)') ' ref=',a%kpbl2d(ims+mod(m-1,nx),jms+(m-1)/nx), &
        ' new=',b%kpbl2d(ims+mod(m-1,nx),jms+(m-1)/nx)
    endif
    call record(11,bad)
    call compare_real(12,reshape(a%wstar,[n2]),reshape(b%wstar,[n2]))
    call compare_real(13,reshape(a%delta,[n2]),reshape(b%delta,[n2]))
    call compare_real(14,reshape(a%u10,[n2]),reshape(b%u10,[n2]))
    call compare_real(15,reshape(a%v10,[n2]),reshape(b%v10,[n2]))
  end subroutine

  subroutine check_zero(id,b)
    integer, intent(in) :: id
    real(kind_phys), intent(in) :: b(:)
    integer(bits_kind) :: ib(size(b))
    logical :: bad(size(b))
    integer :: m,i,j,k,offset
    ib=transfer(b,ib)
    ! Require positive zero exactly; negative zero and nonfinite values fail.
    bad=ib/=transfer(0._kind_phys,0_bits_kind)
    if(any(bad)) then
      m=first_true(bad)
      i=its+mod(m-1,ite-its+1)
      offset=(m-1)/(ite-its+1)
      k=kts+mod(offset,kte-kts+1)
      j=jts+offset/(kte-kts+1)
      write(error_unit,'(a,a,a,i0,a,i0,a,i0,2(a,i0),a,es24.16e3,a,z16.16)') &
        'ZERO-CHECK DIFF ',trim(names(id)),' P',profile,' nmix=',nmix, &
        ' (i,k,j)=(',i,',',k,',',j,') expected=+0.0 new=',b(m),' new_bits=0x',ib(m)
    endif
    call record(id,bad)
  end subroutine

  subroutine compare_real(id,a,b)
    integer, intent(in) :: id
    real(kind_phys), intent(in) :: a(:),b(:)
    integer(bits_kind) :: ia(size(a)),ib(size(b))
    logical :: bad(size(a))
    integer :: m
    ia=transfer(a,ia)
    ib=transfer(b,ib)
    ! Exact bits, including signed zero; matching nonfinite data cannot pass.
    bad=ia/=ib .or. .not.ieee_is_finite(a) .or. .not.ieee_is_finite(b)
    if(any(bad)) then
      m=first_true(bad)
      call location(id,m)
      write(error_unit,'(a,es24.16e3,a,es24.16e3,a,z16.16,a,z16.16)') &
        ' ref=',a(m),' new=',b(m),' ref_bits=0x',ia(m),' new_bits=0x',ib(m)
    endif
    call record(id,bad)
  end subroutine

  subroutine location(id,m)
    integer, intent(in) :: id,m
    integer :: i,j,k,n,offset
    i=ims+mod(m-1,nx)
    offset=(m-1)/nx
    write(error_unit,'(a,a,a,i0,a,i0,a,i0)',advance='no') 'DIFF ',trim(names(id)), &
      ' P',profile,' nmix=',nmix,' local_flat_index=',m
    if(id<=9) then
      k=kms+mod(offset,nz)
      j=jms+mod(offset/nz,ny)
      n=1+offset/(nz*ny)
      if(id==7) then
        write(error_unit,'(a,i0,3(a,i0),a)',advance='no') ' (i,k,j,n)=(',i,',',k,',',j,',',n,')'
      else
        write(error_unit,'(a,i0,2(a,i0),a)',advance='no') ' (i,k,j)=(',i,',',k,',',j,')'
      endif
    else
      j=jms+offset
      write(error_unit,'(a,i0,a,i0,a)',advance='no') ' (i,j)=(',i,',',j,')'
    endif
  end subroutine

  subroutine record(id,bad)
    integer, intent(in) :: id
    logical, intent(in) :: bad(:)
    if(first_bad(id)==0 .and. any(bad)) first_bad(id)=nelem(id)+first_true(bad)
    nelem(id)=nelem(id)+size(bad)
    ndiff(id)=ndiff(id)+count(bad)
  end subroutine

  integer function first_true(bad) result(m)
    logical, intent(in) :: bad(:)
    integer :: q
    ! NVHPC 25.9's FINDLOC runtime does not implement logical arrays.
    m=0
    do q=1,size(bad)
      if(.not.bad(q)) cycle
      m=q
      return
    enddo
  end function

  logical function finite_tile(b) result(ok)
    type(outputs), intent(in) :: b
    ! Integer kpbl2d is finite by construction; zero tracers have no elements.
    ok=all(ieee_is_finite(b%rublten(its:ite,kts:kte,jts:jte))) .and. &
       all(ieee_is_finite(b%rvblten(its:ite,kts:kte,jts:jte))) .and. &
       all(ieee_is_finite(b%rthblten(its:ite,kts:kte,jts:jte))) .and. &
       all(ieee_is_finite(b%rqvblten(its:ite,kts:kte,jts:jte))) .and. &
       all(ieee_is_finite(b%rqcblten(its:ite,kts:kte,jts:jte))) .and. &
       all(ieee_is_finite(b%rqiblten(its:ite,kts:kte,jts:jte))) .and. &
       all(ieee_is_finite(b%rqmixblten(its:ite,kts:kte,jts:jte,1:nmix))) .and. &
       all(ieee_is_finite(b%exch_h(its:ite,kts:kte,jts:jte))) .and. &
       all(ieee_is_finite(b%exch_m(its:ite,kts:kte,jts:jte))) .and. &
       all(ieee_is_finite(b%hpbl(its:ite,jts:jte))) .and. &
       all(ieee_is_finite(b%wstar(its:ite,jts:jte))) .and. &
       all(ieee_is_finite(b%delta(its:ite,jts:jte))) .and. &
       all(ieee_is_finite(b%u10(its:ite,jts:jte))) .and. &
       all(ieee_is_finite(b%v10(its:ite,jts:jte)))
  end function
end program
