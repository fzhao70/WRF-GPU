# RRTMG on V100: what was done, what it measured, and what to do next

Date: 2026-09-19. Commit `6e5f84369` on `phase14_port_host_only_bc`.
Campaign root: `diagnostics/rrtmg_v100_port_20260917/`.
Working directory for everything below: `candidates/DIRECT/`.

**Headline.** Three changes to `phys/module_ra_rrtmg_sw.F` made the SW solver kernel
**-69.6%** of device time, the radiation call **-49.9%**, and the whole 60-step sequence
**-29.0%** on wall time, **bit-identical** to the baseline on all 292 float `wrfout` fields.
None of the three works alone; the mapping by itself is a **+32% regression**.

**The thing to do next is LW.** After this change the LW solver is the single largest GPU
kernel in the entire model — 33.2% of all device time, larger than SW. It has not been
touched and still runs one thread per block.

---

## 1. What was changed

All three land in `phys/module_ra_rrtmg_sw.F`. Provenance patches:
`patches/rrtmg_sw_column_port/`.

### 1.1 Column-to-lane mapping (`01_column_to_lane_mapping.patch`)

```fortran
-!$acc parallel loop gang num_gangs(ncol) vector_length(1) reduction(max:ierr)
+!$acc parallel loop gang vector &
+!$acc   private(cldprmc_ierr,icpr,laytrop,layswtch,laylow,cossza,ib,i,ig,ia,zdpgcp) &
+!$acc   reduction(max:ierr)
       do iplon = 1, ncol
```

Authored by the SW_MAP task (`candidates/SW_MAP/development/a001/sw_map.patch`); it had passed
standalone width-invariance checks but had never been run in the model. All 23 SW device callees
were already `!$acc routine seq`, so no conversion was required.

### 1.2 Transport-pool transpose, "L39" (`02_transport_pool_transpose_l39.patch`)

Implemented from the SW_LAYOUT design (`candidates/SW_LAYOUT/preparation/r002/DESIGN.md`), which
existed only as documents. Applied mechanically by `candidates/DIRECT/apply_l39.py`, which anchors
every edit to source text rather than line numbers and asserts each substitution count.

| element | count |
|---|---|
| pools transposed `(level, column)` -> `(column, level)` | 39 |
| element references rewritten to `(islot, jk)` | 112 |
| call arguments changed from `sp_x(:,islot)` sections to whole owned arrays | 40 |
| `reftra_sw` body references rewritten | 26 |
| `vrtqdr_sw` body references rewritten | 67 |

Interface contract:

- `reftra_sw` and `vrtqdr_sw` take explicit-shape `(ldsp, ...)` dummies plus `ldsp, islot`.
  Never `pool(islot,:)` — a strided section NVHPC may pack into a temporary.
- `pfd`/`pfu` become `INTENT(INOUT)`. As whole pools, `INTENT(OUT)` would leave every other
  column's slot undefined on entry.
- `rrtmg_sw` captures `sp_ld = sp_nslot` on the host after pool growth and passes it down. This
  is the RETAINED capacity, not `ncol`: a smaller later call must keep the larger stride.
- All helpers stay `!$acc routine seq`. Arithmetic, statement order, constants and
  parenthesisation are untouched.

### 1.3 Batch capacity (`03_colmax_8192.patch`)

`RRTMG_SW_COLMAX` 512 -> 8192.

### 1.4 Not adopted: Z14 (`04_z14_dead_store_NOT_ADOPTED.patch`)

Deletes the 14-vector zeroing loop before `spcvmc_sw`. It is **dead by the language standard**,
not merely redundant: all 14 actuals are passed to `intent(out)` dummies, so they are undefined
on entry. nvfortran had *not* eliminated it (-160 SASS instructions, frame 712 -> 696 B), but it
is ~0.25% of a column's dynamic work and measured **-0.10% wall, inside the rep spread**.
Retained for a future decision; verified exact by argument, not by measurement.

---

## 2. Measured result

casper24 (8-way V100-SXM2-32GB), `place=excl`, 3 reps, `em_real` 250x250x60, dx=5 km,
4 compute + 1 quilt rank, dt=40 s, radt=5, 60 steps = 8 radiation calls, history disabled.
Job `5973946`.

