# Porting rules for phases 46-49 (shared by all port subagents, 2026-10-20)

## Where you may write
- ONLY inside your assigned track tree `diagnostics/phase4X_*/tracks/PORT/tree/WRFV4.8.0/` and ONLY the files
  assigned to you, plus your notes file `diagnostics/phase4X_*/tracks/PORT/notes/<AGENT>.md` and your compile-check
  output dir `diagnostics/phase4X_*/tracks/PORT/cc_<AGENT>/`.
- NEVER edit: the git checkout (`/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/{phys,dyn_em,share,frame,Registry,...}`),
  `real_case_multires_derecho_build/` (production; another session installs there), any phase 44 folder
  (the base tree `diagnostics/phase44_myj_hail_20261019/tracks/COMBINED2/tree/WRFV4.8.0` is the pristine reference:
  read it, diff against it, never write it), the Registry (no new state fields) unless your brief says so.
- No `./compile`, no `make`, no `qsub`, no git commands. The lead builds each tree in batch afterwards.
- Do not delete files. Do not create files inside the tree other than the ones your brief names.

## Compile check (login node, one process)
`diagnostics/phase46_wrfsolar_20261020/infra/cc1.sh <tree> <relative .F> <your cc dir>` compiles one file exactly as
the build does but without `-w`; prints `rc, warnings, severe, implicit_copy`. Outputs only into your cc dir.
If you change module A that file B USEs, compile A first, then B, with the same cc dir. Required at the end:
rc=0, severe=0, no NEW NVFORTRAN-W warnings vs the unmodified file (compile the base copy into `cc_<AGENT>/base/`
to get the reference count), and no `Generating implicit copy*` for big arrays in your new kernels
(`grep -n "implicit copy" <log>`; prefer `present(...)`/`default(present)`).

## Base facts
- Build: NVHPC 25.9, `-acc -gpu=cc80,mem:managed -O2`. Every `grid%` array is managed memory, so host code still
  works on device data (page migration = the slowdown we remove). One MPI rank per GPU, `num_tiles=1`.
- Base tree = production 53327d25 + phase 44 (MYJ, MYNN GPU, HAILCAST v5) = install candidate COMBINED2.
- Production-physics paths must stay byte identical: your new device code may only run when the new option is on.
  When you widen an existing GPU-path selector, the previously selected configurations must execute exactly the
  same statements in the same order as before.

## Lessons learnt (read the memory note before using the construct). Notes are in
`/glade/u/home/fzhao/.claude/projects/-glade-derecho-scratch-fzhao-WRF-GPU-WRFV4-8-0/memory/`
1. `device-malloc-array-section-trap.md`: runtime-size automatic arrays and array-section expressions
   (`a(i,:,j)` actuals, `sum(x(k1:k2))`, `maxval(a(i,kts:kte,j))`) inside `routine seq` code = per-thread device
   malloc (global lock, 10x slower). Use explicit loops, fixed-size local arrays (PARAMETER max sizes) or a
   persistent slot-first scratch pool (`n8-ysu-pool-slot-first.md`, `phase27-tiedtke-port.md`: `pool(slot,k)`
   allocated once, `!$acc enter data create`, grow on demand).
2. `acc-grid-derived-type-copy-trap.md`: a kernel that names `grid%x` copies the whole TYPE(domain) per launch.
   Kernels must only see plain array dummies / local scalars.
3. `nvhpc-byref-function-stale-value-bug.md`: in `routine seq` code a store to X before a by-reference call, with X
   stored again in the same block, can be lost. Pass scalar inputs of device functions BY VALUE (`value` attribute)
   or via a local copy. Scanner: `python3 diagnostics/phase29_byref_audit_20261008/tracks/SCAN/tools/scan_byref.py
   --loose --tsv <out> <tree> <files>` must report 0 candidates for your files.
4. `nvhpc-stale-loop-carried-local-volatile.md`: loop-carried scalar locals in device code (e.g. `TSm1/TSm2`
   iterations) may be stale at -O1/-O2; mark them VOLATILE if they carry state across iterations of a DO WHILE/GOTO loop.
5. `device-libm-sincos-breaks-identity.md` / `host-vs-cuda-libm-noahmp.md`: device exp/log/pow/sin/acos differ from
   host by ULPs. Keep transcendentals that feed production paths on the host; for the new scheme accept it
   (gated GPU-vs-GPU + shared-libm oracle later). Never change arithmetic order/expressions ("statement-preserving
   port"): same statements, same order, same literals; FMA contraction is the compiler's business.
6. `acc-implicit-copyin-whole-array-trap.md`: a runtime-variable index (`a(i,kde,j)`, `tracer(:,:,:,p_x)`) can make
   NVHPC copy the whole array. Use `present(...)`/`default(present)` on every new compute construct; pass 4-D slices
   as explicit 3-D dummies.
7. Uninitialised locals: once kernels run concurrently, upstream uninitialised locals become run-to-run garbage
   (HAILCAST v5). Initialise every local the original reads before writing (record which ones in your notes).
8. `STOP`, `WRITE`, `wrf_error_fatal`, `wrf_message`, `wrf_debug` cannot run in device code: replace with an
   error-code variable (`reduction(max:ierr)` + first index) and raise the same message on the host after the kernel.
   Debug-only prints (gated by debug level): keep the host path for that case.
9. Module variables read in kernels: PARAMETER, or `!$acc declare create` + `!$acc update device` after init, or
   copy into local scalars before the kernel. Lookup tables: `declare create` + update after init.
10. Async: existing dynamics/physics kernels use `async(1)` with `!$acc wait(1)` at routine exit; follow the
    surrounding file. Do not remove existing waits.
11. Templates in the base tree: column-batch gather/`routine seq`/scatter = `phys/module_cu_kfeta.F` (phase 24),
    `phys/module_cu_tiedtke.F` (phase 27 slot-first pool); persistent scratch for stencils =
    `dyn_em/module_diffusion_em.F` `cdd_tmp1` (~lines 132-165); radiation driver device loops =
    `phys/module_radiation_driver.F` `if(residency_supported)` blocks; generated MYNN GPU =
    `phys/module_bl_mynnedmf_gpu.F` (do not hand-edit; selector in `phys/module_pbl_driver.F`).
12. Waits around host code: if host code still touches an array after your kernels (or before), make sure the
    kernels' queue is waited first (`!$acc wait(1)`), otherwise the host reads stale managed data.

## Notes file (required, `tracks/PORT/notes/<AGENT>.md`)
Files changed; per routine: what was ported, kernel strategy, what stays on host and why; selector/residency
conditions changed; uninitialised locals initialised; transcendental calls moved to device; compile-check results
(rc/warnings vs base/implicit copies); scanner result; known risks and what the run-time test must check
(namelist options to exercise, fields to compare). Also produce `tracks/PORT/notes/<AGENT>.patch` =
`diff -u` of each changed file vs the COMBINED2 base copy.
