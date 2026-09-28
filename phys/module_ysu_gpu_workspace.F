!WRF:MODEL_LAYER:PHYSICS
!
!=================================================================================================
!  YSU GPU SCRATCH POOL  (phase 13, P1a)
!
!  WHY THIS EXISTS.  bl_ysu_col declares its working vectors with bounds kts:kte / kms:kme.
!  Those bounds are dummy arguments, so every one of them is an AUTOMATIC array, and in a
!  `routine seq` device call each is allocated from the CUDA device heap on entry.  The compiled
!  column routine carries 62 malloc/free pairs, 57 of them before the first physics statement;
!  at 15,625 columns per 125x125 tile that is ~0.89 million device allocations per kernel launch.
!  Measured: the YSU kernel runs 17.699 s/launch, 92.7% of all kernel time in the step, and a
!  probe that removes those allocations by fixing the vertical extent at compile time cuts it to
!  0.020 s/launch (phase0 gate P0.5, diagnostics/ysu_heap_probe_20260915/P05_RESULTS.md).
!  That probe is a diagnostic only -- it hardcodes the vertical size.  This pool is the real fix:
!  allocate once on the host, keep one slot per concurrent column, reuse across steps.
!
!  MECHANISM.  Module allocatables marked `!$acc declare create`.  The OpenACC runtime mirrors
!  the device copy automatically on host allocate/deallocate.  This follows
!  rrtmg_lw_alloc_scratch in phys/module_ra_rrtmg_lw.F, which is the working precedent in this
!  tree, and deliberately does NOT hand-manage device memory.  That module records why:
!
!      the explicit `!$acc enter data create` that used to follow the allocates was redundant,
!      and on the grow-on-demand path it left the device mapping inconsistent.  The kernel then
!      died with CUDA_ERROR_LAUNCH_FAILED (often invalid pointer dereference).
!      Let declare-create do the mirroring; do not hand-manage it.
!
!  So: no cudaMalloc, no C binding, no explicit enter/exit data, no device-identity logic.
!  Module allocatables are per-process, so each MPI rank owns its own pool by construction.
!
!  SLOT DISCIPLINE.  The slot index is the FIRST dimension: adjacent threads own adjacent slots for coalescing.  Every
!  CONCURRENTLY EXECUTING column must hold a distinct slot.  Do not map an unrestricted GPU
!  launch onto mod(thread_id, nslot): live columns would overwrite each other.  If a tile has
!  more columns than slots, the caller must process disjoint batches.
!
!  INITIALISATION IS THE CALLER'S JOB, AND IT MATTERS MORE HERE THAN WITH AUTOMATIC ARRAYS.
!  A reused slot holds the PREVIOUS column's values -- plausible-looking data, not obvious junk.
!  Any element that bl_ysu_col reads before writing therefore changes meaning when the pool is
!  introduced.  Whether the current automatic-array code has such a read is under investigation
!  (hypothesis H1 in the P0.5 follow-up); ysu_ws_zero_slot below exists so the caller can make
!  the behaviour explicit and deterministic either way.  Do not remove it without that answer.
!=================================================================================================
MODULE module_ysu_gpu_workspace

   use ccpp_kind_types, only : kind_phys

   IMPLICIT NONE
   PRIVATE

   PUBLIC :: ysu_mul_rounded
   PUBLIC :: ysu_ws_alloc, ysu_ws_free, ysu_ws_nslot, ysu_ws_levels, ysu_ws_bytes, &
             ysu_ws_zero_slot, ysu_ws_alloc_staged
