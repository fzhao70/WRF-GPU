import sys, re
src, dst = sys.argv[1:]
L = open(src).read().split('\n')
t = '\n'.join(L)

def sub_range(name, start_pat):
    """(start, end) line indices of subroutine `name`"""
    s = next(i for i,l in enumerate(L) if re.match(r'\s+subroutine '+name+r'\(', l))
    e = next(i for i in range(s, len(L)) if re.match(r'\s+end subroutine '+name+r'\s*$', L[i]))
    return s, e

DECL = "      integer(kind=im), intent(in) :: lay_lo, lay_hi  ! PHASE 18 R-LW step 3: layer range this call computes"

def add_args_and_decl(name, first_arg_old, first_arg_new):
    s, e = sub_range(name, None)
    assert first_arg_old in L[s], (name, L[s])
    L[s] = L[s].replace(first_arg_old, first_arg_new, 1)
    d = next(i for i in range(s, e) if re.match(r'\s+integer\(kind=im\), intent\(in\) :: nlayers\b', L[i]))
    L.insert(d+1, DECL)

# ---- taugb1..16: args, decl, two loops each
for n in range(1, 17):
    name = 'taugb%d' % n
    add_args_and_decl(name, name+'(nlayers, ', name+'(nlayers, lay_lo, lay_hi, ')
    s, e = sub_range(name, None)
    lo = [i for i in range(s, e) if re.match(r'\s+do lay = 1, laytrop\s*$', L[i])]
    hi = [i for i in range(s, e) if re.match(r'\s+do lay = laytrop\+1, nlayers\s*$', L[i])]
    assert len(lo) == 1 and len(hi) == 1, (name, lo, hi)
    L[lo[0]] = L[lo[0]].replace('do lay = 1, laytrop', 'do lay = lay_lo, min(laytrop, lay_hi)')
    L[hi[0]] = L[hi[0]].replace('do lay = laytrop+1, nlayers', 'do lay = max(laytrop+1, lay_lo), lay_hi')
    # no other layer loops
    assert not [i for i in range(s, e) if re.match(r'\s+do lay\b', L[i]) and i not in (lo[0], hi[0])], name

# ---- taumol: args, decl, pass-through in the 16 calls
add_args_and_decl('taumol', 'taumol(nlayers, pavel,', 'taumol(nlayers, lay_lo, lay_hi, pavel,')
s, e = sub_range('taumol', None)
ncall = 0
for i in range(s, e):
    m = re.match(r'(\s+call taugb\d+\()nlayers, ', L[i])
    if m:
        L[i] = L[i].replace(m.group(0), m.group(1) + 'nlayers, lay_lo, lay_hi, ', 1); ncall += 1
assert ncall == 16, ncall

# ---- setcoef: args, decl, the layer loop
add_args_and_decl('setcoef', 'setcoef(nlayers, istart,', 'setcoef(nlayers, lay_lo, lay_hi, istart,')
s, e = sub_range('setcoef', None)
lp = [i for i in range(s, e) if re.match(r'\s+do lay = 1, nlayers\s*$', L[i])]
assert len(lp) == 1, lp
L[lp[0]] = L[lp[0]].replace('do lay = 1, nlayers', 'do lay = lay_lo, lay_hi')

# ---- cldprmc: args, decl, layer loop, per-slot scratch -> scalars
add_args_and_decl('cldprmc', 'cldprmc(nlayers, inflag,', 'cldprmc(nlayers, lay_lo, lay_hi, inflag,')
s, e = sub_range('cldprmc', None)
lp = [i for i in range(s, e) if re.match(r'\s+do lay = 1, nlayers\s*$', L[i])]
assert len(lp) == 1, lp
L[lp[0]] = L[lp[0]].replace('do lay = 1, nlayers', 'do lay = lay_lo, lay_hi')
nrep = 0
for i in range(s, e):
    if L[i].lstrip().startswith('!'): continue
    for a in ('c_abscoice', 'c_abscoliq', 'c_abscosno'):
        if a + '(ig,islot)' in L[i]:
            nrep += L[i].count(a + '(ig,islot)')
            L[i] = L[i].replace(a + '(ig,islot)', a[2:] + '_l')
assert nrep > 0
d = next(i for i in range(s, e) if re.match(r'\s+real\(kind=rb\) :: cwp\b', L[i]))
L.insert(d, "! PHASE 18 R-LW step 3: were c_absco*(ig,islot) in the slot pool; (column x layer) threads share a\n"
            "! slot, so each value (written and read within one (ig,lay) iteration) is now a scalar.\n"
            "      real(kind=rb) :: abscoice_l, abscoliq_l, abscosno_l")
print('cldprmc scratch refs replaced:', nrep)

t = '\n'.join(L)
def rep(old, new):
    global t
    assert t.count(old) == 1, (old[:70], t.count(old))
    t = t.replace(old, new)

# ---- per-column laytrop pool
rep("      integer(kind=im), allocatable, save :: s_inflag(:), s_iceflag(:), s_liqflag(:)\n!$acc declare create(s_tbound, s_pwvcm, s_inflag, s_iceflag, s_liqflag)\n",
    "      integer(kind=im), allocatable, save :: s_inflag(:), s_iceflag(:), s_liqflag(:)\n!$acc declare create(s_tbound, s_pwvcm, s_inflag, s_iceflag, s_liqflag)\n"
    "      integer(kind=im), allocatable, save :: s_laytrop(:)   ! PHASE 18 R-LW step 3: per-column tropopause index\n"
    "!$acc declare create(s_laytrop)\n")
