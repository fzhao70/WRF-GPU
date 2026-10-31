# Phase 52 RESULT: GPU ports of WSM5 (mp_physics=4) and WSM7 (mp_physics=24) (2026-10-30)

Base: production f01e2f83 build tree (copy in `tracks/PORT/tree/WRFV4.8.0`).

**Outcome (2026-10-31):** user decisions 2026-10-30: GPU-vs-GPU gating accepted (binary B is the GPU reference), oracle
removed from the source, install and commit. Build C = B without the oracle (`tracks/PORT/bin_C`, cf1aae94; output
identical to B for mp 4/24, production physics identical to f01e2f83 on the 5 km gate and the 7-day runs) is installed
as production **65c142a3** (record `INSTALL_65c142a3.md`); the oracle is kept as `tracks/PORT/patches/oracle_wsm{5,7}.patch`
(apply on top of the installed files to restore B). The source hashes and line counts below are those of B (with the
oracle); installed: module_mp_wsm5.F a7d47a44..., module_mp_wsm7.F b0fa0f94..., module_radiation_driver.F 2b1ea6fc....
Code edits by Codex (T1a WSM5 port, T2a WSM7 port, T1b/T2b host harnesses); radiation residency edit by me; every
Codex result checked by `infra/check_port.py` (C1-C12) and by line-level review against the candidate and pristine.

## Gate summary

| gate | what | jobs | verdict |
|---|---|---|---|
| G1 | per-call oracle, CONUS 6 km 1 h, 8 ranks x 75 calls, production flags | 8016858 (WSM5), 8016975 (WSM7) | **NOT <= 1 ULP** (distribution below; lesson 8: user decision) |
| G1b | attribution: same oracle, shared double-rounded exp/log/pow on both sides + no FMA (diagnostic build SM) | 8016991 | **0 ULP in all 600 rank-calls, every field, WSM5 and WSM7** |
| G1c | host-only restructuring harness (port compiled without -acc vs pristine, 3 chunk sizes) | Codex T1b/T2b | WSM5: 0 ULP with -Mnofma (FMA SIMD/scalar contraction otherwise); WSM7: 0 ULP with and without -Mnofma; chunk-size independent |
| G2 | repeat identity (CONUS 1 h) | 8016858, 8016975, 8017001 | PASS: WSM5 10ac68703976 x5 (A5 x3 incl. oracle arm, A, B x2); WSM7 f8fb06122f6c x5 (A x3 incl. oracle arm, B x2) |
| G3 | production unchanged (binary B) | 8017002, 8017001, 8017003, 8017004 | PASS: 5 km 10/10 arms whole-file byte-identical to f01e2f83 (`gates/8017002/g3_compare.txt`); CONUS Thompson 650588bce9c7 and mp28 82875646e1c5 = production; WSM6 8347a6386fec = production; 7-day ocean 43/43, coastal 37/37 byte-identical to the phase 50 f01e2f83 runs |
| G4 | radiation residency on (B) vs off (A) | 8016975 vs 8017001 | PASS: WSM5 10ac68703976 = 10ac68703976, WSM7 f8fb06122f6c = f8fb06122f6c |
| G5 | performance, CONUS 1 h mean s/step | 8016686 (prod), 8017001 (B) | WSM5 1.2583 -> 0.2261 (5.57x), WSM7 2.5143 -> 0.2461 (10.2x); WSM6 0.2360 / 0.2359 |
| G6 | lessons audit | `gates/G6/` | all 8 lessons applied (table below); lesson 8 open |

## Sources and binaries

| file (in `tracks/PORT/tree/WRFV4.8.0/phys/`) | sha256 | vs pristine / production |
|---|---|---|
| `module_mp_wsm5.F` | `a3f5c785dc2b35b240530b0689937e9fc7725ed07b80f1d1c801e1884329bd8d` | pristine `5849cbe0` (= production). 4263 lines: 2348 port + 1915 oracle (byte copies of 7 pristine routines + report code); 69 `!$acc` lines |
| `module_mp_wsm7.F` | `d57a13f3b3c8b08ab1008a117cabfc6ff662cbd853de118d284e2dff7c280a11` | pristine `2124461e` (= production). 6369 lines: 3358 port + 3011 oracle (10 pristine routines); 86 `!$acc` lines |
| `module_radiation_driver.F` | `2b1ea6fcf78c9c2a140b4f11a38e2cc96cc88dd2cea2f97ec541117da3f90fb0` | production `aaffaf43`; +5/-1 lines: mp_physics 4 and 24 added to `residency_supported` (line 1418) |

