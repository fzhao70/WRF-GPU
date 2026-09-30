# Phase 20 results (in progress, 2026-09-29)

Tracks in `tracks/<name>` (isolated copies of phase-19 OVH; `infra/make_track.sh`, `infra/build_tree.pbs`).
Edits prepared in `w3/src` against read-only baseline copies `w3/ovh` (Codex for the renames, verified by
`w3/check_w3.py` and an independent rename-normalised diff: only removed declarations, allocation blocks and
`data create` -> `data present`). The main working tree is not touched.

| track | adds (cumulative) | files |
| --- | --- | --- |
| B1 | horizontal_diffusion_s (8, SCR), cal_titau_12_21 (2) | module_diffusion_em.F |
| B2 | + advect_scalar_pd (8, SCR), advect_scalar / _u / _v / _w (fqy) | + module_advect_em.F |
| B3 | + rk_update_scalar(_pd) (tendency), advance_w (rhs3), curvature (vxgm) | + module_em.F, module_small_step_em.F, module_big_step_utilities_em.F |
| B4 | + solve_em moist_tend / moist_old (440 MB each) | + solve_em.F, tools/gen_defs.c (`#ifndef I1_PERSIST_<name>` around the registry-generated i1 `_tend`/`_old`; FULL build) |
| B5 | + calculate_n2, cal_deform_and_div, smag2d_km, compute_diff_metrics, relax_bdy_dry/_scalar; cal_titau_* share ct_ buffers; unused xkxavg/rravg deleted from hdiff u/v/w_2 | module_diffusion_em.F, + module_bc_em.F |
| B7 | + horizontal_diffusion_u_2/_v_2/_w_2 share one set of six persistent buffers (hd2_) | module_diffusion_em.F |
| B8 | + pbl_driver (7), shallowcu_driver (3), surface_driver (2) 3-D ims:ime locals | + phys/module_{pbl,shallowcu,surface}_driver.F |
| B6 | + WSM6: balanced j-chunks, fixed ncolc columns per call (last chunk padded with copies of its last real column, never unpacked), mp_wsm6_run's ten (its:ite,kts:kte,3) arrays persistent | + phys/module_mp_wsm6.F, phys/physics_mmm/mp_wsm6.F90 (submodule: needs a root patch for production) |

## W1b per-array census (job 7646818; OVH, 1 km, threshold unset, rank 0)
`measure/alloc/analyze_w1b.py` (nsys `--cuda-memory-usage=true`; each inner cuMemFree carries the release event,
its enclosing outer cuMemFree the call stack). 227.1 allocations/step, all matched. solve_em = 1.9/step x 440.40 MB
(moist_tend, moist_old). radiation_driver 1.5 GB/step (804 + 9.6 x 63 + 75 + 62 MB) but only 0.6 ms/step free time.
Summary: `measure/alloc/runs/w1b_1km_unset.7646818.desched1/w1b_summary.txt`.

## Allocation count per batch (1 km, threshold unset, rank 0, steady steps; nsys)

| | OVH | B1 | B2 | B3 | B4 | B5 | B6 | B7 | B8 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| cuMemAllocManaged / step | 227.1 | 240.1 | 168.1 | 131.1 | 137.1 | 123.1 | 42.2 | 24.2 | 12.5 |
| of which mp_wsm6_run | 0 | 73 | 73 | 73 | 80 | 80 | 0 | 0 | 0 |
| nsys step (last 20, s) | 2.92 | 2.44 | 1.94 | 1.36 | 1.17 | 0.98 | 0.69 | 0.47 | 0.42 |

B8 remainder = radiation_driver only (1 x 804 MB ozflg-sized, 9.6 x 63 MB, 75 MB, 62 MB; 0.5 ms/step of free time),
left to the pool per the plan.

