# FIX49 (2026-10-20): coalesced, device-resident WRF-Hydro halo exchange (PROFILE candidates 1, 2, 3, 7)

Tree: `tracks/OPT/tree/WRFV4.8.0` (copy of PORT). Patch: `notes/FIX49.patch` (diff -u vs the PORT tree copy).
Nothing built, run or submitted. Host path (`HYDRO_GPU_FORCE_HOST=1`, host MPP_LAND_COM_* routines) untouched.

## Files changed
| file | change |
|---|---|
| `hydro/MPP/mpp_land.F90` | per-array LR/UB `_DEV` drivers, their 20 pack/unpack kernels and the managed `hdv_*` buffers replaced by `MPP_LAND_COM_GRP_DEV` + one generic kernel `hdvg_k`; device buffers `hdvb_*`; `MPP_LAND_COM_REAL_DEV/_REAL8_DEV/_INTEGER_DEV` kept as one-array wrappers; placeholders `hdv_nil4/8/i` (allocated in `hydro_gpu_enabled()`) |
| `hydro/Routing/Noah_distr_routing.F90` | `disaggregateDomain_dev`: 4 + 3*NSOIL halo calls -> 1 group (LKSATRT, NEXPRT dropped, cand. 7) |
| `hydro/Routing/Noah_distr_routing_subsurface.F90` | `subsurfaceRouting_dev`: 3 calls -> 1 group (CWATAVAIL dropped, cand. 7); NSOIL smcrt calls -> 1 group; `ROUTE_SUBSURFACE1_dev`: 2 sum + 2 copy calls -> 2 groups |
| `hydro/Routing/Noah_distr_routing_overland.F90` | `ROUTE_OVERLAND1_dev`: DH_tmp+QBDRY_tmp (sum) -> 1 group; DH (real*8) + QBDRY (real) -> 1 mixed group; edge_adjust unchanged call (wrapper) |
| `hydro/HYDRO_drv/module_HYDRO_drv.F90` | `aggregateDomain_dev`: 1 + NSOIL calls -> 1 group |

Per WRF step (T1w, NSOIL 4, 3 overland sub-steps): 47 halo calls -> 15 exchanges (6 + 3x3); 2x2 ranks: ~118 MPI_Send -> ~30 messages;
~190 halo kernels (+ ~190 stream syncs) -> ~64 kernels and ~53 syncs (11 copy exchanges x 3, 4 sum exchanges x 5).

## MPP_LAND_COM_GRP_DEV(nx, ny, flag, n1,a1, ..., n6,a6, m1,d1, m2,d2, ni,idata)
- Slots: 6 real arrays a(nx,ny,nk) (nk layers each, 2-D arrays with nk = 1), 2 real*8 arrays, 1 integer array (ni = 0/1).
  Unused slot: count 0 with `hdv_nil4/hdv_nil8/hdv_nili` (size-1 managed; never accessed).
- Equivalence to the per-array calls (the claim the byte identity rests on): the arrays are distinct, so the result equals
  calling MPP_LAND_COM_REAL / _REAL8 / _INTEGER on each array (each layer) in any order, as long as every array gets the
  same operation sequence: LR before UB; flag 99: both send lines packed before the receives, halo lines replaced after;
  sum: lines nx-1:nx sent right, received lines added to 1:2 with the same expression (`a + r`), summed lines 1:2 sent left,
  received lines replace nx-1:nx. Each kernel thread owns one (array, layer, position); the only cross-element dependence
  (UB reads the corners written by LR) is kept by queue order. Integer: whole-array int->real (`+0.0`) before, whole-array
  real->int (`+0`) after, also with no neighbours (as MPP_LAND_COM_INTEGER, incl. the round trip of |v| > 2**24).
- Message: one per neighbour and step, MPI_BYTE, layout [real*8 slots][real slots], same tags 11/21 (LR) 31/41 (UB),
  same source/destination per step; Irecv/Isend/Waitall per step instead of blocking Send-then-Recv (no rank chain; values
  identical, receive buffers are distinct). Neighbours of a row/column have equal len (same assumption as the original).
- Kernel `hdvg_k`: one launch per pack / unpack / add-and-repack step over (all layers of all slots) x (line positions),
  `default(present) present(buffers) async(1)`; per call: flag 99 = 2 kernels per direction, sum = 2 per direction per rank side.
- Waits: `!$acc wait(1)` before each MPI step (MPI reads/overwrites the buffers) and one at the end (host readers follow;
  PORT rule "device routines end with wait(1)"). No other syncs.
- Buffers (candidate 2): 4 buffers (s1, s2, r1, r2) = host `malloc` (not managed under `-gpu=mem:managed`) + `!$acc enter data
  create`; real*8 and real views of the same memory (`c_f_pointer`); MPI gets the device address via `!$acc host_data
  use_device`; host copy never touched. Grow-only (min 4096 words = 32 KB each). Requires GPU-aware MPI at run time:
  `MPICH_GPU_SUPPORT_ENABLED=1` (set in the arm environment.sh) and libmpi_gtl_cuda (linked in the PORT binary, checked with ldd).
  Without GPU support enabled the run would crash in MPI (device pointer) - not silently wrong.

