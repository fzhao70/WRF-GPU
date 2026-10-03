# Phase 21: 1 km ordinary-step scaling, 4 -> 8 A100 (2026-09-30)

Question: why does the 1 km ordinary (non-radiation) step scale only ~73% from 4 A100 (1 node, 2x2) to
8 A100 (2 nodes, 4x2)?

**Answer: inter-node halos go over TCP sockets, not Slingshot RDMA.** Open MPI's OFI components (mtl ofi
and btl ofi) both fail to initialise. ob1 falls back to `btl tcp` for every inter-node peer and stages
each device buffer through host memory. This costs about 45-50 ms of the 64 ms/step deficit. The rest is
about 10 ms of kernels that do not halve and about 5-10 ms of fixed host gaps (launches and syncs).
Patch shape is not a cause.

Binary: production wrf.exe 65f32017 (B10), `NVCOMPILER_ACC_POOL_THRESHOLD=100`, same namelist as
`real_case_1km_derecho_8a100` with only `run_minutes` and `nproc_x/nproc_y` overridden.
Jobs: **7663454** (1 node, `job_1node.pbs`) and **7663455** (2 nodes, nodes deg0049 + deg0055, `job_2node.pbs`).
Runs: `runs/n1.7663454.desched1/`, `runs/n2.7663455.desched1/`. Logs: `logs/n{1,2}.*/job.log`.
Analyzer: `analyze_nsys.py` (per rank, steps 6..25 of a 4-min run, delimited by a once-per-step marker kernel).
Output: `p4_*/analysis.{txt,json}` and `p5_2x2_2n_nsys/analysis.{txt,json}`.

## 1. Clean wall time (rsl.error.0000, ordinary-step median), MEASURED

| pass | ranks / nodes | patch (x * y) | ordinary s/step |
| --- | --- | --- | ---: |
| n1 p1 / p5: 2x2 (baseline, repeat) | 4 / 1 | 500 x 500 | 0.36687 / 0.36689 |
| n1 p2: 4x1 | 4 / 1 | 250 x 1000 | 0.36374 |
| n1 p3: 1x4 | 4 / 1 | 1000 x 250 | 0.39031 |
| n2 p1 / p6: 4x2 (production) | 8 / 2 | 250 x 500 | 0.24657 / 0.24772 |
| n2 p2: 2x4 | 8 / 2 | 500 x 250 | 0.27275 |
| **n2 p3: 2x2, 2 ranks per node** | 4 / 2 | 500 x 500 | **0.43051** |

* This job pair scales 0.36688 / 0.24715 = 1.484x, an efficiency of 74.2% (production job 7657664:
  0.2496, 73%). With perfect scaling the 8-GPU step would be 0.1834 s, so the deficit is **63.7 ms/step**.
* **The inter-node path costs +63.6 ms/step at fixed patches.** The 2x2 run with the same 500x500
  patches takes 0.4305 s when split over 2 nodes and 0.3669 s on one node (+17%).
* **Patch shape is not the cause.** A 250-point i-length at fixed column count is slightly faster
  (4x1 0.3637 vs 2x2 0.3669). 2x4 is slower than 4x2 on two nodes (+25.6 ms) because each crossing rank
  then sends 61.8 MB/step inter-node instead of 31 MB (section 3), not because of shape.
* The repeat noise floor is 0.002% on one node and 0.5% on two nodes (p1 vs p6).

## 2. Transport selection on two nodes, MEASURED

`runs/n2.7663455.desched1/p1_4x2/wrf.log` and `p3_2x2_2node/wrf.log` (verbose pml/btl/mtl, every rank):
```
select: initializing mtl component ofi
select: init returned failure for component ofi        -> pml cm fails
select: initializing btl component ofi
select: init of component ofi returned failure
select: init of component tcp returned success         (bond0 + hsn0..hsn3, IPv4)
select: component ob1 selected
mca: bml: Using smcuda btl for send to ... on node <same node>
```
Every rank on both nodes reports this. The only BTLs that come up are self, sm, tcp and smcuda, so
**tcp is the only path to a remote node**. The trace confirms host staging. On an 8-GPU rank, DtoH and HtoD
each carry an extra ~31 MB/step, which equals the inter-node bytes sent. The 1-node run has 0.7 / 2.1 MB.
`cuMemcpyAsync` rises from 111 to 748 calls/step (16 ms/step API time on rank 0). Intra-node traffic still
uses smcuda (CUDA IPC, PtoP).

The module environment sets `FI_PROVIDER=cxi+shm:lnx` and `FI_LNX_PROV_LINKS=cxi+shm` (from `module show openmpi/5.0.9`).
**Why OFI fails is NOT measured.** The verbose level used does not print the provider error.

## 3. nsys decomposition (cuda,mpi; all ranks; rank mean, ms/step, traced), MEASURED

| component | 4 GPU (n1 p4) | 8 GPU (n2 p4) | ideal 8 = 4/2 | 8-GPU excess |
| --- | ---: | ---: | ---: | ---: |
| wall (traced; clean is 366.9 / 246.6) | 394.7 | 281.9 | 197.4 | **+84.5** |
| kernel time | 334.5 | 177.6 | 167.3 | +10.3 |
| other GPU busy (memcpy/memset, not under kernels) | 4.9 | 7.2 | 2.5 | +4.7 |
| GPU idle inside MPI calls | 13.8 | 64.5 | 6.9 | **+57.6** |
| GPU idle elsewhere (launch/sync/host gaps) | 41.5 | 32.6 | 20.8 | +11.9 |

* **Kernels scale 1.88x.** Individual large kernels scale 1.92-2.06x. Halo pack `f_pack_fused_int_27`
  stays constant (3.46 -> 3.33 ms, 212 launches) and a few others scale ~1.66x
  (horizontal_pressure_gradient, rk_addtend_dry).
* **MPI_Wait by peer (8 GPU, ms/step).** For inter-node peers (31 MB/step each way) the wait is 45.6-54.3 ms.
  For intra-node peers (61.8 MB/step) it is 8.5-18.8 ms. On the 1-node run every peer (61.8 MB) waits 5.1-8.1 ms.