B5 remainder: WSM6 80 (70 x 23.7 MB + 10 x 10.6 MB), radiation 12.5 (cheap free), hdiff u/v/w_2 18 (2 of their 6
data-create arrays per call; the unused xkxavg/rravg were NOT the allocating ones), pbl 6.7, shallowcu 3, surface 2.9.

Removing the large dynamics arrays makes the pool fail on WSM6's small per-call arrays (the plan's "moves the
failure" effect). B3 remainder: WSM6 73, radiation 12.5, horizontal_diffusion_u/v/w_2 18, pbl 7, calculate_n2 3,
cal_deform_and_div 3, shallowcu 3, solve_em 2, cal_titau_13_31/_23_32 4, surface 1.9, relax_bdy 2, smag2d_km 1,
compute_diff_metrics 1.

## 5 km (job 7646976, 40 min, palindrome)
B1/B2/B3 byte identical to OVH, controls identical. Mean step +0.3/+1.0/+1.1% (inside noise); ordinary +0.2/+1.2/+1.2%
(B2/B3 2.5x the floor). Peak GPU memory 16,967 -> 17,095 MiB.

## 1 km (job 7647781, 20 min, palindrome)

| arm | mean step | ordinary | radiation | peak MiB |
| --- | ---: | ---: | ---: | ---: |
| OVH, threshold 100 | 0.6327 | 0.5766 | 3.327 | 31,355 |
| B3, threshold 100 | 0.6365 (+0.59%, 1.4x floor) | 0.5792 (+0.44%, noise) | 3.388 (+1.8%) | 32,053 |
| B3, threshold unset | 1.3697 | 1.3113 | 4.174 | 31,507 |
| OVH, threshold unset | 2.9633 | 2.9633 | - | 30,199 |

All arms byte identical to OVH; all controls identical. B3 halves the threshold-unset penalty (2.96 -> 1.37 s) but
acceptance 1/2 are not met yet.

## Why phase-19 WSMS was +60% at 1 km (job 7647789, WSMS, threshold 100, nsys)
Allocations identical to OVH (3.9/step), step 1.12 vs 0.62 s: every WSM6 kernel launches 499x per step. The WSMS
"largest divisor of the row count" rule meets 499 rows on rank 0 (prime) and makes 499 one-row chunks. Not an
allocation effect. B6 uses balanced chunks + padding instead.

## 5 km B4/B5 (job 7648404)
Byte identical to OVH, controls identical. Mean step +1.3% / +1.2% (0.8x the floor, inside noise); peak 17,095 MiB.

## 1 km B5/B6 (job 7648765) and B7/B8 (job 7649394), palindrome, 20 min

| arm | mean step | vs OVH@100 | peak MiB |
| --- | ---: | ---: | ---: |
| OVH, threshold 100 | 0.6342 | - | 31,355 |
| B5 / B6, threshold 100 | 0.6976 / 0.6927 | +10.3% / +9.6% | 32,077 / 31,541 |
| B5 / B6, threshold unset | 0.9853 / 0.6947 | | 31,247 / 31,067 |
| B7, threshold 100 / unset | 0.4712 / 0.4737 | -25.7% / -25.3% | 31,811 / 31,419 |
| **B8, threshold 100 / unset** | **0.4285 / 0.4328** | **-32.4% / -31.7%** | **32,043 / 31,787** |
| OVH, threshold unset | 2.9592 | +367% | 30,193 |

All arms byte identical to OVH, all controls identical (both jobs). B8 is threshold-independent to +1.0% (2.7x the floor)
and 32% faster than production at 1 km; peak 32,043 MiB = 78.2% (limit 34,800). The B5/B6 +10% at threshold 100
disappears with B7 (not diagnosed further).

## 5 km (job 7649969) and 2.5 km (job 7649970), OVH vs B8, threshold 100 and unset, 40 min palindrome
All B8 arms byte identical to OVH (cmp of every wrfout), all controls identical.

