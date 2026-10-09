# NTK_port spec: New Tiedtke cumulus (cu_physics=16) on the GPU with OpenACC

Track folder (the ONLY writable place): `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase28_ntiedtke_20261008/tracks/NTK_port`
(below: `TRACK`). Tree: `TRACK/tree/WRFV4.8.0` (below: `TREE`). Two files change:

* `TREE/phys/physics_mmm/cu_ntiedtke.F90` (3594 lines; original copy `TRACK/tools/orig/cu_ntiedtke.F90`,
  sha256 e762101f04d4acd2...)
* `TREE/phys/module_cu_ntiedtke.F` (533 lines; original copy `TRACK/tools/orig/module_cu_ntiedtke.F`, sha256 447406d1550d4095...)

Line numbers below refer to the ORIGINAL files. Template (read it): phase 27 Tiedtke port,
`/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase27_tiedtke_20261007/tracks/TK_port/` (SPEC.md, tools/) and
its final form `.../phase27_tiedtke_20261007/tracks/TK_C/tree/WRFV4.8.0/phys/module_cu_tiedtke.F` (pool module, `tk_ws_alloc`,
the kernels of `cu_tiedtke`). This port follows the same pattern.

## 0. Hard rules

1. Bit identity with the host code is the goal. Do not change any arithmetic expression, the order of statements that
   compute values, the intrinsics used, the literals, types, or any control flow other than what this spec lists. The
   only permitted textual changes to a statement that computes a value are: (a) the pool renaming of section 2,
   (b) in the WRF driver the first subscript `i` of a driver pool array becoming `islot` and `X_hv(i[,k])` becoming the
   grid array `X(i[,k],j)` (section 6), (c) the explicit replacements listed in sections 3-6.
2. No automatic arrays, no runtime-bounded local arrays, no array-section or whole-array expressions (`a(:)=`, `a=0.`,
   `a(i,:)` actuals, `ANY`, `SUM`), no CHARACTER variables, no I/O, no initialised local variables (implicit SAVE) in any
   `!$acc routine seq` routine or inside a compute construct. Whole-array ACTUAL arguments passed to explicit-shape
   dummies are allowed and required (base address; all pool arrays are contiguous).
3. No explicit data clauses (copy/copyin/copyout/create/present/default(present)) on any compute construct. WRF builds
   with `-gpu=mem:managed`; grid arrays are managed. `pratec` is the cumulus driver's heap array `tmppratec`.
4. Every compute construct `async(1)`; exactly one `!$acc wait(1)` at the end of the kernel section of
   `cu_ntiedtke_driver` (section 6).
5. Keep every comment line and every commented-out line. Lines <= 132 characters; if a renamed line gets longer, re-wrap
   with `&` continuation only (no token change). Free form in both files.
6. Do not touch any other file of TREE. No git commands. Do not run the WRF build, gates, or timing.

## 1. Structure

Today `cu_ntiedtke_driver` loops over rows j, gathers `*_hv` row arrays, calls `cu_ntiedtke_pre_run`,
`cu_ntiedtke_run(lq=im)`, `cu_ntiedtke_post_run` and scatters. Every scheme routine vectorises over the row
(`do jl=1,klon`, in `cu_ntiedtke_run` `do j=1,lq`). The port runs ONE COLUMN PER GPU THREAD: every scheme routine becomes
`!$acc routine seq`, gets the column index as a new LAST dummy argument, and its horizontal loops are removed (body kept).
The row-level constructs are reduced to their per-column meaning (they are result-neutral; the track owner verifies this
with a host harness): cutypen `is`/`exit`, `needreset`; cuascn `llo3` (sticky OR over the row) and the `jlm/jlx` gather;
cudlfsn/cuddrafn `is`/`cycle`. With one column per thread these statements stay unchanged and count only that column.

Kernels (per batch of whole rows, all `async(1)`): K1 = driver pre-processing + `cu_ntiedtke_run` part a;
K2 = cumastrn part a (cuinin, cutypen); K3 = part b (cloud-base mass flux, cuascn); K4 = part c (downdrafts, closure);
K5 = part d (cuflxn, flux adjustments, cudtdqn, cududvn); K6 = `cu_ntiedtke_run` tail + post-processing + scatter.

## 2. Persistent per-column pool (slot-first)

### 2a. Scheme pool, module `cu_ntiedtke` (cu_ntiedtke.F90)