* **2-node 2x2 trace (n2 p5).** For inter-node peers (61.8 MB/step) the wait is 67.7-76.8 ms; intra-node
  peers wait 7.1-14.5 ms. Fitting both inter-node cases gives about 0.77 ms per MB (about 1.3 GB/s per rank)
  plus about 24 ms per step of fixed cost (106 waits, about 0.23 ms each). That is socket-path bandwidth.
  One Slingshot NIC is 25 GB/s.
* Tracing barely inflates the MPI part. For the 2-node 2x2 the clean penalty is +63.6 ms, the traced
  idle-in-MPI rise is +65.5 ms and the traced wall rise is +69.9 ms.

## 4. Clean attribution of the 63.7 ms/step deficit (INFERRED from sections 1-3)

| cause | ms/step | share of deficit | basis |
| --- | ---: | ---: | --- |
| inter-node halo over btl tcp + host staging | **~45-50** | ~75% | traced idle-in-MPI 64.5 vs ~14 intra-node level, x0.91 trace calibration from the 2x2 pair |
| kernels that do not halve (halo pack, a few low-occupancy kernels) | ~10 | ~16% | +10.3 ms GPU-side, not inflated by tracing |
| fixed host gaps (launch/sync) not halving | ~5-10 | ~10% | +11.9 ms traced, partly tracing inflation |

## 5. History: why it used to look like 99%, MEASURED

The old production binary 21d319b2 gave 4 GPU 0.5879 (job 7629345) and 8 GPU 0.2968 (job 7629344),
i.e. 99% efficiency. At that time the 4-GPU 500x500 step carried the managed-allocation and pool penalty
that phase 20 B10 removed (1 km -33%). B10 cut the 4-GPU step by 221 ms but the 8-GPU step by only 47 ms,
which exposed the inter-node cost. Scaling did not get worse; the 4-GPU baseline got faster.

## 6. Fixes, ranked by expected saving (INFERRED; none tested)

1. **Make Open MPI's OFI/cxi path work with CUDA buffers (FI_HMEM / GPUDirect RDMA over Slingshot).**
   Expected saving is ~40-45 ms/step, -16 to -18% of the 8-GPU step (0.247 -> ~0.205 s, ~90% scaling).
   Basis: inter-node waits would fall from ~50 ms to roughly the intra-node level (~10 ms), since 31 MB at
   >10 GB/s takes ~3 ms. First step, one short 2-node job (2 ranks, any short run) to read the reason:
   `-x FI_LOG_LEVEL=warn --mca mtl_ofi_verbose 100 --mca btl_ofi_verbose 100`. Then try in order:
   `FI_PROVIDER=cxi` (drop lnx), and job-level CXI/VNI credentials (whether Open MPI's prterun under PBS
   obtains a Slingshot VNI is unverified). Gate the change on step time and byte identity. The same fix
   applies to every multi-node arm at every resolution.
2. **If OFI cannot be made to work: build WRF against Cray MPICH with GPU support**
   (`MPICH_GPU_SUPPORT_ENABLED=1`, GTL). The saving is the same ~40-45 ms/step. It needs a FULL rebuild
   and re-validation of the intra-node path, where smcuda/IPC is currently what makes single-node fast.
3. **Shrink the non-scaling remainder (~15-20 ms/step, ~6-8%).** The halo pack kernels are a constant
   ~3.3 ms; fewer or fused exchanges and launch/sync reduction are the levers (phase-19 class work).
   Decomposition is not a lever: 4x2 is already the best measured split (2x4 +10%).

Unchanged: production binaries, environment.sh, chain/ directories. The t=0 wrfout of every pass was
deleted after the pass. No compile.

## 7. OSU 2-node transport test (job 7664196, 2026-09-30)

`osu/osu_2node.pbs`, OSU 7.5.1 on the same libmpi/libfabric as wrf.exe, 1 rank per node (deg0037, deg0043).
Logs: `osu/logs/run.7664196.desched1/`.

**Root cause (measured):** the module's `FI_PROVIDER=cxi+shm:lnx` names the libfabric `lnx` (linkx) provider,
which this libfabric 2.3.0 build does not have: `fi_info` and every rank print
`provider cxi+shm:lnx is unknown, misspelled or DL provider?` and `fi_getinfo: -61 (No data available)`.
So mtl ofi and btl ofi find no provider and ob1 falls back to btl tcp. With `FI_PROVIDER=cxi` OFI starts
(`mtl:ofi:provider: cxi`, domain cxi0, pml cm selected).

| arm | setting | buffers | transport | 8 B latency | 4 MB bandwidth |
| --- | --- | --- | --- | ---: | ---: |
| A | module default `cxi+shm:lnx` | device | ob1 + tcp | 35.8 us | 2.44 GB/s |
| B | module default | host | ob1 + tcp | 19.1 us | 5.36 GB/s |
| C | `FI_PROVIDER=cxi` | device | cm + mtl ofi (cxi) | 5.97 us | **23.33 GB/s** |
| D | `FI_PROVIDER=cxi FI_HMEM=cuda` | device | cm + mtl ofi (cxi) | 5.85 us | 23.33 GB/s |

