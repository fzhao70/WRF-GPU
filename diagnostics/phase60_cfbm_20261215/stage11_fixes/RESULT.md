# Phase 60 stage 11: fixes for defects F1 and F2 of the CFBM GPU port

Date: 2026-12-16. Worktree `phase60_wt`, branch phase60_cfbm, base commit bd49fae61.
- The edits are uncommitted, in 6 files under `phys/fire_behavior/`.
- Paths are relative to this folder (`stage11_fixes/`) unless they are absolute.
- Jobs: develop queue, 1 GPU (4 GPUs for job 8566921), job name p60_fix. There were 6 of mine (8566807, 8566814, 8566919, 8566920, 8566921, plus the login-node checks) and 2 from the sub-agent (8566914 failed on a permission bit, 8566932).

## 1. Root cause of F1 (`Count_bad_forcing_d` flags every cell in host -O2 builds)

**Verdict: this is an nvfortran 25.9 host-inliner defect, not non-conforming source.**

**What goes wrong.**
- `Forcing_is_bad_d` has VALUE dummies, and it passes one of them on to another function (`Fmc_is_nonpositive_d` etc.).
- When the front end inlines both functions into the loop at -O2, it drops the copy of the actual argument into the VALUE temporary.
- The inlined compare then reads an uninitialised stack slot, so the result does not depend on the data.

**Reproducer.** Stage 9 `v_nonpos_t.F90` reduced one change at a time (`repro/variants.sh` -> `repro/variants.txt`; host `-O2 -tp=zen3`, valid input, expected counts 0 / 0 / 1296).

| Variant | Counts |
|---|---|
| as stage 9 (`ix = transfer (x, ix); ix <= 0`) | 0 / **1296 / 0** (wrong) |
| mold constant `transfer (x, 0_INT32)` (vA) | wrong, same |
| helper dummy intent(in) instead of VALUE (vB) | wrong, same |
| not pure (vC) | wrong, same |
| ix defined before transfer (vD) | wrong, same |
| **helper without transfer: `x <= 0.0` (vF)** | **1296 / 2592 / 1296 (wrong)** |
| **outer function (`Forcing_is_bad_d`) dummies intent(in) instead of VALUE (vE)** | 0 / 0 / 1296 (correct) |
| no VALUE anywhere (vG) | correct |

What the variants show:
- `transfer`, the mold, PURE and the helper's VALUE are all irrelevant.
- The trigger is a VALUE dummy of the middle function that is passed to an inlined callee.

**Minimal reproducer `repro/r4.F90`.** It is 4 VALUE reals plus a helper `y <= 0.0`, with no `transfer`.
- At `-O2`, a bad input (t = -5) gives count 0, against 1296 expected.
- It is correct at `-O1`, at `-O2 -Mnoinline`, and with the outer dummies intent(in).
- `-Minfo=inline` reports `is_bad inlined` and `is_nonpos inlined`.

**LLVM IR (`repro/r4_O2_value.s` vs `repro/r4_O2_intentin.s`).**
- In the VALUE build, the only float loads in `count_bad` are from `%..inline_365`.
- That slot has 0 stores, and the array `t` is never loaded: the compare `fcmp ole %..inline_365, 0` is hoisted out of the loop.
- The intent(in) build loads `t(i,j)` (`load <8 x float>`).

**Conformance.**
- gfortran 12.2 `-std=f2008 -Wall -pedantic -fcheck=all -O2` compiles r4 and gives correct counts (`repro/gnu_check.txt`).
- The only standard nit in the old helpers is `-huge (ix) - 1_INT32`, which is outside the symmetric integer model (gfortran -pedantic warning). It is not causal: vF fails with no integer code at all.

**GPU target.**
- `repro/gpu_tbl.out` (job 8566807, A100, WRF flags `-O2 -tp=zen3 -acc=gpu -gpu=cuda12.9,cc80,lineinfo,mem:managed`):
  - r4 counts correctly on the device (0 / 1296).
  - The same r4 built host-only in that job counts 0 for a bad input.
- Why the device is not affected: with `-acc` the front end does not inline routine-seq calls in compute regions.
  - The device IR (`repro/keep_r4/r4.n001.gpu`) shows `call @m4_is_bad_(float %li104, ...)` with the array values loaded and passed by value. The NVVM back end inlines that call correctly.
  - In the actual WRF compile, `inline_check.sh` -> `inline_check.txt` recompiled the 9 CFBM files with device code using the exact build-log command line, without -w, plus `-Minfo=inline`. Result: **0 inlining messages**, 16 `acc routine seq` procedures, 0 warnings.

