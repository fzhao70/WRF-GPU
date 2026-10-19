! ACCQ unit test (2026-10-17, job 24659700 on 1 H100): nvfortran -O2 -acc=gpu -gpu=cc90,mem:managed accq_stream_unit.F90
! ACCQ unit test: queue 1 merged onto the sync stream (as wrf_init), queue 2 separate.
! (1) ordering: device fork wait(1) async(2) / host join wait(2) must give exact results;
!     an unjoined variant is run too, to show the test can detect a race.
! (2) overlap: two under-filled kernels (nb blocks each) serial on q1 vs one on q1 and one on q2.
program u
use openacc
implicit none
integer, parameter :: n = 64*500, nk = 4000
real, allocatable :: a(:), b(:), c(:), d(:)
integer(8) :: s0, s1, s2
integer :: i, k, it, q1, q2, bad, badnj
real(8) :: t0, t1, tser, tpar
integer(8) :: c0, c1, cr
q1 = 1; q2 = 2
call acc_init(acc_device_nvidia)
!$acc wait
call acc_set_cuda_stream(1, acc_get_cuda_stream(acc_async_sync))
s0 = acc_get_cuda_stream(acc_async_sync); s1 = acc_get_cuda_stream(1); s2 = acc_get_cuda_stream(2)
print '(A,3I20)', 'sync/q1/q2 streams ', s0, s1, s2
allocate(a(n), b(n), c(n), d(n))
a = 0.; b = 0.; c = 0.; d = 0.
!$acc enter data create(a,b,c,d)
bad = 0; badnj = 0
do it = 1, 20
  ! K1 on q1: long serial loop per thread, writes a
  !$acc parallel loop gang vector vector_length(64) async(q1)
  do i = 1, n
    a(i) = 0.
    do k = 1, nk
      a(i) = a(i) + sin(real(k+it))*1.e-3
    end do
  end do
  !$acc wait(q1) async(q2)
  !$acc parallel loop gang vector vector_length(64) async(q2)
  do i = 1, n
    b(i) = a(i) + 1.
  end do
  !$acc wait(q2)
  !$acc parallel loop gang vector vector_length(64) async(q1)
  do i = 1, n
    c(i) = b(i) * 2.
  end do
  !$acc update self(a,c) async(q1)
  !$acc wait(q1)
  do i = 1, n
    if (c(i) /= (a(i)+1.)*2.) bad = bad + 1
  end do
  ! unjoined variant (expected to race): K2 on q2 without the fork wait
  !$acc parallel loop gang vector vector_length(64) async(q1)
  do i = 1, n
    a(i) = 0.
    do k = 1, nk
      a(i) = a(i) + cos(real(k+it))*1.e-3
    end do
  end do
  !$acc parallel loop gang vector vector_length(64) async(q2)
  do i = 1, n
    d(i) = a(i) + 1.
  end do
  !$acc wait(q2)
  !$acc wait(q1)
  !$acc update self(a,d)
  do i = 1, n
    if (d(i) /= a(i)+1.) badnj = badnj + 1
  end do
end do
print '(A,I0,A,I0)', 'joined mismatches ', bad, '   unjoined mismatches (race expected) ', badnj
! overlap timing
call system_clock(c0, cr)
do it = 1, 10
  !$acc parallel loop gang vector vector_length(64) async(q1)
  do i = 1, n
    a(i) = 0.
    do k = 1, nk
      a(i) = a(i) + sin(real(k))*1.e-3
    end do
  end do
  !$acc parallel loop gang vector vector_length(64) async(q1)
  do i = 1, n
    b(i) = 0.
    do k = 1, nk
      b(i) = b(i) + cos(real(k))*1.e-3
    end do
  end do
end do
!$acc wait
call system_clock(c1); tser = real(c1-c0,8)/cr
call system_clock(c0, cr)
do it = 1, 10
  !$acc parallel loop gang vector vector_length(64) async(q1)
  do i = 1, n
    a(i) = 0.
    do k = 1, nk
      a(i) = a(i) + sin(real(k))*1.e-3
    end do
  end do
  !$acc parallel loop gang vector vector_length(64) async(q2)
  do i = 1, n
    b(i) = 0.
    do k = 1, nk
      b(i) = b(i) + cos(real(k))*1.e-3
    end do
  end do
end do
!$acc wait
call system_clock(c1); tpar = real(c1-c0,8)/cr
print '(A,F8.4,A,F8.4,A,F6.3)', 'serial q1+q1 ', tser, ' s   q1||q2 ', tpar, ' s   ratio ', tpar/tser
end program
