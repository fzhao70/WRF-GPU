# Phase 38 TH2: surface-driver TH2 loop on the GPU (2026-10-12) — track only, NOT installed

Target: `TH2 = T2*(1.E5/PSFC)**RCP` in the Noah-MP branch of `surface_driver` (compiled `module_surface_driver.f90:3771`
in 54f923a7). It was the largest ordinary-step CPU page-fault source: 16 (CONUS) / 18 (ocean) faults and
1.8 / 2.1 ms of fault-containing GPU idle per step (`../uvm/RESULTS.md`, job 7803208).

## Why it was on the host

The host loop was kept on purpose. Phase 18 track HRD v1 put this loop on the device, and TH2 then differed from the
reference by 1 ULP at 85 points (device powf against host powf). Bit identity was required at the time, so HRD v2
moved the loop back to the host. Its comment in 54f923a7 (`phys/module_surface_driver.F:3946-3947`) says: "GPU PORT
(HRD): TH2 stays on the host. Device powf differs from host powf in the last bit". T2 and PSFC are device-resident, so
this host loop faults their pages to the host on every step. The policy was changed later (2026-09-27) to accept
<=1 ULP, but the loop was never ported again.

## Sites (all `sf_surface_physics` branches that compute TH2), 54f923a7 source

| branch | location | state in 54f923a7 | action |
|---|---|---|---|
| Noah-MP (4) | `module_surface_driver.F:3948-3952` | host loop; T2/PSFC computed on the device just before it | **ported** |
| Noah-MP + urban 1 / urban 2,3 | `:3976`, `:4000` | host urban loops (many fields), only when `sf_urban_physics>0` | unchanged (urban = 0 in all three cases) |
| Noah LSM (2) | `SFCDIAGS` (`module_sf_sfcdiags.F:59-89`) | already a device loop | none |
| P-X (7) | `:4289` | whole branch on the host (PXLSM computes T2 on the host; 0 `$acc` in `module_sf_pxlsm.F` or in `:4196-4292`) | unchanged. Porting only TH2 here would move the faults to the device, not remove them |
| CLM | `:4542` | host branch (`module_sf_clm.F` 0 `$acc`) | unchanged |
| RUC | `SFCDIAGS_RUCLSM` | host (0 `$acc`) | unchanged |

TH2 readers: the obs-nudging `tratx` loop (`:2912`, already a device loop, active only with obs nudging),
`fddagd` (only with `grid_sfdda`), and the diagnostics modules. `module_pbl_driver.F` mentions TH2 only in a comment.
None of these is active in the three gate cases, so TH2 is output only there. The field comparison below confirms this.

## Change (track `tracks/T1/tree/WRFV4.8.0`, diff `logs/T1.diff`)

`phys/module_surface_driver.F:3946-3948`: the comment is replaced and one directive is added before the loop:
`!$acc parallel loop gang vector collapse(2)`. The loop body is unchanged and uses CUDA powf (no host libm). The
`-Minfo` output (`tracks/T1/logs/build.7803720/compile.log`) shows `3769, Generating NVIDIA GPU code` and
`3770, !$acc loop gang, vector(128) collapse(2)`.

The tree was copied from `real_case_multires_derecho_build/build/WRFV4.8.0`, and the sha256 lists of all 9155 files
were identical before the edit (`logs/src_tree.sha256` = `logs/track_tree.sha256`).

Build job **7803720** (`infra/build.pbs`, a repointed copy of the conus_perf_attribution build script): rc 0. The T1
`wrf.exe` sha256 is `5dd87606...` (`tracks/T1/bin/SHA256SUMS`). The base is production `54f923a7` (`base/wrf.exe`,
sha-checked inside the job).

## Gates: job 7803764 (`infra/ab.pbs`; 8 A100 4x2, quilted, deg0069/deg0071)

| case | base md5set | T1 md5set (all repeats) | T1 repeat identity | variables byte-identical | TH2 differing points (frame) | max ULP |
|---|---|---|---|---|---|---|
| ocean 1 km WSM6, 20 min | 2f854bc93700 (x4) | 10454a000a81 (x4) | yes | 278 / 279 | 1664 / 998001 (20 min) | **1** |
| coastal 1 km, 20 min | f68b1ba9ee3e (x2) | fa3c828dd933 (x2) | yes | 278 / 279 | 831 / 998001 (20 min) | **2** (4 points) |
| CONUS 6 km, 2 h | f2b053fee22b (x4) | 7a3035bb6335 (x4) | yes | 280 / 281 | 2825 (1 h), 2657 (2 h) / 902071 | **2** (380, 328 points) |

