# Phase 49 PORT: first build + run test (2026-10-20)

Tree = phase 44 COMBINED2 + WRF_HYDRO build config (notes/HYDBUILD.md) + Noah-MP GPU path under WRF_HYDRO
(notes/HYDNMP.md) + hydro coupling/disaggregation/subsurface/overland on the GPU (notes/HYDRT.md).
Build 7890077: `bin/wrf_hydro.exe` sha256 e8302e64f308... (compile rc 0, 0 NVFORTRAN-W, 68/68 libHYDRO objects;
the build script's `nm | grep -q` gate falsely failed under pipefail, gates finished by hand, script fixed).
Test job 7890182 (`infra/test1_hydro.pbs`, runs/7890182): coastal 5 km domain, synthetic Fulldom (AGGFACTRT 5,
1 km routing grid, notes/HYDCASE.md), dt 30 s fixed, 3 h (360 steps), 4 A100 (2x2) unless noted.
T1 = case soil moisture; T1w = soil at saturation (overland + channel flow active).

| check | T1 | T1w |
|---|---|---|
| repeat identity (gpu vs gpu_r2): wrfout + RTOUT/CHRTOUT/HYDRO_RST | byte identical | byte identical |
| hydro routing GPU vs host path (Noah-MP on GPU in both) | **byte identical** (wrfout + hydro files) | **byte identical** |
| Noah-MP GPU vs host (hydro host in both) | differs (Noah-MP device libm; accepted GPU-vs-GPU policy) | differs (streamflow max 0.14 m3/s at 3 h) |
| 1 GPU vs 4 GPU | - | differs (informational, decomposition) |

Timing (mean s/step, median in brackets):

| arm | T1 | T1w |
|---|---:|---:|
| all GPU | 0.1518 (0.1217) | 0.1518 (0.1218) |
| hydro on host, Noah-MP GPU (`HYDRO_GPU_FORCE_HOST=1`) | 0.2216 (0.1913) | 0.2280 (0.1965) |
| both on host (`+NOAHMP_GPU_FORCE_HOST=1`) = upstream behaviour of a WRF_HYDRO build | 0.5026 (0.4718) | 0.5185 (0.4875) |
| all GPU, 1 GPU | - | 0.2082 (0.1512) |

GPU vs upstream hydro build: 3.3x faster per step (T1), 3.4x (T1w). Hydro routing port saves ~70-76 ms/step;
Noah-MP under WRF_HYDRO saves ~280-290 ms/step.

Open: WRF step without hydro on the same case (hydro overhead), profile (tracks/PORT/profile), per-call oracle for
Noah-MP hydro maps, restart continuity, G-prod (tree rebuilt without WRF_HYDRO = production bytes).
