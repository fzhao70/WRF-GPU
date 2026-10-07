# H_host: Noah LSM host-side levers T1, T2, T3 (+T5 measured) (2026-10-07)

Base: `base/tree` = 661d5e39. Track tree `tracks/H_host/tree`, final binary `tracks/H_host/bin/wrf.exe`
(**bd8e5625**, T1+T2+T3). Patch vs base: `H_host.patch` (2 files, `phys/module_sf_noahdrv.F` and
`phys/module_surface_driver.F`). Spec: `SPEC.md`. Codex implemented T1-T3 to the spec in one run, with no deletions.
I reviewed every line. I wrote the T5 edits myself (they are small).

## Verdict

- **T1+T2+T3: byte identical in every gate.**
  - Coastal Noah LSM, 5 km 4 A100: mean s/step **-5.2%** (-3.42 ms).
  - Coastal Noah LSM, 1 km 8 A100: **-3.1%** (-6.17 ms), from 0.20138 to **0.19521 s**.
  - The ocean case gains -3.5% / -3.3%.
  - Noah-MP (LSM=4) at 1 km is not slower: -0.5% coast, -0.4% ocean.
  - Recommended for install.
- **T5 is not adopted.** It is byte identical and cuts the syncs per branch call from 25 to 16, but the step gain is
  within noise: +0.01 / -0.18 ms at 5 km and +0.06 / -0.10 ms at 1 km (coast / ocean vs T123). Its persistent-tile
  part did not remove the rc2/xlai2 kernel's GPU faults; see the T5 section.
- Profile, Noah branch per call, light trace, 5 km rank 2: **3.64 -> 1.02 ms**.
  - Pre-kernel GPU-idle gap: 1.56 -> 0.15 ms.
  - Column kernel: 1.46 -> 0.45 ms.
  - GPU faults per column-kernel launch (heavy trace): **141 -> 4.7**.
  - CPU faults in the branch: 14 -> 0.
- Profile at 1 km rank 4: branch **6.04 -> 1.13 ms**, gap 2.84 -> 0.14 ms, GPU faults per launch **222 -> 0**.

## Changes (H_host.patch)