!  Y-track (phase 18): arrays of the staged GPU path bl_ysu_gpu_staged (see below).
   PUBLIC :: ws_dtodsd, ws_h_au, ws_h_al, ws_h_ad, ws_h_f, ws_h_r, ws_h_dsdz, ws_h_aul,        &
             ws_q_au, ws_q_al, ws_q_ad, ws_q_adv, ws_q_f, ws_q_r, ws_q_dsdz, ws_q_aul,        &
             ws_qc_f, ws_qc_aul, ws_qi_f, ws_qi_aul,                                          &
             ws_m_au, ws_m_al, ws_m_ad, ws_m_ad1, ws_m_f1, ws_m_f2, ws_m_r1, ws_m_r2,         &
             ws_m_dsdzu, ws_m_dsdzv, ws_m_aulu, ws_m_aulv,                                    &
             ws_s_kpbl, ws_s_pblflg, ws_s_sfcflg, ws_s_cloudflg,                              &
             ws_s_hpbl, ws_s_delta, ws_s_zl1, ws_s_ust3, ws_s_wstar3, ws_s_wstar3_2,          &
             ws_s_zol1, ws_s_phih, ws_s_phim, ws_s_we, ws_s_hgamt, ws_s_hgamu, ws_s_hgamv,    &
             ws_s_hfxpbl, ws_s_qfxpbl, ws_s_ufxpbl, ws_s_vfxpbl, ws_s_prpbl,                  &
             ws_s_sflux, ws_s_wspd1, ws_s_rhox, ws_s_uoxl, ws_s_voxl
   PUBLIC :: ws_thx, ws_thvx, ws_thlix, ws_del, ws_dza, ws_dzq, ws_xkzom, ws_xkzoh, ws_za,   &
             ws_xkzh, ws_xkzm, ws_xkzq, ws_f1, ws_f2, ws_r1, ws_r2, ws_ad, ws_au, ws_cu,     &
             ws_al, ws_zfac, ws_rhox2, ws_hgamt2, ws_ad1, ws_adv,                            &
             ws_wscalek, ws_wscalek2, ws_xkzml, ws_xkzhl, ws_zfacent, ws_entfac, ws_qcxl,    &
             ws_qixl, ws_fric, ws_tke_ysu, ws_el_ysu, ws_shear_ysu, ws_buoy_ysu,             &
             ws_a_u2d, ws_a_v2d, ws_a_t2d, ws_a_q2d, ws_a_e2d,                               &
             ws_b_u2d, ws_b_v2d, ws_b_t2d, ws_b_q2d, ws_b_e2d,                               &
             ws_sfk2d, ws_vlk2d, ws_dlu2d, ws_dlg2d,                                         &
             ws_thvx_1d, ws_tke_1d, ws_dzq_1d, ws_zq, ws_zq_1d, ws_aul

!  Current pool geometry.  ysu_ws_nslot = 0 means "not allocated".
   integer, save :: ysu_ws_nslot  = 0      ! concurrent column slots
   integer, save :: ysu_ws_nlev   = 0      ! N  = kte-kts+1
   integer, save :: ysu_ws_nlevm  = 0      ! Nm = kme-kms+1
!  Which array set is allocated: 0 none, 1 = bl_ysu_col set (ysu_ws_alloc), 2 = staged set
!  (ysu_ws_alloc_staged).  The 29 arrays shared by both sets are listed in ysu_ws_alloc_mode.
   integer, save :: ysu_ws_mode   = 0

!  The 55 level vectors of bl_ysu_col, dimension (N, nslot).
   real(kind=kind_phys), allocatable, save ::                                                &
      ws_thx(:,:), ws_thvx(:,:), ws_thlix(:,:), ws_del(:,:), ws_dza(:,:), ws_dzq(:,:),       &
      ws_xkzom(:,:), ws_xkzoh(:,:), ws_za(:,:),                                              &
      ws_xkzh(:,:), ws_xkzm(:,:), ws_xkzq(:,:), ws_f1(:,:), ws_f2(:,:), ws_r1(:,:),          &
      ws_r2(:,:), ws_ad(:,:), ws_au(:,:), ws_cu(:,:), ws_al(:,:), ws_zfac(:,:),              &
      ws_rhox2(:,:), ws_hgamt2(:,:), ws_ad1(:,:), ws_adv(:,:),                               &
      ws_wscalek(:,:), ws_wscalek2(:,:), ws_xkzml(:,:), ws_xkzhl(:,:), ws_zfacent(:,:),      &
      ws_entfac(:,:), ws_qcxl(:,:), ws_qixl(:,:),                                            &
      ws_fric(:,:), ws_tke_ysu(:,:), ws_el_ysu(:,:), ws_shear_ysu(:,:), ws_buoy_ysu(:,:),    &
      ws_a_u2d(:,:), ws_a_v2d(:,:), ws_a_t2d(:,:), ws_a_q2d(:,:), ws_a_e2d(:,:),             &
      ws_b_u2d(:,:), ws_b_v2d(:,:), ws_b_t2d(:,:), ws_b_q2d(:,:), ws_b_e2d(:,:),             &
      ws_sfk2d(:,:), ws_vlk2d(:,:), ws_dlu2d(:,:), ws_dlg2d(:,:),                            &
      ws_thvx_1d(:,:), ws_tke_1d(:,:), ws_dzq_1d(:,:)
