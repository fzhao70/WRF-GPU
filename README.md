### WRF-ARW Modeling System — OpenACC GPU fork  ###

This is WRF v4.8.0 with an OpenACC GPU port. It was developed on NVIDIA V100s (NCAR Casper) and is
now measured on NVIDIA A100s (NCAR Derecho). The driving case since phase 13 is a **real case with
specified lateral boundaries** at 5, 2.5 and 1 km. How to configure, build, run and verify it is in
**[README.GPU.md](README.GPU.md)**. The upstream WRF readme is preserved at the bottom of this file.

#### Current state (2026-09-28, phase 19)  ####

4 x A100 per node, radiation on (`radt=5`), adaptive dt, whole-step mean. Phase 18b and phase 19
are from one palindrome A/B per case (jobs 7624861, 7624862, 7624863); N16 from jobs 7621399-401:

| case | phase-18 N16 | phase 18b | **current** (phase 19) | vs 18b | CPU (ifort, pristine) | GPU vs CPU |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| 5 km, 250x250x60 | 0.16112 s | 0.11715 s | **0.08187 s** | **-30.1%** | 0.2143 s, 1 node | 1 GPU node **2.62x faster** |
| 2.5 km, 500x500x60 | 0.32711 s | 0.23645 s | **0.16424 s** | **-30.5%** | 0.43278 s, 2 nodes | 1 GPU node **2.64x faster** than 2 CPU nodes |
| 1 km, 1000x1000x60 | 1.0643 s | 0.8014 s | **0.6419 s** | **-19.9%** | 0.39676 s, 8 nodes | 1 GPU node 1.62x slower than 8 CPU nodes |
| 1 km on **2 GPU nodes** (8 A100) | | | **0.32550 s** | | 0.39676 s, 8 nodes | **1.22x faster** than 8 CPU nodes |

CPU column: Derecho CPU nodes (128 cores, 128 MPI ranks each), same case, same dt (40 / 20 / 8 s)
and same window as the GPU A/B (40 / 40 / 20 simulated minutes from the start, first 3 steps
dropped). 5 km is pristine WRF 4.8.0; 2.5 km and 1 km are pristine WRF 4.7.0 7-day runs
(`/glade/derecho/scratch/srahimi/GPUTesting/{2.5km,1km}/em_real`, window taken from their
`rsl.error.0000`). The 4.7.0 5 km run in the same place gives 0.21112 s over the same window, within
1.5% of 4.8.0. The 1 km 8-A100 row is its own 20-minute run (job 7629344; 4 A100 same script
0.64412 s, job 7629345: 1.98x from 4 to 8 GPUs across 2 nodes).

* The phase-19 build is **byte identical to phase 18b** at all three resolutions and over the 7-day
  5 km run (43/43 wrfout, job 7624864); phase 18b is byte identical to N16, which passed the 7-day
  verification against the CPU reference. The 7-day 5 km run took 1,448 s (18b 2,012 s; CPU node 3,482 s).
* Production `wrf.exe` `21d319b2` is built from this branch in `real_case_multires_derecho_build/`
  (`provenance/SOURCE_REFRESH.txt` records the exact sources) and staged into all 7 arms:
  5 km 1/2/4 A100, 2.5 km 2/4 A100, 1 km 4 A100 and 1 km 8 A100 (2 nodes,
  `real_case_1km_derecho_8a100`, `nproc 4x2`, `--map-by ppr:4:node`).
* 1 km needs `NVCOMPILER_ACC_POOL_THRESHOLD=100` (set in the shared `environment.sh`); without it
  the per-call scratch of `advect_scalar_pd` / `horizontal_diffusion_s` falls out of the runtime
  pool and the step is ~2.9x slower. Values above 100 are silently ignored.

**Acceptance rule (from 2026-09-27).** A change may differ from the build before it by **at most
1 ULP at first order** — the same inputs through one call, every output the call hands back to
WRF — plus same-binary repeat identity and a 7-day PASS against the CPU reference. "Identical with
FMA contraction off" plus a 7-day PASS is not enough: two such candidates (below) failed the
per-call test by thousands of ULP.

#### What phase 19 did  ####

Every item byte identical; each A/B'd alone (5 km / 2.5 km mean step), then combined (COMB2).

