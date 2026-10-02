# radprof: where a steady radiation call goes, 1 km, 8 A100 (2 nodes), production 42fe1a2e (2026-10-02)

Job 7687896: 11 simulated minutes, 4x2, unquilted, nsys cuda,mpi,openacc on every rank (p1_n2), untraced control
(p2_n2c). Analyzer `analyze_rad.py` (radiation call = cluster of module_ra_* kernels; span = first to last).
Calls at t=0, 5, 10 min; call 1 is a first-touch outlier, calls 2-3 are steady and agree within 3%.

Untraced: radiation step 1.663 s, ordinary step 0.199 s -> **1.46 s added per call**. In the standard 20-min window
(3 calls / 147 steps) that is ~30 ms/step, 13% of the 0.2215 s dynfuse mean step.

## One steady call (rank 1, call 2; all 8 ranks within 1502-1585 ms span)

| part | ms / call | ms / step (x3/147) | note |
| --- | ---: | ---: | --- |
| SW kernels | 777 | 15.9 | 574 launches; 8 chunks of ~16k columns |
|   SW solver `rrtmg_sw_11648` (rsw_kg_col -> spcvmc_sw_gpt) | 471 | 9.6 | 123 launches (1024 col x 112 gpt), 166 regs, no spills |
|   SW data movement: zero-fill 11348/11364, copy 11424, transpose 11500 | 118 | 2.4 | no arithmetic |
|   SW optics/taumol/cldprmc/inatm/McICA/rest | 188 | 3.8 | |
| LW kernels | 512 | 10.4 | **6,500 launches**: 125 chunks of 1,000 columns (RRTMG_LW_COLMAX 1024) |
|   LW kernels launched with only 1,024 threads (inatm 13046, McICA seeds 2729, laytrop 13174, ...) | ~85 | 1.7 | 8 thread blocks on 108 SMs |
| GPU idle inside the span | 208 | 4.2 | LW 154 (10-50 us launch/sync gaps, 13,044 syncs/call), SW 59 |
|   of which one host-only gap after McICA SW `mcica_subcol_sw_1855` | 7-25 | 0.3 | no CUDA API call inside: host compute |
| after the call: halo waits for the slowest rank | ~110 | 2.2 | per-rank span spread up to 83 ms |

Solver data layout: threads map to consecutive columns; the `sg_` scratch is column-fastest (coalesced) but its
per-column inputs `sr_z*(lay,gpt,col)` and `sp_ztaug/sp_ztaur(lay,gpt,col)` are column-slowest (neighbour threads
54 KB apart). RAD4 (phase 19/20) made exactly these inputs column-first: solver 236.5 -> 172.3 ms/call (-27%),
registers 166 -> 80, but failed the 7-day gate (4/43) through the solver's compiled arithmetic (layout-only variant
B11L identical); see DEVELOPMENT_HISTORY 2026-09-30.

## Options (bit-identical unless stated), estimated at 1 km 2 nodes

| # | option | est. ms/call | est. ms/step | effort / risk |
| --- | --- | ---: | ---: | --- |
| 1 | LW chunk size RRTMG_LW_COLMAX 1024 -> 2048/4096/8192 (fewer launches/syncs, fuller 1,024-thread kernels) | -100..-220 | -2..-4.5 | parameter; memory headroom 14 GB (2 nodes), 6 GB (1 node). **Testing: radlw/** |
| 2 | remove SW zero-fill/copy/transpose round trips (write McICA output straight into the layout the solver reads) | -50..-90 | -1..-1.8 | low-medium; copies only, no arithmetic |
| 3 | rescue RAD4 column-first solver inputs: SASS-diff the FFMA sites per line vs B10, force the B10 rounding (cross-file helper, YSU method) | ~-127 | ~-2.6 | medium-high; 7-day gate mandatory |
| 4 | async LW/SW chunk loops (13k syncs/call) | -50..-100 after #1 | -1..-2 | medium; race risk, repeat identity |
| 5 | SW solver scratch traffic (~30 x 61 fp64 `sg_` round trips per (col,gpt)) | unknown | | high; needs ncu evidence first |
| 6 | post-radiation rank imbalance | ~-110 max | ~-2.2 max | hard (daylit/cloud load differs per rank) |
| - | not bit-identical, not proposed: fp32 RRTMG, lagged/overlapped radiation, radt or g-point reduction | | | |
