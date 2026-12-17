# CFBM upstream unit and regression tests on the phase 60 port

Date 2026-12-16. Worktree `phase60_wt`, branch `phase60_cfbm`, commit bd49fae61.
Everything here was built and run in private copies. No source file in the worktree was edited, and nothing was committed.

- `src_port/` is a copy of `phys/fire_behavior` at bd49fae61.
- `src_base/` comes from `git archive 1b5cd3c75 phys/fire_behavior` (upstream NCAR/fire_behavior f456cd5f0).
- `logs/diff_base_port_files.txt` lists the 11 changed files and the 1 new file (`share/mpi_dev_mod.F90`).

**Verdict: the tests are feasible and they ran.**
- With GNU Strict (the upstream CI configuration), the port passes every test. This covers 90/90 serial and 95/95 MPI tests, including the upstream `github-pr` baseline. The port output is byte-identical to the upstream base in all 42 files compared.
- With NVHPC 25.9 host-only at -O2 or higher, the port fails the 2 terrain cases (serial) and the 4 terrain cases (MPI). The cause is an nvfortran `-O2` inlining miscompile in the port's new function `Count_bad_forcing_d` (`physics/fmc_wrffire_mod.F90`). Section 4 has the details.

## 1. How the tests are built and run

- **Build:** `compile.sh` drives CMake ≥3.20. `tests/unit/CMakeLists.txt` has 85 Fortran CTests plus `namelist_broadcast_mpi` when DM_PARALLEL is on. `tests/regression/CMakeLists.txt` registers 1 Python harness test (`regression_python`, 45 unittest cases) and the generated model cases from `cases.yaml`.
- **Run:** `python tests/regression/regression.py suite --suite {quick,pr,unit,restart,full} --build-dir B --run-root R`. This calls CTest by label.
- **Libraries:**
  - netCDF-Fortran and MPI are required (MPI only with DM_PARALLEL).
  - ESMF is needed only for `--nuopc` or `--esmx`. Those were not built here.
  - pFUnit is not used. The unit tests are plain Fortran programs that CTest checks by regex.
  - Python ≥3.11 needs numpy, netCDF4 and PyYAML. NCAR's `npl-2026a` Python 3.13.11 has numpy 2.3.5, netCDF4 1.7.4 and PyYAML 6.0.3, which are exactly the pinned versions. Nothing was downloaded.
- **Harness guards:**
  - `run_case.py:123` refuses model runs without `PBS_JOBID` on /glade (`logs/suite_nv_serial_port_quick_LOGIN_NODE.log`). The model cases therefore ran in PBS.
  - On the login node under the GNU env, `import netCDF4` aborts in `MPI_Init` (UCX). `UCX_TLS=self,sm` fixes this (`logs/gnu_python_netcdf4_import_login.txt`). The scripts set it.
- **Baseline:** the upstream baseline `baselines/github-pr` is used only for GNU `Strict` builds (`CFBM_REFERENCE=AUTO`). NVHPC builds run without a historical reference: they still get the physical checks and the cross-execution comparisons.

Scripts:
- `scripts/build.sh`: wraps compile.sh, with `-j 1` on the login node.
- `scripts/suite.sh`
- `scripts/p60_unit.pbs`: PBS job 8566010.
- `scripts/compare.py`: byte and field comparison.
- `scripts/build_nv_flags.sh`: flag variants.
- `debug/run1.sh`: direct serial runs.

## 2. Builds

| Build | Compiler / flags | Result | Log |
|---|---|---|---|
| nv serial port | nvfortran 25.9 `-fast -O3` (CMake NVHPC Release default), host-only | OK | build_nv_serial_port.log |
| nv serial base | same | OK | build_nv_serial_base.log |
| nv MPI port, CMakeLists as shipped | mpif90 (Cray MPICH 8.1.32 nvidia) | **FAIL**: `Unable to open MODULE file mpi_dev_mod.mod` (level_set_mod.F90:28) | build_nv_mpi_port_asis.log |
| nv MPI port, private CMakeLists patch | same | OK | build_nv_mpi_port.log, cmake_patch_port.diff |
| nv MPI base | same | **FAIL**: `Unable to open MODULE file mpi_f08.mod` (mpi_mod.F90:102). No `mpi_f08*.mod` exists under cray-mpich 8.1.32 `ofi/nvidia` | build_nv_mpi_base_asis.log, env_nvhpc.txt |
| gnu serial base, port | gcc 12.2.0, cray-mpich 8.1.25, `Strict` (-O2 -ffp-contract=off ...) | OK | build_gnu_serial_*_strict.log |
| gnu MPI port, without extra flag | same | **FAIL**: gfortran `Type mismatch between actual argument` in mpi_mod.F90 (Mpi_Send/Mpi_Recv with REAL(8) and INTEGER buffers under legacy `use mpi`) | build_gnu_mpi_port_strict_noallowmismatch.log |
| gnu MPI base, port, with `-fallow-argument-mismatch` | same + flag, applied to both copies | OK | build_gnu_mpi_*_strict.log, cmake_patch_*.diff |

