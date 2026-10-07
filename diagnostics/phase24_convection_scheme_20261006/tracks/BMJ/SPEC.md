# Track BMJ port spec: Betts-Miller-Janjic cumulus (cu_physics=2) to the GPU with OpenACC

File to change: `tracks/BMJ/tree/WRFV4.8.0/phys/module_cu_bmj.F` (only this file).
`phys/module_cumulus_driver.F` is NOT changed: the BMJ branch only calls `BMJDRV`, and the whole column loop lives
inside `BMJDRV`. Build flags: `-O2 -tp=zen3 -acc=gpu -gpu=cuda12.9,cc80,lineinfo,mem:managed -r4 -i4 -Mfree`.

## Goal

`BMJDRV`'s (I,J) loop becomes one `!$acc parallel loop gang vector collapse(2)` kernel; `BMJ` and `TTBLEX` become
`!$acc routine seq`. Arithmetic, statement order, and control flow inside the column code stay exactly as they are
(this is a port, not a rewrite): same expressions, same operand order, same GO TO structure.

## Rules (from the YSU / RRTMG / Noah-MP ports)

1. No automatic arrays, no runtime-bounded local arrays, no array-section expressions or whole-array assignments
   (`a(:)=`, `a=0.`, `MAXVAL(a)`, `a(i,:)` actuals) anywhere in device code. Each is a per-thread device malloc.
2. Per-column scratch = persistent module pool, slot-first: `WS_<NAME>(IS,K)`, `IS` = column slot.
3. Module SAVE lookup tables: `!$acc declare create(...)` and `!$acc update device(...)` at the end of `BMJINIT`.
4. No explicit `copy/copyin/copyout/create/present` data clauses on the compute construct (WRF runs `mem:managed`);
   the only data directives are the `declare create` lines and the one `update device`.
5. No I/O in device code.
6. Lines <= 132 columns (free form); split with `&` continuation where a rename makes a line longer.

## Changes, in file order

### A. Module header

1. After the lookup-table declarations (`STHE,THE0`, `QS0,SQS`, `STHEQ,THE0Q`, `PTBL`, `TTBL`, `TTBLQ`) add
   ```
   !$acc declare create(STHE,THE0,QS0,SQS,STHEQ,THE0Q,PTBL,TTBL,TTBLQ)
   ```
   (`QS0_EXP,SQS_EXP,PTBL_EXP` are host-only copies for MYJ PBL: unchanged, not declared.)
2. Add the column scratch pool (PRIVATE, SAVE, allocatable, rank 2, first dimension = slot, second = level `KTS:KTE`):
   * BMJDRV column vectors (8): `WS_DPCOL, WS_DQDT, WS_DTDT, WS_PCOL, WS_QCOL, WS_TCOL, WS_PVPR, WS_JPR`
   * BMJ local vectors (24): `WS_APEK, WS_APESK, WS_EL, WS_FPK, WS_PK, WS_PSK, WS_QK, WS_QREFK, WS_QSATK, WS_THERK,
     WS_THSK, WS_THVREF, WS_TK, WS_TREFK, WS_APE, WS_DIFQ, WS_DIFT, WS_THES, WS_TREF, WS_CPE, WS_CPECNV, WS_DTV,
     WS_DTVCNV, WS_THESCNV`
   * one `!$acc declare create(...)` listing all 32.
   The unused BMJ locals `THEVRF, THVMOD, THEE` are deleted (they are never referenced outside the declaration).
3. New host subroutine `BMJ_WS_ALLOC(NSLOT,KTS,KTE)` in the CONTAINS section (grow-on-demand, the RRTMG/YSU pattern):
   if `WS_DPCOL` is allocated and `SIZE(WS_DPCOL,1) >= NSLOT` and `LBOUND(WS_DPCOL,2)==KTS` and
   `UBOUND(WS_DPCOL,2)==KTE`, return. Otherwise deallocate every pool array that is allocated, then allocate all 32 as
   `(NSLOT, KTS:KTE)`. No `enter/exit data`, no explicit device allocation: `declare create` mirrors allocatables.

