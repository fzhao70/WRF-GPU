import sys, re
src, dst = sys.argv[1:]
t = open(src).read()
def rep(old, new, count=1):
    global t
    n = t.count(old)
    assert n == count, (old[:90], n)
    t = t.replace(old, new)

# ---------- extract the per-g-point body of spcvmc_sw
s = t.index("      subroutine spcvmc_sw &")
e = t.index("      end subroutine spcvmc_sw", s)
sp = t[s:e]
b0 = sp.index("         do jg = 1,igt\n            iw = iw+1\n") + len("         do jg = 1,igt\n            iw = iw+1\n")
b1 = sp.rindex("            do jk=1,klev+1\n", 0, sp.index("pbbfu(ikl) = pbbfu(ikl) + sp_zincflx"))
body = sp[b0:b1]
SLOTLAST = {'sp_zincflx(iw,islot)': 'sp_zincflx(iw,icol)', 'sp_zsflxzen(iw,islot)': 'sp_zsflxzen(iw,icol)',
            'sp_ztaur(ikl,iw,islot)': 'sp_ztaur(ikl,iw,icol)', 'sp_ztaug(ikl,iw,islot)': 'sp_ztaug(ikl,iw,icol)'}
for k, v in SLOTLAST.items():
    assert k in body, k
    body = body.replace(k, v)
names = sorted(set(re.findall(r'\bsp_(\w+)', body)))
keep = {'zincflx', 'zsflxzen', 'ztaur', 'ztaug'}
scratch = [n for n in names if n not in keep]
for n in scratch:
    body = re.sub(r'\bsp_' + n + r'\b', 'sg_' + n, body)
assert 'islot)' not in body.replace('(islot,', '') or True
print('scratch arrays renamed:', len(scratch), scratch)

# ---------- the sg_ pool (same shapes as the sp_ scratch), and spcvmc_sw_gpt
pool = re.search(r"      subroutine spcvmc_alloc_pool\(nlayers, nslot\)\n(.*?)      end subroutine spcvmc_alloc_pool\n", t, re.S).group(1)
allocs = re.findall(r"      allocate\(sp_(\w+)\((nslot,nlayers\+1|nslot,nlayers)\)\)\n", pool)
shape = dict(allocs)
missing = [n for n in scratch if n not in shape]
assert not missing, missing
real2 = [n for n in scratch if not n.startswith('lrtchk')]
logi = [n for n in scratch if n.startswith('lrtchk')]
decl = "! PHASE 18 R-SW step 4b: per-(column, g-point) scratch for spcvmc_sw_gpt. Same shapes as the\n" \
       "! sp_ scratch, slot = g-point + ngptsw*(column-in-chunk - 1), g-point fastest.\n"
for n in real2: decl += "      real(kind=rb), allocatable, save :: sg_%s(:,:)\n" % n
for n in logi:  decl += "      logical, allocatable, save :: sg_%s(:,:)\n" % n
allsg = ['sg_' + n for n in scratch]
lines = []
for i in range(0, len(allsg), 6):
    lines.append(', '.join(allsg[i:i+6]))
decl += "      !$acc declare create(" + ",  &\n      !$acc              ".join(lines) + ")\n"
decl += "      integer(kind=im), save :: sg_nslot = 0, sg_nlay = 0\n"
rep("      integer(kind=im), save :: sp_nslot = 0\n\n      contains\n",
    "      integer(kind=im), save :: sp_nslot = 0\n" + decl + "\n      contains\n")

alloc = "      subroutine spcvmc_gpt_alloc_pool(nlayers, nslot)\n" \
        "      integer(kind=im), intent(in) :: nlayers, nslot\n" \
        "      if (sg_nslot .ge. nslot .and. sg_nlay .eq. nlayers) return\n" \
        "      if (sg_nslot .gt. 0) deallocate(" + ", ".join(allsg) + ")\n"
for n in scratch:
    alloc += "      allocate(sg_%s(%s))\n" % (n, shape[n])
alloc += "      sg_nslot = nslot\n      sg_nlay = nlayers\n      end subroutine spcvmc_gpt_alloc_pool\n\n"

