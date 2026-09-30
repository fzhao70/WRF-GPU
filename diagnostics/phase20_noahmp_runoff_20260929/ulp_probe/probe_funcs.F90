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

