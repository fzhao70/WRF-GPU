module arg_funcs
  implicit none
contains
  real function hostf(k,a,b,c)
    !$acc routine seq
    integer, intent(in) :: k
    real, intent(in) :: a,b,c
    select case (k)
    case (1); hostf = exp((a+b)/c)
    case (2); hostf = exp(a*b)
    case (3); hostf = exp(a-b)
    case (4); hostf = exp(a)
    case (5); hostf = log((a+b)/c)
    case (6); hostf = log(a*b)
    case (7); hostf = log(a-b)
    case (8); hostf = log(a)
    case (9); hostf = log10((a+b)/c)
    case (10); hostf = log10(a*b)
    case (11); hostf = log10(a-b)
    case (12); hostf = log10(a)
    case (13); hostf = atan((a+b)/c)
    case (14); hostf = atan(a*b)
    case (15); hostf = atan(a-b)
    case (16); hostf = atan(a)
    case (17); hostf = tanh((a+b)/c)
    case (18); hostf = tanh(a*b)
    case (19); hostf = tanh(a-b)
    case (20); hostf = tanh(a)
    case (21); hostf = cos((a+b)/c)
    case (22); hostf = cos(a*b)
    case (23); hostf = cos(a-b)
    case (24); hostf = cos(a)
    case (25); hostf = acos(max(-1.0,min(1.0,(a+b)/c)))
    case (26); hostf = acos(max(-1.0,min(1.0,a*b)))
    case (27); hostf = acos(max(-1.0,min(1.0,a-b)))
    case (28); hostf = acos(max(-1.0,min(1.0,a)))
    case (29); hostf = (a*b)**c
    case (30); hostf = a**(b-c)
    case default; hostf = 0.0
    end select
  end function hostf
  real function dev_single_arg(k,a,b,c)
    !$acc routine seq
    integer, intent(in) :: k
    real, intent(in) :: a,b,c
    select case (k)
    case (1); dev_single_arg = real(exp(real((a+b)/c,8)))
    case (2); dev_single_arg = real(exp(real(a*b,8)))
    case (3); dev_single_arg = real(exp(real(a-b,8)))
    case (4); dev_single_arg = real(exp(real(a,8)))
    case (5); dev_single_arg = real(log(real((a+b)/c,8)))
    case (6); dev_single_arg = real(log(real(a*b,8)))
    case (7); dev_single_arg = real(log(real(a-b,8)))
    case (8); dev_single_arg = real(log(real(a,8)))
    case (9); dev_single_arg = real(log10(real((a+b)/c,8)))
    case (10); dev_single_arg = real(log10(real(a*b,8)))
    case (11); dev_single_arg = real(log10(real(a-b,8)))
    case (12); dev_single_arg = real(log10(real(a,8)))
    case (13); dev_single_arg = real(atan(real((a+b)/c,8)))
    case (14); dev_single_arg = real(atan(real(a*b,8)))
    case (15); dev_single_arg = real(atan(real(a-b,8)))
    case (16); dev_single_arg = real(atan(real(a,8)))
    case (17); dev_single_arg = real(tanh(real((a+b)/c,8)))
    case (18); dev_single_arg = real(tanh(real(a*b,8)))
    case (19); dev_single_arg = real(tanh(real(a-b,8)))
    case (20); dev_single_arg = real(tanh(real(a,8)))
    case (21); dev_single_arg = real(cos(real((a+b)/c,8)))
    case (22); dev_single_arg = real(cos(real(a*b,8)))
    case (23); dev_single_arg = real(cos(real(a-b,8)))
    case (24); dev_single_arg = real(cos(real(a,8)))
    case (25); dev_single_arg = real(acos(real(max(-1.0,min(1.0,(a+b)/c)),8)))
    case (26); dev_single_arg = real(acos(real(max(-1.0,min(1.0,a*b)),8)))
    case (27); dev_single_arg = real(acos(real(max(-1.0,min(1.0,a-b)),8)))
    case (28); dev_single_arg = real(acos(real(max(-1.0,min(1.0,a)),8)))
    case (29); dev_single_arg = real(real((a*b),8)**real(c,8))
    case (30); dev_single_arg = real(real(a,8)**real((b-c),8))
    case default; dev_single_arg = 0.0
    end select
  end function dev_single_arg
  real function dev_double_arg(k,a,b,c)
    !$acc routine seq
    integer, intent(in) :: k
    real, intent(in) :: a,b,c
    real(8) :: A8,B8,C8
    A8=real(a,8); B8=real(b,8); C8=real(c,8)
    select case (k)
    case (1); dev_double_arg = real(exp((A8+B8)/C8))
    case (2); dev_double_arg = real(exp(A8*B8))
    case (3); dev_double_arg = real(exp(A8-B8))
    case (4); dev_double_arg = real(exp(A8))
    case (5); dev_double_arg = real(log((A8+B8)/C8))
    case (6); dev_double_arg = real(log(A8*B8))
    case (7); dev_double_arg = real(log(A8-B8))
    case (8); dev_double_arg = real(log(A8))
    case (9); dev_double_arg = real(log10((A8+B8)/C8))
    case (10); dev_double_arg = real(log10(A8*B8))
    case (11); dev_double_arg = real(log10(A8-B8))
    case (12); dev_double_arg = real(log10(A8))
    case (13); dev_double_arg = real(atan((A8+B8)/C8))
    case (14); dev_double_arg = real(atan(A8*B8))
    case (15); dev_double_arg = real(atan(A8-B8))
    case (16); dev_double_arg = real(atan(A8))
    case (17); dev_double_arg = real(tanh((A8+B8)/C8))
    case (18); dev_double_arg = real(tanh(A8*B8))
    case (19); dev_double_arg = real(tanh(A8-B8))
    case (20); dev_double_arg = real(tanh(A8))
    case (21); dev_double_arg = real(cos((A8+B8)/C8))
    case (22); dev_double_arg = real(cos(A8*B8))
    case (23); dev_double_arg = real(cos(A8-B8))
    case (24); dev_double_arg = real(cos(A8))
    case (25); dev_double_arg = real(acos(max(-1d0,min(1d0,(A8+B8)/C8))))
    case (26); dev_double_arg = real(acos(max(-1d0,min(1d0,A8*B8))))
    case (27); dev_double_arg = real(acos(max(-1d0,min(1d0,A8-B8))))
    case (28); dev_double_arg = real(acos(max(-1d0,min(1d0,A8))))
    case (29); dev_double_arg = real((A8*B8)**C8)
    case (30); dev_double_arg = real(A8**(B8-C8))
    case default; dev_double_arg = 0.0
    end select
  end function dev_double_arg
end module arg_funcs
