# YSU GPU port carrier

`phys/physics_mmm` is a git submodule and is NOT initialized in this checkout
(`git submodule status` reports `-550b5b49...`). Edits inside it are invisible to
`git status`/`git diff` in the parent repo and are lost on any submodule re-clone
or update. This directory is the carrier, same role as `patches/noahmp_gpu_port/`.

## Stage 01 - per-column refactor (host-only, no OpenACC yet)

`01_bl_ysu_percolumn_and_acc.patch` applies to `phys/physics_mmm/bl_ysu.F90`.

Adds `bl_ysu_col` (per-column body, all 56 `(its:ite,kts:kte)` locals reduced to
`(kts:kte)`), `tridi2n_col` and `tridin_ysu_col` (vector `do i` loop dropped,
k-recursion preserved), replaces every `present()` test inside the column path with
explicit `has_*` logical arguments, and bounds the previously unbounded
`do while (zw1d(k) .le. 500.)` in `get_pblh` with `if (k .ge. kte) exit`.
`bl_ysu_run` keeps its exact interface; its body is now the `has_*` computation plus
`do i = its,ite ; call bl_ysu_col(...) ; end do`.

Gate: `phys/ysu_gpu_oracle/` - bit-identity against the untouched pre-port scheme
linked alongside as module `bl_ysu_ref`, built `-O0 -Mnofma -Kieee`.
`run_oracle.sh` -> ORACLE: PASS on 4 flag combinations x 26 optional/BEP profiles,
zero differing elements across 21 compared outputs.
`run_mutants.sh` -> MUTANTS: PASS, all three negative controls detected.

Restore the pre-port file from `bl_ysu.F90.pre-gpu` (sha256 in `SHA256SUMS.txt`).

## Stage 02 - OpenACC (same patch file; the submodule file now carries both stages)

Adds `!$acc routine seq` to `bl_ysu_col`, `tridi2n_col`, `tridin_ysu_col` and `get_pblh`.
Exactly four lines; no executable Fortran changed (verified by diff and by CHECK B).

`phys/module_bl_ysu.F` is TRACKED by the parent repo and needs no carrier. It gained a GPU
branch above the original host block: `!$acc parallel loop gang vector collapse(2)` over (j,i)
gathering each column into private `(kts:kte)` scratch, calling `bl_ysu_col`, scattering back.
Gated `if(.not. flag_bep)`; BEP/urban falls through to the unchanged host path.
Both branches now zero `rqcblten`/`rqiblten` staging - see "Upstream WRF defects found and
fixed here" in the top-level README.md.

## Gates (all re-run and passing)

| Script | Result |
| --- | --- |
| `phys/ysu_gpu_oracle/run_oracle.sh` | ORACLE: PASS x4, 21 outputs, 0 differing elements |
| `phys/ysu_gpu_oracle/run_mutants.sh` | MUTANTS: PASS (M1/M2/M3 detected) |
| `phys/ysu_gpu_oracle/run_stage2.sh` | CHECK A/B/C PASS |
| `phys/ysu_gpu_oracle/run_wrapper_oracle.sh` | WRAPPER: PASS P1-P4, P6 smoke PASS |
| `phys/ysu_gpu_oracle/run_wrapper_mutants.sh` | W1/W2/W3/W4 detected, MUTANTS: PASS |

Not yet done: device execution. Everything above is host-only (compiled without `-acc`, or
compiled with `-acc` but not run - this login node has no GPU). The device arm is the
whole-model gate: build WRF and run the ideal cases CPU vs GPU.