!$acc declare create(ws_thx, ws_thvx, ws_thlix, ws_del, ws_dza, ws_dzq, ws_xkzom, ws_xkzoh,  &
!$acc                ws_za, ws_xkzh, ws_xkzm, ws_xkzq, ws_f1, ws_f2, ws_r1, ws_r2, ws_ad,    &
!$acc                ws_au, ws_cu, ws_al, ws_zfac, ws_rhox2, ws_hgamt2, ws_ad1, ws_adv,      &
!$acc                ws_wscalek, ws_wscalek2, ws_xkzml, ws_xkzhl, ws_zfacent, ws_entfac,     &
!$acc                ws_qcxl, ws_qixl, ws_fric, ws_tke_ysu, ws_el_ysu, ws_shear_ysu,         &
!$acc                ws_buoy_ysu, ws_a_u2d, ws_a_v2d, ws_a_t2d, ws_a_q2d, ws_a_e2d,          &
!$acc                ws_b_u2d, ws_b_v2d, ws_b_t2d, ws_b_q2d, ws_b_e2d, ws_sfk2d, ws_vlk2d,   &
!$acc                ws_dlu2d, ws_dlg2d, ws_thvx_1d, ws_tke_1d, ws_dzq_1d)

!  zq is declared kms:kme (Nm), zq_1d is kts:kte+1 (N+1), and aul belongs to the scalar
!  tridiagonal solver tridin_ysu_col.  One aul per column is enough: the heat, vapour, cloud
!  liquid, cloud ice and tracer solves are SEQUENTIAL within a column.
   real(kind=kind_phys), allocatable, save :: ws_zq(:,:), ws_zq_1d(:,:), ws_aul(:,:)
!$acc declare create(ws_zq, ws_zq_1d, ws_aul)

!  Y-track staged path.  Level arrays (nslot, N): one set per tridiagonal system so the
!  heat, vapour, cloud water, cloud ice, u and v solves can run concurrently, plus the
!  per-level values that cross a kernel boundary (dtodsd and the pbl-branch dsdz terms).
   real(kind=kind_phys), allocatable, save ::                                                &
      ws_dtodsd(:,:),                                                                        &
      ws_h_au(:,:), ws_h_al(:,:), ws_h_ad(:,:), ws_h_f(:,:), ws_h_r(:,:), ws_h_dsdz(:,:),    &
      ws_h_aul(:,:),                                                                         &
      ws_q_au(:,:), ws_q_al(:,:), ws_q_ad(:,:), ws_q_adv(:,:), ws_q_f(:,:), ws_q_r(:,:),     &
      ws_q_dsdz(:,:), ws_q_aul(:,:),                                                         &
      ws_qc_f(:,:), ws_qc_aul(:,:), ws_qi_f(:,:), ws_qi_aul(:,:),                            &
      ws_m_au(:,:), ws_m_al(:,:), ws_m_ad(:,:), ws_m_ad1(:,:), ws_m_f1(:,:), ws_m_f2(:,:),   &
      ws_m_r1(:,:), ws_m_r2(:,:), ws_m_dsdzu(:,:), ws_m_dsdzv(:,:), ws_m_aulu(:,:),          &
      ws_m_aulv(:,:)
!$acc declare create(ws_dtodsd, ws_h_au, ws_h_al, ws_h_ad, ws_h_f, ws_h_r, ws_h_dsdz,        &
!$acc                ws_h_aul, ws_q_au, ws_q_al, ws_q_ad, ws_q_adv, ws_q_f, ws_q_r,          &
!$acc                ws_q_dsdz, ws_q_aul, ws_qc_f, ws_qc_aul, ws_qi_f, ws_qi_aul,            &
!$acc                ws_m_au, ws_m_al, ws_m_ad, ws_m_ad1, ws_m_f1, ws_m_f2, ws_m_r1,         &
!$acc                ws_m_r2, ws_m_dsdzu, ws_m_dsdzv, ws_m_aulu, ws_m_aulv)
!  Per-column scalars (nslot) produced by the column pbl-height stage and read by later stages.
   integer, allocatable, save :: ws_s_kpbl(:)
   logical, allocatable, save :: ws_s_pblflg(:), ws_s_sfcflg(:), ws_s_cloudflg(:)
   real(kind=kind_phys), allocatable, save ::                                                &
      ws_s_hpbl(:), ws_s_delta(:), ws_s_zl1(:), ws_s_ust3(:), ws_s_wstar3(:),                &
      ws_s_wstar3_2(:), ws_s_zol1(:), ws_s_phih(:), ws_s_phim(:), ws_s_we(:), ws_s_hgamt(:), &
      ws_s_hgamu(:), ws_s_hgamv(:), ws_s_hfxpbl(:), ws_s_qfxpbl(:), ws_s_ufxpbl(:),          &
      ws_s_vfxpbl(:), ws_s_prpbl(:), ws_s_sflux(:), ws_s_wspd1(:), ws_s_rhox(:),             &
      ws_s_uoxl(:), ws_s_voxl(:)
