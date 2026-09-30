module div_funcs
  implicit none
contains
  real function g(k, a, b, c, d)
    !$acc routine seq
    integer, intent(in) :: k
    real, intent(in) :: a, b, c, d
    real :: t0, t1
    select case (k)
    case (1); g = a / b
    case (2); g = a / b + c / b
    case (3)                       ! SingleScatAlb pattern (log already done in double)
      t0 = a + d * c
      t1 = b * c
      g = 0.5 * a * d / t0 * (1.0 - t1/t0 * real(log(real((t1+t0)/t1,8))))
    case default; g = 0.0
    end select
  end function g
end module div_funcs