| lever | file | change |
|---|---|---|
| T1 | `module_sf_noahdrv.F` (lsm) | The IRR_CHAN scan and the glacier scan (XLAND/XICE/IVGTYP) are now one device `parallel loop collapse(2) reduction(max:NOAH_FALLBACK_ANY) if(.NOT. NOAH_ON_HOST)`, with the IF tests copied character for character. `PRESENT(IRR_CHAN)` stays on the host, so there are two kernel variants. The host-fallback condition is unchanged, including NaN in IRR_CHAN. `SLDPTH(NS)=DZS(NS)` moved from the routine entry to just before `JLOOP` (host fall-back only). The GPU path passes DZS to NOAH_COL; SLDPTH is used only in the fall-back. |
| T2 | `module_surface_driver.F` (LSMSCHEME) | `!$acc parallel loop gang vector collapse(2)` on the RA loop, the same directive as the Noah-MP branch. The kernel is synchronous. |
| T3 | `module_surface_driver.F` | New private `noah_tile_has_seaice` (device max-reduction over `.NOT.(XICE < XICE_THRESHOLD)`, the exact negation of seaice_noah's skip test) and `noah_seaice_nonice_zero` (device loops for `ICEDEPTH=0` if thickness opt = 1 and `SNOWSI=0` if snowdepth opt = 1). These two zero writes are the only thing seaice_noah does at a non-ice point. The LSMSCHEME and NOAHMPSCHEME call sites call seaice_noah only when the tile has a sea-ice point. The RUC call site is untouched. |

- Device malloc: `cuobjdump -sass` of bd8e5625 (1162 functions) has 0 `malloc`/`free` (`static/final.sass`). The
  staged binaries are also 0 (`static/malloc_check_stages.txt`).
- New kernels:
  - `lsm_822`/`lsm_831` (+`__red`): 34 registers, no stack.
  - `noah_tile_has_seaice_4689` (+`__red`): 34 registers.
  - The column kernel `lsm_866` is unchanged at 254 registers and 2856 B stack (`static/res_usage_new.txt`).

## Builds (`infra/build.pbs`, incremental, about 5 min each)

| binary | contents | job | sha256 |
|---|---|---|---|
| `stage_T1/bin` | T1 | 7738364 | 7af60f8fd696ed03... |
| `stage_T12/bin` | T1+T2 | 7738365 | 1bc52278eb816f24... |
| **`bin`** | **T1+T2+T3 (final)** | 7738366 | **bd8e5625014f50c856b02fed97dd45b862bdd70fbf86b36a763951e18179e43e** |
| `stage_T5/bin_T5a` | T123 + T5a (async) | 7739287 | 4d667ab7d0d7c961... |
| `stage_T5/bin` | T123 + T5a + T5b (persistent tiles) | 7739404 | 1c547008ae3e74f0... |

Stage patches: `stage_T1/stage_T1.patch`, `stage_T12/stage_T12.patch` (both vs base), `stage_T5/T5_vs_T123.patch`.

## Gates

All runs printed `NOAH_PATH=DEVICE` on every rank, with 0 fallbacks.

| gate | job | result (`infra/cmp_wrfout.py`, 4 frames, 3 steps) |
|---|---|---|
| 5 km coastal Noah: base vs T123, base vs T123 repeat, T123 vs repeat, base vs T1, base vs T12 | 7738416 | all **bytes_identical=True**, 198/198 vars (`gates/7738416/cmp.txt`) |
| 5 km ocean Noah: base vs T123 | 7738416 | bytes identical |
| 5 km coastal and ocean Noah-MP: base vs T123 | 7738416 | bytes identical, 279/279 vars |
| T5: coastal Noah base vs T5, T5 repeat and T5a; ocean Noah; coastal and ocean Noah-MP | 7739445 | all bytes identical (`gates/7739445/cmp.txt`) |
| Restart (T2): 5 km coastal Noah, dt 30 s, restart written at 1 min, restarted run to 2 min | 7738417 (T123), 7739446 (T5) | track vs base: wrfout (cont and rst) and wrfrst at 00:01 and 00:02 are **bytes identical** (635 vars incl. RA). RA is written on all 62,001 columns (min 12.0, max 721.4). |

The restarted run does not reproduce the continuous run in either binary: U/V/W etc. differ at 00:02. The difference
is identical for base and track (same ndiff and maxULP), so it is a property of base restart and not of this change
(`restart/7738417/job.log`).

## Timing A/B (`infra/ab.pbs`, arm namelist, 20 simulated minutes; mean s/step over repeats)

**Stages, LSM=2.** 5 km 4 A100 is job 7738418, ORDER `A T1 T12 B B T12 T1 A` x2 (n=4). 1 km 8 A100 is job 7738419,
the same ORDER x1 (n=2). Columns are coast / ocean.

| binary | 5 km coast | 5 km ocean | 1 km coast | 1 km ocean |
|---|---:|---:|---:|---:|
| A base 661d5e39 | 0.06549 | 0.06373 | 0.20138 | 0.20118 |
| T1 | 0.06325 (-2.24 ms, -3.41%) | 0.06262 (-1.10 ms) | 0.19768 (-3.70 ms, -1.83%) | 0.19706 (-4.12 ms) |
| T1+T2 | 0.06276 (-2.73 ms, -4.17%) | 0.06208 (-1.65 ms) | 0.19606 (-5.32 ms, -2.64%) | 0.19529 (-5.89 ms) |
| **T1+T2+T3** | **0.06207 (-3.42 ms, -5.23%)** | **0.06153 (-2.20 ms, -3.45%)** | **0.19521 (-6.17 ms, -3.06%)** | **0.19452 (-6.66 ms, -3.31%)** |

- Increment per lever, coast 5 km / 1 km:
  - T1: -2.24 / -3.70 ms
  - T2: -0.49 / -1.62 ms
  - T3: -0.69 / -0.85 ms
- Repeat ranges do not overlap between stages (`runs/7738418/table.txt`, `runs/7738419/table.txt`).
- Land penalty (coast - ocean, same job):
  - 5 km: base +1.76 ms, T123 +0.54 ms.
  - 1 km: base +0.20 ms, T123 +0.69 ms. The ocean case gained more at 1 km because ocean ranks also paid the branch's
    fault service.
- The step gain is larger than the traced branch saving on the traced ranks (5 km: 2.6 ms on rank 2, 1.7 ms on
  rank 1). Whole-step GPU faults also fell by 100-250 per step on the land ranks (`prof/step_faults_base_vs_T123.txt`).
  I did not attribute the gain further.

**T5 (LSM=2).** 5 km is job 7739447, ORDER `A B T5a T5 T5 T5a B A` x2. 1 km is job 7739448, x1.

| binary | 5 km coast | 5 km ocean | 1 km coast | 1 km ocean |
|---|---:|---:|---:|---:|
| A base | 0.06541 | 0.06382 | 0.20200 | 0.20144 |
| B = T123 | 0.06196 (-5.28%) | 0.06132 (-3.92%) | 0.19531 (-3.31%) | 0.19471 (-3.34%) |
| T5a (async) | 0.06201 (+0.05 ms vs B) | 0.06130 (-0.03 ms) | 0.19537 (+0.07 ms) | 0.19472 (+0.01 ms) |
| T5 (async + persistent tiles) | 0.06197 (+0.01 ms) | 0.06115 (-0.18 ms) | 0.19537 (+0.06 ms) | 0.19461 (-0.10 ms) |

This job reproduces T123 against base (5 km coast -3.45 ms, 1 km coast -6.70 ms).

**Noah-MP (LSM=4), 1 km 8 A100, job 7739288, `A B B A`, B = T123:** coast 0.20796 -> 0.20685 (-1.11 ms, -0.53%),
ocean 0.20049 -> 0.19967 (-0.82 ms, -0.41%). Noah-MP is not slower; T3 removed its host seaice_noah loop.

## Profile (nsys, coastal, LSM=2; `prof/prof.pbs` = P0 `prof2.pbs` with BIN/LABEL)

- Jobs:
  - T123: light 7739071 (5 km) / 7739073 (1 km), heavy 7739072 / 7739074.
  - T5: 7739577-7739580.
  - Base: P0's 7738237 / 7738244 (light) and 7738104 / 7738130 (heavy).
  - 7738456-7738459 died at launch (the copied wrapper lacked the exec bit, rc=126) and were resubmitted.
- Tool: `tools/branch_segments.py`. Branch = end of the launch of the last surface_driver kernel before LSMSCHEME ->
  launch of the first kernel after SFCDIAGS. On P0's traces it reproduces P0's numbers (5 km r2: total 3.635 vs
  3.62 ms, 141 GPU faults per launch).
- Outputs: `prof/segments_*.txt`.

**Per branch call, light (calibrated) trace, ms, base -> T123:**

| rank | GAP (pre-kernel, GPU idle) | K column kernel | POST | TOTAL | syncs | kernels |
|---|---:|---:|---:|---:|---:|---:|
| 5 km r2 (14,949 land) | 1.555 -> **0.148** | 1.461 -> **0.450** | 0.607 -> 0.414 | **3.635 -> 1.020** | 17 -> 25 | 8 -> 13 |
| 5 km r1 (43 land) | 1.326 -> 0.144 | 0.682 -> 0.253 | 0.483 -> 0.378 | 2.502 -> 0.782 | 17 -> 25 | 8 -> 13 |
| 1 km r4 (120,852 land) | 2.844 -> **0.135** | 2.268 -> **0.698** | 0.915 -> 0.290 | **6.036 -> 1.130** | 17 -> 25 | 8 -> 13 |
| 1 km r1 (6 land) | 4.248 -> 0.134 | 1.407 -> 0.141 | 0.915 -> 0.273 | 6.579 -> 0.554 | 17 -> 25 | 8 -> 13 |

**UM faults, heavy trace, base -> T123:**

| rank | GPU faults per column-kernel launch | GPU faults per branch | CPU faults per branch |
|---|---:|---:|---:|
| 5 km r2 | **140.7 -> 4.7** | 156.6 -> 20.4 | 14 -> 0 |
| 5 km r1 | 39.1 -> 3.0 | 40.1 -> 4.0 | 14 -> 0 |
| 1 km r4 | **221.6 -> 0.0** | 221.6 -> 0.0 | 41 -> 0 |
| 1 km r1 | 73.3 -> 0.0 | 73.3 -> 0.0 | 31 -> 0 |

- The column kernel on a 6-land-column rank fell from 1.41 to 0.14 ms. Its old time was fault service (P0's T4), and
  T1-T3 removed it.
- The remaining K on the land-heavy ranks (0.45 ms at 5 km, 0.70 ms at 1 km) is kernel compute, which belongs to
  track K_kernel.
- Of the 20 branch GPU faults left at 5 km r2, 15.7 per launch are in the rc2/xlai2 kernel `lsm_931`. All of them are
  on one 4 KiB page that no host code CPU-faulted (`tools/fault_origin_kernel.py`).

**T5** (`stage_T5`; byte identical, not adopted):
- What it does:
  - T5a: the 4 accumulator kernels in the LSMSCHEME branch get `async(1)`; SFCDIAGS gets `async(1)` plus one
    `!$acc wait(1)` before it returns.
  - T5b: NOAH_RC_TILE and NOAH_DID_TILE become SAVE allocatables, allocated once per tile shape.
- Profile:
  - Syncs per branch fell 25 -> 16.
  - Branch TOTAL (light) 1.020 -> 0.967 ms (5 km r2) and 1.130 -> 1.089 ms (1 km r4).
  - The rc2/xlai2 kernel still takes 15.76 GPU faults per launch with T5b, so the per-call allocation was not the
    cause. The T5b source comment states that cause, and it is wrong.
- The A/B shows no step gain beyond noise.

## Files

- Code:
  - `tree/` (final T123)
  - `H_host.patch`
  - `stage_T1/`, `stage_T12/`, `stage_T5/` (trees, binaries, patches, build logs)
  - `SPEC.md`
- Scripts:
  - `restart.pbs` (restart check)
  - `prof/prof.pbs`, `prof/rank_nsys*.sh`
  - `tools/branch_segments.py`, `fault_origin_kernel.py`, `step_faults.py`, `ab_table.py`
- Records:
  - `logs/jobs.txt` (every job ID)
  - `gates/<job>/cmp.txt`
  - `restart/<job>/cmp_base_vs_*.txt`
  - `runs/<job>/{results,table*}.txt`
  - `prof/segments_*.txt`
- Not done: no install, commit or push. The 7-day gate and the 1 km byte-identity gate were not run (not requested).
