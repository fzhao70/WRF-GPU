program div_main
  use div_funcs
  implicit none
  integer, parameter :: N = 4194304
  real, allocatable :: a(:), b(:), c(:), d(:), h(:), e(:)
  integer :: k, i, nd, mu
  allocate(a(N), b(N), c(N), d(N), h(N), e(N))
  call random_seed(put=[(777 + i, i = 1, 64)])
  call random_number(a); call random_number(b); call random_number(c); call random_number(d)
  a = 0.05 + a; b = 0.05 + b; c = 0.05 + c; d = 0.05 + d
  do k = 1, 3
    do i = 1, N
      h(i) = g(k, a(i), b(i), c(i), d(i))
    end do
    !$acc parallel loop copyin(a, b, c, d) copyout(e)
    do i = 1, N
      e(i) = g(k, a(i), b(i), c(i), d(i))
    end do
    nd = 0; mu = 0
    do i = 1, N
      if (transfer(h(i), 1) /= transfer(e(i), 1)) then
        nd = nd + 1; mu = max(mu, abs(transfer(h(i), 1) - transfer(e(i), 1)))
      end if
    end do
    write(*, '(a,i2,a,i9,a,i9,a,i6)') 'case', k, '  device/=host: ', nd, ' of ', N, '  max ULP ', mu
  end do
end program div_main
