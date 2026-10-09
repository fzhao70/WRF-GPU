# TK_port spec: Tiedtke cumulus (cu_physics=6) on the GPU with OpenACC

Track folder (the ONLY writable place): `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase27_tiedtke_20261007/tracks/TK_port`
(below: `TRACK`). Source: `TRACK/tree/WRFV4.8.0/phys/module_cu_tiedtke.F` (3038 lines; identical to
`../../base/tree/WRFV4.8.0/phys/module_cu_tiedtke.F`). Line numbers below refer to the unmodified file. Only this
file changes. `phys/module_cumulus_driver.F` is NOT changed.

## 0. Hard rules

1. Bit identity with the host code is the goal. Do not change any arithmetic expression, the order of statements that
   compute values, the intrinsics used, the literals, or any control flow other than what this spec lists. The only
   permitted textual changes to a statement that computes a value are (a) the pool renaming of section 2 and (b) in
   `cu_tiedtke` the first subscript `i` of a driver pool array becoming `islot` (section 6).
2. No automatic arrays, no runtime-bounded local arrays, no array-section or whole-array expressions (`a(:)=`,
   `a=0.`, `a(i,:)` actuals, `ANY`, `SUM`), no CHARACTER variables, no I/O, no initialised local variables (implicit
   SAVE) in any `!$acc routine seq` routine or inside a compute construct. Whole-array ACTUAL arguments passed to
   explicit-shape dummies (e.g. `call cuadjtq(klon,klev,ik,zph,...)`, `call cuini(..., tkm_ztenh, ...)`) are
   allowed and required (they pass the base address; the arrays are contiguous).
3. No explicit data clauses (copy/copyin/copyout/create/present/default(present)) on any compute construct. WRF builds
   with `-gpu=mem:managed`; the grid arrays are managed. `pratec` is the driver's stack array `tmppratec` and must get
   the compiler's implicit copy, which is why `default(present)` is forbidden.
4. All compute constructs synchronous (no `async`).
5. Keep every comment line and every commented-out line as it is (including the `#ifndef AARCH64_X86_CORRECTNESS_FIX`
   block in cuentr_new). Lines must stay <= 132 characters; if a renamed line gets longer, re-wrap it with `&`
   continuation only (no token change).

## 1. Structure (why the kernel split)

Today `cu_tiedtke` loops over rows j and calls `tiecnv(lq=ite-its+1)` once per row; every routine below vectorises
over the row (`do jl=1,klon`, in tiecnv `do j=1,lq`). The port runs ONE COLUMN PER GPU THREAD: every routine becomes
`!$acc routine seq`, gets the column index as a new last dummy argument, and its horizontal loops are removed (body
kept). Two places couple the columns of a row and are reproduced exactly with a kernel split:

* (R1) `cumastr_new` line 959 `if(icum.eq.0) return`: the rest of cumastr_new (960-1153) runs for every column of a
  row iff at least one column of that row has `ldcum` true after the first `cuasc_new` (icum = count of ldcum).
* (R2) `cuflx` 2249-2264: `ktopm2 = min(klev, min over the row of kctop) - 2` is used by cuflx, cudtdq and cududv.

Kernels per batch of rows: K1 (driver part + tiecnv part a + cumastr part a) -> R1 (row any(ldcum)) -> K2 (cumastr
part b, rows with R1 true) -> R2 (row min(kctop)) -> K3 (cumastr part c for rows with R1 true, tiecnv tail, driver
tail). All other row-level early exits (`is`/`isum` in cubase 1398, cuasc_new 1693/1885, cudlfs 2005, cuddraf 2119,
cuadjtq 2750/2783/2812) stay as they are; with one column per thread their counters count only that column (the
statements stay unchanged).

## 2. Persistent per-column pool (slot-first)

New module allocatables (after the existing module declarations, before `contains`), all listed in
`!$acc declare create(...)` (split over continuation lines; one or more directives). Pattern:
`TRACK/tree/WRFV4.8.0/phys/module_ysu_gpu_workspace.F` (declare create mirrors host allocate/deallocate; no enter/exit
data, no update except section 6 item sig1).

