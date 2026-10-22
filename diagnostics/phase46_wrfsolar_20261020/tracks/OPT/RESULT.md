# Phase 46 OPT: FIX46A + FIX46B + FIX46C (VPK) — final A/B (2026-10-21)

OPT = PORT + FIX46A (phy_prep_part2 shallow-cu tendency loops on the GPU, `module_big_step_utilities_em.F`)
+ FIX46B (Noah LSM per-column host fallback for land-ice/irrigation columns instead of whole tile,
`module_sf_noahdrv.F`) + FIX46C VPK (Deng zeroing pruned to proven sets, routine kept out of line,
`module_shcu_deng.F`). Notes in notes/. Final build 7892922; A/B job 7892923 (CONUS 6 km, 8 A100, 1 h).
Isolation build OPTA = PORT + FIX46A (job 7891981).

Identity:

| arm | reference | OPT md5 | |
|---|---|---|---|
| production config | PORT 650588bce9c7 (job 7890280/7891288) | 650588bce9c7 | byte identical |
| refmp (MYNN edmf0/tkeadvect + Deng + Noah-MP + solar) | PORT 62a916487361 (7891288), OPTA same | 62a916487361 | byte identical to PORT |
| myjdeng (MYJ + Deng, icloud_bl 0) | OPTA 2b19cfc6db0e (7891981) | 2b19cfc6db0e | byte identical to OPTA (PORT arm not run with icloud_bl 0) |
| REF (full reference config, Noah LSM) | PORT 92e84ab899cf | e0a63d5096f3 | differs by design: FIX46B moves rank 4's 57k non-ice columns to device arithmetic |
| repeats (REF) | | | OPT r1 = r2, PORT r1 = r2 |

Rank 4 now prints `NOAH_PATH=DEVICE+UPSTREAM_COLUMNS n=53` (PORT: `UPSTREAM_FALLBACK`).
FIX46C first version (inlined Deng) was rejected: not byte identical (different FFMA fusion after libNVVM inlining)
and +21 ms; VPK keeps the call out of line and is byte identical (-1 to -2 ms).

Timing (1 h, s/step):

| arm | PORT mean / ord median | OPT mean / ord median | change |
|---|---:|---:|---:|
| REF (full WRF-Solar reference) | 0.62884 / 0.49972 (r2 0.62822 / 0.49794) | 0.39387 / 0.26032 (r2 0.39372 / 0.26077) | mean -37.4%, ordinary -47.9% |
| refmp | 0.53628 / 0.40468 (7891288) | 0.39928 / 0.26706 | ordinary -34% |
| production | 0.25092 / 0.16947 (7891288) | 0.25136 / 0.17011 | unchanged |

REF vs the original host-fallback base (11.89 s/step, 2 h, job 7889916): ~30x.
Per fix (ordinary median): FIX46A -137 ms (refmp, 7891981 vs 7891288), FIX46B -111 ms (Noah arm 0.3001 -> 0.1888,
7891288), FIX46C VPK -1 to -2 ms (7892377).
Remaining REF ordinary-step overhead vs production (0.170 -> 0.260): MYNN edmf0 +27 ms (p_mynn0 0.1972, 7890280);
Deng + solar options = refmp OPT 0.2671 - p_mynn0 0.1972 = +70 ms (solar alone +6 ms, 7890280); Noah LSM ~ -7 ms vs Noah-MP.