| case | arm | mean step | vs OVH@100 | ordinary | radiation | peak MiB |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 5 km | OVH @100 / unset | 0.07938 / 0.07928 | - / -0.1% | 0.05723 | 0.23765 | 16,967 |
| 5 km | B8 @100 / unset | 0.08030 / 0.08023 | +1.2% (1.1x floor) / +1.1% | 0.05787 (+1.1%, 0.9x) | 0.24050 (+1.2%) | 17,223 |
| 2.5 km | OVH @100 / unset | 0.16079 / 0.16433 | - / +2.2% | 0.11998 | 0.80205 | 22,379 / 21,483 |
| 2.5 km | B8 @100 / unset | 0.16652 / 0.16745 | **+3.6% (3.2x floor)** / +4.1% | 0.12041 (+0.4%) | **0.89107 (+11.1%)** | **26,731** / 21,593 |

Acceptance 3 FAILS at 2.5 km: the radiation step is +11% and the threshold-100 peak rises 4.3 GB (pool high-water).
The only remaining pool user is radiation_driver's per-call arrays -> B9 makes them persistent.

## B9 (= B8 + radiation_driver's 13 per-call arrays persistent)
* 1 km census, threshold unset (job 7650160): **0 cuMemAllocManaged per steady step** (acceptance 1).
* 1 km A/B (job 7650159): B9 0.4240 @100 (-33.1%), 0.4274 unset (-32.5%; unset vs 100 inside the floor = acceptance 2);
  B8 0.4286 / 0.4324. Peak B9 31,857 MiB (77.8%). All byte identical to OVH.
* 5 km A/B (job 7650158): B8 +1.4%, B9 +1.1% (1.5x floor) @100; B9 unset +0.9%. Byte identical.
* 2.5 km A/B (job 7650157): B9 @100 +4.7% (radiation +11.6%, ordinary +1.7%), B9 unset +2.9% vs OVH@100
  (+0.5% vs OVH unset). Byte identical.
* B8 5 km 7-day (job 7649965): **43/43 wrfout byte identical to the COMB2 7-day run** (acceptance 4 for B8).

## Why threshold 100 hurts the B tracks at 2.5 km (jobs 7650307/08, nsys, 20 min, --cuda-memory-usage)
The NVHPC pool grows in 730 MB slabs and never returns them at threshold 100. OVH stops growing after the first
radiation call; B8 takes one more 730 MB slab at EVERY radiation LW call (after ozn_p_int, before rrtmg_lwrad), whose
fresh pages are then first-touched (mcica LW generate_stochastic_clouds 0.83 -> 2.56 ms/step, WSM6 +2.1 ms/step).
GPU0 memory.used over the 40-min A/B: OVH flat 20.3-20.6 GB; B8 21.2 -> 24.9 GB and B9 20.6 -> 24.5 GB, still rising;
with the threshold unset B9 is flat at ~19.9 GB. With the per-call arrays persistent, threshold 100 is no longer
needed and is harmful (unbounded pool growth at 2.5 km).

## B10 (= B9 + rrtmg_lwrad's five McICA LW arrays cldfmcl/clwpmcl/ciwpmcl/cswpmcl/taucmcl persistent, 5 x 41.3 MB)
Cause found first (jobs 7651245/46: 2.5 km, threshold unset, nsys): B9 still makes 0.3 real allocations/step at 2.5 km,
one 41.3 MB array in rrtmg_lwrad per radiation call; mcica_subcol_gen_lw generate_stochastic_clouds runs 0.85 ms/step
on OVH@100 (warm pool pages) vs 2.57 (B9 unset) / 2.60 (OVH unset) — first-touch of that fresh array.
* 5 km A/B (job 7651336): B10 0.07929 @100 (+0.08%, inside the floor), B10 unset 0.07907 (-0.2%); radiation step -1.7%;
  peak 17,095 MiB. Byte identical to OVH, controls identical.
