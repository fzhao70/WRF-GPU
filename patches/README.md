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

`external/` holds the full GPU version of every patched file (`external/physics_mmm/…`, `external/noahmp/…`, same paths
as in the submodules) for reading and searching; the build uses the patches. `SHA256SUMS.txt` holds the hash of every
patched file. `apply_patches.sh` checks the applied sources against both, so a stale copy in `external/` stops it.

To change a submodule file: run `apply_patches.sh`, edit the file in `phys/physics_mmm/` or `phys/noahmp/` (not in
`external/`), then regenerate the patches, the hashes and `external/` together:

```bash
bash patches/update_patches.sh
git diff --stat patches/
```

The earlier step-by-step patch chain these files were built from is kept in `diagnostics/patch_history/`.