C = D: FI_HMEM=cuda is not needed. 23.3 GB/s is ~93% of the 25 GB/s Slingshot NIC, 9.6x the default.
libfabric warns `Using unrestricted service ID 1 for cxi0` (no job VNI under Open MPI's launcher); it runs.

Open question before changing `environment.sh`: with `FI_PROVIDER=cxi` Open MPI selects **pml cm**, which
does not use btls, so same-node traffic would leave `smcuda` (CUDA IPC/NVLink, 84 GB/s) for the NIC path.
Next: WRF 1 km on 8 A100 (and 4 A100 on 1 node) with (1) default, (2) `FI_PROVIDER=cxi`,
(3) `FI_PROVIDER=cxi --mca pml ob1 --mca btl ofi,smcuda,sm,self`; gate on step time and wrfout byte identity.

## 8. WRF transport A/B (jobs 7664629/7664630, rerun 7664688/7664689, 2026-09-30)

`tx/`, production wrf.exe 65f32017, 1 km, 20 simulated minutes, history at 0/20 min, identity = `cmp` of the
wrfout against the first pass of the same job.

| arm | 2 nodes, 8 A100, 4x2 | 1 node, 4 A100, 2x2 |
| --- | --- | --- |
| default (`cxi+shm:lnx` -> ob1 + tcp) | ordinary 0.24865 / 0.24844 s, repeat byte identical | 0.36694 / 0.36685 s, repeat byte identical |
| `FI_PROVIDER=cxi` (pml cm + mtl ofi) | **aborts** in `MPI_Scatterv`, `cxil_map: write error` | **aborts** in `MPI_Scatterv`, same |
| `FI_PROVIDER=cxi FI_CXI_ODP=1` (cm) | **aborts** in `MPI_Scatterv` | **aborts** in `MPI_Gatherv` |
| `FI_PROVIDER=cxi`, `--mca pml ob1 --mca btl ofi,smcuda,sm,self` | **segfault** (x2) in `mca_pml_ob1_send` at address 0xc8 inside the first `MPI_Bcast` | 0.36699 / 0.36689 s, byte identical (no inter-node traffic, smcuda only) |

* cm + cxi: the NIC cannot register the buffers WRF passes to its scatter/gather collectives (managed memory
  under `-gpu=mem:managed`); OSU passed because it used `cudaMalloc` buffers. ODP does not change it.
* ob1 + btl ofi: btl ofi initialises but gives no endpoint to the remote peers (tcp excluded), so the first
  inter-node send dereferences a null endpoint. Inferred; not confirmed with btl_ofi verbose output.
* The killed first-round jobs left their reference wrfout; deleted (2 x 9.85 GB).

## 9. ob1 + btl ofi + tcp diagnostic (job 7664850, 2026-09-30)

`tx/tx_2node_c.pbs`, 2 nodes, 4x2, palindrome default / `FI_PROVIDER=cxi --mca pml ob1 --mca btl ofi,tcp,smcuda,sm,self`
(x2) / default, btl_ofi + bml verbose.

| pass | ordinary mean | identity vs p1 |
| --- | ---: | --- |
| p1 default | 0.25067 s | reference |
| p2 cxi ob1 + ofi + tcp | 0.24924 s | byte identical |
| p3 cxi ob1 + ofi + tcp | 0.24850 s | byte identical |
| p4 default | 0.24977 s | byte identical |

btl ofi initialises (`init of component ofi returned success`) but prints only its provider include/exclude lists
and never a provider or module: it builds **no** btl module on cxi, so bml assigns smcuda to the 3 same-node
peers and tcp (40 tcp exchange lines) to the remote ones. Without tcp (job 7664688) remote peers had no btl,
hence the null-endpoint segfault. **ob1 + btl ofi is not a path on this Open MPI 5.0.9 / libfabric 2.3.0
build.** Remaining routes: pml cm + mtl ofi (needs WRF's I/O scatter/gather buffers, `frame/module_io.F`
`globbuf` -> `frame/collect_on_comm.c`, out of CUDA managed memory), or Cray MPICH.

## 10. Open MPI vs Cray MPICH, OSU (job 7665375, 2026-09-30)

`osu/osu_mpich.pbs`, OSU 7.5.1 (site builds, nvhpc 25.9), deg0040 + deg0068. Cray MPICH runs under PALS
`mpiexec` with `MPICH_GPU_SUPPORT_ENABLED=1` and `libmpi_gtl_cuda.so` preloaded (the OSU builds do not link GTL).
Logs: `osu/logs/run.7665375.desched1/`.

| arm | MPI / setting | buffers | layout | 8 B latency | 4 MB bandwidth |
| --- | --- | --- | --- | ---: | ---: |
| O1 | Open MPI 5.0.9, `FI_PROVIDER=cxi` | managed | 2 nodes | **abort** (`MPI_Send`, `cxil_map: write error`) | **abort** |
| O2 | Open MPI 5.0.9, module default (tcp) | managed | 2 nodes | 59.1 us | 0.79 GB/s |
| M8132a | Cray MPICH 8.1.32 | device | 2 nodes | 14.3 us | **22.39 GB/s** |
| M8132b | Cray MPICH 8.1.32 | managed | 2 nodes | 6.1 us | 2.36 GB/s |
| M8132c | Cray MPICH 8.1.32, masked (WRF binding) | device | 1 node, 2 ranks | 16.1 us | **88.04 GB/s** |
| M8132d | Cray MPICH 8.1.32, rotated | device | 1 node, 2 ranks | 15.4 us | 88.04 GB/s |
| M8132e | Cray MPICH 8.1.32, masked | managed | 1 node, 2 ranks | 6.1 us | 2.80 GB/s |
| M900a-e | Cray MPICH 9.0.0 | as above | as above | 14.6 / 6.4 / 19.6 / 19.0 / 2.5 us | 22.42 / 2.50 / 87.92 / 87.94 / 2.74 GB/s |

* O1 reproduces the WRF failure without WRF: Open MPI + cxi cannot send managed memory (confirms §8).
* Cray MPICH passes every arm: device buffers at Slingshot rate between nodes (22.4 GB/s) and at NVLink rate
  within a node under WRF's masked binding (88 GB/s, as fast as Open MPI smcuda's 84 GB/s in job 7602641),
  and managed buffers work (staged, 2.4-2.8 GB/s; WRF's managed buffers are the I/O scatter/gather, not halos).
* Small device messages are slower than Open MPI cxi (14 vs 6 us at 8 B); WRF halo bytes are almost all >= 16 KB.
* Site builds exist for a WRF rebuild on Cray MPICH 8.1.32 + nvhpc 25.9: `netcdf/4.9.3` and
  `parallel-netcdf/1.14.1` under `cray-mpich/8.1.32/nvhpc/25.9`.

## 11. WRF on Cray MPICH 8.1.32 (build 7665768, A/Bs 7665780 / 7666518, 2026-10-01)

`mpich/`: FULL build of the B10 tree (production source) against Cray MPICH 8.1.32 + nvhpc 25.9
(`environment_mpich.sh`; configure.wrf: PnetCDF built against cray-mpich, `-lmpi_gtl_cuda`), wrf.exe `e43d8a08`.
Launch: PALS `mpiexec -n N --ppn P --cpu-bind core gpu_bind_pals.sh ./wrf.exe`, `MPICH_GPU_SUPPORT_ENABLED=1`.
Palindrome O (Open MPI, production 65f32017) / M / M / O; history at the end of the window; identity = `cmp` vs p1_O.

| case | O mean (p1 / p4) | M mean (p2 / p3) | M vs O | ordinary O -> M (median) | identity |
| --- | ---: | ---: | ---: | --- | --- |
| 5 km, 1 node, 40 min | 0.07946 / 0.07983 | 0.07870 / 0.07873 | -1.2% | 0.0575/0.0579 -> 0.0568 | 3/3 byte identical |
| 2.5 km, 1 node, 40 min | 0.16189 / 0.16195 | 0.16122 / 0.16083 | -0.5% | 0.1212/0.1209 -> 0.1202/0.1200 | 3/3 byte identical |
| 1 km, 1 node, 20 min | 0.42793 / 0.42314 | 0.43942 / 0.42274 | noise (p2 caught 4 radiation steps) | 0.3668/0.3666 -> 0.3658/0.3660 | 3/3 byte identical |
| **1 km, 2 nodes, 8 A100, 20 min** | 0.27830 / 0.27829 | **0.23564 / 0.23603** | **-15.3%** | 0.2483/0.2473 -> **0.2053/0.2056 (-17%)** | 3/3 byte identical |

* First 2-node attempt (7665781) crashed: PALS forwards the launch node's `CUDA_VISIBLE_DEVICES` (UUIDs) to every
  node; `gpu_bind_pals.sh` now takes each node's own list from `nvidia-smi`.
* 1 km 4 -> 8 A100 ordinary step now 0.366 -> 0.2055 s = 1.78x (89%), was 73% on Open MPI/tcp. Mean step 0.2358 s
  = 1.68x faster than 8 CPU nodes (0.39676 s), was 1.42x.
* **5 km 7-day (job 7665782): 43/43 wrfout byte identical to the COMB2 7-day run** (the reference B10 matched 43/43);
  wall 1526 s (B10 on Open MPI, job 7654987: 1414 s; whole job including I/O, single run each).
* 1 km 72 h (job 7666519, 2 nodes): ran at 0.205 s/step (4,644 steps, to 2020-07-15_10:19) and then rank 0 exited
  with code 127 and no message: `/glade/derecho/scratch/fzhao` was at **30.00 / 30.00 TiB (100%)**. Not an MPICH
  result; needs a rerun once there is space. The first attempt (7665783) hit the binder bug above.
* Space freed by this session: the failed 1 km run's partial output (51 GB) and the 5 km 7-day copies (50 GB,
  byte identical to the COMB2 reference).

