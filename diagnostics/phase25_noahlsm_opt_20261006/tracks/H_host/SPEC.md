# H_host SPEC (phase 25, Noah LSM host-side levers T1, T2, T3, T5)

Tree: `tracks/H_host/tree/WRFV4.8.0` (copy of `base/tree`, production 46b9c755 + phase 24, binary 661d5e39).
All changes are logic/placement only; no arithmetic changes. Expected: wrfout byte identical to base.
Build via `infra/build.pbs`; staged binaries in `stage_T1/`, `stage_T12/` (separate tree copies) and the final in `bin/`.

## T1 `phys/module_sf_noahdrv.F`, SUBROUTINE lsm

1. Move the loop `DO NS=1,NSOIL / SLDPTH(NS)=DZS(NS) / ENDDO` (base line 781-783) from the routine entry to the
   start of the host fall-back, immediately before `JLOOP : DO J=jts,jte`. `NSOIL=num_soil_layers` stays where it is.
   Reason: the GPU path passes DZS to NOAH_COL and never reads SLDPTH (SLDPTH is used only at the SFLX / SFLX_GLACIAL
   calls and the debug prints in the fall-back loop); the host copy (`__c_mcopy4`) pulled the DZS page to the host each
   step and every land warp then GPU-faulted on it.
2. Replace the two host scans (IRR_CHAN scan, base ~846; glacier scan over XLAND/XICE/IVGTYP, base ~854-855) by one
   device reduction with the identical tests, executed only when NOAH_USE_GPU is still true:
   ```
      IF ( NOAH_USE_GPU ) THEN
         NOAH_FALLBACK_ANY = 0
         IF ( PRESENT(IRR_CHAN) ) THEN
   !$acc parallel loop gang vector collapse(2) reduction(max:NOAH_FALLBACK_ANY) if(.NOT. NOAH_ON_HOST)
            DO J = jts,jte
            DO I = its,ite
               IF ( IRR_CHAN(I,J) .NE. 0. ) NOAH_FALLBACK_ANY = 1
               IF ( (XLAND(I,J)-1.5) .LT. 0. .AND. XICE(I,J) .LT. XICE_THRESHOLD  &
                    .AND. IVGTYP(I,J) .EQ. ISICE ) NOAH_FALLBACK_ANY = 1
            ENDDO
            ENDDO
         ELSE
   !$acc (same directive)
            (same loop without the IRR_CHAN line)
         ENDIF
         IF ( NOAH_FALLBACK_ANY .NE. 0 ) NOAH_USE_GPU = .FALSE.
      ENDIF
   ```
   `INTEGER :: NOAH_FALLBACK_ANY` declared with the other NOAH_* locals. Semantics identical to base: the tile goes to
   the host fall-back iff (base conditions) or any IRR_CHAN /= 0 (NaN counts, as in base) or any glacier column.
   The PRESENT() test stays on the host (an absent optional cannot be referenced in a kernel).
   `if(.NOT. NOAH_ON_HOST)` keeps the -DNOAH_HOST_ONLY isolation build on the host.

## T2 `phys/module_surface_driver.F`, CASE (LSMSCHEME)

Add `!$acc parallel loop gang vector collapse(2)` on the RA loop (`RA(I,J) = WSPD(I,J)/UST(I,J)**2.0`, base ~3121),
exactly as the NOAHMPSCHEME branch already has it (base ~3998). Synchronous kernel (no async), so no host read can see
RA before it is written. RA is restart-only (registry io "r"); gate: wrfrst written by base and track compared.

## T3 `phys/module_surface_driver.F`, seaice_noah call sites of LSMSCHEME and NOAHMPSCHEME (not RUC)

`seaice_noah` (module_sf_noah_seaice_drv.F) loops over the tile; at a point with `XICE < XICE_THRESHOLD` it only does
`IF (SEAICE_THICKNESS_OPT==1) ICEDEPTH=0`, `IF (SEAICE_SNOWDEPTH_OPT==1) SNOWSI=0`, CYCLE; nothing follows the loop.
So when no point of the tile is sea ice (`.NOT.(XICE < XICE_THRESHOLD)` false everywhere; NaN counts as sea ice, as in
base) the call reduces to those two conditional zero writes. New module-private procedures (after `surface_driver`):

* `LOGICAL FUNCTION noah_tile_has_seaice(xice, xice_threshold, ims,ime,jms,jme, its,ite,jts,jte)`: one device
  `parallel loop gang vector collapse(2) reduction(max:)` over the tile of `IF (.NOT.(XICE(i,j) < XICE_THRESHOLD)) n=1`.
* `SUBROUTINE noah_seaice_nonice_zero(seaice_thickness_opt, seaice_snowdepth_opt, icedepth, snowsi, ims,ime,jms,jme,
  its,ite,jts,jte)`: if thickness opt == 1, device loop ICEDEPTH=0.0 over the tile; if snowdepth opt == 1, device loop
  SNOWSI=0.0 over the tile.

Call sites: `IF ( noah_tile_has_seaice(...) ) THEN; call seaice_noah(... unchanged ...); ELSE; CALL
noah_seaice_nonice_zero(...); ENDIF`. The seaice_noah argument list is not touched. Noah-MP output must stay identical.

## T5 (after measuring T1-T3)

If the post-T1-T3 profile still shows the branch's synchronous small kernels (4 accumulators, SFCDIAGS, rc2/xlai2
write) as a cost, put them on one async queue with one wait before the next host read (phase 23 pattern). Decided on the
profile; specified in RESULT.md if done.

## Gates

* 5 km coastal Noah LSM (`noah_*` labels, infra/gate.pbs): track vs base + track repeat, byte identical (cmp_wrfout.py).
* 5 km ocean and coastal Noah-MP: track vs base byte identical.
* Restart (T2): 5 km coastal Noah, dt 30 s, restart written at 1 min; base and track wrfrst compared; restart run vs
  continuous run compared for both.
* Device malloc: `cuobjdump -sass` of the final wrf.exe, zero `malloc`/`free` calls.
* Timing A/B: coast + ocean, LSM=2, 5 km 4 A100 and 1 km 8 A100, ORDER "A B B A" (A = base 661d5e39); LSM=4 once at
  1 km 8 A100.
* nsys: light (CUDA-only) trace for the branch segments, heavy trace for per-launch GPU faults, as P0.
