# Track BMJ result: BMJ cumulus (cu_physics=2) on the GPU (2026-10-06)

P = `diagnostics/phase24_convection_scheme_20261006`, T = `P/tracks/BMJ`. Not installed, not committed.

## Verdict

| acceptance item | result |
|---|---|
| 1 exercise proof | **Not met by the defined test.** 5 km ocean: BMJ produces zero tendencies and zero RAINC in base and port (all 62001 columns enter deep convection, reject it, then reject shallow). Cause: the case inputs are dry (wrfinput QVAPOR median 1.6e-6 kg/kg). Coastal 5 km: shallow convection in 0-4 columns per frame, RAINC = 0. Full exercise only in the column oracle (moist columns, 49145 firing). |
| 2 repeat identity | **PASS**: port vs port_rep byte identical (ocean 279 vars, coastal 286 vars, 16 frames). |
| 3 port vs base | Ocean: **byte identical** (all 279 vars, 16 frames), but BMJ outputs there are constants. Coastal: **> 1 ULP**: at frame 1 one column fires shallow convection in the port and not in the base (threshold flip). Cause: device vs host libm (`**`, `EXP`) plus the base's SIMD-reordered reductions. FMA ruled out. Not fixable (see oracle). |
| 4 performance | **PASS**: 5 km ocean 4 A100, mean s/step 0.43940 (base) -> 0.09662 (port), **-78.0%** (4.55x). |

## Changes (one file, `phys/module_cu_bmj.F`; `module_cumulus_driver.F` untouched)

Patch: `T/BMJ.patch` (333 insertions, 301 deletions vs `base/tree`; it applies with `patch -p2` and reproduces the track
file; track file sha256 `dd18af709ee47fb2...`). Spec: `T/SPEC.md`. Codex implemented the spec in one run (session
01a11333-04c4-7221-aba3-998e80f691ff), deleted no files, and I reviewed every hunk. Reverse-mapping the pool renames
(`T/tools/reverse_map.py`) leaves only the hunks the spec lists.
* `BMJDRV` (I,J) loop -> one `!$acc parallel loop gang vector collapse(2)`. The CU_ACT_FLAG loop is folded into it. No data
  clauses.
* `BMJ`, `TTBLEX` -> `!$acc routine seq`.
* 32 per-column vectors (8 in BMJDRV, 24 in BMJ) -> persistent slot-first pool `WS_<name>(IS,K)` (module allocatables,
  `!$acc declare create`, grow-on-demand `BMJ_WS_ALLOC`). Three unused locals removed (THEVRF, THVMOD, THEE).
* Lookup tables: `!$acc declare create(...)` + `!$acc update device(...)` at the end of `BMJINIT`.
* `MAXVAL(PVPR)` -> explicit loop. `DO K=CUBOT,CUTOP` (REAL bounds) -> `INT()` bounds. Dead PRINT_DIAG debug code and its
  6 WRITE sites removed.

## Build

Job 7734150 (`infra/build.pbs`), wrf.exe sha256 `5c40e1a180e707b4d65769887ca38ba09fd8e892abd94adfc8847f164bb32fc6`,
compile 3971 s. It was a full rebuild (323 modules): the registry re-ran in the copied tree. All regenerated `inc/` files
have the same content as base.
* -Minfo (`T/logs/build.7734150/compile.log`): `bmjdrv` line 249 Generating NVIDIA GPU code, `loop gang, vector(128)
  collapse(2)`; `bmj` and `ttblex` Generating acc routine seq; `bmjinit` Generating update device(9 tables).
* Cubin (`cuobjdump -xelf all` + `nvdisasm`, `T/check/cubin`): BMJ is one kernel `module_cu_bmj_bmjdrv_249_gpu`, with bmj
  and ttblex inlined: REG 136, STACK 0, LOCAL 0. **0 `(malloc)`/`(free)` in all functions of wrf.exe.**

## Gates (600 s, dt 40 s, cudt 0, history every step)