## 12. ADVF2 source on Open MPI vs Cray MPICH (2026-10-01)

Source = git HEAD 5d72a3256 (production build tree of 7f5b7c88, i.e. Noah-MP stages 01-09, + ADVF2
`dyn_em/module_advect_em.F` sha256 700515b1). The staged production binary 7f5b7c88 does not contain ADVF2.
Builds in `advf2/`: O = Open MPI, incremental (job 7670272, wrf.exe `cbbeee3a`); M = Cray MPICH, clean
(job 7670273, `8fa7d6d9`). A/Bs 7670275 (1 node) and 7670276 (2 nodes), palindrome O M M O.

| case | O mean (p1 / p4) | M mean (p2 / p3) | M vs O | identity | M vs CPU |
| --- | ---: | ---: | ---: | --- | --- |
| 5 km, 4 A100 | 0.07592 / 0.07597 | 0.07513 / 0.07516 | -1.1% | 3/3 byte identical | 2.85x faster (0.2143, 1 node) |
| 2.5 km, 4 A100 | 0.15506 / 0.15530 | 0.15438 / 0.15418 | -0.6% | 3/3 byte identical | 2.81x faster (0.43278, 2 nodes) |
| 1 km, 4 A100 | 0.40996 / 0.41011 | 0.40901 / 0.40912 | -0.2% | 3/3 byte identical | 1.03x slower (0.39676, 8 nodes) |
| 1 km, 8 A100 (2 nodes) | 0.27016 / 0.27121 | **0.22868 / 0.22844** | **-15.6%** | 3/3 byte identical | **1.74x faster** (0.39676, 8 nodes) |

Against the production numbers on 65f32017 (0.07951 / 0.16211 / 0.4233 / 0.27958 s), ADVF2 + Cray MPICH is
-5.5% / -4.8% / -3.4% / -18.2%.

Long runs on the ADVF2 source:
* 5 km 7-day, Cray MPICH (job 7670277): 43/43 wrfout byte identical to the COMB2 reference; wall 1465 s.
* 1 km 72 h on 8 A100 (chain segment 0): Open MPI (job 7670274, `cbbeee3a`) 9,768 s; Cray MPICH (job 7670278,
  `8fa7d6d9`) 8,290 s (-15.1%); **19/19 wrfout byte identical** between the two. Phase-19 Open MPI reference: 11,427 s.
* Kept output (2026-10-01): only the Cray MPICH copy, `advf2/runs/long_M_real_case_1km_derecho_8a100.7670278.desched1/`
  (19 wrfout + wrfrst, 358 GB). The Open MPI copy (`long_O_...7670274.desched1`, 19 wrfout + 1 wrfrst, 358 GB) was
  deleted after the 19/19 identity check; its logs, rsl files and namelist remain.

## 13. Production install: Cray MPICH default (2026-10-01)

* `real_case_multires_derecho_build/environment.sh` loads Cray MPICH 8.1.32 when the module exists and
  Open MPI 5.0.9 otherwise (`WRF_MPI=openmpi|cray-mpich` overrides) and defines `wrf_mpiexec`, which every
  arm's `run_a100.pbs` / `run_7day.pbs` now uses; it refuses a binary linked against the other MPI.
