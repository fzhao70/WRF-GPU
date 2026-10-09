# NTK_port result (2026-10-08): New Tiedtke cu_physics=16 on the GPU

Binary `bin/wrf.exe` **08a12f8c** (build jobs 7764086 + 7765457) = base 1b7ea5e9 sources + `NTK_physics_mmm.patch`
(phys/physics_mmm/cu_ntiedtke.F90, submodule) + `NTK_superproject.patch` (phys/module_cu_ntiedtke.F, phys/module_cumulus_driver.F,
dyn_em/module_big_step_utilities_em.F, dyn_em/solve_em.F). Not installed, not committed. Superseded first binary: `bins/v1_b1f81639`
(device-compiler bug, below). Optimization is out of scope here (NTK_opt builds on this binary; `STATUS.md`).

| criterion | result | job ids |
|---|---|---|
| 1. dry gates, port vs base (5 km ocean, coast; 600 s, history every step, NTK_base IOFIELDS) | **byte identical** (2 files, 287 vars each), GATE PASS | 7765521 vs 7763481; 7765522 vs 7763482 |
| 1. dry same-binary repeat | **byte identical** (ocean, coast) | 7765521, 7765522 |
| 2. moist / wet repeat (GPU vs GPU) | **byte identical**: moist ocean, moist coast, wet ocean, wet coast | 7765523, 7765524 |
| 2. firing, port vs base (`logs/cmp2/firing_*.txt`) | same pattern every frame; RAINCV>0 columns frame 1 base/port: moist ocean 0/0, moist coast 25291/25292, wet ocean 28620/28625, wet coast 46857/46845; frame 15: 114/114, 23983/23982, 48361/48358, 50407/50410 | vs 7763483, 7763484 |
| 2. port vs base, first frame after step 1 (ULP, not gated; `logs/cmp2/ulp_*.txt`) | moist ocean: 0 variables differ. Moist coast 20, wet ocean 24, wet coast 24 variables; e.g. wet coast RTHCUTEN 1,034,013 values differ (1/2/3/>3 ULP: 725,990/143,270/28,410/136,343), RAINCV 45,432 (1,868/1,707/1,587/40,270) | 7765523/7765524 vs 7763483/7763484 |
| 3. shared code: tk_ocean (cu=6), tk_wet_coast (cu=6), kf_ocean (cu=1), ocean and coast (cu=0) vs base | **byte identical** (all 5) | 7765521/7765522/7765524 vs 7763481/7763482/7763484 |
| 4. performance (A = base, B = port, CU=16) | **PASS**: -79.1% (5 km ocean), -78.9% (5 km coast), -89.1% (5 km wet coast), -89.3% (1 km 8 A100) | 7765530, 7765531, 7765532 |
| compile checks | standalone + build: 0 NVFORTRAN-S/F; 6 kernels; 26/26 `acc routine seq`; no implicit data clause on any pool array or cu_ntiedtke_common variable (`logs/minfo_ntk.txt`, `logs/minfo_summary.txt`); **0 (malloc)/(free)** in the build objects (`logs/malloc_check_build2.txt`) | 7765457 |
| source checks | `tools/subst_check.py` PASS (1903 statements, 0 unpermitted differences, `logs/subst_check.txt`); my independent normalized diff (`tools/claude/normdiff.py`, `logs/claude_normdiff_v2.txt`) shows only the spec'd edits; generator reproduces the tree files byte for byte | - |
| logic check (host harness on dumped model inputs, `harness/`) | port source on the host = original on the host, **0 differing columns** in 4 case-steps (moist ocean, wet coast x steps 1, 2) at -O2 -Mnofma -Mnovect (v1 source) and at -O0 (v1 and v2 sources) | 7765217/8, 7765689/90 |

## Changes

* **Scheme (`cu_ntiedtke.F90`, Codex via `tools/port_ntiedtke.py`, spec `SPEC.md`, 2 iterations, session 01a11c5c; reviewed line by line).**
  One column per GPU thread; 26 `!$acc routine seq` routines (cu_ntiedtke_run split into parts a..f, cumastrn into a..d, cuinin,
  cutypen, cuascn, cudlfsn, cuddrafn, cuflxn, cudtdqn, cududvn, cuadjtqn, cubasmcn, cuentrn, 5 foe* functions); 105 `do jl` and
  7 `do j=1,lq` loops removed (bodies unchanged); the 4 cuascn `jll` gather loops -> `if (jlm > 0)`; `zmfs(:)=1.` -> `zmfs(jl)=1.`;
  assumed-shape dummies -> explicit shape; errmsg/errflg removed from the device routines. Persistent slot-first pool: 176 module
  allocatables (147 REAL, 17 INTEGER, 12 LOGICAL), 22,536 B per column at 59 levels (+3.8 KB driver pool), `declare create`.
  Deleted unused locals: cumastrn pmean/zsfl/zdqcv/zmfuvb, cutypen plude, cuascn eta/dz/zmfuu/zmfuv/zpbase/zodetr/jlx.
  The 18 cu_ntiedtke_common run-time constants: `declare create` + `update device` only when cu_ntiedtke_init's inputs change.
  No row split / row reduction: NTK_base harness shows every row coupling is result-neutral (0 columns).