**So was the GPU build safe by construction?** No. It was safe because of how this compiler treats device code (no front-end inlining there), not because the source avoided the pattern.

**After the fix the trigger is gone on both targets.** A scan of every `acc routine seq` procedure in `phys/fire_behavior` shows that none calls another CFBM procedure (16 procedures, all `calls=none`). At bd49fae61, `Forcing_is_bad_d` was the only one: it called `Fmc_is_finite_d`, `Fmc_is_negative_d` and `Fmc_is_nonpositive_d`.

**Second finding: the old bit tests did not match the host routine on nvfortran.**
- nvfortran sets denormals-are-zero / flush-to-zero on the host by default (`repro/daz.F90`):
  - `-minsub < 0.0` is F at -O0, -O2, and with -acc;
  - it is T only with `-Mnodaz -Mnoflushz`.
- The device compares are `.ftz` (`setp.*.ftz.f32` in `repro/keep_tbl/tbl_one.n001.ptx`).
- So the host `Validate_forcing` treats subnormals as zero, but the old exact-IEEE bit tests did not.
- In the special-value table (section 2) the old helpers differ from the host routine in 10 of 115 forcing cases and 2 of 23 class cases, all of them subnormal: T2 or PSFC = +subnormal, and q2, rain or fmc_gc = -subnormal.
- Under gfortran (no DAZ) old = new = host (`repro/gnu_check.txt`).

## 2. Fixes

`git diff --stat HEAD`: 6 files, +40 / -66, all in `phys/fire_behavior/`; `git status` shows nothing else modified.

**F1a: device checks** (`physics/fmc_wrffire_mod.F90`).
- `Forcing_is_bad_d` (lines 727-749; still `pure`, `!$acc routine seq`, VALUE dummies) now holds the three `Validate_forcing` tests written per value, with no procedure call:
  - `.not. (ieee_is_finite (rain_in) .and. ... )`;
  - `>= NF90_FILL_FLOAT`;
  - `t_in <= 0.0 .or. p_in <= 0.0 .or. q_in < 0.0 .or. rain_in < 0.0`.
- `Count_bad_moisture_classes_d` (lines 774-776) now uses `.not. ieee_is_finite (x)` and `x < 0.0`, the statements of the host `Check_moisture_classes`.
- `Fmc_is_finite_d`, `Fmc_is_negative_d` and `Fmc_is_nonpositive_d` are removed; they had no other users.
- The comments at lines 698-699 and 729-732 are updated.
- `ieee_is_finite` works in device code with nvfortran 25.9: it compiles for `-acc=gpu`, and the device PTX has no call for it.

**Proof of equivalence: special-value table.**
- `repro/tbl.F90`, with the check functions copied verbatim from the source by `repro/extract.sh`, old from bd49fae61 and new from the worktree, all in one file so that nvfortran can inline.
- Values: ±0, ±min and ±max subnormal, ±tiny, ±1, 0.008, 300, 9e4, ±huge, ±Inf, ±qNaN, sNaN, FILL, and FILL ± 1 ULP.
- Each value is placed at each of the 4 forcing positions and in all 4 at once (115 cases), plus 23 fmc_gc class cases.
- Each case runs the real `Count_bad_*` kernel on one cell. The reference is the host statements evaluated on the host.

| Build | new vs host routine | old vs host routine | Stage 9 reproducer, old / new (init, later, t2 = 0; expected 0 0 1296) |
|---|---|---|---|
| A100, WRF flags, with and without mem:managed (job 8566807) | **0/115, 0/23** | 10/115, 2/23 (subnormals) | 0 0 1296 / 0 0 1296 |
| nvfortran host -O0, -O1, -O2 -Mnoinline (`repro/host_tbl.txt`) | 0, 0 | 10, 2 | 0 0 1296 / 0 0 1296 |
| nvfortran host -O2 -tp=zen3, -fast -O3 | **0, 0** | 42, 2 | **1296 1296 1296** / 0 0 1296 |
| gfortran 12.2 -O2 | 0, 0 | 0, 0 | 0 0 1296 / 0 0 1296 |

