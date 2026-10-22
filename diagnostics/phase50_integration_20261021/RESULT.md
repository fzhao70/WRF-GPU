# Phase 50: combined build of phases 44 + 46-49 (branch phase50_integration) — whole-tree test (2026-10-21)

Tree `tracks/ALL/tree` = phase 44 COMBINED2 build tree + every tracked source file of `phase50_integration` that differs
(`tracks/ALL/overlay_files.txt`; includes the gpu-porting ACCQ/IDLE/T2 merges not in production 53327d25) + Noah-MP
carrier stage 15 (`sha256sum -c patches/noahmp_gpu_port/SHA256SUMS.txt`: 70/70 OK). Builds: `tracks/ALL/bin` (wrf.exe
57a2abe7, build 7896717; branch up to 217c958e1), `tracks/ALL/bin2` (+ spotting MPI-tag fix cdbc1b848, build 7898620),
`tracks/ALLH/bin/wrf_hydro.exe` (53e9f4d7, WRF_HYDRO build 7896851). Note: the build script's "Error 128 (ignored)"
from the gpu-porting Makefile `submodules` target was a false failure; the gate now ignores "(ignored)" lines.

| test | job | result |
|---|---|---|
| CONUS 6 km 1 h: production, WRF-Solar REF/refmp/swint1/aer2/icloud3/mp28/mp28+aer3, MYJ/MYNN/HAILCAST, repeat | 7896852 | 12/12 checksums = phase 46 T2/OPT results and COMBINED2 in the same job |
| 5 km gate, 10 production-physics arms (ocean, coast, glacier, Thompson, Noah, MYJ, MYNN, MYNN+MYJ) | 7898139 | 10/10 byte identical to COMBINED2 |
| 7-day ocean / coast | 7896856 / 7896857 | 43/43 and 29/29 files byte identical to COMBINED2's 7-day runs (runs/ocean7d_X2_ysu.7888668, coast7d_X2_ysu.7888669). The script's own reference (phase 19 / run 7690828) gives 0/43, 1/37, as it does for COMBINED2 and earlier installs: the reference predates the phase 38 device TH2 loop (only TH2 differs) |
| fire hill_simple: default 1/4 GPU, fire off, upwinding 0/4 (1/4 GPU), split 1, TG, repeat | 7896853 | 9/9 checksums = phase 47 OPT2 |
| LES em_les 129^2: sfs 0/1/2, sfs1+km3, 1/4 GPU | 7896854 | 16/16 pass (byte identical to phase 48 OPT; repeats) |
| hydro T1/T1w, quilting, lakes+GW, Noah LSM (25 arms) | 7896858-61 | all checksums = phase 49 OPT2 (reach routing and rt_option 2 excluded by decision) |
| rain case (fuel moisture) | 7896863 | = phase 47 OPT |
| spotting (bin2) | 7898621 | 1 GPU dev = host; 4 GPU dev r1 = r2 = host (a19a158439ac); same as phase 47 fix test |
