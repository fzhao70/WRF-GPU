# NTK_opt result (2026-10-08): New Tiedtke (cu_physics=16) GPU port optimization

Final binary **`bins/w8/wrf.exe` 85a4a364** (build 7766391; tree `tree/WRFV4.8.0`) = NTK_port v2 **08a12f8c** (`STATUS.md`;
copy in `bins/port2`) + `OPT_physics_mmm.patch` (phys/physics_mmm/cu_ntiedtke.F90, submodule) + `OPT.patch`
(phys/module_cu_ntiedtke.F, phys/module_cumulus_driver.F). Both patches apply to the NTK_port tree and reproduce the w8 files
byte for byte (checked with `patch -p1`). Not installed, not committed.

| | 5 km 4 A100 ocean (dry) | 5 km 4 A100 wet coast | 1 km 8 A100 ocean (dry) |
|---|---:|---:|---:|
| port 08a12f8c (A), mean s/step | 0.07022 | 0.07294 | 0.23147 |
| **w8 (B)**, mean s/step | **0.06650** | **0.07074** | **0.21280** |
| B vs A (jobs 7766555 / 7766556 / 7766557) | **-3.72 ms (-5.30%)** | **-2.20 ms (-3.02%)** | **-18.67 ms (-8.06%)** |
| cu_physics=0, same binary w8 (7766897 / 7766898 / 7766896) | 0.06343 | 0.05930 | 0.19950 |
| New Tiedtke cost over cu=0: port -> w8 | +6.75 -> **+3.07 ms** | +13.70 -> **+11.44 ms** | +31.82 -> **+13.30 ms** |

(port cu=0 = A arms of the same CU=0 jobs: 0.06347 / 0.05924 / 0.19965; wet coast CU=16 takes 52 steps vs 53 for CU=0, so its
over-cu=0 figure is approximate.) ORDER "A B B A", first 3 steps dropped, per-run values in `logs/ab_table.txt`.

## Changes kept (w8)

| id | file | change | why it is bit-identical |
|---|---|---|---|
| C1 | cu_ntiedtke.F90 cutypen | `levels` loop: exit once `deepflag .or. levels < itoppacel` (loflag would be false for this and all later departure levels); exact-state lazy zeroing of the 11 parcel arrays: all levels in the first iteration, afterwards only `[jk at exit, levels+1]` written by the previous iteration | at every read the 11 arrays hold exactly the values the original holds (all other levels are still 0 from earlier zeroing); skipped iterations only rewrite cutypen locals dead at return; no arithmetic touched |
| C2 | cu_ntiedtke.F90 run_d / run_e | `if (.not. ntr_locum(j)) return` before cumastrn_c / cumastrn_d | ldcum can only become false in these parts; every write to what run_f reads (ptte, pqte, pcte, pvom, pvol, prsfc, pssfc) is ldcum/lddraf masked; prsfc/pssfc stay the 0.0 of part a (proof in ANALYSIS.md) |
| C7 | module_cumulus_driver.F | removed the dead automatic arrays `pattern_spp_conv`, `field_conv` (3-D, zeroed on the host every call, never read) | never read; affects every cu scheme (cu=0/1/6 gated) |
| C9 | module_cu_ntiedtke.F + cu_ntiedtke.F90 | driver pre/post level-parallel: K1 keeps per-column zi recurrence, ghti/prsi, run part a scalars; new K1b `collapse(3)` (column, level) = driver gathers + run part a level body (`cu_ntiedtke_run_lev`); K6 `collapse(3)` = run_f level bodies (`cu_ntiedtke_run_f_lev`) + tendencies; K6c per column = zprecc, raincv, pratec | statements moved unchanged (level loops have no cross-level dependence); itimestep=1 zeroing of qvftenz/thftenz written at level zz instead of k (same set of elements, same value, keeps each element in one thread) |

Kernels per call: 8 (K1, K1b, K2, K3, K4, K5, K6, K6c), all `async(1)`, one wait. Standalone compile (`logs/minfo_w8.txt`,
`logs/minfo_summary_w8.txt`): 0 NVFORTRAN-S/F, 28 `acc routine seq` (26 original + 2 new), no implicit data clause on any pool
array or module constant (the summary's "6 kernels" count is the port's expectation). Device malloc check of the objects:
0 (malloc)/(free) (`logs/malloc_check_w8.txt`).

