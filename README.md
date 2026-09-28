### WRF-ARW Modeling System — OpenACC GPU fork  ###

This is WRF v4.8.0 with an OpenACC GPU port. It was developed on NVIDIA V100s (NCAR Casper) and is
now measured on NVIDIA A100s (NCAR Derecho). The driving case since phase 13 is a **real case with
specified lateral boundaries** at 5, 2.5 and 1 km. How to configure, build, run and verify it is in
**[README.GPU.md](README.GPU.md)**. The upstream WRF readme is preserved at the bottom of this file.

#### Current state (2026-09-27, phase 18b)  ####

4 x A100, radiation on (`radt=5`), adaptive dt, whole-step mean. N16 and current are from one
palindrome A/B per case (jobs 7621399, 7621400, 7621401); S2 is from earlier jobs:

| case | phase-17 S2 | phase-18 N16 | **current** (phase 18b) | vs N16 | vs S2 (cross-job) | CPU (ifort, pristine) | 1 GPU node vs CPU |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 5 km, 250x250x60 | 0.29569 s | 0.16112 s | **0.11719 s** | **-27.3%** | -60% | 0.2143 s, 1 node | **1.83x faster** |
| 2.5 km, 500x500x60 | 0.64771 s | 0.32711 s | **0.23642 s** | **-27.7%** | -63% | 0.43278 s, 2 nodes | **1.83x faster** |
| 1 km, 1000x1000x60 | 1.757 s | 1.0643 s | **0.8026 s** | **-24.6%** | -54% | 0.39676 s, 8 nodes | 2.02x slower |

CPU column: Derecho CPU nodes (128 cores, 128 MPI ranks each), same case, same dt (40 / 20 / 8 s)
and same window as the GPU A/B (40 / 40 / 20 simulated minutes from the start, first 3 steps
dropped). 5 km is pristine WRF 4.8.0; 2.5 km and 1 km are pristine WRF 4.7.0 7-day runs
(`/glade/derecho/scratch/srahimi/GPUTesting/{2.5km,1km}/em_real`, window taken from their
`rsl.error.0000`). The 4.7.0 5 km run in the same place gives 0.21112 s over the same window, within
1.5% of 4.8.0.

* At 5 km the 4 x A100 run is **1.83x faster than a 128-core Derecho CPU node** running pristine
  WRF 4.8.0 (ifort, mean step 0.2143 s); over the full 7-day run it took 2,012 s against 3,482 s.
* The current build is **bit identical to N16** at all three resolutions and over the 7-day 5 km
  run, and N16 passed the 7-day verification against the CPU reference.
* Production binaries are built from this branch in `real_case_multires_derecho_build/`; its
  `provenance/SOURCE_REFRESH.txt` records the exact sources and binary. They are staged into 8 of the 9
  arms. `real_case_1km_derecho_4a100` is held on its older binary because its 7-day chain was
  started on it.
* 1 km needs `NVCOMPILER_ACC_POOL_THRESHOLD=100` (set in the shared `environment.sh`); without it
  the per-call scratch of `advect_scalar_pd` / `horizontal_diffusion_s` falls out of the runtime
  pool and the step is ~2.9x slower. Values above 100 are silently ignored.

**Acceptance rule (from 2026-09-27).** A change may differ from the build before it by **at most
1 ULP at first order** — the same inputs through one call, every output the call hands back to
WRF — plus same-binary repeat identity and a 7-day PASS against the CPU reference. "Identical with
FMA contraction off" plus a 7-day PASS is not enough: two such candidates (below) failed the
per-call test by thousands of ULP.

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
| **Noah-MP LSM** | **submodule `phys/noahmp`**: carried as `patches/noahmp_gpu_port/` (port + stages 01–05); `sha256sum -c patches/noahmp_gpu_port/SHA256SUMS.txt` must pass |
| **YSU PBL** | wrapper and scratch pool tracked in `phys/`; the column routine is in **submodule `phys/physics_mmm`**, carried as `patches/ysu_gpu_workspace/` and `patches/ysu_pool_slot_first/` |

`phys/noahmp` and `phys/physics_mmm` are **git submodules**: edits inside them are invisible to
this repository and are lost on a submodule init/update. Always apply and check the carriers in
`patches/` before building, and after any refresh of a build tree.

#### Open items  ####

- **MPI idle is the largest block of the step** (35% of a traced 5 km ordinary step on N16), and
  ~95% of it is waiting for the partner rank, not transfer (intra-node GPU MPI already runs at
  84 GB/s). It shrinks only when per-rank host stalls and serialisation shrink.
- **Multi-GPU scaling has not been re-measured since phase 16** (2->4 GPUs 1.376x then); the 1- and
  2-GPU arms are unrun on the current binary. The 5 km domain keeps 4 A100s only about a third busy.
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

