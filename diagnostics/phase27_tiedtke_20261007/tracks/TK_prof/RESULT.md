# TK_prof: where the residual Tiedtke cost goes (port binary aee0ff53) (2026-10-07)

nsys on rank 1, same binary, ocean case, arm namelist (adaptive dt), cu_physics=6 vs 0 (`prof.pbs`, `rank_nsys.sh`:
CUDA + OpenACC trace, CPU sampling, UM faults). Jobs 7756628/7756629 (5 km 4 A100), 7756633/7756634 (1 km 8 A100).
Tracing inflates times; untraced A/B residual: 5 km +13 ms, 1 km +46 ms (TK_port RESULT).
Tools: `tools/cmp_prof.py` (per-step diff), `tools/noah_prof.py` (branch interval, UM faults by host line).
Outputs: `analysis/cmp_{5km,1km}.txt`, `analysis/prof_*.txt`.

## Per step, cu=6 minus cu=0 (traced)

| | 5 km | 1 km |
|---|---:|---:|
| wall | +22.0 ms | +47.3 ms |
| Tiedtke kernels (K1 `cu_tiedtke_715`, K2 `_817`, small) | 3.4 ms | 18.0 ms (K1 14.6, K2 3.2; 4 batches of 32768 columns) |
| Tiedtke call interval not covered by its kernels (host) | 3.7 ms | 14.4 ms |
| rest of the step (outside the Tiedtke call) | ~15 ms | ~15 ms |
| cuStreamSynchronize calls | 420 -> 687 (+267) | 439 -> 727 (+288) |
| CPU UM faults | 52 -> 80 | 64 -> 173 |
| UM migration HtoD / DtoH | +7.1 / +7.1 MB | +36.3 / +36.2 MB |

## Causes

1. **Host loop `RQVFTEN = RQVFTEN/(c1*MUT+c2)`** (`dyn_em/module_big_step_utilities_em.F`, phy_prep_part2, the
   cumulus decoupling for GD/G3/GF/KF/MSKF/Tiedtke/NTiedtke; .f90 line 5492): top CPU-fault site (17/step 5 km,
   99/step 1 km). It drags RQVFTEN (one 3-D field, ~30 MB/rank at 1 km) to the host every step; Tiedtke then reads
   it as `qvften` and K1 faults it back (33 MB speculative-prefetch migration inside the Tiedtke interval at 1 km).
   Same follow-up KF-Eta found in phase 24. Fix: device loop (a division; byte identical expected).
2. **Phase 23 RK-stage batch (`t2_batch`) is off for cu_physics=6** (`dyn_em/solve_em.F:620-635` excludes
   GD/G3/GF/KF/MSKF/Tiedtke/NTiedtke): +267/+288 stream syncs per step. Not measured in isolation; phase 23 (T1-T4
   together) gave -8 ms at 5 km and -17 ms at 1 km, so this is the likely bulk of the "rest of the step". Enabling it
   needs the audit phase 23 did (no host statement on device data inside the batch); cause 1 is the known host
   statement on this path.
3. **Tiedtke kernels**: K1 (cuini/cubase/first ascent for all columns) 208 registers, K2 182, no stack/local memory
   (`cuobjdump -res-usage`) -> low occupancy; 14.6 ms at 1 km (125k columns). Batches of 32768 columns = 4 x 5
   synchronous launches and their syncs per step (29 syncs inside the call at 1 km).
4. Minor: `akpbl(i,j)=kpbl(i,j)` host loop in `module_cumulus_driver.F` (4 faults/step), `tmppratec` copies.

## Candidate fixes (byte identity expected for 1, 3b, 3c; 2 needs the phase 23 audit)

1. RQVFTEN loop -> `!$acc parallel loop collapse(3) async(1)` like its neighbours in phy_prep_part2.
2. Add TIEDTKESCHEME (and KFETA) to the t2_batch configuration after auditing the cumulus path.
3. Kernel: (a) register cap / split K1; (b) one batch per tile (125k slots = ~1.9 GB at 1 km) to drop 3/4 of the
   launches and syncs; (c) async launches with one wait; akpbl loop to the device.
