# NVHPC 25.9 device-code lost-store defect: characterisation (track SCAN)

STATUS: FINAL. 69 cases + the phase 28 t3 reproducer, static PTX + GPU runs (job 7766257, `cases/run_all1.log`, summary
`tmp/run_all1_summary.txt`; 1 A100, 1000 columns, GPU vs host, reltol 1e-5).

## 1. Minimal reproducer

`cases/A04_store_call_store.f90` + `cases/fm.f90` (production flags, `tools/build_cases.sh P`):

```fortran
real function f1(tt)            ! module fm, separate file
!$acc routine seq
  real, intent(in) :: tt
  f1 = tt*0.5 + 1.0
end function
...
subroutine adj(..., pt, j, kk, o)  ! module cm, !$acc routine seq
  pt(j,kk) = pt(j,kk) + 1.5        ! S1  <- lost on the GPU
  o(2) = f1(pt(j,kk))              ! callee reads the pre-S1 value
  pt(j,kk) = pt(j,kk) + 0.25       ! S2
```

GPU: o(2) wrong in 1000/1000 columns (`run_all1.log`, A04). PTX `cases/b_P/A04_store_call_store/
A04_store_call_store.n001.ptx`: `ld [%rd13]; call fm_f1_(%rd13); st [%rd13]` - no store before the call.

## 2. Mechanism

Not CSE of the call result: a **lost store**. In the device code generator at `-O`/`-O2`/`-O3` (the
PGI optimizer that writes the `.gpu` LLVM IR; host code is correct), a memory location X that is
loaded and stored in one basic block is promoted to a register; the store S1 that precedes a call
is not written back because the call is not treated as a reader/writer of X, and only the last
store S2 reaches memory. The callee sees the pre-S1 value; if the callee modifies X, its update is
overwritten by S2, which is computed from the caller's register copy.

Evidence: phase 28 reproducer rebuilt (`t0/t3.n001.gpu`): pt(jl,kk) loaded once into `%lsym38`,
both updates go to `%lsym38`, one store at the end; `t0/O2/adj0.ptx` has no `st [%rd17]` before the
2nd `foeewm`; `t0/O1`, `t0/O0` keep it; host IR `t0/O2/t3.s` stores pt before the call. The
`.gpu` declaration of the callee carries no readnone/readonly attribute, so the defect is in the
PGI optimizer, not in NVVM. When the callee is in the same file/contained/interface-external,
NVVM inlines it after the store was dropped and the two calls fold to one (E01-E03: o(1)=o(2)).

## 3. Trigger rule (all must hold; confirmed by the matrix)

Inside ONE basic block of device code (`routine seq` body OR compute-construct body, including
a loop body or an IF-THEN block):
1. a store S1 to X, where X is NOT a local scalar: dummy array element, dummy scalar (by
   reference), module/pool array element, local array element, and X has been loaded in the block;
2. then a call that can read or write X: X passed by reference (same element, or an index
   expression equal at run time), the whole dummy array passed, or the callee uses X as a module
   variable;
3. then another store S2 to X in the same block (the call may sit in the RHS of S2).

Any control statement between S1 and S2 (one-line IF, IF/ELSE, loop iteration boundary) keeps S1.
Irrelevant: intent (in/inout/none), pure/elemental, function vs subroutine, real(4)/real(8),
callee in another file or inlined, `-gpu=lineinfo`, `-gpu=nofma`.

## 4. Trigger matrix (production flags; RUN = columns of 1000 with GPU != host)

