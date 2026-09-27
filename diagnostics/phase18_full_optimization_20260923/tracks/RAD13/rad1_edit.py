#!/usr/bin/env python3
"""RAD_density step 1: remove the LW chunk-loop host overhead and the McICA host prologues.

Reads orig/ (= N16 sources), writes tree/WRFV4.8.0/phys/.  Every replacement must match exactly once.
  L1  delete the stale `!$acc update device(s_pavel, ... 23 arrays)` after the inatm kernel
  L2  inatm / KA (cldprmc+setcoef) / KC (taumol) call sites -> routine seq wrappers taking scalars,
      so the pool-section descriptors are formed in device code (call text copied verbatim)
  L3  LW McICA generator: cldf threshold + KISS seeds + iseed advance on the device
  S3  SW McICA generator: same
Arithmetic is unchanged; the seed/advance statements are the kissvec body applied per column.
"""
import re, sys, pathlib
TR = pathlib.Path(__file__).resolve().parent
ORIG = TR / "orig"; PHYS = TR / "tree/WRFV4.8.0/phys"

def once(src, old, new, tag):
    n = src.count(old)
    if n != 1:
        sys.exit(f"{tag}: pattern found {n} times")
    return src.replace(old, new)


def once_ws(src, old, new, tag):
    """Like once(), but lines compare after rstrip() (the source carries trailing blanks)."""
    L = src.split("\n"); P = old.rstrip("\n").split("\n")
    hits = [i for i in range(len(L) - len(P) + 1)
            if all(L[i + k].rstrip() == P[k].rstrip() for k in range(len(P)))]
    if len(hits) != 1:
        sys.exit(f"{tag}: pattern found {len(hits)} times")
    i = hits[0]
    return "\n".join(L[:i] + new.rstrip("\n").split("\n") + L[i + len(P):])

# ------------------------------------------------------------------------------------------ LW
lw = (ORIG / "module_ra_rrtmg_lw.F").read_text()

# L1 -----------------------------------------------------------------------------------------
old_upd = """! *** PHASE RRTMG BUGFIX: the pool arrays are `!$acc declare create`, so host and device hold
! SEPARATE copies. inatm runs on the HOST and fills the host copy; without this push the kernel
! reads an unwritten device copy.
!$acc update device(s_pavel, s_tavel, s_pz, s_tz, s_coldry, s_wbrodl, s_wkl, s_wx, s_semiss,  &
!$acc        s_taua, s_cldfmc, s_taucmc, s_ciwpmc, s_clwpmc, s_cswpmc, s_reicmc, s_relqmc,  &
!$acc        s_resnmc, s_tbound, s_pwvcm, s_inflag, s_iceflag, s_liqflag)
"""
new_upd = """! PHASE 18 RAD_density: the `!$acc update device(s_pavel, ... s_liqflag)` that stood here is
! DELETED. It dated from when inatm ran on the HOST; inatm has run on the DEVICE since 2026-08-04
! (see the step-15 note below, which already called it stale). Under -gpu=mem:managed it was a
! self-copy that the runtime turned into 23 cuMemPrefetchAsync per chunk: 368 per radiation call,
! 11.8 ms/call of UPDATE construct on the critical path (nsys 7612797, N16, 5 km rank 0).
"""
lw = once_ws(lw, old_upd, new_upd, "L1")

# L2 -----------------------------------------------------------------------------------------
def grab(src, start_pat, tag):
    """Return the full (continued) call statement starting at the first line matching start_pat."""
    lines = src.split("\n")
    idx = [i for i, l in enumerate(lines) if l.lstrip().startswith(start_pat)]
    if len(idx) != 1:
        sys.exit(f"{tag}: call start found {len(idx)} times")
    i = idx[0]; out = [lines[i]]
    while out[-1].rstrip().endswith("&"):
        i += 1; out.append(lines[i])
    return "\n".join(out)

call_inatm = grab(lw, "call inatm (iplon, nlay, icld, iaer,", "L2 inatm")
call_cldprmc = grab(lw, "call cldprmc(nlayers, lay3, lay3,", "L2 cldprmc")
call_setcoef = grab(lw, "call setcoef(nlayers, lay3, lay3,", "L2 setcoef")
call_taumol = grab(lw, "call taumol(nlayers, lay3, lay3,", "L2 taumol")

