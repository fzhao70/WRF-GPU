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
