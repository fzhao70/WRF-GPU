import sys, re
src, dst = sys.argv[1:]
t = open(src).read()
def rep(old, new, count=1, where=None):
    global t
    n = t.count(old)
    assert n == count, (old[:90], n)
    t = t.replace(old, new)
DECL = "      integer(kind=im), intent(in) :: lay_lo, lay_hi  ! PHASE 18 R-SW step 4c: layer range this call computes\n"
UPD_U = "         if (jp(lay-1) .lt. layreffr .and. jp(lay) .ge. layreffr) &\n            laysolfr = lay\n"
UPD_L = "         if (jp(lay) .lt. layreffr .and. jp(lay+1) .ge. layreffr) &\n            laysolfr = min(lay+1,laytrop)\n"
LO, HI = "      do lay = 1, laytrop\n", "      do lay = laytrop+1, nlayers\n"
LO_N, HI_N = "      do lay = lay_lo, min(laytrop, lay_hi)\n", "      do lay = max(laytrop+1, lay_lo), lay_hi\n"
PRE = ("! PHASE 18 R-SW 4c: laysolfr is a running scan over the layers. Every earlier sfluxzen write is\n"
       "! overwritten by the one at its FINAL value, so the scan runs first over the full original range\n"
       "! (same statement) and only the thread at that layer writes sfluxzen.\n")

def sub_bounds(name):
    m = re.search(r"\n(      subroutine " + name + r"\(.*?\n      +end subroutine " + name + r"\n)", t, re.S)
    assert m, name
    return m.start(1), m.end(1)

def edit_routine(name, first_old, first_new, fn):
    global t
    s, e = sub_bounds(name)
    r = t[s:e]
    assert r.count(first_old) == 1, (name, first_old)
    r = r.replace(first_old, first_new, 1)
    d = re.search(r"      integer\(kind=im\), intent\(in\) *:: nlayers[^\n]*\n", r)
    assert d, name
    r = r[:d.end()] + DECL + r[d.end():]
    r = fn(name, r)
    t = t[:s] + r + t[e:]

# ---- 14 band routines
def band(name, r):
    assert r.count(LO) == 1 and r.count(HI) == 1, name
    if UPD_U in r:
        assert r.count(HI + UPD_U) == 1, name
        r = r.replace(HI + UPD_U, PRE + HI + UPD_U + "      enddo\n" + HI_N)
        r = r.replace(LO, LO_N)
        kind = 'U'
    elif UPD_L in r:
        assert r.count(LO + UPD_L) == 1, name
        r = r.replace(LO + UPD_L, PRE + LO + UPD_L + "      enddo\n" + LO_N)
        r = r.replace(HI, HI_N)
        kind = 'L'
    else:
        r = r.replace(LO, LO_N).replace(HI, HI_N)
        kind = '-'
    assert r.count('laysolfr = lay\n') + r.count('laysolfr = min(lay+1,laytrop)\n') <= 1, name
    print(name, kind)
    return r
for b in range(16, 30):
    n = 'taumol%d' % b
    edit_routine(n, n + '(nlayers, laytrop,', n + '(nlayers, lay_lo, lay_hi, laytrop,', band)

# ---- taumol_sw
def tsw(name, r):
    assert r.count("      sfluxzen(:) = 0.0\n") == 1
    r = r.replace("      sfluxzen(:) = 0.0\n",
        "! PHASE 18 R-SW 4c: zeroed here only for a whole-column call; the per-layer path zeroes it in\n"
        "! its per-column kernel first (each band's sfluxzen is written by ONE layer thread).\n"
        "      if (lay_lo .eq. 1 .and. lay_hi .eq. nlayers) sfluxzen(:) = 0.0\n")
    n = len(re.findall(r"      call taumol\d\d\(nlayers, laytrop,", r))
    assert n == 14, n
    r = re.sub(r"(      call taumol\d\d\()nlayers, laytrop,", r"\1nlayers, lay_lo, lay_hi, laytrop,", r)
    return r
edit_routine('taumol_sw', 'taumol_sw(nlayers, &', 'taumol_sw(nlayers, lay_lo, lay_hi, &', tsw)
rep("      call taumol_sw(klev, &\n", "      call taumol_sw(klev, 1, klev, &\n")   # spcvmc_sw's own (chem path) call

