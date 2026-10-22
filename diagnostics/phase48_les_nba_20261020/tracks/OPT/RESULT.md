# Phase 48 OPT: FIX48 rev 4 (NBA halve/kde-zero kernels removed, smnsmn 4->2 kernels, 3 waits removed) (2026-10-21)

Build 7893448 (`bin/wrf.exe`); identity job 7893449 (`infra/test_opt.pbs`, runs/7893449, base = PORT 93574338);
timing job 7893450 (`infra/time400_opt.pbs`, tracks/OPT/runs/7893450, 400x400x100, 4 A100 2x2, 300 steps, ABBA).

History: v1 (project+M fusion) -2.0 ms but not byte identical (FMA pairing; job 7891175); rev 2/3 17x slower and
racy (generator wrote whole-array statements instead of per-point stores; jobs 7891304, 7892621); rev 4 keeps
candidates 1, 3 (partly), 5, drops 2 (project+M fusion cannot be byte identical); 10 NBA kernels/step vs 18.

Identity (em_les 129^2, 10 s, history every step): sfs0/sfs1/sfs2/sfs1+km3 on 1 GPU and 4 GPU: OPT vs PORT
byte identical (8/8), OPT repeats byte identical (8/8).

Timing 400x400x100, mean s/step:

| config | PORT (a / b) | OPT (a / b) | change |
|---|---:|---:|---:|
| sfs0 | 0.07760 | 0.07771 | - |
| sfs1 | 0.08096 / 0.08102 | 0.08011 / 0.08008 | -0.90 ms (-1.1%) |
| sfs2 | 0.08084 / 0.08096 | 0.08026 / 0.08026 | -0.64 ms (-0.8%) |

NBA cost over sfs0: sfs1 3.4 -> 2.4 ms, sfs2 3.3 -> 2.6 ms. Remaining LES cost is halo exchange (see
tracks/PORT/profile/PROFILE.md candidate 7: 1380 halo pack/unpack launches per step), not NBA.
