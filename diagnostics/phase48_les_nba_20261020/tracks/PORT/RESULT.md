# Phase 48 PORT: first build + run test (2026-10-20)

Tree = phase 44 COMBINED2 + NBA port (`dyn_em/module_sfs_nba.F`, notes/NBA.md) + smag_km port
(`dyn_em/module_diffusion_em.F`, notes/SMAG3.md). Build 7889792: `bin/wrf.exe` sha256 9357433800c1...
Test job 7889838 (`infra/test1.pbs`, runs/7889838): em_les 129^2x40 (phase 41 case), dt 1 s, base = COMBINED2 75c6695f.

| check | result |
|---|---|
| sfs_opt=0, port vs base, 1 GPU and 4 GPU (10 s, every step) | byte identical (GATE PASS) |
| repeat identity, port, sfs0/sfs1/sfs2/sfs1+km3, 1 GPU and 4 GPU | 8/8 byte identical |
| port vs base, sfs1/sfs2: frame 1 (step 1, M=0 from rest) | identical |
| port vs base, sfs1: first nonzero M (frame 2) | m11 max 5.41e-6, max diff 4.5e-13 (~1 ULP of the field max); U 46 points, max 2.3e-10 |
| port vs base, sfs1+km3: frame 1 | U 401k points differ, max 3.0e-9 (rel 9e-7): smag_km `**0.33333333`/`**0.5` device libm/FMA |
| later frames | differences grow (U starts at rest; max rel 5e-3 of max|U| by 10 s); needs the 1-ULP THM control + per-call oracle |

Timing, 1 GPU, 300 s, mean s/step (after 3 steps):

| config | base (host NBA) | port | NBA/km3 cost base -> port |
|---|---:|---:|---|
| sfs0 | 0.02118 | 0.02144 | - |
| sfs1 | 0.09925 | 0.02191 | +78.1 ms -> +0.5 ms |
| sfs2 | 0.09957 | 0.02197 | +78.4 ms -> +0.5 ms |
| sfs1 + km_opt 3 | 0.12472 | 0.02054 | +103.5 ms -> -0.6 ms (noise) |

Open: per-call oracle (G1: hport / shared-libm no-FMA), 1-ULP THM control for growth, 400x400x100 timing,
install suite (27 arms + 7-day), user decision on GPU-vs-GPU gating.