**NVHPC 25.9 lost-store rule (phase 29 SCAN):** `scan_byref.py` (strict and `--loose`) on cu_ntiedtke.F90, module_cu_ntiedtke.F,
module_cumulus_driver.F of every variant w1-w8: **0 candidates** (`logs/scan/summary.txt`, tsv per variant). The scanner was
validated on the superseded port v1 source (by-reference foe* dummies): 1 strict / 3 loose candidates, including the known
cuadjtqn `pt(jl,kk)` -> foeewm site. The foe* VALUE dummies of port v2 are kept.

## Byte identity (infra/gate_cu.pbs, 600 s, HIST=40, IOFIELDS RAINCV/PRATEC/RTHCUTEN/RQVCUTEN/RQCCUTEN/RQICUTEN/RUCUTEN/RVCUTEN)

References: NTK_port v2 gates 7765521 (dry ocean), 7765522 (dry coast), 7765523 (moist), 7765524 (wet); cu=0/1/6: NTK_base 7763481.
`infra/cmp_wrfout.py` (via `tools/cmp_gates_par.sh`), 2 files x 287 variables per arm; ULP: no difference anywhere.

| variant | gate jobs | ntk dry ocean, dry coast, moist ocean, moist coast, wet ocean, wet coast vs port | repeats (dry ocean, wet coast) | tk_ocean, kf_ocean, cu=0 ocean vs base | log |
|---|---|---|---|---|---|
| w1 | 7766045, 7766046 | 6/6 byte identical | 2/2 | - | logs/cmp_w1.txt |
| w2 | 7766064, 7766065 | 6/6 | 2/2 | - | logs/cmp_w2.txt |
| w3 | 7766069, 7766070 | 6/6 | 2/2 | 3/3 | logs/cmp_w3.txt |
| w4 | 7766179, 7766180 | 6/6 | 2/2 | - | logs/cmp_w4.txt |
| w5 | 7766184, 7766185 | 6/6 | 2/2 | 3/3 | logs/cmp_w5.txt |
| w6 | 7766189, 7766190 | 6/6 | 2/2 | - | logs/cmp_w6.txt |
| w7 | 7766227, 7766228 | 6/6 | 2/2 | 3/3 | logs/cmp_w7.txt |
| **w8 (final)** | **7766553, 7766554** | **6/6** | **2/2** | **3/3** | logs/cmp_w8.txt |

New Tiedtke fires in the moist/wet arms (port RESULT: e.g. wet coast RAINCV>0 in ~46-50k columns), so C1/C2/C9 are exercised
on convecting and non-convecting columns.

## Variants and timing (A = port 08a12f8c `bins/port2`, mean s/step; B vs A)

| variant | contents | 5 km ocean | 5 km wet coast | 1 km 8 A100 | AB jobs |
|---|---|---:|---:|---:|---|
| w1 759dc8dc | C1 | -0.99 ms (-1.41%) | -1.47 ms (-1.99%) | -8.71 ms (-3.77%) | 7766047-49 |
| w2 aae22a95 | C1+C2 | -1.35 (-1.95%) | -0.82 (-1.12%) | -11.79 (-5.09%) | 7766066-68 |
| w3 1700f702 | + C7 | -2.64 (-3.77%) | -1.68 (-2.29%) | -16.94 (-7.32%) | 7766071-73 |
| w4 a048b3e0 | + C4 (K2 split cuinin / cutypen) | -2.18 (-3.13%) | -1.58 (-2.16%) | -17.05 (-7.37%) | 7766181-83 |
| w5 34e71311 | + C9 | -2.75 (-3.95%) | -2.50 (-3.42%) | -18.53 (-8.02%) | 7766186-88 |
| w6 40d72f45 | w5 + C3 (drop 5 redundant input copies in run part a) | -3.56 (-5.07%) | -2.17 (-2.97%) | -18.46 (-7.99%) | 7766191-93 |
| w7 5706b35a | w5 + C8 (cu=16 writes pratec directly, no tmppratec copies) | -3.84 (-5.46%) | -2.11 (-2.90%) | -18.91 (-8.17%) | 7766229-31 |
| **w8 85a4a364** | **C1+C2+C7+C9** (no C3, C4, C8) | **-3.72 (-5.30%)** | **-2.20 (-3.02%)** | **-18.67 (-8.06%)** | 7766555-57 |

