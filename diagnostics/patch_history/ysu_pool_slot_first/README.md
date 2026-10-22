# YSU scratch pool, slot-first layout (phase 18 N8) — carrier for the physics_mmm submodule edit

`phys/physics_mmm` is an uninitialised git submodule: edits inside it are invisible to the root
repository and are destroyed by a submodule init/update or a fresh clone. The `bl_ysu.F90` part of
this change is therefore carried here as well as applied in place. The other file,
`phys/module_ysu_gpu_workspace.F`, is a root-repository file and is committed normally.

| file | what it is |
|---|---|
| `01_bl_ysu_pool_slot_first.patch` | unified diff, phase-13 P1b pooled source -> slot-first |
| `bl_ysu.F90.before` | the exact source the patch applies to (= `patches/ysu_gpu_workspace/bl_ysu.F90.ported` lineage, as installed before N8) |
| `bl_ysu.F90.after` | the result, byte-for-byte as installed |
| `SHA256SUMS.txt` | hashes of the three files |

To re-apply after a submodule operation:

    cd phys/physics_mmm
    patch -p0 < ../../patches/ysu_pool_slot_first/01_bl_ysu_pool_slot_first.patch
    # or: cp ../../patches/ysu_pool_slot_first/bl_ysu.F90.after bl_ysu.F90

## What the change does

The phase-13 P1b pool stored its 58 arrays slot-last, `ws_*(k, islot)`. One GPU thread owns one
slot and adjacent threads own adjacent slots (`islot = (j-jts)*(ite-its+1) + (i-its) + 1` inside a
`collapse(2)` loop over j, i), so adjacent threads touched addresses one column apart and every pool
access was uncoalesced. N8 stores them slot-first, `ws_*(islot, k)`:

* `phys/module_ysu_gpu_workspace.F`: 58 allocations `(nlev,nslot)` -> `(nslot,nlev)` (and
  `nlevm`, `nlev+1` variants); `ysu_ws_zero_slot` indexing swapped; header comment updated.
* `phys/physics_mmm/bl_ysu.F90`: 514 references `ws_X(e, islot)` -> `ws_X(islot, e)`. The seven
  calls that passed pool column sections (`tridin_ysu_col` x5, `tridi2n_col`, `get_pblh`) would now
  pass strided sections, which makes the compiler build copy-in/copy-out temporaries in a
  `routine seq` device routine, so they call new twins `tridin_ysu_col_ws`, `tridi2n_col_ws`,
  `get_pblh_ws`. Each twin takes the whole pool arrays as EXPLICIT-SHAPE dummies `(ns, <original
  vertical bounds>)` plus `islot`, and its body is the original line by line with only the indexing
  changed. The originals are kept unchanged. **Keep each twin in sync with its original.**
* `phys/module_bl_ysu.F`: unchanged.

Arithmetic and statement order are unchanged; only storage order and indexing move.

## Verification

* Static: inverting the index swap on the new source reproduces the old source except the 7 call
  sites, the allocations and the header; each twin body matches its original after index
  normalisation (0 differences); `-Minfo=accel` shows no new implicit copy, temporary or allocation
  lines. Scripts: `diagnostics/phase18_full_optimization_20260923/tracks/N8_ysu_transpose/`.
* Measured, job 7582620 (5 km 250x250x60, 4xA100, 40 min, palindrome A/B against the phase-17 S2
  binary `d417be8d`, same node):

  | | S2 baseline | N8 | effect |
  |---|---:|---:|---:|
  | ordinary step | 0.15268 s | 0.14146 s | **−7.35%** (21.7x noise floor) |
  | radiation step | 1.31390 s | 1.30056 s | −1.02% (2.0x) |
  | mean step | 0.29528 s | 0.28380 s | **−3.89%** (9.5x) |

  Whole `wrfout` file **bit identical** to the baseline; same-arm repeats identical; a base-tree
  null arm (same source, rebuilt) was bit identical and inside the noise.
