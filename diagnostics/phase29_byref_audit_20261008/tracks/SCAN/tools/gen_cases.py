#!/usr/bin/env python3
"""Generate the phase 29 by-reference stale-value trigger matrix (track SCAN).

Each case = one directory cases/<name>/ with fm.f90 (callee module, separate file) and m.f90
(caller module + driver).  The driver runs the caller on the host (reference) and on the GPU
(1000 columns) and prints one RESULT line: number of columns whose GPU outputs differ from the
host by more than reltol 1e-5 (callee arithmetic is exact or libm-only, so a stale value shows
as a large difference in every column).
"""
import os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

FM = r'''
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
'''

DRIVER = r'''
program t
  use cm
  use fm, only: gp
  implicit none
  integer, parameter :: n = 1000, nk = 10, no = 8
  real :: pt(n,nk), ptd(n,nk), pq(n,nk), pqd(n,nk), gp0(n,nk), r(no,n), rd(no,n)
  integer :: jl, k, i, nbad, bad(no)
  do jl = 1, n
    do k = 1, nk
      pt(jl,k) = 230. + 0.07*jl + 0.3*k
      pq(jl,k) = 0.002 + 1.e-5*jl
    end do
  end do
  ptd = pt; pqd = pq; gp0 = pt; r = 0.; rd = 0.
  gp = gp0
  do jl = 1, n
    call adj(n, nk, 5, 5, pt, pq, pt(jl,5), jl, r(:,jl))
  end do
  gp = gp0
  !$acc update device(gp)
  !$acc parallel loop copy(ptd, pqd) copy(rd)
  do jl = 1, n
    call adj(n, nk, 5, 5, ptd, pqd, ptd(jl,5), jl, rd(:,jl))
  end do
  nbad = 0; bad = 0
  do jl = 1, n
    k = 0
    do i = 1, no
      if (abs(rd(i,jl)-r(i,jl)) > 1.e-5*max(abs(r(i,jl)),1.e-30)) then
        bad(i) = bad(i) + 1; k = 1
      end if
    end do
    nbad = nbad + k
  end do
  print '(a,a,a,i5,a,8i5)', 'RESULT case=', CASENAME, ' badcols=', nbad, ' per_output=', bad
  print '(a,4es16.8)', 'col1 host o1,o2 / gpu o1,o2: ', r(1,1), r(2,1), rd(1,1), rd(2,1)
end program t
'''

HDR = r'''
module cm
  use fm
  implicit none
contains
  subroutine adj(n, nk, kk, k2, pt, pq, ts, j, o)
  !$acc routine seq
    integer, intent(in) :: n, nk, kk, k2, j
    real, intent(inout) :: pt(n,nk), pq(n,nk), ts
    real, intent(out) :: o(8)
    real :: x, a4(4)
    real(8) :: a8(4), x8
    integer :: it, k, kp
    o = 0.
'''
TAIL = r'''
  end subroutine adj
end module cm
'''

def base2(f, e='pt(j,kk)'):
    return f'''    o(1) = {f}({e})
    {e} = {e} + 1.5
    o(2) = {f}({e})
    {e} = {e} + 0.25
    o(3) = {e}
'''