Naming: pool name = routine prefix + original lower-case local name. Prefixes: `cu_tiedtke` -> `tkd_`, `tiecnv` ->
`tkc_`, `cumastr_new` -> `tkm_`, `cuini` -> `tki_`, `cubase` -> `tkb_`, `cuasc_new` -> `tka_`, `cudlfs` -> `tkl_`,
`cuddraf` -> `tkr_`, `cuflx` -> `tkx_`, `cududv` -> `tkv_`, `cuadjtq` -> `tkj_`. Type = type of the original local
(REAL, INTEGER, LOGICAL). Shape: the original local's `klon`/`lq` dimension becomes the slot dimension `nslot`, the
level dimension `klev`/`km` becomes `kx = kte-kts+1`; driver arrays keep their level bounds (`kts:kte`, `kts:kte+1`).

| routine | 2-D `(nslot, kx)` | 1-D `(nslot)` |
|---|---|---|
| tiecnv (`tkc_`) | real: pum1 pvm1 ptte pqte pvom pvol pverv pgeo zqq pcte ztp1 zqp1 ztu zqu zlu zlude zmfu zmfd zqsat | real: pqhfl paprc paprs prsfc pssfc paprsm zrain; integer: icbot ictop; logical: locum |
| cumastr_new (`tkm_`) | real: ztenh zqenh zgeoh zqsenh ztd zqd zmfus zmfds zmfuq zmfdq zdmfup zdmfdp zmful zuu zvu zud zvd zdpmel zhhatt; integer: ilab | real: zrfl zentr zhcbase zmfub zmfub1 zdqpbl zdqcv zsfl zcape zheat zhmin zrelh; integer: idtop ictop0 ilwmin ihmin; logical: loddraf |
| cuini (`tki_`) | - | real: zwmax zph; logical: loflag |
| cubase (`tkb_`) | real: zqold | real: zph; logical: loflag ldbase |
| cuasc_new (`tka_`) | real: zodetr zoentr | real: zph zdmfen zdmfde zmfuu zmfuv zpbase zqold zbuoy; logical: loflag |
| cudlfs (`tkl_`) | real: ztenwb zqenwb | real: zcond zph; logical: llo2 |
| cuddraf (`tkr_`) | - | real: zdmfen zdmfde zcond zph; logical: llo2 |
| cuflx (`tkx_`) | - | real: zpsubcl |
| cududv (`tkv_`) | real: zmfuu zmfdu zmfuv zmfdv | - |
| cuadjtq (`tkj_`) | - | real: zcond zqp |
| cu_tiedtke (`tkd_`) | real `(nslot, kts:kte)`: dot prsl q1 q2 q3 q1b q1bl t1 u1 v1 zi zl omg ght; real `(nslot, kts:kte+1)`: prsi | real: rn evap; integer: slimsk ktype |

Plus: `REAL, ALLOCATABLE :: tkd_sig1(:)` shape `(kts:kte)`; `LOGICAL, ALLOCATABLE :: tk_rowcum(:)` and
`INTEGER, ALLOCATABLE :: tk_rowtop(:)` shape `(nrow)`; all in declare create.

Locals that are deleted without a pool array (unused, or only feeding deleted diagnostics; verify each is unused):
driver `rcs, del, phil, q11, q12, kbot, ktop, sig1` (sig1 -> tkd_sig1, section 6); tiecnv `sig(km1)`, `psheat,
psrain, psevap, psmelt, psdiss` (scalars, section 5); cudtdq `pgeo(klon,klev)` (declared, never used), `zsheat`,
`zmelt`; cududv `zdiss`, `zsum`. If any listed "unused" name is in fact referenced, stop and report.

Host subroutine `tk_ws_alloc(kts, kte, nslot, nrow)` (module procedure): grow-on-demand. Module integers
`tk_ws_nslot = 0`, `tk_ws_nrow = 0`, `tk_ws_kts = 0`, `tk_ws_kte = -1` (SAVE). If `tk_ws_nslot > 0` and kts/kte
equal the stored ones and `nslot <= tk_ws_nslot` and `nrow <= tk_ws_nrow`: return. Otherwise deallocate EVERY pool
array that is allocated, allocate all of them with the new sizes, store the geometry. No other code. Note:
`tk_ws_nslot` (the allocated slot extent) is what the kernels pass as `lq`/`klon` (section 6), because every pool
array's first extent must equal the leading dimension of the explicit-shape dummies it is passed to.

