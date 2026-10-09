# tracks/CU result (2026-10-08): cumulus GPU ports vs the NVHPC by-reference lost-store bug

Base = production 78e0a820 (`base/bin`, `base/tree`). No patch, nothing installed, no git.

## Verdict

| scheme | verdict | evidence (details below) |
|---|---|---|
| old Tiedtke (cu=6) | **NOT AFFECTED** | Test A: VALUE build byte identical to 78e0a820 in all 6 tk gates (dry, moist, wet x ocean/coast). Test B: VALUE device = base device bitwise in all 24 case-steps. With one shared math library on host and device, host (FMA off) = GPU (nofma) **bitwise, 0 columns in all 24 case-steps**. |
| KF-Eta (cu=1) | **NOT AFFECTED** | Test A: kf dry ocean, moist coast, wet coast byte identical. Test B: VALUE = base on device. With shared math, host = GPU bitwise, 0 differing values in 17,252 firing columns. |
| BMJ (cu=2) | **NOT AFFECTED** | Test A: bmj dry ocean, wet coast byte identical. Test B: VALUE = base on device (port outputs byte identical). With shared math, host = GPU only if the device port is compiled `-Mnovect` (or `-O1`/`-O0`). The rest is the vectorizer reordering reductions, not the lost store (details below). |

This agrees with tracks/SCAN (BUG.md/SCAN.md): the static scan finds 0 triggering sites in these three files. The
Tiedtke cuadjtq calls pass a local scalar copy `tt=pt(jl,kk)` (SCAN case C01, safe). KF-Eta callers reload after
tpmix2/dtfrznew (F05-F07).

**Phase 27/24 explanations, re-checked:**
* Tiedtke: phase 27 found 354-47,859 host-vs-GPU differing columns per case-step and blamed libm/FMA. That is
  **confirmed**. I reproduced the same counts exactly (wet coast step 2: 47,859; wet ocean step 1: 354). Replacing
  exp/log/tan with one double-then-round implementation on both sides brings the count to 0.
* KF-Eta: phase 24 blamed libm. **Confirmed** the same way: 0 differences with shared math.
* BMJ: phase 24 blamed libm plus host SIMD summation order. Correction: on the device the remaining part is the
  **device** vectorizer (reduction reordering at -O2), not libm alone. It is not a correctness defect of the lost-store kind.

## Test A: WRF gates (5 km, 4 A100, 600 s, dt 40 s, history every step, IOFIELDS RAINCV/PRATEC/R*CUTEN)

VALUE build `bin_value/wrf.exe` **5474bd3b** (build job 7766142, tree `tree/` = base + VALUE dummies, declarations
only):
* `module_cu_tiedtke.F`: `tlucua`/`tlucub`/`tlucuc` take `tt`, `jl` by VALUE.
* `module_cu_kfeta.F`: every scalar INTENT(IN) dummy gets VALUE in TPMIX2, DTFRZNEW, CONDLOAD, PROF5, TPMIX2DD and ENVIRTHT. These are the only `routine seq` helpers; the file has no functions.
* `module_cu_bmj.F`: TTBLEX `PLX,PRSMID,RDPX,RDTHEX,THESP` by VALUE.

| comparison | jobs | result (`logs/cmp/`) |
|---|---|---|
| base 78e0a820 vs VALUE, 13 arms: tk dry/moist/wet x ocean/coast, kf dry ocean, kf moist coast, kf wet coast, bmj dry ocean, bmj wet coast, cu=0 ocean, cu=0 coast | 7766164 vs 7766246 | **13/13 GATE PASS**, all 26 wrfout files byte identical (`base_vs_value.txt`) |
| VALUE repeat, 7 moist/wet arms | 7766246 vs 7766247 | **7/7 GATE PASS**, byte identical (`value_rep.txt`) |

The paths were exercised (`logs/cmp/firing_base.txt`, base 78e0a820). RAINCV>0 columns, frames 1-3:
* tk wet coast: 2383 / 37735 / 42895
* tk wet ocean: 0 / 5650 / 20549
* tk moist coast: 0 / 907 / 121
* tk moist ocean (RTHCUTEN != 0): 0 / 11018 / 10687