* `gpu_bind_pbs.sh` (all arms) takes the local rank from Open MPI or PALS; under PALS it reads the node's
  own GPU list.
* `build_a100.pbs` picks `provenance/configure.wrf.a100_derecho_craympich` or `configure.wrf.a100_derecho`
  by MPI and checks the linked MPI. Build 7672234: wrf.exe `8a877747`, staged in all 7 arms.
* Gate 7672241 (1 node): installed binary byte identical to the tested advf2/M build at 5 / 2.5 / 1 km
  (3/3 each); mean 0.07502 / 0.15408 / 0.40934 s. The 2-node gate (7672242) and the arms' own
  `run_a100.pbs` checks (7672244/7672245) were cancelled by the user before they finished.
* `arch/configure.defaults`: `WRF_GPU_ARCH=h100` (cc90, `-tp=x86-64-v3`, `GPU_TP_H100` override);
  compile support only, not run.

## 14. History output on 2 nodes, 1 km (jobs 7677005, 7677752, 2026-10-01)

Production binary 8a877747 (Cray MPICH), production 72 h namelist template (hourly wrfout, 4 frames/file, aux
streams), 3 simulated hours = 1,350 steps and 4 wrfout writes per pass. `quilt/`.

* **Quilting at 4x2 is impossible** (7677005): WRF caps I/O servers per group at `nproc_y`
  (`nio = min(nio,nprocy)`, frame/module_io_quilt.F), so with nproc_y = 2 each server buffers half a 5.7 GB
  frame and both abort with `Possible 32-bit overflow on output server`.

| pass (7677752) | wall | sum of step times | ordinary step | wrfout write (mean of 4) | identity |
| --- | ---: | ---: | ---: | ---: | --- |
| p1_U 4x2 baseline | 416 s | 356.6 s | 0.19801 | 11.09 s | reference |
| p2 MPI-IO cb on, cb_nodes=8 | 410 s | 354.3 s | 0.19786 | 11.01 s | identical |
| p3 MPI-IO cb on, cb_nodes=2, 64 MB | 424 s | 364.4 s | 0.19799 | 14.61 s | identical |
| p4 MPI-IO cb off | 906 s | 739.4 s | 0.19800 | 134.8 s | identical |
| p5 io_form_history=102 (8 files/frame) | 391 s | 342.7 s | 0.19801 | 6.01 s | n/a |
| p6 2x4 unquilted | 405 s | 352.1 s | 0.20216 | 8.21 s | reference for p7 |
| **p7 2x4 + 4 quilt servers** | **395 s** | **340.1 s** | 0.20569 | **1.36 s** | identical to p6 |
| p8_U 4x2 repeat | 410 s | 354.6 s | 0.19797 | 11.06 s | identical |

* MPI-IO hints do not help (defaults are already the best of those tried; cb off is 12x slower).
* p7 hides the writes (1.36 s hand-off) but the 2x4 layout costs +2.1% on the ordinary step and the quilt
  servers another +1.7%. Extrapolated to the 72 h run (73 writes, 31,472 ordinary steps; inferred): writes
  805 -> 99 s, ordinary steps +236 s, net about -470 s = **-5.7%**. p5 (split files): writes 805 -> 440 s,
  about -4.4%, plus a separate join step.
* A 64-bit quilt buffer (code change in frame/module_io_quilt.F) would allow quilting at 4x2 and keep its
  faster compute: about -7% on the 72 h run (inferred).

## 15. Profile of the 2-node 1 km ordinary step on production 8a877747 (job 7678341, 2026-10-01)

`prof/`: nsys (cuda,mpi) on every rank, Cray MPICH, 4 simulated minutes, steps 6..25 (no radiation step),
`analyze_nsys.py`. Untraced control (p3, 20 min): ordinary median 0.19840 s; traced 0.21750 s (+9.6%).

| per rank, ms/step (traced) | 4 A100, 1 node (rank mean) | 8 A100, 2 nodes (rank mean) | half of 4 A100 | 8-GPU excess |
| --- | ---: | ---: | ---: | ---: |
| wall | 379.5 | 219.7 | 189.8 | +29.9 |
| kernel time | 322.0 | 171.0 | 161.0 | +10.0 |
| GPU idle inside MPI | 11.4 | 14.8 | 5.7 | +9.1 |
| GPU idle elsewhere (launch/sync gaps, host work) | 41.4 | 30.3 | 20.7 | +9.6 |

* 8 GPU: kernels 78% of the step, MPI wait 7%, other GPU idle 14%. Rank 0 issues 2,177 kernel launches and
  **1,162 `cuStreamSynchronize` calls per step**; the other-idle time is consistent with one launch gap per sync.
* MPI_Wait per neighbour 3–9 ms/step (106 waits each); off-node neighbours are no slower than on-node ones.
* Largest kernels (8 GPU, rank 0, ms/step): advect_scalar 14.9, advance_w 12.2, advance_mu_t 10.3,
  advance_uv 8.9, advect_scalar_pd 8.6, horizontal_diffusion_s 8.0, bl_ysu staged 7.0, rk_update_scalar 6.3,
  WSM6 run 5.9, horizontal_pressure_gradient 4.6, small_step_prep 4.5. Most halve from 4 to 8 GPUs;
  small_step_prep does not (6.2 -> 4.5) and the halo pack kernel stays about 3.3 ms.

## 16. Who issues the 1,162 stream syncs per 2-node 1 km step (from job 7678341 traces, 2026-10-01)

`sync/sync_sites.py` on the rank sqlite of the 2-node and 1-node traced passes, steps 6..25 (no radiation step).
Each `cuStreamSynchronize` is charged to the last GPU operation the same host thread submitted before it
(OpenACC kernel name = routine + .f90 line, or a memcpy/memset); the GPU idle charged to it runs from the later
of (sync call, end of the last GPU work) to the next GPU work after the sync returns. Per-site tables:
`sync/rank0_n2.txt`, `sync/rank1_n2.txt` (2 nodes, ranks 0 and 1), `sync/rank0_n1.txt` (1 node, rank 0).
77 distinct routines issue syncs.