Every reference to a pooled local in the routine bodies is renamed (same subscripts): e.g. in cuasc_new
`zph(jl)=paph(jl,jk)` -> `tka_zph(jl)=paph(jl,jk)`, `call cuadjtq(klon,klev,ik,zph,ptu,pqu,loflag,icall)` ->
`call cuadjtq(klon,klev,ik,tka_zph,ptu,pqu,tka_loflag,icall,jl)`. Dummy arguments are NOT renamed and keep their
explicit-shape declarations. Remove the pooled/deleted locals from the declaration statements (keep the dummies in
those statements; delete a declaration statement only if it becomes empty).

## 3. Routines -> `!$acc routine seq`, column index argument, horizontal loops removed

Add `!$acc routine seq` after the SUBROUTINE/FUNCTION statement of: tiecnv, tiecnv_b, tiecnv_c (new, section 5),
cumastr_new, cumastr_new_b, cumastr_new_c (new, section 4), cuini, cubase, cuasc_new, cudlfs, cuddraf, cuflx, cudtdq,
cududv, cubasmc, cuadjtq, cuentr_new, tlucua, tlucub, tlucuc. `cu_tiedtke` and `tiedtkeinit` stay host code.

* New last dummy argument: `jl` for every routine except the tiecnv family, which gets `j` (its column index is `j`).
  The existing local declaration of jl/j (e.g. `integer jk,jl,ikb`) now declares the dummy; leave it.
* Delete every horizontal loop header `do jl=1,klon` (any spacing/case, e.g. `do jl = 1, klon`) and, in tiecnv,
  `do j=1,lq` / `do  j=1,lq`, together with its matching `end do`/`enddo`. The loop body stays, unchanged except the
  renaming. Where a jl loop encloses a jk loop (cumastr 1017-1050) only the jl header/end go.
* Every call to one of these routines passes the column index as the new last actual (`..., jl)` / in tiecnv
  `..., j)`), plus the extra arguments of sections 4-5.
* cuflx: new dummy `kitop` (INTEGER, after `jl`): delete `itop=klev` (2249) and `itop=min(itop,kctop(jl))` (2259);
  `ktopm2=itop-2` (2264) -> `ktopm2=kitop-2`. Nothing else.
* cudtdq: remove dummies psrain, psevap, psheat, psmelt (argument list and declaration); delete 2418-2421
  (zmelt/zsheat init loop), 2448-2449, 2472-2473 (zsheat/zmelt accumulation), 2486-2489 and 2491 (ps* budgets).
  Keep 2482-2485 (prsfc, pssfc, paprc, paprs).
* cududv: remove dummy psdiss; delete 2560-2562 (zdiss init), the zdiss accumulation statements 2574-2578 and
  2590-2592, and 2599-2600 (`zsum=ssum(...)`, `psdiss=psdiss+zsum`).
* Delete function `ssum` (2956-2976).
* Nothing else changes in cuini, cubase, cuasc_new, cudlfs, cuddraf, cubasmc, cuadjtq, cuentr_new, tlucua/b/c.

## 4. cumastr_new split into three routines (same dummy list; locals are pool arrays)

Common: the dummy list of cumastr_new minus `psrain, psevap, psheat, psdiss, psmelt` (removed everywhere; the
declaration `real psrain, psevap, psheat, psdiss, psmelt, zcons2` keeps only `zcons2`), plus `jl`; cumastr_new_c
also `kitop` after `jl`. All three repeat the same declarations (dummies + scalars).

* `cumastr_new` (part a): body 803-958 (renamed, loops removed, `jl` in calls). Line 959 `if(icum.eq.0) return` and
  lines 960-1152 are removed from it; it ends with `return` / `end subroutine cumastr_new`.
* `cumastr_new_b` (part b): first statement `zcons2=1./(g*ztmst)` (identical recomputation of 803), then 960-1120.
* `cumastr_new_c` (part c): body 1121-1153: the cuflx call with `..., itopm2, ztmst, sig1, jl, kitop)`, the cudtdq
  call without `psrain, psevap, psheat, psmelt` and with `jl`, the cududv call without `psdiss` and with `jl`.