The only device behaviour that changes is for subnormal forcing or fmc_gc, which now follows the host routine (flushed). The arithmetic of the model is untouched.

**F1b: selectors.** In each of `Cfbm_ls_on_device` (`physics/level_set_mod.F90` 2317-2348), `Cfbm_phys_on_device` (`physics/fire_physics_mod.F90` 145-176), `Cfbm_coupling_on_device` (`io/wrf_mod.F90` 414-447) and `Cfbm_halo_on_device` (`share/mpi_dev_mod.F90` 54-85):
```
#if defined(WRF_OPENACC) || defined(_OPENACC)
      (the unchanged environment test, cached, with its message)
#else
      return_value = .false.
#endif
```
- This is the complete list of selectors: a grep for `get_environment_variable` and `_on_device` in `phys/fire_behavior` and `dyn_em`.
- Every `_d` call in fire_model_mod, fire_driver_mod, mpi_dev_mod and module_first_rk_step_part1 sits behind one of these four.

Which macro reaches the compiler in each build:
- **WRF make build.** `arch/postamble` `.F90.o` runs `/lib/cpp -traditional-cpp` with `-DWRF_OPENACC` (from ARCH_LOCAL of the A100 stanza, `configure.wrf:148`). nvfortran then compiles the `.tmp.f90`, which it does not preprocess, so `_OPENACC` is never seen there.
- **Upstream CMake / standalone build, and WRF CMake** (`phys/CMakeLists.txt:461` `add_subdirectory(fire_behavior)`). The compiler preprocesses `.F90` itself and defines `_OPENACC` only with `-acc` / `-fopenacc`.

How the guard was verified in each build:
- **WRF GPU build.**
  - In `build_fix2/WRF/phys/fire_behavior/*/*.tmp.f90`, the four selector bodies keep the environment test (2 `get_environment_variable` calls each, no `.false.` branch).
  - Every run printed the four `runs on the device` lines.
- **WRF build without OpenACC.** The same `/lib/cpp` command from the build log, minus `-DWRF_OPENACC` (`cppcheck/*.noacc.bb`), reduces all four selectors to `return_value = .false.`. With the flag (`*.acc.bb`) the device branch is kept.
- **Upstream CMake host-only builds** (sub-agent, `unit_tests/RESULT.md` section 4):
  - With each build's own flags plus -E, all four selectors reduce to `.false.` in nv serial, nv MPI, gnu serial and gnu MPI. `-acc` keeps the device branch.
  - No `runs on` line appears in any of the 24 model logs.
  - `nm`: no OpenACC symbols in `mpi_dev_mod.o` or in the executables.
  - `ldd`: no libacc* and no libcuda*. `libnvhpcatm` is the host atomics library, which the upstream base executable also links.
- `mpi_dev_mod.F90` compiles in serial and MPI builds without OpenACC: its `!$acc` / `host_data` lines are comments there, and the device exchange is no longer reached.

**F2: standalone build plumbing** (`CMakeLists.txt`).
- Line 87: `share/mpi_dev_mod.F90` added to `_share_files` after `share/mpi_mod.F90`. It uses `mpi_mod` and `stderrout_mod`; CMake orders the Fortran modules itself.
- Lines 37-41: for GNU >= 10, `-fallow-argument-mismatch` is appended to `CMAKE_Fortran_FLAGS`. This is needed for `share/mpi_mod.F90` since the port changed `mpi_f08` to `mpi` (stage 9 finding F2b). WRF's GNU configure already passes it.
- Other source lists checked:
  - `compile.sh` and `compile_legacy.sh` only call cmake.
  - `tests/unit/CMakeLists.txt` adds wrf_mod, coupling_mod and interp_mod to two tests; they find `mpi_dev_mod.mod` through `CMAKE_Fortran_MODULE_DIRECTORY`, as the builds show.
  - `nuopc/CMakeLists.txt` links firelib.
  - The WRF make build already lists `mpi_dev_mod.o` (`phys/Makefile:722`).

## 3. Proofs

### (a) Upstream tests
Sub-agent, `unit_tests/RESULT.md`. Fresh copy of the fixed `phys/fire_behavior` (diff -r against the worktree is empty). The shipped CMakeLists.txt was used with no private patch, built on the login node with -j 1. The `pr` suite ran in PBS 8566932. Counts were rechecked from the suite logs.