| arm (cumulative) | radiation call | vs base | ordinary step | wall | vs base | spread |
|---|---|---|---|---|---|---|
| base (`COLMAX 512`, `vector_length(1)`) | 4.561 s | — | 0.3844 | 71.50 s | — | 1.46 |
| + `COLMAX 8192` | 4.077 | -10.6% | 0.3448 | 65.01 | -9.07% | 0.32 |
| + column->lane mapping | 3.314 | -27.4% | 0.3457 | 59.05 | -17.41% | 0.21 |
| **+ L39 pool transpose** | **2.286** | **-49.9%** | 0.3456 | **50.75** | **-29.02%** | 0.27 |
| + Z14 | 2.281 | -50.0% | 0.3456 | 50.70 | -29.09% | 0.15 |

Incremental wall: **batch -9.07%, mapping -9.17%, layout -14.06%.** The layout transpose is the
largest single contributor — larger than the mapping it exists to enable.

### 2.1 Per-kernel attribution (NVCOMPILER_ACC_TIME, job `5974064`)

Rank 0, 15 simulated minutes = 3 radiation calls. Device time, not wall time; the profiler
serialises, so use the shares and the ratios, not the absolute seconds.

| kernel | base | l39_8192 | change |
|---|---|---|---|
| `rrtmg_sw` (SW solver) | 9.376 s (53.5%) | 2.854 s (26.6%) | **-69.6%** |
| **`rrtmg_lw` (LW solver)** | 3.396 s (19.4%) | **3.555 s (33.2%)** | +4.7% (untouched) |
| `ysu` | 1.265 s (7.2%) | 1.274 s (11.9%) | +0.7% |
| `generate_stochastic_clouds_sw` | 0.059 | 0.094 | +58.5% |
| `rrtmg_swrad` (driver) | 0.089 | 0.065 | -27.4% |
| **all RRTMG** | **13.087 s** | **6.718 s** | **-48.7%** |

Total device time across the whole model: 17.529 -> 10.717 s (-38.9%).

### 2.2 Correctness

Independent 292-float-field `wrfout` comparison after 40 simulated minutes (`compare.py`):

```
base vs sw (mapping)          BIT-IDENTICAL      base vs sw8192     BIT-IDENTICAL
base vs l39 (mapping+layout)  BIT-IDENTICAL      base vs sw16384    BIT-IDENTICAL
base vs l39_8192 (all three)  BIT-IDENTICAL      base vs base16384  BIT-IDENTICAL
```

This also discharges the plan's P3 batch-invariance requirement: McICA's stochastic streams and
seed advancement survive COLMAX 512 -> 8192 -> 16384 exactly. That is not implied by a
deterministic solver and had to be measured.

The committed `phys/module_ra_rrtmg_sw.F` is byte-identical (`md5 ddf3df97`) to the source that
produced the measured `l39_8192` binary.

### 2.3 Device resources

`vrtqdr_sw` 196 -> 156 registers; `reftra_sw` 117 -> 141; solver kernel unchanged at 255.
`STACK:0 LOCAL:0` throughout. No allocator, packing or temporary site appears in the linked
transport call graph — the whole-pool explicit-shape interface did what it was designed to do.

---

## 3. Why each change was necessary

### 3.1 The mapping alone is a +32% regression

At the shipping `COLMAX 512` with `niw = 125`, `nrowmax = 4`, so `ncol ~ 500` per solver launch.

| mapping | blocks | SMs used (of 80) | concurrent columns/SM | GPU-wide |
|---|---|---|---|---|
| `gang num_gangs(ncol) vector_length(1)` | 500 x 1 thread | **80** | 32 (block limit) | 2,560 |
| `gang vector` (128) | **4** x 128 threads | **4** | 256 (65536/255 regs) | 20,480 |

Same thread count, 1/20 of the machine. Per SM the new mapping is 7-13x more efficient; it simply
had nowhere to run. **Divide `ncol` by the vector length and compare with the SM count before
changing any mapping.** This division was available before a single job was submitted.

### 3.2 Lane packing moves no bytes until the pools are column-first