## 5. tiecnv split (same dummy list)

Dummy list of tiecnv plus `j`; tiecnv_c also `krowcum` (LOGICAL) and `kitop` (INTEGER) after `j`. All three repeat
the dummy declarations (and the needed scalars).

* `tiecnv` (part a): 554-608 with 557-561 (ps* = 0) deleted, the 6 horizontal loops removed, locals renamed; the
  cumastr_new call without the five ps* actuals and with `j` appended. Then `return` / `end subroutine tiecnv`.
* `tiecnv_b`: `ztmst=dt` then `call cumastr_new_b(<exactly the actual list of the part-a call>)`.
* `tiecnv_c`: `ztmst=dt`; `if (krowcum) then` / `call cumastr_new_c(<the part-a actual list>, kitop)` / `endif`;
  then 610-656 (fdbk block, pt/pqv update, zprecc, lmfdudv block, return), loops removed, locals renamed.

## 6. cu_tiedtke (host driver; the kernels)

Declarations: delete the pooled/unused driver locals of section 2 (keep `znu` 303 and all dummies). New locals:
`INTEGER, PARAMETER :: TK_NSLOT_MAX = 32768`, `INTEGER :: islot, jb0, jb1, jr, nrb, nslot_a, itop_r`,
`LOGICAL :: l_qc, l_qi, lrow`. Body:

    do j=jts,jte ... cu_act_flag ...        ! 307-311: REMOVED here, done in K1 (cu_act_flag(i,j)=.true.)
    im=ite-its+1
    kx=kte-kts+1
    delt=dt*stepcu
    rdelt=1./delt
    nrb = MAX(1, TK_NSLOT_MAX/im)
    nrb = MIN(nrb, jte-jts+1)
    CALL tk_ws_alloc(kts, kte, nrb*im, nrb)
    nslot_a = tk_ws_nslot
    do k=kts,kte                         ! 386-389 hoisted out of the j loop (it does not depend on j)
       zz = kte+1-k
       tkd_sig1(zz) = znu(k)
    enddo
    !$acc update device(tkd_sig1)
    l_qc = .false.
    if(present(rqccuten))then
      if ( f_qc ) l_qc = .true.
    endif
    l_qi = .false.
    if(present(rqicuten))then
      if ( f_qi ) l_qi = .true.
    endif
    DO jb0 = jts, jte, nrb
      jb1 = MIN(jte, jb0+nrb-1)
    ! K1
    !$acc parallel loop gang vector collapse(2) private(islot, k, km, kp, zz)
      do j=jb0,jb1
      do i=its,ite
        islot = (j-jb0)*im + (i-its) + 1
        cu_act_flag(i,j)=.true.
        <lines 322-397 except 386-389: every `do i=its,ite` header and its `enddo` removed; every driver pool array
         reference X(i,...) -> tkd_x(islot,...), X(i) -> tkd_x(islot); everything else unchanged>
        call tiecnv(tkd_u1,tkd_v1,tkd_t1,tkd_q1,tkd_q2,tkd_q3,tkd_q1b,tkd_q1bl,tkd_ght,tkd_omg,tkd_prsl,tkd_prsi, &
                    tkd_evap,tkd_rn,tkd_slimsk,tkd_ktype,nslot_a,kx,kx+1,tkd_sig1,delt,islot)
      enddo
      enddo
    ! R1: row any(ldcum) after the first cuasc_new
    !$acc parallel loop gang vector private(jr, islot, lrow)
      do j=jb0,jb1
        jr = j-jb0+1
        lrow = .false.
    !$acc loop seq
        do i=its,ite
          islot = (j-jb0)*im + (i-its) + 1
          if (tkc_locum(islot)) lrow = .true.
        enddo
        tk_rowcum(jr) = lrow
      enddo
    ! K2
    !$acc parallel loop gang vector collapse(2) private(islot, jr)
      do j=jb0,jb1
      do i=its,ite
        islot = (j-jb0)*im + (i-its) + 1
        jr = j-jb0+1
        if (tk_rowcum(jr)) then
          call tiecnv_b(<same actuals as the K1 tiecnv call>)
        endif
      enddo
      enddo
    ! R2: row min of kctop after the second cuasc_new (cuflx: itop=klev; itop=min(itop,kctop(jl)))
    !$acc parallel loop gang vector private(jr, islot, itop_r)
      do j=jb0,jb1
        jr = j-jb0+1
        itop_r = kx
    !$acc loop seq
        do i=its,ite
          islot = (j-jb0)*im + (i-its) + 1
          itop_r = min(itop_r, tkc_ictop(islot))
        enddo
        tk_rowtop(jr) = itop_r
      enddo
    ! K3
    !$acc parallel loop gang vector collapse(2) private(islot, jr, k, zz)
      do j=jb0,jb1
      do i=its,ite
        islot = (j-jb0)*im + (i-its) + 1
        jr = j-jb0+1
        call tiecnv_c(<same actuals as the K1 tiecnv call>, tk_rowcum(jr), tk_rowtop(jr))
        <lines 402-437: `do i` headers/enddos removed, pool renaming with islot; `if(present(rqccuten))then` +
         `if ( f_qc ) then` -> `if (l_qc) then` (one IF, one ENDIF); same for rqicuten/f_qi -> l_qi>
      enddo
      enddo
    ENDDO

