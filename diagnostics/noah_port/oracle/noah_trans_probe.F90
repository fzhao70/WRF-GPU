! =====================================================================================
! TRANSCENDENTAL ATTRIBUTION PROBE for the unified Noah port.
!
! The host and device arms of the direct oracle will not agree bit-for-bit.  This program
! decides WHY, before any envelope is quoted, by evaluating each operation Noah actually
! performs on the host and on the V100 over the argument ranges Noah actually drives, and
! reporting the fraction of arguments that differ and by how many ULP.
!
! It is an attribution, not a bound.  The claim it supports is:
!    the host/device residual is the device libm, not contraction,
! and the evidence for that is that the numbers below are the SAME with and without
! -Mnofma / device nofma, while the pure +-*/ control and the integer powers are exact in
! both.  If the FMA-free control ever differs, the attribution is wrong and the envelope
! must not be quoted.
!
! The operation list is taken from a grep of the ported core: EXP appears 26 times, SQRT 15,
! LOG 5, ALOG10 twice, and ** with a REAL exponent in FRH2O (**(-1/BX)), WDFCND (**EXPON,
! **BEXP), SRT (**(CVFRZ)), SNOWPACK (**SNOEXP), CANRES (**CFACTR) and TDFCND (**QZ, **1.5,
! **2.25).  Integer powers (**2, **3, **4) are listed separately because they are NOT libm
! calls and must be exact.
! =====================================================================================
PROGRAM noah_trans_probe
   IMPLICIT NONE
   INTEGER, PARAMETER :: N = 20000
   INTEGER :: i
   REAL    :: x(N), y(N), h(N), d(N)

   WRITE(*,'(A)') 'op                                  frac_diff   max_ulp     max_rel'

   ! ---- EXP.  The dominant use is the saturation-vapour and frozen-water exponentials;
   !      Noah's arguments run roughly -20 .. 0 (SNOWPACK's -SNOEXP terms, FRH2O's
   !      exponentials) and 0 .. 3 (WDFCND's EXP(FACTR)).
   DO i = 1, N
      x(i) = -20.0 + 23.0 * REAL(i-1) / REAL(N-1)
   END DO
   CALL run_exp(x, h, d, N) ; CALL report('EXP(x), x in [-20,3]', h, d, N)

   ! ---- LOG / ALOG10.  F11 = ALOG10(SATPSI) + BB*ALOG10(MAXSMC) + 2, and HRT/SNKSRC use
   !      LOG on positive soil quantities in [1e-4, 10].
   DO i = 1, N
      x(i) = 1.0E-4 * EXP( LOG(1.0E5) * REAL(i-1) / REAL(N-1) )
   END DO
   CALL run_log(x, h, d, N) ; CALL report('LOG(x), x in [1e-4,10]', h, d, N)
   CALL run_log10(x, h, d, N) ; CALL report('ALOG10(x), x in [1e-4,10]', h, d, N)

   ! ---- SQRT.  PENMAN/SFCDIF and the runoff terms; arguments are non-negative.
   DO i = 1, N
      x(i) = 1.0E-6 + 1.0E3 * REAL(i-1) / REAL(N-1)
   END DO
   CALL run_sqrt(x, h, d, N) ; CALL report('SQRT(x), x in [1e-6,1e3]', h, d, N)

   ! ---- x**y with a REAL exponent: this is the powf call.  The ranges are the soil
   !      saturation ratios (0.02 .. 1) against Clapp-Hornberger exponents (2.79 .. 11.55,
   !      the BB column of SOILPARM.TBL), which is WDFCND's and SRT's hot pair.
   DO i = 1, N
      x(i) = 0.02 + 0.98 * REAL(i-1) / REAL(N-1)
      y(i) = 2.79 + (11.55-2.79) * REAL(MOD(i*7919, N)) / REAL(N-1)
   END DO
   CALL run_pow(x, y, h, d, N) ; CALL report('x**y, x in [0.02,1] y in [2.79,11.55]', h, d, N)

   ! ---- x**(-1/BX): FRH2O's first guess and the Flerchinger fall-back.  A NEGATIVE
   !      exponent, which is a different powf path.
   DO i = 1, N
      x(i) = 1.0E-3 + 2.0 * REAL(i-1) / REAL(N-1)
      y(i) = -1.0 / (2.79 + (11.55-2.79) * REAL(MOD(i*7919, N)) / REAL(N-1))
   END DO
   CALL run_pow(x, y, h, d, N) ; CALL report('x**(-1/BX), x in [1e-3,2]', h, d, N)

   ! ---- x**1.5 and x**2.25: TDFCND's Johansen thermal conductivity.
   DO i = 1, N
      x(i) = 0.02 + 0.98 * REAL(i-1) / REAL(N-1)
   END DO
   CALL run_pow15(x, h, d, N)   ; CALL report('x**1.5,  x in [0.02,1]', h, d, N)
   CALL run_pow225(x, h, d, N)  ; CALL report('x**2.25, x in [0.02,1]', h, d, N)

   ! ---- CONTROLS.  Integer powers are not libm calls and pure +-*/ is not either, so both
   !      must be EXACT.  If either of these differs, the residual is NOT the library and
   !      nothing else in this table can be attributed to it.
   DO i = 1, N
      x(i) = 240.0 + 80.0 * REAL(i-1) / REAL(N-1)          ! a soil/skin temperature range
   END DO
   CALL run_ipow4(x, h, d, N)  ; CALL report('CONTROL x**4 (integer power)', h, d, N)
   CALL run_arith(x, h, d, N)  ; CALL report('CONTROL pure + - * /', h, d, N)

CONTAINS

   SUBROUTINE report ( name, h, d, n )
   CHARACTER(LEN=*), INTENT(IN) :: name
   REAL,    INTENT(IN) :: h(:), d(:)
   INTEGER, INTENT(IN) :: n
   INTEGER :: i, ia, ib, u, umax, ndiff
   REAL    :: r, rmax
   umax = 0 ; ndiff = 0 ; rmax = 0.0
   DO i = 1, n
      ia = TRANSFER(h(i), ia) ; ib = TRANSFER(d(i), ib)
      IF ( ia == ib ) CYCLE
      ndiff = ndiff + 1
      IF ( ia < 0 ) ia = -2147483647 - 1 - ia
      IF ( ib < 0 ) ib = -2147483647 - 1 - ib
      u = ABS(ia - ib) ; umax = MAX(umax, u)
      IF ( h(i) /= 0.0 ) THEN
         r = ABS(d(i)-h(i))/ABS(h(i)) ; rmax = MAX(rmax, r)
      END IF
   END DO
   WRITE(*,'(A38,2X,F8.5,4X,I6,4X,ES11.4)') name, REAL(ndiff)/REAL(n), umax, rmax
   END SUBROUTINE report

! Each operation is evaluated twice from the SAME input array: once in a plain host loop and
! once in an `acc parallel loop`.  Nothing else differs between the two, so any difference is
! the compiler's choice of implementation for that one operation.

   SUBROUTINE run_exp ( x, h, d, n )
   REAL, INTENT(IN) :: x(:) ; REAL, INTENT(OUT) :: h(:), d(:) ; INTEGER, INTENT(IN) :: n
   INTEGER :: i
   DO i = 1, n ; h(i) = EXP(x(i)) ; END DO
!$acc parallel loop copyin(x) copyout(d)
   DO i = 1, n ; d(i) = EXP(x(i)) ; END DO
   END SUBROUTINE run_exp

   SUBROUTINE run_log ( x, h, d, n )
   REAL, INTENT(IN) :: x(:) ; REAL, INTENT(OUT) :: h(:), d(:) ; INTEGER, INTENT(IN) :: n
   INTEGER :: i
   DO i = 1, n ; h(i) = LOG(x(i)) ; END DO
!$acc parallel loop copyin(x) copyout(d)
   DO i = 1, n ; d(i) = LOG(x(i)) ; END DO
   END SUBROUTINE run_log

   SUBROUTINE run_log10 ( x, h, d, n )
   REAL, INTENT(IN) :: x(:) ; REAL, INTENT(OUT) :: h(:), d(:) ; INTEGER, INTENT(IN) :: n
   INTEGER :: i
   DO i = 1, n ; h(i) = ALOG10(x(i)) ; END DO
!$acc parallel loop copyin(x) copyout(d)
   DO i = 1, n ; d(i) = ALOG10(x(i)) ; END DO
   END SUBROUTINE run_log10

   SUBROUTINE run_sqrt ( x, h, d, n )
   REAL, INTENT(IN) :: x(:) ; REAL, INTENT(OUT) :: h(:), d(:) ; INTEGER, INTENT(IN) :: n
   INTEGER :: i
   DO i = 1, n ; h(i) = SQRT(x(i)) ; END DO
!$acc parallel loop copyin(x) copyout(d)
   DO i = 1, n ; d(i) = SQRT(x(i)) ; END DO
   END SUBROUTINE run_sqrt

   SUBROUTINE run_pow ( x, y, h, d, n )
   REAL, INTENT(IN) :: x(:), y(:) ; REAL, INTENT(OUT) :: h(:), d(:) ; INTEGER, INTENT(IN) :: n
   INTEGER :: i
   DO i = 1, n ; h(i) = x(i)**y(i) ; END DO
!$acc parallel loop copyin(x,y) copyout(d)
   DO i = 1, n ; d(i) = x(i)**y(i) ; END DO
   END SUBROUTINE run_pow

   SUBROUTINE run_pow15 ( x, h, d, n )
   REAL, INTENT(IN) :: x(:) ; REAL, INTENT(OUT) :: h(:), d(:) ; INTEGER, INTENT(IN) :: n
   INTEGER :: i
   DO i = 1, n ; h(i) = x(i)**1.5 ; END DO
!$acc parallel loop copyin(x) copyout(d)
   DO i = 1, n ; d(i) = x(i)**1.5 ; END DO
   END SUBROUTINE run_pow15

   SUBROUTINE run_pow225 ( x, h, d, n )
   REAL, INTENT(IN) :: x(:) ; REAL, INTENT(OUT) :: h(:), d(:) ; INTEGER, INTENT(IN) :: n
   INTEGER :: i
   DO i = 1, n ; h(i) = x(i)**2.25 ; END DO
!$acc parallel loop copyin(x) copyout(d)
   DO i = 1, n ; d(i) = x(i)**2.25 ; END DO
   END SUBROUTINE run_pow225

   SUBROUTINE run_ipow4 ( x, h, d, n )
   REAL, INTENT(IN) :: x(:) ; REAL, INTENT(OUT) :: h(:), d(:) ; INTEGER, INTENT(IN) :: n
   INTEGER :: i
   DO i = 1, n ; h(i) = x(i)**4 ; END DO
!$acc parallel loop copyin(x) copyout(d)
   DO i = 1, n ; d(i) = x(i)**4 ; END DO
   END SUBROUTINE run_ipow4

   SUBROUTINE run_arith ( x, h, d, n )
   REAL, INTENT(IN) :: x(:) ; REAL, INTENT(OUT) :: h(:), d(:) ; INTEGER, INTENT(IN) :: n
   INTEGER :: i
   DO i = 1, n ; h(i) = (x(i)*2.5 + 3.75) / (x(i) - 1.25) - x(i)*x(i)*1.0E-3 ; END DO
!$acc parallel loop copyin(x) copyout(d)
   DO i = 1, n ; d(i) = (x(i)*2.5 + 3.75) / (x(i) - 1.25) - x(i)*x(i)*1.0E-3 ; END DO
   END SUBROUTINE run_arith

END PROGRAM noah_trans_probe