!$acc declare create(ws_s_kpbl, ws_s_pblflg, ws_s_sfcflg, ws_s_cloudflg, ws_s_hpbl,          &
!$acc                ws_s_delta, ws_s_zl1, ws_s_ust3, ws_s_wstar3, ws_s_wstar3_2, ws_s_zol1, &
!$acc                ws_s_phih, ws_s_phim, ws_s_we, ws_s_hgamt, ws_s_hgamu, ws_s_hgamv,      &
!$acc                ws_s_hfxpbl, ws_s_qfxpbl, ws_s_ufxpbl, ws_s_vfxpbl, ws_s_prpbl,         &
!$acc                ws_s_sflux, ws_s_wspd1, ws_s_rhox, ws_s_uoxl, ws_s_voxl)

CONTAINS

!-------------------------------------------------------------------------------------------------
!  Phase 19: a*b rounded to kind_phys before the caller uses it.  Lives in this file (not in
!  bl_ysu.F90) so the caller cannot inline it and fuse the product into a following add (FFMA);
!  the staged YSU path needs the same separately rounded 5*ust3 that bl_ysu_col gets.
   real(kind=kind_phys) function ysu_mul_rounded(a, b)
!$acc routine seq
      real(kind=kind_phys), intent(in) :: a, b
      ysu_mul_rounded = a*b
   end function ysu_mul_rounded

!-------------------------------------------------------------------------------------------------
!  Size the pool.  nlev = kte-kts+1, nlevm = kme-kms+1, nslot = concurrent columns required.
!  Grow-on-demand, exactly as rrtmg_lw_alloc_scratch does: return untouched if the geometry
!  already fits.  When it does not, deallocate EVERY array before reallocating -- RRTMG records
!  that omitting even the per-column scalars made the grow path die with
!  "ALLOCATE: array already allocated".
!-------------------------------------------------------------------------------------------------
   subroutine ysu_ws_alloc(nlev, nlevm, nslot)
      integer, intent(in) :: nlev, nlevm, nslot
      call ysu_ws_alloc_mode(nlev, nlevm, nslot, 1)
   end subroutine ysu_ws_alloc

!  Y-track: the staged GPU path needs the 29 shared arrays plus its own set, not the 29
!  arrays only bl_ysu_col uses.  Net pool size is 61 level arrays instead of 58.
   subroutine ysu_ws_alloc_staged(nlev, nlevm, nslot)
      integer, intent(in) :: nlev, nlevm, nslot
      call ysu_ws_alloc_mode(nlev, nlevm, nslot, 2)
   end subroutine ysu_ws_alloc_staged

   subroutine ysu_ws_alloc_mode(nlev, nlevm, nslot, mode)
      integer, intent(in) :: nlev, nlevm, nslot, mode

      if (nlev <= 0 .or. nlevm <= 0 .or. nslot <= 0) return
      if (nlevm < nlev + 1) return          ! zq must cover the kte+1 interface

      if (ysu_ws_mode /= 0) then
         if (ysu_ws_mode == mode .and. ysu_ws_nlev == nlev .and. ysu_ws_nlevm == nlevm .and. &
             ysu_ws_nslot >= nslot) return
         call ysu_ws_free()
      endif