| step | change | 5 km / 2.5 km | status |
| --- | --- | ---: | --- |
| IPC | `acc_init` before `MPI_Init` (`main/module_wrf_top.F`). Open MPI enables its CUDA-IPC (NVLink) transport only if a CUDA context exists at `MPI_Init`; every halo had been staged through pageable host memory in 32 KB chunks | -21.1% / -20.1% | installed |
| NMHOST | Noah-MP capability scan, 11 per-step tile copies and `ACC_*` zeroing on the device (they migrated 3.7 + 2.2 MB of managed pages per step); carrier stage 06 | -5.5% / -4.3% | installed |
| YSU2 | phase-18 staged YSU plus a rounded `5*ust3`: the old 2-ULP `delta` was one FFMA contraction; oracle 0 ULP on all outputs; carrier `patches/ysu_staged_phase19/` | -3.4% / -7.4% | installed |
| HALO | one fused pack/unpack kernel per exchange (RSL_LITE); MPI skipped for exchanges with no fields | -2.8% / -1.3% | installed |
| RADCP | SW cloud optics per g-point | -0.3% / -0.2% | installed |

Record: `diagnostics/phase19_idle_optimization_II_20260927/RESULTS.md` (plan: `PLAN.md` there).

#### What phase 18 did  ####

| step | change | 5 km mean step | status |
| --- | --- | ---: | --- |
| R-LW / R-SW | RRTMG LW and SW spread over g-points and layers | -36.7% (vs S2) | installed |
| N8 | YSU scratch pool column-fastest | -3.9% | installed |
| N16 | Noah-MP state and output maps + six surface-driver loops on the device together | -8.4% | installed |
| HRD | Noah-MP zero-land tiles stop prefetching every input to the host each step; input-map accumulator/option loops and surface diagnostics on the device | -15.3% | installed |
| CDD | ten `cal_deform_and_div` edge loops on the device (also fixes an N16 host/device ordering race) | -3.5% | installed |
| SER | OpenACC sync queue merged into queue 1 (fixes the stream race behind phase-16 stage 2b), then batched routine-exit drains | ~-0.5% | installed |
| RAD13 + H2 | LW descriptor-free wrappers, McICA setup and ozone interpolation on the device; the bit-identical clear-sky part of a fused SW solver | -5.7% (RAD13 alone); H2 a further -2.5%  | installed |
| rejected | fused cloudy-sky SW solver (up to 4,068 ULP in `RTHRATENSW`), staged YSU kernel (`delta` 2 ULP), lagged host RRTMG (host contention +28.3%) | | documented, not installed |

Record: `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md` (§12–13).

Earlier phases, in one line each (all bit identical, directives only): phases 14–15 ported the
host-only boundary/tendency routines and residual host touches (ordinary step 0.46448 -> 0.17637 s,
-62%); phase 16 made the dycore and the halo unpack asynchronous (-7.5%); phase 17 ported the
cumulus guard, `cal_cldfra1`, four radiation-driver loops and the McICA wrappers (-7.3% mean).

#### What is ported  ####

| Component | Where the code lives |
| --- | --- |
| EM dycore, periodic and specified lateral boundaries, 2-D Smagorinsky, `advect_scalar_pd` | tracked in `dyn_em/`, `share/` |
| Asynchronous dycore and halo unpack (queue 1; the sync queue is merged into it) | tracked in `dyn_em/`, `share/`, `external/RSL_LITE/`, `main/module_wrf_top.F` |
| Microphysics: Kessler, WSM5, WSM6, WSM7 | tracked, except the WSM6 effectRad change: `patches/physics_mmm_wsm6_effectRad_openacc.patch` |
| RRTMG longwave + shortwave, full chain | tracked in `phys/` |
| Revised MM5 surface layer, `sst_skin`, `sst_update`, surface driver | tracked in `phys/` |
| Slab and Noah LSM | tracked in `phys/` |
| **Noah-MP LSM** | **submodule `phys/noahmp`**: carried as `patches/noahmp_gpu_port/` (port + stages 01–06); `sha256sum -c patches/noahmp_gpu_port/SHA256SUMS.txt` must pass |
| **YSU PBL** | wrapper and scratch pool tracked in `phys/`; the column routine is in **submodule `phys/physics_mmm`**, carried as `patches/ysu_gpu_workspace/`, `patches/ysu_pool_slot_first/` and `patches/ysu_staged_phase19/` |

`phys/noahmp` and `phys/physics_mmm` are **git submodules**: edits inside them are invisible to
this repository and are lost on a submodule init/update. Always apply and check the carriers in
`patches/` before building, and after any refresh of a build tree.

#### Open items  ####