Head-to-head (same job, A B B A): w5 vs w6 (C3) 1 km -0.08 ms (-0.04%, 7766194); w5 vs w7 (C8) 1 km -0.25 ms (-0.12%,
7766232), 5 km ocean -0.02 ms (7766233); w8 vs w7 (C4+C8) 1 km -0.06 ms (-0.03%, 7766558), wet coast +0.03 ms (7766559).
C3, C4, C8 are byte identical but not measurably faster, so they are not in the final binary. 5 km A/A spread is up to 1%,
so the 5 km increments of single changes are near noise; the 1 km increments (A/A spread <0.2%) carry the decisions.
CU=0 no regression (A = port, B = w8): 1 km -0.08% (7766896), 5 km ocean -0.06% (7766897), 5 km wet coast +0.10% (7766898).

## Profile decomposition (nsys rank 1, `tools/prof.pbs` + `tools/rank_nsys.sh`, `tools/noah_prof.py`, `tools/cmp_prof.py`, `tools/gaps.py`, `tools/after_samples.py`; traced)

New Tiedtke kernels, ms/step (port 08a12f8c jobs 7766860/7766861/7766862 -> w8 jobs 7766899/7766900/7766901; `analysis/prof_*`):

| kernel | 1 km port | 1 km w8 | 5 km ocean port | 5 km ocean w8 | 5 km wet port | 5 km wet w8 |
|---|---:|---:|---:|---:|---:|---:|
| K1 driver pre + run part a (w8: K1 per column + K1b per level) | 3.60 | 0.29 + 2.00 | 0.91 | 0.12 + 0.27 | 0.90 | 0.10 + 0.28 |
| K2 cuinin + cutypen | 10.96 | 4.15 | 1.81 | 0.81 | 3.69 | 2.17 |
| K3 cumastrn_b + cuascn | 0.91 | 0.91 | 0.17 | 0.17 | 0.79 | 0.79 |
| K4 cumastrn_c (downdrafts, closure) | 1.59 | 0.01 | 0.31 | 0.005 | 0.96 | 0.95 |
| K5 cumastrn_d (cuflxn, cudtdqn, cududvn, momentum) | 1.44 | 0.01 | 0.27 | 0.004 | 1.67 | 1.64 |
| K6 run tail + post (w8: K6 per level + K6c) | 1.59 | 1.59 + 0.01 | 0.42 | 0.22 + 0.005 | 0.50 | 0.25 + 0.005 |
| **sum (call interval; host not covered by kernels)** | **20.08 (0.05)** | **8.98 (0.10)** | **3.90 (0.05)** | **1.60 (0.05)** | **8.51 (0.05)** | **6.18 (0.05)** |

Findings:
1. Inside the call the time is all GPU kernel time (host-not-covered 0.05-0.10 ms, 0 CPU UM faults, 0 GPU faults, no
   migration); registers 252-254 for K2-K5 (`logs/resusage_port_bin.txt`, 2 blocks/SM), call-frame stack 168-392 B.
2. K2 cutypen re-zeroing (11 arrays x 59 levels x 28 departure levels = 18,172 stores/column, 72 KB/column, 9 GB per call at
   1 km) was the largest single cost: C1 took K2 from 10.96 to 4.15 ms (1 km). Measured split after C1 (w5 profile 7766198):
   cuinin 2.12 ms, cutypen 2.07 ms.
3. Dry (non-convecting) columns paid the full downdraft/flux path: C2 took K4+K5 from 3.0 to 0.03 ms at 1 km. Wet columns
   convect, so K4/K5 are unchanged in the wet case (C6 compaction would not help there).