CASES = {
  # name: (body, extra contained code or '', description)
  'A01_base_2stores':      (base2('f1'), 'f(pt(j,kk)); pt=pt+1.5; f(pt(j,kk)); pt=pt+0.25 (two stores to the element)'),
  'A02_single_store':      ('''    o(1) = f1(pt(j,kk))
    pt(j,kk) = pt(j,kk) + 1.5
    o(2) = f1(pt(j,kk))
    o(3) = pt(j,kk)
''', 'one store between the two calls, no later store'),
  'A03_t3like_fe':         ('''    o(1) = fe(pt(j,kk))
    pt(j,kk) = pt(j,kk) + 0.25*fe(pt(j,kk))*1.e-3
    pq(j,kk) = pq(j,kk) - 1.e-4
    o(2) = fe(pt(j,kk))
    pt(j,kk) = pt(j,kk) + 0.25*fe(pt(j,kk))*1.e-3
    pq(j,kk) = pq(j,kk) - 1.e-4
    o(3) = pt(j,kk)
''', 'cuadjtq-like, foeewm clone (libm), call inside the update'),
  'A04_store_call_store':  ('''    pt(j,kk) = pt(j,kk) + 1.5
    o(2) = f1(pt(j,kk))
    pt(j,kk) = pt(j,kk) + 0.25
    o(3) = pt(j,kk)
''', 'no first call: store; call; store'),
  'A05_store_call_nostore_read': ('''    pt(j,kk) = pt(j,kk) + 1.5
    o(2) = f1(pt(j,kk))
    o(3) = pt(j,kk)
''', 'store; call; read only'),
  'A06_two_stores_before': ('''    pt(j,kk) = pt(j,kk) + 1.5
    pt(j,kk) = pt(j,kk) + 0.25
    o(2) = f1(pt(j,kk))
    o(3) = pt(j,kk)
''', 'two stores then call'),
  'A07_st_call_st_noread': ('''    pt(j,kk) = 240.
    o(1) = f1(pt(j,kk))
    pt(j,kk) = 250.
    o(2) = pt(j,kk)
''', 'S1 X=const; call f(X); S2 X=const (S2 does not read X)'),
  'A08_st_read_call_st':  ('''    pt(j,kk) = pt(j,kk) + 1.5
    o(3) = pt(j,kk)*2.
    o(1) = f1(pt(j,kk))
    pt(j,kk) = pt(j,kk) + 0.25
    o(2) = pt(j,kk)
''', 'S1; caller reads X; call f(X); S2'),
  'A09_st_call_if_st':    ('''    pt(j,kk) = pt(j,kk) + 1.5
    o(1) = f1(pt(j,kk))
    if (pq(j,kk) > 1.) pq(j,kk) = 0.
    pt(j,kk) = pt(j,kk) + 0.25
    o(2) = pt(j,kk)
''', 'S1; call f(X); unrelated IF statement; S2'),
  'A10_st_call_ifblk_st': ('''    pt(j,kk) = pt(j,kk) + 1.5
    o(1) = f1(pt(j,kk))
    if (o(1) > 1.) then
      pt(j,kk) = pt(j,kk) + 0.25
    else
      pt(j,kk) = pt(j,kk) - 0.25
    end if
    o(2) = pt(j,kk)
''', 'S1; call f(X); S2 in both branches of IF/ELSE'),
  'A11_st_call_call_st':  ('''    pt(j,kk) = pt(j,kk) + 1.5
    o(1) = f1(pt(j,kk))
    o(2) = f1(pt(j,kk)) + f1(pq(j,kk))
    pt(j,kk) = pt(j,kk) + 0.25
    o(3) = pt(j,kk)
''', 'S1; two calls f(X); S2'),
  'A12_st_call_st_varidx':('''    kp = k2
    pt(j,kp) = pt(j,kp) + 1.5
    o(1) = f1(pt(j,kk))
    pt(j,kk) = pt(j,kk) + 0.25
    o(2) = pt(j,kk)
''', 'S1 to pt(j,kp) (kp==kk at run time); call f(pt(j,kk)); S2 to pt(j,kk)'),
  'A13_st_call_st_diffarr':('''    pq(j,kk) = pq(j,kk) + 1.5
    o(1) = f1(pt(j,kk))
    pq(j,kk) = pq(j,kk) + 0.25
    o(2) = pq(j,kk)
''', 'control: S1/S2 to pq, call reads pt'),
  'H05_local_arr_whole_reuse': ('''    a4(1) = pt(j,1); a4(2) = pt(j,2); a4(3) = pt(j,3); a4(4) = pt(j,4)
    a4(2) = a4(2) + 1.5
    o(1) = fsum4(a4)
    a4(2) = a4(2) + 0.25
    o(2) = fsum4(a4)
    o(3) = a4(2)
''', 'local array: S1 a4(2); call fsum4(a4); S2 a4(2); call fsum4(a4)'),
  'C14_dummy_arr_whole_reuse': ('''    pt(j,kk) = pt(j,kk) + 1.5
    o(1) = fa(pt, n, nk, j, kk)
    pt(j,kk) = pt(j,kk) + 0.25
    o(2) = fa(pt, n, nk, j, kk)
    o(3) = pt(j,kk)
''', 'dummy array: S1; call fa(pt); S2; call fa(pt)'),
  'A14_st_call_read_stconst': ('''    pt(j,kk) = pt(j,kk) + 1.5
    o(1) = f1(pt(j,kk))
    o(2) = pt(j,kk)
    pt(j,kk) = 250.
    o(3) = pt(j,kk)
''', 'S1; call f(X); read X; S2 const'),
  'A15_call_in_S2_rhs':   ('''    pt(j,kk) = pt(j,kk) + f1(pt(j,kk))*0.25
    pt(j,kk) = pt(j,kk) + f1(pt(j,kk))*0.25
    o(1) = pt(j,kk)
''', 'X = X + f(X)*c twice back to back (call only inside S2)'),
  'A16_S1_plain_S2_call': ('''    pt(j,kk) = pt(j,kk) + 1.5
    pt(j,kk) = pt(j,kk) + f1(pt(j,kk))*0.25
    o(1) = pt(j,kk)
''', 'S1 X=X+c; S2 X = X + f(X)*c'),
  'A17_S1_call_S2_otherform': ('''    pt(j,kk) = pt(j,kk) + 1.5
    o(1) = f1(pt(j,kk))
    pt(j,kk) = max(pt(j,kk), o(1))
    o(2) = pt(j,kk)
''', 'S1; call; S2 = max(X, y)'),
  'A18_st_if_call_st':    ('''    pt(j,kk) = pt(j,kk) + 1.5
    if (pq(j,kk) > 1.) pq(j,kk) = 0.
    o(1) = f1(pt(j,kk))
    pt(j,kk) = pt(j,kk) + 0.25
    o(2) = pt(j,kk)
''', 'S1; unrelated IF statement; call f(X); S2'),
  'A19_st_call_st_in_ifblk': ('''    if (pq(j,kk) < 1.) then
      pt(j,kk) = pt(j,kk) + 1.5
      o(1) = f1(pt(j,kk))
      pt(j,kk) = pt(j,kk) + 0.25
    end if
    o(2) = pt(j,kk)
''', 'S1; call; S2 all inside one IF block'),
  'A20_st_call_iflocal_st': ('''    pt(j,kk) = pt(j,kk) + 1.5
    o(1) = f1(pt(j,kk))
    x = o(1)
    if (abs(x) < 1.e-20) x = 0.
    pt(j,kk) = pt(j,kk) + 0.25*x
    o(2) = pt(j,kk)
''', 'S1; call f(X); one-line IF on a local scalar; S2 (cuadjtqn kcall=2 shape)'),
  'A21_cuadjtqn_k2':      ('''    o(1) = fe(pt(j,kk))
    x = (pq(j,kk) - o(1)*1.e-3)
    x = min(x, 0.)
    pt(j,kk) = pt(j,kk) + 1.e-3*fe(pt(j,kk))*x
    pq(j,kk) = pq(j,kk) - x
    o(2) = fe(pt(j,kk))
    o(3) = (pq(j,kk) - o(2)*1.e-3)
    if (abs(x) < 1.e-20) o(3) = min(o(3), 0.)
    pt(j,kk) = pt(j,kk) + 1.e-3*fe(pt(j,kk))*o(3)
    pq(j,kk) = pq(j,kk) - o(3)
    o(4) = pt(j,kk)
''', 'cuadjtqn kcall=2 clone (one-line IF between the 2nd foeewm and S2)'),
  'B01_subroutine':        ('''    call s1(pt(j,kk), o(1))
    pt(j,kk) = pt(j,kk) + 1.5
    call s1(pt(j,kk), o(2))
    pt(j,kk) = pt(j,kk) + 0.25
    o(3) = pt(j,kk)
''', 'subroutine s1(tt in, r out)'),
  'B02_value':             (base2('f1v'), 'VALUE dummy'),
  'B03_inout':             (base2('f1io'), 'intent(inout) dummy'),
  'B04_nointent':          (base2('f1n'), 'no intent'),
  'B05_pure':              (base2('f1p'), 'pure'),
  'B06_elemental':         (base2('f1e'), 'elemental'),
  'C01_local_scalar':      ('''    x = pt(j,kk)
''' + base2('f1', 'x') + '''    pt(j,kk) = x
''', 'local scalar variable as argument'),
  'C02_dummy_scalar':      (base2('f1', 'ts'), 'caller scalar dummy (actual = element) as argument'),
  'C03_local_array':       ('''    a4 = 0.; a4(2) = pt(j,kk)
''' + base2('f1', 'a4(2)'), 'local array element a4(2)'),
  'C04_expression':        ('''    o(1) = f1(pt(j,kk)+0.)
    pt(j,kk) = pt(j,kk) + 1.5
    o(2) = f1(pt(j,kk)+0.)
    pt(j,kk) = pt(j,kk) + 0.25
    o(3) = pt(j,kk)
''', 'expression argument f(pt+0.)'),
  'C05_paren':             ('''    o(1) = f1((pt(j,kk)))
    pt(j,kk) = pt(j,kk) + 1.5
    o(2) = f1((pt(j,kk)))
    pt(j,kk) = pt(j,kk) + 0.25
    o(3) = pt(j,kk)
''', 'parenthesised argument f((pt))'),
  'C06_runtime_alias_idx': ('''    o(1) = f1(pt(j,k2))
    pt(j,kk) = pt(j,kk) + 1.5
    o(2) = f1(pt(j,k2))
    pt(j,kk) = pt(j,kk) + 0.25
    o(3) = pt(j,kk)
''', 'argument pt(j,k2), store to pt(j,kk), k2==kk at run time'),
  'C07_copy_index':        ('''    kp = kk
    o(1) = f1(pt(j,kp))
    pt(j,kk) = pt(j,kk) + 1.5
    o(2) = f1(pt(j,kp))
    pt(j,kk) = pt(j,kk) + 0.25
    o(3) = pt(j,kk)
''', 'argument pt(j,kp) with kp=kk'),
  'C08_whole_array':       ('''    o(1) = fa(pt, n, nk, j, kk)
    pt(j,kk) = pt(j,kk) + 1.5
    o(2) = fa(pt, n, nk, j, kk)
    pt(j,kk) = pt(j,kk) + 0.25
    o(3) = pt(j,kk)
''', 'whole array passed, callee reads pt(j,kk)'),
  'C09_module_array_arg':  (base2('f1', 'gp(j,kk)'), 'module (pool) array element gp(j,kk) as argument'),
  'C10_module_array_glob': ('''    o(1) = fg(j, kk)
    gp(j,kk) = gp(j,kk) + 1.5
    o(2) = fg(j, kk)
    gp(j,kk) = gp(j,kk) + 0.25
    o(3) = gp(j,kk)
''', 'callee reads module array gp(j,kk) directly (no argument)'),
  'C11_alias_dummy':       ('''    o(1) = f1(pt(j,kk))
    pq(j,kk) = pq(j,kk) + 1.5
    o(2) = f1(pt(j,kk))
    pq(j,kk) = pq(j,kk) + 0.25
    o(3) = pq(j,kk)
''', 'update through pq (aliases pt only in D-alias driver; normally distinct)'),
  'C12_real8_local':       ('''    a8 = 0.d0; a8(2) = pt(j,kk)
    o(1) = real(f8(a8(2)))
    a8(2) = a8(2) + 1.5d0
    o(2) = real(f8(a8(2)))
    a8(2) = a8(2) + 0.25d0
    o(3) = real(a8(2))
''', 'real(8) local array element'),
  'C13_real8_scalar':      ('''    x8 = pt(j,kk)
    o(1) = real(f8(x8))
    x8 = x8 + 1.5d0
    o(2) = real(f8(x8))
    x8 = x8 + 0.25d0
    o(3) = real(x8)
''', 'real(8) local scalar'),
  'D01_loop_same_elem':    ('''    do it = 1, 3
      o(it) = f1(pt(j,kk))
      pt(j,kk) = pt(j,kk) + 1.5
    end do
    o(4) = pt(j,kk)
''', 'iteration loop: f(pt(j,kk)); pt(j,kk)=... (one store per iteration)'),
  'D02_loop_k':            ('''    do k = 1, nk
      pt(j,k) = pt(j,k) + 1.5
      o(1) = o(1) + f1(pt(j,k))
      pt(j,k) = pt(j,k) + 0.25
    end do
    o(2) = pt(j,kk)
''', 'loop over k: store, call on pt(j,k), store'),
  'D03_loop_same_elem_2st':('''    do it = 1, 3
      o(it) = f1(pt(j,kk))
      pt(j,kk) = pt(j,kk) + 1.5
      o(it+3) = f1(pt(j,kk))
      pt(j,kk) = pt(j,kk) + 0.25
    end do
    o(7) = pt(j,kk)
''', 'iteration loop with two stores per iteration'),
  'D07_loop_rt_same_elem': ('''    do it = 1, k2-2
      o(1) = o(1) + f1(pt(j,kk))
      pt(j,kk) = pt(j,kk) + 1.5
    end do
    o(2) = pt(j,kk)
''', 'runtime trip loop: call f(X); X=X+c (one store per iteration, loop-invariant X)'),
  'D08_loop_rt_rhs_call':  ('''    do it = 1, k2-2
      pt(j,kk) = pt(j,kk) + f1(pt(j,kk))*0.25
    end do
    o(1) = pt(j,kk)
''', 'runtime trip loop: X = X + f(X)*c'),
  'D09_loop_rt_inner_k':   ('''    do it = 1, k2-2
      do k = 1, nk
        o(1) = o(1) + f1(pt(j,k))
        pt(j,k) = pt(j,k) + 1.5
      end do
    end do
    o(2) = pt(j,kk)
''', 'runtime trip outer loop, inner k loop: call f(pt(j,k)); pt(j,k)=..'),
  'D04_loop_scalar':       ('''    x = pt(j,kk)
    do it = 1, 3
      o(it) = f1(x)
      x = x + 1.5
    end do
    o(4) = x
''', 'iteration loop on a local scalar'),
  'D05_branch':            ('''    o(1) = f1(pt(j,kk))
    pt(j,kk) = pt(j,kk) + 1.5
    o(2) = f1(pt(j,kk))
    if (o(2) > 0.) pt(j,kk) = pt(j,kk) + 0.25
    o(3) = pt(j,kk)
''', 'second store conditional'),
  'D06_stored_not_used':   ('''    x = f1(pt(j,kk))
    pt(j,kk) = pt(j,kk) + 1.5
    a4(1) = f1(pt(j,kk))
    pt(j,kk) = pt(j,kk) + 0.25
    o(1) = x; o(2) = a4(1); o(3) = pt(j,kk)
''', 'results stored to locals, used later'),
  'F01_store_callmod_store': ('''    pt(j,kk) = pt(j,kk) + 1.5
    call sinc(pt(j,kk))
    pt(j,kk) = pt(j,kk) + 0.25
    o(1) = pt(j,kk)
''', 'store; subroutine increments the element by reference; store'),
  'F02_read_callmod_read': ('''    o(1) = pt(j,kk)
    call sinc(pt(j,kk))
    o(2) = pt(j,kk)
''', 'read; subroutine increments the element; read (load forwarding)'),
  'F03_store_arrmod_store': ('''    pt(j,kk) = pt(j,kk) + 1.5
    call sarr(pt, n, nk, j, kk)
    pt(j,kk) = pt(j,kk) + 0.25
    o(1) = pt(j,kk)
''', 'store; subroutine modifies the element through the whole array; store'),
  'F04_store_globmod_store': ('''    gp(j,kk) = gp(j,kk) + 1.5
    call sglob(j, kk)
    gp(j,kk) = gp(j,kk) + 0.25
    o(1) = gp(j,kk)
''', 'store; subroutine modifies module array element; store'),
  'H01_local_arr_whole_2st': ('''    a4(1) = pt(j,1); a4(2) = pt(j,2); a4(3) = pt(j,3); a4(4) = pt(j,4)
    o(1) = fsum4(a4)
    a4(2) = a4(2) + 1.5
    o(2) = fsum4(a4)
    a4(2) = a4(2) + 0.25
    o(3) = a4(2)
''', 'local array passed whole; element stored twice around the call'),
  'H02_local_arr_whole_1st': ('''    a4(1) = pt(j,1); a4(2) = pt(j,2); a4(3) = pt(j,3); a4(4) = pt(j,4)
    o(1) = fsum4(a4)
''', 'local array filled once, passed whole'),
  'H03_local_arr_elem_1st': ('''    a4(2) = pt(j,kk)
    o(1) = f1(a4(2))
''', 'local array element stored once, passed by reference'),
  'H04_local_arr_elem_read': ('''    a4(2) = pt(j,kk)
    o(1) = f1(a4(2))
    o(2) = a4(2)
''', 'local array element stored once, passed, then read'),
  'F05_store_callmod_read': ('''    pt(j,kk) = pq(j,kk) + 240.
    call sinc(pt(j,kk))
    o(1) = pt(j,kk)*2.
''', 'S1; subroutine increments X; read X (KF-Eta tpmix2 shape)'),
  'F06_store_callmod_ifread': ('''    pt(j,kk) = pq(j,kk) + 240.
    call sinc(pt(j,kk))
    if (pt(j,kk) > 240.5) then
      o(1) = pt(j,kk)
    else
      o(2) = pt(j,kk)
    end if
''', 'S1; subroutine increments X; IF reads X'),
  'F07_kfeta_tpmix2': ('''    pt(j,kk) = pt(j,kk-1)
    pq(j,kk) = pq(j,kk-1)
    call sinc2(pt(j,kk), pq(j,kk))
    if (pt(j,kk) > 240.5) then
      pq(j,kk) = pq(j,kk) + pt(j,kk)*1.e-3
      call sinc(pt(j,kk))
    end if
    o(1) = pt(j,kk)*(1.+0.608*pq(j,kk))
    o(2) = pq(j,kk)
''', 'KF-Eta updraft shape: S1; call modifies X,Y; IF block with RMW and call; read'),
  'B07_statement_function': ('STMTFN', 'statement function sf(x) (WSM6 style)'),
  'E01_contained':         ('CONTAINED', 'internal (contained) function of the caller'),
  'E02_same_module':       ('SAMEMOD', 'module function in the caller module (same file)'),
  'E03_external_iface':    ('EXTERNAL', 'external function, interface block with !$acc routine seq'),
  'E04_fe_base2':          (base2('fe'), 'foeewm clone in base2 pattern'),
}