- **The fixed per-step cost limits 4-GPU speed at 5 km.** Ordinary step 1/2/4 A100 0.1397 / 0.0906 /
  0.0701 s (2->4 only 1.29x); about 42 ms per step does not shrink with GPU count (kernel launches,
  syncs, tiny kernels). 2.5 km scales 1.74x from 2 to 4 A100; 1 km 1.98x from 4 to 8 across 2 nodes.
  After the IPC fix `MPI_Wait` is ~6 ms of a 70 ms clean 5 km ordinary step; GPU busy is 73%.
- **Radiation is the largest GPU cost** (~26% of the 5 km mean step): SW solver 59 ms and LW
  ~60 ms per call. The lever is the SW total-sky solver under the 1-ULP oracle.
- **No real-case domain with land has run.** All three real-case domains are open water, so Noah-MP
  land physics has not run on the GPU in the real case.
- **The cloud excess against the older reference is the WRF version**, not the port: 4.7.0som ->
  4.8.0 raises QCLOUD +55.1%; the port adds +0.61%.

#### Upstream WRF defects found and fixed here  ####

These are bugs in stock WRF v4.8.0, surfaced by gates built for the port. Each fix changes
behaviour **only where upstream was undefined**.

**1. The YSU wrapper writes uninitialized memory into `RQCBLTEN` / `RQIBLTEN`**
(`phys/module_bl_ysu.F`). `qctnp`/`qitnp` are written only inside `if(f_qc)`/`if(f_qi)`, but the
wrapper scatters its never-initialized staging arrays into the tendencies unconditionally, so any
configuration without cloud water or cloud ice (e.g. Kessler, `em_tropical_cyclone`) receives stack
garbage (observed `0x000000000E304230` where 0.0 was expected). Fix: zero the qc/qi staging before
the call in both the GPU and host paths. Found by `phys/ysu_gpu_oracle/run_wrapper_oracle.sh`.

**2. `get_pblh` can read past the top of the column** (`phys/physics_mmm/bl_ysu.F90`). The
lowest-500 m search `do while (zw1d(k) .le. 500.)` has no upper bound. Fix: `if (k .ge. kte) exit`,
which preserves every column that terminated normally before.

#### Where the detail lives  ####

[README.GPU.md](README.GPU.md) (build, run, verify — read it before running anything),
[UNIVERSAL_PORT_GATE.md](project_docs/reviews/UNIVERSAL_PORT_GATE.md) (what a port must prove),
[BENCHMARKS.md](project_docs/BENCHMARKS.md) (how to measure without fooling yourself).

| Phase | Record |
| --- | --- |
| 14–15 — host-only BC/tendency routines, UVM fault attribution | `diagnostics/phase14_hotspot_20260917/RESULTS.md`, `diagnostics/phase15_uvm_attrib_20260918/PORT_RESULTS.md` |
| 16 — asynchronous execution | `diagnostics/phase16_async_overlap_20260919/RESULTS.md` |
| 17 — three resolutions, surface-driver port | `diagnostics/phase17_surface_driver_port_20260920/SESSION_2026-09-22_PHASE17.md`, `real_case_{5km,2.5km}_derecho_4a100/VERIFICATION.md` |
| 18 — full optimization | `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md`, `SESSION_2026-09-27_PHASE18B_HANDOFF.md` |

Only markdown records and small result packets under `diagnostics/` are tracked; run trees,
binaries and profiles are not (see `.gitignore`).

---

### Upstream WRF-ARW Modeling System  ###

We request that all new users of WRF please register. This allows us to better determine how to support and develop the model. Please register using this form:[https://www2.mmm.ucar.edu/wrf/users/download/wrf-regist.php](https://www2.mmm.ucar.edu/wrf/users/download/wrf-regist.php).

For an overview of the WRF modeling system, along with information regarding downloads, user support, documentation, publications, and additional resources, please see the WRF Model Users' Web Site: [https://www2.mmm.ucar.edu/wrf/users/](https://www2.mmm.ucar.edu/wrf/users/).
 
Information regarding WRF Model citations (including a DOI) can be found here: [https://www2.mmm.ucar.edu/wrf/users/citing_wrf.html](https://www2.mmm.ucar.edu/wrf/users/citing_wrf.html).

The WRF Model is open-source code in the public domain, and its use is unrestricted. The name "WRF", however, is a registered trademark of the University Corporation for Atmospheric Research. The WRF public domain notice and related information may be found here: [https://www2.mmm.ucar.edu/wrf/users/public.html](https://www2.mmm.ucar.edu/wrf/users/public.html).