wrappers = f"""
!------------------------------------------------------------------
! PHASE 18 RAD_density: device-side call wrappers for the three per-chunk LW kernels that call
! stage routines with SECTIONS of the module pools.
! MEASURED (nsys 7612797, N16, 5 km, rank 0, steady radiation calls): an actual argument such as
! s_pavel(:,iplon) written directly inside the compute construct makes the runtime create, upload,
! download and delete one host-built section descriptor per argument around every launch --
! 18 (inatm) + 56 (cldprmc+setcoef) + 45 (taumol) per chunk, 16 chunks per call: 1,904
! synchronous 128/176-byte DtoH copies per radiation call, ~47 ms/call of GPU idle (traced).
! The kernels that index the pools directly (rtrnmc_gpt, the copy kernels) have none.
! These wrappers take scalars (plus rrtmg_lw's own dummy arrays, passed whole as before) and form
! the SAME sections in device code. The call statements are copied verbatim; arithmetic unchanged.
!------------------------------------------------------------------
      subroutine rlw_inatm_col(iplon, nlay, icld, iaer, &
              play, plev, tlay, tlev, tsfc, h2ovmr, &
              o3vmr, co2vmr, ch4vmr, n2ovmr, o2vmr, cfc11vmr, cfc12vmr, &
              cfc22vmr, ccl4vmr, emis, inflglw, iceflglw, liqflglw, &
              cldfmcl, taucmcl, ciwpmcl, clwpmcl, cswpmcl, reicmcl, relqmcl, resnmcl, tauaer, &
              nlayers)
!$acc routine seq
      integer(kind=im), intent(in) :: iplon, nlay, icld, iaer
      real(kind=rb), intent(in) :: play(:,:), plev(:,:), tlay(:,:), tlev(:,:), tsfc(:), h2ovmr(:,:)
      real(kind=rb), intent(in) :: o3vmr(:,:), co2vmr(:,:), ch4vmr(:,:), n2ovmr(:,:), o2vmr(:,:)
      real(kind=rb), intent(in) :: cfc11vmr(:,:), cfc12vmr(:,:), cfc22vmr(:,:), ccl4vmr(:,:), emis(:,:)
      integer(kind=im), intent(in) :: inflglw, iceflglw, liqflglw
      real(kind=rb), intent(in) :: cldfmcl(:,:,:), taucmcl(:,:,:), ciwpmcl(:,:,:), clwpmcl(:,:,:), cswpmcl(:,:,:)
      real(kind=rb), intent(in) :: reicmcl(:,:), relqmcl(:,:), resnmcl(:,:), tauaer(:,:,:)
      integer(kind=im), intent(out) :: nlayers
{call_inatm}
      end subroutine rlw_inatm_col

      subroutine rlw_ka_col(nlayers, lay3, istart, iplon, cldprmc_ierr)
!$acc routine seq
      integer(kind=im), intent(in) :: nlayers, lay3, istart, iplon
      integer(kind=im), intent(out) :: cldprmc_ierr
      integer(kind=im) :: ncbands_d, laytrop_d
{call_cldprmc}
{call_setcoef}
      end subroutine rlw_ka_col

      subroutine rlw_kc_col(nlayers, lay3, iplon)
!$acc routine seq
      integer(kind=im), intent(in) :: nlayers, lay3, iplon
{call_taumol}
      end subroutine rlw_kc_col
"""

lw = once(lw, call_inatm + "\n",
          """         call rlw_inatm_col(iplon, nlay, icld, iaer, &
              play, plev, tlay, tlev, tsfc, h2ovmr, &
              o3vmr, co2vmr, ch4vmr, n2ovmr, o2vmr, cfc11vmr, cfc12vmr, &
              cfc22vmr, ccl4vmr, emis, inflglw, iceflglw, liqflglw, &
              cldfmcl, taucmcl, ciwpmcl, clwpmcl, cswpmcl, reicmcl, relqmcl, resnmcl, tauaer, &
              nlayers)   ! PHASE 18 RAD_density: sections formed on the device (rlw_inatm_col)
""", "L2 inatm site")
ka_old = call_cldprmc + "\n         ierr = max(ierr, cldprmc_ierr)\n" + call_setcoef + "\n"
ka_new = """         call rlw_ka_col(nlayers, lay3, istart, iplon, cldprmc_ierr)   ! PHASE 18 RAD_density
         ierr = max(ierr, cldprmc_ierr)
"""
lw = once(lw, ka_old, ka_new, "L2 KA site")
lw = once(lw, "!$acc   private(ncbands_d, laytrop_d, cldprmc_ierr) reduction(max:ierr)\n",
          "!$acc   private(cldprmc_ierr) reduction(max:ierr)\n", "L2 KA private")
lw = once(lw, call_taumol + "\n",
          "         call rlw_kc_col(nlayers, lay3, iplon)   ! PHASE 18 RAD_density\n", "L2 KC site")

