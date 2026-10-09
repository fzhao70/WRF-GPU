
module cm
  use fm
  implicit none
contains
  subroutine adj(n, nk, kk, k2, pt, pq, ts, j, o)
  !$acc routine seq
    integer, intent(in) :: n, nk, kk, k2, j
    real, intent(inout) :: pt(n,nk), pq(n,nk), ts
    real, intent(out) :: o(8)
    real :: x, a4(4)
    real(8) :: a8(4), x8
    integer :: it, k, kp
    o = 0.
    pt(j,kk) = pt(j,kk) + 1.5
    o(2) = f1(pt(j,kk))
    pt(j,kk) = pt(j,kk) + 0.25
    o(3) = pt(j,kk)

  end subroutine adj
end module cm

program t
  use cm
  use fm, only: gp
  implicit none
  integer, parameter :: n = 1000, nk = 10, no = 8
  real :: pt(n,nk), ptd(n,nk), pq(n,nk), pqd(n,nk), gp0(n,nk), r(no,n), rd(no,n)
  integer :: jl, k, i, nbad, bad(no)
  do jl = 1, n
    do k = 1, nk
      pt(jl,k) = 230. + 0.07*jl + 0.3*k
      pq(jl,k) = 0.002 + 1.e-5*jl
    end do
  end do
  ptd = pt; pqd = pq; gp0 = pt; r = 0.; rd = 0.
  gp = gp0
  do jl = 1, n
    call adj(n, nk, 5, 5, pt, pq, pt(jl,5), jl, r(:,jl))
  end do
  gp = gp0
  !$acc update device(gp)
  !$acc parallel loop copy(ptd, pqd) copy(rd)
  do jl = 1, n
    call adj(n, nk, 5, 5, ptd, pqd, ptd(jl,5), jl, rd(:,jl))
  end do
  nbad = 0; bad = 0
  do jl = 1, n
    k = 0
    do i = 1, no
      if (abs(rd(i,jl)-r(i,jl)) > 1.e-5*max(abs(r(i,jl)),1.e-30)) then
        bad(i) = bad(i) + 1; k = 1
      end if
    end do
    nbad = nbad + k
  end do
  print '(a,a,a,i5,a,8i5)', 'RESULT case=', 'A04_store_call_store', ' badcols=', nbad, ' per_output=', bad
  print '(a,4es16.8)', 'col1 host o1,o2 / gpu o1,o2: ', r(1,1), r(2,1), rd(1,1), rd(2,1)
end program t
