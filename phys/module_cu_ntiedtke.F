!=================================================================================================================
 module module_cu_ntiedtke
 use ccpp_kind_types,only: kind_phys

      use cu_ntiedtke,only: cu_ntiedtke_run, cu_ntiedtke_run_b, cu_ntiedtke_run_c, cu_ntiedtke_run_d, cu_ntiedtke_run_e, &
     & cu_ntiedtke_run_f, cu_ntiedtke_run_lev, cu_ntiedtke_run_f_lev, &
     & cu_ntiedtke_ws_alloc, cu_ntiedtke_const_device, cu_ntiedtke_init
 use cu_ntiedtke_common

 implicit none
 private
 public:: cu_ntiedtke_driver, &
          ntiedtkeinit



      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntw_prsl(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntw_ghtl(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntw_omg(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntw_uf(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntw_vf(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntw_tf(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntw_qvf(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntw_qcf(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntw_qif(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntw_qvftenz(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntw_thftenz(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntw_zl(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntw_dot(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntw_prsi(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntw_ghti(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntw_zi(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntw_rn(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntw_dx(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntw_hfx(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntw_qfx(:)
      INTEGER, ALLOCATABLE, SAVE :: ntw_slimsk(:)
!$acc declare create( &
!$acc& ntw_prsl, ntw_ghtl, ntw_omg, ntw_uf, ntw_vf, ntw_tf, &
!$acc& ntw_qvf, ntw_qcf, ntw_qif, ntw_qvftenz, ntw_thftenz, ntw_zl, &
!$acc& ntw_dot, ntw_prsi, ntw_ghti, ntw_zi, ntw_rn, ntw_dx, &
!$acc& ntw_hfx, ntw_qfx, ntw_slimsk)
 integer,save:: ntw_ws_nslot = 0, ntw_ws_kts = 0, ntw_ws_kte = -1
 contains


!=================================================================================================================
      subroutine ntw_ws_alloc(kts, kte, nslot)
      implicit none
      integer,intent(in):: kts, kte, nslot
      if (ntw_ws_nslot > 0 .and. kts == ntw_ws_kts .and. kte == ntw_ws_kte .and. &
          nslot <= ntw_ws_nslot) return
      if (allocated(ntw_prsl)) deallocate(ntw_prsl)
      if (allocated(ntw_ghtl)) deallocate(ntw_ghtl)
      if (allocated(ntw_omg)) deallocate(ntw_omg)
      if (allocated(ntw_uf)) deallocate(ntw_uf)
      if (allocated(ntw_vf)) deallocate(ntw_vf)
      if (allocated(ntw_tf)) deallocate(ntw_tf)
      if (allocated(ntw_qvf)) deallocate(ntw_qvf)
      if (allocated(ntw_qcf)) deallocate(ntw_qcf)
      if (allocated(ntw_qif)) deallocate(ntw_qif)
      if (allocated(ntw_qvftenz)) deallocate(ntw_qvftenz)
      if (allocated(ntw_thftenz)) deallocate(ntw_thftenz)
      if (allocated(ntw_zl)) deallocate(ntw_zl)
      if (allocated(ntw_dot)) deallocate(ntw_dot)
      if (allocated(ntw_prsi)) deallocate(ntw_prsi)
      if (allocated(ntw_ghti)) deallocate(ntw_ghti)
      if (allocated(ntw_zi)) deallocate(ntw_zi)
      if (allocated(ntw_rn)) deallocate(ntw_rn)
      if (allocated(ntw_dx)) deallocate(ntw_dx)
      if (allocated(ntw_hfx)) deallocate(ntw_hfx)
      if (allocated(ntw_qfx)) deallocate(ntw_qfx)
      if (allocated(ntw_slimsk)) deallocate(ntw_slimsk)
      allocate(ntw_prsl(nslot,kts:kte))
      allocate(ntw_ghtl(nslot,kts:kte))
      allocate(ntw_omg(nslot,kts:kte))
      allocate(ntw_uf(nslot,kts:kte))
      allocate(ntw_vf(nslot,kts:kte))
      allocate(ntw_tf(nslot,kts:kte))
      allocate(ntw_qvf(nslot,kts:kte))
      allocate(ntw_qcf(nslot,kts:kte))
      allocate(ntw_qif(nslot,kts:kte))
      allocate(ntw_qvftenz(nslot,kts:kte))
      allocate(ntw_thftenz(nslot,kts:kte))
      allocate(ntw_zl(nslot,kts:kte))
      allocate(ntw_dot(nslot,kts:kte))
      allocate(ntw_prsi(nslot,kts:kte+1))
      allocate(ntw_ghti(nslot,kts:kte+1))
      allocate(ntw_zi(nslot,kts:kte+1))
      allocate(ntw_rn(nslot))
      allocate(ntw_dx(nslot))
      allocate(ntw_hfx(nslot))
      allocate(ntw_qfx(nslot))
      allocate(ntw_slimsk(nslot))
      ntw_ws_nslot = nslot
      ntw_ws_kts = kts
      ntw_ws_kte = kte
      end subroutine ntw_ws_alloc

 subroutine cu_ntiedtke_driver(                          &
                 dt,itimestep,stepcu                     &
                ,raincv,pratec,qfx,hfx                   &
                ,u3d,v3d,w,t3d,qv3d,qc3d,qi3d,pi3d,rho3d &
                ,qvften,thften                           &
                ,dz8w,pcps,p8w,xland,cu_act_flag,dx      &
                ,f_qv,f_qc,f_qr,f_qi,f_qs                &
                ,grav,xlf,xls,xlv,rd,rv,cp               &
                ,rthcuten,rqvcuten,rqccuten,rqicuten     &
                ,rucuten,rvcuten                         &
                ,ids,ide,jds,jde,kds,kde                 &
                ,ims,ime,jms,jme,kms,kme                 &
                ,its,ite,jts,jte,kts,kte                 &
                ,errmsg,errflg)
!=================================================================================================================
!-- u3d         3d u-velocity interpolated to theta points (m/s)
!-- v3d         3d v-velocity interpolated to theta points (m/s)
!-- th3d        3d potential temperature (k)
!-- t3d         temperature (k)
!-- qv3d        3d water vapor mixing ratio (kg/kg)
!-- qc3d        3d cloud mixing ratio (kg/kg)
!-- qi3d        3d ice mixing ratio (kg/kg)
!-- rho3d       3d air density (kg/m^3)
!-- p8w         3d hydrostatic pressure at full levels (pa)
!-- pcps        3d hydrostatic pressure at half levels (pa)
!-- pi3d        3d exner function (dimensionless)
!-- qvften      3d total advective + PBL moisture tendency (kg kg-1 s-1)
!-- thften      3d total advective + PBL + radiative temperature tendency (k s-1)
!-- rthcuten      theta tendency due to 
!                 cumulus scheme precipitation (k/s)
!-- rucuten       u wind tendency due to 
!                 cumulus scheme precipitation (k/s)
!-- rvcuten       v wind tendency due to 
!                 cumulus scheme precipitation (k/s)
!-- rqvcuten      qv tendency due to 
!                 cumulus scheme precipitation (kg/kg/s)
!-- rqccuten      qc tendency due to 
!                 cumulus scheme precipitation (kg/kg/s)
!-- rqicuten      qi tendency due to 
!                 cumulus scheme precipitation (kg/kg/s)
!-- rainc         accumulated total cumulus scheme precipitation (mm)
!-- raincv        cumulus scheme precipitation (mm)
!-- pratec        precipitiation rate from cumulus scheme (mm/s)
!-- dz8w        dz between full levels (m)
!-- qfx         upward moisture flux at the surface (kg/m^2/s)
!-- hfx         upward heat flux at the surface (w/m^2) 
!-- dt          time step (s)
!-- ids         start index for i in domain
!-- ide         end index for i in domain
!-- jds         start index for j in domain
!-- jde         end index for j in domain
!-- kds         start index for k in domain
!-- kde         end index for k in domain
!-- ims         start index for i in memory
!-- ime         end index for i in memory
!-- jms         start index for j in memory
!-- jme         end index for j in memory
!-- kms         start index for k in memory
!-- kme         end index for k in memory
!-- its         start index for i in tile
!-- ite         end index for i in tile
!-- jts         start index for j in tile
!-- jte         end index for j in tile
!-- kts         start index for k in tile
!-- kte         end index for k in tile
!-----------------------------------------------------------------------------------------------------------------

!--- input arguments:
 logical,intent(in),optional:: f_qv,f_qc,f_qr,f_qi,f_qs

 integer,intent(in):: ids,ide,jds,jde,kds,kde, &
                      ims,ime,jms,jme,kms,kme, &
                      its,ite,jts,jte,kts,kte

 integer,intent(in):: itimestep,stepcu

 real(kind=kind_phys),intent(in):: cp,grav,rd,rv,xlf,xls,xlv

 real(kind=kind_phys),intent(in):: dt

 real(kind=kind_phys),intent(in),dimension(ims:ime,jms:jme):: dx,hfx,qfx,xland

 real(kind=kind_phys),intent(in),dimension(ims:ime,kms:kme,jms:jme):: &
    dz8w,   &
    pcps,   &
    p8w,    &
    pi3d,   &
    qc3d,   &
    qvften, &
    thften, &
    qi3d,   &
    qv3d,   &
    rho3d,  &
    t3d,    &
    u3d,    &
    v3d,    &
    w

!--- inout arguments:
 logical,intent(inout),dimension(ims:ime,jms:jme):: cu_act_flag

 real(kind=kind_phys),intent(inout),dimension(ims:ime,jms:jme):: raincv, pratec

 real(kind=kind_phys),intent(inout),dimension(ims:ime,kms:kme,jms:jme),optional:: &
 rqccuten,  &
 rqicuten,  &
 rqvcuten,  &
 rthcuten,  &
 rucuten,   &
 rvcuten

!--- output arguments:
 character(len=*),intent(out):: errmsg
 integer,intent(out):: errflg

!--- local variables and arrays:
 integer:: i,im,j,k,kx,kx1

 real(kind=kind_phys):: delt



!-----------------------------------------------------------------------------------------------------------------

 integer,parameter:: NTK_NSLOT_MAX = 131072
 integer:: islot, jb0, jb1, nrb, nslot_a, pp, zz
 real(kind=kind_phys):: rdelt
 logical:: l_qc, l_qi
 errmsg = ' '
 errflg = 0

 call cu_ntiedtke_init( &
                       con_cp  = cp  , con_rd = rd   , con_rv   = rv   , con_xlv = xlv    , &
                       con_xls = xls , con_xlf = xlf , con_grav = grav , errmsg  = errmsg , &
                       errflg  = errflg                                                     &
                      )

 call cu_ntiedtke_const_device(con_cp=cp,con_rd=rd,con_rv=rv,con_xlv=xlv,con_xls=xls,con_xlf=xlf,con_grav=grav)
 im = ite-its+1
 kx = kte-kts+1
 kx1 = kx+1
 delt = dt*stepcu
 rdelt = 1./delt
 nrb = MAX(1, NTK_NSLOT_MAX/im)
 nrb = MIN(nrb, jte-jts+1)
 call ntw_ws_alloc(kts, kte, nrb*im)
 nslot_a = ntw_ws_nslot
 call cu_ntiedtke_ws_alloc(nslot_a, kx)
 l_qc = .false.
 if(present(rqccuten))then
    if(f_qc) l_qc = .true.
 endif
 l_qi = .false.
 if(present(rqicuten))then
    if(f_qi) l_qi = .true.
 endif
 DO jb0 = jts, jte, nrb
   jb1 = MIN(jte, jb0+nrb-1)
! K1
!$acc parallel loop gang vector collapse(2) private(islot, k, pp, zz) async(1)
   do j=jb0,jb1
   do i=its,ite
     islot = (j-jb0)*im + (i-its) + 1
     cu_act_flag(i,j)=.true.
     ntw_dx(islot) = dx(i,j)
     ntw_hfx(islot) = hfx(i,j)
     ntw_qfx(islot) = qfx(i,j)
    ntw_slimsk(islot) = (abs(xland(i,j)-2.))

 k = kts
    ntw_zi(islot,k) = 0.
 do k = kts,kte
       ntw_zi(islot,k+1) = ntw_zi(islot,k)+dz8w(i,k,j)
 enddo
 pp = 0
 do k = kts,kte+1
    zz = kte + 1 - pp
       ntw_ghti(islot,zz) = ntw_zi(islot,k)
       ntw_prsi(islot,zz) = p8w(i,k,j)
    pp = pp + 1
 enddo
! NTK_opt C9: the per-level gathers below zi/ghti/prsi run in kernel K1b
      call cu_ntiedtke_run(ntw_uf,ntw_vf,ntw_tf,ntw_qvf,ntw_qcf,ntw_qif,ntw_qvftenz,ntw_thftenz,ntw_ghtl,ntw_ghti,ntw_omg, &
     & ntw_prsl,ntw_prsi,ntw_qfx,ntw_hfx,ntw_rn,ntw_slimsk,nslot_a,kx,kx1,delt,ntw_dx,islot)
   enddo
   enddo
! K1b (NTK_opt C9: per-level gathers of K1 + level loop of cu_ntiedtke_run, one thread per (column, level))
!$acc parallel loop gang vector collapse(3) private(islot, zz) async(1)
   do j=jb0,jb1
   do k=kts,kte
   do i=its,ite
     islot = (j-jb0)*im + (i-its) + 1
     zz = kte-(k-kts)
       ntw_zl(islot,k)  = 0.5*(ntw_zi(islot,k)+ntw_zi(islot,k+1))
       ntw_dot(islot,k) = -0.5*grav*rho3d(i,k,j)*(w(i,k,j)+w(i,k+1,j))
       ntw_ghtl(islot,zz) = ntw_zl(islot,k)
       ntw_omg(islot,zz)  = ntw_dot(islot,k)
       ntw_prsl(islot,zz) = pcps(i,k,j)
       ntw_tf(islot,zz)  = t3d(i,k,j)
       ntw_qvf(islot,zz) = qv3d(i,k,j)
       ntw_qcf(islot,zz) = qc3d(i,k,j)
       ntw_qif(islot,zz) = qi3d(i,k,j)
       ntw_uf(islot,zz)  = u3d(i,k,j)
       ntw_vf(islot,zz)  = v3d(i,k,j)
 if(itimestep == 1) then
! NTK_opt C9: level zz instead of k (the original zeroes all levels; zz keeps the write in this thread)
          ntw_qvftenz(islot,zz) = 0.
          ntw_thftenz(islot,zz) = 0.
 else
          ntw_qvftenz(islot,zz) = qvften(i,k,j)
          ntw_thftenz(islot,zz) = thften(i,k,j)
 endif
      call cu_ntiedtke_run_lev(ntw_uf,ntw_vf,ntw_tf,ntw_qvf,ntw_qcf,ntw_qif,ntw_qvftenz,ntw_thftenz,ntw_ghtl,ntw_ghti,ntw_omg, &
     & ntw_prsl,ntw_prsi,ntw_qfx,ntw_hfx,ntw_rn,ntw_slimsk,nslot_a,kx,kx1,delt,ntw_dx,islot, zz)
   enddo
   enddo
   enddo
! K2
!$acc parallel loop gang vector collapse(2) private(islot) async(1)
   do j=jb0,jb1
   do i=its,ite
     islot = (j-jb0)*im + (i-its) + 1
      call cu_ntiedtke_run_b(ntw_uf,ntw_vf,ntw_tf,ntw_qvf,ntw_qcf,ntw_qif,ntw_qvftenz,ntw_thftenz,ntw_ghtl,ntw_ghti,ntw_omg, &
     & ntw_prsl,ntw_prsi,ntw_qfx,ntw_hfx,ntw_rn,ntw_slimsk,nslot_a,kx,kx1,delt,ntw_dx,islot)
   enddo
   enddo
! K3
!$acc parallel loop gang vector collapse(2) private(islot) async(1)
   do j=jb0,jb1
   do i=its,ite
     islot = (j-jb0)*im + (i-its) + 1
      call cu_ntiedtke_run_c(ntw_uf,ntw_vf,ntw_tf,ntw_qvf,ntw_qcf,ntw_qif,ntw_qvftenz,ntw_thftenz,ntw_ghtl,ntw_ghti,ntw_omg, &
     & ntw_prsl,ntw_prsi,ntw_qfx,ntw_hfx,ntw_rn,ntw_slimsk,nslot_a,kx,kx1,delt,ntw_dx,islot)
   enddo
   enddo
! K4
!$acc parallel loop gang vector collapse(2) private(islot) async(1)
   do j=jb0,jb1
   do i=its,ite
     islot = (j-jb0)*im + (i-its) + 1
      call cu_ntiedtke_run_d(ntw_uf,ntw_vf,ntw_tf,ntw_qvf,ntw_qcf,ntw_qif,ntw_qvftenz,ntw_thftenz,ntw_ghtl,ntw_ghti,ntw_omg, &
     & ntw_prsl,ntw_prsi,ntw_qfx,ntw_hfx,ntw_rn,ntw_slimsk,nslot_a,kx,kx1,delt,ntw_dx,islot)
   enddo
   enddo
! K5
!$acc parallel loop gang vector collapse(2) private(islot) async(1)
   do j=jb0,jb1
   do i=its,ite
     islot = (j-jb0)*im + (i-its) + 1
      call cu_ntiedtke_run_e(ntw_uf,ntw_vf,ntw_tf,ntw_qvf,ntw_qcf,ntw_qif,ntw_qvftenz,ntw_thftenz,ntw_ghtl,ntw_ghti,ntw_omg, &
     & ntw_prsl,ntw_prsi,ntw_qfx,ntw_hfx,ntw_rn,ntw_slimsk,nslot_a,kx,kx1,delt,ntw_dx,islot)
   enddo
   enddo
! K6 (NTK_opt C9: level loops of cu_ntiedtke_run_f + tendencies, one thread per (column, level))
!$acc parallel loop gang vector collapse(3) private(islot, zz) async(1)
   do j=jb0,jb1
   do k=kts,kte
   do i=its,ite
     islot = (j-jb0)*im + (i-its) + 1
     zz = kte-(k-kts)
      call cu_ntiedtke_run_f_lev(ntw_uf,ntw_vf,ntw_tf,ntw_qvf,ntw_qcf,ntw_qif,ntw_qvftenz,ntw_thftenz,ntw_ghtl,ntw_ghti,ntw_omg, &
     & ntw_prsl,ntw_prsi,ntw_qfx,ntw_hfx,ntw_rn,ntw_slimsk,nslot_a,kx,kx1,delt,ntw_dx,islot, zz)
        rthcuten(i,k,j) = (ntw_tf(islot,zz)-t3d(i,k,j))/pi3d(i,k,j)*rdelt
        rqvcuten(i,k,j) = (ntw_qvf(islot,zz)-qv3d(i,k,j))*rdelt
        rucuten(i,k,j) = (ntw_uf(islot,zz)-u3d(i,k,j))*rdelt
        rvcuten(i,k,j) = (ntw_vf(islot,zz)-v3d(i,k,j))*rdelt
     if (l_qc) then
           rqccuten(i,k,j) = (ntw_qcf(islot,zz)-qc3d(i,k,j))*rdelt
     endif
     if (l_qi) then
           rqicuten(i,k,j) = (ntw_qif(islot,zz)-qi3d(i,k,j))*rdelt
     endif
   enddo
   enddo
   enddo
! K6c (NTK_opt C9: per column: zprecc in cu_ntiedtke_run_f, raincv, pratec)
!$acc parallel loop gang vector collapse(2) private(islot) async(1)
   do j=jb0,jb1
   do i=its,ite
     islot = (j-jb0)*im + (i-its) + 1
      call cu_ntiedtke_run_f(ntw_uf,ntw_vf,ntw_tf,ntw_qvf,ntw_qcf,ntw_qif,ntw_qvftenz,ntw_thftenz,ntw_ghtl,ntw_ghti,ntw_omg, &
     & ntw_prsl,ntw_prsi,ntw_qfx,ntw_hfx,ntw_rn,ntw_slimsk,nslot_a,kx,kx1,delt,ntw_dx,islot)
     raincv(i,j) = ntw_rn(islot)/stepcu
     pratec(i,j) = ntw_rn(islot)/(stepcu*dt)
   enddo
   enddo
 ENDDO
!$acc wait(1)
 if (jte >= jts) then
    errmsg = 'cu_ntiedtke_timestep_final OK'
    errflg = 0
 endif
 end subroutine cu_ntiedtke_driver

!=================================================================================================================
 subroutine ntiedtkeinit(rthcuten,rqvcuten,rqccuten,rqicuten, &
                         rucuten,rvcuten,rthften,rqvften,     &
                         restart,p_qc,p_qi,p_first_scalar,    &
                         allowed_to_read,                     &
                         ids, ide, jds, jde, kds, kde,        &
                         ims, ime, jms, jme, kms, kme,        &
                         its, ite, jts, jte, kts, kte)
!=================================================================================================================

!--- input arguments:
 logical,intent(in):: allowed_to_read,restart

 integer,intent(in):: ids, ide, jds, jde, kds, kde, &
                      ims, ime, jms, jme, kms, kme, &
                      its, ite, jts, jte, kts, kte
 integer,intent(in):: p_first_scalar,p_qi,p_qc

!--- output arguments:
 real(kind=kind_phys),intent(out),dimension(ims:ime,kms:kme,jms:jme )::  &
    rthcuten,rqvcuten,rqccuten,rqicuten,rucuten,rvcuten,rthften,rqvften

!--- local variables and arrays:
 integer:: i,j,k,itf,jtf,ktf

!-----------------------------------------------------------------------------------------------------------------

 jtf = min0(jte,jde-1)
 ktf = min0(kte,kde-1)
 itf = min0(ite,ide-1)

 if(.not.restart)then
    do j = jts,jtf
       do k = kts,ktf
          do i = its,itf
             rthcuten(i,k,j) = 0.
             rqvcuten(i,k,j) = 0.
             rucuten(i,k,j)  = 0.
             rvcuten(i,k,j)  = 0.
          enddo
       enddo
    enddo

    do j = jts,jtf
       do k = kts,ktf
          do i = its,itf
             rthften(i,k,j)=0.
             rqvften(i,k,j)=0.
          enddo
       enddo
    enddo

    if(p_qc .ge. p_first_scalar) then
       do j = jts,jtf
          do k = kts,ktf
             do i = its,itf
                rqccuten(i,k,j)=0.
             enddo
          enddo
       enddo
    endif

    if(p_qi .ge. p_first_scalar) then
       do j = jts,jtf
          do k = kts,ktf
             do i = its,itf
                rqicuten(i,k,j)=0.
             enddo
          enddo
       enddo
    endif
 endif

 end subroutine ntiedtkeinit

!=================================================================================================================
 subroutine cu_ntiedtke_pre_run(its,ite,kts,kte,im,kx,kx1,itimestep,stepcu,dt,grav,xland,dz,pres,presi,   &
                                t,rho,qv,qc,qi,u,v,w,qvften,thften,qvftenz,thftenz,slimsk,delt,prsl,ghtl, &
                                tf,qvf,qcf,qif,uf,vf,prsi,ghti,omg,errmsg,errflg)
!=================================================================================================================

!--- input arguments:
 integer,intent(in):: its,ite,kts,kte
 integer,intent(in):: itimestep
 integer,intent(in):: stepcu

 real(kind=kind_phys),intent(in):: dt,grav
 real(kind=kind_phys),intent(in),dimension(its:ite):: xland
 real(kind=kind_phys),intent(in),dimension(its:ite,kts:kte):: dz,pres,t,rho,qv,qc,qi,u,v
 real(kind=kind_phys),intent(inout),dimension(its:ite,kts:kte):: qvften,thften
 real(kind=kind_phys),intent(in),dimension(its:ite,kts:kte+1):: presi,w

!--- inout arguments:
 integer,intent(inout):: im,kx,kx1
 integer,intent(inout),dimension(its:ite):: slimsk

 real(kind=kind_phys),intent(inout):: delt
 real(kind=kind_phys),intent(inout),dimension(its:ite,kts:kte):: tf,qvf,qcf,qif,uf,vf
 real(kind=kind_phys),intent(inout),dimension(its:ite,kts:kte):: ghtl,omg,prsl
 real(kind=kind_phys),intent(inout),dimension(its:ite,kts:kte):: qvftenz,thftenz
 real(kind=kind_phys),intent(inout),dimension(its:ite,kts:kte+1):: ghti,prsi

!--- output arguments:
 character(len=*),intent(out):: errmsg
 integer,intent(out):: errflg

!--- local variables and arrays:
 integer:: i,k,pp,zz

 real(kind=kind_phys),dimension(its:ite,kts:kte):: zl,dot
 real(kind=kind_phys),dimension(its:ite,kts:kte+1):: zi

!-----------------------------------------------------------------------------------------------------------------

 im  = ite-its+1
 kx  = kte-kts+1
 kx1 = kx+1

 delt  = dt*stepcu

 do i = its,ite
    slimsk(i) = (abs(xland(i)-2.))
 enddo

 k = kts
 do i = its,ite
    zi(i,k) = 0.
 enddo
 do k = kts,kte
    do i = its,ite
       zi(i,k+1) = zi(i,k)+dz(i,k)
    enddo
 enddo
 do k = kts,kte
    do i = its,ite
       zl(i,k)  = 0.5*(zi(i,k)+zi(i,k+1))
       dot(i,k) = -0.5*grav*rho(i,k)*(w(i,k)+w(i,k+1))
    enddo
 enddo

 pp = 0
 do k = kts,kte+1
    zz = kte + 1 - pp
    do i = its,ite
       ghti(i,zz) = zi(i,k)
       prsi(i,zz) = presi(i,k)
    enddo
    pp = pp + 1
 enddo
 pp = 0
 do k = kts,kte
    zz = kte-pp
    do i = its,ite
       ghtl(i,zz) = zl(i,k)
       omg(i,zz)  = dot(i,k)
       prsl(i,zz) = pres(i,k)
    enddo
    pp = pp + 1
 enddo

 pp = 0
 do k = kts,kte
    zz = kte-pp
    do i = its,ite
       tf(i,zz)  = t(i,k)
       qvf(i,zz) = qv(i,k)
       qcf(i,zz) = qc(i,k)
       qif(i,zz) = qi(i,k)
       uf(i,zz)  = u(i,k)
       vf(i,zz)  = v(i,k)
    enddo
    pp = pp + 1
 enddo

 if(itimestep == 1) then
    do k = kts,kte
       do i = its,ite
          qvftenz(i,k) = 0.
          thftenz(i,k) = 0.
       enddo
    enddo
 else
    pp = 0
    do k = kts,kte
       zz = kte-pp
       do i = its,ite
          qvftenz(i,zz) = qvften(i,k)
          thftenz(i,zz) = thften(i,k)
       enddo
       pp = pp + 1
    enddo
 endif

 errmsg = 'cu_ntiedtke_pre_run OK'
 errflg = 0

 end subroutine cu_ntiedtke_pre_run

!=================================================================================================================
 subroutine cu_ntiedtke_post_run(its,ite,kts,kte,stepcu,dt,exner,qv,qc,qi,t,u,v,qvf,qcf,qif,tf,uf,vf,rn,raincv, &
                                 pratec,rthcuten,rqvcuten,rqccuten,rqicuten,rucuten,rvcuten,errmsg,errflg)
!=================================================================================================================

!--- input arguments:
 integer,intent(in):: its,ite,kts,kte
 integer,intent(in):: stepcu

 real(kind=kind_phys),intent(in):: dt
 real(kind=kind_phys),intent(in),dimension(its:ite):: rn
 real(kind=kind_phys),intent(in),dimension(its:ite,kts:kte):: exner,qv,qc,qi,t,u,v,qvf,qcf,qif,tf,uf,vf

!--- inout arguments:
 real(kind=kind_phys),intent(inout),dimension(its:ite):: raincv,pratec
 real(kind=kind_phys),intent(inout),dimension(its:ite,kts:kte):: rqvcuten,rqccuten,rqicuten
 real(kind=kind_phys),intent(inout),dimension(its:ite,kts:kte):: rthcuten,rucuten,rvcuten

!--- output arguments:
 character(len=*),intent(out):: errmsg
 integer,intent(out):: errflg

!--- local variables and arrays:
 integer:: i,k,pp,zz

 real(kind=kind_phys):: delt,rdelt

!-----------------------------------------------------------------------------------------------------------------

 delt  = dt*stepcu
 rdelt = 1./delt

 do i = its,ite
    raincv(i) = rn(i)/stepcu
    pratec(i) = rn(i)/(stepcu*dt)
 enddo

 pp = 0
 do k = kts,kte
    zz = kte - pp
    do i = its,ite
       rthcuten(i,k) = (tf(i,zz)-t(i,k))/exner(i,k)*rdelt
       rqvcuten(i,k) = (qvf(i,zz)-qv(i,k))*rdelt
       rqccuten(i,k) = (qcf(i,zz)-qc(i,k))*rdelt
       rqicuten(i,k) = (qif(i,zz)-qi(i,k))*rdelt
       rucuten(i,k)  = (uf(i,zz)-u(i,k))*rdelt
       rvcuten(i,k)  = (vf(i,zz)-v(i,k))*rdelt
    enddo
    pp = pp + 1
 enddo

 errmsg = 'cu_ntiedtke_timestep_final OK'
 errflg = 0

 end subroutine cu_ntiedtke_post_run

!=================================================================================================================
 end module module_cu_ntiedtke
!=================================================================================================================