| case | pattern | static PTX | RUN |
|---|---|---|---|
| A01 | f(X); X=X+c; f(X); X=X+c (dummy array element) | lost | 1000 |
| A02 | f(X); X=X+c; f(X); read X (no S2) | ok | 0 |
| A03 | cuadjtq clone (foeewm-like, libm, call inside updates) | lost | 1000 |
| A04 | X=X+c; f(X); X=X+c | lost | 1000 |
| A05 | X=X+c; f(X); read X | ok | 0 |
| A06 | X=X+c; X=X+c; f(X) | ok | 0 |
| A07 | X=const; f(X); X=const (no load of X) | ok | 0 |
| A08 | S1; read X; f(X); S2 | lost | 1000 |
| A09 | S1; f(X); one-line IF (other array); S2 | ok | 0 |
| A10 | S1; f(X); S2 in IF/ELSE | ok | 0 |
| A11 | S1; f(X); f(X)+f(Y); S2 | lost | 1000 |
| A12 | S1 to pt(j,kp); f(pt(j,kk)); S2 pt(j,kk) | ok | 0 |
| A13 | S1/S2 to pq, f(pt) (control) | ok | 0 |
| A14 | S1; f(X); read X; S2=const | lost | 1000 |
| A15 | X=X+f(X)*c twice back to back | lost | 1000 |
| A16 | X=X+c; X=X+f(X)*c | lost | 1000 |
| A17 | S1; f(X); X=max(X,y) | lost | 1000 |
| A18 | S1; one-line IF; f(X); S2 | ok | 0 |
| A19 | S1; f(X); S2 inside one IF-THEN block | lost | 1000 |
| A20 | S1; f(X); one-line IF on a local scalar; S2 (cuadjtqn kcall=2 shape) | ok | 0 |
| A21 | cuadjtqn kcall=2 clone, foeewm-like | ok | 0 in o(2),o(4); 217 in o(3) = libm-level cancellation |
| B01 | subroutine `call s1(X,r)` | lost | 1000 |
| B02 | VALUE dummy | ok | 0 |
| B03/B04 | intent(inout) / no intent | lost | 1000 / 1000 |
| B05/B06 | pure / elemental | lost | 1000 / 1000 |
| B07 | statement function (WSM6 style) | ok | 0 |
| C01 | local scalar as argument | ok | 0 |
| C02 | caller scalar dummy (by reference) | lost | 1000 |
| C03 | local array element a4(2) | lost (stores never made) | 1000 |
| C04/C05 | expression f(X+0.) / f((X)) | ok | 0 / 0 |
| C06 | arg pt(j,k2), S1/S2 pt(j,kk), k2==kk at run time | lost | 1000 |
| C07 | arg pt(j,kp) with kp=kk | lost | 1000 |
| C08 | whole dummy array passed, callee reads element | lost | 1000 |
| C09 | module array element as argument | lost | 1000 |
| C10 | callee reads module array gp(j,k) (no argument) | lost | 1000 |
| C11/C11b | S1/S2 to pq, call reads pt; distinct / aliased actuals (non-conforming) | ok / lost | 0 / 1000 |
| C12/C13 | real(8) local array element / local scalar | lost / ok | 1000 / 0 |
| C14 | dummy array: S1; fa(pt); S2; fa(pt) | lost | 1000 |
| D01 | loop it: f(X); X=X+c (one store per iteration) | ok | 0 |
| D02 | loop k: X(k)=..; f(X(k)); X(k)=.. | lost | 1000 |
| D03 | loop it: f(X); X=..; f(X); X=.. | lost | 1000 |
| D04 | loop on a local scalar | ok | 0 |
| D05 | S2 under one-line IF | ok | 0 |
| D06 | results stored to locals x/a4(1) | ok | 0 |
| D07/D08/D09 | run-time-trip loops, one store per iteration | ok | 0 |
| E01/E02/E03 | contained / same-module / external+interface (inlined by NVVM) | lost | 1000 each |
| E04 | foeewm clone, A01 shape | lost | 1000 |
| F01 | X=X+c; call sinc(X) (callee increments X); X=X+c | lost (callee update lost too) | 1000 |
| F02 | read; call sinc(X); read | ok | 0 |
| F03/F04 | callee modifies X via whole array / module array | lost | 1000 / 1000 |
| F05/F06/F07 | S1; callee modifies X; caller reads X / IF reads X / KF-Eta tpmix2 shape | ok | 0 |
| G01 | A01 shape directly in a `parallel loop` body | lost | 1000 |
| H01-H05 | local array passed whole; local element stored once | ok | 0 |
| t3 | phase 28 reproducer (`t0/t3.exe`) | lost | item 4: 1000 |

## 5. Flags and directives (RUN on A01 A03 A04 A15 C03 C08 C10 D02 E02 F01 G01; B02 control)

| flags | triggering cases fixed |
|---|---|
| `-O1` (and `-O0`, static) | all 11 |
| `-O`, `-O3`, `-gpu=nolineinfo`, `-gpu=...,nofma` | none |
| `-Minline` | only E02 (front-end inlining of a same-module function) |
| `-Mnolre` / `-Mnopre` / `-Mnodse` / `-Mnovect` / `-alias=traditional` | none (static, phase 28 t3) |
| `!pgi$r opt=1` as first line of the routine | all routine-seq cases (not G01: directive not in the kernel's routine) |
| `!$pgi opt=1`, `!DIR$ OPTIMIZE:1`, `!dir$ noopt` | none (static) |

Global workaround: `-O1` on device files. Not needed for production: the scan (SCAN.md) finds no
triggering site, and `-O1` changes host and device codegen in every file it touches, so wrfout
would not be byte identical. Not measured on WRF (no build/gate was run).
Targeted workaround: `!pgi$r opt=1` in a routine that has the pattern (same effect as the VALUE fix).

## 6. Safe coding rules for device code

1. Scalar inputs of `routine seq` helpers: `value` dummies (the phase 28 fix). This covers the
   common case.
2. Caller side: pass a local scalar copy (`tt = pt(i,k); f(tt)`) or an expression `f((pt(i,k)))`.
3. Never store to X, call something that reads/writes X (by reference, via its whole array, or
   as a module/pool variable), and store to X again in the same basic block, unless X is a local
   scalar. Splitting the block with a control statement keeps the store, but do not rely on it.
4. Check with `tools/scan_byref.py` (source) and `tools/ptx_heldacross.py` (PTX: a load of X before
   a call taking &X and a store to X after it with no reload between).