These match the phase 27 records (e.g. wet coast 2383 / 37735). Other arms:
* kf moist coast: 15034 / 26465
* kf wet coast: 17947 / 46982 / 60989
* bmj wet coast: 62001 / 61009 / 60657

Dry arms do not fire (as in phases 24 and 27).

## Test B: host replay (`harness/`, `harness/out/<job>/`)

Inputs:
* Tiedtke: dumps regenerated with phase 27 `TK_base/bin_dump` (job 7766138; wet/moist x coast/ocean, steps 1 2 3 5 10 15, 4 tiles each, 62,001 columns per case-step).
* KF-Eta: the phase 24 KFETA moist-coast initial state (one KF_ETA_CPS call, 17,252 firing columns).
* BMJ: the phase 24 BMJ oracle moist column sets coast_rh1 (49,148 firing columns) and ocean_rh2 (9,043).

Sources: production 78e0a820 files (`*_base`) and the same files with VALUE dummies (`*_value`, `mkvalue.py`).

Variants:
* `hnf`: host, `-Mnofma -Mnovect`.
* `dnf`: device, `-gpu=nofma`.
* `dev`: device, production flags.
* `sm_*`: `samemath.py` + `cu_mathx.F90`. exp/log/alog/tan/gamma and non-integer `**` are routed through one double-then-round routine with VALUE dummies, on both sides.

| comparison | Tiedtke (24 case-steps, job 7766241 / 7766599) | KF-Eta (job 7766241 / 7766599) | BMJ coast_rh1 / ocean_rh2 (7766241 / 7766599 / 7766960 / 7767173) |
|---|---|---|---|
| base vs VALUE, host nofma | 0 cols in all 24 | 0 values | byte identical |
| **base vs VALUE, device nofma** | **0 cols in all 24** | **0 values** | **byte identical** |
| **base vs VALUE, device production flags** | **0 cols in all 24** | **0 values** | **byte identical** |
| device nofma repeat | 0 | 0 | - |
| host nofma vs device nofma (base = VALUE) | wet coast 10,890-47,859; wet ocean 354-34,656; moist coast 0-3,707; moist ocean 0-7,592 cols (same numbers as phase 27) | RAINCV differs in 17,076 of 17,252 firing cols | RTHCUTEN differs in 46,071 / 8,939 cols, 3 / 3 flips |
| **same math, host nofma vs device nofma** | **0 cols in all 24** | **0 values** | 45,897 / 8,935 cols, 2 / 3 flips |
| same math, device port `-O1` or `-O0` | - | - | **0 / 0** |
| same math, device port `-O2 -Mnovect` | - | - | **0 / 0** |
| same math, device port `-O2 -Kieee` or `-O2 -Mnounroll` | - | - | unchanged (45,897 / 8,935) |
| same math, `!pgi$r opt=1` in BMJ or in TTBLEX | - | - | unchanged |

BMJ reading:
* The device difference disappears with `-Mnovect` on the port object and survives the routine-level `opt=1`
  directive. Per SCAN BUG.md section 5, the lost-store bug behaves the other way: `-Mnovect` does not fix it, while `opt=1` does.
* It is the -O2 vectorizer reassociating BMJ's column reductions on the device. Phase 24 (oracle v10) measured the same
  17-1024 ULP signature from host vectorization of the original code.
* The VALUE test shows TTBLEX argument passing has no effect.

## Files

* `tree/` (VALUE tree), `bin_value/` (5474bd3b), `arms/`, `logs/` (build.7766142, cmp/).
* `gates/` (7766138 dump run, 7766164 base, 7766246 VALUE, 7766247 VALUE repeat).
* `tools/` (frames.py, firing.py).
* `harness/`: mkvalue.py, samemath.py, cu_mathx.F90, build.sh, build_sm*.sh, run*.pbs, cmp_tk.py, src/, bin/, out/<job>/ summaries.

Bulky dumps and harness output binaries were deleted after recording. The base gate 7766164 wrfout is kept as a tk/kf/bmj
reference of 78e0a820.

No fix is needed. The VALUE dummies change no result, so they could still go in as hardening (SCAN safe-coding rule 1).
They are not required.
