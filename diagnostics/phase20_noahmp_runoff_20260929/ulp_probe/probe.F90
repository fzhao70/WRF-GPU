! Host-vs-A100 bit comparison of the fp32 intrinsics used by the GPU Noah-MP default path.
! Every function is ONE `!$acc routine seq` source, evaluated on the host and on the device with the
! WRF flags (-O2 -tp=zen3 -acc=gpu -gpu=cc80,mem:managed -r4).  For each function the device result
! is compared with the host result; "dbl" variants evaluate in double and round (candidate device fix).
module probe_funcs
  implicit none
  integer, parameter :: NF = 22
  character(len=16), parameter :: fname(NF) = [character(len=16) :: &
    'exp', 'exp_dbl', 'log', 'log_dbl', 'log10', 'log10_dbl', 'sqrt', 'atan', 'atan_dbl', &
    'tanh', 'tanh_dbl', 'cos', 'acos', 'pow_real', 'pow_dbl', 'pow_0.25', 'pow_0.25_dbl', &
    'ipow4', 'ipow4_dbl', 'ipow3', 'ipow2', 'rpow2.0']
contains
  real function f(k, x, y)
    !$acc routine seq
    integer, intent(in) :: k
    real, intent(in) :: x, y
    select case (k)
    case (1);  f = exp(x)
    case (2);  f = real(exp(real(x, 8)))
    case (3);  f = log(x)
    case (4);  f = real(log(real(x, 8)))
    case (5);  f = log10(x)
    case (6);  f = real(log10(real(x, 8)))
    case (7);  f = sqrt(x)
    case (8);  f = atan(x)
    case (9);  f = real(atan(real(x, 8)))
    case (10); f = tanh(x)
    case (11); f = real(tanh(real(x, 8)))
    case (12); f = cos(x)
    case (13); f = acos(max(-1.0, min(1.0, x)))
    case (14); f = x**y
    case (15); f = real(real(x, 8)**real(y, 8))
    case (16); f = x**0.25
    case (17); f = real(real(x, 8)**0.25d0)
    case (18); f = x**4
    case (19); f = real(real(x, 8)**4)
    case (20); f = x**3
    case (21); f = x**2
    case (22); f = x**2.0
    case default; f = 0.0
    end select
  end function f
end module probe_funcs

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
