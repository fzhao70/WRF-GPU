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

**Do not raise it further to fill a bigger GPU -- that was tested and refuted.** The
block-occupancy target `numSMs * blocksPerSM * vector_length` = 27,648 columns on A100 (all
216 block slots) was built as arm A7 and measured on two A100s with `nproc_x=2,nproc_y=1`,
where the rank owns 31,250 columns so the cap is what binds:

| COLMAX | columns staged | blocks | launches | incremental radiation |
|---:|---:|---:|---:|---:|
| 16384 | 16,375 | 128 | 2 | 2.5659 +-0.0069 s |
| 27648 | 27,625 | 216 | 2 | 2.5993 +-0.0066 s (**+1.30% worse**) |

Three repetitions each, non-overlapping ranges, timing job `7548280.desched1`. The two
measured steps are therefore **64 -> 128 blocks = -7.55%** and **128 -> 216 blocks = +1.30%**:
the win is escaping starvation, and there is a plateau below full residency. This reproduces
the non-monotonic, early plateau the V100 sweep reported; that sweep was the better guide and
the occupancy arithmetic was not.

The optimum is a **column count near 16k, not a share of the device**, so the value does not
need to grow with the domain: at 500x500 on 4 ranks, 16384 stages 16,250 columns in 127
blocks, already at the measured optimum. The peak is bracketed between 64 and 216 blocks, not
located.
