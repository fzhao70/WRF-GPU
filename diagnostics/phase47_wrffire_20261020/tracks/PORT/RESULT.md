# Phase 47 PORT: first build + run test (2026-10-20)

Tree = phase 44 COMBINED2 + SFIRE port (`phys/module_fr_fire_*.F`, notes/FIRE.md). Build 7889933 (`bin/wrf.exe`).
Test job 7889936 (`infra/test1.pbs`, runs/7889936): em_fire hill_simple (103x103x51, dx 50 m, sr 4 -> fire grid
412x412, dt 0.5 s, fire_print_msg 0, wrfinput from pristine CPU ideal.exe `case_hill/`), 10 min, history every 60 s.
Base = COMBINED2 75c6695f (SFIRE on host).

| check | result |
|---|---|
| ifire=0, port vs base (1 GPU) | byte identical (GATE PASS) |
| repeat identity, ifire=2, 1 GPU and 4 GPU | byte identical (2/2) |
| port vs base, frames 1-4 min (before heat release) | atmosphere byte identical; only fire-grid winds UF/VF (<=4 ULP; one point 16 ULP at 4 min), UAH/VAH (<=2 ULP), LFN (<=4 ULP, <=325 points) differ: device log/pow in interpolate_atm2fire / ros |
| port vs base, from 5 min (fire heat flux active) | atmosphere diverges (U/V/W/T at all points; growth from the coupled heat release) |
| burned area / sum GRNHFX per minute, base vs port, 1 and 4 GPU | identical to 4 significant digits at every frame (e.g. 10 min: 5.584e4 m2 / 1.281e5) |
| fire_smoke (tracer_opt 3) | 0 in base and port (upstream; see plan section 9 smoke bug) |

Timing (mean s/step after 3 steps):

| arm | base | port |
|---|---:|---:|
| 1 GPU fire off | 0.16894 | 0.16903 |
| 1 GPU fire on | 0.27029 | 0.16987 |
| 4 GPU fire on | 0.13845 | 0.10191 |

Fire cost on 1 GPU: +101.4 ms -> +0.8 ms per step. The fire-off step itself (0.169 s for 103x103x51) is slow:
the ideal case's atmosphere has host fallbacks (plan risk 3), to be attributed separately.

Open: per-call oracle (shared libm, no FMA), host 1-ULP THM ensemble envelope (G3), hill_big timing, rain case
(fuel moisture), host-path coverage (fire_print_msg=1, fire_upwinding=4), user decision on GPU-vs-GPU gating.
