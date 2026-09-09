# combo_1x2 provenance

All paths below are relative to WRFROOT unless stated otherwise. These are source-derived
predictions. Neither new fixture has been run. The human-submitted harness must supply
completion, exact H/G comparisons, and runtime evidence before this coverage is established.

Copied both inputs from `diagnostics/rrtmg_residency_merge/fixtures/combo_2x2/`.
`input_sounding` is byte-identical to that parent; no other runtime assets exist in the
parent fixture directory. The harness stages WRFROOT/run support files by the R5 rule,
then runs the pinned ideal.exe once and shares its input/boundary bytes between arms.
The new PROVENANCE.md is documentation, not a model input.

Only `&domains.nproc_x` changes: 2 -> 1. `nproc_y=2` is retained.
This launches 2 MPI ranks (1 in x, 2 in y), not 4 ranks. The PBS allocation retains the
requested four GPUs; this fixture uses two ranks through gpu_bind_pbs.sh.
`frame/module_dm.F:154-168` obtains nproc_x/y and checks their product against MPI size.

MPI patches and intra-rank tiles are separate. The inherited explicit
`numtiles_x=numtiles_y=1` yields `num_tiles=1*1=1` at
`frame/module_tiles.F:363-365`; it is stored in grid%num_tiles_spec at line 388. The nonempty patch produces one tile at lines 409-452,
which is assigned to grid%num_tiles at line 457.
Tile-size defaults are 0 at `Registry/Registry.EM_COMMON:2347-2348`, so the size-based
branch at `frame/module_tiles.F:353` does not override those counts. This leaves one
wider horizontal tile on each rank, not two tiles on a rank. OMP_NUM_THREADS=1 is set
by PBS and WRF_NUM_TILES* overrides are cleared.

The `num_tiles == 1` conjunct at `phys/module_radiation_driver.F:1197` therefore still
holds. All other namelist inputs to the residency guard (1191-1209) are unchanged.
This is a source prediction of engagement, conditional on the compiled/runtime
predicates, not a direct predicate print. The harness requires each rank's logged
layout and tile count, Noah-MP/LW/SW kernels, and all three residency functions in G
with those functions absent in H. It compares H against G within this decomposition;
no claim of equality across different decompositions is made.

Satisfies the plan R5 decomposition/new-interaction clauses if the run completes,
evidence is PROVEN, and the unchanged comparator returns EXACT over both records
and all variables. It does not replace the existing null or spatial exercise controls.

Input SHA256 (current copies):

```text
2d876e9ae9813a7f25f8558f94c61bd5503a5c9d2bc6a7e820e6960bd9e50da6  parent/namelist.input
6aed509b22519dcd933e3dc6ad57b60dbd0b7aa7a8b0edf983bb3c808a905b90  parent/input_sounding
6a87261a2a30ea53f67eefc50d16711fea0153ebb805566391b591e67dfc534e  combo_1x2/namelist.input
6aed509b22519dcd933e3dc6ad57b60dbd0b7aa7a8b0edf983bb3c808a905b90  combo_1x2/input_sounding
```

Source snapshots are recorded in ../../g3_coverage/source_pins.json.

Exact command: `diff -u fixtures/combo_2x2/namelist.input fixtures/combo_1x2/namelist.input`

```diff
--- fixtures/combo_2x2/namelist.input	2026-09-07 12:29:10.000000000 -0600
+++ fixtures/combo_1x2/namelist.input	2026-09-08 11:48:43.000000000 -0600
@@ -48,7 +48,7 @@
  parent_time_step_ratio              = 1,
  feedback                            = 0,
  smooth_option                       = 0,
- nproc_x                             = 2,
+ nproc_x                             = 1,
  nproc_y                             = 2,
  num_metgrid_levels                  = 100,
  num_metgrid_soil_levels             = 4,
```

`diff_exit=1` (expected: the changed keys above).
