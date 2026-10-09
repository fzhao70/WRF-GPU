module cm
end module cm
program t
  use fm
  implicit none
  integer, parameter :: n = 1000, nk = 10, no = 8
  real :: pt(n,nk), ptd(n,nk), r(no,n), rd(no,n), a4(4)
  integer :: jl, k, i, nbad, bad(no)
  do jl = 1, n
    do k = 1, nk
      pt(jl,k) = 230. + 0.07*jl + 0.3*k
    end do
  end do
  ptd = pt; r = 0.; rd = 0.
  do jl = 1, n
    r(1,jl) = f1(pt(jl,5))
    pt(jl,5) = pt(jl,5) + 1.5
    r(2,jl) = f1(pt(jl,5))
    pt(jl,5) = pt(jl,5) + 0.25
    r(3,jl) = pt(jl,5)
    a4 = 0.; a4(2) = pt(jl,6)
    r(4,jl) = f1(a4(2))
  end do
  !$acc parallel loop copy(ptd) copy(rd) private(a4)
  do jl = 1, n
    rd(1,jl) = f1(ptd(jl,5))
    ptd(jl,5) = ptd(jl,5) + 1.5
    rd(2,jl) = f1(ptd(jl,5))
    ptd(jl,5) = ptd(jl,5) + 0.25
    rd(3,jl) = ptd(jl,5)
    a4 = 0.; a4(2) = ptd(jl,6)
    rd(4,jl) = f1(a4(2))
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
  print '(a,a,a,i5,a,8i5)', 'RESULT case=', 'G01_kernel_body', ' badcols=', nbad, ' per_output=', bad
  print '(a,4es16.8)', 'col1 host o1,o2 / gpu o1,o2: ', r(1,1), r(2,1), rd(1,1), rd(2,1)
end program t