## Candidate 7 (halos dropped, proof)
- LKSATRT, NEXPRT (disaggregateDomain_dev): grep over hydro/: written only by disaggregateDomain(_dev), read only by
  ROUTE_SUBSURFACE1 (host) and ROUTE_SUBSURFACE1_dev (donor kernel + its error prints), always at the donor cell
  i = 2..XX-1, j = 2..YY-1, never a halo line (i = 1, XX / j = 1, YY). ROUTE_SUBSURFACE2 (reads latksat(i+1,j)) has no caller.
  Neither array is written by any output/restart routine (no reference in module_HYDRO_io, module_NWM_io, CPL).
- CWATAVAIL (subsurfaceRouting_dev): SAVE local of that routine, written by FINDZWAT_dev, read only by ROUTE_SUBSURFACE1_dev
  at the donor cell (same range). Not output.
- Kept (read on halo lines or written to output, or not provable): zwattablrt (neighbour reads), SATLYRCHK, qsub, QSUBDRY,
  smcrt, SMCMAXRT, SMCWLTRT, INFXSUBRT, LAKE_MSKRT, INFXSWGT, SH2OWGT (restart), DH, QBDRY, edge_adjust (scrape reads the ring
  at domain corners), the sum-mode temporaries. write_IO_RT_real gathers local arrays WITH their halo ring (later ranks
  overwrite overlap), so any output array keeps its halo.
- Effect: halo lines of LKSATRT/NEXPRT/CWATAVAIL now hold the locally computed (or initial) values instead of the
  neighbour's; nothing reads them, so wrfout and all hydro files must stay byte identical.

## Compile check (`cc_FIX49/`)
- Whole hydro chain (64 files, `cc_FIX49/chain_rel.sh`, relative file names as the Makefiles): see `cc_FIX49/final_chain.txt`
  (result summarised at the end of this file). New kernels: present lists = declared whole arrays + explicit buffers, no
  implicit copy, no derived type, no `grid%`.
- Scanner `scan_byref.py --loose` on the 5 files: 0 candidates (`cc_FIX49/scan.tsv`). No device calls in the new code.
- Unit test on the login A100 (`cc_FIX49/unit/`, `tdrv.F90`): PORT `_DEV` routines vs the OPT group, single rank with
  self-periodic neighbours (LR+UB, LR only, UB only, none), sizes 7x5 and 631x627, groups G1 (real 2-D + 2 x real 3-D + int),
  G8 (real*8 + real, copy), G7 (real*8 x2, sum), sum with real 3-D + real + real*8 + int, one-array wrappers:
  40/40 bitwise identical (`run2.txt`), integers include values > 2**24 (round trip changes them identically).
  Real multi-rank asymmetric neighbours (only left / only right etc.) are covered only by the run-time test below.

## Run-time test for the lead (build OPT with infra/build_hydro.pbs pointed at tracks/OPT)
1. `infra/test1_hydro.pbs` with BIN = OPT binary, arms `T1w:gpu T1w:gpu_r2 T1w:gpu_g1 T1:gpu` (4 ranks 2x2 and 1 rank).
   Compare OPT vs PORT (runs/7890182 or a fresh PORT arm, same case + decomposition): wrfout_d01_* and all hydro files
   (CHRTOUT, RTOUT, HYDRO_RST, LAKEOUT if any) byte identical (`infra/cmp_hydro.py`, md5 sets); gpu vs gpu_r2 identical.
   1 rank: no neighbours -> only the int round trip runs in the group code (expected identical to PORT gpu_g1).
   Also `T1w:hhost` must be byte identical to PORT hhost (host path untouched).
2. Timing (untraced, steps 4..360): PORT gpu 151.8 mean / 121.8 median ms per step; expect the hydro window MPI+sync share
   (57 + 13 ms traced) to drop sharply; report mean/median and gpu_g1 vs gpu scaling.
3. Env A/B on the OPT binary: default vs `MPICH_GPU_IPC_THRESHOLD=1048576` (PORT: -1.7% mean). With device buffers the
   intra-node path changes (IPC vs staged copies), so re-measure; values must stay byte identical in both.
4. Optional check that the fault source is gone: um_gpu/nsys as in PROFILE section 3 (`_cray_mpi_memcpy_rome` CPU faults and
   hdv kernel GPU faults should vanish; `hdvg_k` replaces the `module_mpp_land_hdv*` kernels).
Risks: (a) a rank whose row/column neighbours have different len would mismatch the message size (same as the original
code, which also assumes it); (b) GPU-aware MPI must be enabled (crash otherwise); (c) MPI tag reuse across consecutive
exchanges relies on MPI non-overtaking order (same as the original).

## Compile-check result (2026-10-20)
`cc_FIX49/final_chain.txt`: 64/64 files rc=0, 0 NVFORTRAN-W, 0 severe (PORT reference `PORT/cc_HYDRT/final_chain.txt`: same).
implicit_copy counts of the 5 changed files identical to PORT (0/1/2/1/1, reduction scalars only). Only these 5 files differ
from the PORT tree under hydro/ (`diff -rq`). Patch: 5 files, +466 / -670 lines.
