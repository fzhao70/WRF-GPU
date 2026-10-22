# Old submodule patch chain (history only; not applied)

These are the step-by-step patches the GPU versions of the `phys/physics_mmm` and `phys/noahmp` submodule files were
built from, as they were under `patches/` until 2026-10-21, plus the reference-only `advf_inkernel_flux/`,
`rrtmg_lw_column_port/` and `rrtmg_sw_column_port/` (already in the committed `dyn_em/` and `phys/` files). Paths
inside these READMEs still say `patches/...`. The build uses the collapsed patches in `patches/` (one per file,
`patches/apply_patches.sh`), which give byte-identical sources: README.GPU.md, "Submodule patch chain".
