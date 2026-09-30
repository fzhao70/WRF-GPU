program probe
  use probe_funcs
  implicit none
  integer, parameter :: N = 4194304
  real, allocatable :: x(:), y(:), h(:), d(:)
  integer :: k, i, nd, maxulp, u
  real :: lo, hi
  allocate(x(N), y(N), h(N), d(N))
  call random_seed(put=[(12345 + i, i = 1, 64)])
  do k = 1, NF
    select case (k)
    case (1, 2);        lo = -20.0; hi = 20.0
    case (3:7);         lo = 1.0e-6; hi = 1.0e4
    case (8, 9);        lo = -50.0; hi = 50.0
    case (10, 11);      lo = -10.0; hi = 10.0
    case (12);          lo = 0.0; hi = 1.6
    case (13);          lo = -1.0; hi = 1.0
    case (14, 15);      lo = 1.0e-4; hi = 2.0
    case (16, 17);      lo = 0.0; hi = 400.0
    case default;       lo = 0.0; hi = 400.0
    end select
    call random_number(x); x = lo + (hi - lo) * x
    call random_number(y); y = -3.0 + 6.0 * y
    do i = 1, N
      h(i) = f(k, x(i), y(i))
    end do
    !$acc parallel loop copyin(x, y) copyout(d)
    do i = 1, N
      d(i) = f(k, x(i), y(i))
    end do
    nd = 0; maxulp = 0
    do i = 1, N
      if (transfer(h(i), 1) /= transfer(d(i), 1)) then
        nd = nd + 1
        u = abs(transfer(h(i), 1) - transfer(d(i), 1)); maxulp = max(maxulp, u)
      end if
    end do
    write(*, '(a16,a,i9,a,i9,a,i6)') fname(k), '  device/=host: ', nd, ' of ', N, '   max ULP ', maxulp
  end do
end program probe