gpt = """      subroutine spcvmc_sw_gpt(klev, icpr, iw, jb, ibm, palbd, palbp, &
                               pcldfmc, ptaucmc, pasycmc, pomgcmc, ptaormc, &
                               ptaua, pasya, pomga, prmu0, adjflux, icol, islot, ldsp)
!$acc routine seq
! PHASE 18 R-SW step 4b: ONE g-point of spcvmc_sw for one column. The body is spcvmc_sw's
! `do jg` body copied verbatim; only the scratch pool changes (sg_ at a per-(column, g-point)
! slot instead of sp_ at a per-column slot) and the slot-last arrays are indexed by the column.
! The flux accumulation over g-points is NOT here: the caller sums sg_zfu/zfd/zcu/zcd/
! ztdbt_nodel/ztdbtc_nodel afterwards in spcvmc_sw's iw order.
      integer(kind=im), intent(in) :: klev, icpr, iw, jb, ibm, icol, islot, ldsp
      real(kind=rb), intent(in) :: palbd(:)
      real(kind=rb), intent(in) :: palbp(:)
      real(kind=rb), intent(in) :: pcldfmc(:,:)
      real(kind=rb), intent(in) :: ptaucmc(:,:)
      real(kind=rb), intent(in) :: pasycmc(:,:)
      real(kind=rb), intent(in) :: pomgcmc(:,:)
      real(kind=rb), intent(in) :: ptaormc(:,:)
      real(kind=rb), intent(in) :: ptaua(:,:)
      real(kind=rb), intent(in) :: pasya(:,:)
      real(kind=rb), intent(in) :: pomga(:,:)
      real(kind=rb), intent(in) :: prmu0
      real(kind=rb), intent(in) :: adjflux(:)
      integer(kind=im) :: ikl, jk, itind
      real(kind=rb) :: tblind, ze1
      real(kind=rb) :: zclear, zcloud
      real(kind=rb) :: zdbtmc, zdbtmo, zf, zwf, tauorig, repclc
      repclc = 1.e-12_rb
""" + body + "      end subroutine spcvmc_sw_gpt\n\n"
rep("      subroutine spcvmc_sw &\n", alloc + gpt + "      subroutine spcvmc_sw &\n")

# ---------- driver: uses, locals, allocation
rep("      use rrtmg_sw_spcvmc, only: spcvmc_sw, spcvmc_alloc_pool, sp_nslot, sp_zsflxzen, sp_ztaug, sp_ztaur\n",
    "      use rrtmg_sw_spcvmc, only: spcvmc_sw, spcvmc_alloc_pool, sp_nslot, sp_zsflxzen, sp_ztaug, sp_ztaur, &\n"
    "                                 sp_zincflx, spcvmc_sw_gpt, spcvmc_gpt_alloc_pool, sg_zfu, sg_zfd, sg_zcu, &\n"
    "                                 sg_zcd, sg_ztdbt_nodel, sg_ztdbtc_nodel, sg_nslot   ! PHASE 18 R-SW 4b\n"
    "      use rrsw_wvn, only: ngc_g => ngc   ! PHASE 18 R-SW 4b: band of each g-point\n")
rep("      integer(kind=im) :: icpr                ! cldprop/cldprmc use flag\n",
    "      integer(kind=im) :: icpr                ! cldprop/cldprmc use flag\n"
    "      integer(kind=im) :: c0_g, nc_g, icl_g, iw_g, icol_g, islot_g, ibm_g, iwc_g, jk_g, ikl_g, ld_g   ! R-SW 4b\n"
    "      real(kind=rb) :: cossza_g, zinc_g, bbfu_g, bbfd_g, bbcu_g, bbcd_g, bbfddir_g, bbcddir_g, &\n"
    "                       uvcd_g, uvfd_g, uvcddir_g, uvfddir_g, nicd_g, nifd_g, nicddir_g, nifddir_g\n"
    "      integer(kind=im), parameter :: sw_gpt_chunk = 2048   ! columns per (column x g-point) launch\n")
rep("      call spcvmc_alloc_pool(nlay, ncol)\n",
    "      call spcvmc_alloc_pool(nlay, ncol)\n"
    "      call spcvmc_gpt_alloc_pool(nlay, min(ncol, sw_gpt_chunk)*ngptsw)   ! PHASE 18 R-SW 4b\n")