# ---- setcoef_sw, cldprmc_sw
def loops(k):
    def f(name, r):
        assert r.count("      do lay = 1, nlayers\n") == k, (name, r.count("      do lay = 1, nlayers\n"))
        return r.replace("      do lay = 1, nlayers\n", "      do lay = lay_lo, lay_hi\n")
    return f
edit_routine('setcoef_sw', 'setcoef_sw(nlayers, pavel,', 'setcoef_sw(nlayers, lay_lo, lay_hi, pavel,', loops(1))
edit_routine('cldprmc_sw', 'cldprmc_sw(nlayers, inflag,', 'cldprmc_sw(nlayers, lay_lo, lay_hi, inflag,', loops(2))

# ---- driver S1 -> KA / KB / KC
h0 = t.index("! SW_MAP: each vector lane owns one logical column and its existing pool slot.")
h1 = t.index("!  ^^ end of SW kernel S1 (optics).")
h1 = t.index("\n\n", h1) + 1
S1 = t[h0:h1]
def grab(a, b):
    i = S1.index(a); j = S1.index(b, i) + len(b); return S1[i:j]
cm = grab("         call cldprmc_sw(nlayers, ", "cldprmc_ierr, iplon)\n")
sc = grab("         call setcoef_sw(nlayers, ", "sr_indfor(:,iplon))\n")
tm = grab("         call taumol_sw(nlayers, &", "sp_ztaur(:,:,iplon))\n")
alb = grab("! Surface albedo\n", "         enddo\n\n\n! Clouds")[:-len("\n\n! Clouds")]
cl0 = grab("         if (icld.eq.0) then\n", "sr_zomgcmc(:,:,iplon) = 1._rb\n")
cl1 = grab("            do i=1,nlayers\n               do ig=1,ngptsw\n", "               enddo\n            enddo\n")
ae0 = grab("         if (iaer.eq.0) then\n", "sr_zomga(:,:,iplon) = 1._rb\n")
ae6 = grab("            do ib = 1, nbndsw\n               do i = 1, nlayers\n                  sr_ztaua(i,ib,iplon) = 0._rb\n", "               enddo\n            enddo\n")
ae10 = grab("            do ib = 1 ,nbndsw\n               do i = 1 ,nlayers\n", "               enddo\n            enddo\n")
zf = grab("         do i=1,nlayers+1\n            sr_zbbcu(i,iplon) = 0._rb\n", "         enddo\n")
def to_layer(block, inner_open, inner_close):
    # drop the `do i` loop over layers; i -> lay_c
    b = block.replace(inner_open, "", 1)
    assert b.endswith(inner_close), block[-80:]
    b = b[:-len(inner_close)] + inner_close.split('\n', 1)[1]
    b = re.sub(r'\(i,', '(lay_c,', b); b = re.sub(r',i,', ',lay_c,', b)
    assert not re.search(r'\bi\b', b.replace('iplon', '')), b
    return b
cl1_l = to_layer(cl1, "            do i=1,nlayers\n", "               enddo\n            enddo\n")
ae6_l = ae6.replace("               do i = 1, nlayers\n", "", 1)
assert ae6_l.endswith("               enddo\n            enddo\n")
ae6_l = ae6_l[:-len("               enddo\n            enddo\n")] + "            enddo\n"
ae6_l = re.sub(r'\(i,', '(lay_c,', ae6_l); ae6_l = re.sub(r',i,', ',lay_c,', ae6_l)
ae10_l = ae10.replace("               do i = 1 ,nlayers\n", "", 1)
ae10_l = ae10_l[:-len("               enddo\n            enddo\n")] + "            enddo\n"
ae10_l = re.sub(r'\(i,', '(lay_c,', ae10_l); ae10_l = re.sub(r',i,', ',lay_c,', ae10_l)
for b in (ae6_l, ae10_l):
    assert not re.search(r'\(i\b|,i\)|,i,', b), b
cm_l = cm.replace("call cldprmc_sw(nlayers, ", "call cldprmc_sw(nlayers, lay_c, lay_c, ", 1)
sc_l = sc.replace("call setcoef_sw(nlayers, ", "call setcoef_sw(nlayers, lay_c, lay_c, ", 1).replace(
       "laytrop, layswtch, laylow,", "laytrop_d, layswtch_d, laylow_d,")