* **WRF driver (`module_cu_ntiedtke.F`)**: pre_run/run/post_run fused into 6 kernels per batch of whole rows (K1 gather/flip + run
  part a; K2 cuinin+cutypen; K3 cuascn; K4 downdrafts+closure; K5 cuflxn/cudtdqn/cududvn; K6 run tail + post + scatter), all
  `async(1)`, one `wait(1)`; NTK_NSLOT_MAX 131072 (one batch per tile up to that).
* **Device-compiler bug found and fixed (v2)**: v1 (b1f81639) passed the dry gates but fired much more than base on moist/wet
  (moist ocean frame 1: 611 columns vs 0). Host harness: port = original on the host (0 columns), so not a logic error. Staged
  device-vs-host pool comparison: cuinin's cuadjtqn(kcall=0) output wrong (ztenh up to 0.8 K, zqenh 6% off). 10-line repro
  (`harness/adj/t3.f90`): with NVHPC 25.9 device code, the second `foeewm(pt(jl,kk))` after `pt(jl,kk)` is updated returns the
  FIRST call's value (by-reference argument, call result reused across the store); -gpu=noflushz / nofma do not change it.
  Fix: the five foe* functions take `tt` by VALUE (5 declarations; arithmetic unchanged; -O0 host builds of v1, v2 and the original
  are bit identical). v2 then matches base firing and is 0-diff at moist ocean step 1.
* **Coupling (superproject)**: driver G3/NTiedtke RTHFTEN/RQVFTEN loop -> device (synchronous); phy_prep_part2 RTHFTEN
  decoupling + use_theta_m loop -> device `async(1)` + `wait(1)` (host/device FMA contraction checked in host asm + SASS, `AUDIT.md`);
  tmppratec device copies for cu=16; t2_batch enabled for NTIEDTKESCHEME (audit `AUDIT.md`: adds only the device set_tend of RTHFTEN).

## Timing (infra/ab.pbs, ORDER="A B B A", mean s/step, first 3 steps dropped; A = base 1b7ea5e9, B = port 08a12f8c; `logs/ab2_table.txt`)

| case | job | A r1 / r2 | B r1 / r2 | A mean | B mean | B vs A | CU=0 ref (B binary) | New Tiedtke over CU=0 |
|---|---|---|---|---:|---:|---:|---|---:|
| 5 km 4 A100 ocean, dry | 7765530 | 0.33455 / 0.33411 | 0.06958 / 0.07034 | 0.33433 | 0.06996 | **-79.1%** | 0.06347 (7765533) | +6.49 ms (+10.2%) |
| 5 km 4 A100 coast, dry | 7765530 | 0.34246 / 0.34501 | 0.07250 / 0.07238 | 0.34374 | 0.07244 | **-78.9%** | 0.06575 (7765533) | +6.69 ms (+10.2%) |
| 5 km 4 A100 coast, wet | 7765531 | 0.67119 / 0.66802 | 0.07326 / 0.07313 | 0.66961 | 0.07320 | **-89.1%** | 0.05921 (7765535) | +13.99 ms (+23.6%) |
| 1 km 8 A100 ocean, dry | 7765532 | 2.16348 / 2.16164 | 0.23160 / 0.23164 | 2.16256 | 0.23162 | **-89.3%** | 0.19906 (7765534) | +32.56 ms (+16.4%) |
| CU=0 5 km ocean (no regression) | 7765533 | 0.06327 / 0.06347 | 0.06348 / 0.06346 | 0.06337 | 0.06347 | +0.16% (noise) | | |
| CU=0 5 km coast (no regression) | 7765533 | 0.06592 / 0.06591 | 0.06585 / 0.06565 | 0.06592 | 0.06575 | -0.25% (noise) | | |

Wet coast: the CU=16 runs take 52 steps, the CU=0 run 53 (adaptive dt), so its over-CU=0 figure is approximate. v1 timings
(7764250-7764254, `logs/ab*.log`) are within 1.1% of v2. Profiling/tuning is left to NTK_opt (scope change from the user).

## Files

`SPEC.md`, `NTK_physics_mmm.patch` (paths `a/phys/physics_mmm/cu_ntiedtke.F90`, phase 23 format: `git apply`/`patch -p1` from the WRF
root, or `patch -p3` inside phys/physics_mmm; both verified on scratch copies), `NTK_superproject.patch`, `AUDIT.md`, `STATUS.md`,
`RESULT.md`; `tools/` (port_ntiedtke.py, subst_check.py, compile_ntk.sh, check_minfo.py, check_malloc.sh, check_sass.py,
pool_manifest.json, orig/, claude/ = my normdiff.py, firing.py, ulp_frame1.py); `harness/` (build.sh, run.pbs, cmp2.py, dbg.pbs,
dbgcmp.py, adj/ = the compiler-bug repro, run*_*.log results); `logs/` (builds, minfo, malloc, subst_check, cmp/ = v1, cmp2/ = v2,
jobs.txt); `codex/` (prompts, run logs, last messages); `arms/`; `gates/<job>/`; `runs/<job>/`. Deleted after comparison:
wrfout of the superseded v1 gates 7764229-7764232 and of the sync test 7765154, the dump files of 7765190, harness .out files.
