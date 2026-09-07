FAILED: new G3 differences exceed the carried G1 device envelope: chleafxy, chucxy, edirxy, evgxy, forcplsm, forcqlsm, forctlsm, forcwlsm, forczlsm, lai, qsnfroxy, xsaixy, znt

P0 is the independently rebuilt pre-install binary, P the pre-install dispatcher in the common W5 archive, and G (`Grelink` in machine-readable rows) the exact G2 relinked ported executable. All runs use the verified fresh W5 ideal.exe to hold initialization fixed. Every initial wrfinput is hash-compared. No fixture, physics flag, baseline or tolerance was changed to make a comparison pass.

All six existing fix4_* cases, the requested sf=2 null and 399x399 exercise were run in both 1x2 and 2x2. Each 20-second run has two retained history records. Original histories have 242 variables for sf=4 and 161 for the null. A separate diagnostic-only history matrix adds 66 fields, giving 308 variables for sf=4. All original values and input bytes remain exact under that expansion in every arm. The mapped diagnostic matrix covers 162/169 G1 fields.

| Case | Original bytes exact | Expanded bytes exact | Original differing vars | Expanded differing vars | GPU land columns/step | HOST tile calls |
| --- | --- | --- | --- | --- | --- | --- |
| exercise_399_1x2 | false | false | 63 | 73 | 159201 | 0 |
| exercise_399_2x2 | false | false | 63 | 73 | 159201 | 0 |
| fix4_fallback_1x2 | true | true | 0 | 0 | 0 | 40 |
| fix4_fallback_2x2 | true | true | 0 | 0 | 0 | 80 |
| fix4_land_1x2 | false | false | 63 | 73 | 9801 | 0 |
| fix4_land_2x2 | false | false | 63 | 73 | 9801 | 0 |
| fix4_mix_1x2 | true | true | 0 | 0 | 0 | 40 |
| fix4_mix_2x2 | false | false | 64 | 74 | 3267 | 40 |
| fix4_seaice_1x2 | true | true | 0 | 0 | 0 | 40 |
| fix4_seaice_2x2 | true | true | 0 | 0 | 0 | 80 |
| fix4_snow_1x2 | false | false | 63 | 74 | 9801 | 0 |
| fix4_snow_2x2 | false | false | 63 | 74 | 9801 | 0 |
| fix4_water_1x2 | true | true | 0 | 0 | 0 | 0 |
| fix4_water_2x2 | true | true | 0 | 0 | 0 | 0 |
| null_sf2_1x2 | true | true | 0 | 0 | 0 | 0 |
| null_sf2_2x2 | true | true | 0 | 0 | 0 | 0 |

Independent native baseline vs controlled P failures: `[]`. Required exact null/fallback/pure-mask failures: `[]`. Missing/failed runs: `[]`. History observation failures: `[]`.

Whole-model differences between the earlier W5 executable and the exact G2 G executable: `[]`. Primary comparisons use folders with `_relinked`; the earlier W5 comparisons remain under their original names as separate evidence. The read-only dispatch probe was repeated on the exact G2 executable (job 5832182).

Null sf=2 is the outer WRF bypass: zero Noah-MP dispatch calls in both decompositions. The fallback namelist differs from supported land only by opt_alb=2→3 ([literal diff](fallback_single_option.diff)); it takes HOST, with 40/80 tile calls in 1x2/2x2 and zero device column-steps. Pure water executes 40/80 zero-land tile calls. Pure sea ice executes 40/80 HOST calls. Mixed 1x2 executes HOST on both ranks; mixed 2x2 executes 3267 land columns per step on two ranks (65340 column-steps) and 40 HOST tile calls on the other two. Runtime masks are 3267/3267/3267 for mix, 0/0/9801 for sea ice, 0/9801/0 for water and 9801/0/0 for land. These are measured mask counts, not selector arithmetic.

The 399x399 exercise executes 159201 land columns each step and 3184020 column-steps in both decompositions, with zero replay. The live ncol values were read from the immutable binary by GDB; all probe outputs and inputs equal the corresponding normal runs byte-for-byte. Actual CUDA launch logs corroborate 20 Noah-MP launches per active rank. For 2x2, final spatial measurements are:

| Field | Minimum | Maximum | Distinct values | Nonzero columns |
| --- | --- | --- | --- | --- |
| HFX | -58.6807975769 | -58.6266021729 | 13558 | 159201 |
| LH | -12.5960884094 | -12.2232608795 | 83310 | 159201 |
| TSK | 279.555450439 | 279.576721191 | 674 | 159201 |

All-variable and all-record tables are under comparisons/ for P:G, P0:P and P0:G in both history matrices. [per_variable_comparison.tsv](per_variable_comparison.tsv) aggregates every field over its records. No fields or records are discarded for a failed comparison. Bit comparisons include signed zero and nonfinite payloads; magnitudes and nonfinite counts are separate. Deliberate mutations in the last record of an unchosen field, a signed zero, and a global attribute were all caught.

The six primary comparisons contain 50064 variable-record rows. In the P:G diagnostic matrix, initial-record differing elements=0; nonfinite reference values=0; nonfinite candidate values=0. [variable_metadata.tsv](variable_metadata.tsv) retains units and descriptions from the actual diagnostic history.

G1 context is carried from W6D unchanged. Most device fields were within/below/comparable to the matched whole-field 1-ULP control; the worst canopy stopping event took 11 host versus 6 device iterations. pahxy/pahbxy/pahgxy/pahvxy were 7.0–13.6 times their control medians. Those findings remain unresolved by a dry WRF fixture. G1 uses no-FMA standalone dt=60 s and different inputs; these WRF runs retain normal W5 codegen and dt=1 s. The G1 C(300) device maximum and control maximum are descriptive context, never an acceptance tolerance.

