# Phase 49 OPT: hydro halo coalescing (FIX49) — build + A/B (2026-10-21)

OPT = PORT + FIX49 (notes/FIX49.md: grouped device-buffer halo exchange `MPP_LAND_COM_GRP_DEV`, GPU-aware MPI,
one pack/unpack kernel per exchange, 3 provably unneeded halos removed). Build 7891249: `bin/wrf_hydro.exe`
sha256 5f861c86... Test job 7891255 (`infra/test_opt_hydro.pbs`, runs/7891255) vs PORT job 7890182.

| arm | PORT md5 (wrfout / hydro) | OPT md5 | identical |
|---|---|---|---|
| T1 gpu (4 ranks) | 833877fc1642 / 72cc4b141e9c | 833877fc1642 / 72cc4b141e9c | yes |
| T1w gpu (4 ranks) | 1a1755c34f15 / 5d38bc314d3b | 1a1755c34f15 / 5d38bc314d3b | yes |
| T1w gpu_g1 (1 rank) | ea45d6535842 / 00c58ea03669 | ea45d6535842 / 00c58ea03669 | yes |
| OPT repeat (T1, T1w) | | | GATE PASS + HYDRO PASS |
| OPT gpu vs hhost (hydro host path) T1w | | | GATE PASS + HYDRO PASS |

Timing, 4 A100, mean / median s/step:

| arm | PORT | OPT | change |
|---|---:|---:|---:|
| T1 gpu | 0.1518 / 0.1217 | 0.1084 / 0.0779 | mean -28.6%, median -36.0% |
| T1w gpu | 0.1518 / 0.1218 | 0.1078 / 0.0773 | mean -29.0%, median -36.5% |
| T1w gpu, MPICH_GPU_IPC_THRESHOLD=1048576 | - | 0.1078 / 0.0774 | no effect after FIX49 (do not set) |
| T1w gpu_g1 (1 GPU) | 0.2082 / 0.1512 | 0.2086 / 0.1516 | none (no halos) |

OPT all-GPU vs upstream behaviour (both on host, PORT job 7890182: 0.5185 / 0.4875): 4.8x mean, 6.3x median.