rep("         deallocate(s_tbound, s_pwvcm, s_inflag, s_iceflag, s_liqflag)\n",
    "         deallocate(s_tbound, s_pwvcm, s_inflag, s_iceflag, s_liqflag, s_laytrop)\n")
rep("      allocate(s_tbound(nslot), s_pwvcm(nslot))\n",
    "      allocate(s_tbound(nslot), s_pwvcm(nslot))\n      allocate(s_laytrop(nslot))\n")

# ---- driver locals
rep("      integer(kind=im) :: cldprmc_ierr        ! PHASE RRTMG: cldprmc abort code (0 = ok)\n",
    "      integer(kind=im) :: cldprmc_ierr        ! PHASE RRTMG: cldprmc abort code (0 = ok)\n"
    "      integer(kind=im) :: lay3, laytrop_d, ncbands_d   ! PHASE 18 R-LW step 3: (column x layer) kernels\n")

# ---- driver kernel 1 -> KA / KB / KC
i0 = t.index("!$acc parallel loop gang num_gangs(ncol) vector_length(1) &\n!$acc   reduction(max:ierr)\n      do iplon = 1, ncol\n")
i1 = t.index("      if (ierr .eq. 0) then\n#if (WRF_CHEM == 1)\n")
old = t[i0:i1]
cm = re.search(r"         call cldprmc\(nlayers, (.*?)cldprmc_ierr, iplon\)\n", old, re.S).group(1)
sc = re.search(r"         call setcoef\(nlayers, (.*?s_indminor\(:,iplon\)\))\n", old, re.S).group(1)
tm = re.search(r"         call taumol\(nlayers, (.*?s_taug\(:,:,iplon\)\))\n", old, re.S).group(1)
assert cm.count('ncbands,') == 1 and sc.count('laytrop,') == 1 and tm.count('laytrop,') == 1
cm = cm.replace('ncbands,', 'ncbands_d,')
sc = sc.replace('laytrop,', 'laytrop_d,')
tm = tm.replace('laytrop,', 's_laytrop(iplon),')
taut = re.search(r"(! Combine gaseous and aerosol optical depths, if aerosol active\n.*?\n         endif\n)", old, re.S).group(1)
assert taut.count('do k = 1, nlayers') == 2
taut = taut.replace('do k = 1, nlayers\n               do ig', 'do ig').replace(
    '               enddo\n            enddo\n', '               enddo\n')
taut = taut.replace('s_taut(k,ig,iplon)', 's_taut(lay3,ig,iplon)').replace('s_taug(k,ig,iplon)', 's_taug(lay3,ig,iplon)').replace('s_taua(k,ngb(ig),iplon)', 's_taua(lay3,ngb(ig),iplon)')
assert '(k,' not in taut, taut
new = f"""! PHASE 18 R-LW step 3: the optics kernel over (column x layer), RRTMG-fast `taugb*g` style.
! Was one thread per column (num_gangs(ncol) vector_length(1)) running cldprmc, setcoef, taumol and
! the taut combine for all layers. Each stage computes every (layer, g-point) value from that
! layer's inputs only, so the stages now take a layer range [lay_lo, lay_hi] and each thread does
! one layer with unchanged arithmetic. The one column-wide quantity is laytrop, the count of
! layers setcoef puts in the lower atmosphere; KB counts it from setcoef's own branch marker
! (indfor = 3 exactly on the upper branch) instead of re-deriving it.
!   KA (col x lay): cldprmc + setcoef.  KB (col): laytrop.  KC (col x lay): taumol + taut.
! Error path: cldprmc's first-failing-element order is gone; ierr becomes the max code over the
! column's layers. Any nonzero code still aborts on the host before an output is read.
!$acc parallel loop gang vector collapse(2) vector_length(128) &
!$acc   private(ncbands_d, laytrop_d, cldprmc_ierr) reduction(max:ierr)
      do iplon = 1, ncol
         do lay3 = 1, nlayers
         call cldprmc(nlayers, lay3, lay3, {cm}cldprmc_ierr, iplon)
         ierr = max(ierr, cldprmc_ierr)
         call setcoef(nlayers, lay3, lay3, {sc}
         enddo
      enddo
!  ^^ end of DEVICE kernel KA (cldprmc + setcoef).

      if (ierr .eq. 0) then
!$acc parallel loop gang vector
      do iplon = 1, ncol
         s_laytrop(iplon) = 0
!$acc loop seq
         do lay3 = 1, nlayers
            if (s_indfor(lay3,iplon) .ne. 3) s_laytrop(iplon) = s_laytrop(iplon) + 1
         enddo
      enddo
!  ^^ end of DEVICE kernel KB (laytrop).

!$acc parallel loop gang vector collapse(2) vector_length(128) private(ig)
      do iplon = 1, ncol
         do lay3 = 1, nlayers
         call taumol(nlayers, lay3, lay3, {tm}

{taut}         enddo
      enddo
!  ^^ end of DEVICE kernel KC (taumol + taut).
      endif

"""
t = t[:i0] + new + t[i1:]
open(dst, 'w').write(t)
print('ok')