| job | arms | comparison | result |
|---|---|---|---|
| 7733967 (base) | bmj_base, bmj_base_rep | `cmp_wrfout.py` | GATE PASS, byte identical; RAINC>0 = 0 in all frames |
| 7734936 (`infra/gate.pbs`) | bmj_port, bmj_port_rep, bmj_port_acctime | port vs rep | GATE PASS, byte identical |
| | | base bmj_base vs bmj_port | **GATE PASS, byte identical (279 vars, 16 frames)** |
| 7734152 / 7734937 (`T/tools/gate_io.pbs`) | + RTHCUTEN,RQVCUTEN,HTOP,HBOT,CLDEFI,RAINCV,PRATEC in history | ocean base_io vs port_io | GATE PASS, byte identical (286 vars) |
| 7734278 / 7734937 | coastal 5 km | coast port vs port_rep; base vs base_rep | both GATE PASS |
| | | coast base vs port | differ: frame 0 identical; frame 1: port fires at (i=25, j=248), base does not; every frame-1 difference lies in j 239-249, i 16-35 around that column; the 2 columns firing in both at frame 2 have RTHCUTEN 0 ULP |

Exercise evidence (`T/tools/fires.py`). Ocean: RTHCUTEN = 0 everywhere and CLDEFI = 0.2 in all columns (the deep-rejected
value). Coastal: RTHCUTEN nonzero in 0,0,3,1,1,4,1,1,0,2 columns at frames 0-9.

## Cause of the coastal difference: column oracle (`T/oracle/`)

The harness runs the original host BMJDRV and the ported BMJDRV on identical columns built from wrfout frame 0. The dry
inputs come from the case as is. The moist sets `coast_rh1` and `ocean_rh2` use an RH profile, so 49145 and 9036 columns
fire. Jobs 7735163, 7735454 and 7735492, plus host runs.

| variant | firing-column diffs (coast_rh1) | flips | reading |
|---|---|---|---|
| v6: port compiled for the host, both -Mnofma | **0 cols differ** (RTHCUTEN, RQVCUTEN, RAINCV, CLDEFI, CUTOP/CUBOT) | 0 | the port is semantically exact |
| v10: host only, original -Mnovect vs port vectorized, double-rounded math on both | levels: 15% 0 ULP, 0% 1 ULP, 80% 17-1024, 5% >1024 (ocean_rh2: 8935 of 9043 cols differ) | 3 (ocean_rh2) | the host's own summation order moves BMJ by 17-1024 ULP |
| v1: device port (WRF flags) vs host original | 47726 cols; levels: 37% 0 ULP, 0% 1 ULP, 59% 17-1024, 3.7% >1024 | 11 | what the WRF build does |
| v2: device -gpu=nofma | 48056 cols, same histogram | 11 | FMA is not the cause |
| v9: host no-vect + nofma vs device nofma | 46171 cols | 6 | sequential sums and no FMA on both sides: the remainder is libm |

BMJ turns any 1-ULP input change into 17-1024 ULP in the tendencies. Either the host's SIMD reduction order alone (v10) or
device vs host libm alone (v9) is enough. So no GPU port can be <= 1 ULP vs the host base once columns convect. The
device path deviates from the base by the same amount the base deviates from itself under a different vectorization.
With `bmj_rad_feedback=.true.` (not used by the test) the cloud branch adds QCCONV/QICONV differences of up to 10 ULP even
host-vs-host: the base vectorizes the MCOL sum.

## Timing A/B (job 7735164, `infra/ab.pbs`, CU=2, 5km, NG=4, ORDER="A B B A", ocean, 27 steps)

| arm | bin | mean s/step | ordinary | radiation |
|---|---|---|---|---|
| A r1 | base 46b9c755 | 0.43913 | 0.41990 | 0.59298 |
| B r1 | port 5c40e1a1 | 0.09667 | 0.07880 | 0.23961 |
| B r2 | port | 0.09656 | 0.07873 | 0.23921 |
| A r2 | base | 0.43966 | 0.42067 | 0.59162 |

Mean of means: A 0.43940, B 0.09662: **-78.0%**.

## Notes

* Both 5 km test cases are effectively dry: QVAPOR is about 1e-6 kg/kg in the ocean wrfinput and the coastal t=0 wrfout.
  Neither scheme can show deep convection there; KF RAINC is also 0 in job 7733967. A moist case is needed to exercise
  convection inside WRF.
* Gate step times (about 3.1-3.5 s) are dominated by writing history every step; use the A/B for timing.
* `NVCOMPILER_ACC_TIME=1` in the acctime arm printed nothing into rsl/wrf.log. Its wrfout is byte identical to bmj_port.
* Host-side leftovers in the cumulus path, shared with KF and left untouched: `tmppratec`/`pratec` copies and the `akpbl`
  loop in `module_cumulus_driver.F`, and `advance_ppt` in `module_physics_addtendc.F`.