lw = once(lw, "      end subroutine rtrnmc_gpt\n", "      end subroutine rtrnmc_gpt\n" + wrappers, "L2 insert")

# L3 -----------------------------------------------------------------------------------------
old_pro_lw = """      Zo_inv(:) = 1._rb / decorr_len(:)

! Ensure that cloud fractions are in bounds
      do ilev = 1, nlay
         do i = 1, ncol
            cldf(i,ilev) = cld(i,ilev)
            if (cldf(i,ilev) < cldmin) then
               cldf(i,ilev) = 0._rb
            endif
         enddo
      enddo

! ----- Create seed  --------

! Advance randum number generator by changeseed values
      if (irng.eq.0) then
! For kissvec, create a seed that depends on the state of the columns. Maybe not the best way, but it works.
! Must use pmid from bottom four layers.
         do i=1,ncol
            if (pmid(i,1).lt.pmid(i,2)) then
!              PHASE RRTMG: was `stop`. Not executable on the device; the host raises it.
               ierr = 2
               return
            endif
            seed1(i) = (pmid(i,1) - int(pmid(i,1)))  * 1000000000_im
            seed2(i) = (pmid(i,2) - int(pmid(i,2)))  * 1000000000_im
            seed3(i) = (pmid(i,3) - int(pmid(i,3)))  * 1000000000_im
            seed4(i) = (pmid(i,4) - int(pmid(i,4)))  * 1000000000_im
          enddo
         do i=1,iseed
            call kissvec(seed1, seed2, seed3, seed4, rand_num)
         enddo
"""
new_pro_lw = """      Zo_inv(:) = 1._rb / decorr_len(:)

! PHASE 18 RAD_density: the cloud-fraction clamp, the KISS seeds and the iseed advance run ON THE
! DEVICE. On the host they read `cld` and `pmid`, both last written by device kernels, and wrote
! `cldf`/`seed*`, which the walk kernel below reads on the device: a managed-page round trip per
! chunk with no CUDA API call in it -- 25.2 ms/call of GPU idle before the walk kernel (nsys
! 7612797, N16, 5 km rank 0). Same statements per element; the advance is kissvec's body per
! column (kissvec_s, character-for-character the same update); rand_num was never read after it.
! Error path: ierr = 2 if ANY column fails the pmid check (was: the first one), then return.
! Ensure that cloud fractions are in bounds
!$acc parallel loop gang vector collapse(2) copyin(cld(1:ncol,1:nlay)) copyout(cldf)
      do ilev = 1, nlay
         do i = 1, ncol
            cldf(i,ilev) = cld(i,ilev)
            if (cldf(i,ilev) < cldmin) then
               cldf(i,ilev) = 0._rb
            endif
         enddo
      enddo

! ----- Create seed  --------

! Advance randum number generator by changeseed values
      if (irng.eq.0) then
! For kissvec, create a seed that depends on the state of the columns. Maybe not the best way, but it works.
! Must use pmid from bottom four layers.
         seed_ierr = 0
!$acc parallel loop gang vector copyin(pmid(1:ncol,1:4)) copyout(seed1, seed2, seed3, seed4) &
!$acc   private(iadv, rnum_adv) reduction(max:seed_ierr)
         do i=1,ncol
            if (pmid(i,1).lt.pmid(i,2)) then
!              PHASE RRTMG: was `stop`. Not executable on the device; the host raises it.
               seed_ierr = 2
            endif
            seed1(i) = (pmid(i,1) - int(pmid(i,1)))  * 1000000000_im
            seed2(i) = (pmid(i,2) - int(pmid(i,2)))  * 1000000000_im
            seed3(i) = (pmid(i,3) - int(pmid(i,3)))  * 1000000000_im
            seed4(i) = (pmid(i,4) - int(pmid(i,4)))  * 1000000000_im
!$acc loop seq
            do iadv=1,iseed
               call kissvec_s(seed1(i), seed2(i), seed3(i), seed4(i), rnum_adv)
            enddo
         enddo
         if (seed_ierr .ne. 0) then
            ierr = seed_ierr
            return
         endif
"""
lw = once_ws(lw, old_pro_lw, new_pro_lw, "L3 prologue")
lw = once(lw, "      integer(kind=im) :: ilev, isubcol, i, n         ! indices\n",
          "      integer(kind=im) :: ilev, isubcol, i, n         ! indices\n"
          "      integer(kind=im) :: iadv, seed_ierr             ! PHASE 18 RAD_density: device seed advance\n"
          "      real(kind=rb)    :: rnum_adv                    ! PHASE 18 RAD_density: discarded draw\n",
          "L3 decl")