New module allocatables after the `public` statement, before `contains`, all in `!$acc declare create(...)` (split over
continuation lines / several directives). Naming: pool name = routine prefix + original lower-case local name.
Prefixes: `cu_ntiedtke_run` -> `ntr_`, `cumastrn` -> `ntm_`, `cuinin` -> `nti_`, `cutypen` -> `ntt_`, `cuascn` -> `nta_`,
`cudlfsn` -> `ntl_`, `cuddrafn` -> `ntd_`, `cuflxn` -> `ntx_`, `cudtdqn` -> `ntq_`, `cududvn` -> `ntv_`, `cuentrn` -> `nte_`.
Type = type of the original local (REAL(kind_phys), INTEGER, LOGICAL). Shape: the local's `klon`/`lq` dimension becomes
the slot dimension (allocated extent `nslot`), a `klev`/`km` dimension becomes `nkm`, a `klevp1`/`km1` dimension
becomes `nkm+1` (always lower bound 1). EVERY local array of these routines is pooled except the deleted ones:

| routine | deleted (unused; verify each has no reference besides its declaration, else STOP and report) |
|---|---|
| cumastrn | `pmean(klev)`, `zsfl`, `zdqcv`, `zmfuvb` |
| cutypen | `plude` |
| cuascn | `eta`, `dz`, `zmfuu`, `zmfuv`, `zpbase`, `zodetr`, and `jlx` (section 3, item cuascn) |

Kept even if only in dead code: cumastrn `llo2` (used in the `.not. lmfscv .or. .not. lmfpen` blocks).