### B. BMJDRV

1. Host prologue (before the kernel):
   ```
   DTCNVC=DT*STEPCU
   NI=ITE-ITS+1
   NSLOT=NI*(JTE-JTS+1)
   CALL BMJ_WS_ALLOC(NSLOT,KTS,KTE)
   L_TEND=PRESENT(RTHCUTEN).AND.PRESENT(RQVCUTEN)
   ```
   (new locals `INTEGER :: NI,NSLOT,IS` and `LOGICAL :: L_TEND`).
2. The separate `CU_ACT_FLAG(I,J)=.TRUE.` loop is folded into the kernel as its first statement (same I,J range).
3. Kernel:
   ```
   !$acc parallel loop gang vector collapse(2) &
   !$acc& private(IS,K,KFLIP,LBOT,LTOP,LPBL,LMH,LANDMASK,PCPCOL,PSFC,PTOP,PAVG,PWCOL,DQCOL,DQCOLMIN, &
   !$acc&         CUMX,QCIS,RRP,PRRT,MCOL,MPVPR,FACTL,BBOT,TTOP)
   DO J=JTS,JTE
   DO I=ITS,ITE
     IS=(J-JTS)*NI+(I-ITS)+1
     CU_ACT_FLAG(I,J)=.TRUE.
     ... original body ...
   ENDDO
   ENDDO
   ```
   Same I,J bounds as today (`ITS..ITE`, `JTS..JTE`; do not clip to IDE-1/JDE-1).
4. In the body, rename the eight local vectors: `DPCOL(x)->WS_DPCOL(IS,x)`, `DQDT->WS_DQDT`, `DTDT->WS_DTDT`,
   `PCOL->WS_PCOL`, `QCOL->WS_QCOL`, `TCOL->WS_TCOL`, `PVPR->WS_PVPR`, `JPR->WS_JPR` (each indexed `(IS,x)`).
   Delete their old `DIMENSION(KTS:KTE)` declarations.
5. `IF ( PRESENT( RTHCUTEN ) .AND. PRESENT( RQVCUTEN )) THEN` -> `IF (L_TEND) THEN`.
6. `MPVPR=MAXVAL(PVPR)` -> explicit loop with the same result:
   ```
   MPVPR=WS_PVPR(IS,KTS)
   DO K=KTS+1,KTE
     MPVPR=MAX(MPVPR,WS_PVPR(IS,K))
   ENDDO
   ```
7. `DO K=CUBOT(I,J),CUTOP(I,J)` -> `DO K=INT(CUBOT(I,J)),INT(CUTOP(I,J))` (same semantics; the bounds are REAL).
8. `GAMMA`, `LOG`, `EXP`, `ACOS`, `**` stay as written.
9. Remove the debug machinery (it is dead: `PRINT_DIAG` is always `.FALSE.`): the `PRINT_DIAG` local, `IMD,JMD`,
   `DELQ,DELT,PLYR`, the `IMD=/JMD=/PRINT_DIAG=` assignments, the whole `IF(PRINT_DIAG)THEN ... ENDIF` block with
   the two `WRITE(6,...)` statements, and the `PRINT_DIAG` actual argument of `CALL BMJ`.
10. New `CALL BMJ` argument list (the six column-array actuals are gone, the slot is first):
   ```
   CALL BMJ(IS,ITIMESTEP,I,J,DTCNVC,LMH,LANDMASK,CLDEFI(I,J)        &
           ,PSFC,PTOP                                              &
           ,PCPCOL,LBOT,LTOP,LPBL                                  &
           ,PWCOL,DQCOL,DQCOLMIN                                   &
           ,CP,R,ELWV,ELIV,G,TFRZ,D608                             &
           ,IDS,IDE,JDS,JDE,KDS,KDE                                &
           ,IMS,IME,JMS,JME,KMS,KME                                &
           ,ITS,ITE,JTS,JTE,KTS,KTE)
   ```