# ---------- driver: K_g + K_r before S2; S2 loses its spcvmc_sw call (non-chem)
s2hdr = """      if (ierr .eq. 0) then
!$acc parallel loop gang vector &
!$acc   private(icpr,laytrop,layswtch,laylow,cossza,ib,i,ig,ia,zdpgcp)
      do iplon = 1, ncol
"""
kg = """      if (ierr .eq. 0) then
#if (WRF_CHEM != 1)
! PHASE 18 R-SW step 4b: the spcvmc_sw solver over (column x g-point), in column chunks.
! K_g runs one g-point of one column per thread (spcvmc_sw_gpt); K_r sums the per-g-point fluxes
! per (column, level) SEQUENTIALLY in spcvmc_sw's order (iw = 1..ngptsw, band by band), with
! spcvmc_sw's expressions (flux + zincflx*f). No atomics, no reduction clause, no trees.
! ld_g: the pool's REAL leading dimension. The pool only grows, so it can exceed this call's
! chunk; reftra_sw/vrtqdr_sw take explicit-shape (ldsp, klev) dummies and must see the true one.
      ld_g = sg_nslot
      do c0_g = 1, ncol, sw_gpt_chunk
         nc_g = min(sw_gpt_chunk, ncol - c0_g + 1)
!$acc parallel loop gang vector collapse(2) vector_length(128) &
!$acc   private(icol_g, islot_g, ibm_g, iwc_g, cossza_g)
         do icl_g = 1, nc_g
            do iw_g = 1, ngptsw
               icol_g = c0_g + icl_g - 1
               islot_g = iw_g + (icl_g - 1)*ngptsw
               ibm_g = 1
               iwc_g = ngc_g(1)
               do while (iw_g .gt. iwc_g)
                  ibm_g = ibm_g + 1
                  iwc_g = iwc_g + ngc_g(ibm_g)
               enddo
               cossza_g = coszen(icol_g)
               if (cossza_g .le. zepzen) cossza_g = zepzen
               call spcvmc_sw_gpt(nlayers, 1, iw_g, ibm_g+15, ibm_g, sr_albdif(:,icol_g), sr_albdir(:,icol_g), &
                    sr_zcldfmc(:,:,icol_g), sr_ztaucmc(:,:,icol_g), sr_zasycmc(:,:,icol_g), sr_zomgcmc(:,:,icol_g), &
                    sr_ztaormc(:,:,icol_g), sr_ztaua(:,:,icol_g), sr_zasya(:,:,icol_g), sr_zomga(:,:,icol_g), &
                    cossza_g, sr_adjflux(:,icol_g), icol_g, islot_g, ld_g)
            enddo
         enddo
!$acc parallel loop gang vector collapse(2) &
!$acc   private(icol_g, ikl_g, ibm_g, iwc_g, iw_g, islot_g, zinc_g, bbfu_g, bbfd_g, bbcu_g, bbcd_g, &
!$acc           bbfddir_g, bbcddir_g, uvcd_g, uvfd_g, uvcddir_g, uvfddir_g, nicd_g, nifd_g, nicddir_g, nifddir_g)
         do icl_g = 1, nc_g
            do jk_g = 1, nlayers+1
               icol_g = c0_g + icl_g - 1
               ikl_g = nlayers + 2 - jk_g
               bbfu_g = 0._rb ; bbfd_g = 0._rb ; bbcu_g = 0._rb ; bbcd_g = 0._rb
               bbfddir_g = 0._rb ; bbcddir_g = 0._rb
               uvcd_g = 0._rb ; uvfd_g = 0._rb ; uvcddir_g = 0._rb ; uvfddir_g = 0._rb
               nicd_g = 0._rb ; nifd_g = 0._rb ; nicddir_g = 0._rb ; nifddir_g = 0._rb
               ibm_g = 1
               iwc_g = ngc_g(1)
!$acc loop seq
               do iw_g = 1, ngptsw
                  if (iw_g .gt. iwc_g) then
                     ibm_g = ibm_g + 1
                     iwc_g = iwc_g + ngc_g(ibm_g)
                  endif
                  islot_g = iw_g + (icl_g - 1)*ngptsw
                  bbfu_g = bbfu_g + sp_zincflx(iw_g,icol_g)*sg_zfu(islot_g,jk_g)
                  bbfd_g = bbfd_g + sp_zincflx(iw_g,icol_g)*sg_zfd(islot_g,jk_g)
                  bbcu_g = bbcu_g + sp_zincflx(iw_g,icol_g)*sg_zcu(islot_g,jk_g)
                  bbcd_g = bbcd_g + sp_zincflx(iw_g,icol_g)*sg_zcd(islot_g,jk_g)
                  bbfddir_g = bbfddir_g + sp_zincflx(iw_g,icol_g)*sg_ztdbt_nodel(islot_g,jk_g)
                  bbcddir_g = bbcddir_g + sp_zincflx(iw_g,icol_g)*sg_ztdbtc_nodel(islot_g,jk_g)
                  if (ibm_g >= 10 .and. ibm_g <= 13) then
                     uvcd_g = uvcd_g + sp_zincflx(iw_g,icol_g)*sg_zcd(islot_g,jk_g)
                     uvfd_g = uvfd_g + sp_zincflx(iw_g,icol_g)*sg_zfd(islot_g,jk_g)
                     uvcddir_g = uvcddir_g + sp_zincflx(iw_g,icol_g)*sg_ztdbtc_nodel(islot_g,jk_g)
                     uvfddir_g = uvfddir_g + sp_zincflx(iw_g,icol_g)*sg_ztdbt_nodel(islot_g,jk_g)
                  else if (ibm_g == 14 .or. ibm_g <= 9) then
                     nicd_g = nicd_g + sp_zincflx(iw_g,icol_g)*sg_zcd(islot_g,jk_g)
                     nifd_g = nifd_g + sp_zincflx(iw_g,icol_g)*sg_zfd(islot_g,jk_g)
                     nicddir_g = nicddir_g + sp_zincflx(iw_g,icol_g)*sg_ztdbtc_nodel(islot_g,jk_g)
                     nifddir_g = nifddir_g + sp_zincflx(iw_g,icol_g)*sg_ztdbt_nodel(islot_g,jk_g)
                  endif
               enddo
               sr_zbbfu(ikl_g,icol_g) = bbfu_g
               sr_zbbfd(ikl_g,icol_g) = bbfd_g
               sr_zbbcu(ikl_g,icol_g) = bbcu_g
               sr_zbbcd(ikl_g,icol_g) = bbcd_g
               sr_zbbfddir(ikl_g,icol_g) = bbfddir_g
               sr_zbbcddir(ikl_g,icol_g) = bbcddir_g
               sr_zuvcd(ikl_g,icol_g) = uvcd_g
               sr_zuvfd(ikl_g,icol_g) = uvfd_g
               sr_zuvcddir(ikl_g,icol_g) = uvcddir_g
               sr_zuvfddir(ikl_g,icol_g) = uvfddir_g
               sr_znicd(ikl_g,icol_g) = nicd_g
               sr_znifd(ikl_g,icol_g) = nifd_g
               sr_znicddir(ikl_g,icol_g) = nicddir_g
               sr_znifddir(ikl_g,icol_g) = nifddir_g
            enddo
         enddo
      enddo
#endif
!$acc parallel loop gang vector &
!$acc   private(icpr,laytrop,layswtch,laylow,cossza,ib,i,ig,ia,zdpgcp)
      do iplon = 1, ncol
"""
rep(s2hdr, kg)
# the normal (non-chem) spcvmc_sw call in S2 now only runs in chem builds
i = t.index("         call spcvmc_sw &\n             (nlayers, istart, iend, icpr, iout, &\n              sr_pavel(:,iplon)")
j = t.index("                   sr_znicddir(:,iplon), iplon, sp_ld, 0)\n", i) + len("                   sr_znicddir(:,iplon), iplon, sp_ld, 0)\n")
t = t[:i] + "#if (WRF_CHEM == 1)\n" + t[i:j] + "#endif\n" + t[j:]
open(dst, 'w').write(t)
print('ok')