The 39 transport pools were `(level, column)` — `sp_taucmc(ngptsw, nlay+1, nslot)` — so
lane-adjacent threads sat ~27 KB apart. Packing columns into lanes then issues 32 separate 32-byte
sectors per warp instruction: exactly the traffic 32 sequential one-thread blocks already
generated. L39 reduces the lane-to-lane stride from `4L` bytes to **4 bytes**.

### 3.3 The tuned batch constant did not survive the mapping change

`COLMAX 512` was measured optimal *for* `vector_length(1)` (the sweep is documented in the source
at `module_ra_rrtmg_sw.F:12052`). Under the new mapping the optimum is **8192**: 4096 -26.8%,
8192 -29.0%, 12288 -27.5% wall; and with mapping only, 8192 -17.4% beat 16384 -5.0%.

Any `COLMAX >= 4096` also makes the **non-radiation** steps 10% faster (0.3844 -> 0.3446 s),
independent of mapping and layout — a managed-heap footprint effect, not solver work. About a
third of the batch arm's win is therefore not radiation.

---

## 4. CPU reference

`/glade/derecho/scratch/srahimi/GPUTesting/5km/em_real/` — 128 MPI ranks on one Derecho node
(`dec0855`, `select=1:ncpus=128:mpiprocs=128`). Same case and same physics: `mp_physics=6`,
`ra_lw=ra_sw=4`, `radt=5`, `icloud=1`, `e_vert=60`, 250x250, dx=5 km. (`cldovrlp` and
`rrtmg_irng` are unset there and explicit here, but resolve to the same WRF defaults.)

| | radiation call | ordinary step | columns/s |
|---|---|---|---|
| 128 Milan cores (1 Derecho node) | 0.482 s | 0.151 s | 129,700 |
| 4 x V100, after this change | 2.286 s | 0.346 s | 27,300 |

**One V100 ~ 6.7 Milan cores on RRTMG.** A full 8-way V100 node is ~55 core-equivalents against
Derecho's 128, i.e. GPU radiation is currently about **0.43x a CPU node**. Even after -50% there
is a large gap, which is the argument for continuing rather than stopping.

Caveat on the comparison: 128 cores is a whole Derecho node; 4 V100 is half a Casper 8-way node.
Neither figure is a per-watt or per-dollar claim.

---

## 5. Ranked next moves

### 1. Give LW the same three changes — now the single largest kernel in the model

`rrtmg_lw` is **33.2% of all device time**, ahead of SW's 26.6%, and its solver loop is still
`!$acc parallel loop gang num_gangs(ncol) vector_length(1)` (confirmed in the compile logs of
every variant: `12692, !$acc loop gang(ncol)`). That is exactly the configuration proven above to
leave 76 of 80 SMs idle. Mapping, pool transpose and batch all transfer.