def case_src(name, body):
    extra_mod = ''
    extra_contains = ''
    if body == 'CONTAINED':
        body = base2('g1')
        extra_contains = '''  contains
    real function g1(tt)
    !$acc routine seq
      real, intent(in) :: tt
      g1 = tt*0.5 + 1.0
    end function g1
'''
    elif body == 'SAMEMOD':
        body = base2('h1')
        extra_mod = '''  real function h1(tt)
  !$acc routine seq
    real, intent(in) :: tt
    h1 = tt*0.5 + 1.0
  end function h1
'''
    elif body == 'STMTFN':
        body = base2('sf')
    elif body == 'EXTERNAL':
        body = base2('x1')
    src = HDR.replace('contains\n', 'contains\n' + extra_mod, 1)
    if name.startswith('B07'):
        src = src.replace('    o = 0.\n', '    real :: sf, xx\n    sf(xx) = xx*0.5 + 1.0\n    o = 0.\n')
    if name.startswith('E03'):
        src = src.replace('    integer :: it, k, kp\n', '''    integer :: it, k, kp
    interface
      real function x1(tt)
      !$acc routine seq
        real, intent(in) :: tt
      end function x1
    end interface
''')
    src += body + extra_contains + TAIL
    src += DRIVER.replace('CASENAME', "'" + name + "'")
    if name.startswith('E03'):
        src += '''
real function x1(tt)
!$acc routine seq
  real, intent(in) :: tt
  x1 = tt*0.5 + 1.0
end function x1
'''
    return src