* 2.5 km (7651335) and 1 km (7651337) A/Bs VOID: /glade/derecho/scratch/fzhao quota full (30.00/30.00 TiB,
  "Disk quota exceeded") mid-job. Rerun after cleanup (user-approved deletion of phase-20 A/B wrfout copies).
* 2.5 km A/B rerun (job 7654755): B10 0.16190 @100 (+0.7%, 1.9x floor), unset 0.16285 (+1.3%); radiation step 0.802
  (= OVH 0.802; B9 was 0.895); ordinary +1.0% @100 / +1.7% unset (B8 was +0.3%). GPU memory flat (20.5-21.0 GB;
  no pool growth). Byte identical to OVH, controls identical.
  Remaining 2.5 km cost: dynamics kernels (e.g. horizontal_pressure_gradient 2.52 -> 2.76 ms/step) are slower in every
  arm except OVH@100 (also OVH unset), i.e. a memory-placement effect of the pool at threshold 100, not extra work.
* 1 km A/B rerun (job 7654756): B10 0.4239 @100 (-33.5%), unset 0.4265 (-33.1%; unset vs 100 inside the floor);
  B9 0.4238 / 0.4274; OVH 0.6371; peak B10 31,997 MiB (78.1%, limit 34,800). Byte identical, controls identical.
* B10 5 km 7-day (job 7654987): **43/43 wrfout byte identical to the COMB2 7-day run** (acceptance 4). Wall 1414 s.