Patches: `tracks/PORT/patches/*.patch` (wsm5/wsm7 vs pristine, radiation vs production). Copies: `tracks/PORT/src_versions/`.
Pre-edit hashes: `orig/SHA256_before_edit.txt`. Starting candidates: `candidates/` (1624e24a, a02692c9).

| binary | sha256 | content | build |
|---|---|---|---|
| `tracks/PORT/bin_A5/wrf.exe` | 1778fae3... | WSM5 port | 8016793 |
| `tracks/PORT/bin_A/wrf.exe` | 07a56b2b... | WSM5 + WSM7 ports | 8016912 |
| `tracks/PORT/bin_B/wrf.exe` | **282415da3e693cbe9e282212ebcc78c0a140511aef24b129d06427cff6d48f9a** | A + radiation residency (final candidate) | 8016978 |
| `tracks/SM/bin/wrf.exe` | d4592715... | DIAGNOSTIC ONLY: A with shared math + nofma in the two WSM files (`infra/samemath_variant.py`) | 8016974 |

## Structure of the ports (both schemes, WSM6 design)

* wrapper `wsm5`/`wsm7`: PRESENT() and radar flags on the host; balanced j-chunks with a fixed padded column count
  (WSM6 formulas, nck_target 2e6 / 1e6); `ALLOCATABLE, SAVE` chunk buffers resized only on a size change; pack, pad,
  core, unpack, t_rad = th*pii materialized in its own kernel (the pristine REAL round trip), device effective radii,
  unpack with the pristine clipping; one `!$acc wait(1)` (marked WSM_END_WAIT) before the host radar block.
* core `wsm52D_flat` / `wsm72D_flat`: thin wrapper owning module scratch (`wsm5_scr*`, `wsm7_scr*`, enter data create,
  wait + exit data delete on resize) and a body whose former automatic arrays (48 / 88) are explicit-shape dummies.
  Core statements are textually the pristine ones except: PRESENT pairs -> host logicals, (i,lat) -> (i),
  VREC/VSQRT -> `sqrt((1.0/den)*den0)`, WSM5 xal/xbl arrays -> private scalars (verified by diff).
* sedimentation `nislfv_rain_plm` (+`_plm6` in WSM7): one thread per column, GOTO -> bounded loop with the same pass
  order, slopes inlined with the pristine formulas, explicit loops instead of array syntax (no device malloc).
* 41 (WSM5) / 42 (WSM7) kernels, all `async(1)`; 0 device malloc/free; no device routines; no register spills (WSM7
  PLM 148-153 registers, stack 0).
* oracle: `WSM_ORACLE=1` -> `wsm5`/`wsm7` (RECURSIVE) waits, copies inputs, re-enters itself with the oracle disabled
  (the normal GPU path, unchanged), runs the pristine `*_orc` copies on the host, writes `wsm<N>_oracle_rank<r>.txt`
  (per field: ULP histogram, max ULP, worst element; per call: activity). Off: one logical test per call.

Cold-radius fix (carried by both candidates, kept): effective radii use temperature reconstructed from the stored
potential temperature (t_rad = th*pii in a separate kernel), exactly as the pristine wrapper builds t1d. The earlier
August candidate used the in-core temperature, which differed by rounding and moved RE_SNOW by ~10 ULP in cold columns
(`microphysics_1_4_6_24/wsm5_cold_radius_fix/source_SC_SCH_cold_re_snow_diff.json`). Relative to pristine it changes
nothing; it restores the pristine operation boundary (G1b: re_snow 0 ULP).

## G1: oracle distribution with production flags (CONUS 6 km, 1 h, 8 ranks, 75 calls each)

