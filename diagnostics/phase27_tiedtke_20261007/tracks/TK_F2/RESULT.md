# TK_F2 result (2026-10-08): Tiedtke one batch per tile, async, K1/K3 split, driver loops on the device

Final binary `bins/v6/wrf.exe` **7981cb88** (`bin` -> `bins/v6`; build job 7757284) = TK_port aee0ff53 + `F2.patch`
(`phys/module_cu_tiedtke.F`, `phys/module_cumulus_driver.F` only). Not installed, not committed.

| criterion | result | job ids |
|---|---|---|
| Tiedtke dry ocean / coast vs TK_port | **byte identical** (both wrfout files, 287 vars) | 7757596 vs 7755813 / 7755814 |
| Tiedtke moist ocean / coast vs TK_port | **byte identical** | 7757597 vs 7755815 |
| Tiedtke wet ocean / coast vs TK_port | **byte identical** | 7757597 vs 7755816 |
| same-binary repeat, all 6 Tiedtke cases | **byte identical** | 7757596, 7757597 |
| KF-Eta (cu=1) dry ocean, KF-Eta moist coast, cu=0 ocean, cu=0 coast vs aee0ff53 (same labels) | **byte identical** | 7757598 vs 7757067 |
| standalone compile | 0 NVFORTRAN-S/F; 8 kernels; 24/24 `acc routine seq`; no implicit data clause on any pool array (`logs/minfo_summary_v5.txt`; driver `logs/minfo_driver_v6.txt`) | - |
| malloc check, object of the final build | **0** `(malloc)`/`(free)` in 36 device functions (`logs/malloc_check_build_v6.txt`) | 7757284 |
| GPU memory, 1 km 8 A100 (first node, peak) | 23.2 GB (aee0ff53) -> 24.4 GB (one batch) of 40 GB | 7756951 |
| ULP | no difference anywhere (all compared variables bit identical), so no ULP table | - |

Same gates were run on V4 (7757166-8) and V5 (7757192-4): all byte identical too. All comparisons: `logs/cmp_*_v{4,5,6}.txt`.

## Changes (F2.patch)

1. **One batch per tile**: `TK_NSLOT_MAX` 32768 -> 131072 (safety cap, 1.98 GB pool at 59 levels; a tile with more columns
   runs in batches of whole rows). 1 km 8 A100 tile = 125,000 columns = one batch.
2. **Async**: every Tiedtke kernel `async(1)`, one `!$acc wait(1)` at the end of `cu_tiedtke` (the only host reads of
   raincv/pratec/cu_act_flag/R*CUTEN come after it, in the driver). `tmppratec` is not copied: the nsys trace shows no
   memcpy in the call (the heap automatic array is managed; K3 GPU-faults it), so async changes no data movement.
3. **akpbl loop** in `cumulus_driver` -> `!$acc parallel loop gang vector collapse(2)` (synchronous, all schemes; int->real
   copy). Removes the per-step CPU fault at cumulus_driver.f90:856.
4. **K1 split** (item 4) at existing pool boundaries: K1 (driver part + tiecnv prep) / K1a (tiecnv_a1 -> cumastr_new
   part a up to the first cuasc_new) / K1b (tiecnv_a2 -> cumastr_new_a2 -> cuasc_new). Registers 208 -> 94 / 132 / 150.
   Everything crossing the boundaries is already in the pool or in dummies; `ztmst=dt` recomputed as in tiecnv_b;
   `icum` is cuasc_new output only.
5. **K3 split**: K3a (tiecnv_c0: `if (krowcum) call cumastr_new_c`) / K3 (tiecnv_c tail + driver tail). 182 -> 130 / 104.
6. **tmppratec copies** (`tmppratec=pratec` before, `pratec=tmppratec` after) as device loops **for cu_physics=6 only**
   (other schemes keep the host copies). Cause found in the trace: tmppratec is a heap automatic array whose block is
   reused by a surface-driver device temporary, so the host store faulted 7 pages every step and the host load after K3
   faulted 7 more (~1.1 ms host time per step, traced). With device copies the cumulus interval has 0 of these faults;
   the D2H moves to `advance_ppt` (host reads pratec, 6 faults/step), so the net gain is small.

## Timing (infra/ab.pbs CU=6, mean s/step, first 3 steps dropped; A = TK_port aee0ff53; one row per variant)

Variants (each its own binary, `bins/vN`): V1 = batch; V2 = V1 + async; V3 = V2 + akpbl; V4 = V3 + K1 split;
V5 = V4 + K3 split; V6 = V5 + tmppratec device copies (final).

1 km 8 A100 ocean (dry):

