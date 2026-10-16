# Production install 53327d25 (2026-10-16): quilt server writes io_form 2 output under `PNETCDF_QUILT`

| item | value |
|---|---|
| binary | wrf.exe `53327d2530352a46...`, real.exe `5ac857ec` (`real_case_multires_derecho_build/bin/SHA256SUMS`; build 7836548, clean build, 0 NVFORTRAN-S/F, 1225 accelerator regions, the same count as 08fc4a2a) |
| content | 08fc4a2a + the quilt-server io_form 2 fix (repo commit 6cbce9c0f, merged into `phase38_conus_followup` as 3e0f59419): `frame/module_quilt_outbuf_ops.F` (`write_outbuf_pnc`: new `CASE (IO_NETCDF)` assembles the patches into a domain array and writes it with `ext_ncd_write_field`; `CASE DEFAULT` is now `wrf_error_fatal` instead of dropping the record) and `frame/module_io_quilt_old.F` (`quilt_pnc` open: a non-PnetCDF io_form with more than one server per group is fatal) (`install/logs/quilt_ioform2.diff`: +64, -0) |
| provenance | Both production files equal `72fc8660f` (= `6cbce9c0f^`): `module_quilt_outbuf_ops.F` `fac75fa7`, `module_io_quilt_old.F` `ace0490d`. The repo-root versions (= 6cbce9c0f = HEAD, `a1afd51e` / `16885d4a`) were copied unchanged (`install/logs/provenance_check.txt`) |
| tree | `real_case_multires_derecho_build/build` = 08fc4a2a tree + the 2 files (before -> after sha256 in `real_case_multires_derecho_build/provenance/PHASE42_INSTALL.txt`); `install/logs/tree_post.sha256` differs from phase 41 `install/logs/tree_post.sha256` (same 9157 paths) only in those 2 sources plus build products (`.o`, `.mod`, `.a`, executables); 120 symlinks |
| kept | previous production in `real_case_multires_derecho_build/{bin,build}.08fc4a2a` (`diff -rq --no-dereference` against `{bin,build}` before the build: identical; `bin.08fc4a2a` `sha256sum -c` OK) |
| staging | 7 ocean arms held (HOLD_BINARY) during build 7836548; holds removed after the gates, then `stage_bins.sh`; by hand: 4 coastal, WUS 45 km and 9 km 30-day, WUS 45 km FDDA 30-day, EC-Earth3 6 km. 15 bin dirs on 53327d25 (sha256 checked, `install/logs/staged_15.txt`); each old bin kept as `bin.08fc4a2a` (`install/logs/keep_old_bins.txt`) |

## Gates, installed 53327d25: whole-file byte identity (`install/cmp_install_identity.txt`, job 7837182, 27/27 PASS)

References are the 08fc4a2a outputs of the phase 41 install (`diagnostics/phase41_periodic_diffmetrics_20261014/install/`).

| gate | job | result |
|---|---|---|
| 5 km 4 A100, 3 steps, io_form 2 unquilted: ocean, coastal, glacier, Thompson mp=8, Noah LSM sf=2 | 7836819 | 5/5 byte identical to 08fc4a2a (7825376); repeats 5/5 identical |
| WUS 45 km (sea-ice tile) and 9 km, 10 steps | 7836820 | 2/2 byte identical to 08fc4a2a (7825377); repeats 2/2 identical |
| 1 km 8 A100 quilted (io_form 11, 2 servers), 20 min: ocean / coastal | 7836821 | byte identical to 08fc4a2a (7825378 r1); md5set ocean 10454a000a81, coastal fa3c828dd933 = 08fc4a2a, both repeats |
| CONUS 6 km 8 A100 quilted, `grid_fdda = 1` 3 steps and 6 h, `grid_fdda = 2` 6 h | 7836822 | 3/3 byte identical to 08fc4a2a (7825379) |
| em_les periodic, 1 A100 and 4 A100 (2x2), order N base base N (base = `bin.08fc4a2a`) | 7836823 | byte identical to base in the same job and to 08fc4a2a of 7825380; repeats identical (md5set 45d3630d71ee / 8dc5bc507872, as in 7825380) |

## 7-day gates (`install/infra/ocean_7day.pbs`, `install/infra/coast_7day.pbs`)

