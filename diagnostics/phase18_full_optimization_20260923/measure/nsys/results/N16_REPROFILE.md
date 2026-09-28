# N16 re-profile (2026-09-26)

Binaries: PROF_HEAD 8ccc6294 (HEAD + NVTX), PROF_N16 b7e0f116 (N16 + the same six NVTX files).
Jobs: N2 idle budget 7612797 (first attempt 7612418 on deg0057 failed: nsys "All event sources
failed" on all four ranks, no reports written; resubmitted unchanged); N15-style faults 7612419.
nsys-inflated; rank only.

## Idle budget, ordinary step, ms / rank / step (HEAD from 7602403)

| | 5 km HEAD | 5 km N16 | 2.5 km HEAD | 2.5 km N16 |
| --- | ---: | ---: | ---: | ---: |
| traced step | 238.3 | 221.7 | 448.4 | 379.5 |
| GPU busy | 70.9 | 75.7 | 169.6 | 175.6 |
| idle in MPI | 80.1 | 78.6 | 115.1 | 107.7 |
| idle in host | 58.8 | **39.5** | 125.2 | **54.9** |
| launch + sync + other | 28.5 | 27.9 | 38.4 | 41.4 |

N16 removed 19 ms (5 km) / 70 ms (2.5 km) of host idle; MPI idle is now the largest idle block at
both resolutions (35% / 28%). GPU busy rose ~5 ms: the output map kernel
`noahmpwrfmain_767` costs 5.8 ms (5 km) / 10.0 ms (2.5 km) per step on an all-water domain.

## CPU page faults per rank per ordinary step, 5 km (fault_lines.py)

Total 171.0 (HEAD) -> 126.2 (N16). Remaining groups on N16: cal_deform_and_div 26.9
(module_diffusion_em.f90:824/1012/1229/1248/1249), unresolved PCs 30.7, noahmpwrfmain 27.7
(NoahmpWRFmainMod.tmp.f90:523/665/669), surface_driver 23.0 (module_surface_driver.f90:1551, 3654-3663).

## Explicit copies and prefetches (rank 0, whole run incl. init)

Unchanged by N16: cuMemcpyDtoHAsync 8968 -> 8968, cuMemPrefetchAsync 5282 -> 5288. The per-step
Noah-MP `update host` and the runtime prefetches (handoff §4) are still there.