Port build issues, none of which affects the WRF build (`phys/Makefile` already lists `mpi_dev_mod.o`):

- **(a) Missing CMake source.** `phys/fire_behavior/CMakeLists.txt` does not list `share/mpi_dev_mod.F90`, so the standalone MPI build of the port cannot compile. Fix: add `share/mpi_dev_mod.F90` to `_share_files`.
- **(b) gfortran flag needed.** After the `mpi_f08` → `mpi` change, gfortran ≥10 needs `-fallow-argument-mismatch` to compile `share/mpi_mod.F90` with DM_PARALLEL. WRF's GNU configure already passes this flag.

Both patches were applied only to the private copies. The diffs are in `logs/cmake_patch_*.diff`.

## 3. Test results (CTest counts; model cases ran in PBS job 8566010 on deg0050)

| Build | Suite | Passed / total | Failed | Log |
|---|---|---|---|---|
| nv serial base | unit (login) | 86/86 | — | suite_nv_serial_base_unit.log |
| nv serial port | unit (login) | 86/86 | — | suite_nv_serial_port_unit_clean.log |
| nv serial base | pr | 90/90 | — | suite_nv_serial_base_pr.log |
| nv serial port | pr | **88/90** | standalone_terrain_{u10m,u3d}_small_serial | suite_nv_serial_port_pr.log |
| nv MPI port | pr | **91/95** | standalone_terrain_{u10m,u3d}_small_{mpi1,mpi4} | suite_nv_mpi_port_pr.log |
| nv MPI base | — | not built (no mpi_f08 for nvfortran) | | |
| gnu Strict serial base | pr | 90/90; 4/4 github-pr reference PASS | — | suite_gnu_serial_base_strict_pr.log |
| gnu Strict serial port | pr | 90/90; 4/4 github-pr reference PASS | — | suite_gnu_serial_port_strict_pr.log |
| gnu Strict MPI base | pr | 95/95; 8/8 github-pr reference PASS | — | suite_gnu_mpi_base_strict_pr.log |
| gnu Strict MPI port | pr | 95/95; 8/8 github-pr reference PASS | — | suite_gnu_mpi_port_strict_pr.log |

What the totals contain:
- Serial: 85 Fortran unit tests, `regression_python`, and 4 serial model cases (circle, fuels, terrain u10m, terrain u3d).
- MPI: the same plus `namelist_broadcast_mpi` (4 ranks), with the 4 model cases run as mpi1 and mpi4.
- `pr` and `quick` select the same tests in these builds. OpenMP/hybrid, NUOPC/ESMX and the `restart` suite were not run.

A unit-test fixture quirk affects both base and port, and is not caused by the port. `coordinate_precision_unit` names its file `coordinates-<system_clock tick>-5.nc` and creates it with `NF90_NOCLOBBER`. Under nvfortran the first tick is 0, so a second run in the same build directory fails with `NetCDF: File exists`. The base shows the same failure when rerun (`suite_nv_serial_base_unit_rerun.log`). `suite.sh` deletes the fixture before each run.

### Base vs port output comparison (`scripts/compare.py`, `logs/compare_*`)

- **GNU Strict serial:** 14/14 files byte-identical: all `fire_output` files at 0 s and 60 s, plus generated inputs.
- **GNU Strict MPI:** 28/28 files byte-identical.
- **NVHPC `-fast -O3` serial:** 10/14 byte-identical.
  - The terrain cases are missing their 60 s file (section 4).
  - The circle and fuels 60 s files differ. For fuels: `lfn` max |diff| 1.5e-2 in 304 of 5184 cells, `fgrnhfx` 13.8 W m-2 in 103 cells.

Attribution of the NVHPC circle/fuels differences:
- The port with `WRF_CFBM_HOST=1` (the host routines) is byte-identical to the base (`debug/fuels_nv_port_host`).
- At `-O0` the port's device-copy path is byte-identical to the base (`debug/fuels_nv_*_O0`).
- At `-O2`, `-O2 -Mnofma` and `-fast -O3` it differs.
- The first difference appears at step 2 (t = 8 s); step 1 is identical (`logs/nv_fast_first_steps_fuels.txt`).