**The one complication, already diagnosed.** LW's stage routines are `!$acc routine vector` and
must become `routine seq` before the column loop can take the vector dimension. That conversion
is not bit-identical: `candidates/LW_MAP/diagnosis/a002/DIAGNOSIS.md` measured **11 flux cells
differing by exactly one float32 ULP** (max absolute flux difference 3.05e-5 W/m2; largest heating difference 2.0e-3 in the source's units), and the
difference **vanishes under `-Mnofma -Kieee`**. It is FMA contraction from changed codegen
context, not a race and not a logic error. SW needed no conversion because its 23 callees were
already `seq`, which is the whole reason SW came out bit-identical.

**So LW is a policy decision, not a technical unknown:** does the project accept a 1-ULP
contraction difference in LW fluxes? The campaign's gate rejected it on bitwise grounds; that is
a defensible gate, but it is the only thing blocking the largest remaining item.

Supporting evidence that the work pays: on casper31 with `COLMAX 512` and no layout change,
adding the LW conversion to the SW mapping measured **-0.159 s/call** (`sw` 10.146 s,
`swlw` 9.988 s, base 6.780 s, 3 reps). Small, but it is the LW mapping paying already in the
worst possible batch configuration. Scaling SW's -69.6% to LW's 3.555 s would put total RRTMG device
time near 4.2 s, i.e. roughly another -37% on RRTMG. Treat that as a projection from one
analogy, not a measurement.

Order of work, mirroring what worked for SW:
1. `lw_seq.patch` + `lw_map_from_seq.patch` (both already exist and compile clean, zero warnings).
2. Transpose the `rtrnmc` slot pool the same way L39 did for `spcvmc`.
3. Re-sweep `RRTMG_LW_COLMAX` (see move 4).
Measure each against the one before it, never only against base.

### 2. Occupancy is still 12.5%

The solver kernel sits at 255 registers, so 65536/255 = 257 threads/SM, i.e. 2 blocks of 128 =
256 of 2048 thread slots. Splitting the solver into separate kernels (cloud optics / coefficients
/ taumol / transport) cuts live state per kernel and raises the ceiling.

Constraints on record, do not rediscover them:
- `inatm` must stay its own kernel. Fusing it into the solver is a reproducible NVVM backend
  failure (`drop_inatm` compiles, `only_inatm` fails); the constraint is kernel fusion, not
  inatm-on-device.
- Each extra kernel costs a launch and re-reads its inputs from the pools.
- `-gpu=maxregcount` is the wrong lever; the 2026-08-11 CUPTI work already ruled it out.

### 3. Spectral / transport parallelism (P4)

`spcvmc_sw`, `vrtqdr_sw` and `reftra_sw` still walk 112 g-points x ~60 layers sequentially in one
thread. Highest ceiling and highest risk. The plan's own SPECTRAL notes record that earlier
g-point widening measured **3.2x slower** because each `(column, g-point)` needs its own mutable
transport scratch and the working set left L2. Two things are now different and worth one bounded
retry: the pools are column-first, and the batch is 16x larger. Do not start this before moves 1
and 2, and require a bounded preallocated workspace plus an exact reconstruction of the legacy
band/clear-sky accumulation order.

Note `vrtqdr_sw`'s recurrences are mathematically scannable (`prupd` is a Moebius map, so it
composes as a 2x2 matrix product; depth 102 -> ~7), but that cannot be bit-identical, and depth
was never the bottleneck.

### 4. Re-sweep LW's `COLMAX` after move 1

`RRTMG_LW_COLMAX` is 1024, measured optimal on 2026-09-13 **for `vector_length(1)`**
(512 was +8.2%, 2048 +0.7%). SW's 512 was optimal under the same conditions and turned out to be
16x too small once the mapping changed. Expect the same and re-measure; do not carry the old
constant forward.

---

## 6. Measurement traps found in this campaign

- **The history stream hid the result.** `history_interval_s=160` makes the model step *after*
  each write block on the quilt server. That back-pressure step is not a common term across
  variants — it moved 1.19 s (mapping) to 4.87 s (layout+batch), because pool size changes it —
  and dragged a -19.7% radiation win down to -4.2% on the model. **Disable history output for any
  timing comparison.**
- **casper25 is ~2.5x slower, not ~25%.** Same binary, base radiation: 11.53 s on casper25 vs
  4.56 s on casper24. Request `gpu_type=v100_8way` to exclude it; casper25 is a 4-way node.
- **A tuned constant does not survive the change that invalidated it.** Both SW's `COLMAX 512`
  and (prospectively) LW's 1024 were tuned under `vector_length(1)`.
- **Do not attribute a kernel's share from a report on other hardware.** The 58%/32% SW/LW split
  used to motivate this work came from an A100 run on a different case. On V100, for this case,
  the real split was 53.5%/19.4% before and 26.6%/33.2% after — the ordering inverts.

## 7. Artifacts

| path | contents |
|---|---|
| `candidates/DIRECT/RESULTS.md` | the measured result and its gates |
| `candidates/DIRECT/apply_l39.py` | the L39 transformation, anchored and count-asserted |
| `candidates/DIRECT/{build_variant,run_one}.sh` | variant build from the frozen tree; one timed run |
| `candidates/DIRECT/{analyze,compare}.py` | step-class timing table; 292-field comparison |
| `candidates/DIRECT/profiles/` | NVCOMPILER_ACC_TIME output for `base` and `l39_8192` |
| `patches/rrtmg_sw_column_port/` | the four provenance patches and their README |

Jobs: builds `5970517`, `5971141`, `5972864`, `5973609`, `5973943`;
timing `5972865` (casper25, contaminated), `5973946` (casper24, clean); profile `5974064`.