assert "laytrop_d" in sc_l
tm_l = tm.replace("call taumol_sw(nlayers, &", "call taumol_sw(nlayers, lay_c, lay_c, &", 1).replace(
       "                        laytrop, sr_jp", "                        sr_laytrop(iplon), sr_jp")
assert "sr_laytrop(iplon)" in tm_l
new = f"""! PHASE 18 R-SW step 4c: the SW optics over (column x layer), as LW step 3.
! cldprmc_sw, setcoef_sw and taumol_sw (and its 14 band routines) take a layer range [lay_lo, lay_hi]
! and each thread does one layer with unchanged arithmetic. Column-wide quantities:
!  * laytrop: count of layers setcoef_sw puts in the lower atmosphere (plog > 4.56), counted in KB
!    from setcoef_sw's own branch marker (indfor = 3 exactly on the upper branch); laylow is the
!    lower-branch count with plog >= 6.62 (same log(pavel)); layswtch is always 0. taumol_sw and
!    spcvmc_sw read only laytrop.
!  * laysolfr inside each band routine: see the note there (pre-scan, one writer per band).
!  * sfluxzen is zeroed in KB, before KC, instead of inside taumol_sw.
! Per-layer staging (cloud transpose, aerosol iaer=6/10) moves into KA; per-column staging
! (albedo, the icld=0 / iaer=0 whole-array fills, flux zeroing) into KB.
!   KA (col x lay): cldprmc_sw + setcoef_sw + per-layer staging.  KB (col).  KC (col x lay): taumol_sw.
! Error path: ierr is the max code over a column's layers, not the first hit.
!$acc parallel loop gang vector collapse(2) vector_length(128) &
!$acc   private(cldprmc_ierr, laytrop_d, layswtch_d, laylow_d, ib, ig, ia) reduction(max:ierr)
      do iplon = 1, ncol
         do lay_c = 1, nlayers
{cm_l}         if (cldprmc_ierr .ne. 0) then
            ierr = max(ierr, cldprmc_ierr)
            cycle
         endif
{sc_l}         if (icld.ge.1) then
{cl1_l}         endif
         if (iaer.eq.6) then
{ae6_l}         elseif (iaer.eq.10) then
{ae10_l}         endif
         enddo
      enddo
!  ^^ end of SW kernel KA.

      if (ierr .eq. 0) then
!$acc parallel loop gang vector private(ib, ig, i, lay_c, plog_c)
      do iplon = 1, ncol
         sr_laytrop(iplon) = 0
         sr_layswtch(iplon) = 0
         sr_laylow(iplon) = 0
!$acc loop seq
         do lay_c = 1, nlayers
            if (sr_indfor(lay_c,iplon) .ne. 3) then
               sr_laytrop(iplon) = sr_laytrop(iplon) + 1
               plog_c = log(sr_pavel(lay_c,iplon))
               if (plog_c .ge. 6.62_rb) sr_laylow(iplon) = sr_laylow(iplon) + 1
            endif
         enddo
{alb}
{cl0}         endif
{ae0}         endif
{zf}         do ig = 1, ngptsw
            sp_zsflxzen(ig,iplon) = 0.0
         enddo
      enddo
!  ^^ end of SW kernel KB.

!$acc parallel loop gang vector collapse(2) vector_length(128)
      do iplon = 1, ncol
         do lay_c = 1, nlayers
{tm_l}         enddo
      enddo
!  ^^ end of SW kernel KC (taumol_sw).
      endif

"""
t = t[:h0] + new + t[h1:]
rep("      integer(kind=im) :: icpr                ! cldprop/cldprmc use flag\n",
    "      integer(kind=im) :: icpr                ! cldprop/cldprmc use flag\n"
    "      integer(kind=im) :: lay_c, laytrop_d, layswtch_d, laylow_d   ! PHASE 18 R-SW 4c\n"
    "      real(kind=rb) :: plog_c                                      ! PHASE 18 R-SW 4c\n")
open(dst, 'w').write(t)
print('ok')