The following new G3 maxima exceed the largest carried G1 device C(300) maximum for the same mapped field. Their full rows and control maxima are in [G3_exceeding_G1.tsv](G3_exceeding_G1.tsv). They are not silently absorbed into the old envelope:

| WRF / G1 field | Worst case | G3 max_abs | G1 device C300 | G1 control max C300 | G3 / G1 device |
| --- | --- | --- | --- | --- | --- |
| CHLEAF / chleafxy | exercise_399_1x2 | 0.000251349061728 | 1.20103359222e-05 | 1.20103359222e-05 | 20.9277295285 |
| CHUC / chucxy | exercise_399_1x2 | 9.89439431578e-05 | 1.25172082335e-05 | 1.25172082335e-05 | 7.90463347036 |
| EDIR / edirxy | exercise_399_2x2 | 4.48944774689e-08 | 3.7971403799e-08 | 3.7971403799e-08 | 1.18232335329 |
| EVG / evgxy | exercise_399_2x2 | 0.112703323364 | 0.105895996094 | 0.105892181396 | 1.06428314121 |
| FORCPLSM / forcplsm | exercise_399_1x2 | 0.28125 | 0 | 0.0078125 | infinite |
| FORCQLSM / forcqlsm | exercise_399_2x2 | 2.23517417908e-08 | 0 | 9.31322574615e-10 | infinite |
| FORCTLSM / forctlsm | exercise_399_2x2 | 0.00030517578125 | 0 | 3.0517578125e-05 | infinite |
| FORCWLSM / forcwlsm | exercise_399_1x2 | 2.68444418907e-05 | 0 | 4.76837158203e-07 | infinite |
| FORCZLSM / forczlsm | exercise_399_1x2 | 7.62939453125e-06 | 0 | 9.53674316406e-07 | infinite |
| LAI / lai | exercise_399_1x2 | 1.49011611938e-08 | 0 | 0 | infinite |
| QSNFRO / qsnfroxy | fix4_snow_1x2 | 8.18545231596e-12 | 2.30215846386e-12 | 1.88826732028e-12 | 3.55555555556 |
| XSAI / xsaixy | exercise_399_1x2 | 2.98023223877e-08 | 0 | 0 | infinite |
| ZNT / znt | fix4_mix_2x2 | 8.0035533756e-11 | 0 | 0 | infinite |

For the main flux/temperature fields and the four carried precipitation-heat findings, the measured context is:

| WRF / G1 field | G3 max_abs | G1 device C300 | G1 control max C300 |
| --- | --- | --- | --- |
| HFX / hfx | 0.0262603759766 | 1.64685058594 | 1.64677429199 |
| LH / lh | 0.11224937439 | 0.796089172363 | 0.874668598175 |
| TSK / tsk | 0.000823974609375 | 0.0736389160156 | 0.0638122558594 |
| CANHS / canhsxy | 0.130241394043 | 2.04201984406 | 2.05307483673 |
| PAH / pahxy | 0 | 0.0972867012024 | 0.0112400054932 |
| PAHB / pahbxy | 0 | 0.034827709198 | 0.00262069702148 |
| PAHG / pahgxy | 0 | 0.0328734517097 | 0.00469188764691 |
| PAHV / pahvxy | 0 | 0.123390197754 | 0.0152072906494 |

The five FORC*LSM fields are atmospheric forcing diagnostics. Their G1 device envelopes are zero because the standalone host/device trajectories receive matched forcing; the coupled WRF atmosphere evolves separately in each arm. The new forcing drift is measured here, but a source-level initiating operation has not been isolated. The changed timestep, initial conditions and normal codegen also prevent attributing the other new maxima solely to the W6D stopping-path mechanism. None of these observations removes an excess from the table.

Relative envelopes were also checked independently of the absolute maxima: 10 mapped fields exceed the carried G1 device relative maximum, all within the same 13-field absolute-excess set. The full values and control maxima are in [G3_relative_exceeding_G1.tsv](G3_relative_exceeding_G1.tsv), with exact reference/candidate values and locations in [G3_relative_worst_points.tsv](G3_relative_worst_points.tsv). No denominator floor is used. The largest listed relative change is FORCWLSM: 0.566841411358 at a reference wind of 2.49582990364e-5 m/s versus 3.91056964872e-5 m/s; its absolute change there is 1.41473974509e-5 m/s.

Differing WRF history fields with no G1 mapping: `ACGRDFLX, ACHFX, ACLHF, MU, P, PH, PSFC, P_HYD, Q2, QVAPOR, T, T2, TH2, THM, U, U10, UST, V, V10, W`. Their magnitudes are reported, with no invented G1 bound.

Unverified:

- The initiating operation and mechanism for any newly enlarged G3 field differences; no new matched WRF perturbation control was run.
- The seven G1 arrays not exposed through the WRF output wrapper: acc_glaflwxy, albsfcdifxy, albsfcdirxy, albsnowdifxy, albsnowdirxy, radswdirfrac, radswvisfrac.
- A capable device tile containing sea ice: the current predicate rejects such tiles. Mixed 2x2 verifies capable land/water packing alongside host sea-ice tiles.
- Changing masks, list rebuilds, changing IO owners/allocations, multiple domains/tiles per rank, and non-clean status replay; these fixtures are static and replay counts are zero.
- Noah-MP internal state at every intermediate step beyond the two retained history records, rare branches and positive capability controls outside this fixture matrix.
- Resolution of W6D's four precipitation-heat excesses, longer-horizon behavior and a unique initiating operation for the canopy iteration differences.
- W8 timing and performance. The historical W5 build and W7 G2 relinks used casper25; node identities are recorded and no timing comparison is claimed.
