# Phase 36: analysis (grid) nudging grid_fdda = 1 on the GPU (2026-10-11)

Status: track ANA (binary e8374d75) tested; GPU vs CPU PASS (job 7793074). Nothing installed.

## Layout

| path | content |
|---|---|
| `tracks/ANA/tree/WRFV4.8.0/` | copy of `real_case_multires_derecho_build/build/WRFV4.8.0` (production b86d691f; all files sha256 identical, `logs/src_tree.sha256` = `logs/track_tree.sha256`) |
| `tracks/ANA/src/fdd_acc.F` | the inserted GPU code; originals `tracks/ANA/*.orig` |
| `infra/` | phase 33 scripts re-pointed here; `make_nml.sh FDDA=1` = analysis nudging (guv = gt = gq = 3e-4, PBL exclusion on, fgdt 0) |

## Change (2 files)

* `phys/module_fdda_psufddagd.F` (+333 lines, 0 removed): `fddagd_acc` and its kernels, called at the top of `fddagd`
  in the GPU build when `grid_sfdda = 0`. Same algorithm and arithmetic order; the host stack arrays `wpbl`, `wzfac`,
  `rho_air` become a module work array, an inline level factor (k only) and a scalar. All loops async(1).
  Surface nudging (`grid_sfdda >= 1`, `sfddagd`) and the CPU build keep the original code.
* `phys/module_fddagd_driver.F`: the wait after the device tendency zeroing only when the host `fddagd` runs
  (`grid_fdda = 1` with `grid_sfdda >= 1`).

## Results (EC-Earth3 2030 6 km, 1130 x 800 x 51, 8 A100, fixed dt 36 s; jobs in `logs/jobs.txt`)

| test | job | result |
|---|---|---|
| repeat, production b86d691f (host fddagd), 3 steps | 7793093 | bit identical |
| repeat, ANA e8374d75, 3 steps | 7793093 | bit identical |
| ANA vs production, 3 steps (all 286 variables incl. nudging tendencies) | 7793093 | byte identical |
| ANA vs production, 6 h | 7793093 | byte identical |
| FDDA off, 5 km set vs b86d691f + repeats | 7793076 | 6/6 GATE PASS |
| 6 h mean / median s/step | 7793093 | host fddagd 0.6347 / 0.5408; **ANA 0.3311 / 0.2400**; FDDA off 0.3357 / 0.2508 (7788308, other nodes) |

Analysis nudging on the GPU costs nothing measurable; on the host it cost +89%. (Job 7793075 failed before WRF
started: `make_nml.sh` had lost its execute bit after `sed -i`; rerun as 7793093.)

## GPU vs CPU (stock v4.8.0 ifort, 4 nodes x 128, job 7793074; same namelists)

First nudging step (frame 2): rel RMS(GPU-CPU) of RUNDGDTEN 4.6e-3; the tendency is the small analysis-minus-model
difference, so the ordinary GPU-CPU state difference (U 1.3e-5 rel after step 1) shows up relatively larger (as phase 33).

6 h nudging signal (on - off), GPU (ANA on, d2f854ed off 7788308) vs CPU (on 7793074, off 7787789):

| hour | rms sig U gpu / cpu | corr U / V / T / QV | rms(gpu_on-cpu_on) vs rms(gpu_off-cpu_off), U |
|---|---|---|---|
| 1 | 0.2771 / 0.2771 | 0.99996 / 0.99996 / 0.99998 / 0.99985 | 0.00167 vs 0.00164 |
| 3 | 0.9607 / 0.9607 | 0.99957 / 0.99968 / 0.99990 / 0.99950 | 0.0083 vs 0.0270 |
| 6 | 1.4476 / 1.4472 | 0.99711 / 0.99748 / 0.99936 / 0.99546 | 0.0241 vs 0.1073 |

Signal magnitudes agree within 0.03%; with analysis nudging the GPU and CPU runs stay 4x closer than without it
(both are pulled to the same analysis). CPU 512 cores: 0.672 s/step with analysis nudging, 0.665 without.
