# YSU GPU workspace port — carrier for the physics_mmm submodule edit

`phys/physics_mmm` is an UNINITIALIZED git submodule (`git submodule status` shows
`-550b5b494758ad2756394e93cb08b5709b8feb83`). Edits inside it are INVISIBLE to the root
repository — `git status phys/physics_mmm` prints nothing — and are destroyed by any submodule
init/update or a fresh clone. This project has lost work that way before.

So the P1b edit to `bl_ysu.F90` is carried here, in the root repo, as well as applied in place.

| file | what it is |
|---|---|
| `01_bl_ysu_col_pooled_scratch.patch` | unified diff, pre-port -> ported |
| `bl_ysu.F90.preport` | the exact pre-port source the patch applies to |
| `bl_ysu.F90.ported` | the ported result, byte-for-byte as installed |

To re-apply after a submodule operation (from the repository root, after `ysu_gpu_port/01`; the full ordered list
for every submodule file is in the top-level README, section "The `patches/` directory"):

    patch --batch --fuzz=0 phys/physics_mmm/bl_ysu.F90 < patches/ysu_gpu_workspace/01_bl_ysu_col_pooled_scratch.patch

The target file must be named: the patch header's old-file name is a scratch path, so `patch -p0` from
`phys/physics_mmm` fails with "can't find file to patch" (checked 2026-10-09). `bl_ysu.F90.ported` is the result of this
step; production applies two further YSU patches (`ysu_pool_slot_first/`, `ysu_staged_phase19/`) on top of it.

## What the edit does

Moves bl_ysu_col's 58 automatic scratch arrays into the device-resident pool in
`phys/module_ysu_gpu_workspace.F` (a root-repo file, tracked normally). Each array reference
gains a slot index as its last subscript — `thx(k)` -> `ws_thx(k,islot)` — following the
`rrtmg_lw_alloc_scratch` precedent in `phys/module_ra_rrtmg_lw.F`. The original declarations are
retained, commented, with a `!POOLED (phase13 P1b)` marker. `r3`, `f3` and `adm` are declared
but unused in the original and are deliberately NOT pooled.

Why: those arrays are automatic because their bounds `kts:kte`/`kms:kme` are dummy arguments, so
in a `routine seq` device call each is allocated from the CUDA device heap on entry — 62
malloc/free pairs, 57 of them before the first physics statement, ~0.89 million device
allocations per kernel launch at 15,625 columns. The YSU kernel measured 17.699 s/launch,
92.7% of all kernel time in the step.

## Verification status at the time of writing

- 62/62 -> 0/0 reachable device malloc/free sites, from disassembly of a LINKED executable,
  in both `-O2` and `-O0 -Mnofma -Kieee` builds. Stack frame 840 -> 144 bytes.
- Bitwise identical on all 12 output fields across 104 column cases, both codegens.
- NOT yet validated in a full WRF build or a whole-model run. The 0.020 s/launch figure quoted
  elsewhere came from a throwaway probe that hardcoded the vertical extent, NOT from this code.

## Known limitation

The host/BEP path passes `islot=1`. That is safe only because OpenMP is disabled in this build
(`configure.wrf` lines 129-131 are commented out). If OMP is ever enabled, `islot=1` shared
across threads would race and needs thread-local slots.