!     Shared by both sets.
      allocate(ws_thx(nslot,nlev),      ws_thvx(nslot,nlev),     ws_thlix(nslot,nlev))
      allocate(ws_del(nslot,nlev),      ws_dza(nslot,nlev),      ws_dzq(nslot,nlev))
      allocate(ws_xkzom(nslot,nlev),    ws_xkzoh(nslot,nlev),    ws_za(nslot,nlev))
      allocate(ws_xkzh(nslot,nlev),     ws_xkzm(nslot,nlev),     ws_xkzq(nslot,nlev))
      allocate(ws_zfac(nslot,nlev))
      allocate(ws_rhox2(nslot,nlev),    ws_hgamt2(nslot,nlev))
      allocate(ws_wscalek(nslot,nlev),  ws_wscalek2(nslot,nlev))
      allocate(ws_xkzml(nslot,nlev),    ws_xkzhl(nslot,nlev),    ws_zfacent(nslot,nlev))
      allocate(ws_entfac(nslot,nlev),   ws_qcxl(nslot,nlev),     ws_qixl(nslot,nlev))
      allocate(ws_fric(nslot,nlev),     ws_tke_ysu(nslot,nlev),  ws_el_ysu(nslot,nlev))
      allocate(ws_shear_ysu(nslot,nlev),ws_buoy_ysu(nslot,nlev))
      allocate(ws_zq(nslot,nlevm))

      if (mode == 1) then
         allocate(ws_f1(nslot,nlev),       ws_f2(nslot,nlev),       ws_r1(nslot,nlev))
         allocate(ws_r2(nslot,nlev),       ws_ad(nslot,nlev),       ws_au(nslot,nlev))
         allocate(ws_cu(nslot,nlev),       ws_al(nslot,nlev))
         allocate(ws_ad1(nslot,nlev),      ws_adv(nslot,nlev))
         allocate(ws_a_u2d(nslot,nlev),    ws_a_v2d(nslot,nlev),    ws_a_t2d(nslot,nlev))
         allocate(ws_a_q2d(nslot,nlev),    ws_a_e2d(nslot,nlev))
         allocate(ws_b_u2d(nslot,nlev),    ws_b_v2d(nslot,nlev),    ws_b_t2d(nslot,nlev))
         allocate(ws_b_q2d(nslot,nlev),    ws_b_e2d(nslot,nlev))
         allocate(ws_sfk2d(nslot,nlev),    ws_vlk2d(nslot,nlev),    ws_dlu2d(nslot,nlev))
         allocate(ws_dlg2d(nslot,nlev))
         allocate(ws_thvx_1d(nslot,nlev),  ws_tke_1d(nslot,nlev),   ws_dzq_1d(nslot,nlev))
         allocate(ws_zq_1d(nslot,nlev+1))
         allocate(ws_aul(nslot,nlev))
      else
         allocate(ws_dtodsd(nslot,nlev))
         allocate(ws_h_au(nslot,nlev), ws_h_al(nslot,nlev), ws_h_ad(nslot,nlev))
         allocate(ws_h_f(nslot,nlev),  ws_h_r(nslot,nlev),  ws_h_dsdz(nslot,nlev))
         allocate(ws_h_aul(nslot,nlev))
         allocate(ws_q_au(nslot,nlev), ws_q_al(nslot,nlev), ws_q_ad(nslot,nlev))
         allocate(ws_q_adv(nslot,nlev), ws_q_f(nslot,nlev), ws_q_r(nslot,nlev))
         allocate(ws_q_dsdz(nslot,nlev), ws_q_aul(nslot,nlev))
         allocate(ws_qc_f(nslot,nlev), ws_qc_aul(nslot,nlev))
         allocate(ws_qi_f(nslot,nlev), ws_qi_aul(nslot,nlev))
         allocate(ws_m_au(nslot,nlev), ws_m_al(nslot,nlev), ws_m_ad(nslot,nlev))
         allocate(ws_m_ad1(nslot,nlev), ws_m_f1(nslot,nlev), ws_m_f2(nslot,nlev))
         allocate(ws_m_r1(nslot,nlev), ws_m_r2(nslot,nlev))
         allocate(ws_m_dsdzu(nslot,nlev), ws_m_dsdzv(nslot,nlev))
         allocate(ws_m_aulu(nslot,nlev), ws_m_aulv(nslot,nlev))
         allocate(ws_s_kpbl(nslot), ws_s_pblflg(nslot), ws_s_sfcflg(nslot), ws_s_cloudflg(nslot))
         allocate(ws_s_hpbl(nslot), ws_s_delta(nslot), ws_s_zl1(nslot), ws_s_ust3(nslot))
         allocate(ws_s_wstar3(nslot), ws_s_wstar3_2(nslot), ws_s_zol1(nslot), ws_s_phih(nslot))
         allocate(ws_s_phim(nslot), ws_s_we(nslot), ws_s_hgamt(nslot), ws_s_hgamu(nslot))
         allocate(ws_s_hgamv(nslot), ws_s_hfxpbl(nslot), ws_s_qfxpbl(nslot), ws_s_ufxpbl(nslot))
         allocate(ws_s_vfxpbl(nslot), ws_s_prpbl(nslot), ws_s_sflux(nslot), ws_s_wspd1(nslot))
         allocate(ws_s_rhox(nslot), ws_s_uoxl(nslot), ws_s_voxl(nslot))
      endif

      ysu_ws_nlev  = nlev
      ysu_ws_nlevm = nlevm
      ysu_ws_nslot = nslot
      ysu_ws_mode  = mode

   end subroutine ysu_ws_alloc_mode