Module integers `ntk_ws_nslot = 0`, `ntk_ws_nkm = 0` (SAVE). Public host subroutine `cu_ntiedtke_ws_alloc(nslot, nkm)`:
if `ntk_ws_nslot > 0 .and. nslot == ntk_ws_nslot .and. nkm == ntk_ws_nkm`: return. Otherwise deallocate EVERY pool array
that is allocated, allocate all with the new sizes, store the geometry. EXACT equality on purpose: the pool's first extent
must equal the `lq`/`klon` the kernels pass (= the driver pool's allocated slot count).

Every reference to a pooled local in a routine body is renamed (same subscripts), e.g. in cuinin
`zph(jl)=paph(jl,jk)` -> `nti_zph(jl)=paph(jl,jk)`, `call cuadjtqn(klon,klev,ik,zph,ptenh,pqsenh,loflag,icall)` ->
`call cuadjtqn(klon,klev,ik,nti_zph,ptenh,pqsenh,nti_loflag,icall,jl)`. Dummy arguments are NOT renamed. Remove the
pooled/deleted locals from the declaration statements (keep dummies and scalars; delete a declaration statement only if
it becomes empty). When cumastrn / cu_ntiedtke_run are split (sections 4-5), all parts use the SAME pool arrays
(`ntm_*`, `ntr_*`).

### 2b. Module constants (`cu_ntiedtke_common`)

Add `!$acc declare create(alf, als, alv, cpd, g, rd, rv, rcpd, c2es, c5les, c5ies, r5alvcp, r5alscp, ralvdcp, ralsdcp,
ralfdcp, vtmpc1, zrg)` (the 18 non-parameter variables) after their declarations. Parameters are unchanged.

New public host subroutine in module `cu_ntiedtke` (pattern: phase 26 Thompson, update device after init):

    subroutine cu_ntiedtke_const_device(con_cp,con_rd,con_rv,con_xlv,con_xls,con_xlf,con_grav)
    ! called right after cu_ntiedtke_init on every driver call; updates the device copies only when the inputs change
    real(kind=kind_phys),intent(in):: con_cp,con_rd,con_rv,con_xlv,con_xls,con_xlf,con_grav
    if (.not. ntk_const_on_device .or. con_cp /= ntk_last_const(1) .or. ... .or. con_grav /= ntk_last_const(7)) then
    !$acc update device(alf, als, alv, cpd, g, rd, rv, rcpd, c2es, c5les, c5ies, r5alvcp, r5alscp, ralvdcp, ralsdcp, ralfdcp, vtmpc1, zrg)
       ntk_last_const(1) = con_cp ... ntk_last_const(7) = con_grav
       ntk_const_on_device = .true.
    endif

with module variables `logical, save:: ntk_const_on_device = .false.` and `real(kind=kind_phys), save:: ntk_last_const(7)`
(host only, not in declare). Do not name any dummy or local of this subroutine alf/als/alv/cpd/g/rd/rv (they would shadow).

## 3. Scheme routines -> `!$acc routine seq`, column index argument, horizontal loops removed

Add `!$acc routine seq` right after the SUBROUTINE/FUNCTION statement (before `implicit none`) of: cu_ntiedtke_run and
its parts (section 5), cumastrn and its parts (section 4), cuinin, cutypen, cuascn, cudlfsn, cuddrafn, cuflxn, cudtdqn,
cududvn, cuadjtqn, cubasmcn, cuentrn, and the functions foealfa, foelhm, foeewm, foedem, foeldcpm (functions get no
extra argument). `cu_ntiedtke_init`, `cu_ntiedtke_finalize` stay host code, unchanged.

* New last dummy argument `jl` (INTEGER, intent(in)) for every routine except the cu_ntiedtke_run family, which gets `j`
  (its column index is `j`). The existing local declaration of jl/j now declares the dummy (move it into the dummy
  declarations or add `intent(in)`; either is fine).
* Delete every horizontal loop header `do jl = 1, klon` in any spacing (105 of them) and, in cu_ntiedtke_run,
  `do j=1,lq` (7), together with its matching `end do`/`enddo`. The body stays, unchanged except the renaming. Where a jl
  loop encloses another loop only the jl header/end go. The generator must find the matching `end do` with a do-stack
  and must fail if a `cycle`/`exit` binds to a removed loop (none expected: all `cycle`/`exit` are in jk loops).
* Every call to one of these routines passes the column index as the new last actual (`..., jl)`; in the run family
  `..., j)`).
* cumastrn line 996 `zmfs(:) = 1.` -> `ntm_zmfs(jl) = 1.`.
* cuascn: the four gather loops (2018-2065, 2085-2093, 2094-2179, 2237-2242) `do jll = 1 , jlm` + `jl = jlx(jll)` +
  matching `end do` become `if ( jlm > 0 ) then` + (nothing) + `end if`; delete line 1987 `jlx(jlm) = jl` and the
  declaration of `jlx` (and `jll`). Per column jlm is 0 or 1 and jlx(1) is the column: identical semantics.
  Everything else in cuascn (is, jlm counting, `llo3`, `if(is.gt.0) llo3 = .true.`, `if ( jlm > 0 )` before cuadjtqn)
  stays as it is.
* cumastrn declares `pqsen` as `dimension(klon)` but passes it to `(klon,klev)` dummies (sequence association); leave
  the declaration as it is.
* Section 3 addendum (NVHPC 25.9 device code-generation workaround): in exactly the five functions `foealfa`,
  `foelhm`, `foeewm`, `foedem`, and `foeldcpm`, replace `real(kind=kind_phys),intent(in):: tt` with
  `real(kind=kind_phys),value:: tt`. Passing the argument by value prevents reuse of an earlier by-reference call
  result after the argument array element has been updated. No arithmetic or other function statements change.
* Nothing else changes in cuinin, cutypen (keep `zcbase` INTEGER), cuascn, cudlfsn, cuddrafn, cuflxn, cudtdqn, cududvn,
  cuadjtqn, cubasmcn, cuentrn and the functions.

## 4. cumastrn split into four routines (same dummy list + `jl`; locals are pool arrays)

All four have the dummy list of cumastrn plus `jl`, repeat the dummy declarations and the scalar declarations (lines
434-447 scalars; unused scalars are fine). Bodies (original line ranges, loops removed, renamed):

* `cumastrn` (part a): 468-496 (zcons, zcons2, cuinin, cutypen). Ends `return` / `end subroutine cumastrn`.
* `cumastrn_b`: first statement `zcons2=3./(g*ztmst)` (identical recomputation of 469), then 498-557 (zdhpbl/upbl/
  idtop init, 6-level zdhpbl loop, zmfub closure, cuascn call).
* `cumastrn_c`: first statement `zcons2=3./(g*ztmst)`, then 559-818 (cloud depth/ktype, zrfl, pmfd init, cudlfsn,
  cuddrafn, 6.1-6.7).
* `cumastrn_d`: first statement `zcons=1./(g*ztmst)` (identical recomputation of 468), then 819-1085 (cuflxn,
  adjustments, prsfc/pssfc, cudtdqn, momentum block, section 10, return).

Verify (and report in the final message) for every part: every scalar local READ in the part is WRITTEN earlier in the
same part (or is a dummy). Known: `itopm2` in part d is set by cuflxn (`ktopm2=2`) before any use; `icum` is only an
argument of cuascn (never assigned, never read). If you find another scalar live across a cut, STOP and report.

## 5. cu_ntiedtke_run split (explicit-shape dummies, no errmsg/errflg)

New dummy list for ALL parts: `(pu,pv,pt,pqv,pqc,pqi,pqvf,ptf,poz,pzz,pomg,pap,paph,evap,hfx,zprecc,lndj,lq,km,km1,dt,dx,j)`
(errmsg, errflg removed from the device routines). Declarations become explicit shape: `lndj(lq)` integer; `dx(lq)`,
`evap(lq)`, `hfx(lq)`, `zprecc(lq)`; `pqvf, ptf, poz, pomg, pap, pu, pv, pt, pqv, pqc, pqi` `(lq,km)`; `pzz, paph`
`(lq,km1)`. Same intents. `j` INTEGER intent(in). Locals are pool arrays `ntr_*` (incl. `ztt`, `zqq`).

* `cu_ntiedtke_run` (part a): 226-278 (ztmst, scale_fac loop, init loop, conversion loop), loops removed. Ends `return`.
* `cu_ntiedtke_run_b`: `ztmst=dt` then the cumastrn call of 283-292 (renamed actuals, `, j)` appended).
* `cu_ntiedtke_run_c` / `_d` / `_e`: `ztmst=dt` then the same actual list calling `cumastrn_b` / `cumastrn_c` /
  `cumastrn_d`.
* `cu_ntiedtke_run_f`: `ztmst=dt`, then 294-326 (pqc/pqi detrainment, pt/zqp1/pqv update, zprecc, lmfdudv block),
  loops removed; delete 328-329 (errmsg/errflg). Ends `return`.

Public list of module `cu_ntiedtke`: replace `cu_ntiedtke_run` by `cu_ntiedtke_run, cu_ntiedtke_run_b, cu_ntiedtke_run_c,
cu_ntiedtke_run_d, cu_ntiedtke_run_e, cu_ntiedtke_run_f, cu_ntiedtke_ws_alloc, cu_ntiedtke_const_device`; keep
`cu_ntiedtke_init`, `cu_ntiedtke_finalize`.

## 6. WRF driver `cu_ntiedtke_driver` (module_cu_ntiedtke.F): the kernels

### 6a. Driver pool, module `module_cu_ntiedtke`

Module allocatables (before `contains`), `!$acc declare create(...)`, prefix `ntw_`, slot-first, slot extent `nslot`:
REAL(kind_phys) `(nslot, kts:kte)`: `prsl ghtl omg uf vf tf qvf qcf qif qvftenz thftenz zl dot`; REAL
`(nslot, kts:kte+1)`: `prsi ghti zi`; REAL `(nslot)`: `rn dx hfx qfx`; INTEGER `(nslot)`: `slimsk`.
Module integers `ntw_ws_nslot = 0, ntw_ws_kts = 0, ntw_ws_kte = -1` (SAVE). Host subroutine `ntw_ws_alloc(kts, kte, nslot)`:
grow-on-demand (return if allocated and kts/kte equal the stored ones and `nslot <= ntw_ws_nslot`; otherwise deallocate
all allocated, allocate all with the new size, store). Same pattern as phase 27 `tk_ws_alloc`.

### 6b. Driver body

Keep the dummy list and declarations of `cu_ntiedtke_driver`. Delete the now unused driver locals: all `*_hv` arrays,
`prsl, omg, ghtl, uf, vf, tf, qvf, qcf, qif, qvftenz, thftenz, prsi, ghti, zi, slimsk, rn` (verify each is unused after
the rewrite). New locals: `INTEGER, PARAMETER :: NTK_NSLOT_MAX = 131072`, `INTEGER :: islot, jb0, jb1, nrb, nslot_a, pp, zz`,
`REAL(kind_phys) :: rdelt`, `LOGICAL :: l_qc, l_qi`. `use cu_ntiedtke, only:` gets the new public names. Body:

    errmsg = ' '
    errflg = 0
    call cu_ntiedtke_init( <unchanged> )
    call cu_ntiedtke_const_device(con_cp=cp, con_rd=rd, con_rv=rv, con_xlv=xlv, con_xls=xls, con_xlf=xlf, con_grav=grav)
    im  = ite-its+1                  ! as in pre_run
    kx  = kte-kts+1
    kx1 = kx+1
    delt  = dt*stepcu                ! as in pre_run (the run's dt)
    rdelt = 1./delt                  ! as in post_run (its delt = dt*stepcu is the same value)
    nrb = MAX(1, NTK_NSLOT_MAX/im)
    nrb = MIN(nrb, jte-jts+1)
    call ntw_ws_alloc(kts, kte, nrb*im)
    nslot_a = ntw_ws_nslot
    call cu_ntiedtke_ws_alloc(nslot_a, kx)
    l_qc = .false.
    if(present(rqccuten))then
       if(f_qc) l_qc = .true.
    endif
    l_qi = <same with rqicuten / f_qi>
    DO jb0 = jts, jte, nrb
      jb1 = MIN(jte, jb0+nrb-1)
    ! K1: driver pre-processing (= cu_ntiedtke_pre_run on grid arrays) + cu_ntiedtke_run part a
    !$acc parallel loop gang vector collapse(2) private(islot, k, pp, zz) async(1)
      do j=jb0,jb1
      do i=its,ite
        islot = (j-jb0)*im + (i-its) + 1
        cu_act_flag(i,j)=.true.
        ntw_dx(islot)  = dx(i,j)
        ntw_hfx(islot) = hfx(i,j)
        ntw_qfx(islot) = qfx(i,j)
        <pre_run lines 397-468 (from `do i = its,ite / slimsk(i) = ...` to the `endif` of the itimestep IF), with every
         `do i = its,ite` header and its `enddo` removed; a pre_run local/output X(i,..) -> ntw_x(islot,..)
         (slimsk zi zl dot ghti prsi ghtl omg prsl tf qvf qcf qif uf vf qvftenz thftenz); a pre_run input argument
         -> the driver grid array it was gathered from, with j appended: xland(i)->xland(i,j), dz(i,k)->dz8w(i,k,j),
         rho->rho3d, w->w (w(i,k+1) -> w(i,k+1,j)), presi->p8w, pres->pcps, t->t3d, qv->qv3d, qc->qc3d, qi->qi3d,
         u->u3d, v->v3d, qvften->qvften, thften->thften; grav stays (driver dummy). The `im/kx/kx1/delt` lines (391-395)
         are the host lines above; the errmsg lines (470-471) are dropped. `k = kts` before `zi(i,k) = 0.` stays.>
        call cu_ntiedtke_run(ntw_uf, ntw_vf, ntw_tf, ntw_qvf, ntw_qcf, ntw_qif, ntw_qvftenz, ntw_thftenz, ntw_ghtl, &
                             ntw_ghti, ntw_omg, ntw_prsl, ntw_prsi, ntw_qfx, ntw_hfx, ntw_rn, ntw_slimsk, nslot_a,  &
                             kx, kx1, delt, ntw_dx, islot)
      enddo
      enddo
    ! K2 / K3 / K4 / K5: same loop nest (private(islot)) calling cu_ntiedtke_run_b / _c / _d / _e with the same actuals
    ! K6: same loop nest, private(islot, k, pp, zz):
        call cu_ntiedtke_run_f(<same actuals>)
        raincv(i,j) = ntw_rn(islot)/stepcu
        pratec(i,j) = ntw_rn(islot)/(stepcu*dt)
        pp = 0
        do k = kts,kte
           zz = kte - pp
           rthcuten(i,k,j) = (ntw_tf(islot,zz)-t3d(i,k,j))/pi3d(i,k,j)*rdelt
           rqvcuten(i,k,j) = (ntw_qvf(islot,zz)-qv3d(i,k,j))*rdelt
           rucuten(i,k,j)  = (ntw_uf(islot,zz)-u3d(i,k,j))*rdelt
           rvcuten(i,k,j)  = (ntw_vf(islot,zz)-v3d(i,k,j))*rdelt
           pp = pp + 1
        enddo
        if (l_qc) then
           pp = 0
           do k = kts,kte
              zz = kte - pp
              rqccuten(i,k,j) = (ntw_qcf(islot,zz)-qc3d(i,k,j))*rdelt
              pp = pp + 1
           enddo
        endif
        if (l_qi) then <same with rqicuten, ntw_qif, qi3d> endif
    ENDDO
    !$acc wait(1)
    if (jte >= jts) then
       errmsg = 'cu_ntiedtke_timestep_final OK'
       errflg = 0
    endif

The argument order of the cu_ntiedtke_run calls is the keyword mapping of the original call (pu=uf, pv=vf, pt=tf,
pqv=qvf, pqc=qcf, pqi=qif, pqvf=qvftenz, ptf=thftenz, poz=ghtl, pzz=ghti, pomg=omg, pap=prsl, paph=prsi, evap=qfx_hv,
hfx=hfx_hv, zprecc=rn, lndj=slimsk, lq, km=kx, km1=kx1, dt=delt, dx=dx_hv); keyword form is fine. The post lines are
post_run 507-524 (raincv/pratec/r*cuten with exner->pi3d, qv->qv3d, qc->qc3d, qi->qi3d, t->t3d, u->u3d, v->v3d) fused
with the driver scatter 239-271; rqccuten/rqicuten are written only under l_qc/l_qi (the original computes the
*_hv values for all and copies only when present and f_qc/f_qi). `cu_ntiedtke_pre_run` and `cu_ntiedtke_post_run` stay in
the file unchanged (now unused). `ntiedtkeinit` unchanged.

## 7. Tools and verification (run them yourself, inside TRACK)

1. `tools/port_ntiedtke.py`: deterministic generator: reads `tools/orig/cu_ntiedtke.F90` and `tools/orig/module_cu_ntiedtke.F`
   (verify their sha256 against the values above), writes the two TREE files. The port must be reproducible by
   re-running it. It may contain hand-written text blocks (driver body, alloc routines, declare lists) but the scheme
   bodies must be produced by mechanical transformation of the original (loop removal, renaming, splitting).
2. `tools/subst_check.py`: independent check (do not import the generator): undo the renaming (strip the prefixes
   `ntr_ ntm_ nti_ ntt_ nta_ ntl_ ntd_ ntx_ ntq_ ntv_ nte_`), drop the appended column argument, map the split parts
   back onto their originals, and compare every executable statement of every scheme routine with the original in
   order (after removing the horizontal loop headers/ends). Print every statement that is added, deleted or changed,
   grouped under the spec section that permits it; exit nonzero if any difference is not in an explicit allow-list
   derived from this spec. For the driver, check the K1/K6 statements against pre_run/post_run with the substitutions
   of section 6b. Save output to `logs/subst_check.txt`.
3. `tools/compile_ntk.sh`: standalone production compile of the two modified files, adapted from
   `.../phase27_tiedtke_20261007/tracks/TK_port/tools/compile_tiedtke.sh`: cu_ntiedtke.F90 is preprocessed like
   WRF's `.F90` rule (`sed -e "s/^\!.*'.*//" -e "s/^ *\!.*'.*//"` -> `/lib/cpp -P -nostdinc -I$TREE/inc <same -D list>`
   -> `$TREE/tools/standard.exe` -> `/lib/cpp -P -nostdinc -traditional-cpp` -> `.tmp.f90`), module_cu_ntiedtke.F like
   the `.F` rule (as compile_tiedtke.sh). Same `mpif90` flags and include list as compile_tiedtke.sh, `-Minfo=accel`.
   ALL outputs (preprocessed files, .o, .mod: `-module $OUT` and `-I$OUT` first in the include list) go to a new
   directory under `TRACK/tmp/`; NOTHING is written into TREE. TMPDIR/TMP/TEMP/CUDA_CACHE_PATH under `TRACK/tmp/`,
   re-exported AFTER sourcing `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_multires_derecho_build/environment.sh`
   (the module load resets TMPDIR). Pass (`tools/check_minfo.py`): zero `NVFORTRAN-S`/`NVFORTRAN-F`; -Minfo shows the
   6 kernels of cu_ntiedtke_driver as `Generating NVIDIA GPU code`; every routine of section 3 + parts as
   `Generating acc routine seq`; NO `Generating implicit copy*/create/present` for any pool array (`nt?_*`) or module
   constant of 2b. Save the -Minfo text to `logs/minfo_ntk.txt`.
4. `tools/check_malloc.sh`: adapted from phase 27 `check_malloc.sh` + `check_sass.py`: `cuobjdump -xelf all` of the two
   standalone objects, `nvdisasm` each cubin, count `(malloc)`/`(free)` per function: must be 0 everywhere. Take the
   object paths as arguments (default: the latest standalone output dir) so it can be rerun on the build objects.
   Save to `logs/malloc_check.txt`.
5. Write `tools/pool_manifest.json` (every pool array: name, type, shape, original routine/name) and report the bytes
   per column at nkm=59.

Final message: changes by section, pool array counts by type and bytes per column, deleted-local list, the scalar
liveness result of section 4, -Minfo summary lines (kernels, routine seq count, implicit data lines), malloc result,
subst_check summary, anything you could not do as specified (with reason).