| Build | Stage 11 | Stage 9 |
|---|---|---|
| nvfortran 25.9 serial (-fast -O3) | **90/90** | 88/90 |
| nvfortran MPI | **95/95** | 91/95 (and failed to build as shipped) |
| GNU 12.2 Strict serial | 90/90, github-pr 4/4 | 90/90 |
| GNU Strict MPI | 95/95, github-pr 8/8 | 95/95 (with private patch; failed as shipped) |

Base (stage 9) vs port comparison:
- nv serial: **14/14 files byte identical**. In stage 9 it was 10/14: circle and fuels differed, and the terrain files were missing.
- GNU serial: 14/14.
- GNU MPI: 28/28.

### (b) GPU build with the fixes
**Build.** `build_fix2`: incremental build, job 8566814, 170 s, rc 0. It recompiled 10 CFBM files plus start_em, module_first_rk_step_part1 and solve_em. wrf.exe sha256 cd9614b72aa3da2e. All tracked `phys/fire_behavior` files equal the worktree. `stage8_final` was not touched.

**Runs and comparisons.** Run directories `runs/<job>/<name>`; comparisons in `cmp/` (byte `cmp` of every output file, plus `cmp_gate.py`).

| Run | Reference | Result |
|---|---|---|
| D1, default hill, 420 s, 1 GPU (8566919) | stage 8 `8557976/D1` | **15/15 files byte identical** |
| D1b, repeat | D1 | 15/15 byte identical |
| D4, 2x2 (8566921) | stage 8 `8557977/D4` | 15/15 byte identical |
| sD4, strong fire, 600 s, 2x2 | stage 8 `8557977/sD4` | 21/21 byte identical |
| fmtD, fuel moisture 2b (strong+sfc+tsk+fm), 600 s | stage 8 `8557981/fmtD` (= stage 7) | **21/21 byte identical** |
| rainD, stage 9 test 2 rain case, 60 min, fmoist_dt 60 | stage 9 `8565963/rainD` | **121/121 byte identical** |
| fm0D, error path 2e (T2 = PSFC = 0) | stage 7 `8557695/fm0D` | stops with the same `STOP:FMC requires positive temperature and pressure and nonnegative humidity and rain` at rsl.error line 37, 0 completed steps; rsl.error.0000 identical except timing and abort lines; wrfout at 0 s identical |
| hH, WRF_CFBM_HOST=1, 420 s (8566920) | stage 8 `8557976/hH` (= gates H) | **15/15 files byte identical**; the same 3 host-selector lines as stage 8; 2.955 s/step |

- **Valid forcing counts zero.** fmtD (11 moisture updates) and rainD (61 updates, rain wetting active) both completed. Any nonzero `Count_bad_forcing_d` stops the run, so the count was 0 at every call.
- **Why the device results are identical.** The checks feed only a stop or continue decision, never arithmetic. For non-subnormal inputs, the new and old predicates agree on the device (section 2 table).

### (c) Scope of the change
```
 phys/fire_behavior/CMakeLists.txt               |  6 ++
 phys/fire_behavior/io/wrf_mod.F90               |  6 ++
 phys/fire_behavior/physics/fire_physics_mod.F90 |  6 ++
 phys/fire_behavior/physics/fmc_wrffire_mod.F90  | 76 ++++---------------------
 phys/fire_behavior/physics/level_set_mod.F90    |  6 ++
 phys/fire_behavior/share/mpi_dev_mod.F90        |  6 ++
 6 files changed, 40 insertions(+), 66 deletions(-)
```
`git status`: only these 6 files are modified. The rest is untracked `diagnostics/`. Nothing outside `phys/fire_behavior` changed.

## 4. Open items
- The nvfortran defect itself is still in the compiler. A small reproducer is in `repro/r4.F90`. No other CFBM routine-seq procedure has the pattern, but any future routine-seq procedure with VALUE dummies that calls another procedure would bring it back for host execution. It is not reachable now that host-only builds never run `_d` code.
- Device semantics for subnormal forcing changed to match the host routine (DAZ / FTZ on both nvfortran targets). No run here had subnormal forcing.
- The nvfortran MPI base cannot be built (no `mpi_f08` in Cray MPICH for NVHPC), so the nv MPI port has no base comparison.
- The `-fallow-argument-mismatch` CMake change was not part of the requested F2 (missing source). It was added because, without it, the shipped GNU MPI build fails.
