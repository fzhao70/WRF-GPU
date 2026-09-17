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
!  SLOT DISCIPLINE.  The slot index is the LAST dimension of every array, matching RRTMG.  Every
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

   PUBLIC :: ysu_ws_alloc, ysu_ws_free, ysu_ws_nslot, ysu_ws_levels, ysu_ws_bytes, &
             ysu_ws_zero_slot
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

CONTAINS

!-------------------------------------------------------------------------------------------------
!  Size the pool.  nlev = kte-kts+1, nlevm = kme-kms+1, nslot = concurrent columns required.
!  Grow-on-demand, exactly as rrtmg_lw_alloc_scratch does: return untouched if the geometry
!  already fits.  When it does not, deallocate EVERY array before reallocating -- RRTMG records
!  that omitting even the per-column scalars made the grow path die with
!  "ALLOCATE: array already allocated".
!-------------------------------------------------------------------------------------------------
   subroutine ysu_ws_alloc(nlev, nlevm, nslot)
      integer, intent(in) :: nlev, nlevm, nslot

      if (nlev <= 0 .or. nlevm <= 0 .or. nslot <= 0) return
      if (nlevm < nlev + 1) return          ! zq must cover the kte+1 interface

      if (allocated(ws_thx)) then
         if (ysu_ws_nlev == nlev .and. ysu_ws_nlevm == nlevm .and. &
             ysu_ws_nslot >= nslot) return
         call ysu_ws_free()
      endif

      allocate(ws_thx(nlev,nslot),      ws_thvx(nlev,nslot),     ws_thlix(nlev,nslot))
      allocate(ws_del(nlev,nslot),      ws_dza(nlev,nslot),      ws_dzq(nlev,nslot))
      allocate(ws_xkzom(nlev,nslot),    ws_xkzoh(nlev,nslot),    ws_za(nlev,nslot))
      allocate(ws_xkzh(nlev,nslot),     ws_xkzm(nlev,nslot),     ws_xkzq(nlev,nslot))
      allocate(ws_f1(nlev,nslot),       ws_f2(nlev,nslot),       ws_r1(nlev,nslot))
      allocate(ws_r2(nlev,nslot),       ws_ad(nlev,nslot),       ws_au(nlev,nslot))
      allocate(ws_cu(nlev,nslot),       ws_al(nlev,nslot),       ws_zfac(nlev,nslot))
      allocate(ws_rhox2(nlev,nslot),    ws_hgamt2(nlev,nslot),   ws_ad1(nlev,nslot))
      allocate(ws_adv(nlev,nslot),      ws_wscalek(nlev,nslot),  ws_wscalek2(nlev,nslot))
      allocate(ws_xkzml(nlev,nslot),    ws_xkzhl(nlev,nslot),    ws_zfacent(nlev,nslot))
      allocate(ws_entfac(nlev,nslot),   ws_qcxl(nlev,nslot),     ws_qixl(nlev,nslot))
      allocate(ws_fric(nlev,nslot),     ws_tke_ysu(nlev,nslot),  ws_el_ysu(nlev,nslot))
      allocate(ws_shear_ysu(nlev,nslot),ws_buoy_ysu(nlev,nslot))
      allocate(ws_a_u2d(nlev,nslot),    ws_a_v2d(nlev,nslot),    ws_a_t2d(nlev,nslot))
      allocate(ws_a_q2d(nlev,nslot),    ws_a_e2d(nlev,nslot))
      allocate(ws_b_u2d(nlev,nslot),    ws_b_v2d(nlev,nslot),    ws_b_t2d(nlev,nslot))
      allocate(ws_b_q2d(nlev,nslot),    ws_b_e2d(nlev,nslot))
      allocate(ws_sfk2d(nlev,nslot),    ws_vlk2d(nlev,nslot),    ws_dlu2d(nlev,nslot))
      allocate(ws_dlg2d(nlev,nslot))
      allocate(ws_thvx_1d(nlev,nslot),  ws_tke_1d(nlev,nslot),   ws_dzq_1d(nlev,nslot))
      allocate(ws_zq(nlevm,nslot))
      allocate(ws_zq_1d(nlev+1,nslot))
      allocate(ws_aul(nlev,nslot))

      ysu_ws_nlev  = nlev
      ysu_ws_nlevm = nlevm
      ysu_ws_nslot = nslot

   end subroutine ysu_ws_alloc

