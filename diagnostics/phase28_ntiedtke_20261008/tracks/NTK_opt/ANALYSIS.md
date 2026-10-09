# NTK_opt phase 1: static analysis of the New Tiedtke GPU port (2026-10-08)

Source: `base/tree/.../phys/physics_mmm/cu_ntiedtke.F90` (original line numbers below) and the port as built by NTK_port
(`tracks/NTK_port/tree`, binary b1f81639, build 7764086): one column per thread, slot-first pool `(nslot,klev)`,
6 kernels K1-K6 (driver pre + run part a | cuinin + cutypen | cumastrn_b = closure + cuascn | cumastrn_c = downdrafts +
closure 6.x | cumastrn_d = cuflxn, adjustments, cudtdqn, momentum | run_f + post), all `async(1)`, one wait, one batch per
tile (NTK_NSLOT_MAX 131072). Grid facts: klev = 59 (e_vert 60), kind_phys = 4 bytes; 5 km 4 A100 tile ~15.5k columns,
1 km 8 A100 tile ~124.8k columns. Lowest 350 hPa = 15 half levels (wrfinput_d01 5 km, mean PSFC 1018.9 hPa, ZNW), so the
cutypen departure-level window is `levels = 57..46` (12 of 28 iterations); the other 16 iterations can never ascend.

## Residual to beat (port A/B jobs of NTK_port, mean s/step)

| case | port b1f81639 | cu=0 (same binary) | New Tiedtke cost |
|---|---:|---:|---:|
| 5 km 4 A100 ocean (dry) | 0.06959 (7764250) | 0.06337 (7764253) | +6.2 ms |
| 5 km 4 A100 wet coast | 0.07402 (7764251) | 0.05906 (NTK_base 7763492, base binary) | about +15 ms |
| 1 km 8 A100 ocean (dry) | 0.23133 (7764252) | 0.19955 (7764254) | +31.8 ms |

## Registers (cuobjdump -res-usage, `logs/resusage_port_bin.txt`, linked port binary)

| kernel | routines | REG | STACK (B) |
|---|---|---:|---:|
| K1 `_258` | driver pre-processing + run part a | 138 | 168 |
| K2 `_325` | cuinin (236) + cutypen (221) | 252 | 168 |
| K3 `_334` | cumastrn_b + cuascn (254) | 254 | 168 |
| K4 `_343` | cumastrn_c + cudlfsn (142) + cuddrafn (172) | 254 | 176 |
| K5 `_352` | cumastrn_d + cuflxn (212) + cudtdqn (182) + cududvn (158) | 254 | 184 |
| K6 `_361` | run_f + post | 126 | 168 |

K2-K5 run at 2 blocks of 128 threads per SM (8 warps, 12.5% occupancy) with call-frame stack in local memory:
the scheme is latency/memory bound, not math bound (below).

## Per-column work, dry (non-convecting) column, klev = 59

Counts are pool/grid level-array element stores (each 4 B, coalesced across the warp); loads are of the same order
except where noted. "Unconditional" = executed for every column whatever the data.

| kernel / routine | unconditional work per column | level stores |
|---|---|---:|
| K1 driver | zi, zl, dot, ghti, prsi, ghtl, omg, prsl, 6 state fields, 2 forcing fields | ~950 |
| K1 run part a (231-278) | 15 stores + 10 loads per level, foeewm (2 exp) per level; log + 2 pow once | ~890 |
| K2 cuinin (1149-1215) | 56 cuadjtqn(kcall=0) = 224 exp; init of 10 arrays x 59 | ~1,000 |
| K2 cutypen init/shallow (1318-1515) | 11 arrays x 59 init; shallow ascent until kup<0; copy-back | ~900 + ascent |
| **K2 cutypen `levels` loop (1536-1551)** | **28 x 11 arrays x 59 levels re-zeroed** | **18,172** |
| K2 cutypen deep ascents (1563-1704) | 12 departure levels (57..46) x ascent depth d, ~10 stores + 1 cuadjtqn per level | ~120 d |
| K3 cumastrn_b + cuascn (500-557, 1903-2255) | zdhpbl loop; cuascn init 13 arrays x 59; 55 levels of cubasmcn test + per-level flags | ~1,050 |
| K4 cumastrn_c (562-818) | zrfl sum; 5 arrays x 59 zeroed; cudlfsn hs-min scan (55 levels, foelhm) + 54 x 2 wet-bulb stores; cuddrafn 59 zero stores; 6.x masked loops | ~700 |
| K5 cumastrn_d (822-1082) | cuflxn 58 x 14 stores (else branch); masked loops; zmfuus/zmfdus, ztenu/ztenv copies, zuv2 zero | ~1,220 |
| K6 run_f + post | 5 pool + 4-6 grid stores per level | ~600 |
| **total** | | **~25,400** (zeroing = 72%) |

