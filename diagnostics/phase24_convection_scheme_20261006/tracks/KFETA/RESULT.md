# KFETA: Kain-Fritsch Eta (cu_physics=1) on the GPU, result (2026-10-06)

Track `tracks/KFETA` (P24 = `diagnostics/phase24_convection_scheme_20261006`). Nothing installed, committed or pushed.

## Verdict

| acceptance item | result |
|---|---|
| 1. exercise proof | **base test case cannot exercise KF**: every `real_case_*` wrfinput has QVAPOR <= 6e-6 kg/kg (dry). KF returns "no convection" (SHALL=2) in all 62,001 columns for 3 h; kf_base == no-cumulus run in all 279 variables. Exercised instead on synthetic moist inputs (section 3): KF fires in 15,034 columns (coast, step 1) / 2,268 (ocean, step 2). |
| 2. repeat byte identical | **PASS** on all 3 cases (dry ocean, moist ocean, moist coast) |
| 3. port vs base | dry ocean (designated test): **byte identical** (no column triggers, so this is not a test of the convective path). Moist cases: **> 1 ULP after the first firing step** (RAINCV differs in 14,780 of 15,034 firing columns, mostly > 3 ULP). Cause: device vs host libm (exp, `**`) plus FMA contraction, amplified by the scheme itself: a +1 ULP change of T/TH on the base host code gives the same picture (17,071 of 17,252 columns). Fails the literal <= 1 ULP rule; acceptance is the user's call. |
| 4. performance | **PASS**: 5 km ocean 4 A100 mean 0.4627 -> 0.1145 s/step (**-75.3%**); moist coast 0.4226 -> 0.1413 (-66.6%) |

## 1. Base check (job 7733967, `base/gates/7733967`)

* kf_base, kf_base_rep, bmj_base, bmj_base_rep: rc=0, 15 steps each. `cmp_wrfout.py kf_base kf_base_rep`: GATE PASS, bytes identical.
* RAINC > 0 count: 0 in every frame. Follow-up runs (all base binary 46b9c755, track dir `gates/`):

| job | case | result |
|---|---|---|
| 7734074 | ocean, cu_physics=0, 600 s | kf_base vs nocu_base: ALL 279 VARIABLES BIT-IDENTICAL |
| 7734075 | ocean, KF, 3600 s | RAINC>0 = 0 in all 7 frames |
| 7734103 | coast, KF and cu=0, 600 s | kf_coast_base vs nocu_coast_base: bit identical |
| 7734104 | coast, KF, 3600 s | RAINC>0 = 0 |
| 7734301 | ocean + coast, kfeta_trigger=3 | RAINC>0 = 0; coast identical to cu=0 |
| 7734407 / 7734554 | coast, KF + iofields (NCA, SHALL, HTOP, W0AVG, R*CUTEN), 600 s / 3 h | SHALL=2 in 62,001/62,001 columns every frame; R*CUTEN all 0; W0AVG non-zero |

Cause (data): QVAPOR mean at k=0 = 1.69e-6 (ocean 5 km), 4.56e-6 (coast 5 km), max 5.9e-6; same in the 2.5 km and 1 km
inputs. Offline replica of the KF trigger (`moist/tools/kftrig.py`, dry coast job 7734407, 00:10:00): TLCL + DTLCL - TENV <= -21.9 K
in all 1,296 sampled columns. The KF port is therefore exercised only on synthetic inputs (section 3).

## 2. Changes (`KFETA.patch`, `phys/module_cu_kfeta.F` only; `module_cumulus_driver.F` unchanged)

Spec: `SPEC.md`. Implemented by Codex (session 01a11334, 1 iteration) in `codex/`, every hunk reviewed; one fix by me
(kf_tpart_h/v always tile-shaped, so the implicit present test never sees an out-of-bounds section of a (1,1,1) array).

