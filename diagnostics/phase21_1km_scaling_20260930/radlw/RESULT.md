# radlw: RRTMG LW chunk size (RRTMG_LW_COLMAX) 1024 -> 2048 / 4096 / 8192, 2026-10-02

Source: copy of production tree (42fe1a2e); only the parameter in phys/module_ra_rrtmg_lw.F changes. Build 7688102
(C2048 6f440bfc, C4096 f1ae200a, C8192 291e8b70). Earlier sweeps (2026-09-13/18) were V100, 5 km or smaller, and
before the RLW2/3 g-point/layer LW restructuring; at 1 km 2 nodes LW ran 125 chunks / 6,500 launches per call (radprof).

## 1 km, 8 A100 (2 nodes, quilted), job 7688529: P C2048 C4096 C8192 C8192 C4096 C2048 P

| arm | mean step | vs P | radiation step | vs P | peak GPU MiB (gpu0/gpu1) | identity |
| --- | ---: | ---: | ---: | ---: | --- | --- |
| P (1024) | 0.22895 | - | 1.6587 | - | 26153 / 25657 | ref |
| C2048 | 0.22765 | -0.57% | 1.5950 | -64 ms (-3.8%) | 26409 / 25785 | 2/2 byte identical |
| **C4096** | **0.22716** | **-0.78%** | 1.5859 | **-73 ms (-4.4%)** | 26921 / 26425 | 2/2 |
| C8192 | 0.22767 | -0.56% | 1.5875 | -71 ms (-4.3%) | 27945 / 27321 | 2/2 |

Ordinary step unchanged (0.1986-0.1989).

## 1 node, 4 A100 (job 7688883; first attempt failed at launch: the memory wrapper lost its execute bit)

| case | arm | mean step | vs P (mean of p1,p5) | radiation step | peak GPU MiB (gpu0) | identity |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| 5 km | P | 0.07353 / 0.07373 | - | 0.2322 / 0.2327 | 16711 | ref |
| 5 km | C2048 / C4096 / C8192 | 0.07278 / 0.07356 / 0.07333 | -1.2% / -0.1% / -0.4% (noise floor at 5 km ~1%) | 0.2307 / 0.2330 / 0.2338 | 16967 / 17479 / 18375 | byte identical |
| 2.5 km | P | 0.14968 / 0.14937 | - | 0.7971 / 0.7965 | 20975 | ref |
| 2.5 km | C2048 / C4096 / C8192 | 0.14885 / 0.14851 / 0.14911 | -0.46% / -0.69% / -0.29% | 0.7834 / 0.7797 / 0.7822 | 21231 / 21871 / 22895 | byte identical |
| 1 km | P | 0.40941 / 0.40982 | - | 3.1246 / 3.1306 | 31613 | ref |
| 1 km | C2048 / C4096 / C8192 | 0.40727 / 0.40668 / 0.40676 | -0.57% / -0.72% / -0.70% | 2.9934 / 2.9675 / 2.9566 | 31873 / 32381 / 33353 | byte identical |

**Choice: 4096** (best at 1 km 2 nodes and 2.5 km, within 0.02% of best at 1 km 1 node; +0.8 GB per GPU).
