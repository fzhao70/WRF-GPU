#!/usr/bin/env python3
"""RAD_density step 2: SW solver spcvmc_sw_gpt with register-resident layer intermediates.

Input: the step-1 SW source (tree file must carry the step-1 marker).  Output: same file.
  S4  spcvmc_sw_gpt: its four layer loops (optics+direct beam / delta scaling / total-sky optics /
      combine+direct beam) and the two reftra_sw calls fused into ONE top-down layer loop. The
      per-layer intermediates (tau/omega/g clear+total, cloudy ref/tra, lrtchk, dbt_nodel) stay in
      registers; only what vrtqdr and K_r read is stored.  reftra_sw_lay = reftra_sw's loop body
      for one layer, verbatim.  vrtqdr_sw_f = vrtqdr_sw with the top-down pass and the flux loop
      fused (ztdn/prdnd in registers).  Same expressions, same operand order, per element.
  S5  K_g call site -> rsw_kg_col wrapper (scalars only), as the LW step-1 wrappers: the sr_ pool
      sections are formed in device code instead of per-launch host descriptors.
"""
import sys, pathlib
TR = pathlib.Path(__file__).resolve().parent
F = TR / "tree/WRFV4.8.0/phys/module_ra_rrtmg_sw.F"
src = F.read_text()
if "PHASE 18 RAD_density: clamp, seeds and iseed advance ON THE DEVICE" not in src:
    sys.exit("step-1 SW edit not present")
if "reftra_sw_lay" in src:
    sys.exit("step 2 already applied")

def once(s, old, new, tag):
    n = s.count(old)
    if n != 1:
        sys.exit(f"{tag}: pattern found {n} times")
    return s.replace(old, new)

# ---------------------------------------------------------------------------------------- S4
head = "      subroutine spcvmc_sw_gpt(klev, icpr, iw, jb, ibm, palbd, palbp, &\n"
tail = "      end subroutine spcvmc_sw_gpt\n"
i0 = src.index(head); i1 = src.index(tail, i0) + len(tail)
old_routine = src[i0:i1]
decl_end = "      repclc = 1.e-12_rb\n"
j = old_routine.index(decl_end)
decls = old_routine[:j]
old_locals = "      real(kind=rb) :: zdbtmc, zdbtmo, zf, zwf, tauorig, repclc\n"
if decls.count(old_locals) != 1:
    sys.exit("S4: local declaration line not found")
decls = decls.replace(old_locals, old_locals + """! PHASE 18 RAD_density: per-layer values held in registers instead of sg_ pool arrays
      logical :: lcld
      real(kind=rb) :: tauc, omcc, gcc, tauo, omco, gco
      real(kind=rb) :: refc, refdc, trac, tradc, refo, refdo, trao, trado
      real(kind=rb) :: dbtc_nodel, dbt_nodel, dbtc, dbt
      real(kind=rb) :: tdbtc_nodel, tdbt_nodel, tdbtc, tdbt
""")