!-------------------------------------------------------------------------------------------------
   subroutine ysu_ws_free()
      if (ysu_ws_mode == 0) return
      deallocate(ws_thx, ws_thvx, ws_thlix, ws_del, ws_dza, ws_dzq, ws_xkzom, ws_xkzoh, ws_za)
      deallocate(ws_xkzh, ws_xkzm, ws_xkzq, ws_zfac, ws_rhox2, ws_hgamt2)
      deallocate(ws_wscalek, ws_wscalek2, ws_xkzml, ws_xkzhl, ws_zfacent, ws_entfac,          &
                 ws_qcxl, ws_qixl)
      deallocate(ws_fric, ws_tke_ysu, ws_el_ysu, ws_shear_ysu, ws_buoy_ysu)
      deallocate(ws_zq)
      if (ysu_ws_mode == 1) then
         deallocate(ws_f1, ws_f2, ws_r1, ws_r2, ws_ad, ws_au, ws_cu, ws_al, ws_ad1, ws_adv)
         deallocate(ws_a_u2d, ws_a_v2d, ws_a_t2d, ws_a_q2d, ws_a_e2d)
         deallocate(ws_b_u2d, ws_b_v2d, ws_b_t2d, ws_b_q2d, ws_b_e2d)
         deallocate(ws_sfk2d, ws_vlk2d, ws_dlu2d, ws_dlg2d)
         deallocate(ws_thvx_1d, ws_tke_1d, ws_dzq_1d)
         deallocate(ws_zq_1d, ws_aul)
      else
         deallocate(ws_dtodsd, ws_h_au, ws_h_al, ws_h_ad, ws_h_f, ws_h_r, ws_h_dsdz, ws_h_aul)
         deallocate(ws_q_au, ws_q_al, ws_q_ad, ws_q_adv, ws_q_f, ws_q_r, ws_q_dsdz, ws_q_aul)
         deallocate(ws_qc_f, ws_qc_aul, ws_qi_f, ws_qi_aul)
         deallocate(ws_m_au, ws_m_al, ws_m_ad, ws_m_ad1, ws_m_f1, ws_m_f2, ws_m_r1, ws_m_r2)
         deallocate(ws_m_dsdzu, ws_m_dsdzv, ws_m_aulu, ws_m_aulv)
         deallocate(ws_s_kpbl, ws_s_pblflg, ws_s_sfcflg, ws_s_cloudflg)
         deallocate(ws_s_hpbl, ws_s_delta, ws_s_zl1, ws_s_ust3, ws_s_wstar3, ws_s_wstar3_2)
         deallocate(ws_s_zol1, ws_s_phih, ws_s_phim, ws_s_we, ws_s_hgamt, ws_s_hgamu)
         deallocate(ws_s_hgamv, ws_s_hfxpbl, ws_s_qfxpbl, ws_s_ufxpbl, ws_s_vfxpbl, ws_s_prpbl)
         deallocate(ws_s_sflux, ws_s_wspd1, ws_s_rhox, ws_s_uoxl, ws_s_voxl)
      endif
      ysu_ws_nlev  = 0
      ysu_ws_nlevm = 0
      ysu_ws_nslot = 0
      ysu_ws_mode  = 0
   end subroutine ysu_ws_free

