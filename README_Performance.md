# Performance: GPU vs CPU

Step times and speed-ups of the GPU port against CPU WRF. Overview: [README.md](README.md). How the numbers were
measured, job IDs, CPU timings and their history:
[README.GPU.md](README.GPU.md#measurement-setup-and-history-of-the-readme-numbers). Which GPU count fits a grid:
[README.md, "Choosing GPUs for a grid"](README.md#choosing-gpus-for-a-grid).

All numbers on this page were measured with the port on WRF v4.8.0 (release `wrf-gpu-v4.8.0.1`) against pristine CPU
WRF 4.8.0; they have not been re-measured on WRF v4.8.1.

## Controlled cases

Mean time per model step, radiation on, 20-minute window. A100 rows: GPU nodes
have 4 A100 40 GB each (Derecho); the CPU reference is pristine WRF 4.8.0 (ifort) on Derecho CPU nodes (128 cores each).
Two cases on the same grids: all ocean, and a half-land coastal case (Louisiana coast).

| grid | GPUs | compared with | ocean case: GPU step, speed-up | coastal case: GPU step, speed-up |
| --- | --- | --- | --- | --- |
| 5 km, 250 × 250 × 60 | 4 A100 (1 node) | 1 CPU node | 0.0613 s, **3.49x** | 0.0639 s, **3.36x** |
| 2.5 km, 500 × 500 × 60 | 4 A100 (1 node) | 2 CPU nodes | 0.1250 s, **3.46x** | 0.1293 s, **3.39x** |
| 1 km, 1000 × 1000 × 60 | 4 A100 (1 node) | 8 CPU nodes | 0.3563 s, 1.11x | 0.3694 s, 1.11x |
| 1 km, 1000 × 1000 × 60 | 8 A100 (2 nodes) | 8 CPU nodes | 0.1941 s, **2.04x** | 0.2016 s, **2.04x** |
| 2.5 km, 500 × 500 × 60 | 1 H100 80 GB (MedicineBow) | not measured | 0.2513 s | not run |
| 1 km, 1000 × 1000 × 60 | 4 H100 80 GB (1 node, MedicineBow) | not measured | 0.2671 s | 0.2761 s |
| 1 km, 1000 × 1000 × 60 | 16 A30 24 GB (2 nodes, MedicineBow) | not measured | 0.2462 s | 0.2576 s |

The H100 and A30 rows were measured on MedicineBow (UWyo ARCC) with idealized input and a fixed time step, not the
A100 setup, and have no CPU reference, so do not read the differences between GPU types as pure hardware differences.
Measurement setup, job IDs, CPU timings and the history of these numbers:
[README.GPU.md](README.GPU.md#measurement-setup-and-history-of-the-readme-numbers).

## Regional applications

Total of the WRF main-loop timers (history output and boundary reads included) over the
common simulated period; per node = speed-up x CPU nodes / GPU nodes. The CPU reference is pristine WRF 4.8.0 (ifort).

| case | period | GPU | compared with | GPU time | speed-up | per node | GPU binary |
| --- | --- | --- | --- | --- | --- | --- | --- |
| WUS 45 km, 300 × 240 × 60 | 30 days | 2 A100 | 1 CPU node | 2606 s | 1.88x | 3.8 | `c42f4a4e` |
| WUS 45 km with spectral nudging | 30 days | 2 A100 | 1 CPU node | 3520 s | 1.95x | 3.9 | `c42f4a4e` |
| WUS 9 km, 651 × 701 × 60 | 7 days | 4 A100 | 1 CPU node | 3076 s | 6.14x | 6.1 | `c42f4a4e` |
| CONUS 6 km, 1130 × 800 × 51 | 7 days | 8 A100 | 4 CPU nodes | 5298 s | **4.49x** | **9.0** | `80e3ce08` |