!-------------------------------------------------------------------------------------------------
   subroutine ysu_ws_free()
      if (.not. allocated(ws_thx)) return
      deallocate(ws_thx, ws_thvx, ws_thlix, ws_del, ws_dza, ws_dzq, ws_xkzom, ws_xkzoh, ws_za)
      deallocate(ws_xkzh, ws_xkzm, ws_xkzq, ws_f1, ws_f2, ws_r1, ws_r2, ws_ad, ws_au, ws_cu,  &
                 ws_al, ws_zfac, ws_rhox2, ws_hgamt2, ws_ad1, ws_adv)
      deallocate(ws_wscalek, ws_wscalek2, ws_xkzml, ws_xkzhl, ws_zfacent, ws_entfac,          &
                 ws_qcxl, ws_qixl)
      deallocate(ws_fric, ws_tke_ysu, ws_el_ysu, ws_shear_ysu, ws_buoy_ysu)
      deallocate(ws_a_u2d, ws_a_v2d, ws_a_t2d, ws_a_q2d, ws_a_e2d)
      deallocate(ws_b_u2d, ws_b_v2d, ws_b_t2d, ws_b_q2d, ws_b_e2d)
      deallocate(ws_sfk2d, ws_vlk2d, ws_dlu2d, ws_dlg2d)
      deallocate(ws_thvx_1d, ws_tke_1d, ws_dzq_1d)
      deallocate(ws_zq, ws_zq_1d, ws_aul)
      ysu_ws_nlev  = 0
      ysu_ws_nlevm = 0
      ysu_ws_nslot = 0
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
         ws_thx(k,s)=0.; ws_thvx(k,s)=0.; ws_thlix(k,s)=0.; ws_del(k,s)=0.; ws_dza(k,s)=0.
         ws_dzq(k,s)=0.; ws_xkzom(k,s)=0.; ws_xkzoh(k,s)=0.; ws_za(k,s)=0.; ws_xkzh(k,s)=0.
         ws_xkzm(k,s)=0.; ws_xkzq(k,s)=0.; ws_f1(k,s)=0.; ws_f2(k,s)=0.; ws_r1(k,s)=0.
         ws_r2(k,s)=0.; ws_ad(k,s)=0.; ws_au(k,s)=0.; ws_cu(k,s)=0.; ws_al(k,s)=0.
         ws_zfac(k,s)=0.; ws_rhox2(k,s)=0.; ws_hgamt2(k,s)=0.; ws_ad1(k,s)=0.; ws_adv(k,s)=0.
         ws_wscalek(k,s)=0.; ws_wscalek2(k,s)=0.; ws_xkzml(k,s)=0.; ws_xkzhl(k,s)=0.
         ws_zfacent(k,s)=0.; ws_entfac(k,s)=0.; ws_qcxl(k,s)=0.; ws_qixl(k,s)=0.
         ws_fric(k,s)=0.; ws_tke_ysu(k,s)=0.; ws_el_ysu(k,s)=0.; ws_shear_ysu(k,s)=0.
         ws_buoy_ysu(k,s)=0.
         ws_a_u2d(k,s)=0.; ws_a_v2d(k,s)=0.; ws_a_t2d(k,s)=0.; ws_a_q2d(k,s)=0.
         ws_a_e2d(k,s)=0.; ws_b_u2d(k,s)=0.; ws_b_v2d(k,s)=0.; ws_b_t2d(k,s)=0.
         ws_b_q2d(k,s)=0.; ws_b_e2d(k,s)=0.
         ws_sfk2d(k,s)=0.; ws_vlk2d(k,s)=0.; ws_dlu2d(k,s)=0.; ws_dlg2d(k,s)=0.
         ws_thvx_1d(k,s)=0.; ws_tke_1d(k,s)=0.; ws_dzq_1d(k,s)=0.
         ws_aul(k,s)=0.
      enddo
      do k = 1, nlevm
         ws_zq(k,s)=0.
      enddo
      do k = 1, nlev+1
         ws_zq_1d(k,s)=0.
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
      else
         nbytes = r * int(ysu_ws_nslot,8) *                                          &
                  ( 56_8*int(ysu_ws_nlev,8) + int(ysu_ws_nlevm,8) + int(ysu_ws_nlev+1,8) )
      endif
   end function ysu_ws_bytes

END MODULE module_ysu_gpu_workspace