* Memory: pool = 22.5 KB per column (`NTK_port/tools/pool_manifest.json`: 176 arrays, 147 real), i.e. 2.8 GB at 1 km.
  The `levels` zeroing alone writes 72.7 KB per column per call: 1.1 GB per call at 5 km, 9.1 GB at 1 km. The
  per-iteration working set (11 x 59 x 4 B x nslot = 324 MB at 1 km) is far beyond the 40 MB L2, so these are DRAM writes:
  about 0.7 ms at 5 km and 6 ms at 1 km at ~1.5 TB/s (estimate; to be measured).
* Transcendentals per dry column: ~118 exp (K1) + 224 exp (cuinin) + 2-4 exp per cutypen ascent level + 4 per cloud
  base, i.e. ~400-500 exp/column, ~60 M per call at 1 km: negligible against MUFU throughput (~2.4 T/s on A100).
* cuadjtqn calls per column: cuinin 56 (kcall 0, always, 4 exp + 2 foedem + 2 foeldcpm each); cutypen one per ascent
  level (shallow + 12 deep windows, kcall 1: 2 exp, 4 if condensing); cuascn one per in-cloud level (`jlm>0`, convecting
  only); cudlfsn one per level with `llo2` (convecting with rain only); cuddrafn one per downdraft level (kcall 2).
* Convecting columns (wet: up to ~61k of 62k) add: cuascn cloud levels (cuadjtqn, 3 exp + sqrt + `**0.2` per level),
  cudlfsn/cuddrafn wet-bulb/downdraft levels (4 exp each), cuflxn rain/evaporation loops (`**0.5777`, sqrt), cudtdqn,
  cududvn, momentum and KE dissipation (sqrt) over the cloud depth. Still small in arithmetic; branchy and register heavy.

## The cutypen `levels` loop (1536-1747)

Each of the 28 iterations starts by zeroing plu, ptu, pqu, dh, dhen, kup, vptu, vten, abuoy, zbuo, klab at all 59
levels, for every column, although (a) an iteration whose `loflag = .not.deepflag .and. levels>=itoppacel` is false
exits the inner loop at once and changes nothing that is read later (lldcum stays false: `paph(ikb)-paph(ikt)=0 <
zdnoprc`), and once false it stays false (deepflag is sticky, levels decreases): 16 of 28 iterations here, all
iterations after a column found deep convection; (b) an active iteration writes these arrays only at levels
`[jk_end, levels+1]` (departure level `levels+1`, ascent levels `jk`, plus `plu(jk+1)`/`klab(min(klev-1,jk+1))`), where
`jk_end` is the inner loop's final `jk`.

Reads of zeroed values that DO matter (so the zeroing cannot simply be dropped): `plu(levels+1)` at the first ascent
step (never written in the iteration, reads the 0), and `klab(kctop)` copied to `culab` in the reset block when the
terminating level was not labelled. Therefore the safe transformation is **exact-state lazy zeroing**: zero everything in
the first active iteration (the shallow part leaves values at all levels), and in later iterations zero only the
previous iteration's dirty range `[max(1,jk_end), levels_prev+1]`. By induction the 11 arrays hold exactly the original
values at every read, so all results are bit-for-bit the same (no arithmetic changes at all). Add an early `exit` of the
`levels` loop once `loflag` would be false (`deepflag .or. levels < itoppacel`): what is skipped only rewrites cutypen
locals that are dead at return (NTK_base harness: no local is ever read before it is written in a call). Per dry column
this removes 16 x 649 = 10,384 stores for certain and replaces 12 x 649 by ~12 x 11 x (d+2) in the active window.