Sources: `runs/7803764/results.txt` and `runs/7803764/cmp_{ocean,coast,conus}_base_T1.txt`. The comparison is
base_r1 against T1_r1, every variable and every frame (`infra/cmp_wrfout.py`, comparison job 7804339). TH2 at frame 0
is identical. All other variables are byte-identical in every frame, including T2 and PSFC. Each TH2 difference is
therefore a first-order difference, taken from the same inputs in the same step. No prognostic field changes.

### Where the 2 ULP comes from (`analysis/th2_ulp_frame1.txt`, `analysis/th2_powulp.txt`)

TH2 was recomputed from the identical T2 and PSFC with `p = fp32((1e5/PSFC)**RCP)`, rounded once to fp32, and with
p+-1 and p+-2 ULP:

- Every differing point is explained by host and device powf differing by **exactly 1 ULP**. No point needs 2 ULP of
  pow. The table pairs (TH2 ULP, pow ULP) are: ocean {(1,1): 1664}; coast {(1,1): 827, (2,1): 4}; CONUS frame 1
  {(1,1): 2445, (2,1): 380}, frame 2 {(1,1): 2329, (2,1): 328}.
- The multiplication by T2 turns 1 ULP of pow into 1-2 ULP of TH2. pow is in [1,2), T2 is in [256,512), so 1 ULP of
  pow equals T2/256, about 1.13-1.2 ULP of TH2, and rounding gives 1 or 2.
- Host and device are equally accurate. Both are within 1 ULP of the correctly rounded `T2*(1e5/PSFC)**RCP` (max 1)
  at all points in all cases. For example, at coast point 725539 the exact value is 301.16562, the host gives
  301.16565 and the device gives 301.1656.
- The phase-18 result ("TH2 device powf = exactly 1 ULP", 5 km) is the same mechanism. That case simply had no point
  where the amplification produced 2.

## Timing: palindrome on the same allocation, untraced, 147 steps per run (ord = steps < 3x median)

| case | runs b/T1 | ordinary-step median, base | T1 | change | spread (max-min)/median, base / T1 |
|---|---|---|---|---|---|
| ocean 1 km | 4/4 | 0.17563 s [0.17552-0.17577] | 0.17292 s [0.17278-0.17305] | **-1.54 % (-2.70 ms)** | 0.14 % / 0.16 % |
| coastal 1 km | 2/2 | 0.18286 s | 0.18014 s | **-1.49 % (-2.73 ms)** | 0.09 % / 0.02 % |
| CONUS 6 km | 4/4 | 0.20750 s [0.20738-0.20761] | 0.20552 s [0.20519-0.20575] | **-0.96 % (-1.98 ms)** | 0.11 % / 0.27 % |

Mean step: ocean -1.32 %, coast -1.30 %, CONUS -0.58 %. The base and T1 ranges do not overlap. The time saved matches
the 1.8-2.1 ms of fault idle that the UVM trace attributed to this loop. Source: `analysis/timing_7803764.txt`.

## Verdict

Performance passes: about -1.5 % (1 km) and -1.0 % (CONUS) on the ordinary step. Repeat identity passes. No variable
other than TH2 changes. Bit identity with 54f923a7 fails, as expected.

The ULP gate passes literally only for ocean (max 1). Coast and CONUS reach **2 ULP in TH2** at 4 and 380 points.
That 2 ULP comes from a 1-ULP powf difference amplified by T2/256 in the final multiplication, and both binaries stay
within 1 ULP of the exact result. TH2 is output-only in these configurations. The user must decide whether this
counts as passing (the pow is <=1 ULP, and TH2 is a diagnostic that nothing reads). No CUDA-math formulation can
guarantee <=1 ULP against host powf, because any 1-ULP difference in pow can show up as 2 ULP in TH2. Not installed.
The 7-day gate has not been run.

## Files

`infra/{build.pbs, ab.pbs, cmp.pbs, cmp_wrfout.py, th2_ulp.py, th2_powulp.py}`; `logs/{T1.diff, build_T1.pbs.log,
ab.pbs.log, cmp_7803764.pbs.log, *.sha256}`; `runs/7803764/` (kept wrfout for r1 of each case/label in `*/out/`).
