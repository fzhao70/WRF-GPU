# Choosing GPUs for a grid

How many GPUs a grid needs, by memory and by speed. Overview: [README.md](README.md). Step times and speed-ups:
[README_Performance.md](README_Performance.md). The measurements behind this page:
[README.GPU.md](README.GPU.md#gpu-sizing-measurements).

Count the grid columns (x × y; scale by levels / 60 for a grid that is not 60 levels) and pick the GPU count from
this table. A100 numbers are measured; V100 and H100 are *estimates*.

| grid | columns | A100 40 GB: fits on / recommended | V100 32 GB *estimate* | H100 80 GB *estimate* |
| --- | ---: | --- | --- | --- |
| 5 km, 250 × 250 × 60 | 62,000 | 1 / 2–4 | 1 / 4 | 1 / 1–2 |
| 2.5 km, 500 × 500 × 60 | 249,000 | 1 / 4 | 2 / 4 | 1 / 2 |
| 1 km, 1000 × 1000 × 60 | 998,000 | 4 / 8 (2 nodes) | 8 / 8–16 | 2 / 4 (1 node) |
| 1500 × 1200 × 50 | 1,500,000 | 6 / 8 (2 nodes) | 12 / 16 | 3 / 4 (1 node) |

Rules of thumb:
* **Memory:** about 16 GB + 0.075 GB per 1,000 columns per GPU, so at most ~250,000 columns on a 40 GB A100.
  Beyond that the run does not fail; it pages to host memory and becomes many times slower.
* **Speed:** 60,000–250,000 columns per A100 is the efficient range. With fewer than ~30,000 per GPU, adding
  GPUs helps little.

Measured memory and step times per GPU count, and the reasoning behind the V100/H100 estimates:
[README.GPU.md](README.GPU.md#gpu-sizing-measurements).

## With grid nudging (FDDA)

Grid nudging needs more GPU. With `grid_fdda = 2` each GPU also holds 18 more 3-D fields (10 analysis
fields `u/v/t/ph/q_ndg_old/new`, 5 nudging tendencies, 3 filter work arrays) plus the PBL weights, about
**0.006 GB per 1,000 columns per GPU** (60 levels) on top of the rule above, and every step is **6–7% slower**.
So on a 40 GB A100 the limit drops from about 250,000 to about **230,000 columns per GPU**:

| grid | columns | A100 40 GB without FDDA: fits on / recommended | with `grid_fdda = 2` *estimate* |
| --- | ---: | --- | --- |
| 5 km, 250 × 250 × 60 | 62,000 | 1 / 2–4 | 1 / 2–4 |
| 2.5 km, 500 × 500 × 60 | 249,000 | 1 / 4 | **2** / 4 |
| 1 km, 1000 × 1000 × 60 | 998,000 | 4 / 8 (2 nodes) | **5** / 8 (2 nodes) |
| 1500 × 1200 × 50 | 1,500,000 | 6 / 8 (2 nodes) | 6 / 8 (2 nodes) |

Measured (EC-Earth3 2030 CONUS, 1130 × 800 × 51 at 6 km, 8 A100, 113,000 columns per GPU): FDDA arrays 0.56 GB per
GPU, peak use 30.8 GiB (31,529 MiB) per GPU; step 0.356 s with FDDA vs 0.336 s without (6 h, mean; median +7.0%). The CPU reference
on 512 cores pays +17% for the same nudging.
