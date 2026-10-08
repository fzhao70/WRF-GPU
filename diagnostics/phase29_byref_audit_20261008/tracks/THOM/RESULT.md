# THOM track result (2026-10-08): Thompson mp=8 GPU port vs the NVHPC by-reference lost-store bug

**Verdict: NOT AFFECTED.** The VALUE-dummy variant gives the same output as production 78e0a820, byte for byte, on
every exercised path: dry, moist and wet inputs, in WRF and in the harness, with FMA on and with FMA off. With FMA off
on both sides, the GPU agrees with the host replay. Remaining GPU-vs-host differences are at libm level, amplified by
cancellation. No fix is needed. Nothing to keep or install.

This agrees with tracks/SCAN (static scan: 0 triggering sites in Thompson).

## 1. Static read (device code: mp_thompson, calc_effectRad, 11 helpers)

These call sites pass an argument by reference, and the argument's value changes between calls:

* `tw_qvs(islot,k) = rslf(tw_pres(islot,k), tw_temp(islot,k))`: three calls (src lines 2731, 3936, 4231). `tw_temp`
  is updated before the 2nd and 3rd calls.
* `compT_fr_The` iteration loop: `rslf(pres_Pa, guess)` and `theta_e(..., guess, ...)`, with `guess` updated in
  every iteration.
* Locals that change per k: `xDs`/`xDg` passed to `Eff_aero`, `tempc` to `iceDeMott`, `dew_t`/`Tlcl`/`The` to
  `t_lcl`/`theta_e`/`compT_fr_The`.

SCAN's trigger condition is store S1 to X, then a call that reads X, then store S2 to X, all in one basic block, with
X not a local scalar. None of the sites above meets it: the `tw_temp` update is in a different statement block from
any later store of the same element. The empirical tests below confirm this.

## 2. Test A: WRF gates, VALUE variant vs production

* Variant `bin_value/wrf.exe` b4302c28 (build 7766161) is base 78e0a820 plus `THOM_VALUE.patch`.
* The patch adds `VALUE` to the scalar dummies of 11 routine-seq functions: Eff_aero, activ_ncloud, RSLF, RSIF,
  iceDeMott, iceKoop, theta_e, t_lcl, t_dew, theta_wetb, compT_fr_The. These are declaration changes only; the
  arithmetic is unchanged.
* The callers in other files were recompiled too (radiation_driver, madwrf, microphysics_driver, diag_nwp, etc.).

Gates: `gate_cu.pbs`, 600 s, history every 40 s, IOFIELDS cumulus set. Base job 7766166, VALUE job 7766214. Log:
`logs/cmp/gates_base_vs_value_and_repeats.txt`.

| arm | base vs VALUE |
|---|---|
| thom_dry_ocean, thom_dry_coast | GATE PASS (all variables, all 16 frames bit identical) |
| thom_moist_ocean, thom_moist_coast (phase 24 inputs) | GATE PASS |
| thom_wet_ocean, thom_wet_coast (phase 26 wet inputs) | GATE PASS |
| cu0_dry_ocean, cu0_dry_coast (production config, mp=6) | GATE PASS |
| wet ocean/coast repeat, base and VALUE | GATE PASS (4/4) |

## 3. Test B: host replay (`harness/`)

**Harness:**
* `src/thh.f90` reads one wrfout frame and calls `thompson_init`.
* It then calls `mp_gt_driver` three times on identical inputs:
  1. GPU path (one kernel over 62,001 columns x 59 levels);
  2. host path (SNOWNC/GRAUPELNC optionals absent, so `thom_gpu=.false.` and the host loop runs);
  3. GPU again, as a repeat.
* It reports ULP statistics for GPU vs host.

**Inputs:** phase 26 wet base gate 7751890, frames 1 (seeded, t=0) and 6 (t=200 s, all species active), for ocean and
coast.

**Variants** (build jobs 7766213 and 7766237; runs 7766242 and 7766386):

| variant | object | flags |
|---|---|---|
| `prod` | production `module_mp_thompson.o` | production |
| `value_fma` | VALUE tree object | production |
| `base_nofma` | base source | `-Mnofma -gpu=...,nofma` |
| `value_nofma` | VALUE source | `-Mnofma -gpu=...,nofma` |

**Results** (logs in `logs/harness/`, summary in `logs/harness/cmpbin.txt`):

* **base vs VALUE:** `base_nofma` vs `value_nofma` and `prod` vs `value_fma` are byte identical on all 4 inputs, for
  both the GPU block and the host block (16/16). The two objects are not the same binary (5297584 vs 5298848 B), yet
  their output is.
* **GPU repeat:** identical in every run.
* **GPU vs host, FMA off, frame 6, coast:**
  * QVAPOR max relative difference 4.8e-7 (max 8 ULP); TH max 2 ULP.
  * QRAIN, QICE, QSNOW and QGRAUP: max relative difference at most 4e-5.
  * QCLOUD: max relative difference 6.2e-3 over values above 1e-7. This is cancellation: qc comes from the small
    difference qv - qvs, so a 1 ULP input difference is amplified many times. No value differs by more than 1e-2.
  * QNICE: a single cell at 0.14 relative difference.
  * Ocean frame 6 shows the same picture.
* **GPU vs host, FMA off, frame 1:** QVAPOR at most 1 ULP (636 values), TH at most 2 ULP, QCLOUD 0 differences,
  hydrometeors at most 33 ULP.
* **Comparison with the bug signature:** the phase 28 bug made 100% of columns wrong by O(10-60%) on the affected
  call. Nothing of that kind appears here.

A positive control (re-computation of `tw_qvs` removed, to emulate a stale value) was built but not run; it was
cancelled once SCAN reported. This means Test B shows only that GPU and host agree at libm level. It does not measure
how large a stale-value error would be.

## 4. Not done (not needed, since not affected)

No A/B timing and no patch to keep. `THOM_VALUE.patch` is kept as the record of the tested variant only.

## Files

* `THOM_VALUE.patch`: the tested VALUE variant.
* `arms/`: gate arms files.
* `gates/7766166` (base) and `gates/7766214` (VALUE): wrfout kept, 101 GB, deletable.
* `logs/`: build log `build.7766161`, gate comparisons, harness outputs.
* `harness/`: `src/thh.f90`, `cmpbin.py`, `build.pbs`, `run.pbs`, `inputs.txt`. The output `.bin` files were deleted.
  To rebuild, `build.pbs` needs `harness/lib/libwrflib.a`: copy the base `main/libwrflib.a` and run
  `ar d libwrflib.a module_mp_thompson.o` on it, otherwise nvlink fails on duplicate symbols.
* `tree/`: the VALUE build tree, 1.3 GB.
