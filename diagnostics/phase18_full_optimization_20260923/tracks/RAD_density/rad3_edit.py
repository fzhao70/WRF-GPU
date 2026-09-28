#!/usr/bin/env python3
"""RAD_density step 3: ozn_p_int_resident over (row = gang, column = vector).

MEASURED (nsys 7612797, N16, 5 km rank 0): the kernel runs as ONE block (grid 1 x 128: one thread
per j row, 125 rows per rank) and costs 10.1 ms per radiation call (2.5 km: 19.1 ms, 2 blocks).
The row-coupled quantities stay exactly as they were: kkstart = min over the row's columns
(integer min reduction), kount = count of matches (integer sum reduction, accumulated in the same
kk order), the early exit when kount == ncol (a flag instead of `goto 35`; later kk iterations do
nothing, as the goto skipped them). Every per-column statement is unchanged.
"""
import sys, pathlib
TR = pathlib.Path(__file__).resolve().parent
F = TR / "tree/WRFV4.8.0/phys/module_radiation_driver.F"
src = (TR / "orig/module_radiation_driver.F").read_text()
if F.read_text() != src:
    sys.exit("tree module_radiation_driver.F is not the N16 original")

a = src.index("!$acc parallel loop gang vector private(i,k,kk,kkstart,kout,kount,dpu,dpl) reduction(max:oz_bad)\n")
b = src.index("   if (oz_bad /= 0) call wrf_error_fatal ('OZN_P_INT: Bad ozone data: non-monotonicity suspected')\n", a)
new = """! PHASE 18 RAD_density: gang = row j, vector = column i (was one thread per row, ONE block,
! 10.1 ms per radiation call at 5 km, nsys 7612797). kkstart / kount are the same integers via
! min / + reductions over the row; `found` replaces `goto 35`. Per-column arithmetic unchanged.
!$acc parallel loop gang private(k,kk,kkstart,kout,kount,kcnt,found) reduction(max:oz_bad)
   do j=jts,jte
!
! Initialize index array
!
!$acc loop vector
   do i=its, ite
      kupper(i,j) = 1
   end do
!
! Reverse the pressure array, and pin is in Pa, the same as model pmid
!
!$acc loop vector collapse(2)
      do k = kts,kte
      do i = its,ite
         pmid(i,kte - k + kts,j) = p(i,k,j)
      enddo
      enddo

!$acc loop seq
   do k=1,pver

      kout = pver - k + 1
!
! Top level we need to start looking is the top level for the previous k
! for all longitude points
!
      kkstart = levsiz
!$acc loop vector reduction(min:kkstart)
      do i=its,ite
         kkstart = min0(kkstart,kupper(i,j))
      end do
      kount = 0
      found = .false.
!
! Store level indices for interpolation
!
!$acc loop seq
      do kk=kkstart,levsiz-1
         if (.not. found) then
         kcnt = 0
!$acc loop vector reduction(+:kcnt)
         do i=its,ite
            if (pin(kk).lt.pmid(i,k,j) .and. pmid(i,k,j).le.pin(kk+1)) then
               kupper(i,j) = kk
               kcnt = kcnt + 1
            end if
         end do
         kount = kount + kcnt
!
! If all indices for this level have been found, do the interpolation and
! go to the next level
!
         if (kount.eq.ncol) then
!$acc loop vector private(dpu,dpl)
            do i=its,ite
               dpu = pmid(i,k,j) - pin(kupper(i,j))
               dpl = pin(kupper(i,j)+1) - pmid(i,k,j)
               o3vmr(i,kout,j) = (ozmixt(i,kupper(i,j),j)*dpl + &
                             ozmixt(i,kupper(i,j)+1,j)*dpu)/(dpl + dpu)
            end do
            found = .true.
         end if
         end if
      end do
!
! If we've fallen through the kk=1,levsiz-1 loop, we cannot interpolate and
! must extrapolate from the bottom or top ozone data level for at least some
! of the longitude points.
!
      if (.not. found) then
!$acc loop vector private(dpu,dpl)
      do i=its,ite
         if (pmid(i,k,j) .lt. pin(1)) then
            o3vmr(i,kout,j) = ozmixt(i,1,j)*pmid(i,k,j)/pin(1)
         else if (pmid(i,k,j) .gt. pin(levsiz)) then
            o3vmr(i,kout,j) = ozmixt(i,levsiz,j)
         else
            dpu = pmid(i,k,j) - pin(kupper(i,j))
            dpl = pin(kupper(i,j)+1) - pmid(i,k,j)
            o3vmr(i,kout,j) = (ozmixt(i,kupper(i,j),j)*dpl + &
                          ozmixt(i,kupper(i,j)+1,j)*dpu)/(dpl + dpu)
         end if
      end do

      if (kount.gt.ncol) then
!        call endrun ('OZN_P_INT: Bad ozone data: non-monotonicity suspected')
         oz_bad=1
      end if
      end if

   end do
   end do

"""
src = src[:a] + new + src[b:]
old_decl = "   integer kount               ! Counter\n"
if src.count(old_decl) < 1:
    sys.exit("decl not found")
# only the one inside ozn_p_int_resident (after its SUBROUTINE line)
s0 = src.index("SUBROUTINE ozn_p_int_resident(")
d = src.index(old_decl, s0)
src = src[:d] + old_decl + "   integer kcnt                ! PHASE 18 RAD_density: matches in one kk sweep\n" \
      "   logical found               ! PHASE 18 RAD_density: replaces goto 35\n" + src[d + len(old_decl):]
F.write_text(src)
print("rad3_edit: OK")