The `*_d` copies are therefore arithmetically the same source. nvfortran's host optimizer orders their operations differently from the original routines. These runs exercise CPU code generation of the `_d` routines, which WRF-GPU executes on the device.

## 4. Failure attributable to the port: `Count_bad_forcing_d` under nvfortran -O2

**Symptom.** In the terrain cases (`fmoist_run=.true.`, `fmoist_freq=1`), every NVHPC port run stops at the first moisture update with `STOP:FMC requires valid atmospheric forcing (device check)`, and the 60 s output is missing.

**Where the message comes from.** `physics/fmc_wrffire_mod.F90`, `Advance_moisture_classes_d` (line 684). It is raised when `Count_bad_forcing_d` returns a count >0 but the host `Advance_moisture_classes` rerun accepts the same forcing.

**The forcing is valid.**
- Debug copy `src_dbg` (`debug/nv_dbg_O2/model.log`) at cell (1,1): rain=0, T2=300, Q2=8e-3, PSFC=9e4.
- Each helper called on its own gives the right answer: `Fmc_is_finite_d`=T, `Fmc_is_nonpositive_d`=F, `Fmc_is_negative_d`=F.
- The inlined `Forcing_is_bad_d` in the loop still returns .true.

**Standalone reproducer.** `debug/repro/repro2.F90` is a verbatim copy of `Count_bad_forcing_d`, `Forcing_is_bad_d` and the three `Fmc_is_*_d` helpers, with 72×72 arrays read at run time (`logs/repro2_count_bad_forcing_d.txt`):
- With nvfortran 25.9 at `-O2` or `-fast -O3`, valid forcing gives count 1296 (expected 0).
- The result is correct at `-O0` and `-O1`, with `-O2 -Mnoinline`, and with gfortran `-O2`.
- `-Mnovect`, `-Mvect=nosimd`, `-tp=haswell` and `-Munixlogical` do not fix it (`logs/repro4_flags.txt`).
- Narrowed down, the sign tests (`Fmc_is_nonpositive_d` / `Fmc_is_negative_d`: `transfer` of a `real, value` dummy to INT32, then a compare) go wrong once inlined (`logs/repro3_narrow.txt`).

**Diagnosis.** This is an nvfortran host inlining defect, triggered by code the port added. The upstream host `Validate_forcing` is not affected: base runs pass.

**Is the device code affected?** WRF compiles this file with `-O2 -tp=zen3 -acc=gpu -gpu=cc80,...`. The coordinator's GPU run `stage9_paths/runs/8565963/rainD` (`fmoist_run=.true.`, device path) completed with `SUCCESS COMPLETE WRF`. PBS job 8566255 ran the reproducer on an A100 (`logs/repro_acc_gpu.out`, `debug/repro/repro_acc.F90`, `debug/repro/run_gpu.pbs`):
- With `-O2 -tp=zen3 -acc=gpu -gpu=cc80,lineinfo,mem:managed` (with or without `mem:managed`), the device count is 0 as expected. **The device code WRF runs is correct.**
- In the same job, the host build `-O2 -tp=zen3` gives 1296 and 2592 (wrong). With `-Mnoinline` it gives 0.

The defect therefore hits only host-compiled copies of the `_d` routine. That covers the CMake standalone CFBM built with nvfortran and any CPU execution of the `_d` path. WRF-GPU's `WRF_CFBM_HOST=1` path calls the original host routines and is not affected.

**Possible fixes (not applied):**
- Write the sign and finite tests as plain comparisons, e.g. `x <= 0.0`, `x < 0.0`, `ieee_is_finite`, or `x /= x` for NaN.
- Or mark the helpers non-inlinable for host code.
- Or compile `fmc_wrffire_mod.F90` with `-Mnoinline`. It is unclear whether `-Mnoinline` affects device performance.

## 5. Not done, and why

- **NVHPC base MPI build:** Cray MPICH 8.1.32 for nvidia has no `mpi_f08` module.
- **OpenMP, hybrid, NUOPC and ESMX builds; `restart` and `full` suites:** outside the requested cheap set. NUOPC and ESMX would also need ESMF (esmf/8.5.0 exists in the GNU env but was not tried).
- **PBS account:** the WYOM0247 CPU allocation is Overspent (`qsub -q develop` with CPU only was refused). The suites ran on its GPU allocation (develop → gpudev, `ncpus=4:ngpus=1`), using CPU cores only, for about 6 minutes.
