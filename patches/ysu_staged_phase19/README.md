# Staged YSU with rounded 5*ust3 (phase 19, YSU2) — carrier for the physics_mmm submodule edit

`phys/physics_mmm` is an uninitialised git submodule: edits inside it are invisible to the root
repository and are destroyed by a submodule init/update or a fresh clone. The `bl_ysu.F90` part of
this change is therefore carried here as well as applied in place. `phys/module_bl_ysu.F` and
`phys/module_ysu_gpu_workspace.F` are root-repository files and are committed normally.

| file | what it is |
|---|---|
| `01_bl_ysu_staged_rounded.patch` | unified diff, N8 source (`patches/ysu_pool_slot_first/bl_ysu.F90.after`) -> installed |
| `bl_ysu.F90.before` | the exact source the patch applies to (= N8 after) |
| `bl_ysu.F90.after` | the result, byte-for-byte as installed |
| `SHA256SUMS.txt` | hashes of the three files |

To re-apply after a submodule operation:

    cd phys/physics_mmm
    patch -p0 < ../../patches/ysu_staged_phase19/01_bl_ysu_staged_rounded.patch
    # or: cp ../../patches/ysu_staged_phase19/bl_ysu.F90.after bl_ysu.F90

## What the change does

Adds the phase-18 staged GPU path `bl_ysu_gpu_staged` (track `YSU_intracol`, `f56722d5`: bl_ysu_col
spread over column x level and column x system kernels; YSU kernel 5.1 -> 1.1 ms at 5 km), plus the
phase-19 fix that makes it round exactly like `bl_ysu_col`:

    ust3x5 = ysu_mul_rounded(5._kind_phys, ust3)     ! helper in module_ysu_gpu_workspace.F
    wm3    = wstar3 + ust3x5                          ! and (govrth*bfx0*hpbl)+ust3x5 in the cloud branch

Root cause of the phase-18 rejection (`delta` 2 ULP): `bl_ysu_col` computes `5*ust3` once with FMUL
and reuses it; the staged kernel emitted an FFMA for one duplicated copy of `wm3 = wstar3 + 5*ust3`
(SASS with line info). The helper lives in another file, so it is not inlined and cannot be fused.

Verification: oracle `diagnostics/phase19_idle_optimization_II_20260927/tracks/YSUORC` job 7624365,
0 ULP on all 15 WRF-facing outputs in every call (4 ranks x 60 calls, 5 km 40 min); A/B vs IPC
7624641/42: 5 km mean -3.4%, 2.5 km -7.4%, wrfout byte identical. Installed as part of COMB2.
