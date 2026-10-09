# Patch chain: pinned submodules -> production sources (verified 2026-10-09)

Pinned upstream: `phys/physics_mmm` 550b5b49, `phys/noahmp` 5da0b241 (repository gitlinks). Upstream copies came from
fresh clones of the stock WRF 4.8.0 submodules (`CPU_WRF/wrf/phys/*`, no source edits). Targets:
`real_case_multires_derecho_build/build.0493240f/WRFV4.8.0` (previous production) and
`real_case_multires_derecho_build/build/WRFV4.8.0` (new production = 0493240f + Noah-MP stage 12).
Every run was done in scratch copies; the e2e script and log are in the session scratch (`patchchain/e2e.sh`, `e2e.log`).

## Commands (from the repository root, after `git submodule update --init phys/physics_mmm phys/noahmp`)

```sh
# phys/physics_mmm: 11 patches, 5 files
patch --batch --fuzz=0 -p1 < patches/sfclayrev_gpu_physics_mmm.patch
patch --batch --fuzz=0 -p1 < patches/phase7_wsm6_physics_mmm.patch
patch --batch --fuzz=0 -p1 < patches/phase20_whole_fix/mp_wsm6_physics_mmm.patch
patch --batch --fuzz=0 -p1 < patches/phase23_sync_reduction/mp_wsm6_physics_mmm.patch
patch --batch --fuzz=0 -p1 < patches/physics_mmm_wsm6_effectRad_openacc.patch
patch --batch --fuzz=0 -p1 < patches/phase23_sync_reduction/mp_wsm6_effectRad_physics_mmm.patch
patch --batch --fuzz=0 -p1 < patches/phase28_ntiedtke/cu_ntiedtke_physics_mmm.patch
patch --batch --fuzz=0 phys/physics_mmm/bl_ysu.F90 < patches/ysu_gpu_port/01_bl_ysu_percolumn_and_acc.patch
patch --batch --fuzz=0 phys/physics_mmm/bl_ysu.F90 < patches/ysu_gpu_workspace/01_bl_ysu_col_pooled_scratch.patch
patch --batch --fuzz=0 phys/physics_mmm/bl_ysu.F90 < patches/ysu_pool_slot_first/01_bl_ysu_pool_slot_first.patch
patch --batch --fuzz=0 phys/physics_mmm/bl_ysu.F90 < patches/ysu_staged_phase19/01_bl_ysu_staged_rounded.patch

# phys/noahmp: carrier script (upstream -> CRLF fix -> profiler patch -> noahmp_gpu_port.patch), then stages 01-12
NOAHMP_UPSTREAM=$PWD/phys/noahmp NOAHMP_SCRATCH_ROOT=/path/to/scratch \
  bash patches/noahmp_gpu_port/prepare_noahmp_gpu_sources.sh
for i in 01 02 03 04 05 06 07 08 09 10 11 12; do
  patch --batch --fuzz=0 -p0 < patches/noahmp_gpu_port/${i}_*.patch
done
sha256sum -c patches/noahmp_gpu_port/SHA256SUMS.txt
```