| run | job | result |
|---|---|---|
| ocean 7-day | 7836824 | 0.08396 s/step (08fc4a2a 0.08365); vs A1 (`phase39.../runs/ocean7d_A1.7809571.desched1`): **43/43 byte identical**; vs 08fc4a2a (`phase41.../install/runs/ocean7d_N.7825381.desched1`): 43/43 (7836949) |
| coastal 7-day | 7836825 | 0.07187 s/step (08fc4a2a 0.07232); vs A1 (`coast7d_A1.7809572.desched1`): **37/37 byte identical**; vs 08fc4a2a (`coast7d_N.7825382.desched1`): 37/37 (7836949) |

## Functional test of the fix (`install/infra/ioform2.pbs`, A100, Cray MPICH, `PNETCDF_QUILT=1`)

5 km ocean case, 4 A100 (2x2), 120 s = 3 steps, history every 40 s into one file, `io_form_history = 2`.

| arm | job | binary | layout | result |
|---|---|---|---|---|
| old_q1 | 7836826 | 08fc4a2a | 4 compute + 1 I/O server | SUCCESS, wrfout 73,728 bytes, **Time = 0 records** |
| new_q1 / new_q1rep | 7836826 | 53327d25 | 4 compute + 1 I/O server | SUCCESS, wrfout 1,224,753,876 bytes, **4 records**, md5 80b3e0a7c78a (both) |
| new_u | 7836826 | 53327d25 | 4 compute, unquilted | 4 records, md5 80b3e0a7c78a: **quilted = unquilted, whole-file byte identical** |
| old_u | 7836826 | 08fc4a2a | 4 compute, unquilted | 4 records, md5 80b3e0a7c78a (unquilted path unchanged) |
| new_q2srvy | 7836887 | 53327d25 | 2 compute (1x2) + 2 servers in one group | stops at file open: `quilt_pnc: wrfout_d01_2020-07-15_00_00_00: io_form 2 needs nio_tasks_per_group = 1 (or io_form 11)`, no wrfout |
| old_q2srvy | 7836887 | 08fc4a2a | same | `quilt: bad tag` fatal, wrfout with 0 records |

`new_q2srv` (7836826, 2x1 + 2 servers) is not a valid layout: WRF aborts in the quilt setup (`MPI_Comm_size(MPI_COMM_NULL)`) before any file is opened, so it does not test the check; `new_q2srvy` replaces it.

Consequence for the arms: every staged arm writes history and restart as io_form 11, so nothing changes for them. The coastal
`namelist.input.verify` writes the auxhist11 verify stream as io_form 2: with 1 I/O server (5 km / 2.5 km coastal) a quilted
verify run now writes its records (before this fix it wrote 0 records, job 7690653, hence `NOQUILT=1` in the coastal run scripts); the coastal 1 km 8 A100 verify run quilted
(2 servers per group) now stops with the message above instead of writing empty files, so it still needs `NOQUILT=1`.

## Timing

| case | 08fc4a2a | 53327d25 |
|---|---:|---:|
| 1 km 8 A100 ocean, mean s/step (7825378 / 7836821) | 0.19406 / 0.19390 | 0.19409 / 0.19451 |
| 1 km 8 A100 coastal, mean s/step | 0.20133 / 0.20140 | 0.20179 / 0.20156 |
| CONUS 6 km 6 h `grid_fdda = 1` / `= 2`, mean s/step (7825379 / 7836822) | 0.2454 / 0.2626 | 0.2459 / 0.2626 |
| em_les periodic 30 min, 1 A100, wall s (7836823 base / N) | 46.3 / 46.4 | 47.4 / 46.5 |

The changed code runs only on I/O server ranks writing a non-PnetCDF io_form; compute-rank paths are unchanged.

## Files

- `install/infra/` (gate, gate_wus, ab, fdda_gpu + make_nml.sh, ocean_7day, coast_7day, cmp_identity, les_ab: copies of the phase 41 scripts with paths repointed and base = `bin.08fc4a2a`, noted in each header; ioform2 = new)
- `install/specs/`, `install/logs/` (provenance, diff, manifest, pbs logs, `jobs.txt`, staging), `install/gates/`, `install/runs/`, `install/fddaon/`, `install/ioform2/`
