# Phase 32: 64-bit quilt output on the compute ranks (2026-10-09)

Status: INSTALLED 2026-10-10 as production d2f854ed (`INSTALL_d2f854ed.md`); track binary 58902cef.

## Problem

The WUS 9 km 30-day GPU run (production 6f31f38a, job 7777048) died at 2013-08-11_00 writing its first restart: a
compute rank SIGSEGV. The phase 21 64-bit quilt change (d14f72fa7, 677e8fecf) covered the I/O server only. Each compute
rank still buffered its part of a frame with 32-bit sizes:

* `frame/module_io_quilt_old.F`: `int_num_bytes_to_write`, `int_local_output_cursor`, the iosync `locsize` (INTEGER);
* `frame/pack_utils.c`: `INT_PACK_DATA ( ..., int *ninbytes, ..., int *cursor )`;
* the iosync send through `collect_on_comm` with an `int` count.

A 9 km restart is ~12.4 GB from 4 compute ranks (~3.1 GB per rank > 2^31 bytes). History frames of every arm and the
1 km case that tested phase 21 stay below 2 GB per rank. The next 32-bit ceiling was the per-field store on the server
(`pack_utils.c` `fld_bufsize`/`fld_curs`, Fortran `chunksize`/`sz`/`bigbufsize`): one field of all clients of a server
above 2 GB (~540 M grid points of a 4-byte 3-D field).

## Change (track `tracks/Q64C`, 5 files)

* `module_io_quilt_old.F`: client frame size, cursor and iosync count INTEGER(KIND=8); per-field byte counts on the
  server (`chunksize`, `sz`, `bigbufsize`) INTEGER(KIND=8), `MPI_INTEGER8` reduce, 64-bit wrappers for the per-field
  store; iosync and the server-group collect call the 64-bit `collect_on_comm8`.
* `collect_on_comm.c`: per-task counts gathered as 64-bit on every entry; each transfer split into messages of at most
  1 GiB (the receive loop mirrors the send loop; messages between two tasks with one tag arrive in order); new entry
  `collect_on_comm8` (64-bit count and capacity). The 1 GiB is a message size, not a limit: totals, offsets and
  per-task counts are 64-bit, bounded by memory.
* `pack_utils.c`: `INT_PACK_DATA` 64-bit byte count and cursor; per-field sizes `long long`; new `_C8` entries; the
  32-bit entries widen into the same cores (header-size callers unchanged).
* `module_quilt_outbuf_ops.F`: `add_to_bufsize_for_field8`, `store_piece_of_field8`, `retrieve_pieces_of_field8`.

Remaining limit: a single field's element count per compute patch and the grid index arithmetic are default INTEGER
(< 2^31 elements per field per rank).

Build trap: `frame/Makefile` has `pack_utils.o :` with no prerequisites, so an incremental build never recompiles
`pack_utils.c`; delete `frame/pack_utils.o` (a clean production build is not affected).

## Tests

| test | what |
|---|---|
| `infra/test_quilt64.c` | MPI unit test (2 ranks) of the track objects: INT_PACK_DATA beyond 2^31, chunked 64-bit collection of > 2^31 bytes, one > 2^31-byte field through store/retrieve |
| `infra/quilt_run.pbs` | WUS production layout (quilted): base vs track; 45 km and 9 km 6 h with a restart at 6 h; 9 km unquilted (oracle for the quilted restart); restart continuation vs continuous run |
| 1 km 8 A100 (2 I/O servers) | phase 31 `install/ab_hist.pbs`: byte identity and timing |

## Results (2026-10-09; track binary 58902cef, build 7777957; base = production 6f31f38a)

| test | job(s) | result |
|---|---|---|
| unit test, 2.5 GiB (> 2^31): INT_PACK_DATA at a cursor beyond 2^31; chunked `collect_on_comm8` (3 messages); one 2.5 GiB field through store/retrieve `_c8` | 7778953 | PASS, every byte checked (`logs/unit.pbs.log`) |
| WUS 9 km quilted, 6 h + restart at 6 h, base | 7777944 | crash reproduced: rank 2 SIGSEGV writing the restart (218 KB file) |
| same, track | 7778008 | 12,442,543,112-byte restart written (19.0 s); wrfout 00-06 h byte identical to base |
| track restart quilted vs track unquilted (compute ranks write PnetCDF directly) | 7778008 / 7778009 | wrfout 00-06 h and the 12.4 GB restart byte identical |
| WUS 45 km quilted, 6 h + restart, base vs track | 7777943 / 7778007 | wrfout 00-06 h and the 1.95 GB restart byte identical |
| restart continuation 06->07 h vs continuous 7 h (9 km, track) | 7779083 / 7778010 | all 281 wrfout variables bitwise identical; only global attribute START_DATE differs (`logs/cmp_rst_continuation_9km.txt`) |
| 1 km 8 A100, 2 quilt servers, history at 20 min, A C C A | 7778011 | 4/4 byte identical; mean s/step ocean 0.19953 -> 0.19942, coastal 0.20686 -> 0.20689 (no change) |

Found on the way (not caused by this change; base fails the same way, jobs 7779048 / 7779047): with `io_form_restart = 11`
and `nocolons = .false.`, a restart run opens `wrfrst_d01_<date>_06:00:00` and PnetCDF/MPI-IO fails ("Unknown error in
file operation"); the writer produced `wrfrst_d01_<date>_06_00_00`. With `nocolons = .true.` the restart is read and the
continuation is bitwise identical. The arm namelists need `nocolons = .true.` before a restart run.

6 h vs 7 h run, restart at 06:00 (`logs/cmp_rst_6h_vs_7h.txt`): LAI, SST and two alarm flags differ because at the
final time of the 6 h run the 06:00 `wrflowinp` input is not read before the restart is written; standard WRF end-of-run
behaviour, identical between base and track on 45 km.
