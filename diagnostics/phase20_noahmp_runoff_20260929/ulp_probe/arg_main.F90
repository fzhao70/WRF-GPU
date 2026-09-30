program arg_main
  use arg_funcs
  implicit none
  integer, parameter :: N = 2097152, NK = 30
  real, allocatable :: a(:), b(:), c(:), h(:), e1(:), e2(:)
  integer :: k, i, n1, n2
  allocate(a(N), b(N), c(N), h(N), e1(N), e2(N))
  call random_seed(put=[(4242 + i, i = 1, 64)])
  call random_number(a); call random_number(b); call random_number(c)
  a = 0.1 + 2.0*a; b = 0.1 + 2.0*b; c = 0.1 + 2.0*c
  do k = 1, NK
    do i = 1, N
      h(i) = hostf(k, a(i), b(i), c(i))
    end do
    !$acc parallel loop copyin(a, b, c) copyout(e1, e2)
    do i = 1, N
      e1(i) = dev_single_arg(k, a(i), b(i), c(i))
      e2(i) = dev_double_arg(k, a(i), b(i), c(i))
    end do
    n1 = count(transfer(h,1,N) /= transfer(e1,1,N)); n2 = count(transfer(h,1,N) /= transfer(e2,1,N))
    write(*,'(i3,a,i9,a,i9,a,i9)') k, '  host vs device(single arg->dble): ', n1, '   host vs device(dble arg): ', n2, ' of ', N
  end do
end program arg_main