## Candidates (ranked)

| # | change | expected gain | byte-identity risk | effort |
|---|---|---|---|---|
| C1 | cutypen: exact-state lazy zeroing + early exit of the `levels` loop (above) | largest: removes ~65% of all pool stores of a dry column; est. up to ~6 ms of the 31.8 ms at 1 km, ~0.7 ms at 5 km (bandwidth-bound estimate) | none by construction (same memory state at every read; no arithmetic touched) | small (~20 lines in cutypen) |
| C2 | skip cumastrn_c / cumastrn_d (K4, K5 bodies) for a column whose `ldcum` is false after cuascn | dry: K4+K5 become near-empty (~1,900 stores + ~2,500 loads of the ~25k); wet: ~0 | low: proof below; outputs identical, only dead locals keep stale values | small (2 `if` in run_d/run_e) |
| C3 | drop redundant pool copies in run part a: `pum1=pu`, `pvm1=pv`, `pverv=pomg`, `ztt=ptf`, `zqq=pqvf` (sources never modified before their last use); pass the source arrays instead | ~295 stores + 295 loads per column (~1-2% of the stores) | none (same values, no arithmetic) | small (run part a, 4 cumastrn call lists, run_f) |
| C4 | kernel splits at natural boundaries: K2 -> cuinin / cutypen; K5 -> cuflxn / rest | phase 27: 0.5-1% of the step per split | low (pool boundaries; recompute zcons/zcons2 as the port already does) | medium |
| C5 | per-column scalars kept in pool arrays (`(nslot)`: loflag, zqold, zph, eta/dz/coef, kcbot, ...) re-loaded every level in the cutypen/cuascn ascent -> registers | unknown; only if K2/K3 stay dominant after C1 | medium: moving a value out of memory can change FMA contraction (phase 18/19 YSU lesson) - gate + SASS check needed | medium-large |
| C6 | compaction of convecting columns for K3-K5 | only mixed cases (moist coast 25-35k of 62k convect); dry handled by C2, wet has nothing to compact | none (columns independent), but a scan/atomic and an index indirection | large |
| - | pool layout / precision | none: already slot-first, coalesced, fp32 | - | - |
| - | batch size, async | none: one batch per tile at 5 and 1 km, 6 async launches + 1 wait (phase 27: async alone ~0) | - | - |
| - | driver K1 intermediates zl/dot/zi (3 x 59 stores) | <0.5% | none | small (not worth a variant) |

C2 proof (ldcum = `locum` after cuascn is false): in cumastrn_c/_d `ldcum` can only be set false, never true; cudlfsn
sets `lddraf` only under `llo2`, which requires ldcum, and cuflxn clears `lddraf` for non-ldcum columns; every write to the
arrays that cu_ntiedtke_run_f reads (ptte, pqte, pcte, pvom, pvol, prsfc, pssfc) is masked by ldcum or lddraf, except
`prsfc = pmflxr(klev+1)` / `pssfc = pmflxs(klev+1)`, which are 0 for such a column (cuflxn sets them to 0 and every later
update is ldcum/lddraf masked) and equal to the 0.0 already stored in run part a. All other writes go to locals of
cu_ntiedtke_run/cumastrn that no later statement of this call reads and that the next call writes before reading (NTK_base
sNaN harness, 24 case-steps). Hence the outputs are bit-identical.

Order of work in phase 2: profile first (per-kernel times decide), then C1, C2, C3 as separate binaries (C1 first), then
C4/C5 only if the profile shows K2/K3 register- or latency-bound time left that justifies them.

## Outcome (phase 2, see RESULT.md)

Measured on the port v2 binary 08a12f8c: C1 and C2 paid as predicted (1 km: K2 10.96 -> 4.15 ms, K4+K5 3.0 -> 0.03 ms).
The profile found one more cost outside the call (C7: dead 3-D automatic arrays zeroed on the host in cumulus_driver,
~2.7 ms/step at 1 km) and the level-parallel driver pre/post (C9) paid -1.5 ms at 1 km. C3 and C4 were byte identical but not
measurably faster and are not in the final binary w8 (C1+C2+C7+C9).