| job | order | A mean (r1/r2) | variant mean (r1/r2) | vs A |
|---|---|---|---|---|
| 7756951 | A V1 V1 A | 0.24424 (0.24419/0.24430) | V1 0.24066 (0.24050/0.24082) | -1.47% |
| 7757165 | A V2 V3 V4 V4 V3 V2 A | 0.24400 (0.24387/0.24412) | V2 0.24027 (0.24020/0.24034) | -1.53% |
| 7757165 | | | V3 0.23957 (0.23957/0.23957) | -1.81% |
| 7757165 | | | V4 0.23801 (0.23807/0.23794) | -2.45% |
| 7757189 | A V4 V5 V5 V4 A | 0.24403 (0.24391/0.24415) | V4 0.23819 (0.23806/0.23832); V5 0.23788 (0.23815/0.23760) | -2.39%; -2.52% |
| 7757415 | A V5 V6 V6 V5 A | 0.24436 (0.24393/0.24479) | V5 0.23759 (0.23765/0.23753); **V6 0.23728 (0.23743/0.23714)** | -2.77%; **-2.90%** |

5 km 4 A100 (27 steps per pass; A repeat spread up to 0.85%, so 5 km rows are near noise):

| job | case | A mean | variant mean | vs A |
|---|---|---|---|---|
| 7757055 | ocean / coast, dry | 0.07698 / 0.07886 | V2 0.07672 / 0.07905; V3 0.07600 / 0.07844 | V2 -0.35% / +0.23%; V3 -1.28% / -0.53% |
| 7757190 | ocean / coast, dry | 0.07661 / 0.07922 | V4 0.07644 / 0.07867; V5 0.07636 / 0.07864 | V4 -0.23% / -0.69%; V5 -0.34% / -0.73% |
| 7757191 | wet coast | 0.07353 | V4 0.07314; V5 0.07328 | -0.53%; -0.33% |
| 7757594 | ocean / coast, dry | 0.07637 / 0.07849 | **V6 0.07600 / 0.07740** | **-0.49% / -1.40%** |
| 7757595 | wet coast | 0.07327 | **V6 0.07281** | **-0.63%** |

Increments at 1 km (same-job pairs): batching -1.47% (V1); async +-0 (V2 vs V1, different jobs; the host has nothing to
overlap, the gain is in the batching); akpbl -0.29% (V3 vs V2); K1 split -0.65% (V4 vs V3); K3 split -0.13%
(V5 vs V4, reps overlap: within noise); tmppratec -0.13% (V6 vs V5, both V6 reps below both V5 reps).
V5 and V6 are kept: byte identical and not slower; their gains are at the noise level of one job.

## Profile (nsys rank 1, 1 km 8 A100, traced; `tools/noah_prof.py --branch '^module_cu_tiedtke_'`)

| | aee0ff53 (TK_prof 7756633) | V3 (7757056) | V6 (7757416) |
|---|---:|---:|---:|
| Tiedtke kernels, ms/step | 18.05 (K1 14.61 in 4 launches, K3 3.23) | 14.12 (K1 11.45, K3 2.51, R1 0.15) | 12.02 (K1 7.07, K1a 2.66, K1b 0.51, R1 0.21, K3 1.54) |
| launches / cuStreamSynchronize in the call interval | 20 / 29 | 5 / 2 | 8 / 3 |
| host time not covered by Tiedtke kernels, ms/step | 14.37 | 1.13 | 0.30 |
| CPU UM faults in the interval | 19.8 | 8.0 | 1.0 (host write of tkd_sig1) |

Left for others: K1 (7.07 ms) still contains the 31 MB HtoD migration of RQVFTEN (F1, host loop in phy_prep_part2);
R1 (1 thread per row, 0.21 ms) could be a gang/vector `.or.` reduction (not done: < 0.1% of the step).

## Files

`F2.patch` (vs `tracks/TK_port/tree`); `bins/v1..v6` (SHA256SUMS: v1 7ceadc6c, v2 e709d6ad, v3 ddf769ce, v4 fb03a4af,
v5 467bf055, v6 7981cb88); `tools/` (compile_tiedtke.sh, compile_driver.sh, compile_exp.sh, check_minfo.py (8 kernels),
check_malloc.sh, k1split/make_split{,2,3}.py = the K1/K3 split generators, ab_mem.pbs, prof.pbs, rank_nsys.sh,
noah_prof.py, gate_tk.pbs = copy of TK_base's, cmp_pairs.sh); `arms/`; `gates/<job>/`; `runs/<job>/`; `analysis/`
(prof_1km_v3.txt, prof_1km_v6.txt); `logs/` (builds, minfo, malloc checks, cmp_*, resusage_port_vs_v6.txt).
wrfout files of the V4/V5 gates (7757166-8, 7757192-4) were deleted after comparison (logs/cmp_*_v4/v5.txt); V6 (7757596-8) and the aee0ff53 reference (7757067) outputs are kept.