Moist case: up to qc 2.1e-3, qr 3.9e-3, qs 7.3e-3, qg 3.0e-3, qh 2.4e-3 kg/kg; rainncv up to 0.86 mm/step; graupel and
hail reach the ground. Full tables: `runs/8016858/a5_wsm5_orc/oracle_summary.txt`, `runs/8016975/a_wsm7_orc/oracle_summary.txt`.

| field | WSM5 max ULP | WSM5 rank-calls >1 ULP | WSM7 max ULP | WSM7 rank-calls >1 ULP |
|---|---|---|---|---|
| th | 3 | 474/600 | 2 | 493/600 |
| q | 23 | 600/600 | 113 | 600/600 |
| qc, qr, qi, qs (qg, qh) | up to 8.2e8 (0 vs 1e-9-size values: threshold flips) | 378-600/600 | up to 8.1e8 | 288-600/600 |
| rain / rainncv | 11456 / 40372 (values ~1e-15..1e-20 mm) | 350 / 401 | 11225 / 11224 | 325 / 367 |
| re_cloud / re_ice / re_snow | 87961 / 8.4e6 / 1.1e7 (background vs active radius flips) | 592 / 600 / 347 | same pattern | 593 / 600 / 348 |
| all elements | 99.7% bit-equal, 0.12% 1 ULP, 0.18% >1 ULP | | 99.5% bit-equal, 0.14% 1 ULP, 0.39% >1 ULP | |