`tkc_locum` / `tkc_ictop` are the tiecnv pool arrays that tiecnv passes to cumastr as `ldcum` / `kctop`. Module
variables used inside the kernels other than pool arrays: none (use `nslot_a`, not `tk_ws_nslot`).

## 7. Tools and verification (run them yourself, inside TRACK)

1. `tools/port_tiedtke.py`: deterministic generator: reads `tools/module_cu_tiedtke.F.orig` (copy of the base file;
   verify its sha256 equals the base file's) and writes `tree/WRFV4.8.0/phys/module_cu_tiedtke.F`. The port must be
   reproducible by re-running this script.
2. `tools/subst_check.py`: independent check (do not import the port script): undo the renaming (strip the prefixes
   `tkd_ tkc_ tkm_ tki_ tkb_ tka_ tkl_ tkr_ tkx_ tkv_ tkj_`; in cu_tiedtke `islot` -> `i` inside driver-pool
   subscripts), drop the trailing `,jl)` / `,j)` / `,kitop)` / `,krowcum,kitop)` call/dummy extensions, and compare
   every executable statement of every routine with the original in order. Print every statement that is added,
   deleted or changed, grouped under the spec section that permits it; exit nonzero if any difference is not in an
   explicit allow-list derived from this spec. Save output to `logs/subst_check.txt`.
3. `tools/compile_tiedtke.sh`: standalone production compile of the modified file, adapted from
   `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase26_thompson_mp_20261007/tracks/THOMPSON/tools/compile_thompson.sh`
   (same preprocessing `sed` + `/lib/cpp` + `tools/standard.exe` + `/lib/cpp`, same `mpif90` flags, `-Minfo=accel`,
   working directory `tree/WRFV4.8.0/phys`). TMPDIR under `TRACK/tmp/`; re-export TMPDIR/TMP/TEMP and
   CUDA_CACHE_PATH AFTER sourcing
   `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_multires_derecho_build/environment.sh` (the module load
   resets TMPDIR). Pass: zero `NVFORTRAN-S`/`NVFORTRAN-F`; -Minfo shows the 5 kernels of cu_tiedtke as
   `Generating NVIDIA GPU code`, every routine of section 3 as `Generating acc routine seq`; NO
   `Generating implicit copy*`/`create`/`present` for any `tk*_` pool array. Save to `logs/minfo_tiedtke.txt`.
4. `tools/check_malloc.sh`: adapted from the phase 26 `check_malloc.sh` + `check_sass.py`: `cuobjdump -xelf all` of
   `tree/WRFV4.8.0/phys/module_cu_tiedtke.o`, `nvdisasm` each cubin, count `(malloc)`/`(free)` per function: must be
   0 everywhere. Save to `logs/malloc_check.txt`.
5. Do not run the WRF build, gates or timing (the track owner does). No git commands.

Final message: changes by section, pool array counts by type and total bytes per column, deleted-local list,
-Minfo summary lines (kernels, routine seq, implicit data lines), malloc result, subst_check summary, anything you
could not do as specified (with reason).
