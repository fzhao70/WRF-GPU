# Phase 38: Thompson (mp_physics = 8) GPU kernel speed-up (2026-10-12)

Verdict: **track T14 passes every gate** (wrfout byte identical to production 54f923a7 in ocean WSM6 20 min,
ocean Thompson-dry 20 min, CONUS 2 h and CONUS 7 h; same-binary repeats identical). On 8 A100, untraced, the
CONUS 6 km ordinary step is **-10.6 %** over 7 h (0.21218 -> 0.18975 s) and the mean step **-7.5 %**. The Thompson
critical path (busiest rank, nsys) is **52.4 -> 35.1 ms per call (-33 %)**. Not installed, not committed.

All source edits are in `tracks/<T>/tree/WRFV4.8.0` (copies of `real_case_multires_derecho_build/build/WRFV4.8.0`,
sha256 of all 5639 source files equal to production before editing: `static/src_prod.sha256`,
`static/src_<T>_before.sha256`). Patches against production: `patches/<T>.patch`.

## Diagnosis (production 54f923a7)

Static (`static/resusage_prod.txt`, `static/nvd_*_prod.txt`; cuobjdump/nvdisasm with a private TMPDIR):

| check | result |
|---|---|
| device malloc/free (trap 1) | **none**: the kernel calls only CUDA math slow paths (`__cuda_sm3x_div_rn_ftz_f32_slowpath` 306 sites, pow, f64 div, sqrt) |
| registers | **254** per thread (kernel `mp_gt_driver_1866_gpu` and the inlined `mp_thompson_$39`, 852 KB of SASS) |
| local memory / spills (trap 2) | STACK 144 B, 114 LDL/STL (ABI callee saves at entry); no spill problem |
| occupancy | 254 regs x 128-thread blocks = 2 blocks = **8 warps per SM**; resident capacity 216 blocks = 27,648 columns |
| launch | `THOM_NSLOT_MAX` = 32768 columns per launch: CONUS rank ~113k columns = 4 launches (256, 256, 256, ~110 blocks); each 256-block launch is 1.19 waves |

From the traces (one thread per column), per-launch times show the kernel is bound by **per-thread latency**, not by
bandwidth or launch count: a wave of only 16 blocks of the lightest columns still takes ~4 ms (`runs/7803691/conus_T9`).
Clear columns run the full set-up path before `if (no_micro) return`: 90 process-rate arrays zeroed over all
levels, and for every subsaturated level below the melting level the wet-bulb refinement `compT_fr_The`, a
Newton solver of up to 100 iterations (each 2 x `rslf`, 2 x `theta_e` with pow/exp). Its result (`tw_twet`) and
the zeroed rates are read only by columns that pass the `no_micro` test. Cloudy columns add the heavy branches,
so warps that mix them run at the speed of the heaviest column, and the heaviest columns set the busiest rank.

## Changes in the final track T14 (`patches/T14.patch`, `phys/module_mp_thompson.F` + `phys/Makefile`)

| # | where (T14 tree) | change | why |
|---|---|---|---|
| C | module_mp_thompson.F 2472, 2707-2813, 2831 | `if (no_micro) return` moved ahead of the wet-bulb refinement; the 90-array rate-zeroing loop moved to just after it | dead work for no_micro columns. Checked: no statement between the old zeroing loop and the return reads any of the 90 arrays; outside `mp_thompson` they appear only in declarations/allocation; `tw_twet` is next read at line 3242 (cloudy path, after the return at 2709) |
| S | 651-653, 1813-1815, 1916-1957, 1966 | heavy-first column order: a 17-register kernel counts levels with qc/qi/qr/qs/qg > R1 per column (`thom_key`); a host stable counting sort (descending key, raster order inside a key) gives `thom_perm`; the main kernel maps thread ic to column `thom_perm(c0+ic-1)` | warps hold columns of similar cost and the heaviest columns start first. Each column's arithmetic is unchanged (slot = thread, columns independent). Deterministic. |
| W | 1809-1811 | `THOM_NSLOT_MAX` 32768 -> 69120 = one wave of resident threads at 96 registers (108 SMs x 5 blocks x 128) | with S, each launch is one full wave of similar-cost columns (CONUS rank: 2 launches, 540 + 340 blocks) |
| R | phys/Makefile 616-617 | `module_mp_thompson.o: FCOPTIM := ... $(GPU_TARGET),maxregcount:96 ...` | 96 registers = 20 warps per SM instead of 8 (latency hiding). SASS: same FFMA/DFMA/FMUL/FADD/MUFU counts as production (4106/781/2286/1558/570), LDL/STL 114 -> 197, no malloc |

No `!$acc` data clauses changed; trap 3 (store before by-ref call) not touched: no new by-reference calls. CUDA math unchanged.

## Tracks and builds (`infra/build.pbs`, copy of the conus_perf_attribution track recipe, develop queue, premium)

| track | content | build job | wrf.exe sha256 |
|---|---|---|---|
| T1 | cap 131072 (one launch) | 7803258 | 59aebdd1 |
| T2 | T1 + vector_length(32) | 7803265 | 1f3d5e32 |
| T3 | T2 + S | 7803302 | c9c64356 |
| T4/T5/T6/T7 | T3 + maxregcount 128/168/96/64 | 7803468/7803469/7803521/7803611 | ba5696bb/519ca811/19136cdb/4bed1eb3 |
| T8 | production + S | 7803637 | 2a2ff7e2 |
| T9 | S + W at 254 regs (27648) | 7803648 | f9e7a125 |
| T10 | production + C | 7804325 | 8bead040 |
| T11 | T9 + C | 7804326 | efe64395 |
| T12/T13/**T14**/T15/T16 | T11 + R at 168/128/**96**/80/64, W = 41472/55296/**69120**/82944/110592 | 7804327/7804512/**7804515**/7804713/7804731 | 62a1edd4/36bae78f/**98eb98eb**/c1c6a104/9ba61066 |