* Lookup tables TTAB/QSTAB/THE0K/ALU/RDPR/RDTHK/PLUTOP: `!$acc declare create` + `!$acc update device` after KF_LUTAB.
* Persistent slot-first pool: 111 module allocatables `kw_<name>(nslot,kts:kte)` (OMG kts:kte+1), `declare create`,
  grow-on-demand `kf_ws_alloc`; all KF_eta_PARA locals and its 16 1-D array dummies became `kw_x(islot,k)`
  (THTES, W0, RATIO unreferenced, omitted). Pool = 111 x 15,625 x 59 x 4 B = 409 MB per rank at 5 km.
* KF_eta_PARA, TPMIX2, DTFRZNEW, CONDLOAD, PROF5, TPMIX2DD, ENVIRTHT: `!$acc routine seq`; DATA -> PARAMETER;
  all WRITE/wrf_message/FORMAT removed; the three wrf_error_fatal sites -> kferr 1/2/3 + RETURN, reduced with
  `reduction(max:kferr)` and reported by wrf_error_fatal on the host after the kernel.
* KF_eta_CPS: W0AVG update = `parallel loop collapse(3)`; CU_ACT_FLAG init + column loop = one
  `parallel loop gang vector collapse(2)` kernel; PRESENT() tests moved to host logicals. trigger=2 stencils stay host
  code (not exercised; kf_tpart_h/v are plain managed module arrays).
