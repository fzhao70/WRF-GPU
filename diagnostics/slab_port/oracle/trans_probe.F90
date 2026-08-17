! Attribution probe for the slab device-vs-host residual.
!
! SLAB_COL contains exactly four transcendental evaluations:
!     THCON = (P1000mb*0.001/PL)**ROVCP
!     OLTG  = TSK*(P1000mb*0.001/PSFC)**ROVCP
!     THG   = TSK*(100./PSFC)**ROVCP     (and PS1 = (PSFCPA/P1000mb)**ROVCP)
!     ESG   = SVP1*EXP(SVP2*(TG0-SVPT0)/(TG0-SVP3))
!     UPFLUX= RADSWTCH*STBOLT*TG0**4
!
! Everything else is +-*/ and comparisons.  This program evaluates each of them on the host
! and on the device over the argument ranges the oracle actually drives, and reports the ULP
! spread.  If the slab residual is a library difference in EXP and **, it shows up here with
! the same magnitude and NOT in the pure-arithmetic control.
PROGRAM trans_probe
   IMPLICIT NONE
   INTEGER, PARAMETER :: n = 20000
   REAL :: tg(n), psfc(n), pl(n)
   REAL :: eh(n), ed(n), ph(n), pd(n), qh(n), qd(n), ah(n), ad(n), fh(n), fd(n)
   REAL, PARAMETER :: SVP1=0.6112, SVP2=17.67, SVP3=29.65, SVPT0=273.15
   REAL, PARAMETER :: ROVCP=287.0/1004.5, P1000mb=100000.0, STBOLT=5.67051e-8
   INTEGER :: i

   DO i = 1, n
      tg(i)   = 262.0 + 30.0*REAL(i-1)/REAL(n-1)      ! K
      psfc(i) = 95.0  + 8.0 *REAL(i-1)/REAL(n-1)      ! cmb, as SLAB_COL uses it
      pl(i)   = 93.0  + 2.0 *REAL(i-1)/REAL(n-1)      ! cmb
   ENDDO

   ! ---- host
   DO i = 1, n
      eh(i) = SVP1*EXP(SVP2*(tg(i)-SVPT0)/(tg(i)-SVP3))
      ph(i) = (P1000mb*0.001/pl(i))**ROVCP
      qh(i) = (100.0/psfc(i))**ROVCP
      ah(i) = STBOLT*tg(i)**4
      fh(i) = tg(i)*psfc(i) - pl(i)/tg(i) + tg(i)*tg(i)*1.0e-4   ! pure-arithmetic control
   ENDDO

   ! ---- device
   !$acc parallel loop gang vector copyin(tg,psfc,pl) copyout(ed,pd,qd,ad,fd)
   DO i = 1, n
      ed(i) = SVP1*EXP(SVP2*(tg(i)-SVPT0)/(tg(i)-SVP3))
      pd(i) = (P1000mb*0.001/pl(i))**ROVCP
      qd(i) = (100.0/psfc(i))**ROVCP
      ad(i) = STBOLT*tg(i)**4
      fd(i) = tg(i)*psfc(i) - pl(i)/tg(i) + tg(i)*tg(i)*1.0e-4
   ENDDO

   CALL report('EXP(svp)      ', eh, ed)
   CALL report('(p0/PL)**rcp  ', ph, pd)
   CALL report('(100/PSFC)**  ', qh, qd)
   CALL report('STBOLT*TG**4  ', ah, ad)
   CALL report('pure arith    ', fh, fd)

CONTAINS

   SUBROUTINE report(name, a, b)
      CHARACTER(LEN=*), INTENT(IN) :: name
      REAL, INTENT(IN) :: a(n), b(n)
      INTEGER :: k, nd, mu, u
      REAL :: mr, r
      nd = 0; mu = 0; mr = 0.0
      DO k = 1, n
         IF (a(k) .NE. b(k)) THEN
            nd = nd + 1
            u = ulpdiff(a(k), b(k)); IF (u .GT. mu) mu = u
            IF (a(k) .NE. 0.0) THEN
               r = ABS(a(k)-b(k))/ABS(a(k)); IF (r .GT. mr) mr = r
            ENDIF
         ENDIF
      ENDDO
      WRITE(*,'(2X,A,A,I7,A,I3,A,I8,A,ES11.4)') name, ' differing=', nd, '/', 100*nd/n, &
           '%  max_ulp=', mu, '  max_rel=', mr
   END SUBROUTINE report

   INTEGER FUNCTION ulpdiff(x,y)
      REAL, INTENT(IN) :: x,y
      INTEGER :: ix,iy
      ix = TRANSFER(x,ix); iy = TRANSFER(y,iy)
      IF (ix .LT. 0) ix = -2147483647 - 1 - ix
      IF (iy .LT. 0) iy = -2147483647 - 1 - iy
      ulpdiff = ABS(ix-iy)
   END FUNCTION ulpdiff

END PROGRAM trans_probe