body = r"""      repclc = 1.e-12_rb

! PHASE 18 RAD_density: ONE top-down layer loop. spcvmc_sw's four layer loops and its two
! reftra_sw calls, fused; each statement below is the original statement for that layer with
! sg_X(islot,jk) replaced by a register where nothing downstream reads the pool copy.
! MEASURED (nsys 7612797, N16, 5 km rank 0): this kernel (K_g) is 79.2 ms per radiation call,
! 37% of all radiation GPU time; its 39 per-(column, g-point) level arrays are ~9.5 KB of scratch
! per thread. Kept in the pool: what vrtqdr_sw_f reads (ref/refd/tra/trad/dbt/tdbt, rup/rupd,
! clear and total) and what K_r reads (zfu/zfd/zcu/zcd, ztdbt_nodel/ztdbtc_nodel).

! Apply adjustment for correct Earth/Sun distance and zenith angle to incoming solar flux
            sp_zincflx(iw,icol) = adjflux(jb) * sp_zsflxzen(iw,icol) * prmu0

! Clear-sky
!   TOA direct beam
            sg_ztdbtc(islot,1)=1.0_rb
            sg_ztdbtc_nodel(islot,1)=1.0_rb
!   Surface values
            sg_zdbtc(islot,klev+1) =0.0_rb
            sg_ztrac(islot,klev+1) =0.0_rb
            sg_ztradc(islot,klev+1)=0.0_rb
            sg_zrefc(islot,klev+1) =palbp(ibm)
            sg_zrefdc(islot,klev+1)=palbd(ibm)
            sg_zrupc(islot,klev+1) =palbp(ibm)
            sg_zrupdc(islot,klev+1)=palbd(ibm)

! Total sky
!   TOA direct beam
            sg_ztdbt(islot,1)=1.0_rb
            sg_ztdbt_nodel(islot,1)=1.0_rb
!   Surface values
            sg_zdbt(islot,klev+1) =0.0_rb
            sg_ztra(islot,klev+1) =0.0_rb
            sg_ztrad(islot,klev+1)=0.0_rb
            sg_zref(islot,klev+1) =palbp(ibm)
            sg_zrefd(islot,klev+1)=palbd(ibm)
            sg_zrup(islot,klev+1) =palbp(ibm)
            sg_zrupd(islot,klev+1)=palbd(ibm)

! running level products (the level-1 values stored above)
            tdbtc_nodel = 1.0_rb
            tdbt_nodel = 1.0_rb
            tdbtc = 1.0_rb
            tdbt = 1.0_rb

            do jk=1,klev
               ikl=klev+1-jk

! (original loop 1) flags, clear-sky optics incl. aerosols, pre-delta-scaling direct beam
               lcld = (pcldfmc(ikl,iw) > repclc)
               tauc = sp_ztaur(ikl,iw,icol) + sp_ztaug(ikl,iw,icol) + ptaua(ikl,ibm)
               omcc = sp_ztaur(ikl,iw,icol) * 1.0_rb + ptaua(ikl,ibm) * pomga(ikl,ibm)
               gcc = pasya(ikl,ibm) * pomga(ikl,ibm) * ptaua(ikl,ibm) / omcc
               omcc = omcc / tauc

               zclear = 1.0_rb - pcldfmc(ikl,iw)
               zcloud = pcldfmc(ikl,iw)

               ze1 = tauc / prmu0
               if (ze1 .le. od_lo) then
                  zdbtmc = 1._rb - ze1 + 0.5_rb * ze1 * ze1
               else
                  tblind = ze1 / (bpade + ze1)
                  itind = tblint * tblind + 0.5_rb
                  zdbtmc = exp_tbl(itind)
               endif

               dbtc_nodel = zdbtmc
               tdbtc_nodel = dbtc_nodel * tdbtc_nodel
               sg_ztdbtc_nodel(islot,jk+1) = tdbtc_nodel

               tauorig = tauc + ptaormc(ikl,iw)
               ze1 = tauorig / prmu0
               if (ze1 .le. od_lo) then
                  zdbtmo = 1._rb - ze1 + 0.5_rb * ze1 * ze1
               else
                  tblind = ze1 / (bpade + ze1)
                  itind = tblint * tblind + 0.5_rb
                  zdbtmo = exp_tbl(itind)
               endif

               dbt_nodel = zclear*zdbtmc + zcloud*zdbtmo
               tdbt_nodel = dbt_nodel * tdbt_nodel
               sg_ztdbt_nodel(islot,jk+1) = tdbt_nodel

! (original loop 2) delta scaling - clear
               zf = gcc * gcc
               zwf = omcc * zf
               tauc = (1.0_rb - zwf) * tauc
               omcc = (omcc - zwf) / (1.0_rb - zwf)
               gcc = (gcc - zf) / (1.0_rb - zf)

! (original loop 3) total sky optical parameters
               if (icpr .ge. 1) then
                  tauo = tauc + ptaucmc(ikl,iw)
                  omco = tauc * omcc + ptaucmc(ikl,iw) * pomgcmc(ikl,iw)
                  gco = (ptaucmc(ikl,iw) * pomgcmc(ikl,iw) * pasycmc(ikl,iw) + &
                              tauc * omcc * gcc) / omco
                  omco = omco / tauo
               elseif (icpr .eq. 0) then
                  tauo = sp_ztaur(ikl,iw,icol) + sp_ztaug(ikl,iw,icol) + ptaua(ikl,ibm) + ptaucmc(ikl,iw)
                  omco = ptaua(ikl,ibm) * pomga(ikl,ibm) + ptaucmc(ikl,iw) * pomgcmc(ikl,iw) + &
                              sp_ztaur(ikl,iw,icol) * 1.0_rb
                  gco = (ptaucmc(ikl,iw) * pomgcmc(ikl,iw) * pasycmc(ikl,iw) + &
                              ptaua(ikl,ibm)*pomga(ikl,ibm)*pasya(ikl,ibm)) / omco
                  omco = omco / tauo
                  zf = gco * gco
                  zwf = omco * zf
                  tauo = (1._rb - zwf) * tauo
                  omco = (omco - zwf) / (1.0_rb - zwf)
                  gco = (gco - zf) / (1.0_rb - zf)
               endif

! (original reftra_sw calls) clear sky for every layer, total sky for cloudy layers
               call reftra_sw_lay(.true., gcc, prmu0, tauc, omcc, refc, refdc, trac, tradc)
               call reftra_sw_lay(lcld, gco, prmu0, tauo, omco, refo, refdo, trao, trado)
               sg_zrefc(islot,jk) = refc
               sg_zrefdc(islot,jk) = refdc
               sg_ztrac(islot,jk) = trac
               sg_ztradc(islot,jk) = tradc

! (original loop 4) combine clear and cloudy contributions for total sky, direct beam
               sg_zref(islot,jk) = zclear*refc + zcloud*refo
               sg_zrefd(islot,jk)= zclear*refdc + zcloud*refdo
               sg_ztra(islot,jk) = zclear*trac + zcloud*trao
               sg_ztrad(islot,jk)= zclear*tradc + zcloud*trado

               ze1 = tauc / prmu0
               if (ze1 .le. od_lo) then
                  zdbtmc = 1._rb - ze1 + 0.5_rb * ze1 * ze1
               else
                  tblind = ze1 / (bpade + ze1)
                  itind = tblint * tblind + 0.5_rb
                  zdbtmc = exp_tbl(itind)
               endif

               dbtc = zdbtmc
               sg_zdbtc(islot,jk) = dbtc
               tdbtc = dbtc*tdbtc
               sg_ztdbtc(islot,jk+1) = tdbtc

               ze1 = tauo / prmu0
               if (ze1 .le. od_lo) then
                  zdbtmo = 1._rb - ze1 + 0.5_rb * ze1 * ze1
               else
                  tblind = ze1 / (bpade + ze1)
                  itind = tblint * tblind + 0.5_rb
                  zdbtmo = exp_tbl(itind)
               endif

               dbt = zclear*zdbtmc + zcloud*zdbtmo
               sg_zdbt(islot,jk) = dbt
               tdbt = dbt*tdbt
               sg_ztdbt(islot,jk+1) = tdbt
            enddo

! Vertical quadrature for clear-sky fluxes
            call vrtqdr_sw_f(klev, ldsp, islot, &
                             sg_zrefc, sg_zrefdc, sg_ztrac, sg_ztradc, &
                             sg_zdbtc, sg_zrupc, sg_zrupdc, sg_ztdbtc, &
                             sg_zcd, sg_zcu)

! Vertical quadrature for cloudy fluxes
            call vrtqdr_sw_f(klev, ldsp, islot, &
                             sg_zref, sg_zrefd, sg_ztra, sg_ztrad, &
                             sg_zdbt, sg_zrup, sg_zrupd, sg_ztdbt, &
                             sg_zfd, sg_zfu)

      end subroutine spcvmc_sw_gpt

! ---------------------------------------------------------------------------
! PHASE 18 RAD_density: reftra_sw for ONE layer (its `do jk` body, verbatim, with the pool
! element pX(islot,jk) as a scalar argument). kmodts = 2 exactly as reftra_sw.
      subroutine reftra_sw_lay(lrtchk, zg_in, prmuz, zto1_in, zw_in, pref, prefd, ptra, ptrad)
!$acc routine seq
      logical, intent(in) :: lrtchk
      real(kind=rb), intent(in) :: zg_in, prmuz, zto1_in, zw_in
      real(kind=rb), intent(out) :: pref, prefd, ptra, ptrad
      integer(kind=im) :: kmodts, itind
      real(kind=rb) :: tblind
      real(kind=rb) :: za, za1, za2
      real(kind=rb) :: zbeta, zdend, zdenr, zdent
      real(kind=rb) :: ze1, ze2, zem1, zem2, zemm, zep1, zep2
      real(kind=rb) :: zg, zg3, zgamma1, zgamma2, zgamma3, zgamma4, zgt
      real(kind=rb) :: zr1, zr2, zr3, zr4, zr5
      real(kind=rb) :: zrk, zrk2, zrkg, zrm1, zrp, zrp1, zrpp
      real(kind=rb) :: zsr3, zt1, zt2, zt3, zt4, zt5, zto1
      real(kind=rb) :: zw, zwcrit, zwo
      real(kind=rb) :: denom
      real(kind=rb), parameter :: eps = 1.e-08_rb

      zsr3=sqrt(3._rb)
      zwcrit=0.9999995_rb
      kmodts=2

         if (.not.lrtchk) then
            pref =0._rb
            ptra =1._rb
            prefd=0._rb
            ptrad=1._rb
         else
            zto1=zto1_in
            zw  =zw_in
            zg  =zg_in

! General two-stream expressions
            zg3= 3._rb * zg
            if (kmodts == 1) then
               zgamma1= (7._rb - zw * (4._rb + zg3)) * 0.25_rb
               zgamma2=-(1._rb - zw * (4._rb - zg3)) * 0.25_rb
               zgamma3= (2._rb - zg3 * prmuz ) * 0.25_rb
            else if (kmodts == 2) then
               zgamma1= (8._rb - zw * (5._rb + zg3)) * 0.25_rb
               zgamma2=  3._rb *(zw * (1._rb - zg )) * 0.25_rb
               zgamma3= (2._rb - zg3 * prmuz ) * 0.25_rb
            else if (kmodts == 3) then
               zgamma1= zsr3 * (2._rb - zw * (1._rb + zg)) * 0.5_rb
               zgamma2= zsr3 * zw * (1._rb - zg ) * 0.5_rb
               zgamma3= (1._rb - zsr3 * zg * prmuz ) * 0.5_rb
            end if
            zgamma4= 1._rb - zgamma3

! Recompute original s.s.a. to test for conservative solution
            zwo = 0._rb
            denom = 1._rb
            if (zg .ne. 1._rb) denom = (1._rb - (1._rb - zw) * (zg / (1._rb - zg))**2)
            if (zw .gt. 0._rb .and. denom .ne. 0._rb) zwo = zw / denom

            if (zwo >= zwcrit) then
! Conservative scattering

               za  = zgamma1 * prmuz
               za1 = za - zgamma3
               zgt = zgamma1 * zto1

! Homogeneous reflectance and transmittance,
! collimated beam

               ze1 = min ( zto1 / prmuz , 500._rb)
               if (ze1 .le. od_lo) then
                  ze2 = 1._rb - ze1 + 0.5_rb * ze1 * ze1
               else
                  tblind = ze1 / (bpade + ze1)
                  itind = tblint * tblind + 0.5_rb
                  ze2 = exp_tbl(itind)
               endif

               pref = (zgt - za1 * (1._rb - ze2)) / (1._rb + zgt)
               ptra = 1._rb - pref

! isotropic incidence

               prefd = zgt / (1._rb + zgt)
               ptrad = 1._rb - prefd

! This is applied for consistency between total (delta-scaled) and direct (unscaled)
! calculations at very low optical depths (tau < 1.e-4) when the exponential lookup
! table returns a transmittance of 1.0.
               if (ze2 .eq. 1.0_rb) then
                  pref = 0.0_rb
                  ptra = 1.0_rb
                  prefd = 0.0_rb
                  ptrad = 1.0_rb
               endif

            else
! Non-conservative scattering

               za1 = zgamma1 * zgamma4 + zgamma2 * zgamma3
               za2 = zgamma1 * zgamma3 + zgamma2 * zgamma4
               zrk = sqrt ( zgamma1**2 - zgamma2**2)
               zrp = zrk * prmuz
               zrp1 = 1._rb + zrp
               zrm1 = 1._rb - zrp
               zrk2 = 2._rb * zrk
               zrpp = 1._rb - zrp*zrp
               zrkg = zrk + zgamma1
               zr1  = zrm1 * (za2 + zrk * zgamma3)
               zr2  = zrp1 * (za2 - zrk * zgamma3)
               zr3  = zrk2 * (zgamma3 - za2 * prmuz )
               zr4  = zrpp * zrkg
               zr5  = zrpp * (zrk - zgamma1)
               zt1  = zrp1 * (za1 + zrk * zgamma4)
               zt2  = zrm1 * (za1 - zrk * zgamma4)
               zt3  = zrk2 * (zgamma4 + za1 * prmuz )
               zt4  = zr4
               zt5  = zr5

! mji - reformulated code to avoid potential floating point exceptions
               zbeta = (zgamma1 - zrk) / zrkg

! Homogeneous reflectance and transmittance

               ze1 = min ( zrk * zto1, 500._rb)
               ze2 = min ( zto1 / prmuz , 500._rb)

               if (ze1 .le. od_lo) then
                  zem1 = 1._rb - ze1 + 0.5_rb * ze1 * ze1
                  zep1 = 1._rb / zem1
               else
                  tblind = ze1 / (bpade + ze1)
                  itind = tblint * tblind + 0.5_rb
                  zem1 = exp_tbl(itind)
                  zep1 = 1._rb / zem1
               endif

               if (ze2 .le. od_lo) then
                  zem2 = 1._rb - ze2 + 0.5_rb * ze2 * ze2
                  zep2 = 1._rb / zem2
               else
                  tblind = ze2 / (bpade + ze2)
                  itind = tblint * tblind + 0.5_rb
                  zem2 = exp_tbl(itind)
                  zep2 = 1._rb / zem2
               endif

! collimated beam
               zdenr = zr4*zep1 + zr5*zem1
               zdent = zt4*zep1 + zt5*zem1
               if (zdenr .ge. -eps .and. zdenr .le. eps) then
                  pref = eps
                  ptra = zem2
               else
                  pref = zw * (zr1*zep1 - zr2*zem1 - zr3*zem2) / zdenr
                  ptra = zem2 - zem2 * zw * (zt1*zep1 - zt2*zem1 - zt3*zep2) / zdent
               endif

! diffuse beam
               zemm = zem1*zem1
               zdend = 1._rb / ( (1._rb - zbeta*zemm ) * zrkg)
               prefd =  zgamma2 * (1._rb - zemm) * zdend
               ptrad =  zrk2*zem1*zdend

            endif

         endif

      end subroutine reftra_sw_lay

! ---------------------------------------------------------------------------
! PHASE 18 RAD_density: vrtqdr_sw with the top-to-bottom pass and the flux loop fused, so the
! level values ztdn(jk) / prdnd(jk) live in registers (tdn / rdnd). The bottom-to-top pass is
! verbatim. Every statement is vrtqdr_sw's, for the same level, with the same operand order.
      subroutine vrtqdr_sw_f(klev, ldsp, islot, &
                             pref, prefd, ptra, ptrad, &
                             pdbt, prup, prupd, ptdbt, &
                             pfd, pfu)
!$acc routine seq
      integer(kind=im), intent (in) :: klev
      integer(kind=im), intent (in) :: ldsp, islot
      real(kind=rb), intent(in) :: pref(ldsp,klev+1)
      real(kind=rb), intent(in) :: prefd(ldsp,klev+1)
      real(kind=rb), intent(in) :: ptra(ldsp,klev+1)
      real(kind=rb), intent(in) :: ptrad(ldsp,klev+1)
      real(kind=rb), intent(in) :: pdbt(ldsp,klev+1)
      real(kind=rb), intent(in) :: ptdbt(ldsp,klev+1)
      real(kind=rb), intent(inout) :: prup(ldsp,klev+1)
      real(kind=rb), intent(inout) :: prupd(ldsp,klev+1)
      real(kind=rb), intent(inout) :: pfd(ldsp,klev+1)
      real(kind=rb), intent(inout) :: pfu(ldsp,klev+1)
      integer(kind=im) :: ikp, ikx, jk
      real(kind=rb) :: zreflect, tdn, rdnd, tdn_n, rdnd_n

! Link lowest layer with surface
      zreflect = 1._rb / (1._rb - prefd(islot,klev+1) * prefd(islot,klev))
      prup(islot,klev) = pref(islot,klev) + (ptrad(islot,klev) * &
                 ((ptra(islot,klev) - pdbt(islot,klev)) * prefd(islot,klev+1) + &
                   pdbt(islot,klev) * pref(islot,klev+1))) * zreflect
      prupd(islot,klev) = prefd(islot,klev) + ptrad(islot,klev) * ptrad(islot,klev) * &
                    prefd(islot,klev+1) * zreflect

! Pass from bottom to top
      do jk = 1,klev-1
         ikp = klev+1-jk
         ikx = ikp-1
         zreflect = 1._rb / (1._rb -prupd(islot,ikp) * prefd(islot,ikx))
         prup(islot,ikx) = pref(islot,ikx) + (ptrad(islot,ikx) * &
                   ((ptra(islot,ikx) - pdbt(islot,ikx)) * prupd(islot,ikp) + &
                     pdbt(islot,ikx) * prup(islot,ikp))) * zreflect
         prupd(islot,ikx) = prefd(islot,ikx) + ptrad(islot,ikx) * ptrad(islot,ikx) * &
                      prupd(islot,ikp) * zreflect
      enddo

! Upper boundary conditions (level 1)
      tdn = 1._rb
      rdnd = 0._rb
! Up and down-welling fluxes at level 1
      zreflect = 1._rb / (1._rb - rdnd * prupd(islot,1))
      pfu(islot,1) = (ptdbt(islot,1) * prup(islot,1) + &
                   (tdn - ptdbt(islot,1)) * prupd(islot,1)) * zreflect
      pfd(islot,1) = ptdbt(islot,1) + (tdn - ptdbt(islot,1)+ &
                   ptdbt(islot,1) * prup(islot,1) * rdnd) * zreflect
! level 2
      tdn = ptra(islot,1)
      rdnd = prefd(islot,1)

! Pass from top to bottom, fluxes at level jk, then level jk+1
      do jk = 2,klev
         zreflect = 1._rb / (1._rb - rdnd * prupd(islot,jk))
         pfu(islot,jk) = (ptdbt(islot,jk) * prup(islot,jk) + &
                      (tdn - ptdbt(islot,jk)) * prupd(islot,jk)) * zreflect
         pfd(islot,jk) = ptdbt(islot,jk) + (tdn - ptdbt(islot,jk)+ &
                      ptdbt(islot,jk) * prup(islot,jk) * rdnd) * zreflect

         zreflect = 1._rb / (1._rb - prefd(islot,jk) * rdnd)
         tdn_n = ptdbt(islot,jk) * ptra(islot,jk) + &
                    (ptrad(islot,jk) * ((tdn - ptdbt(islot,jk)) + &
                     ptdbt(islot,jk) * pref(islot,jk) * rdnd)) * zreflect
         rdnd_n = prefd(islot,jk) + ptrad(islot,jk) * ptrad(islot,jk) * &
                      rdnd * zreflect
         tdn = tdn_n
         rdnd = rdnd_n
      enddo

! Up and down-welling fluxes at level klev+1
      jk = klev+1
      zreflect = 1._rb / (1._rb - rdnd * prupd(islot,jk))
      pfu(islot,jk) = (ptdbt(islot,jk) * prup(islot,jk) + &
                   (tdn - ptdbt(islot,jk)) * prupd(islot,jk)) * zreflect
      pfd(islot,jk) = ptdbt(islot,jk) + (tdn - ptdbt(islot,jk)+ &
                   ptdbt(islot,jk) * prup(islot,jk) * rdnd) * zreflect

      end subroutine vrtqdr_sw_f
"""
src = src[:i0] + decls + body + src[i1:]