## Status vs the plan's acceptance (B10 = candidate)
1. ~0 real allocations/step at 1 km, threshold unset: MET (B9/B10 census 0.0/step; 2.5 km 0 after B10's McICA arrays).
2. Threshold-independent at 1 km and faster than OVH@100: MET (0.4239 vs 0.4265 unset, inside the floor; -33%).
3. No regression at 5 / 2.5 km: 5 km MET (+0.1% / -0.2%); 2.5 km NOT fully met: +0.7% @100 (1.9x floor), +1.3% unset.
4. Byte identical at 5/2.5/1 km, repeat identity, 7-day identity: MET.
5. 1 km peak <= 34,800 MiB: MET (31,997 MiB @100, 78.1%).
W5 (production, threshold removal) and W6 (RAD4 retry) are user decisions; nothing installed, main tree untouched.
Production note: phys/physics_mmm/mp_wsm6.F90 is in the physics_mmm submodule (carry as a root patch); tools/gen_defs.c
change requires a FULL build (registry regeneration).

## Threshold 100 with B10 (correction)
B10 at threshold 100 does NOT show the pool growth seen with B8/B9 (their fresh McICA LW array per radiation call was
the trigger): at 2.5 km GPU memory plateaus like OVH (GPU1 21.2 -> 22.8 GB, then flat for the rest of the run).
B10@100 is also slightly faster than B10 unset (1 km -33.5% vs -33.1%, 2.5 km +0.7% vs +1.3%). Recommended
configuration: B10 (or B11) with NVCOMPILER_ACC_POOL_THRESHOLD=100 kept; the build no longer depends on it.

## W6: B11 = B10 + phase-19 RAD4 (column-first SW solver inputs, phys/module_ra_rrtmg_sw.F only), threshold 100
Jobs 7655974 (2.5 km), 7655975 (5 km), 7655976 (1 km); arms OVH, B10, B11; palindrome.

| case | OVH mean | B10 | B11 | B11 radiation step vs OVH | B11 peak MiB |
| --- | ---: | ---: | ---: | ---: | ---: |
| 5 km | 0.07935 | +0.2% | +0.4% (inside floor) | -2.4% | 17,351 |
| 2.5 km | 0.16078 | +0.8% | **+0.25% (inside floor)** | -1.6% | 23,019 |
| 1 km | 0.6318 | -33.0% | **-33.2%** | -7.1% | 32,255 (78.7%) |

All B10/B11 arms byte identical to OVH; all controls identical. On B10 the RAD4 2.5 km regression (+4.4% on OVH,
phase 19) is gone; B11 is inside the noise at 5 and 2.5 km and slightly faster than B10 at 1 km (radiation -1.7%).

## B11 7-day gate FAILED (job 7657419)
5 km 7-day on tracks/B11: **4/43 wrfout byte identical** to the COMB2 7-day run (B10: 43/43). Files through
2020-07-15_12 are identical; the first differing file is 2020-07-15_16. There 53 of 279 variables differ, led by SW
fields including clear-sky ones (SWUPTC/SWDNBC max 0.29 / 1.69 W m-2 at ~2% of columns) plus W, P, QVAPOR (spread):
the RAD4 SW path computes a different result for some columns at a radiation call between 12 and 16 h that the
40-min A/Bs never reach. The production build 7657477 (B11 sources, HEAD 0a21299ed) was killed before staging;
production stays 21d319b2 in all arms; bin/build.ok restored from bin.21d319b2.

## Production install (2026-09-30): B10
* Commits: 0a21299ed (B11 sources), 6f67c2257 (RAD4 backed out -> B10). Production tree refreshed from HEAD 6f67c2257
  (`refresh_sources.sh`, now also refreshing tools/*.c), submodule files applied (noahmp stages 01-06, bl_ysu.F90 from
  build.21d319b2; physics_mmm/mp_wsm6.F90 from patches/phase20_whole_fix/mp_wsm6_physics_mmm.patch); 1 of 995 sources
  differs from tracks/B10 (frame/module_dm.F, generated). Build job 7657663: wrf.exe **65f32017**, staged in all 7 arms.
  Previous production kept in real_case_multires_derecho_build/{bin,build}.21d319b2.
* Production vs tracks/B10, 5 km palindrome (job 7657665): byte identical, controls identical; mean 0.07979 vs 0.07945 s.
* README table (phase 20 column, commit 441e3873d): 5 km 0.07951, 2.5 km 0.16211, 1 km 0.4233 s (A/Bs 7655975/74/76);
  1 km 8 A100 0.27958 s (job 7657664, arm run_a100.pbs; phase 19 0.32550 s) = 1.42x faster than 8 CPU nodes.

## RAD4 debug (in progress)
* B11 is deterministic (two runs identical) and diverges from B10 along the 7-day trajectory (hourly history, 4 frames per
  file: adaptive dt aligns to history times, so other output settings follow another trajectory where B11 == B10).
* First difference (instrumented tracks B10D/B11D, per-call bit hashes): rank 1, radiation call #213, step 1697
  (~18:51 UTC day 1), RTHRATENSW only (GSW identical), a single column (i=138, j=15; coszr 0.90, cloudy), 20 levels,
  relative 2e-5; it reaches GSW one call later and the other ranks through halos.
* Ruled out: async race (the staging kernel and solver are synchronous), slot/band mapping mismatch, stale inputs,
  out-of-range layer index (all sg_cf_ reads in ikl = 1..klev, klev = nlayers). Expressions are unchanged.
* B11L (B10 + RAD4 pool arrays and staging kernel, solver unchanged; job 7662272): **byte identical to B10** along the
  same trajectory (5/5 files). Memory layout is NOT the cause (no latent out-of-bounds read in B10); the divergence
  comes from RAD4's solver reading the same values from the column-first sg_cf_ arrays, i.e. different compiled code
  (FMA contraction / evaluation order) for unchanged Fortran expressions.
* Size of the first difference (2e-5 relative, one column, one call) is far above rounding noise: the working
  explanation is a last-bit difference flipping a threshold branch in one layer (`ze1 .le. od_lo`, `cldfmc > repclc`),
  the same class as the phase-18 YSU FMA case. Not pinned to an instruction (would need the SASS of spcvmc_sw_gpt in
  both builds). RAD4's gain on B10 is 0.1-0.6%, so it stays out of production.