### C. BMJ (column routine)

1. Add `!$acc routine seq` right after the argument list / before `IMPLICIT NONE`.
2. New dummy list matching B.10: `IS` (INTEGER, INTENT(IN)) first; remove dummies `DPRS,PRSMID,Q,T,DQDT,DTDT`
   and `PRINT_DIAG`. Everything else (types, intents) unchanged.
3. Inside BMJ replace the removed array dummies by the pool (whole-token, case-insensitive, only where the name is
   followed by `(`):
   `DPRS(x)->WS_DPCOL(IS,x)`, `PRSMID(x)->WS_PCOL(IS,x)`, `Q(x)->WS_QCOL(IS,x)`, `T(x)->WS_TCOL(IS,x)`,
   `DQDT(x)->WS_DQDT(IS,x)`, `DTDT(x)->WS_DTDT(IS,x)`.
   Careful: `T(` and `Q(` must be whole tokens; `TK(`, `QK(`, `TREF(`, `TSP`, `TQ`, `QQ1` etc. are different names.
4. Replace the 24 local vectors by the pool: `APEK(x)->WS_APEK(IS,x)`, ..., `CPEcnv(x)->WS_CPECNV(IS,x)`,
   `DTVcnv(x)->WS_DTVCNV(IS,x)`, `THEScnv(x)->WS_THESCNV(IS,x)`, `TREF(x)->WS_TREF(IS,x)`, `APE(x)->WS_APE(IS,x)`
   (whole tokens only: `APE(` is not `APEK(`/`APES`/`APESK(`). Delete the old local array declarations.
   Scalars with similar names (`APES, APEKL, APESTS, TKL, QKL, PKL, CAPE, CAPEcnv, ...`) are unchanged.
5. The `TTBLEX` calls whose output is an array element (`TREF(L)`) pass `WS_TREF(IS,L)`; whose input is `THES(L)`
   pass `WS_THES(IS,L)`. (A scalar actual that is an array element is fine; no section is created.)
6. Remove the four `IF(PRINT_DIAG)THEN ... WRITE ... ENDIF` blocks.
7. No other change: keep every GO TO / label / EXIT, every expression and operand order, every commented-out line.

### D. TTBLEX

Add `!$acc routine seq`. No other change (its array dummies are explicit-shape and receive whole module tables).

### E. BMJINIT

Add `!$acc update device(STHE,THE0,QS0,SQS,STHEQ,THE0Q,PTBL,TTBL,TTBLQ)` as the last executable statement
(just before `END SUBROUTINE BMJINIT`). SPLINE and the rest of BMJINIT stay host code, unchanged.

## Acceptance (mechanical)

1. `bash tracks/BMJ/check/check_compile.sh` prints `COMPILE_RC=0`, the -Minfo lines show
   `Generating NVIDIA GPU code` for the BMJDRV loop and for `bmj` and `ttblex`, at least one cubin, and
   `MALLOC_FREE_TOTAL 0` (zero device malloc/free in every device function of the object).
2. `grep -n 'WRITE\|PRINT' phys/module_cu_bmj.F` shows no executable WRITE/PRINT inside BMJDRV/BMJ/TTBLEX.
3. No array-section or whole-array statement in BMJDRV's loop body, BMJ, or TTBLEX.
4. `diff` vs `base/tree/WRFV4.8.0/phys/module_cu_bmj.F` touches only what this spec lists.

## Verification after the build (Claude)

Build via `infra/build.pbs`; -Minfo for the file; cubin of wrf.exe: zero `(malloc)`/`(free)` in `bmj*`/`ttblex*`.
Gate arms `bmj_port`, `bmj_port_rep` (track bin), compare with `infra/cmp_wrfout.py` against base `bmj_base`
(job 7733967). Timing A/B: `CU=2, ORDER="A B B A", CASES=ocean`.