(PHYS / "module_ra_rrtmg_lw.F").write_text(lw)

# ------------------------------------------------------------------------------------------ SW
sw = (ORIG / "module_ra_rrtmg_sw.F").read_text()
old_pro_sw = """      Zo_inv(:) = 1._rb / decorr_len(:)

! Ensure that cloud fractions are in bounds
      do ilev = 1, nlay
         do i = 1, ncol
            cldf(i,ilev) = cld(i,ilev)
            if (cldf(i,ilev) < cldmin) then
               cldf(i,ilev) = 0._rb
            endif
         enddo
      enddo

! ----- Create seed  --------

! Advance randum number generator by changeseed values
      if (irng.eq.0) then
! For kissvec, create a seed that depends on the state of the columns. Maybe not the best way, but it works.
! Must use pmid from bottom four layers.
         do i=1,ncol
            if (pmid(i,1).lt.pmid(i,2)) then
               stop 'MCICA_SUBCOL: KISSVEC SEED GENERATOR REQUIRES PMID FROM BOTTOM FOUR LAYERS.'
            endif
            seed1(i) = (pmid(i,1) - int(pmid(i,1)))  * 1000000000_im
            seed2(i) = (pmid(i,2) - int(pmid(i,2)))  * 1000000000_im
            seed3(i) = (pmid(i,3) - int(pmid(i,3)))  * 1000000000_im
            seed4(i) = (pmid(i,4) - int(pmid(i,4)))  * 1000000000_im
          enddo
         do i=1,iseed
            call kissvec(seed1, seed2, seed3, seed4, rand_num)
         enddo
"""
new_pro_sw = """      Zo_inv(:) = 1._rb / decorr_len(:)

! PHASE 18 RAD_density: clamp, seeds and iseed advance ON THE DEVICE, as in the LW generator
! (5.5 ms/call of GPU idle before the walk kernel on the host version, nsys 7612797 N16 5 km).
! The `stop` is raised on the host after the kernel if any column fails the pmid check.
! Ensure that cloud fractions are in bounds
!$acc parallel loop gang vector collapse(2) copyin(cld(1:ncol,1:nlay)) copyout(cldf)
      do ilev = 1, nlay
         do i = 1, ncol
            cldf(i,ilev) = cld(i,ilev)
            if (cldf(i,ilev) < cldmin) then
               cldf(i,ilev) = 0._rb
            endif
         enddo
      enddo

! ----- Create seed  --------

! Advance randum number generator by changeseed values
      if (irng.eq.0) then
! For kissvec, create a seed that depends on the state of the columns. Maybe not the best way, but it works.
! Must use pmid from bottom four layers.
         seed_ierr = 0
!$acc parallel loop gang vector copyin(pmid(1:ncol,1:4)) copyout(seed1, seed2, seed3, seed4) &
!$acc   private(iadv, rnum_adv) reduction(max:seed_ierr)
         do i=1,ncol
            if (pmid(i,1).lt.pmid(i,2)) then
               seed_ierr = 1
            endif
            seed1(i) = (pmid(i,1) - int(pmid(i,1)))  * 1000000000_im
            seed2(i) = (pmid(i,2) - int(pmid(i,2)))  * 1000000000_im
            seed3(i) = (pmid(i,3) - int(pmid(i,3)))  * 1000000000_im
            seed4(i) = (pmid(i,4) - int(pmid(i,4)))  * 1000000000_im
!$acc loop seq
            do iadv=1,iseed
               call kissvec_s(seed1(i), seed2(i), seed3(i), seed4(i), rnum_adv)
            enddo
         enddo
         if (seed_ierr .ne. 0) then
               stop 'MCICA_SUBCOL: KISSVEC SEED GENERATOR REQUIRES PMID FROM BOTTOM FOUR LAYERS.'
         endif
"""
sw = once_ws(sw, old_pro_sw, new_pro_sw, "S3 prologue")
sw = once(sw, "      integer(kind=im) :: ilev, isubcol, i, n, ngbm    ! indices\n",
          "      integer(kind=im) :: ilev, isubcol, i, n, ngbm    ! indices\n"
          "      integer(kind=im) :: iadv, seed_ierr              ! PHASE 18 RAD_density: device seed advance\n"
          "      real(kind=rb)    :: rnum_adv                     ! PHASE 18 RAD_density: discarded draw\n",
          "S3 decl")
(PHYS / "module_ra_rrtmg_sw.F").write_text(sw)
print("rad1_edit: OK")