| source of the sync | syncs/step (8 GPU) | GPU idle after it, ms/step: rank 0 | rank 1 | syncs/step (4 GPU) | idle ms/step (4 GPU) |
| --- | ---: | ---: | ---: | ---: | ---: |
| halo exchange: RSL_LITE pack, sync, MPI, unpack (`f_pack_fused_int`) | 108 | 13.89 | 7.44 | 108 | 12.49 |
| WSM6, chunked (`mp_wsm6_run`, `wsm6`, `slope`, `nislfv`, `effectrad`) | 371 | 4.93 | 4.74 | 743 | 10.19 |
| synchronous host-to-device copies | 102 | 1.26 | 1.21 | 102 | 1.30 |
| device-to-host copies | 20 | 0.41 | 0.40 | 28 | 0.51 |
| memset | 28 | 0.34 | 0.34 | 32 | 0.38 |
| `radiation_driver` kernel at .f90 line 3144 (every step) | 7 | 1.53 | 1.50 | 7 | 2.97 |
| scalar advection + RK scalar update (`advect_scalar(_pd)`, `rk_update_scalar(_pd)`, `rk_scalar_tend`) | 153 | 2.06 | 1.95 | 153 | 2.20 |
| boundary conditions (`set_physical_bc3d`, `flow_dep_bdy`, `spec_bdytend`) | 107 | 1.15 | 1.13 | 107 | 1.19 |
| surface driver + Noah-MP | 41 | 1.07 | 1.06 | 41 | 1.34 |
| the other 54 routines (dynamics regions) | 225 | 3.85 | 3.83 | 225 | 3.98 |
| **total** | 1162 | 30.50 | 23.59 | 1546 | 36.55 |

* **The halo exchange is the largest single source**: 108 exchanges per step, each a pack kernel, a sync
  (MPI must read the packed device buffer), the MPI exchange and the unpack. The idle charged to it contains the
  MPI time itself (§15: 14.8 ms/step GPU idle inside MPI), so the lever is fewer exchanges (merge adjacent ones)
  or overlap with interior compute, not removing the sync. Rank 0 is idler than rank 1 (13.9 vs 7.4 ms).
* **The remaining ~1,050 syncs/step cost ~16.6 ms/step (rank 0), about 16 µs each**: synchronous OpenACC regions
  and waits. WSM6 alone issues 371/step (4.9 ms); its count doubles on one node (743) because the balanced chunk
  count grows with columns per GPU. Then scalar advection/update 153 (2.1 ms), boundary conditions 107 (1.2 ms),
  102 synchronous host-to-device copies (1.3 ms), and the every-step `radiation_driver` kernel at line 3144,
  only 7 syncs but 1.5 ms (about 0.2 ms of host work after each).
* Candidate fixes, in order of idle removed per change: halo exchange merging/overlap; WSM6 chunk loop on one
  async queue with a single wait; the `radiation_driver` line-3144 host work; async + batched waits in scalar
  advection/update and the boundary routines; turning the synchronous small H2D copies async.

## 17. The halo exchanges of the 2-node 1 km step: what can be merged, where the wait is (job 7678341 traces)

`sync/halo_seq.py` on all 8 rank traces (steps 6..25); per-rank tables `sync/halo_seq_rank{0..7}_n2.txt`.
The 106 pack->unpack exchanges per step are **53 halo calls**, each done by RSL_LITE in two phases: first
north-south (rank 1: 1 message, to rank 5 on the other node), then east-west (2 messages, ranks 0 and 2 on
the same node). The east-west phase must follow the north-south one (it carries the corners), so the two
phases of one call cannot be merged; only whole calls can.