Stop after stage 11 for the 0493240f sources. Run in a scratch root (`e2e.sh`, the repository's `patches/` symlinked in),
this command list produced no `.orig`/`.rej` files and no fuzz/offset failures.

## phys/physics_mmm

| file | ordered patches (fuzz 0) | intermediate check | result vs 0493240f and new build |
|---|---|---|---|
| sf_sfclayrev.F90 | `sfclayrev_gpu_physics_mmm.patch` (-p1) | - | cmp identical, sha256 1fdbdef2... |
| mp_wsm6.F90 | `phase7_wsm6_physics_mmm.patch` -> `phase20_whole_fix/mp_wsm6_physics_mmm.patch` -> `phase23_sync_reduction/mp_wsm6_physics_mmm.patch` (-p1) | after phase7 = 1c32aece... (`mp_wsm6.F90.sha256` pre-phase20); after phase20 = 18b58d00... (`mp_wsm6.F90.sha256` post) | cmp identical, 1a6450ad... |
| mp_wsm6_effectRad.F90 | `physics_mmm_wsm6_effectRad_openacc.patch` -> `phase23_sync_reduction/mp_wsm6_effectRad_physics_mmm.patch` (-p1) | - | cmp identical, e98ea322... |
| cu_ntiedtke.F90 | `phase28_ntiedtke/cu_ntiedtke_physics_mmm.patch` (-p1) | - | cmp identical, fc2b4f94... |
| bl_ysu.F90 | `ysu_gpu_port/01` -> `ysu_gpu_workspace/01` -> `ysu_pool_slot_first/01` -> `ysu_staged_phase19/01` (explicit target file) | upstream = 15d76892 (`ysu_gpu_port` pre-gpu); after 01 = a3920898 (`ysu_gpu_workspace/bl_ysu.F90.preport`); after workspace = 1c9e1362 (`.ported` = `ysu_pool_slot_first/.before`); after slot-first = c9fad5fa (`.after` = `ysu_staged_phase19/.before`) | cmp identical, e6c6a44b... (= `ysu_staged_phase19/bl_ysu.F90.after`) |

All 16 non-build files of `phys/physics_mmm` match both production trees (the other 11 are unchanged upstream).
The physics_mmm sources of 0493240f and the new build are identical.

The patches are cumulative. None is superseded or optional: each phase23 WSM6 patch fails on upstream
(mp_wsm6: 41/44 hunks; effectRad: 6/9), and the phase20 WSM6 patch fails on upstream (8/33).
The YSU target file is given explicitly because the patch headers differ: `ysu_gpu_port` names `phys/physics_mmm/bl_ysu.F90`
(-p0 from the root); `ysu_gpu_workspace` has an absolute scratch path as the old name; the last two name `bl_ysu.F90`.
The `ysu_gpu_workspace/README.md` command (`cd phys/physics_mmm; patch -p0 < ...`) fails: "can't find file to patch".
The `bl_ysu.F90.*` snapshot files are equal to the intermediate states above, so they are not extra steps.

## phys/noahmp

| step | what | verification |
|---|---|---|
| 1 | `prepare_noahmp_gpu_sources.sh`: rsync upstream, strip CR from `drivers/wrf/NoahmpDriverMainMod.F90`, apply `diagnostics/noahmp_baseline/carrier/noahmp_profile.patch` (-p1; 4 files; all additions under `#ifdef NOAHMP_PROFILE`, default off in configure.wrf) and `noahmp_gpu_port.patch` (-p1; 161 new Gpu* files + 4 modified, `source_manifest.tsv`) | script checks every pre/post hash: "upstream restored, profiler and port patches applied, all manifest hashes verified"; NoahmpWRFmainMod.F90 = be2d3ae5... (stage 01 README pre-hash) |
| 2 | stages 01-11 (-p0, fuzz 0) | `diff`/`cmp` of all 409 non-build files vs build.0493240f `phys/noahmp`: 0 differ, 0 missing, 0 extra |
| 3 | stage 12 (-p0, fuzz 0) | 409 files vs new build `phys/noahmp`: 0 differ; `SHA256SUMS.txt` 67/67 OK (12 patches + 55 sources); the 55 source lines also pass in the new build tree |

Excluded as build products: `*.o *.mod *.tmp.f90 *.G *.bb *.a`.
The same result came from three routes: the script with `NOAHMP_UPSTREAM` set to a separate clean clone; the script with
`NOAHMP_UPSTREAM=$PWD/phys/noahmp` (in place); and by hand (`sed -i 's/\r$//' phys/noahmp/drivers/wrf/NoahmpDriverMainMod.F90`,
then the two -p1 patches, then the stages).

Script requirements, from its code and the runs above:
* `NOAHMP_UPSTREAM` must be a git worktree at 5da0b241 with clean `git status --porcelain --untracked-files=all`.
  Its default, `diagnostics/noahmp_port/upstream/noahmp`, is gitignored (`diagnostics/**/upstream/`), so a fresh clone
  does not have it. When it points at the submodule itself, a second run after the stages aborts ("pinned upstream
  worktree is dirty").
* The default `NOAHMP_SCRATCH_ROOT` is `/glade/derecho/scratch/fzhao/tmp`.
* It reads `diagnostics/noahmp_baseline/carrier/` (tracked) and checks the repository's `phys/noahmp` gitlink.

## Repository (non-submodule) patch folders: all already in tracked files

`dyn_em/module_advect_em.F`, `phys/module_ra_rrtmg_lw.F` and `phys/module_ra_rrtmg_sw.F` at HEAD (4cd6e6858) are byte
identical to both production trees, so a build needs no patch for them. Later commits edited the same files, so on HEAD
the adopted patches no longer reverse-apply cleanly. The exception is SW 05, which does. One rejected patch, LW 03, still
applies forward to HEAD. Each adopted patch was checked against the commit that applied it:

| folder | status | check |
|---|---|---|
| `advf_inkernel_flux/module_advect_em.patch` | applied (5d72a3256); later edited by dd258be8d, ac1563b5e | 5d72a3256^ + patch = 5d72a3256 file (cmp; sha 700515b1, as in its README) |
| `rrtmg_lw_column_port/01_routine_seq_ADOPTED` | applied (3e2b76c2c) | 3e2b76c2c^ + 01 = 3e2b76c2c (cmp) |
| `rrtmg_lw_column_port/02-06_*_NOT_ADOPTED`, `apply_lw14.py` | rejected experiments | 02-04 apply cleanly to 3e2b76c2c; 05 and 06 do not (1/9 and 10/23 hunks fail); not in HEAD |
| `rrtmg_sw_column_port/01-03` | applied (6e5f84369) | 1d5f40627 + 01..03 = 6e5f84369 (cmp) |
| `rrtmg_sw_column_port/05_colmax_16384_ADOPTED` | applied (287158b24) | 6e5f84369 + 05 = 287158b24 except a 19-line comment block that the commit added |
| `rrtmg_sw_column_port/04_z14_dead_store_NOT_ADOPTED` | not adopted | applies to 6e5f84369 (offset 16) |

## Historical / superseded / not adopted

* physics_mmm: none. All 11 patches are required links of the chain above.
* `rrtmg_lw_column_port` 02-06 and `apply_lw14.py`, and `rrtmg_sw_column_port/04`: not adopted.
* `advf_inkernel_flux`, `rrtmg_lw_column_port/01`, `rrtmg_sw_column_port` 01-03 and 05: provenance only. They are already in
  the tracked files and are superseded there by later commits.
* The `phys/module_bl_ysu.F` hashes in `ysu_gpu_port/SHA256SUMS.txt` are historical: HEAD is be4e3c24..., not c760fa31....

## Other differences between the repository and the build tree (not patches)

* The build tree's top-level `Makefile` replaces `$(MAKE) submodules` with an echo ("Phase 13: using frozen populated physics
  sources"). `configure.wrf` and `arch/configure.defaults` differ in the platform/CUDA settings. Several `run/`,
  `test/em_fire/` and `var/test/` entries are symlinks.
* The other submodules (GFL, MYNN-EDMF, MYNN-SFC, TEMPO, fire_behavior) have the same source files as stock. Two tracked
  fire_behavior test logs (`tests/test7/rsl.out.0000_10s`, `tests/test8/rsl.out.0000`) are missing from the build tree.
* This working copy's `phys/physics_mmm` 5 files equal production. Its `phys/noahmp` equals the stage-06 state:
  0 of 409 files differ after stage 06, and 54 differ from production.
