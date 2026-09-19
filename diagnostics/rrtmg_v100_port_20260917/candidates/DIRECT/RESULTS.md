# RRTMG SW: column-to-lane mapping + transport-pool transpose + batch capacity

**Result: the radiation call is 1.995x faster (-49.9%) and the whole model step sequence
-29.0% on wall time, bit-identical to the baseline on all 292 float `wrfout` fields.**

Measured 2026-09-18/19 on Casper **casper24** (8-way V100-SXM2-32GB), `place=excl`,
3 repetitions per arm, `em_real` 250x250x60, 4 compute + 1 quilt rank, `dt=40 s`, `radt=5`,
60 steps = 8 radiation calls, history output disabled. Job `5973946`; builds `5970517`,
`5971141`, `5972864`, `5973609`, `5973943`.

## 1. Result

| arm (cumulative) | radiation call | vs base | ordinary step | wall | vs base | rep spread |
|---|---|---|---|---|---|---|
| base (`COLMAX 512`, `gang num_gangs(ncol) vector_length(1)`) | 4.561 s | — | 0.3844 s | 71.50 s | — | 1.46 |
| + `RRTMG_SW_COLMAX = 8192` | 4.077 | -10.6% | 0.3448 | 65.01 | -9.07% | 0.32 |
| + column->lane mapping (`gang vector`) | 3.314 | -27.4% | 0.3457 | 59.05 | -17.4% | 0.21 |
| **+ L39 transport-pool transpose** | **2.286** | **-49.9%** | 0.3456 | **50.75** | **-29.0%** | 0.27 |
| + Z14 dead-store deletion | 2.281 | -50.0% | 0.3456 | 50.70 | -29.1% | 0.15 |

"radiation call" is the mean radiation step minus the mean ordinary step; both are read from
`Timing for main` in `rsl.out.0000`, discarding the first step of each class. Effects are 6-21 s
against rep spreads of 0.15-0.71 s.

Incremental contribution on wall time: **batch -9.07%, mapping -9.17%, layout -14.06%.**
The layout transpose is the largest single contributor. **No single change wins alone.**

## 2. Correctness

Independent 292-float-field comparison of the 40-minute `wrfout` against base
(`compare.py`, job `5972865` outputs):

```
base vs sw (mapping)              ALL FLOAT FIELDS BIT-IDENTICAL
base vs l39 (mapping+layout)      ALL FLOAT FIELDS BIT-IDENTICAL
base vs l39_8192 (all three)      ALL FLOAT FIELDS BIT-IDENTICAL
base vs sw8192                    ALL FLOAT FIELDS BIT-IDENTICAL
base vs sw16384                   ALL FLOAT FIELDS BIT-IDENTICAL
base vs base16384                 ALL FLOAT FIELDS BIT-IDENTICAL
```

This also discharges P3's batch-invariance requirement: McICA's stochastic streams and seed
advancement survive COLMAX 512 -> 8192 -> 16384 exactly. That is not guaranteed by a
deterministic solver and had to be measured.

The committed `phys/module_ra_rrtmg_sw.F` is **byte-identical** (`md5 ddf3df97...`) to the source
that produced the measured `l39_8192` binary.

## 3. Why the mapping alone is a regression

`!$acc parallel loop gang vector` over the column loop, at the shipping `COLMAX 512`, measured
**+32.1%** on the radiation call (job `5972865`; an earlier same-node run gave +49.6%). The
mechanism is arithmetic and was available before any run:

`COLMAX 512` with `niw = 125` gives `nrowmax = 4`, so `ncol ~ 500` per solver launch.

| mapping | blocks | SMs used (of 80) | concurrent columns/SM | GPU-wide |
|---|---|---|---|---|
| `gang num_gangs(ncol) vector_length(1)` | 500 x 1 thread | 80 | 32 (block limit) | 2,560 |
| `gang vector` (128) | **4** x 128 threads | **4** | 256 (65536/255 regs) | 20,480 |

Same thread count, 1/20 of the machine. Per SM the new mapping is 7-13x more efficient; it had
nowhere to run. **Divide `ncol` by the vector length and compare against the SM count before
changing a mapping.**