**Merge candidates** (calls with no GPU kernel between the previous call's unpack and their own pack):

| calls (order in the step) | position in the step | GPU gap removed if merged (rank 1, ms/step) |
| --- | --- | ---: |
| 1 + 2 | start of the step, before `initialize_moist_old` | 0.24 |
| 8 + 9 | after `cal_deform_and_div`, before `calculate_n2` | 0.16 |
| 11 + 12 + 13 | after `set_physical_bc3d`, before `add_a2a` | 0.35 |
| 19 + 20 | after `set_physical_bc3d` (RK substep 2), before `calculate_full` | 0.25 |
| 31 + 32 | after `set_physical_bc3d` (RK substep 3), before `calculate_full` | 0.29 |

Six of 53 calls can go; every other call has boundary-condition or dynamics kernels between it and its
neighbour (typically `set_physical_bc3d`, `spec_bdyupdate`, `calc_p_rho`, `advance_mu_t`). Saving: at most
about **1.3 ms/step (0.6% of the 0.198 s step)**, less once the merged messages are larger (inferred).

**Wait time:** MPI_Wait 12.8–17.2 ms/step per rank (mean 15.3). Summing, for every phase, the smallest wait
over the 8 ranks gives 7.3 ms/step (an upper bound of the transfer itself); the remaining ~8 ms/step is
ranks waiting for a later partner (load imbalance). The largest single waits come right after physics:

| call | follows | mean wait over ranks (ms/step) | min | max | waiting ranks |
| --- | --- | ---: | ---: | ---: | --- |
| 49 | `moist_physics_prep_em` (before WSM6) | 1.46 | 0.07 | 2.84 | 1, 2, 5, 6 |
| 6 | `bl_ysu` | 0.74 + 0.61 | 0.14 | 1.28 | all |
| 50 | `moist_physics_finish_em` | 0.60 | 0.33 | 0.78 | 1, 2, 5, 6 |
| 51 | `calc_p_rho_phi` (end of step) | 0.47 | 0.23 | 0.74 | 0, 4 |
| 26 | `calc_p_rho` (small step) | 0.45 | 0.05 | 0.85 | 1, 2, 5, 6 |

The interior-column ranks (1, 2, 5, 6) do the waiting; the edge ranks (0, 3, 4, 7) carry the lateral-boundary
work and run about 1 ms/step more kernel time (§15). Overlap could hide part of the ~7 ms transfer floor; it
cannot remove the ~8 ms imbalance.

## 18. 64-bit quilt buffer: quilting at 4x2 works (build 7678499, test 7678500, 2026-10-01)

`quilt64/`: copy of the production tree; `frame/module_io_quilt_old.F` and `frame/collect_on_comm.c` changed
(written by Codex to a spec, 1 iteration, reviewed and recompiled independently): the compute->server size
reduces use INTEGER(KIND=8)/MPI_INTEGER8 (13 client sites + both server loops), the server's obufsize and byte
cursor are 64-bit, and the server receives through a new `collect_on_comm_debug8` whose shared C core sums
counts and offsets in 64 bits and replaces MPI_Gatherv by rank-ordered point-to-point transfers (same buffer
layout). wrf.exe `80d83781` (Cray MPICH). 2 nodes, production 72 h namelist, 3 h, hourly wrfout:

| pass | sum of step times | ordinary step | wrfout write seen by compute rank 0 | identity vs p1 |
| --- | ---: | ---: | ---: | --- |
| p1 production 8a877747, unquilted | 355.3 s | 0.19798 | 10.89 s | reference |
| p2 quilt64 binary, unquilted | 354.3 s | 0.19798 | 10.97 s | byte identical |
| **p3 quilt64, 4x2 + 2 I/O servers (1 per node)** | **331.1 s** | 0.19817 | **1.36 s** | byte identical |
| p4 repeat of p3 | 331.2 s | 0.19820 | 1.34 s | byte identical |
| p5 production repeat | 356.9 s | 0.19847 | 10.66 s | byte identical |

* -6.9% on this 3 h window with no cost on the ordinary step (+0.1%, inside noise), unlike the 2x4 layout (+3.9%).
* Extrapolated to the 72 h run (73 writes): 805 -> about 99 s of writing, about **-8.5% of the 8,290 s** (inferred).
* Not yet: the 5 km 7-day gate, a 72 h run with quilting, and the launch/rank-order support in the 1 km 8a100
  run scripts (the I/O servers must be placed one per node: `MPICH_RANK_REORDER_METHOD=3` + `MPICH_RANK_ORDER`).

## 19. Memory-adaptive WSM6 chunk size, tested alone (build 7681364, test 7681365, 2026-10-02)

`wsm6chunk/`: production tree copy; `phys/module_mp_wsm6.F` sets the j-chunk cap once, at the first call, to
50% of the free device memory / 400 B per (column x level) point (never below the old fixed 2,000,000;
`WRF_WSM6_CHUNK_POINTS` overrides). wrf.exe `196d37ce`. 1 km, 20 min, history at 20 min, Cray MPICH,
per-GPU memory.used logged every second.

| pass | chunks per call | mean step | ordinary median | radiation step | peak GPU memory | identity |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| 2 nodes, production (P1 / P2) | 4 | 0.22863 / 0.22872 | 0.19860 / 0.19859 | 1.660 | 25.6 GB | reference |
| 2 nodes, adaptive (cap 23.2 M; N1 / N2) | 1 | **0.22621 / 0.22608 (-1.1%)** | 0.19798 / 0.19793 (-0.3%) | 1.581 (-4.8%) | 26.4 GB | byte identical |
| 2 nodes, adaptive binary forced to 2 M | 4 | 0.22910 | 0.19875 | 1.666 | 25.6 GB | byte identical |
| 1 node, production (P1 / P2) | 8 | 0.40934 / 0.40994 | 0.35262 / 0.35320 | 3.131 | 31.6 GB | reference |
| 1 node, adaptive (cap 13.6 M) | 2 | 0.41267 (**+0.7%**) | 0.35609 (+1.0%) | 3.127 | 33.8 GB | byte identical |
| 1 node, forced 1 chunk (16 M) | 1 | **1.06081 (2.6x slower)** | 1.00481 | 3.746 | 35.8 GB | byte identical |

* Output is byte identical for every chunk count (WSM6 columns are independent).
* 2 nodes gain 1.1%, most of it on radiation steps; the ordinary step gains only 0.6 ms, far less than the
  4.9 ms of idle §16 charged to WSM6 syncs (the charge was an upper bound, not the removable part).
* 1 node: two chunks push the GPUs to 33.8 of 40 GB and the step gets 1% slower; one chunk (35.8 GB) passes the
  managed-memory limit and the run pages (2.6x slower). 50% of free memory is too aggressive where memory is tight.
* Left out of the bundle (user decision 2026-10-02). A smaller fraction (25%) would keep the 2-node single chunk and give 1 node 3 chunks;
  untested.

## 20. Production install: 64-bit quilt buffer (commit d14f72fa7, build 7685675, 2026-10-02)

* Source: `frame/module_io_quilt_old.F`, `frame/collect_on_comm.c` from the quilt64 track (§18), committed
  d14f72fa7 with `wrf_quilt_setup` in environment.sh and the quilted launch in the 1 km 8a100 run scripts.
* Production tree: `build.8a877747` archived; the two files installed; SOURCE_REFRESH.txt asserts every tracked model
  source equals HEAD d14f72fa7. Build 7685675 (Cray MPICH): wrf.exe `42fe1a2e`, staged in all 7 arms.
* 5 km and 2.5 km (already quilted, 1 I/O server, 5 ranks): quilt64 binary vs 8a877747, palindrome P Q Q P, 40 min,
  history at 40 min (job 7685682): wrfout byte identical in every pass at both resolutions.
* 1 km 8a100 arm, its own run_a100.pbs on 42fe1a2e (job 7685685): 10 ranks (2 I/O servers, rank order
  0,1,2,3,8,4,5,6,7,9), exit 0, ordinary step 0.19875 s, mean 0.22858 s (20-min window, no history write in it).
* Not run: the 5 km 7-day gate and a 72 h quilted run.

## 21. Dynamics kernel fusion: advance_mu_t, advance_w, advect_scalar vertical (dynfuse, 2026-10-02)

`dynfuse/RESULT.md`. advance_mu_t 3 -> 2 kernels (thread-per-column ww/mu kernel, `dvdxi` -> module scratch
`amt_dvdxi`; t update merged into the wdtn kernel); advance_w 10 -> 4 kernels per call (one thread-per-column kernel
for w update, top w, Thomas sweeps, damping, ph); advect_scalar vert_order 3 face fluxes in-kernel. Bit-identity rule:
a multiply-final value never reaches an add in the same basic block (the backend fuses it into an FMA); such values stay
staged through memory in separate DO loops or come out of IF branches. Edit by Codex to a written spec; its added
explicit data clauses were removed in review. A/B vs 42fe1a2e (7687317/7687318), all wrfout byte identical:
5 km +0.02%, 2.5 km -2.83%, 1 km 4 A100 -3.69%, **1 km 8 A100 -3.15% (0.22871 -> 0.22152 s)**. 7-day 43/43 (7687755).

## 22. Vertical in-kernel fluxes in advect_u / advect_v / advect_w (dynfuse2)

`dynfuse2/RESULT.md`. Same transformation for the three momentum routines. A/B P / dynfuse / dynfuse2 (7688027/7688028),
byte identical: vs dynfuse 2.5 km -0.65%, 1 km 4 A100 -0.63%, 1 km 8 A100 -0.36%, 5 km noise. 7-day 43/43 (7688311).

## 23. Where a steady radiation call goes, 1 km 8 A100 (radprof, job 7687896)

`radprof/RESULT.md`, analyzer `radprof/analyze_rad.py`. Untraced: a radiation call adds 1.46 s (~30 ms/step in the
20-min window). Steady call (rank 1): SW kernels 777 ms (solver `rsw_kg_col` 471 ms, data-movement kernels 118 ms),
LW kernels 512 ms in 6,500 launches (125 chunks of 1,000 columns; several kernels launch 1,024 threads), GPU idle
208 ms (13,044 syncs), then ~110 ms of halo waits for the slowest rank. Options and estimates in the record.

## 24. RRTMG LW chunk size (radlw)

`radlw/RESULT.md`. RRTMG_LW_COLMAX 1024 -> 2048 / 4096 / 8192, all byte identical. 1 km 8 A100 (7688529): 4096 radiation
step -73 ms (-4.4%), mean -0.78%; 1 km 4 A100 (7688883): -160 ms (-5.1%), mean -0.72%, peak memory 31.6 -> 32.4 GB;
2.5 km -0.69%; 5 km noise. 8192 no better. Chosen: 4096. (The 2026-09 "1024 is optimal" sweeps were V100, <= 5 km,
before the RLW2/3 LW restructuring.)

## 25. RAD4 retried (rad4r)

`rad4r/RESULT.md`. Cause of the 2026-09-30 7-day failure (B11, 4/43), from per-line SASS of `spcvmc_sw_gpt`: in the
cloudy branch `sg_zomco = ztauc*zomcc + taucmc*omgcmc` compiled to fma(ztauc, zomcc, round(taucmc*omgcmc)) in B10 (the
product was shared with the next statement) and to fma(taucmc, omgcmc, round(ztauc*zomcc)) in B11. Fix R4F: the
product computed once and used by both statements. In-model oracle (production solver vs RAD4 solver, bitwise, every
call): it flags a deliberate 1-ULP change everywhere, but short windows contain **no cloudy SW g-point layers** (clouds
spin up later), so 20/40-min identity runs cannot test this branch. 7-day oracle (clouds from call 117): fixed **0
mismatches in 2.7e12** outputs; unfixed 1.6e9 mismatches from the first cloudy call, wrfout 4/43 (reproduces B11).
R4F 7-day 43/43 (7688355). Gain small: radiation call -1.7%, 1 km 8 A100 mean -0.52% (the staging kernel costs back
most of the solver's speed-up).

## 26. Combined candidate (combo: dynfuse2 + R4F + LW 4096)

`combo/RESULT.md`. Build faa3ab67. A/B vs 42fe1a2e (7689046/7689047), all byte identical:

| case | 42fe1a2e | combo | change |
| --- | ---: | ---: | ---: |
| 5 km, 4 A100 | 0.07359 | 0.07259 | -1.37% |
| 2.5 km, 4 A100 | 0.14914 | 0.14231 | -4.58% |
| 1 km, 4 A100 | 0.40907 | 0.38686 | -5.43% |
| 1 km, 8 A100 | 0.22914 | 0.21849 | -4.65% |

1 km 8 A100 vs 8 CPU nodes: 1.816x. 7-day 5 km 43/43 (7689048).

## 27. Production install: combo source (commit dd258be8d, build 7689771, 2026-10-02)

* Source commit dd258be8d: dyn_em/module_small_step_em.F, dyn_em/module_advect_em.F, phys/module_ra_rrtmg_sw.F,
  phys/module_ra_rrtmg_lw.F, byte identical to the combo track sources.
* Production tree: `build.42fe1a2e` / `bin.42fe1a2e` archived; the four files installed from HEAD;
  `provenance/SOURCE_REFRESH.txt` asserts every tracked model source equals HEAD dd258be8d (previous manifest kept as
  SOURCE_REFRESH.42fe1a2e.txt). Clean build 7689771 (Cray MPICH): wrf.exe **`b526870f`**, staged in all 7 arms.
  (Hash differs from the incremental combo build faa3ab67.)
* Gate: installed b526870f vs tested faa3ab67, palindrome P F F P, wrfout cmp (jobs 7689773 / 7689774): byte identical
  in every pass at 5 km, 2.5 km, 1 km 4 A100 and 1 km 8 A100; step times equal within 0.2%.
* 1 km 8a100 arm, its own run_a100.pbs on b526870f (job 7689775): 2 quilt servers (rank order 0,1,2,3,8,4,5,6,7,9),
  exit 0, mean step 0.21805 s, ordinary median 0.18959 s.
* 7-day 5 km: 43/43 on the tested combo build (7689048), which the installed binary reproduces byte for byte.
