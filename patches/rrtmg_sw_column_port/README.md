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
| `05_colmax_16384_ADOPTED.patch` | `RRTMG_SW_COLMAX` 8192 -> 16384. A100 only; applies on top of 03. |

Measured result, gates and traps: `diagnostics/rrtmg_v100_port_20260917/candidates/DIRECT/RESULTS.md`.

## Patch 05, the A100 batch raise

Patches 01-03 were chosen on V100. Patch 05 was chosen on A100 from Nsight Compute block
occupancy, not from a wall-clock sweep: `Block Limit Registers = 2` for this kernel, so an
A100 holds 2 x 108 = 216 blocks, and COLMAX 8192 at `niw=125` launched only 64 of them.
16384 exceeds the 15,625 columns a rank owns in the 250x250 case, staging the whole rank in
one launch of 123 blocks. **Measured -7.55% on incremental radiation cost and bit-identical
on all 301 wrfout variables**, campaign `diagnostics/rrtmg_a100_changes_20260919`
(`PROFILE_RESULTS.md`, arm A5).

**The value is tuned to columns per rank, not to the device alone.** The device-fill target is
`numSMs * blocksPerSM * vector_length` = 27,648 on A100, 20,480 on V100, 33,792 on H100, but
a 250x250 rank owns only 15,625 columns, so 57% of the A100 is the ceiling at this problem
size and any COLMAX >= 15,625 is equivalent. At 500x500 on 4 ranks and above, 16384 would
leave about 40% of the GPU idle. That 123 -> 216 blocks still pays is a MODEL extrapolated
from the single measured step 64 -> 123; it has not been measured.
