import sys
src, dst = sys.argv[1:]
t = open(src).read()
def rep(old, new, count=1):
    global t
    n = t.count(old)
    assert n == count, (old[:90], n)
    t = t.replace(old, new)

# 1. spcvmc_sw: new trailing argument ido_taumol; taumol_sw only when it is 1
rep("             pbbfddir, pbbcddir, puvfddir, puvcddir, pnifddir, pnicddir, islot, ldsp)\n",
    "             pbbfddir, pbbcddir, puvfddir, puvcddir, pnifddir, pnicddir, islot, ldsp, ido_taumol)\n")
rep("      integer(kind=im), intent(in) :: islot   ! PHASE RRTMG SW step 1b: this column's pool slot",
    "      integer(kind=im), intent(in) :: ido_taumol   ! PHASE 18 R-SW 4a: 1 = call taumol_sw here; 0 = the caller did\n"
    "      integer(kind=im), intent(in) :: islot   ! PHASE RRTMG SW step 1b: this column's pool slot")
old_tm = """      call taumol_sw(klev, &
                     colh2o, colco2, colch4, colo2, colo3, colmol, &
                     laytrop, jp, jt, jt1, &
                     fac00, fac01, fac10, fac11, &
                     selffac, selffrac, indself, forfac, forfrac, indfor, &
                     sp_zsflxzen(:,islot), sp_ztaug(:,:,islot), sp_ztaur(:,:,islot))
"""
rep(old_tm, "      if (ido_taumol .eq. 1) then\n" + old_tm + "      endif\n")

# 2. per-column pool slots for setcoef_sw's three scalar outputs
rep("      real(kind=rb), allocatable, save :: sr_tbound(:)\n",
    "      real(kind=rb), allocatable, save :: sr_tbound(:)\n"
    "      integer(kind=im), allocatable, save :: sr_laytrop(:), sr_layswtch(:), sr_laylow(:)   ! PHASE 18 R-SW 4a\n"
    "      !$acc declare create(sr_laytrop, sr_layswtch, sr_laylow)\n")
rep("      if (sr_nslot .gt. 0) deallocate(sr_tbound)\n",
    "      if (sr_nslot .gt. 0) deallocate(sr_tbound)\n"
    "      if (sr_nslot .gt. 0) deallocate(sr_laytrop, sr_layswtch, sr_laylow)\n")
rep("      allocate(sr_tbound(nslot))\n",
    "      allocate(sr_tbound(nslot))\n      allocate(sr_laytrop(nslot), sr_layswtch(nslot), sr_laylow(nslot))\n")

# 3. driver use
rep("      use rrtmg_sw_spcvmc, only: spcvmc_sw, spcvmc_alloc_pool, sp_nslot\n",
    "      use rrtmg_sw_spcvmc, only: spcvmc_sw, spcvmc_alloc_pool, sp_nslot, sp_zsflxzen, sp_ztaug, sp_ztaur\n"
    "      use rrtmg_sw_taumol, only: taumol_sw   ! PHASE 18 R-SW 4a\n")

# 4. split the solver kernel before the first spcvmc_sw call
first_call = """         call spcvmc_sw &
             (nlayers, istart, iend, icpr, iout, &
              sr_pavel(:,iplon), sr_tavel(:,iplon), sr_pz(:,iplon), sr_tz(:,iplon), sr_tbound(iplon), sr_albdif(:,iplon), &"""
i = t.index(first_call)
split = """! PHASE 18 R-SW step 4a: taumol_sw, formerly the first call inside spcvmc_sw, ends kernel S1
! (cldprmc_sw + setcoef_sw + optical-property staging + taumol_sw). Arithmetic unchanged: same
! routine, same arguments, same pool slots (sp_* is indexed by islot = iplon).
         call taumol_sw(nlayers, &
                        sr_colh2o(:,iplon), sr_colco2(:,iplon), sr_colch4(:,iplon), sr_colo2(:,iplon), &
                        sr_colo3(:,iplon), sr_colmol(:,iplon), &
                        laytrop, sr_jp(:,iplon), sr_jt(:,iplon), sr_jt1(:,iplon), &
                        sr_fac00(:,iplon), sr_fac01(:,iplon), sr_fac10(:,iplon), sr_fac11(:,iplon), &
                        sr_selffac(:,iplon), sr_selffrac(:,iplon), sr_indself(:,iplon), sr_forfac(:,iplon), &
                        sr_forfrac(:,iplon), sr_indfor(:,iplon), &
                        sp_zsflxzen(:,iplon), sp_ztaug(:,:,iplon), sp_ztaur(:,:,iplon))
         sr_laytrop(iplon) = laytrop
         sr_layswtch(iplon) = layswtch
         sr_laylow(iplon) = laylow
      enddo
!  ^^ end of SW kernel S1 (optics). A column whose cldprmc_sw failed was skipped by `cycle`; the
!  host aborts on ierr before any output is read, so S2 is skipped entirely in that case.

      if (ierr .eq. 0) then
!$acc parallel loop gang vector &
!$acc   private(icpr,laytrop,layswtch,laylow,cossza,ib,i,ig,ia,zdpgcp)
      do iplon = 1, ncol
         icpr = 1
         cossza = coszen(iplon)
         if (cossza .le. zepzen) cossza = zepzen
         laytrop = sr_laytrop(iplon)
         layswtch = sr_layswtch(iplon)
         laylow = sr_laylow(iplon)

"""
t = t[:i] + split + t[i:]

# 5. the two spcvmc_sw calls: normal skips taumol (done in S1); the chem clean-sky call keeps it
rep("                   sr_znicddir(:,iplon), iplon, sp_ld)\n",
    "                   sr_znicddir(:,iplon), iplon, sp_ld, 0)\n")
rep("                       sr_zniclnddir(:,iplon), sr_znicddir(:,iplon), iplon, sp_ld)\n",
    "                       sr_zniclnddir(:,iplon), sr_znicddir(:,iplon), iplon, sp_ld, 1)\n")

# 6. close S2
rep("""#endif
! End longitude loop
      enddo

! begin WRF-CMAQ twoway coupled model block""",
"""#endif
! End longitude loop
      enddo
      endif
!  ^^ end of SW kernel S2 (spcvmc_sw solver + output transfer).

! begin WRF-CMAQ twoway coupled model block""")
open(dst, 'w').write(t)
print('ok')
