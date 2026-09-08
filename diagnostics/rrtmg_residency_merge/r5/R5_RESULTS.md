# R5 / G3 — whole-model, both arms, every variable and record

Job 5847896, 2026-09-07.  Binaries are the G2 controlled-relink pair, which differ in
exactly three objects and nothing else:

    H  92b401f5d6d42a432a7118f47fc55040c525ddf5e97f3ff336a250c2ab327373
    G  673cd431df64511db92e5065259c5949e00c3f1828f751e5062b6ee1ab0c8b17
    ideal.exe (shared, run ONCE per fixture)  c4d56a4a77b14f7c3c6b1919a6e2b636615622c5bd6e589210b6cad0b833ae41

## 1. Result

| fixture | H | G | comparator status | variables | differing vars | differing elements |
|---|---|---|---|---:|---:|---:|
| `combo_2x2` | COMPLETE | COMPLETE | **EXACT** | 281 | 0 | 0 |
| `noah_rrtmg_2x2` | COMPLETE | COMPLETE | **EXACT** | 200 | 0 | 0 |
| `null_rad_2x2` | COMPLETE | COMPLETE | **EXACT** | 249 | 0 | 0 |

Every wrfout is byte-identical between arms, on every fixture.  `issues` is empty for all
six comparisons.  **No tolerance was widened, and none was needed.**

The comparator is the project's own `w7_gates/compare_model.py` -- "Every variable, every
record, every bit; magnitudes are descriptions, not tolerances."  Verified before use that
its `status` is purely bitwise: `EXACT` requires no issues AND no differing variables AND
byte-identical files.  It loads Noah-MP's G1 envelope, but only to populate annotation
columns; those values never gate the status.  It also independently raises
`initial wrfinput bytes differ`, which is the shared-initial-state check, and it did not
raise it.

## 2. Why byte-identical is NOT a vacuous pass

Identical output would look the same if arm G had simply never engaged the residency path.
It did engage it.  With `NVCOMPILER_ACC_NOTIFY=1`, the per-rank OpenACC trace shows arm G
executing GPU functions that arm H never executes:

| fixture | H acc lines / distinct fns | G acc lines / distinct fns | functions ONLY in G |
|---|---|---|---|
| `combo_2x2` | 88,833 / 82 | **89,273 / 85** | `radiation_driver`, `ozn_time_int`, `ozn_p_int_resident` |
| `noah_rrtmg_2x2` | 88,952 / 81 | **89,392 / 84** | same three |
| `null_rad_2x2` | 83,233 / 75 | **83,233 / 75** | **none** |

Arm H has **zero** functions that arm G lacks, in every fixture.  The three G-only functions
map onto ABC23's stages: `radiation_driver` is B1's driver GPU regions; `ozn_time_int` and
`ozn_p_int_resident` are B2's ozone time and pressure interpolation.

So on the two radiation fixtures arm G performs ~440 additional GPU operations across three
additional kernels and still produces bit-identical output.  **That is what a correct
computational reorganization is supposed to look like**, and it is the difference between
"the arms agree" and "the arms agree because the new code never ran".

## 3. The null control is self-consistent

`null_rad_2x2` shows identical trace line counts (83,233 = 83,233), identical function
counts (75 = 75) and zero G-only functions.  That independently confirms, at runtime, what
`module_radiation_driver.F:1069` says statically: with `ra_lw_physics = 0` and
`ra_sw_physics = 0` the driver returns before any ABC23 code, so the arms cannot differ
there.  Two independent lines of evidence, static and dynamic, agree.

## 4. Exercise proof: the radiative work is spatially varying

Required by the plan: "stated numbers showing spatially varying radiative work -- not just
non-zero."  `compare_model.exercise()` reports HFX/LH/TSK, which are surface fluxes and say
nothing about radiation, so `radiative_exercise.py` supplies this separately.  A field
counts as varying only if it has **more than one distinct value** in the record; a
uniformly non-zero field would pass a bare non-zero test and prove nothing.

| fixture | record | radiative fields present | spatially varying |
|---|---|---:|---:|
| `combo_2x2` | t = 20 s | 9 | **9** |
| `combo_2x2` | t = 0 s | 9 | 0 |
| `noah_rrtmg_2x2` | t = 20 s | 9 | **9** |
| `noah_rrtmg_2x2` | t = 0 s | 9 | 0 |
| `null_rad_2x2` | both | 3 | 0 |

The nine are ACLWUPT, ACSWUPT, GLW, LWDNB, LWUPB, OLR, SWDNB, SWDOWN, SWUPB.  Zero at
t = 0 is correct: that record is written before radiation has run.  `null_rad` carries only
three such fields and none vary, which is again the null control behaving as it must.

Note RTHRATEN / RTHRATLW / RTHRATSW are not in the default history stream for this
configuration and so are absent from all fixtures; the nine surface and top-of-atmosphere
radiative fluxes above carry the exercise proof instead.

## 5. What this does and does not establish

Established: on these three fixtures, at 100x100x100, 2x2, 20 s, ABC23 changes no output
bit while demonstrably executing additional device code, and is provably inert where
radiation is off.

NOT established here, and to be recorded as open in the R8 packet:
- `combo_1x2` -- decomposition coverage (plan §7 defers it);
- `night` -- an inactive-SW configuration (plan §7 defers it);
- longer integrations, larger grids, and the 400^3 case;
- performance, which is R7 and is a separate estimand.
