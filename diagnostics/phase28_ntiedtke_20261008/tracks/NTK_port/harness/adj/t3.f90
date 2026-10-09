module t3m
  use cu_ntiedtke_common
  use cu_ntiedtke, only: foedem, foeewm, foealfa, foeldcpm
contains
  subroutine adj0(klon, klev, kk, psp, pt, pq, jl, o)
  !$acc routine seq
    integer, intent(in) :: klon, klev, kk, jl
    real, intent(in) :: psp(klon)
    real, intent(inout) :: pt(klon,klev), pq(klon,klev)
    real, intent(out) :: o(6)
    real :: zqp, zqsat, zcor, zcond1
        zqp = 1./psp(jl)
        zqsat = foeewm(pt(jl,kk))*zqp
        o(1) = zqsat
        zqsat = min(0.5,zqsat)
        zcor = 1./(1.-vtmpc1*zqsat)
        zqsat = zqsat*zcor
        zcond1 = (pq(jl,kk)-zqsat)/(1.+zqsat*zcor*foedem(pt(jl,kk)))
        o(2) = zcond1
        pt(jl,kk) = pt(jl,kk) + foeldcpm(pt(jl,kk))*zcond1
        pq(jl,kk) = pq(jl,kk) - zcond1
        o(3) = pt(jl,kk)
        zqsat = foeewm(pt(jl,kk))*zqp
        o(4) = zqsat
        zqsat = min(0.5,zqsat)
        zcor = 1./(1.-vtmpc1*zqsat)
        zqsat = zqsat*zcor
        zcond1 = (pq(jl,kk)-zqsat)/(1.+zqsat*zcor*foedem(pt(jl,kk)))
        o(5) = zcond1
        pt(jl,kk) = pt(jl,kk) + foeldcpm(pt(jl,kk))*zcond1
        pq(jl,kk) = pq(jl,kk) - zcond1
        o(6) = pt(jl,kk)
  end subroutine adj0
end module t3m
program t3
  use t3m
  use cu_ntiedtke, only: cu_ntiedtke_init, cu_ntiedtke_const_device
  implicit none
  integer, parameter :: n = 1000, nk = 59
  real :: psp(n), pt(n,nk), pq(n,nk), ptd(n,nk), pqd(n,nk), r(n,6), rd_(n,6)
  integer :: jl, k, i
  character(len=64) :: em; integer :: ef
  call cu_ntiedtke_init(1004.5, 287., 461.6, 2.5e6, 2.85e6, 3.5e5, 9.81, em, ef)
  call cu_ntiedtke_const_device(1004.5, 287., 461.6, 2.5e6, 2.85e6, 3.5e5, 9.81)
  do jl = 1, n
    psp(jl) = 50000. + 50.*jl
    do k = 1, nk
      pt(jl,k) = 230. + 0.07*jl + 0.3*k; pq(jl,k) = 0.002 + 1.e-5*jl
    end do
  end do
  ptd = pt; pqd = pq
  do jl = 1, n
    call adj0(n, nk, 30, psp, pt, pq, jl, r(jl,:))
  end do
  !$acc parallel loop copy(ptd, pqd) copyin(psp) copyout(rd_)
  do jl = 1, n
    call adj0(n, nk, 30, psp, ptd, pqd, jl, rd_(jl,:))
  end do
  do i = 1, 6
    print '(a,i2,a,i6,2es16.8)', 'item', i, ' differ', count(r(:,i) /= rd_(:,i)), r(1,i), rd_(1,i)
  end do
end program t3