4. **Outside the call**: a host `__c_mset16_avx` of ~2.7 ms/step at 1 km between the last YSU kernel and the first cumulus
   kernel (CPU samples of the port v1 profiles 7765016/7765017, `analysis/after_ysu_1km.txt`: 4.1 samples/step, host window 10.55 ms vs 7.87 ms for cu=0) = the two
   dead 3-D automatic arrays of cumulus_driver (C7). After C7 the window is 7.15 ms (`analysis/after_ysu_1km_w8.txt`).
   C7 alone: -5.15 ms at 1 km (w3 vs w2), it also applies to cu=1/6 (not timed here).
5. The per-column K1 gathers (3.6 ms at 1 km) were latency bound; level-parallel K1b + K1 = 2.29 ms (C9). The level-parallel
   K6 is not faster than the per-column K6 (1.59 ms either way: each (column, level) thread reloads ~40 pool descriptors and
   pays the routine-seq call frame, `tmp/sass/k6_v6.sass`: 21 STL, 39 LDG in the kernel); kept as part of C9 since the
   pair is byte identical and C9 as a whole is -1.5 ms at 1 km (w5 vs w4).
6. Remaining cost over cu=0 at 1 km, traced (w8 7766899 vs cu=0 7766902, `analysis/cmp_1km_w8.txt`, `analysis/gaps_1km_w8.txt`):
   wall +14.2 ms = New Tiedtke kernels 8.98 + cumulus_driver tmppratec copy-in 0.87 (31 GPU faults/step on the heap
   automatic array; C8 removes it but measured only -0.25 ms) + RTHFTEN set_tend 0.48 + add_a2a +0.33 + phy_prep_part2 coupling
   kernels ~0.7 + calculate_phy_tend 0.24 + cumulus_driver_823 0.19 + GPU idle +1.0 (0.62 after the pratec copy-back) + small.
7. Async alone / batch size: nothing left (one batch per tile, 6-8 async launches, one wait), as in phase 27.

## Not done / rejected

* C3, C4, C8: byte identical, not measurably faster (table above); not in w8. Their scripts stay in `tools/` (apply_opt.py C3,
  apply_c4.py, apply_c8.py).
* C5 (per-column pool scalars to registers in cutypen/cuascn): moves values out of memory, which can change FMA contraction
  and must respect the phase 29 lost-store rule; K2 is now 4.2 ms at 1 km and 0.8 ms at 5 km dry, so the upside is limited.
* C6 (compaction of convecting columns): dry is handled by C2, wet has nothing to compact.
* Level-parallel cuinin (its 56 cuadjtqn calls are independent per level): the level-parallel K6 shows that per-(column,
  level) threads calling routine-seq code cost about as much as the per-column loop, so not attempted.

## Superseded first chain (port v1 base)

Variants v1-v6 were first built on NTK_port v1 b1f81639, which STATUS.md later marked wrong on moist/wet (NVHPC 25.9 lost store,
foe* by reference). They were byte identical to the v1 port outputs (`logs/old_base/cmp_v1..v4.txt`) and gave the same
increments; everything was rebuilt on port v2 as w1-w8 (`tools/orig_port2/` = the v2 sources, sha in `SHA256SUMS`). Their gate
outputs and binaries were deleted; logs kept in `logs/old_base/`.

## Files

`ANALYSIS.md` (phase 1, static); `OPT_physics_mmm.patch`, `OPT.patch` (vs NTK_port tree v2); `src/w1..w8/` (variant sources);
`tools/`: apply_opt.py (C1/C2/C3), apply_c4.py, apply_c7.py, apply_c8.py, apply_c9.py, build_w.sh, test_w.sh, mk_arms.sh,
cmp_gates_par.sh, cmp_w.sh, abmean.py, gaps.py, after_samples.py, prof.pbs + rank_nsys.sh, noah_prof.py, cmp_prof.py (phase 27
TK_prof), compile_ntk.sh / check_minfo.py / check_malloc.sh / check_sass.py (NTK_port); `bins/port2`, `bins/w1..w8`;
`gates/7766553`, `gates/7766554` (w8 outputs; the gate outputs of w1-w7 were deleted after comparison, job logs in `logs/gates/`); `runs/<job>/` (A/B and profile runs, nsys sqlite);
`analysis/` (profiles, comparisons, gaps, samples); `logs/` (jobs.txt, builds, gate logs, cmp_*, ab_table.txt, minfo, malloc,
scan, resusage).