## 4. Why the layout change is required

The 39 `spcvmc_sw` transport pools were `(level, column)` — e.g. `sp_taucmc(ngptsw,nlay+1,nslot)`
— so lane-adjacent threads sat ~27 KB apart. Packing columns into lanes then issues 32 separate
32-byte sectors per warp instruction: exactly the traffic 32 sequential one-thread blocks already
generated. Lane packing cannot move a byte until the pools are column-first.

**L39** (`patches/sw_layout_l39.patch`, applied by `apply_l39.py`):

- 39 pools transposed to `(nslot, level)`; lane-to-lane stride `4L` or `4(L+1)` bytes -> **4 bytes**.
- 112 element references rewritten to `(islot, jk)`.
- 40 call arguments changed from `sp_x(:,islot)` sections to whole owned arrays.
- `reftra_sw` and `vrtqdr_sw` take explicit-shape `(ldsp, ...)` dummies plus `ldsp, islot`;
  26 + 67 body references rewritten. Never `pool(islot,:)`, which NVHPC may pack into a temporary.
- `pfd`/`pfu` become `INTENT(INOUT)`: as whole pools, `INTENT(OUT)` would leave every other
  column's slot undefined on entry.
- `rrtmg_sw` captures `sp_ld = sp_nslot` on the host after pool growth — the RETAINED capacity,
  not `ncol`, so a later smaller call keeps the larger stride.

Device resources: `vrtqdr_sw` 196 -> 156 registers, `reftra_sw` 117 -> 141, solver kernel
unchanged at 255. `STACK:0 LOCAL:0` throughout; no allocator or packing site appears in the
linked transport path.

## 5. Batch capacity

Swept with the new mapping and layout (wall): 512 -29.0% is not the peak —
**4096 -26.8%, 8192 -29.0%, 12288 -27.5%**, and with mapping only, 8192 -17.4% beat
16384 -5.0%. `COLMAX 8192` is adopted. The shipping 512 was measured optimal *for*
`vector_length(1)` and that tuning does not survive the mapping change.

Any `COLMAX >= 4096` also makes the **non-radiation** steps 10% faster (0.3844 -> 0.3446 s),
independent of mapping and layout — a managed-heap footprint effect, not solver work. About a
third of the batch arm's win is therefore not radiation.

## 6. Z14: correct, and worth nothing

Not adopted here. The 14-vector zeroing loop before `spcvmc_sw` is **dead by the standard**: all
14 actuals are passed to `intent(out)` dummies, so they are undefined on entry. nvfortran had not
eliminated it (-160 SASS instructions, frame 712 -> 696 B), but it is 0.25% of the column's
dynamic work and measured **-0.10% wall, inside the rep spread**. `patches/sw_transport_z14.patch`
is retained; it has not been verified bit-identical by measurement, only by argument.

## 7. Two measurement traps

- **The history stream hid the result.** `history_interval_s=160` makes the step *after* each
  write block on the quilt server. That back-pressure step is not a common term — it moved
  1.19 s (mapping) to 4.87 s (layout+batch) because pool size changes it — and dragged a -19.7%
  radiation win down to -4.2% on the model. Disable history for any timing comparison.
- **casper25 is ~2.5x slower, not ~25%.** Same binary: base radiation 11.53 s on casper25 vs
  4.56 s on casper24. Request `gpu_type=v100_8way` to exclude it; it is a 4-way node.

## 8. Reproduction

```
patches/sw_map.patch          column -> lane mapping (from candidates/SW_MAP/development/a001)
patches/sw_layout_l39.patch   the 39-pool transpose and whole-pool helper interfaces
patches/colmax_8192.patch     RRTMG_SW_COLMAX 512 -> 8192
```

Apply in that order to `phys/module_ra_rrtmg_sw.F`. `build_variant.sh` rebuilds a variant from the
frozen campaign tree (12-object closure, identical for every arm); `run_one.sh` runs one case;
`analyze.py` produces the table above; `compare.py` does the 292-field comparison.
