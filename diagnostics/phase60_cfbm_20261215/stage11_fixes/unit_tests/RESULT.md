# CFBM upstream unit/regression tests on the FIXED phase 60 port (stage 11)

Date 2026-12-16. Worktree `phase60_wt`, branch `phase60_cfbm`, bd49fae61 + uncommitted fixes in `phys/fire_behavior`.
- `src_port/` is a `cp -a` of the worktree's `phys/fire_behavior` (`diff -rq` identical at copy time).
- No source was edited and no private CMake patch was applied: the shipped `CMakeLists.txt` was built as is.
- Base reference: the stage 9 base runs, used read-only (`stage9_paths/unit_tests/runs/*_base*_pr`).
- Scripts: `scripts/` holds the stage 9 copies with `U` pointing here, plus `p60_fix.pbs` and `guard_pp.sh`.

## Builds (login node, `-j 1`, same toolchains and flags as stage 9)

| Build | Flags (from `build/*/CMakeFiles/firelib.dir/flags.make`) | Result | Log |
|---|---|---|---|
| nv serial port | nvfortran 25.9 `-fast -O3` (release) | OK, 50 Fortran objects | logs/build_nv_serial_port.log |
| nv MPI port | mpif90 (Cray MPICH), `-DDM_PARALLEL=1 -DPUBLIC -Dfirelib -fast -O3` | OK, 51 objects (stage 9 as shipped: FAIL, missing mpi_dev_mod.mod) | logs/build_nv_mpi_port.log |
| gnu serial port Strict | gcc 12.2.0, `... -fallow-argument-mismatch -O2 -fno-fast-math -ffp-contract=off ...` | OK | logs/build_gnu_serial_port_strict.log |
| gnu MPI port Strict | same + DM_PARALLEL | OK (stage 9 without the flag: FAIL, type mismatch) | logs/build_gnu_mpi_port_strict.log |

## Suites (`pr`, PBS job 8566932 on deg0031, develop/gpudev ncpus=4:ngpus=1, host cores only)

The first submission, 8566914, failed before running any test: `suite.sh: Permission denied`. `sed -i` had reset the execute bit. Its output is kept in `logs/job1_8566914_permission_denied/`.

| Build | Stage 11 (fixed) | Stage 9 (unfixed) | Log |
|---|---|---|---|
| nv serial port | **90/90** | 88/90 (2 terrain FAIL) | logs/suite_nv_serial_port_pr.log |
| nv MPI port | **95/95** | 91/95 (4 terrain FAIL) | logs/suite_nv_mpi_port_pr.log |
| gnu serial port Strict | **90/90**, github-pr reference 4/4 PASS | 90/90, 4/4 | logs/suite_gnu_serial_port_strict_pr.log |
| gnu MPI port Strict | **95/95**, github-pr reference 8/8 PASS | 95/95, 8/8 | logs/suite_gnu_mpi_port_strict_pr.log |

- Job log: `logs/p60_fix.pbs.out`.
- Per-case reference counts: `logs/reference_check.txt`. NVHPC has no historical reference (`CFBM_REFERENCE=AUTO`, as in stage 9).

## Base vs port (`scripts/compare.py`, stage 9 base runs vs stage 11 port runs)

| Pair | Result | Log |
|---|---|---|
| nv serial base (stage 9) vs nv serial port | **14/14 byte-identical** (stage 9: 10/14; circle/fuels 60 s differed, terrain 60 s missing) | logs/compare_nv_serial_base9_vs_port.log |
| gnu serial Strict base vs port | 14/14 byte-identical | logs/compare_gnu_serial_strict_base9_vs_port.log |
| gnu MPI Strict base vs port | 28/28 byte-identical | logs/compare_gnu_mpi_strict_base9_vs_port.log |

There is no nv MPI base to compare against: stage 9 could not build it, because nvfortran Cray MPICH has no `mpi_f08`.

## Guard evidence (host-only builds run the upstream host routines)

**(a) Preprocessing** (`scripts/guard_pp.sh`, `logs/guard_preprocess.log`, `.i` files in `guard/`).
- Method: the exact CMake defines, includes and flags of each build, plus `-Mpreprocess -E` (nv) or `-cpp -E` (gnu).
- Without OpenACC: all four selectors (`Cfbm_ls_on_device`, `Cfbm_phys_on_device`, `Cfbm_coupling_on_device`, `Cfbm_halo_on_device`) reduce to `return_value = .false.` in nv serial, nv MPI, gnu serial and gnu MPI. No environment read and no message remain.
- With `-acc` added (nv serial flags): `level_set_mod.F90` keeps the device branch (`get_environment_variable`, `ls_dev_selected`, the "runs on the device" message, `return_value = ls_dev_selected`).
- Cosmetic only: `-Mpreprocess` also expands `_OPENACC` to `201711` inside the new comment line.

**(b) Run logs** (`logs/guard_runlog_grep.txt`).
- The 24 model.log files (all non-empty) and the 4 suite logs contain 0 `CFBM: ... runs on` lines and 0 `runs on the device` lines.
- They also contain 0 `FMC requires valid atmospheric forcing` lines.

**(c) Objects and libraries** (`logs/guard_nm_ldd.log`).
- `nm` of `mpi_dev_mod.F90.o` (nv MPI: 27 symbols, nv serial: 20) finds 0 `__pgi_uacc*`, `acc_*`, `__nvh*` or `cuda` symbols.
- `nm` of both installed `fire_behavior.exe` finds 0 `__pgi_uacc` or `acc_` symbols.
- `ldd` of `install/nv_{serial,mpi}_port/bin/fire_behavior.exe` lists no `libacc*` and no `libcuda*`.
- `libnvhpcatm.so` is linked, but it is the NVHPC host atomics runtime (`__atomic_compare_exchange*`). It is linked by every nvfortran executable: both the stage 9 upstream base exe and a trivial host-only `print *, 1` program (`guard/trivial/`) link it too. So it is not an OpenACC dependency.

## Failures

None in builds, suites or comparisons. The only failure was the operational one above (job 8566914, script permission).