* Review method: normalized diff (kw_x(islot, -> x( , lower case) of PARA + helpers vs the original shows only the
  spec'd hunks (signature, declarations, DATA->PARAMETER, I/O removal, error codes, 5 statements re-wrapped for line
  length). Arithmetic and statement order unchanged.
* Driver: HALO_CUP_G3_IN already uses the device RSL_LITE pack/unpack (`external/RSL_LITE/f_pack.F90`, device staging
  buffers in `buf_for_proc.c`); tmppratec (driver stack array) reaches the kernel by the implicit copy.

## 3. Build and checks

* Build job **7734137**: compile rc=0 (3932 s; the WRF compile script re-ran the registry, 323 objects recompiled; the
  generated comm/halo sources are identical to base). `bin/wrf.exe` sha256 **9bed30d3**67243b65...
* `-Minfo=accel` (logs/build.7734137/compile.log): kf_eta_cps kernels at 614 (collapse(3)) and 785 (collapse(2),
  reduction max:kferr); kf_eta_para + 6 helpers "Generating acc routine seq"; no implicit copy of any kw_ array.
* cubin of wrf.exe (cuobjdump + nvdisasm): **0 `(malloc)`/`(free)` in all 1141 device functions**; PARA and helpers are
  inlined into `module_cu_kfeta_kf_eta_cps_785_gpu`.

## 4. Gates (RUNSEC=600, HIST=40)

| job | arms | result |
|---|---|---|
| 7735048 (infra/gate.pbs) | kf_port, kf_port_rep (dry ocean) | repeat: bytes identical; port vs base kf_base: **bytes identical, GATE PASS** |
| 7734876 (gate_kf.pbs, base bin) | kf_moist_{ocean,coast}_base(_rep) | repeats bytes identical; KF fires (moist/tools/kf_exercise.py) |
| 7735049 (gate_kf.pbs, port bin) | kf_moist_{ocean,coast}_port(_rep) | repeats bytes identical; port vs base differ (below) |

Moist inputs: `moist/tools/make_moist.py` = copy of the case wrfinput with QVAPOR = RH(p) qsat(T,p) (RH 0.85 below
850 hPa -> 0.20 at 300 hPa) and THM recomputed from the unchanged dry theta; other inputs are links. `gate_kf.pbs` /
`ab_kf.pbs` are copies of infra scripts with KFTRIG, IOFIELDS, RUNDIR options added (diffs in the files).

First frame after the first step (00:00:40), port vs base (`moist/tools/ulp_frame.py`):

* moist ocean: 0 of 292 variables differ (KF does not fire at step 1). First firing frame (01:20, 64 deep + 2,204
  shallow columns): RAINCV differs in all 64 deep columns (> 3 ULP), R*CUTEN in 2,000-3,200 values.
* moist coast (15,034 deep columns at step 1): 25 variables differ; RAINCV 14,780 columns (1/2/3/>3 ULP: 314/321/362/
  13,783, max 550,455); RTHCUTEN 593,028 values; T 163,282 (max 10,432 ULP); U/V/W through the dynamics.

## 5. Cause of the port vs base difference (harness, job 7735171, `harness/`)

One KF_ETA_CPS call on the 249x249x59 moist-coast initial state (17,252 deep columns), production objects linked
directly (`base/tree` host object, track device object) plus recompiled variants. RAINCV per firing column:

| comparison | RAINCV columns differing | identical | SHALL differs |
|---|---|---|---|
| base host r1 vs r2; port device r1 vs r2 | 0 | 17,252 | 0 |
| **port device vs base host** | 16,954 (>16 ULP: 11,349) | 298 | 0 |
| base host, T/TH +1 ULP vs base host | 17,071 (>16 ULP: 13,033) | 181 | 0 |
| base host -Mnofma vs base host (FMA only, same libm) | 17,021 | 231 | 0 |
| port device -Mnofma vs base host -Mnofma (libm only) | 16,953 | 299 | 0 |
| port source on host vs base host (code layout only) | 3,894 | 13,358 | 0 |

Reading: the convective decisions (SHALL, trigger, CUTOP except 1 column) agree everywhere; the magnitudes differ.
Removing FMA on both sides leaves the same count, so device vs host libm (`__fs_exp_*`/`__fs_pow_*` host vs CUDA
expf/powf) alone produces it; FMA alone does as well. A 1-ULP input perturbation on the unchanged host code gives the
same distribution, so the size of the difference is the scheme's own conditioning (iterative closure, 10 passes), not a
port defect. FMA cannot be "fixed" to <= 1 ULP: libm differences remain. W0AVG (collapse(3) kernel) is bit identical.

## 6. Timing A/B (CU=1, ORDER="A B B A", A = base 46b9c755, B = port 9bed30d3; mean s/step, first 3 steps dropped)

| job | case | A r1 | B r1 | B r2 | A r2 | A mean | B mean | B vs A |
|---|---|---|---|---|---|---|---|---|
| **7735063** (infra/ab.pbs) | ocean (dry, KF never fires) | 0.46086 | 0.11307 | 0.11592 | 0.46463 | 0.46275 | 0.11450 | **-75.3%** |
| 7735161 (ab_kf.pbs RUNDIR=moist coast) | coast moist (KF fires) | 0.42374 | 0.14090 | 0.14167 | 0.42151 | 0.42263 | 0.14129 | -66.6% |
| 7735162 (ab.pbs, CU unset) | ocean, cu_physics=0 reference | 0.06464 | 0.06390 | | | | | |

Residual KF cost on the ocean case: 0.1145 vs 0.0646 s/step with cu=0. nsys rank 0 (job 7735450, `nsys/`, port binary,
cu=1 vs cu=0, 30 steps): KF column kernel 7.0 ms median per call (non-firing columns); unified-memory H2D 258 vs 74 ms,
D2H 110 vs 15 ms; host UM faults 11,665 vs 5,127. Extra host faults come from host loops outside this track's files:
`dyn_em/module_big_step_utilities_em.F` phy_prep_part2 (cu_physics block dividing RTHCUTEN..RQSCUTEN by column mass,
lines 5289-5340 of the .f90) and `set_tend(RQVFTEN, ...)` in `dyn_em/module_em.F` (KF-only, every RK substep).
Porting those two loops is the next step (both are plain 3-D loops; phy_prep_part2 also serves BMJ).

## Files

`SPEC.md`, `KFETA.patch`, `codex/` (Codex workspace, verify.sh, port_kfeta.py), `logs/build.7734137/`, `bin/`,
`gates/<job>/`, `runs/<job>/`, `arms/`, `moist/`, `harness/` (kfh.f90, build.sh, run.pbs, cmp.py, out/), `nsys/`.