## Gates (`infra/ab.pbs` = job 7795554 recipe; 2 nodes, 8 A100, quilted; md5 of every wrfout file)

| case | jobs | md5 set (all arms, all repeats) | arms |
|---|---|---|---|
| ocean 1 km WSM6 20 min | 7803333, 7804559, 7804732 | 1 distinct: 2f854bc93700 | base, T1, T2, T3, T10, T12, T14 |
| ocean 1 km mp=8 (dry) 20 min | same | 1 distinct: afd5d31ff86f | base x6, T1-T3 x2, T10 x2, T12 x2, T14 x2 |
| CONUS 6 km 2 h (0, 1, 2 h) | same | 1 distinct: f2b053fee22b (= RESULT_FIX 7795554) | same |
| CONUS 6 km 7 h (0, 7 h) | same | 1 distinct: d3bb58e4f7a4 | same |

Byte identical, so no ULP oracle was needed. Every pass rc=0 with SUCCESS COMPLETE (no FAIL line in the job logs).

## Thompson kernel (nsys, fig15 recipe, unquilted, whole CONUS 2 h / ocean 20 min traced; `kernel_summary.txt`)

ms per call, call 1 excluded (first touch of the managed workspace); span includes the key kernel and host sort.

| arm | CONUS mean over ranks | CONUS busiest rank | ocean dry mean | ocean dry busiest |
|---|---:|---:|---:|---:|
| base (3 traces) | 35.4 / 35.5 / 35.4 | 52.8 / 52.8 / 52.4 | 19.2 / 19.1 / 19.1 | 19.3 |
| T1 one launch | 29.0 | 52.0 | 15.6 | 16.2 |
| T3 one launch + vl32 + S | 27.1 | 45.1 | 18.4 | 19.9 |
| T9 S + W(254 regs) | 32.0 / 31.9 | 43.7 / 43.3 | 16.7 / 16.7 | 17.1 |
| T10 C only | 33.9 | 52.2 | 14.4 | 14.6 |
| T12 C+S+W, 168 regs | 24.5 / 24.6 | 37.1 / 37.3 | 9.8 / 9.8 | 10.7 |
| **T14 C+S+W, 96 regs** | **20.8 / 20.8** | **35.1 / 35.3** | **7.6 / 7.5** | **8.0 / 7.9** |
| T15 80 regs / T16 64 regs | 21.4 / 20.4 | 37.1 / 36.2 | 7.9 / 8.7 | 8.3 / 9.2 |

Losers: vector_length(32) (T2) and the single 131072-column launch on cloudy CONUS (T1 busiest rank 52.0, untraced
7 h +1.3 %). Ordering overhead: key kernel ~0.5-0.7 ms + host sort/migration ~1.1 ms per call.

## Timing A/B (untraced, palindrome base T T base on one allocation; mean of 2 repeats; `runs/<job>/results.txt`)

| case | job | base ord. median | T14 ord. median | change | base mean step | T14 mean step | change |
|---|---|---:|---:|---:|---:|---:|---:|
| CONUS 7 h (649 steps) | 7804732 | 0.21218 | 0.18975 | **-10.6 %** | 0.28498 | 0.26349 | **-7.5 %** |
| CONUS 2 h | 7804732 | 0.20727 | 0.19002 | -8.3 % | 0.31986 | 0.30340 | -5.1 % |
| ocean Thompson dry | 7804732 | 0.19544 | 0.18407 | -5.8 % | 0.22676 | 0.21527 | -5.1 % |
| ocean WSM6 (control) | 7804732 | 0.17600 | 0.17541 | -0.3 % | 0.19954 | 0.19895 | -0.3 % |

Repeat spread of the ordinary median <= 0.0007 s (CONUS 2 h) and <= 0.0002 s elsewhere. T12 in job 7804559:
CONUS 7 h -9.7 % / -7.1 %; T10 alone: CONUS -0.1 % (7 h) / -0.2 % (2 h), ocean dry -2.5 %.

## Costs and caveats

- GPU memory (node 0 peak, nvidia-smi): CONUS 19.3 -> 21.2 GB of 40 GB; ocean dry 21.6 -> 21.1 GB.
- First Thompson call (workspace first touch): CONUS 343 -> 537 ms, once per run.
- W and R are tuned for A100 (108 SMs) at 96 registers. On another GPU the code stays correct; the wave size is
  then only a chunk size. The register cap lives in phys/Makefile and must go with the source on install.
- Not run: 7-day ocean (43/43) and coastal (37/37) gates; cases with aerosol- or hail-aware Thompson or
  radar reflectivity (those take the host path); WRF-Chem builds (C keeps the rainprod/evapprod zeroing in place).
- Possible next step: a device-side deterministic sort to remove the ~1.1 ms host sort per call.
- Traces in `runs/` take 59 GB (nsys-rep + sqlite).

## Recommendation

Install T14 (`patches/T14.patch`: phys/module_mp_thompson.F + phys/Makefile) through the usual build_a100.pbs
path after the 7-day ocean/coastal gates. If a GPU-independent change is preferred, C alone (T10) is
byte identical and gives -2.5 % on Thompson-dry steps but nothing on CONUS.