def main():
    out = os.path.join(ROOT, 'cases')
    os.makedirs(out, exist_ok=True)
    with open(os.path.join(out, 'fm.f90'), 'w') as f:
        f.write(FM)
    with open(os.path.join(out, 'CASES.txt'), 'w') as idx:
        for name, (body, desc) in CASES.items():
            with open(os.path.join(out, name + '.f90'), 'w') as f:
                f.write(case_src(name, body))
            idx.write(f'{name}\t{desc}\n')
    # D-alias driver: same as C11 but the driver passes ptd twice (pt and pq alias)
    src = case_src('C11b_alias_dummy_aliased', CASES['C11_alias_dummy'][0])
    src = src.replace('call adj(n, nk, 5, 5, ptd, pqd, ptd(jl,5), jl, rd(:,jl))',
                      'call adj(n, nk, 5, 5, ptd, ptd, ptd(jl,5), jl, rd(:,jl))')
    src = src.replace('call adj(n, nk, 5, 5, pt, pq, pt(jl,5), jl, r(:,jl))',
                      'call adj(n, nk, 5, 5, pt, pt, pt(jl,5), jl, r(:,jl))')
    with open(os.path.join(out, 'C11b_alias_dummy_aliased.f90'), 'w') as f:
        f.write(src)
    with open(os.path.join(out, 'CASES.txt'), 'a') as idx:
        idx.write('C11b_alias_dummy_aliased\tpt and pq are the same actual array (non-conforming aliasing)\n')

    import shutil
    shutil.copy(os.path.join(ROOT, 'tools', 'G01_kernel_body.f90'), os.path.join(out, 'G01_kernel_body.f90'))
    with open(os.path.join(out, 'CASES.txt'), 'a') as idx:
        idx.write('G01_kernel_body\tpattern A01 (o1-o3) and local array element (o4) directly in a parallel loop body\n')

if __name__ == '__main__':
    main()