Attribution (G1b, diagnostic build SM, job 8016991): with exp/log/** evaluated by one shared double-then-round function
on both the GPU and the host copy, and -Mnofma / -gpu=nofma for the two files, **every field of every rank-call is
0 ULP** (WSM5 3.07e10 and WSM7 3.77e10 elements, same moist CONUS hour). The production-flag differences are therefore
entirely device-vs-host libm and FMA contraction; no porting error, no stale-value or by-reference miscompile.
G1c adds that the pristine HOST code is itself not bit-reproducible across tile widths under the production host flags
(WSM5 saturation exponent `exp(logtr*a+b*(1.-tr))` is contracted differently in SIMD lanes and the scalar remainder;
`tracks/PORT/harness_wsm5/REPORT.md`), so a bitwise host reference does not exist for WSM5 even on the CPU.

## G5 performance (CONUS 6 km, 8 A100, 1 h, 72 steps; prod = f01e2f83 job 8016686, A/B = this phase)

| mp | prod mean | A mean (no residency) | B mean | B / prod | prod ord. median | B ord. median | B radiation step | GPU mem peak B |
|---|---|---|---|---|---|---|---|---|
| WSM5 (4) | 1.2583 | 0.2555 | **0.2261** | 0.180 (5.57x) | 1.1872 | 0.1448 | 1.123 | 19.4 GB |
| WSM7 (24) | 2.5143 | 0.2746 | **0.2461** | 0.098 (10.2x) | 2.4627 | 0.1653 | 1.146 | 21.1 GB |
| WSM6 (6) ref | 0.2360 | - | 0.2359 | 1.00 | 0.1552 | 0.1548 | 1.133 | 19.5 GB |
| Thompson (8) | 0.2484 | 0.2479 | 0.2483 | 1.00 | 0.1670 | 0.1670 | 1.132 | 21.4 GB |

Residency (lesson 6) is worth -11.5% (WSM5) and -10.4% (WSM7) of the mean step (radiation step 1.41 -> 1.12 s).
WSM5 on the GPU is now cheaper than WSM6 (ordinary step 0.145 vs 0.155 s), WSM7 costs +0.010 s over WSM6. nsys not run.

## G6 lessons audit (final sources; checker output `gates/G6/check_wsm5.txt`, `check_wsm7.txt`: CHECK PASS)

| # | lesson | WSM5 evidence | WSM7 evidence |
|---|---|---|---|
| 1 | balanced chunks + padded ncolc | module_mp_wsm5.F:320-327 formulas, padding kernels :388, :401 (C10) | module_mp_wsm7.F:408-414, padding :480, :495 (C10) |
| 2 | persistent scratch | wrapper `ALLOCATABLE, SAVE` buffers; module `wsm5_scr3d/2d/1d/i1d/l1d` (:73-75), enter data create :609, wait + exit data delete :600-602; C4 no local copied per launch, C5 guarded (de)allocations | `wsm7_scr3d3/3d4/2d/1d/i1d/l1d` (:92-97), wait + exit data delete :679-681, enter data create :691; C4, C5 |
| 3 | one queue | 41/41 kernels async(1) (C2); one WSM_END_WAIT wait (:482-483); other waits only before resize (C3); no update host/self; G1b proves no host-device race | 42/42 (C2); :588-589 (C3) |
| 4 | constants declare + update | declare :59, update device :2271 in wsm5init; all 47 SAVE constants (C11; rslopeg* added) | :78 / :2494; 79 constants (C11) |
| 5 | radii on device, radar host, PRESENT host | effectRad_wsm5_flat :2303 per chunk; radar after the end wait; PRESENT -> l_snow/l_radar :194-198 | effectRad_wsm7_flat :3553; l_snow/l_graupel/l_hail :163-165 |
| 6 | radiation residency | mp 4 added, G4 byte-identical | mp 24 added, G4 byte-identical |
| 7a | byref store-call-store | scan_byref.py 0 candidates (C7); no device callees (C12) | same |
| 7b | stale loop-carried local | no routine-seq callees (C12), so the HAILCAST pattern cannot occur; loop-carried PLM scalars (kb, kt, zsum, qsum, precip) verified by G1b 0 ULP over 600 rank-calls with active sedimentation | same (PLM and PLM6) |
| 7c | device malloc from array sections | 0 malloc/free calls in 45 device functions of the built object (C6 + `gates/G6/sass_tree`) | 0 in 46 (the August candidate had 14 in PLM6/slope_snow) |
| 7d | grid% in kernels | not applicable (no derived types in the module) | same |
| 8 | <= 1 ULP vs host | NOT met with production flags (G1); 0 ULP with shared math + nofma (G1b) | same |

## Decisions (taken 2026-10-30: 1 accepted; 2 oracle removed, kept as patches)

1. Lesson 8: GPU vs host is not <= 1 ULP per call under production flags (libm + FMA only, proven by G1b). Accept
   GPU-vs-GPU gating for WSM5/WSM7 (as for Thompson, MYJ, MYNN), or not.
2. The oracle stays in the production source (env switch, zero cost when off) as requested: +1915 / +3011 lines of
   pristine copies, and `wsm5`/`wsm7` are now RECURSIVE (oracle re-entry). Keep, or move behind a macro.

## Not covered / notes

* Not run: 7-day or restart with mp 4/24, nested domains (buffers would be re-allocated on every call when nests
  alternate tile sizes, as for WSM6), radar reflectivity (`do_radar_ref=1`, unchanged host code after the end wait), nsys.
* The 5 km cases are dry: the wsm5/wsm7 oracle arms there (gate 8017002) are trivially 0 ULP (no hydrometeors).
* Codex: T1a 01a18dfd-8540-7b10-92db-7a245ee16fe0, T2a 01a18e07-14c6-7132-81d4-3580c4f7beef, T1b
  01a18e07-14c6-7fb3-aeed-c2d4fa9efa3b, T2b 01a18e1b-27bc-7b11-a35c-2ab5f8f391eb; no file deleted (manifests in
  `codex/`); T2b's first build used the site TMPDIR (/glade/derecho/scratch/fzhao/tmp) for compiler scratch before it
  pinned TMPDIR inside its folder.
* Disk: the folder holds 211 GB, mostly CONUS 1 h wrfout kept in `runs/*/<arm>/out` (176 GB) and 5 km gate outputs (31 GB); safe to delete after review.

## Decision (user, 2026-10-30)

GPU-vs-GPU gating accepted for WSM5 and WSM7 "for now" (lesson 8): the GPU-vs-host differences are explained by device libm and FMA contraction (G1b: 0 ULP in all 600 rank-calls with matched math and no FMA). Later changes to these schemes are gated against binary B (per-call <= 1 ULP GPU vs GPU, repeat identity, 7-day production identity). Open: whether the oracle code stays in the production source (recommended: no; keep it as a patch in this folder).
