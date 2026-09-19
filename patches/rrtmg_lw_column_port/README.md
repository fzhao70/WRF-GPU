# RRTMG longwave column port — provenance patches

Parent: `6e5f84369` (the committed SW column port). Campaign record and all measured
numbers: `diagnostics/rrtmg_v100_port_20260917/candidates/LW_DIRECT/RESULTS.md`.

Apply to `phys/module_ra_rrtmg_lw.F` in numeric order. Only 01 is adopted.

| patch | status | measured effect on the radiation call |
|---|---|---|
| `01_routine_seq_ADOPTED.patch` | **ADOPTED** | **-16.03%** (2.2866 -> 1.9201 s) |
| `02_column_to_lane_mapping_NOT_ADOPTED.patch` | rejected | +10.1 pp against 01 (-5.97% vs -16.11%) |
| `03_rtrnmc_pool_transpose_NOT_ADOPTED.patch` | rejected | recovers 6.6 pp of 02's loss, still short of 01 |
| `04_colmax_8192_NOT_ADOPTED.patch` | rejected | flat-to-worse; `RRTMG_LW_COLMAX = 1024` stands |

`apply_lw14.py` generates 03 (anchored to source text, every substitution count asserted):
14 `rtrnmc` pools transposed to column-first, 103 body subscripts and 14 `allocate`
statements rewritten.

## Two things that must not be undone

1. **The solver loop keeps `gang num_gangs(ncol) vector_length(1)`.** That is the fix for
   the cc70 independent-thread-scheduling race that silently zeroed GLW
   (`phys/module_ra_rrtmg_lw.F:12925`, verified job 5497902). Patch 01 converts the stage
   routines to `routine seq` but deliberately does NOT widen the loop.
2. **Patch 01 is not bit-identical under normal flags.** ORACLE `a009_lw_seq` measured it
   EXACT under `-Mnofma -Kieee` on host and GPU; the normal-flag difference is 11 flux
   cells at one float32 ULP (max 3.05e-5 W/m2) from FMA contraction under changed codegen
   context, localised in `candidates/LW_MAP/diagnosis/a002/DIAGNOSIS.md`. The a009
   candidate source is byte-identical (`md5 32a6226872e7d2e2bac2453496cf0c59`) to the
   source measured here, and its reference byte-identical to the parent, so that verdict
   transfers with no inference. This is the bar committed steps 16 (`a099ba8`) and 17
   (`fa63eca`) passed.

## Why 02-04 were rejected

LW's `rtrnmc` pools carry ~1% of per-column footprint; 89% sits in eight
`(ngptlw,nlayp,nslot)` staging arrays in the OUTER `rrtmg_lw_alloc_scratch`. Lane packing
therefore cannot move a byte for the dominant arrays. Transposing those eight is untested
and is the only reason to revisit 02.
