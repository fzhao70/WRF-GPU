# GPU patches for the `phys/physics_mmm` and `phys/noahmp` submodules

Git does not store edits inside a submodule, so the GPU versions of these files are kept here as patches against the
pinned upstream commits. Apply them once per source tree, after clone or `git submodule update`, before `./configure`:

```bash
bash patches/apply_patches.sh
```

| folder | scheme | submodule file(s) |
| --- | --- | --- |
| `sfclayrev/` | revised MM5 surface layer | `phys/physics_mmm/sf_sfclayrev.F90` |
| `wsm6/` | WSM6 microphysics and its effective radii | `phys/physics_mmm/mp_wsm6.F90`, `mp_wsm6_effectRad.F90` |
| `ntiedtke/` | New Tiedtke cumulus | `phys/physics_mmm/cu_ntiedtke.F90` |
| `ysu/` | YSU PBL column routine | `phys/physics_mmm/bl_ysu.F90` |
| `noahmp/` | Noah-MP LSM (incl. urban, glacier, sea-ice columns and the WRF-Hydro exchange) | `phys/noahmp/` (5 changed, 161 new files) |

`SHA256SUMS.txt` holds the hash of every patched file; `apply_patches.sh` checks it.

To change a submodule file: apply the patches, edit the file, then regenerate that scheme's patch and the hashes,
for example for YSU:

```bash
git -C phys/physics_mmm diff --full-index -- bl_ysu.F90 > patches/ysu/bl_ysu.patch
# Noah-MP (new files included):
#   git -C phys/noahmp add -A -N . && git -C phys/noahmp diff --full-index --binary > patches/noahmp/noahmp.patch && git -C phys/noahmp reset -q
{ git -C phys/physics_mmm status --porcelain | awk '{print "phys/physics_mmm/"$2}'
  git -C phys/noahmp status --porcelain -uall | awk '{print "phys/noahmp/"$2}'; } | sort | xargs sha256sum > patches/SHA256SUMS.txt
```

The earlier step-by-step patch chain these files were built from is kept in `diagnostics/patch_history/`.
