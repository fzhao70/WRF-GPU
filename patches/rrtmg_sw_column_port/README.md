# RRTMG SW column port — provenance patches

These reproduce the change already committed in `phys/module_ra_rrtmg_sw.F`; they are kept as
the audit trail, not as a carrier (unlike `patches/noahmp_gpu_port/`, whose target is a
submodule). Apply in numeric order to the `phys/module_ra_rrtmg_sw.F` of commit `1d5f40627`.

| patch | effect |
|---|---|
| `01_column_to_lane_mapping.patch` | solver column loop `gang num_gangs(ncol) vector_length(1)` -> `gang vector` |
| `02_transport_pool_transpose_l39.patch` | 39 spcvmc transport pools `(level,column)` -> `(column,level)`; whole-pool explicit-shape `reftra_sw`/`vrtqdr_sw` |
| `03_colmax_8192.patch` | `RRTMG_SW_COLMAX` 512 -> 8192 |
| `04_z14_dead_store_NOT_ADOPTED.patch` | **not applied.** Deletes a provably dead 14-vector zeroing loop; measured -0.10% wall, inside the rep spread. Retained for a future decision. |

Measured result, gates and traps: `diagnostics/rrtmg_v100_port_20260917/candidates/DIRECT/RESULTS.md`.
