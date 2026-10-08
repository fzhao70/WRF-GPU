
module fm
  implicit none
  real :: gp(1000,10)
  !$acc declare create(gp)
contains
  real function f1(tt)              ! intent(in), by reference (the defect pattern)
  !$acc routine seq
    real, intent(in) :: tt
    f1 = tt*0.5 + 1.0
  end function f1
  real function f1v(tt)             ! VALUE dummy (the phase 28 fix)
  !$acc routine seq
    real, value :: tt
    f1v = tt*0.5 + 1.0
  end function f1v
  real function f1io(tt)            ! intent(inout), not modified
  !$acc routine seq
    real, intent(inout) :: tt
    f1io = tt*0.5 + 1.0
  end function f1io
  real function f1n(tt)             ! no intent
  !$acc routine seq
    real :: tt
    f1n = tt*0.5 + 1.0
  end function f1n
  pure real function f1p(tt)
  !$acc routine seq
    real, intent(in) :: tt
    f1p = tt*0.5 + 1.0
  end function f1p
  elemental real function f1e(tt)
  !$acc routine seq
    real, intent(in) :: tt
    f1e = tt*0.5 + 1.0
  end function f1e
  subroutine s1(tt, r)              ! subroutine, intent(in) by reference
  !$acc routine seq
    real, intent(in) :: tt
    real, intent(out) :: r
    r = tt*0.5 + 1.0
  end subroutine s1
  real function fa(a, n, nk, j, k)  ! whole array dummy, reads a(j,k)
  !$acc routine seq
    integer, intent(in) :: n, nk, j, k
    real, intent(in) :: a(n,nk)
    fa = a(j,k)*0.5 + 1.0
  end function fa
  real function fg(j, k)            ! reads module array gp(j,k), no argument alias
  !$acc routine seq
    integer, intent(in) :: j, k
    fg = gp(j,k)*0.5 + 1.0
  end function fg
  real(8) function f8(tt)
  !$acc routine seq
    real(8), intent(in) :: tt
    f8 = tt*0.5d0 + 1.0d0
  end function f8
  real function falf(tt)
  !$acc routine seq
    real, intent(in) :: tt
    falf = min(1., ((max(250.16, min(273.16, tt)) - 250.16)/23.)**2)
  end function falf
  real function fe(tt)              ! foeewm clone: nested by-ref call + libm
  !$acc routine seq
    real, intent(in) :: tt
    fe = 611.21*(falf(tt)*exp(17.502*(tt-273.16)/(tt-32.19)) + (1.-falf(tt))*exp(22.587*(tt-273.16)/(tt+0.7)))
  end function fe
  subroutine sinc(tt)               ! modifies its by-reference argument
  !$acc routine seq
    real, intent(inout) :: tt
    tt = tt + 1.0
  end subroutine sinc
  subroutine sinc2(tt, qq)
  !$acc routine seq
    real, intent(inout) :: tt, qq
    tt = tt + 1.0
    qq = qq*0.5
  end subroutine sinc2
  subroutine sarr(a, n, nk, j, k)   ! modifies a(j,k) of a whole array dummy
  !$acc routine seq
    integer, intent(in) :: n, nk, j, k
    real, intent(inout) :: a(n,nk)
    a(j,k) = a(j,k) + 1.0
  end subroutine sarr
  subroutine sglob(j, k)            ! modifies module array gp(j,k)
  !$acc routine seq
    integer, intent(in) :: j, k
    gp(j,k) = gp(j,k) + 1.0
  end subroutine sglob
  real function fsum4(a)            ! whole local array dummy
  !$acc routine seq
    real, intent(in) :: a(4)
    fsum4 = a(1) + a(2)*0.5 + a(3)*0.25 + a(4)*0.125
  end function fsum4
end module fm