!-------------------------------------------------------------------------------------------------
!  Zero one slot, on the device, from inside a kernel.  `!$acc routine seq` so the column loop
!  can call it per column.  See the initialisation note in the module header: with a reused pool
!  a slot is NOT fresh, and any read-before-write in bl_ysu_col silently inherits the previous
!  column's value.  Cost is 58*N stores per column; measure before deciding to call it
!  selectively rather than assuming it is free.
!-------------------------------------------------------------------------------------------------
   subroutine ysu_ws_zero_slot(s, nlev, nlevm)
!$acc routine seq
      integer, intent(in) :: s, nlev, nlevm
      integer :: k
      do k = 1, nlev
         ws_thx(s,k)=0.; ws_thvx(s,k)=0.; ws_thlix(s,k)=0.; ws_del(s,k)=0.; ws_dza(s,k)=0.
         ws_dzq(s,k)=0.; ws_xkzom(s,k)=0.; ws_xkzoh(s,k)=0.; ws_za(s,k)=0.; ws_xkzh(s,k)=0.
         ws_xkzm(s,k)=0.; ws_xkzq(s,k)=0.; ws_f1(s,k)=0.; ws_f2(s,k)=0.; ws_r1(s,k)=0.
         ws_r2(s,k)=0.; ws_ad(s,k)=0.; ws_au(s,k)=0.; ws_cu(s,k)=0.; ws_al(s,k)=0.
         ws_zfac(s,k)=0.; ws_rhox2(s,k)=0.; ws_hgamt2(s,k)=0.; ws_ad1(s,k)=0.; ws_adv(s,k)=0.
         ws_wscalek(s,k)=0.; ws_wscalek2(s,k)=0.; ws_xkzml(s,k)=0.; ws_xkzhl(s,k)=0.
         ws_zfacent(s,k)=0.; ws_entfac(s,k)=0.; ws_qcxl(s,k)=0.; ws_qixl(s,k)=0.
         ws_fric(s,k)=0.; ws_tke_ysu(s,k)=0.; ws_el_ysu(s,k)=0.; ws_shear_ysu(s,k)=0.
         ws_buoy_ysu(s,k)=0.
         ws_a_u2d(s,k)=0.; ws_a_v2d(s,k)=0.; ws_a_t2d(s,k)=0.; ws_a_q2d(s,k)=0.
         ws_a_e2d(s,k)=0.; ws_b_u2d(s,k)=0.; ws_b_v2d(s,k)=0.; ws_b_t2d(s,k)=0.
         ws_b_q2d(s,k)=0.; ws_b_e2d(s,k)=0.
         ws_sfk2d(s,k)=0.; ws_vlk2d(s,k)=0.; ws_dlu2d(s,k)=0.; ws_dlg2d(s,k)=0.
         ws_thvx_1d(s,k)=0.; ws_tke_1d(s,k)=0.; ws_dzq_1d(s,k)=0.
         ws_aul(s,k)=0.
      enddo
      do k = 1, nlevm
         ws_zq(s,k)=0.
      enddo
      do k = 1, nlev+1
         ws_zq_1d(s,k)=0.
      enddo
   end subroutine ysu_ws_zero_slot

!-------------------------------------------------------------------------------------------------
   integer function ysu_ws_nslot_get()
      ysu_ws_nslot_get = ysu_ws_nslot
   end function ysu_ws_nslot_get

   integer function ysu_ws_levels()
      ysu_ws_levels = ysu_ws_nlev
   end function ysu_ws_levels

!  Bytes currently held by the pool.  58 arrays of nlev, one of nlevm, one of nlev+1, per slot.
   function ysu_ws_bytes() result(nbytes)
      integer(kind=8) :: nbytes
      integer(kind=8) :: r
      r = int(storage_size(1.0_kind_phys)/8, kind=8)
      if (ysu_ws_nslot == 0) then
         nbytes = 0_8
      else if (ysu_ws_mode == 1) then
         nbytes = r * int(ysu_ws_nslot,8) *                                          &
                  ( 56_8*int(ysu_ws_nlev,8) + int(ysu_ws_nlevm,8) + int(ysu_ws_nlev+1,8) )
      else
!        mode 2: 28 shared + 32 staged level arrays, zq, and 27 per-column scalars.
         nbytes = r * int(ysu_ws_nslot,8) *                                          &
                  ( 60_8*int(ysu_ws_nlev,8) + int(ysu_ws_nlevm,8) + 27_8 )
      endif
   end function ysu_ws_bytes

END MODULE module_ysu_gpu_workspace
