# NTK_port status (for NTK_opt)

STATUS: v2 GATES PASS (2026-10-08 12:57) - use this binary

| item | value |
|---|---|
| binary | `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase28_ntiedtke_20261008/tracks/NTK_port/bin/wrf.exe` |
| sha256 | 08a12f8c61930f796b076683a823b3769bf3d0dfbe199140cc177f1da55c58f3 |
| build tree | `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase28_ntiedtke_20261008/tracks/NTK_port/tree/WRFV4.8.0` (build job 7765457; first build 7764086 for the other files) |
| changed files | phys/physics_mmm/cu_ntiedtke.F90, phys/module_cu_ntiedtke.F, phys/module_cumulus_driver.F, dyn_em/module_big_step_utilities_em.F, dyn_em/solve_em.F |
| dry gates (7765521 ocean, 7765522 coast vs NTK_base 7763481/7763482) | ntk_ocean, ntk_coast byte identical to base; repeats byte identical; tk_ocean, kf_ocean, cu=0 ocean, cu=0 coast byte identical to base |
| moist/wet (7765523, 7765524) | all 4 repeats byte identical; tk_wet_coast byte identical to base (`logs/cmp2/`) |
| SUPERSEDED | v1 b1f81639 (`bins/v1_b1f81639`): dry gates pass but WRONG on moist/wet (NVHPC 25.9 device bug: a second by-reference call foeewm(pt(jl,kk)) after pt(jl,kk) is updated returns the first call's value). v2 fix: the 5 foe* functions take `tt` by VALUE. Do not build on v1. |

Port structure: one column per GPU thread, 6 kernels per batch of whole rows (K1 prep + run part a; K2 cuinin+cutypen;
K3 cuascn; K4 downdrafts/closure; K5 cuflxn/cudtdqn/cududvn; K6 tail + post), all async(1), one wait(1);
NTK_NSLOT_MAX = 131072 slots (one batch per tile up to that); scheme pool 22.5 KB/column. Spec: `SPEC.md`.
NTK_opt warning: keep the VALUE dummies (or any other change that avoids by-reference foe* calls on updated elements).