# ---------------------------------------------------------------------------------------- S5
old_call = """               call spcvmc_sw_gpt(nlayers, 1, iw_g, ibm_g+15, ibm_g, sr_albdif(:,icol_g), sr_albdir(:,icol_g), &
                    sr_zcldfmc(:,:,icol_g), sr_ztaucmc(:,:,icol_g), sr_zasycmc(:,:,icol_g), sr_zomgcmc(:,:,icol_g), &
                    sr_ztaormc(:,:,icol_g), sr_ztaua(:,:,icol_g), sr_zasya(:,:,icol_g), sr_zomga(:,:,icol_g), &
                    cossza_g, sr_adjflux(:,icol_g), icol_g, islot_g, ld_g)
"""
src = once(src, old_call,
           "               call rsw_kg_col(nlayers, iw_g, ibm_g, cossza_g, icol_g, islot_g, ld_g)   ! PHASE 18 RAD_density\n",
           "S5 site")
wrapper = """! PHASE 18 RAD_density: device-side call wrapper for K_g. Passing the sr_ pool sections straight
! from the compute construct cost 11 host-built descriptor round trips per 1,024-column chunk
! (176 synchronous DtoH copies per call, nsys 7612797); here they are formed in device code.
! The call statement is K_g's, verbatim.
      subroutine rsw_kg_col(nlayers, iw_g, ibm_g, cossza_g, icol_g, islot_g, ld_g)
!$acc routine seq
      integer(kind=im), intent(in) :: nlayers, iw_g, ibm_g, icol_g, islot_g, ld_g
      real(kind=rb), intent(in) :: cossza_g
""" + old_call + """      end subroutine rsw_kg_col

"""
src = once(src, "      subroutine rrtmg_sw &\n", wrapper + "      subroutine rrtmg_sw &\n", "S5 insert")

# ---------------------------------------------------------------------------------------- S6
# step-1 seed kernels: name the 4-byte reduction scalar explicitly (the step-1 build log showed
# `Generating implicit copy(seed_ierr)`, the only new implicit clause vs HEAD).
old_r = "!$acc   private(iadv, rnum_adv) reduction(max:seed_ierr)\n"
new_r = "!$acc   private(iadv, rnum_adv) copy(seed_ierr) reduction(max:seed_ierr)\n"
src = once(src, old_r, new_r, "S6 sw")
LWF = TR / "tree/WRFV4.8.0/phys/module_ra_rrtmg_lw.F"
lws = LWF.read_text()
lws = once(lws, old_r, new_r, "S6 lw")
LWF.write_text(lws)
F.write_text(src)
print("rad2_edit: OK")
