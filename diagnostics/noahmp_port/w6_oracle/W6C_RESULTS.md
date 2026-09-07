PASS

W6c, 2026-09-05. **Verdict: the full W6b device envelope is materially larger than the measured single-value 1-ULP host controls.** PASS means the comparison completed, its checks passed, and the predeclared verdict was reached. It does not accept the device magnitude. No tolerance was introduced or changed.

All five named fields exceed the predeclared factor of 5, even against the maximum over four separate perturbation choices and all four fixtures. The single-ULP explanation does not reproduce the full measured device envelope. **A source-code port defect is not established by this comparison alone:** the device introduces target arithmetic differences across all columns and repeated operations, whereas each control is a single initial impulse. The spatial diagnostic below measures the practical size of that limitation. G1 cannot claim that the full device envelope is within these controls.

The [decision record](w6c/PREDECLARED.md) was written and hashed before execution. At each horizon, C(n) is the cumulative maximum absolute difference through step n; E(n) is the maximum at exactly step n. Ratios use device/control. Ratios ≤1 mean within the measured control magnitude, >1 through 5 comparable, and >5 materially larger; device-growing/control-bounded fields are also flagged. These are diagnostic labels requested for this experiment, not acceptance tolerances. Nonzero/zero is infinity; 0/0 is undefined and displayed as —. TSV values retain full precision; displayed numbers are rounded only for readability.

| Field [unit] | Device C(300) | 1-ULP C(300) | Device/control | Device cumulative max rel | 1-ULP cumulative max rel | Device / control trend |
| --- | --- | --- | --- | --- | --- | --- |
| canhsxy [W/m²] | 2.04201984 | 0.386019349 | 5.28994168 | 4.27148069 | 0.185598997 | bounded / growing |
| hfx [W/m²] | 1.64685059 | 0.291473389 | 5.650089 | 11.2830019 | 0.00388071366 | growing / growing |
| shcxy [W/m²] | 1.76599121 | 0.303459167 | 5.81953488 | 0.0147108405 | 0.00404149259 | growing / growing |
| lh [W/m²] | 0.796089172 | 0.0287704468 | 27.6703792 | 0.228570109 | 0.0017307738 | growing / growing |
| eahxy [Pa] | 3.96972656 | 0.0180664062 | 219.72973 | 0.00274585213 | 3.43661364e-05 | bounded / growing |

Across all 169 fields at 300 steps: **96 materially larger, 8 comparable, 6 within, and 59 exact in both envelopes** by cumulative absolute magnitude. Every field and requested horizon has both absolute/relative endpoint and cumulative envelopes, ratios, locations, counts and trend data in [ulp_control_envelope.tsv](ulp_control_envelope.tsv) (29,575 rows). The full pooled side-by-side tables appear below; the TSV additionally retains every individual choice and fixture. The original [device table](device_envelope_vs_steps.tsv) is unchanged.

**Prior finding: actual measured scope.** The named [memory, copied byte for byte](w6c/prior_memory.md) points to [the perturbation script](../../pathA_20260822/perturbctl/perturb_input.py), [input report](../../pathA_20260822/perturbctl/perturb_report.json), [CPU control comparison](../../pathA_20260822/perturbctl/compare_cpu_vs_cpuprime2.json), and [CPU/device comparison](../../pathA_20260822/results/compare_20260828_021819/all_field_comparison.json). [Extracted measurements and source hashes](w6c/prior_evidence.json) record exactly what was read. This was the 400×400×100 nominal grid, four-rank, dt=1 s, 600 s integrated LES, not the Noah-MP standalone fixture.

The old script draws random perturbations r×10⁻⁷×(X+300 K), r uniform on [−1,1], separately for T and THM with seed 20260828, then rounds to float32. It changed **15,610,862 T values and 15,665,096 THM values**, out of 15,760,899 in each array. Both maximum absolute changes were 2.9802322387695312e−5 K; the largest relative change against X+300 was 1.0161448236350199e−7. Thus it was a distributed perturbation at the physical-temperature roundoff scale, **not exactly one ULP in one stored input value**. The stored perturbation-temperature fields also have a different ULP scale from X+300. The initial T-only control was ineffective because the integrated state used THM; its [comparison](../../pathA_20260822/perturbctl/compare_cpu_vs_cpuprime.json) is exact at 600 s and supplies no sensitivity evidence.

| Prior field | CPU/CPU′ max abs / RMSE | CPU/GPU max abs / RMSE |
| --- | --- | --- |
| SWDOWN | 125.98877 / 10.4517725 | 125.957275 / 10.4217679 |
| TSK | 4.53259277 / 0.170049034 | 3.38635254 / 0.168219072 |
| CLDFRA | 1 / 0.00310579308 | 1 / 0.0030771495 |
| RTHRATEN | 0.00064655735 / 4.79681508e-06 | 0.000685732825 / 4.78869527e-06 |

Both prior reports contain **61 failure entries covering the same 58 distinct fields** at 600 s: some fields have both an element-policy failure and a zero-support failure. The memory calls these “61 failing variables”; the underlying JSON distinguishes entries from fields. Their maxima and RMSEs are similar, not identical. Their maximum-error locations differ for TSK, CLDFRA and RTHRATEN. No full difference-field equality was established. The valid control was job 5751266; the ineffective T-only attempt was 5748499. The valid run records 600 steps, zero CFL warnings and SUCCESS COMPLETE WRF. Those are historical observations under the old policy; no part of that policy is imported here. The memory also reports WSM6 temperature-threshold flips in its short-horizon study; this task did not revalidate that separate attribution.

**Perturbations and execution.** A new [host observation driver](w6c/ulp_driver.F90) links the unchanged clean W6 no-FMA archives and unchanged OracleOutputMod object. Both unperturbed and perturbed trajectories run the same executable in separate processes. The command uses `-O3 -Mpreprocess -Mextend -Kieee -Mnofma`, with no `-acc`; [PBS script](run_w6c.pbs), [compiler record](w6c/runs/5831821.casper-pbs/compiler.txt), [library/source hashes](w6c/runs/5831821.casper-pbs/pins_before.sha256), [executable hash](w6c/runs/5831821.casper-pbs/executable.sha256), and [dynamic libraries](w6c/runs/5831821.casper-pbs/ldd.txt) are retained. Only this driver was compiled. W6b’s selected host arm and flags were kept fixed.

The frozen [fixture](snapshot_v1/common/StandaloneFixtureMod.F90) supplies 128 columns, four soil layers, up to three snow layers, the same options and parameter tables, deterministic forcing and a 60-second timestep. Every choice and baseline independently executes each of 1, 2, 5, 10, 30, 100 and 300 steps in warm/mixed/snowy/patchy: **140 runs total, including 112 perturbed runs**. The injection is `NEAREST(value,+1)` once after fixture initialization and before step 1; it is never reinjected. No fixture source, physics source, timestep, option or comparison flag changed.

The choices cover four different source columns and all four mixed-fixture thermal classes. `tv_s1` and `tv_s3` perturb canopy temperature at source columns 1 (warm) and 3 (shallow snow); `soil_s2` and `soil_s4` perturb top-soil temperature at source columns 2 (frozen, snow-free) and 4 (deep snow). In patchy, the fixture’s existing permutation maps these to physical columns 1,65,33,97 respectively. [GpuEnergyVarInTransferMod.F90](snapshot_v1/port/GpuEnergyVarInTransferMod.F90) maps TVXY to TemperatureCanopy at line 66 and TSLB to TemperatureSoilSnow at line 74; neither field is replaced by update_forcing. This directly targets the canopy and soil energy paths. Fully snowy canopy controls remain informative about suppressed sensitivity and are retained, rather than discarded.

| Choice | Fixture | Field / (i,k,j) | Before / after [K] | Before / after binary32 bits | Changed input words |
| --- | --- | --- | --- | --- | --- |
| tv_s1 | warm | tvxy / (1,1,1) | 288 / 288.000031 | 43900000 / 43900001 | 1 |
| tv_s1 | mixed | tvxy / (1,1,1) | 288 / 288.000031 | 43900000 / 43900001 | 1 |
| tv_s1 | snowy | tvxy / (1,1,1) | 266.5 / 266.500031 | 43854000 / 43854001 | 1 |
| tv_s1 | patchy | tvxy / (1,1,1) | 288 / 288.000031 | 43900000 / 43900001 | 1 |
| tv_s3 | warm | tvxy / (3,1,1) | 288.5 / 288.500031 | 43904000 / 43904001 | 1 |
| tv_s3 | mixed | tvxy / (3,1,1) | 270 / 270.000031 | 43870000 / 43870001 | 1 |
| tv_s3 | snowy | tvxy / (3,1,1) | 266.5 / 266.500031 | 43854000 / 43854001 | 1 |
| tv_s3 | patchy | tvxy / (65,1,1) | 270 / 270.000031 | 43870000 / 43870001 | 1 |
| soil_s2 | warm | tslb / (2,1,1) | 287 / 287.000031 | 438F8000 / 438F8001 | 1 |
| soil_s2 | mixed | tslb / (2,1,1) | 271 / 271.000031 | 43878000 / 43878001 | 1 |
| soil_s2 | snowy | tslb / (2,1,1) | 268 / 268.000031 | 43860000 / 43860001 | 1 |
| soil_s2 | patchy | tslb / (33,1,1) | 271 / 271.000031 | 43878000 / 43878001 | 1 |
| soil_s4 | warm | tslb / (4,1,1) | 287 / 287.000031 | 438F8000 / 438F8001 | 1 |
| soil_s4 | mixed | tslb / (4,1,1) | 268 / 268.000031 | 43860000 / 43860001 | 1 |
| soil_s4 | snowy | tslb / (4,1,1) | 268 / 268.000031 | 43860000 / 43860001 | 1 |
| soil_s4 | patchy | tslb / (97,1,1) | 268 / 268.000031 | 43860000 / 43860001 | 1 |

Every injection is +3.0517578125e−5 K and exactly one adjacent positive binary32 word. The first-step mapped input streams have exactly that one changed word and no other changes. All 21 forcing/time fields match at every step. The 127 unperturbed columns remain bit-identical in all 169 outputs throughout each control. The pooled control is the maximum over separate experiments; it never perturbs four values simultaneously. Pooled differing/element counts sum separate comparisons, so the same baseline is counted once per choice; they are not counts of distinct physical states.

| Choice | canhsxy C(300) | hfx C(300) | shcxy C(300) | lh C(300) | eahxy C(300) |
| --- | --- | --- | --- | --- | --- |
| tv_s1 | 0.000207066536 | 3.05175781e-05 | 3.05175781e-05 | 0.000228881836 | 0.000366210938 |
| tv_s3 | 0.00419473648 | 0.00389862061 | 0.00390625 | 0.000213623047 | 0.00048828125 |
| soil_s2 | 0.386019349 | 0.291473389 | 0.303459167 | 0.0287704468 | 0.0180664062 |
| soil_s4 | 0.00868523121 | 0.00768280029 | 0.00773620605 | 0.00172424316 | 0.001953125 |
| pooled | 0.386019349 | 0.291473389 | 0.303459167 | 0.0287704468 | 0.0180664062 |

All five pooled control maxima occur in `soil_s2`, mixed step 262, column (2,1), and identically at the corresponding patchy column 33. Thus a single ULP can amplify within this scheme: canopy temperature perturbations at these vegetated sites disappear from all observed outputs by step 4 (`tv_s1`) or 3 (`tv_s3`), while the mixed top-soil control persists and produces a late canopy/flux event. In the fully snowy canopy controls only TVXY remains different; this is not an active canopy-energy divergence. The individual trajectories and their exact/nonexact steps are retained in [analysis.json](w6c/analysis.json).

**Named fields at every requested horizon.** D denotes W6b independent device/host, U denotes the maximum of the separate 1-ULP host/host controls. All values below are absolute differences; canopy vapor pressure is Pa and the four flux/storage fields are W/m². Endpoint and cumulative relative maxima are retained in the full table below and TSV.

| Field | Steps | D cumulative | U cumulative | D/U cumulative | D endpoint | U endpoint | D/U endpoint |
| --- | --- | --- | --- | --- | --- | --- | --- |
| canhsxy | 1 | 0.00508415699 | 0.00419473648 | 1.21203251 | 0.00508415699 | 0.00419473648 | 1.21203251 |
| canhsxy | 2 | 0.00832462311 | 0.00419473648 | 1.98454018 | 0.00832462311 | 0.00399982929 | 2.0812446 |
| canhsxy | 5 | 0.441977382 | 0.00419473648 | 105.364755 | 0.441977382 | 0.00348353386 | 126.876155 |
| canhsxy | 10 | 0.441977382 | 0.00425761938 | 103.808571 | 0.00825929642 | 0.00425761938 | 1.93988604 |
| canhsxy | 30 | 0.635279179 | 0.00868523121 | 73.144763 | 0.00571608543 | 0.00415754318 | 1.37487097 |
| canhsxy | 100 | 1.80259538 | 0.00868523121 | 207.547195 | 0.371242523 | 0.000193119049 | 1922.35062 |
| canhsxy | 300 | 2.04201984 | 0.386019349 | 5.28994168 | 0.00882923603 | 0.000231385231 | 38.1581659 |
| hfx | 1 | 0.00445556641 | 0.00373840332 | 1.19183673 | 0.00445556641 | 0.00373840332 | 1.19183673 |
| hfx | 2 | 0.00798034668 | 0.00389862061 | 2.04696673 | 0.00798034668 | 0.00389862061 | 2.04696673 |
| hfx | 5 | 0.288467407 | 0.00420379639 | 68.6206897 | 0.281494141 | 0.00420379639 | 66.9618875 |
| hfx | 10 | 0.288467407 | 0.00434112549 | 66.4499121 | 0.00868988037 | 0.00433349609 | 2.00528169 |
| hfx | 30 | 0.612792969 | 0.00854492188 | 71.7142857 | 0.00445556641 | 0.00419616699 | 1.06181818 |
| hfx | 100 | 0.612792969 | 0.00854492188 | 71.7142857 | 0.281326294 | 1.52587891e-05 | 18437 |
| hfx | 300 | 1.64685059 | 0.291473389 | 5.650089 | 0.00794219971 | 2.28881836e-05 | 347 |
| shcxy | 1 | 0.00431060791 | 0.00384521484 | 1.12103175 | 0.00431060791 | 0.00384521484 | 1.12103175 |
| shcxy | 2 | 0.00790405273 | 0.00390625 | 2.0234375 | 0.00790405273 | 0.00390625 | 2.0234375 |
| shcxy | 5 | 0.299407959 | 0.00406646729 | 73.6285178 | 0.293228149 | 0.00406646729 | 72.108818 |
| shcxy | 10 | 0.299407959 | 0.00427246094 | 70.0785714 | 0.00854492188 | 0.00426483154 | 2.00357782 |
| shcxy | 30 | 0.614562988 | 0.00847625732 | 72.5040504 | 0.00431060791 | 0.00421142578 | 1.02355072 |
| shcxy | 100 | 0.642410278 | 0.00847625732 | 75.7893789 | 0.294197083 | 2.28881836e-05 | 12853.6667 |
| shcxy | 300 | 1.76599121 | 0.303459167 | 5.81953488 | 0.00792694092 | 7.62939453e-06 | 1039 |
| lh | 1 | 0.00148010254 | 0.000228881836 | 6.46666667 | 0.00148010254 | 0.000228881836 | 6.46666667 |
| lh | 2 | 0.00148010254 | 0.000228881836 | 6.46666667 | 0.00135803223 | 0.000122070312 | 11.125 |
| lh | 5 | 0.100357056 | 0.000823974609 | 121.796296 | 0.100357056 | 0.000274658203 | 365.388889 |
| lh | 10 | 0.100357056 | 0.000839233398 | 119.581818 | 0.0012512207 | 0.000381469727 | 3.28 |
| lh | 30 | 0.181213379 | 0.00172424316 | 105.097345 | 0.00163269043 | 0.000442504883 | 3.68965517 |
| lh | 100 | 0.503387451 | 0.00172424316 | 291.946903 | 0.0229187012 | 0.000120162964 | 190.730159 |
| lh | 300 | 0.796089172 | 0.0287704468 | 27.6703792 | 0.00696563721 | 9.91821289e-05 | 70.2307692 |
| eahxy | 1 | 0.00109863281 | 0.00048828125 | 2.25 | 0.00109863281 | 0.00048828125 | 2.25 |
| eahxy | 2 | 0.00109863281 | 0.00048828125 | 2.25 | 0.0009765625 | 0.000122070312 | 8 |
| eahxy | 5 | 0.0327148438 | 0.00109863281 | 29.7777778 | 0.0327148438 | 0.000366210938 | 89.3333333 |
| eahxy | 10 | 0.0327148438 | 0.00109863281 | 29.7777778 | 0.00109863281 | 0.000122070312 | 9 |
| eahxy | 30 | 0.124389648 | 0.001953125 | 63.6875 | 0.00280761719 | 0.000366210938 | 7.66666667 |
| eahxy | 100 | 3.90722656 | 0.001953125 | 2000.5 | 0.0202636719 | 0 | inf |
| eahxy | 300 | 3.96972656 | 0.0180664062 | 219.72973 | 0.00860595703 | 0.000305175781 | 28.2 |

**Growth comparison.** The unchanged W6b classify function fits E(n)=a+b×n over all 300 steps and the last 150 separately. “Growing” requires both slopes positive and either nondecreasing sampled endpoints with a final increase, or a steps-201–300 peak larger than both earlier disjoint 100-step peaks. Otherwise the finite-window label is bounded/oscillating. A monotone cumulative maximum alone supplies no growth evidence. These labels are descriptive, not asymptotic bounds.

| Arm: growing / bounded | warm | mixed | snowy | patchy | pooled fixtures |
| --- | --- | --- | --- | --- | --- |
| tv_s1 | 0 / 169 | 0 / 169 | 0 / 169 | 0 / 169 | 0 / 169 |
| tv_s3 | 0 / 169 | 0 / 169 | 0 / 169 | 0 / 169 | 0 / 169 |
| soil_s2 | 0 / 169 | 86 / 83 | 0 / 169 | 86 / 83 | 79 / 90 |
| soil_s4 | 0 / 169 | 8 / 161 | 8 / 161 | 8 / 161 | 1 / 168 |
| pooled | 0 / 169 | 85 / 84 | 8 / 161 | 85 / 84 | 70 / 99 |
| device | 7 / 162 | 73 / 96 | 49 / 120 | 73 / 96 | 67 / 102 |

The control’s **70 growing / 99 bounded** is numerically close to the device’s **67 / 102**, but it does not reproduce field membership or growth rates. There are 51 growing in both, 83 bounded in both, 16 device-growing/control-bounded and 19 device-bounded/control-growing: **35 of 169 classifications disagree**. Control has 69 exact fields; device has 59. The 16 device-growing/control-bounded fields are: `chb2xy`, `chbxy`, `evbxy`, `ghbxy`, `irbxy`, `qsnbotxy`, `runsbxy`, `shbxy`, `smois`, `snicexy`, `snliqxy`, `t2mbxy`, `tgbxy`, `tsnoxy`, `udrunoff`, `zsnsoxy`.

| Field | D whole slope | U whole slope | D/U signed slope | D late slope | U late slope | U peaks 1–100 / 101–200 / 201–300 |
| --- | --- | --- | --- | --- | --- | --- |
| canhsxy | -8.79120576e-06 | 1.55006702e-05 | -0.567150044 | 0.000535149589 | 6.02258978e-05 | 0.00868523121 / 0.00466704369 / 0.386019349 |
| hfx | 0.000166510437 | 1.06764492e-05 | 15.5960502 | 0.000778421736 | 4.73888385e-05 | 0.00854492188 / 0.00450134277 / 0.291473389 |
| shcxy | 0.000178523232 | 1.12851409e-05 | 15.8193179 | 0.000826758954 | 4.91666817e-05 | 0.00847625732 / 0.00431060791 / 0.303459167 |
| lh | 5.12734088e-05 | 6.19464923e-07 | 82.7704797 | 0.000308303543 | 5.01252899e-06 | 0.00172424316 / 0.000140190125 / 0.0287704468 |
| eahxy | -0.000343478989 | 3.89985073e-07 | -880.749065 | 0.000118640744 | 4.0150439e-06 | 0.001953125 / 0.000213623047 / 0.0180664062 |

Slopes have field units per 60-second step. The device hfx/shcxy whole-window slopes are about 15.6/15.8 times the pooled control slopes; lh is about 82.8 times. For canhsxy and eahxy the whole-window slopes have opposite signs and their growing/bounded labels are reversed. Their intermittent events are not described by a common exponential growth rate; no exponential or future-time extrapolation is fitted. The control TSV contains R² and per-fixture/choice slopes. Its classification method is byte-identical to W6b’s.

**Spatial-support diagnostic and causal limit.** After the primary result, a read-only [secondary calculation](compare_w6c_seed_columns.py) restricted retained device output to the same four source columns used for the controls, across all fixtures and 300 steps. It did not run new seeds or change the predeclared verdict. [All 80 field/choice/fixture measurements](w6c/device_at_seed_columns.tsv) are retained. Pooling on this common spatial support gives:

| Field | Device at seed columns C(300) | 1-ULP C(300) | Ratio on same spatial support |
| --- | --- | --- | --- |
| canhsxy | 0.472956896 | 0.386019349 | 1.22521552 |
| hfx | 0.300605774 | 0.291473389 | 1.0313318 |
| shcxy | 0.318481445 | 0.303459167 | 1.04950346 |
| lh | 0.134780884 | 0.0287704468 | 4.68469902 |
| eahxy | 0.0491943359 | 0.0180664062 | 2.72297297 |

All five magnitudes are comparable on this restricted support (1.03–4.68×), whereas the full-envelope comparison is materially larger (5.29–219.73×). The global device maxima sample 128 columns and repeated target arithmetic, versus four initial state coordinates in separate controls. Therefore the full-envelope result refutes reproduction by these four controls; it does not prove that no one-ULP perturbation at another site/time could reproduce a larger peak. An exhaustive spatial/time seed study or an injection matched to the actual target-operation differences remains unverified. The prior LES control used broad spatial perturbations and coupled atmospheric transport, so it cannot fill this gap.

**Suspected mechanism.** W6/W6b directly measured CPU/device elementary-math differences and a target-dependent integer-power lowering: host y**4 follows double products rounded to single; device y**4 follows single products. [GpuSurfaceEnergyFluxVegetatedMod.F90](snapshot_v1/port/GpuSurfaceEnergyFluxVegetatedMod.F90) uses TemperatureCanopy**4 in the canopy radiative term (line 299), derives the Newton temperature increment (319), maps it to HeatCanStorageChg (325), updates temperature (327), and tests iteration termination at abs(increment)≤0.01 (336–340). The canopy ice/liquid path also changes at the freezing point (306). Thus distributed, repeatedly injected target arithmetic differences entering an iterative, branched energy solve are a concrete suspect for canhsxy/hfx/shcxy/lh/eahxy. The mixed soil control’s late event demonstrates sensitivity of that path, but no new branch or iteration trace causally assigns each device peak to one operation. The existing solver criterion is quoted as source evidence; it was not changed and is not an output-comparison tolerance.

This is the requested **materially-larger outcome for the full envelopes**, not a finding that G1 has no power and not permission to accept 134.7%-of-typical canhsxy divergence. It establishes a discrepancy beyond the tested single-impulse envelope. Target-math injection, branch/stopping amplification, and a possible port defect have not been fully separated. Calling the discrepancy a proved transcription defect, or calling it fully explained chaos, would go beyond these measurements.

**Verification and jobs.** The baseline has 31027200 output values and 36768000 mapped input words byte-identical to the retained W6b host run; its output also equals the reference of the device comparison. Every one of the 140 independently run cases has exact binary-prefix agreement with its own 300-step run, complete dispatch, and host-only placement. No nonfinite outputs occurred. The raw audit checks each injection and all forcing, and confirms every unperturbed column is exact. A separate [NumPy verifier](verify_w6c.py) independently recomputed maxima, relative maxima, bit-difference counts, block peaks and ratios from **124,108,800 raw paired output values**, passing **384,475 exact table checks**: [verification](w6c/independent_verification.json). There are 316 unchanged snapshot hashes and 23 verified W6b deliverable hashes. The carried evidence is preserved, not rerun or reinterpreted as additional W6c branch coverage.

| PBS job | Node | Purpose | Exit |
| --- | --- | --- | --- |
| 5831821.casper-pbs | casper29 | W6c 140 host runs; one driver build; 56 s wall time | 0 |
| 5831640.casper-pbs | casper36 | W6b device sweeps, host control and power probe; carried forward | 0 |
| 5831552.casper-pbs | casper36 | W6 accepted mutants/baseline; carried forward | 1 under superseded normal-identity wording |
| 5831569.casper-pbs | casper36 | Original power/forcing attribution; carried forward | 0 |
| 5751266.casper-pbs | not identified in the read prior artifacts | Historical valid LES CPU perturbation; 600 steps | mpiexec 0, SUCCESS COMPLETE |
| 5748499.casper-pbs | not identified in the read prior artifacts | Historical ineffective T-only control | comparison exact |
| 5831530.casper-pbs | casper25 | User’s WRF build; queried only | still R when checked |

The W6c job requested account WYOM0247, casper, v100_32gb and used `../gpu_bind_pbs.sh` for every run. The executable itself is host-only and launches no GPU kernels. [Job/node/scratch](w6c/runs/5831821.casper-pbs/job.txt), [final PBS state](w6c/runs/5831821.casper-pbs/qstat_final.txt), [stdout](noahmp_w6c.o5831821), [post-run source/library hash check](w6c/runs/5831821.casper-pbs/pins_after_check.txt) and [WRF build observation](w6c/wrf_build_observed_after.txt) are retained. W6c analysis ran serially on the login host. No WRF source/build/job configuration outside the authorized diagnostic and scratch areas was changed. No files were deleted, renamed or moved. The site qstat cache wrapper initially attempted to log outside the authorized area and failed; subsequent scheduler queries used `/opt/pbs/bin/qstat` directly. This had no effect on any scientific check.

Reproduction commands (from w6_oracle):

```bash
qsub run_w6c.pbs
PYTHONDONTWRITEBYTECODE=1 python3 analyze_w6c.py w6c/runs/5831821.casper-pbs
PYTHONDONTWRITEBYTECODE=1 /glade/u/apps/opt/conda/envs/wrf_validate/bin/python3.10 verify_w6c.py
PYTHONDONTWRITEBYTECODE=1 python3 w6c/read_prior.py
PYTHONDONTWRITEBYTECODE=1 /glade/u/apps/opt/conda/envs/wrf_validate/bin/python3.10 compare_w6c_seed_columns.py
PYTHONDONTWRITEBYTECODE=1 python3 render_w6c_results.py
```

A new qsub receives a new job directory; pass that directory to the analyzer and update the verifier’s fixed result path for a new execution. Analysis reuses existing raw outputs; it does not rerun physics.

**Unverified:** all possible seed sites, signs, state variables and injection times; a perturbation distributed like device arithmetic; a unique per-operation/branch causal decomposition of device peaks; a definitive source-code port defect or its absence; behavior beyond 300 steps and asymptotic bounds; other fixtures and all previously unreached branches; GPU branch-counter equivalence; WRF integration/residency/fallback/decomposition and performance. Historical LES nodes were not identified in the prior files read. Historical raw NetCDF difference fields were not reprocessed in W6c; prior measured summaries and the generating script were read and hashed.

**W6b evidence carried forward verbatim.** The next three blocks are copied unchanged from W6B_RESULTS.md. References to fresh executions and W6b status inside them describe that historical work, not additional W6c runs. Their source file and linked deliverables retain their recorded hashes.

The host difference originates in **soil heat capacity**, before the final `soilenergy` reduction. The earlier W6 attribution solely to the output reduction was incomplete. [Upstream SoilThermalPropertyMod.F90:60](snapshot_v1/reference/SoilThermalPropertyMod.F90#L60) and [SoA GpuSoilThermalPropertyMod.F90:69](snapshot_v1/port/GpuSoilThermalPropertyMod.F90#L69) evaluate the same expression:

```fortran
I = SoilMoisture - SoilLiqWater
C = SoilLiqWater * ConstHeatCapacWater                         &
  + (1.0 - SoilMoistureSat) * SoilHeatCapacity                  &
  + (SoilMoistureSat - SoilMoisture) * ConstHeatCapacAir         &
  + I * ConstHeatCapacIce
```

Let `R` round to binary32, `FMA(a,b,c)` perform one binary32 fused multiply-add, `L` be liquid water, `M` total moisture, `S` saturation, and `Cw/Cs/Ca/Ci` the water/soil/air/ice capacities. The retained normal objects implement:

```text
I = R(M-L); A = R(S-M); D = R(1-S)
H = FMA(D, Cs, R(L*Cw))
upstream C = R(H + FMA(I, Ci, R(A*Ca)))
port     C = R(H + FMA(A, Ca, R(I*Ci)))
no-FMA C   = R(R(R(L*Cw)+R(D*Cs)) + R(R(A*Ca)+R(I*Ci)))
```

The source arithmetic is unchanged; normal code generation chooses which air/ice product is rounded before fusion. Disassembly shows the two alternatives at upstream offsets `0x246/0x25b` and port offsets `0x236/0x256`: [upstream object](w6b/host_v1/normal_soil_reference.asm), [port object](w6b/host_v1/normal_soil_port.asm). Both energy-output objects use the same final `FMA(product, 0.001, accumulated_energy)`, at `0x2178` and `0x1fd7`, respectively. The product is `R(R(thickness*C)*R(T-R(273.16)))`, in [upstream output](snapshot_v1/reference/EnergyVarOutTransferMod.F90#L181) and [port output](snapshot_v1/port/GpuEnergyVarOutTransferMod.F90#L163).

Linker wrappers capture inputs and outputs around the **unchanged original object code**: [energy trace](W6BTraceMod.F90), [capacity trace](W6BSoilTraceMod.F90). Wrapper output streams reproduce the original normal and no-FMA W6 streams byte for byte. All 61,440 normal capacity input tuples per arm are identical between upstream and port; only the heat-capacity operands of the energy reduction differ, with geometry and temperatures exact. [prove_w6b_contraction.py](prove_w6b_contraction.py) uses explicit binary32 rounding and `libm.fmaf` to reproduce all 30,720 normal energy outputs, all 30,720 no-FMA energy outputs, and 245,760 captured capacity results across both codegens/arms. There are **zero reconstruction mismatches**.

| Host control | warm differing | mixed differing | snowy differing | patchy differing | Total / interpretation |
|---|---|---|---|---|---|
| Normal physics | 0 | 69 | 93 | 69 | 231; reproduced contraction envelope |
| Only energy-output routines compiled with `-Mnofma` | 0 | 60 | 70 | 60 | 190; incomplete intervention, heat capacity still normal |
| Only SoilThermalProperty routines compiled with `-Mnofma` | 0 | 0 | 0 | 0 | 0; causal source intervention removes every difference |
| All host physics compiled with `-Mnofma` | 0 | 0 | 0 | 0 | 0; 3,102,720 / 3,102,720 exact |

The output-only intervention is retained as a failed attribution check, not excused or omitted. It is not the full no-FMA arm. **No differing value survives full `-Mnofma`, including every one of the original 231 coordinates.** [All 231 sites, normal and no-FMA values/bits](w6b/contraction_sites.tsv), [235 contributing layer differences and identical-input reconstructions](w6b/contraction_layers.tsv), [machine-readable proof](w6b/contraction_proof.json), and [all 169 fields’ normal/no-FMA envelopes by fixture](w6b/host_envelope.tsv) are retained. The 235 layer differences affect 231 outputs because four outputs have two contributing layers.

| Normal host field | Fixture | Differing values | Max abs | Max relative |
|---|---|---|---|---|
| soilenergy [kJ/m²] | warm | 0 | 0 | 0 |
| soilenergy [kJ/m²] | mixed | 69 | 0.0009765625 | 1.2428572991020604e-7 |
| soilenergy [kJ/m²] | snowy | 93 | 0.0009765625 | 6.081576441918968e-8 |
| soilenergy [kJ/m²] | patchy | 69 | 0.0009765625 | 1.2428572991020604e-7 |
| Each other field (168 fields) | all four | 0 | 0 | 0 |

Concrete example: mixed step 2, column `(28,1)`, soil layer 1 has `L=0.13391214609146118`, `M=0.27002090215682983`, `S=0.47600001096725464`, `Cs=2000000`, `Cw=4188000`, `Ca=1004.6400146484375`, `Ci=2094000`. The common `H` is 1608824; the fused air/ice tails are 285218.65625 upstream and 285218.6875 in the port. This gives capacities 1894042.625 and 1894042.75. With contraction removed on **these same captured inputs**, both give 1894042.75. The unchanged normal energy reductions yield `-16061.7705078125` / `C67AF715` and `-16061.771484375` / `C67AF716`. At exactly this coordinate in the full no-FMA trajectory, both yield `-16061.7099609375` / `C67AF6D7`. The different common no-FMA value reflects that its upstream trajectory also uses no-FMA; it is not substituted for the identical-input capacity intervention.

The integer-power result is **confirmed by a fresh GPU execution**, not inferred from disassembly alone. [power_lowering_probe.F90](power_lowering_probe.F90) evaluates the following on host and V100 for the same 20,000 binary32 inputs spanning approximately 0.001–10.001:

```fortran
! Three alternatives; the same input array is copied to the device.
v = y**4
square = y*y; v = square*square
yd = real(y,8); v = real((yd*yd)*(yd*yd))
```

| Comparison | Differing / 20,000 |
|---|---|
| host_pow4_vs_host_single_squares | 9983 |
| host_pow4_vs_host_double_squares | 0 |
| device_pow4_vs_device_single_squares | 0 |
| device_pow4_vs_device_double_squares | 9983 |
| host_vs_device_single_squares | 0 |
| host_vs_device_double_squares | 0 |

The host integer power matches double products rounded to single in every case; the device integer power matches single products in every case. Explicit single products agree host/device, and explicit double products agree host/device. Exactly 9,983 integer-power results differ between those precisions. All arguments/results here are finite and positive, so the probe’s exact numeric equality comparisons are also bit-identity comparisons (no signed-zero or NaN ambiguity). The [new result](w6b/runs/5831640.casper-pbs/power_lowering.csv), [build flags](w6b/runs/5831640.casper-pbs/power_build.log), and [actual GPU launch](w6b/runs/5831640.casper-pbs/power_launch.log) are retained. W6’s [host call-site disassembly](attribution_v1/operation_host.asm) additionally records `__ps_powi_1`. This is a compiler/target lowering property for these flags and inputs and can affect other ports; it is not a claim about every compiler or a unique explanation for each field’s error.

The three accepted mutants are **carried forward without rerunning them**. These compare each mutant against the clean normal host port on identical inputs; their acceptance is unchanged:

| Mutant | Literal change | Catching fixtures (differing values) | Catching arm; largest observed abs difference |
|---|---|---|---|
| constant | canopy ice capacity coefficient `6.6` → `6.6000003814697265625`; binary32 `40D33333` → `40D33334`, exactly 1 ULP | mixed: 5,046, patchy: 5,046 | host normal; `eahxy` 0.000122070312; mixed; s14; (83,1); k1 |
| branch | first rain-interception condition `(LeafAreaIndEff+StemAreaIndEff) > 0.0` → `<= 0.0` | warm: 217,648, mixed: 149,197, patchy: 149,197 | host normal; `eahxy` 166.014893; warm; s7; (105,1); k1 |
| mask | add `if (I == NoahmpIO%ITE .and. J == NoahmpIO%JTE) cycle` in both count/fill loops; drop column `(128,1)` | warm: 3,055, mixed: 2,401, snowy: 2,401, patchy: 2,401 | host normal; `forcplsm` 99749; warm; s1; (128,1); k1 |

The constant survives warm/snowy; the branch survives snowy. The mask additionally reports 3,810 column calls and 30 incomplete steps. These unchanged findings are retained in [original mutation evidence](runs/5831552.casper-pbs/mutants.json) and [W6_RESULTS.md](W6_RESULTS.md). No W6b mutant execution was performed.

The original coverage table is also **carried forward unchanged**. These are the original 30-step fixture observations, not new 300-step branch counts:

| Measurement | warm | mixed | snowy | patchy |
|---|---:|---:|---:|---:|
| Initial-to-step snow layers = 0 | 3840 | 1920 | 0 | 1920 |
| Initial-to-step snow layers = 1 | 0 | 0 | 0 | 0 |
| Initial-to-step snow layers = 2 | 0 | 960 | 0 | 960 |
| Initial-to-step snow layers = 3 | 0 | 960 | 3840 | 960 |
| Frozen-soil column-steps | 0 | 2880 | 3840 | 2880 |
| Frozen-soil layer-steps | 0 | 11520 | 15360 | 11520 |
| Fixture rain-flag precipitation | 548 | 275 | 0 | 275 |
| Fixture snow-flag precipitation | 0 | 273 | 548 | 273 |
| Actual partition: warm/rain temperature branch (probe 7) | 3840 | 960 | 0 | 960 |
| Actual partition: cold/snow temperature branch (probe 8) | 0 | 2461 | 3840 | 2461 |
| Actual partition: transitional temperature branch (probe 9) | 0 | 419 | 0 | 419 |
| Vegetated energy-flux branch (probe 100) | 3840 | 2880 | 0 | 2880 |
| Snow cover: SnowDepth > 0 (probe 515) | 0 | 2751 | 3840 | 2751 |
| Multi-layer snow compaction (option 2) (probe 843) | 0 | 1920 | 3840 | 1920 |
| Snow split/redistribute: top thickness > 0.05 (probe 556) | 0 | 137 | 548 | 137 |
| Snow redistribute: second thickness > 0.2 (probe 563) | 0 | 137 | 548 | 137 |
| Subfreezing-soil supercooling evaluations (probe 934) | 0 | 11520 | 15360 | 11520 |
| Melting branch (layer executions) (probe 937) | 0 | 262 | 0 | 262 |
| Freezing branch (layer executions) (probe 938) | 0 | 1570 | 3968 | 1570 |
| Thin snow with zero explicit layers (probe 939) | 0 | 831 | 0 | 831 |
| Snow+soil geometry loop iterations (4/6/7 layers) (probe 124) | 15360 | 20160 | 26880 | 20160 |

Coverage remains 827 observed edges out of 2,837 instrumented edges, with 2,010 unobserved edges, 1,544 probes and 113 instrumented files. [All edge counts](coverage_summary_v1/branch_edges.tsv), [complete unreached-branch list](coverage_summary_v1/unreached_branches.tsv), [coverage summary](coverage_summary_v1/fixture_coverage.json), and [manifest/omitted procedures](coverage_snapshot_v1/coverage_manifest.json) remain in place. Counters are from the host probe build; normal instrumentation changed the same 69/93/69 `soilenergy` values while all other 168 observed fields matched. This is not a GPU instruction-level coverage trace, and uninstrumented utility/functions remain outside that count.

Explicit gaps in these fixtures:

- One explicit snow layer; complete snow-layer removal/merging (`SnowIce <= 0.1`, thin-pack collapse, thickness below minimum); one-to-two-layer splitting and two-to-three-layer creation. Redistribution of already existing two/three-layer snow is reached.
- Nighttime (`CosSolarZenithAngle <= 0`, probe 3); invalid radiation fractions; southern-hemisphere phenology and December/January interpolation wrap; the cropland and wetland vegetation-type special cases (probes 122–123).
- Open-water masks, mixed land/water packing, zero-packed-column tiles, sea-ice masks, glacier and urban columns; all current fixtures are land, USGS vegetation class 7 and soil class 4. `patchy` rearranges thermal classes; it is not a land/water-mask fixture.
- Changing masks, multiple J rows, tiles/domains, IO owner/allocation changes after initial entry, changing parameter tables/static configuration, and non-clean status or parameter-pack fallback/replay. No claim of WRF residency correctness follows.
- The positive capability rejection branches: SNICAR, crop, dynamic vegetation, MMF/VIC/Xinanjiang/dynamic-VIC runoff, groundwater TOPMODEL/equilibrium-table/MMF, wetland, tile drainage, irrigation, BATS albedo, AR25 snow cover, Anderson compaction, Chen97 drag, Jarvis stomata, Koren supercooling, urban option/column, glacier, sea ice, WRF-Hydro, alternative land use, five soil layers, and surface scheme 2. All 27 positive-control returns are unobserved in this fixture matrix.
- Additional rare branches and false edges are enumerated individually, by exact predicate/source line and zero counts, in `unreached_branches.tsv`; the instrumented list is not asserted to cover uninstrumented utility/function branches.

**Full pooled envelope comparison at all requested horizons.** Each D/U cell gives device max / pooled-control max. Absolute and relative maxima are computed independently and may occur at different coordinates. Relatives are abs(candidate−reference)/abs(reference), with nonzero/zero infinity. The final two ratio columns divide cumulative maxima. Trend columns refer to the full 300-step series at every horizon, matching W6b’s table convention. Every individual choice/fixture has the same data columns in the TSV; finite nonzero/zero ratios and undefined ratios are retained without floors.

| Field | Steps | Endpoint abs D/U | Endpoint rel D/U | Cumulative abs D/U | Cumulative rel D/U | Cumulative abs ratio | Cumulative rel ratio | Trend D/U | Magnitude verdict |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| acc_dwaterxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| acc_dwaterxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| acc_dwaterxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| acc_dwaterxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| acc_dwaterxy | 30 | 0 / 0 | 0 / 0 | 0.00048828125 / 0 | 1 / 0 | inf | inf | growing / growing | materially_larger |
| acc_dwaterxy | 100 | 0.00048828125 / 0 | 1 / 0 | 0.00146484375 / 0.00048828125 | inf / 1 | 3 | inf | growing / growing | comparable |
| acc_dwaterxy | 300 | 0.0009765625 / 0 | inf / 0 | 0.00146484375 / 0.0009765625 | inf / inf | 1.5 | — | growing / growing | comparable |
| acc_ecanxy | 1 | 1.25728548e-08 / 0 | 0.00158305155 / 0 | 1.25728548e-08 / 0 | 0.00158305155 / 0 | inf | inf | bounded / growing | materially_larger |
| acc_ecanxy | 2 | 1.88592821e-08 / 0 | 0.0221311741 / 0 | 1.88592821e-08 / 0 | 0.0221311741 / 0 | inf | inf | bounded / growing | materially_larger |
| acc_ecanxy | 5 | 2.44472176e-08 / 4.65661287e-09 | 0.00227470634 / 1.89772064e-06 | 2.44472176e-08 / 1.00117177e-08 | 0.0221311741 / 3.59434731e-06 | 2.44186047 | 6157.21636 | bounded / growing | comparable |
| acc_ecanxy | 10 | 3.3294782e-08 / 1.62981451e-09 | 4.6095401e-05 / 2.65403634e-06 | 1.83004886e-07 / 1.00117177e-08 | 0.0221311741 / 7.07335107e-06 | 18.2790698 | 3128.81036 | bounded / growing | materially_larger |
| acc_ecanxy | 30 | 5.18048182e-08 / 3.14321369e-09 | 5.70643948e-05 / 1.01809125e-05 | 2.13761814e-06 / 2.37487257e-08 | 0.0221311741 / 1.19838639e-05 | 90.0098039 | 1846.74778 | bounded / growing | materially_larger |
| acc_ecanxy | 100 | 4.10334906e-07 / 2.09547579e-09 | 0.00170555837 / 9.01001914e-06 | 6.32251613e-06 / 2.37487257e-08 | 0.0221311741 / 1.81481258e-05 | 266.22549 | 1219.47436 | bounded / growing | materially_larger |
| acc_ecanxy | 300 | 1.54832378e-07 / 3.43425199e-09 | 0.000687749418 / 7.66652837e-06 | 6.32251613e-06 / 5.55126462e-07 | 0.0329085377 / 0.00181003153 | 11.3893258 | 18.1811959 | bounded / growing | materially_larger |
| acc_edirxy | 1 | 2.09547579e-09 / 2.09547579e-09 | 0.000641920077 / 1.79558746e-05 | 2.09547579e-09 / 2.09547579e-09 | 0.000641920077 / 1.79558746e-05 | 1 | 35.749864 | bounded / bounded | within |
| acc_edirxy | 2 | 3.31783667e-09 / 2.85217538e-09 | 3.65074793e-05 / 1.1145504e-05 | 3.31783667e-09 / 2.85217538e-09 | 0.000641920077 / 1.79558746e-05 | 1.16326531 | 35.749864 | bounded / bounded | comparable |
| acc_edirxy | 5 | 2.23866664e-07 / 2.03726813e-09 | 0.00092434017 / 9.38408531e-06 | 2.24041287e-07 / 2.85217538e-09 | 0.00092434017 / 1.79558746e-05 | 78.5510204 | 51.4784263 | bounded / bounded | materially_larger |
| acc_edirxy | 10 | 3.31783667e-09 / 2.91038305e-09 | 6.75816541e-05 / 1.15863228e-05 | 2.24041287e-07 / 2.91038305e-09 | 0.00092434017 / 1.79558746e-05 | 76.98 | 51.4784263 | bounded / bounded | materially_larger |
| acc_edirxy | 30 | 4.48198989e-09 / 8.14907253e-10 | 0.000301248579 / 1.88785342e-05 | 2.24041287e-07 / 3.02679837e-09 | 0.00158826137 / 1.88785342e-05 | 74.0192308 | 84.130545 | bounded / bounded | materially_larger |
| acc_edirxy | 100 | 2.65426934e-08 / 2.01907824e-10 | 0.0005316536 / 1.12240346e-05 | 2.27283454e-06 / 3.66708264e-09 | 0.0590612256 / 1.88785342e-05 | 619.793651 | 3128.48577 | bounded / bounded | materially_larger |
| acc_edirxy | 300 | 9.42964107e-09 / 2.80124368e-10 | 0.00169223276 / 1.12043391e-05 | 2.27824785e-06 / 1.09630491e-08 | 0.228570025 / 0.000457496961 | 207.811515 | 499.60993 | bounded / bounded | materially_larger |
| acc_etranixy | 1 | 3.48165941e-13 / 6.39488462e-14 | 5.31829113e-05 / 1.26849343e-05 | 3.48165941e-13 / 6.39488462e-14 | 5.31829113e-05 / 1.26849343e-05 | 5.44444444 | 4.19260438 | bounded / bounded | materially_larger |
| acc_etranixy | 2 | 2.23820962e-13 / 2.48689958e-14 | 2.6591511e-05 / 3.25346459e-06 | 3.48165941e-13 / 6.39488462e-14 | 5.31829113e-05 / 1.26849343e-05 | 5.44444444 | 4.19260438 | bounded / bounded | materially_larger |
| acc_etranixy | 5 | 2.27586838e-11 / 3.90798505e-14 | 0.00143583781 / 1.61050306e-06 | 2.27586838e-11 / 7.99360578e-14 | 0.0014750715 / 1.26849343e-05 | 284.711111 | 116.285308 | bounded / bounded | materially_larger |
| acc_etranixy | 10 | 1.63424829e-13 / 4.61852778e-14 | 4.62521909e-05 / 3.34771483e-06 | 2.27586838e-11 / 1.15463195e-13 | 0.0014750715 / 1.26849343e-05 | 197.107692 | 116.285308 | bounded / bounded | materially_larger |
| acc_etranixy | 30 | 2.00728323e-13 / 8.52651283e-14 | 5.75626632e-05 / 1.0094223e-05 | 2.27586838e-11 / 2.09610107e-13 | 0.00341347903 / 1.26849343e-05 | 108.576271 | 269.097099 | bounded / bounded | materially_larger |
| acc_etranixy | 100 | 1.3500312e-12 / 5.99520433e-15 | 0.00171430966 / 9.0201468e-06 | 1.0673773e-10 / 2.09610107e-13 | 0.00496661116 / 1.80314534e-05 | 509.220339 | 275.441532 | bounded / bounded | materially_larger |
| acc_etranixy | 300 | 3.23296945e-13 / 8.04911693e-15 | 9.34730367e-05 / 1.23703475e-05 | 1.17511334e-10 / 1.28352884e-12 | 0.0329860081 / 0.00182354213 | 91.5533258 | 18.0889751 | bounded / bounded | materially_larger |
| acc_etranxy | 1 | 3.30619514e-08 / 6.05359674e-09 | 5.30341833e-05 / 1.26474018e-05 | 3.30619514e-08 / 6.05359674e-09 | 5.30341833e-05 / 1.26474018e-05 | 5.46153846 | 4.19328683 | bounded / bounded | materially_larger |
| acc_etranxy | 2 | 2.16532499e-08 / 2.79396772e-09 | 2.65214111e-05 / 3.27069409e-06 | 3.30619514e-08 / 6.05359674e-09 | 5.30341833e-05 / 1.26474018e-05 | 5.46153846 | 4.19328683 | bounded / bounded | materially_larger |
| acc_etranxy | 5 | 2.17463821e-06 / 3.7252903e-09 | 0.00143572704 / 1.60613915e-06 | 2.17463821e-06 / 7.68341124e-09 | 0.00147501961 / 1.26474018e-05 | 283.030303 | 116.626295 | bounded / bounded | materially_larger |
| acc_etranxy | 10 | 1.55996531e-08 / 4.65661287e-09 | 4.61631565e-05 / 3.38038301e-06 | 2.17463821e-06 / 1.11758709e-08 | 0.00147501961 / 1.26474018e-05 | 194.583333 | 116.626295 | bounded / bounded | materially_larger |
| acc_etranxy | 30 | 1.90921128e-08 / 7.91624188e-09 | 5.75184379e-05 / 1.01105704e-05 | 2.17463821e-06 / 2.00234354e-08 | 0.00341340597 / 1.26474018e-05 | 108.604651 | 269.889897 | bounded / bounded | materially_larger |
| acc_etranxy | 100 | 1.2741657e-07 / 5.67524694e-10 | 0.00171424852 / 8.98778733e-06 | 1.02152117e-05 / 2.00234354e-08 | 0.00496655346 / 1.79476427e-05 | 510.162791 | 276.724556 | bounded / bounded | materially_larger |
| acc_etranxy | 300 | 3.09664756e-08 / 7.9307938e-10 | 9.30233651e-05 / 9.68278486e-06 | 1.12543348e-05 / 1.21515768e-07 | 0.0329857835 / 0.00182349515 | 92.6162505 | 18.089318 | bounded / bounded | materially_larger |
| acc_glaflwxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| acc_glaflwxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| acc_glaflwxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| acc_glaflwxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| acc_glaflwxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| acc_glaflwxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| acc_glaflwxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| acc_prcpxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| acc_prcpxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| acc_prcpxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| acc_prcpxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| acc_prcpxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| acc_prcpxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| acc_prcpxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| acc_qinsurxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| acc_qinsurxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| acc_qinsurxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| acc_qinsurxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| acc_qinsurxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| acc_qinsurxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| acc_qinsurxy | 300 | 1.20810029e-11 / 0 | 0.000410092509 / 0 | 3.00010683e-10 / 6.00020478e-10 | 1 / 0.0425922256 | 0.50000074 | 23.4784631 | growing / growing | within |
| acc_qsevaxy | 1 | 3.55271368e-14 / 3.46389584e-14 | 3.12027206e-06 / 3.26619652e-06 | 3.55271368e-14 / 3.46389584e-14 | 3.12027206e-06 / 3.26619652e-06 | 1.02564103 | 0.955322815 | bounded / bounded | comparable |
| acc_qsevaxy | 2 | 5.5067062e-14 / 4.79616347e-14 | 5.77218418e-06 / 4.20190855e-06 | 5.5067062e-14 / 4.79616347e-14 | 5.77218418e-06 / 4.20190855e-06 | 1.14814815 | 1.37370533 | bounded / bounded | comparable |
| acc_qsevaxy | 5 | 3.73123754e-12 / 3.37507799e-14 | 0.000661965456 / 9.37242154e-06 | 3.73479025e-12 / 4.79616347e-14 | 0.000661965456 / 9.92869841e-06 | 77.8703704 | 66.6719271 | bounded / bounded | materially_larger |
| acc_qsevaxy | 10 | 5.5067062e-14 / 4.79616347e-14 | 5.2073657e-06 / 4.14374784e-06 | 3.73479025e-12 / 4.79616347e-14 | 0.000661965456 / 9.92869841e-06 | 77.8703704 | 66.6719271 | bounded / bounded | materially_larger |
| acc_qsevaxy | 30 | 7.46069873e-14 / 1.33226763e-14 | 5.95112342e-06 / 1.10963858e-06 | 3.73479025e-12 / 5.15143483e-14 | 0.000661965456 / 9.92869841e-06 | 72.5 | 66.6719271 | bounded / bounded | materially_larger |
| acc_qsevaxy | 100 | 4.42312853e-13 / 0 | 3.02006671e-05 / 0 | 3.78799214e-11 / 6.1284311e-14 | 0.00272883759 / 9.92869841e-06 | 618.101449 | 274.843436 | bounded / bounded | materially_larger |
| acc_qsevaxy | 300 | 1.58095759e-13 / 0 | 9.0208295e-06 / 0 | 3.79714038e-11 / 6.1284311e-14 | 0.00272883759 / 9.92869841e-06 | 619.594203 | 274.843436 | bounded / bounded | materially_larger |
| acc_ssoilxy | 1 | 0.000434875488 / 0.000244140625 | 0.000519716321 / 4.23276402e-06 | 0.000434875488 / 0.000244140625 | 0.000519716321 / 4.23276402e-06 | 1.78125 | 122.784147 | growing / growing | comparable |
| acc_ssoilxy | 2 | 0.000297546387 / 0.00025177002 | 0.000133540659 / 3.95782054e-06 | 0.000434875488 / 0.00025177002 | 0.000519716321 / 4.23276402e-06 | 1.72727273 | 122.784147 | growing / growing | comparable |
| acc_ssoilxy | 5 | 0.034538269 / 0.000297546387 | 0.00063489962 / 4.06442997e-06 | 0.0351715088 / 0.00040435791 | 0.000646935417 / 4.23276402e-06 | 86.9811321 | 152.839944 | growing / growing | materially_larger |
| acc_ssoilxy | 10 | 0.000427246094 / 0.00025177002 | 0.000524986863 / 2.04138999e-06 | 0.0351715088 / 0.00040435791 | 0.000646935417 / 4.23276402e-06 | 86.9811321 | 152.839944 | growing / growing | materially_larger |
| acc_ssoilxy | 30 | 0.000457763672 / 0.000350952148 | 0.000365100245 / 3.40289089e-06 | 0.0410270691 / 0.000427246094 | 0.00920939892 / 9.98112799e-06 | 96.0267857 | 922.681177 | growing / growing | materially_larger |
| acc_ssoilxy | 100 | 0.0322380066 / 4.19616699e-05 | 0.00123495881 / 1.13163543e-06 | 0.345817566 / 0.000534057617 | 0.00920939892 / 4.83345374e-05 | 647.528571 | 190.534541 | growing / growing | materially_larger |
| acc_ssoilxy | 300 | 0.00116729736 / 0.000518798828 | 0.00327309726 / 1.56029257e-05 | 0.765289307 / 0.031080246 | 0.298664342 / 0.00110050312 | 24.6230132 | 271.388911 | growing / growing | materially_larger |
| acsnom | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| acsnom | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| acsnom | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| acsnom | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| acsnom | 30 | 9.53674316e-06 / 0 | 0.00117419128 / 0 | 9.53674316e-06 / 0 | 0.0029154519 / 0 | inf | inf | growing / growing | materially_larger |
| acsnom | 100 | 1.09672546e-05 / 0 | 2.05807531e-05 / 0 | 1.09672546e-05 / 0 | 0.0029154519 / 0 | inf | inf | growing / growing | materially_larger |
| acsnom | 300 | 0.000241279602 / 3.60012054e-05 | 0.000910496944 / 0.000557937258 | 0.000250339508 / 3.60012054e-05 | 0.0250207125 / 0.0425922008 | 6.95364238 | 0.587448219 | growing / growing | materially_larger |
| acsnow | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| acsnow | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| acsnow | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| acsnow | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| acsnow | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| acsnow | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| acsnow | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| albedo | 1 | 2.98023224e-08 / 0 | 1.19163449e-07 / 0 | 2.98023224e-08 / 0 | 1.19163449e-07 / 0 | inf | inf | growing / growing | materially_larger |
| albedo | 2 | 1.1920929e-07 / 0 | 3.28172995e-07 / 0 | 1.1920929e-07 / 0 | 3.28172995e-07 / 0 | inf | inf | growing / growing | materially_larger |
| albedo | 5 | 1.78813934e-07 / 0 | 2.84415806e-07 / 0 | 1.78813934e-07 / 0 | 3.28175149e-07 / 0 | inf | inf | growing / growing | materially_larger |
| albedo | 10 | 1.78813934e-07 / 0 | 3.27652029e-07 / 0 | 1.78813934e-07 / 0 | 3.28175149e-07 / 0 | inf | inf | growing / growing | materially_larger |
| albedo | 30 | 2.38418579e-07 / 0 | 4.36040253e-07 / 0 | 2.38418579e-07 / 0 | 4.36811551e-07 / 0 | inf | inf | growing / growing | materially_larger |
| albedo | 100 | 8.34465027e-07 / 0 | 1.20444012e-06 / 0 | 9.53674316e-07 / 5.96046448e-08 | 1.38407454e-06 / 2.35732914e-07 | 16 | 5.8713674 | growing / growing | materially_larger |
| albedo | 300 | 5.03659248e-06 / 1.37090683e-06 | 1.88908563e-05 / 4.92118087e-06 | 0.00566789508 / 1.37090683e-06 | 0.0212125092 / 4.92118087e-06 | 4134.41304 | 4310.45105 | growing / growing | materially_larger |
| alboldxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| alboldxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| alboldxy | 5 | 1.1920929e-07 / 0 | 1.83422445e-07 / 0 | 1.1920929e-07 / 0 | 1.83422445e-07 / 0 | inf | inf | growing / growing | materially_larger |
| alboldxy | 10 | 2.38418579e-07 / 0 | 3.65640439e-07 / 0 | 2.38418579e-07 / 0 | 3.65640439e-07 / 0 | inf | inf | growing / growing | materially_larger |
| alboldxy | 30 | 7.15255737e-07 / 0 | 1.08311343e-06 / 0 | 7.15255737e-07 / 0 | 1.08785183e-06 / 0 | inf | inf | growing / growing | materially_larger |
| alboldxy | 100 | 1.60932541e-06 / 0 | 2.33706097e-06 / 0 | 1.7285347e-06 / 0 | 2.51673804e-06 / 0 | inf | inf | growing / growing | materially_larger |
| alboldxy | 300 | 2.98023224e-06 / 0 | 3.99120785e-06 / 0 | 2.98023224e-06 / 5.96046448e-08 | 4.02795822e-06 / 8.16886548e-08 | 50 | 49.3086614 | growing / growing | materially_larger |
| albsfcdifxy | 1 | 2.98023224e-08 / 0 | 7.46588297e-08 / 0 | 2.98023224e-08 / 0 | 7.46588297e-08 / 0 | inf | inf | growing / growing | materially_larger |
| albsfcdifxy | 2 | 8.94069672e-08 / 0 | 2.03760758e-07 / 0 | 8.94069672e-08 / 0 | 2.03760758e-07 / 0 | inf | inf | growing / growing | materially_larger |
| albsfcdifxy | 5 | 1.1920929e-07 / 0 | 1.90173362e-07 / 0 | 1.1920929e-07 / 0 | 2.27380768e-07 / 0 | inf | inf | growing / growing | materially_larger |
| albsfcdifxy | 10 | 1.78813934e-07 / 0 | 3.03119172e-07 / 0 | 1.78813934e-07 / 0 | 3.03182721e-07 / 0 | inf | inf | growing / growing | materially_larger |
| albsfcdifxy | 30 | 1.78813934e-07 / 0 | 4.53129767e-07 / 0 | 2.38418579e-07 / 2.23517418e-08 | 5.2924122e-07 / 3.02944377e-07 | 10.6666667 | 1.7469914 | growing / growing | materially_larger |
| albsfcdifxy | 100 | 7.74860382e-07 / 5.96046448e-08 | 1.12109992e-06 / 8.58337712e-08 | 8.94069672e-07 / 8.94069672e-08 | 1.57003483e-06 / 3.60133574e-07 | 10 | 4.35959029 | growing / growing | materially_larger |
| albsfcdifxy | 300 | 1.49905682e-05 / 1.57952309e-06 | 3.92892693e-05 / 1.25450244e-05 | 0.0187770426 / 1.60932541e-06 | 0.0630608088 / 1.38666946e-05 | 11667.6481 | 4547.64534 | growing / growing | materially_larger |
| albsfcdirxy | 1 | 5.96046448e-08 / 0 | 1.51296482e-07 / 0 | 5.96046448e-08 / 0 | 1.51296482e-07 / 0 | inf | inf | growing / growing | materially_larger |
| albsfcdirxy | 2 | 5.96046448e-08 / 0 | 2.26947539e-07 / 0 | 5.96046448e-08 / 0 | 2.26947539e-07 / 0 | inf | inf | growing / growing | materially_larger |
| albsfcdirxy | 5 | 1.49011612e-07 / 0 | 3.31298805e-07 / 0 | 1.49011612e-07 / 0 | 3.31298805e-07 / 0 | inf | inf | growing / growing | materially_larger |
| albsfcdirxy | 10 | 1.78813934e-07 / 0 | 3.02135296e-07 / 0 | 1.78813934e-07 / 0 | 3.77367263e-07 / 0 | inf | inf | growing / growing | materially_larger |
| albsfcdirxy | 30 | 1.78813934e-07 / 0 | 5.26973714e-07 / 0 | 2.38418579e-07 / 0 | 6.02909627e-07 / 0 | inf | inf | growing / growing | materially_larger |
| albsfcdirxy | 100 | 7.74860382e-07 / 5.96046448e-08 | 1.12109992e-06 / 8.58337712e-08 | 8.94069672e-07 / 8.94069672e-08 | 1.97202597e-06 / 2.09633278e-07 | 10 | 9.40702729 | growing / growing | materially_larger |
| albsfcdirxy | 300 | 1.50501728e-05 / 1.4603138e-06 | 4.93857107e-05 / 1.17414733e-05 | 0.0190443695 / 1.49011612e-06 | 0.0757070111 / 1.35225429e-05 | 12780.46 | 5598.57798 | growing / growing | materially_larger |
| albsnowdifxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| albsnowdifxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| albsnowdifxy | 5 | 1.1920929e-07 / 0 | 1.83422445e-07 / 0 | 1.1920929e-07 / 0 | 1.83422445e-07 / 0 | inf | inf | growing / growing | materially_larger |
| albsnowdifxy | 10 | 2.38418579e-07 / 0 | 3.65640439e-07 / 0 | 2.38418579e-07 / 0 | 3.65640439e-07 / 0 | inf | inf | growing / growing | materially_larger |
| albsnowdifxy | 30 | 7.15255737e-07 / 0 | 1.08311343e-06 / 0 | 7.15255737e-07 / 0 | 1.08785183e-06 / 0 | inf | inf | growing / growing | materially_larger |
| albsnowdifxy | 100 | 1.60932541e-06 / 0 | 2.33706097e-06 / 0 | 1.7285347e-06 / 0 | 2.51673804e-06 / 0 | inf | inf | growing / growing | materially_larger |
| albsnowdifxy | 300 | 2.98023224e-06 / 0 | 3.99120785e-06 / 0 | 2.98023224e-06 / 5.96046448e-08 | 4.02795822e-06 / 8.16886548e-08 | 50 | 49.3086614 | growing / growing | materially_larger |
| albsnowdirxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| albsnowdirxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| albsnowdirxy | 5 | 1.1920929e-07 / 0 | 1.83422445e-07 / 0 | 1.1920929e-07 / 0 | 1.83422445e-07 / 0 | inf | inf | growing / growing | materially_larger |
| albsnowdirxy | 10 | 2.38418579e-07 / 0 | 3.65640439e-07 / 0 | 2.38418579e-07 / 0 | 3.65640439e-07 / 0 | inf | inf | growing / growing | materially_larger |
| albsnowdirxy | 30 | 7.15255737e-07 / 0 | 1.08311343e-06 / 0 | 7.15255737e-07 / 0 | 1.08785183e-06 / 0 | inf | inf | growing / growing | materially_larger |
| albsnowdirxy | 100 | 1.60932541e-06 / 0 | 2.33706097e-06 / 0 | 1.7285347e-06 / 0 | 2.51673804e-06 / 0 | inf | inf | growing / growing | materially_larger |
| albsnowdirxy | 300 | 2.98023224e-06 / 0 | 3.99120785e-06 / 0 | 2.98023224e-06 / 5.96046448e-08 | 4.02795822e-06 / 8.16886548e-08 | 50 | 49.3086614 | growing / growing | materially_larger |
| albsoildifxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| albsoildifxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| albsoildifxy | 5 | 0 / 1.49011612e-08 | 0 / 1.62027915e-07 | 0 / 2.98023224e-08 | 0 / 1.63764058e-07 | 0 | 0 | bounded / bounded | within |
| albsoildifxy | 10 | 0 / 5.21540642e-08 | 0 / 5.67354227e-07 | 0 / 5.96046448e-08 | 0 / 5.67354227e-07 | 0 | 0 | bounded / bounded | within |
| albsoildifxy | 30 | 5.96046448e-08 / 2.23517418e-08 | 4.87185202e-07 / 2.43588546e-07 | 5.96046448e-08 / 5.96046448e-08 | 5.68331651e-07 / 5.67610016e-07 | 1 | 1.00127136 | bounded / bounded | within |
| albsoildifxy | 100 | 1.56462193e-07 / 8.19563866e-08 | 1.71557793e-06 / 8.98636058e-07 | 1.63912773e-07 / 1.04308128e-07 | 1.71557793e-06 / 1.05992368e-06 | 1.57142857 | 1.61858628 | bounded / bounded | comparable |
| albsoildifxy | 300 | 0 / 0 | 0 / 0 | 2.68220901e-07 / 1.04308128e-07 | 2.97813872e-06 / 1.05992368e-06 | 2.57142857 | 2.80976713 | bounded / bounded | comparable |
| albsoildirxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| albsoildirxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| albsoildirxy | 5 | 0 / 1.49011612e-08 | 0 / 1.62027915e-07 | 0 / 2.98023224e-08 | 0 / 1.63764058e-07 | 0 | 0 | bounded / bounded | within |
| albsoildirxy | 10 | 0 / 5.21540642e-08 | 0 / 5.67354227e-07 | 0 / 5.96046448e-08 | 0 / 5.67354227e-07 | 0 | 0 | bounded / bounded | within |
| albsoildirxy | 30 | 5.96046448e-08 / 2.23517418e-08 | 4.87185202e-07 / 2.43588546e-07 | 5.96046448e-08 / 5.96046448e-08 | 5.68331651e-07 / 5.67610016e-07 | 1 | 1.00127136 | bounded / bounded | within |
| albsoildirxy | 100 | 1.56462193e-07 / 8.19563866e-08 | 1.71557793e-06 / 8.98636058e-07 | 1.63912773e-07 / 1.04308128e-07 | 1.71557793e-06 / 1.05992368e-06 | 1.57142857 | 1.61858628 | bounded / bounded | comparable |
| albsoildirxy | 300 | 0 / 0 | 0 / 0 | 2.68220901e-07 / 1.04308128e-07 | 2.97813872e-06 / 1.05992368e-06 | 2.57142857 | 2.80976713 | bounded / bounded | comparable |
| aparxy | 1 | 7.62939453e-06 / 0 | 8.22872227e-08 / 0 | 7.62939453e-06 / 0 | 8.22872227e-08 / 0 | inf | inf | growing / growing | materially_larger |
| aparxy | 2 | 1.52587891e-05 / 0 | 1.57622349e-07 / 0 | 1.52587891e-05 / 0 | 1.57622349e-07 / 0 | inf | inf | growing / growing | materially_larger |
| aparxy | 5 | 3.05175781e-05 / 0 | 1.46519052e-07 / 0 | 4.57763672e-05 / 0 | 2.11140877e-07 / 0 | inf | inf | growing / growing | materially_larger |
| aparxy | 10 | 3.05175781e-05 / 0 | 1.57890507e-07 / 0 | 4.57763672e-05 / 0 | 2.11140877e-07 / 0 | inf | inf | growing / growing | materially_larger |
| aparxy | 30 | 1.52587891e-05 / 0 | 1.45231765e-07 / 0 | 4.57763672e-05 / 0 | 2.11890654e-07 / 0 | inf | inf | growing / growing | materially_larger |
| aparxy | 100 | 1.52587891e-05 / 0 | 1.58674144e-07 / 0 | 4.57763672e-05 / 7.62939453e-06 | 2.8983645e-07 / 9.66835044e-08 | 6 | 2.99778594 | growing / growing | materially_larger |
| aparxy | 300 | 0.000938415527 / 3.81469727e-05 | 8.90365206e-06 / 4.08306423e-07 | 1.08734894 / 3.81469727e-05 | 0.0111352883 / 4.09831295e-07 | 28504.2 | 27170.4196 | growing / growing | materially_larger |
| bgapxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| bgapxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| bgapxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| bgapxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| bgapxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| bgapxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| bgapxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| canhsxy | 1 | 0.00508415699 / 0.00419473648 | 0.0039918766 / 0.00107061123 | 0.00508415699 / 0.00419473648 | 0.0039918766 / 0.00107061123 | 1.21203251 | 3.72859584 | bounded / growing | comparable |
| canhsxy | 2 | 0.00832462311 / 0.00399982929 | 0.129629585 / 0.00266666773 | 0.00832462311 / 0.00419473648 | 0.129629585 / 0.00266666773 | 1.98454018 | 48.611075 | bounded / growing | comparable |
| canhsxy | 5 | 0.441977382 / 0.00348353386 | 0.247725349 / 0.0020447149 | 0.441977382 / 0.00419473648 | 0.328952428 / 0.00293945361 | 105.364755 | 111.909379 | bounded / growing | materially_larger |
| canhsxy | 10 | 0.00825929642 / 0.00425761938 | 0.0388232618 / 0.00474124533 | 0.441977382 / 0.00425761938 | 0.328952428 / 0.0255087077 | 103.808571 | 12.8956917 | bounded / growing | materially_larger |
| canhsxy | 30 | 0.00571608543 / 0.00415754318 | 0.0730146024 / 0.00260366527 | 0.635279179 / 0.00868523121 | 0.563280937 / 0.0255087077 | 73.144763 | 22.081908 | bounded / growing | materially_larger |
| canhsxy | 100 | 0.371242523 / 0.000193119049 | 0.186600252 / 0.00014350916 | 1.80259538 / 0.00868523121 | 4.27148069 / 0.0622792027 | 207.547195 | 68.5859887 | bounded / growing | materially_larger |
| canhsxy | 300 | 0.00882923603 / 0.000231385231 | 0.0060120917 / 0.000133801563 | 2.04201984 / 0.386019349 | 4.27148069 / 0.185598997 | 5.28994168 | 23.0145678 | bounded / growing | materially_larger |
| canicexy | 1 | 6.51925802e-09 / 0 | 4.65927829e-07 / 0 | 6.51925802e-09 / 0 | 4.65927829e-07 / 0 | inf | inf | growing / growing | materially_larger |
| canicexy | 2 | 9.31322575e-09 / 0 | 6.78370871e-07 / 0 | 9.31322575e-09 / 0 | 6.78370871e-07 / 0 | inf | inf | growing / growing | materially_larger |
| canicexy | 5 | 1.39698386e-08 / 0 | 1.29479181e-06 / 0 | 1.39698386e-08 / 0 | 1.29479181e-06 / 0 | inf | inf | growing / growing | materially_larger |
| canicexy | 10 | 5.21540642e-08 / 7.4505806e-09 | 4.90564646e-06 / 5.93561064e-07 | 5.21540642e-08 / 7.4505806e-09 | 4.90564646e-06 / 5.93561064e-07 | 7 | 8.26477132 | growing / growing | materially_larger |
| canicexy | 30 | 1.82539225e-06 / 3.7252903e-09 | 3.49541476e-05 / 8.25878063e-08 | 1.84774399e-06 / 2.60770321e-08 | 4.31044427e-05 / 1.09065854e-06 | 70.8571429 | 39.5214829 | growing / growing | materially_larger |
| canicexy | 100 | 5.00679016e-06 / 0 | 4.56339606e-05 / 0 | 5.00679016e-06 / 1.1920929e-07 | 4.62272821e-05 / 1.49947828e-06 | 42 | 30.8289109 | growing / growing | materially_larger |
| canicexy | 300 | 0.000120051205 / 5.73694706e-06 | 0.00114759154 / 2.5093097e-05 | 0.000226125121 / 8.91089439e-06 | 0.0017096277 / 5.01526889e-05 | 25.3762542 | 34.0884554 | growing / growing | materially_larger |
| canliqxy | 1 | 1.21071935e-08 / 0 | 6.21378528e-05 / 0 | 1.21071935e-08 / 0 | 6.21378528e-05 / 0 | inf | inf | growing / growing | materially_larger |
| canliqxy | 2 | 2.32830644e-08 / 0 | 4.7927725e-05 / 0 | 2.32830644e-08 / 0 | 6.21378528e-05 / 0 | inf | inf | growing / growing | materially_larger |
| canliqxy | 5 | 2.79396772e-08 / 1.86264515e-09 | 0.00016064257 / 3.18646238e-07 | 3.0733645e-08 / 6.51925802e-09 | 0.00016064257 / 7.85520126e-07 | 4.71428571 | 204.504716 | growing / growing | comparable |
| canliqxy | 10 | 8.56816769e-08 / 6.51925802e-09 | 0.00017922589 / 5.94559105e-06 | 1.83936208e-07 / 1.51339918e-08 | 0.00017922589 / 3.25531682e-05 | 12.1538462 | 5.50563586 | growing / growing | materially_larger |
| canliqxy | 30 | 1.60187483e-06 / 4.30736691e-09 | 0.000740067604 / 6.21341693e-06 | 2.12388113e-06 / 2.23517418e-08 | 0.0123219762 / 4.33920317e-05 | 95.0208333 | 283.96864 | growing / growing | materially_larger |
| canliqxy | 100 | 4.58955765e-06 / 8.94069672e-08 | 0.00230811742 / 2.49546553e-06 | 5.23310155e-06 / 1.11758709e-07 | 0.0123219762 / 4.33920317e-05 | 46.825 | 283.96864 | growing / growing | materially_larger |
| canliqxy | 300 | 0.000134795904 / 5.85615635e-06 | 0.000524167883 / 2.662845e-05 | 0.000224471092 / 8.31484795e-06 | 0.0154772328 / 4.33920317e-05 | 26.9964158 | 356.683755 | growing / growing | materially_larger |
| canwat | 1 | 1.21071935e-08 / 0 | 1.08598304e-06 / 0 | 1.21071935e-08 / 0 | 1.08598304e-06 / 0 | inf | inf | growing / growing | materially_larger |
| canwat | 2 | 2.32830644e-08 / 0 | 2.72712566e-06 / 0 | 2.32830644e-08 / 0 | 2.72712566e-06 / 0 | inf | inf | growing / growing | materially_larger |
| canwat | 5 | 2.79396772e-08 / 1.86264515e-09 | 6.76120331e-06 / 3.18646238e-07 | 3.0733645e-08 / 6.51925802e-09 | 6.76120331e-06 / 7.85520126e-07 | 4.71428571 | 8.60729482 | growing / growing | comparable |
| canwat | 10 | 8.56816769e-08 / 5.58793545e-09 | 0.00017922589 / 3.2030591e-06 | 1.83936208e-07 / 1.51339918e-08 | 0.00017922589 / 3.25531682e-05 | 12.1538462 | 5.50563586 | growing / growing | materially_larger |
| canwat | 30 | 2.23517418e-07 / 4.30736691e-09 | 0.00018451965 / 6.21341693e-06 | 2.12388113e-06 / 2.23517418e-08 | 0.0123219762 / 4.33920317e-05 | 95.0208333 | 283.96864 | growing / growing | materially_larger |
| canwat | 100 | 1.03749335e-06 / 8.94069672e-08 | 0.00230811742 / 5.2220821e-07 | 5.23310155e-06 / 1.04308128e-07 | 0.0123219762 / 4.33920317e-05 | 50.1696429 | 283.96864 | growing / growing | materially_larger |
| canwat | 300 | 1.47521496e-05 / 1.1920929e-07 | 0.000524167883 / 2.65767345e-07 | 1.47521496e-05 / 5.96046448e-07 | 0.0154772328 / 4.33920317e-05 | 24.75 | 356.683755 | growing / growing | materially_larger |
| chb2xy | 1 | 2.60770321e-08 / 3.86498868e-08 | 2.8931711e-06 / 5.02429762e-06 | 2.60770321e-08 / 3.86498868e-08 | 2.8931711e-06 / 5.02429762e-06 | 0.674698795 | 0.575835932 | growing / bounded | within |
| chb2xy | 2 | 4.3772161e-08 / 5.12227416e-08 | 7.70580673e-06 / 6.35029273e-06 | 4.3772161e-08 / 5.12227416e-08 | 7.70580673e-06 / 6.35029273e-06 | 0.854545455 | 1.21345693 | growing / bounded | within |
| chb2xy | 5 | 4.65661287e-08 / 4.19095159e-08 | 6.60121387e-06 / 6.53844676e-06 | 4.65661287e-08 / 5.12227416e-08 | 7.70580673e-06 / 6.53844676e-06 | 0.909090909 | 1.17853781 | growing / bounded | within |
| chb2xy | 10 | 2.42143869e-08 / 4.09781933e-08 | 3.10439395e-06 / 7.2906997e-06 | 8.28877091e-08 / 5.12227416e-08 | 1.21079614e-05 / 7.348714e-06 | 1.61818182 | 1.64762996 | growing / bounded | comparable |
| chb2xy | 30 | 3.0733645e-08 / 1.95577741e-08 | 3.67118181e-06 / 2.13899103e-06 | 8.28877091e-08 / 5.30853868e-08 | 1.21079614e-05 / 7.62102923e-06 | 1.56140351 | 1.58875672 | growing / bounded | comparable |
| chb2xy | 100 | 7.17118382e-08 / 4.56348062e-08 | 8.14023102e-06 / 5.7441028e-06 | 1.22655183e-06 / 5.58793545e-08 | 0.000141931731 / 7.62102923e-06 | 21.95 | 18.6236959 | growing / bounded | materially_larger |
| chb2xy | 300 | 7.72997737e-08 / 2.04890966e-08 | 9.35957925e-06 / 2.88548999e-06 | 2.29580328e-05 / 5.96046448e-08 | 0.00231086198 / 7.62102923e-06 | 385.171875 | 303.221771 | growing / bounded | materially_larger |
| chbxy | 1 | 4.23751771e-08 / 4.61004674e-08 | 5.75917692e-06 / 8.00037885e-06 | 4.23751771e-08 / 4.61004674e-08 | 5.75917692e-06 / 8.00037885e-06 | 0.919191919 | 0.719863025 | growing / bounded | within |
| chbxy | 2 | 4.28408384e-08 / 6.28642738e-08 | 1.18540526e-05 / 1.01102307e-05 | 4.28408384e-08 / 6.28642738e-08 | 1.18540526e-05 / 1.01102307e-05 | 0.681481481 | 1.17248092 | growing / bounded | within |
| chbxy | 5 | 5.44823706e-08 / 4.3772161e-08 | 1.07269901e-05 / 1.02882606e-05 | 5.44823706e-08 / 6.28642738e-08 | 1.18540526e-05 / 1.02882606e-05 | 0.866666667 | 1.1521921 | growing / bounded | within |
| chbxy | 10 | 3.86498868e-08 / 4.47034836e-08 | 5.64890119e-06 / 1.11443034e-05 | 8.98726285e-08 / 6.28642738e-08 | 1.92407577e-05 / 1.12952064e-05 | 1.42962963 | 1.70344455 | growing / bounded | comparable |
| chbxy | 30 | 3.67872417e-08 / 2.42143869e-08 | 5.64971792e-06 / 3.04869898e-06 | 8.98726285e-08 / 6.70552254e-08 | 1.92407577e-05 / 1.1792406e-05 | 1.34027778 | 1.63162273 | growing / bounded | comparable |
| chbxy | 100 | 9.03382897e-08 / 5.49480319e-08 | 1.29128931e-05 / 9.14611201e-06 | 1.5469268e-06 / 7.21774995e-08 | 0.000228784964 / 1.1792406e-05 | 21.4322581 | 19.4010419 | growing / bounded | materially_larger |
| chbxy | 300 | 9.45292413e-08 / 2.32830644e-08 | 1.48481716e-05 / 4.70717334e-06 | 2.58879736e-05 / 7.54371285e-08 | 0.00324194656 / 1.1792406e-05 | 343.17284 | 274.918159 | growing / bounded | materially_larger |
| chleafxy | 1 | 2.98023224e-08 / 1.49011612e-08 | 1.92997044e-07 / 1.0374687e-07 | 2.98023224e-08 / 1.49011612e-08 | 1.92997044e-07 / 1.0374687e-07 | 2 | 1.8602686 | growing / growing | comparable |
| chleafxy | 2 | 2.98023224e-08 / 0 | 1.96436022e-07 / 0 | 2.98023224e-08 / 1.49011612e-08 | 1.96436022e-07 / 1.0374687e-07 | 2 | 1.89341637 | growing / growing | comparable |
| chleafxy | 5 | 1.22189522e-06 / 0 | 7.86207843e-06 / 0 | 1.32620335e-06 / 1.49011612e-08 | 8.7501476e-06 / 1.0374687e-07 | 89 | 84.3413164 | growing / growing | materially_larger |
| chleafxy | 10 | 2.98023224e-08 / 0 | 2.07283464e-07 / 0 | 1.32620335e-06 / 1.49011612e-08 | 8.7501476e-06 / 1.0374687e-07 | 89 | 84.3413164 | growing / growing | materially_larger |
| chleafxy | 30 | 2.98023224e-08 / 0 | 2.10786582e-07 / 0 | 1.71363354e-06 / 2.98023224e-08 | 1.12987878e-05 / 1.95666017e-07 | 57.5 | 57.7452741 | growing / growing | materially_larger |
| chleafxy | 100 | 1.44541264e-06 / 0 | 9.45057016e-06 / 0 | 8.7916851e-06 / 2.98023224e-08 | 5.65022069e-05 / 1.96170074e-07 | 295 | 288.026639 | growing / growing | materially_larger |
| chleafxy | 300 | 1.93715096e-07 / 5.96046448e-08 | 1.34130066e-06 / 3.84943994e-07 | 1.20103359e-05 / 1.90734863e-06 | 8.57332346e-05 / 1.25202843e-05 | 6.296875 | 6.84754693 | growing / growing | materially_larger |
| chucxy | 1 | 6.28642738e-09 / 4.19095159e-09 | 2.07907314e-06 / 1.3343602e-06 | 6.28642738e-09 / 4.19095159e-09 | 2.07907314e-06 / 1.3343602e-06 | 1.5 | 1.55810488 | bounded / growing | comparable |
| chucxy | 2 | 4.88944352e-09 / 3.7252903e-09 | 1.7394766e-06 / 1.14872054e-06 | 6.28642738e-09 / 4.19095159e-09 | 2.07907314e-06 / 1.3343602e-06 | 1.5 | 1.55810488 | bounded / growing | comparable |
| chucxy | 5 | 7.5972639e-07 / 1.62981451e-09 | 0.000258727359 / 5.70783982e-07 | 7.65314326e-07 / 4.19095159e-09 | 0.0002659233 / 1.3343602e-06 | 182.611111 | 199.288993 | bounded / growing | materially_larger |
| chucxy | 10 | 6.05359674e-09 / 4.19095159e-09 | 2.16737269e-06 / 1.49354081e-06 | 7.65314326e-07 / 6.05359674e-09 | 0.0002659233 / 2.1674343e-06 | 126.423077 | 122.690363 | bounded / growing | materially_larger |
| chucxy | 30 | 8.14907253e-09 / 3.7252903e-09 | 2.54364514e-06 / 1.35141744e-06 | 7.15651549e-06 / 6.05359674e-09 | 0.00261031815 / 2.1674343e-06 | 1182.19231 | 1204.33554 | bounded / growing | materially_larger |
| chucxy | 100 | 1.00000761e-06 / 2.56113708e-09 | 0.00035969527 / 9.17817457e-07 | 1.16876327e-05 / 6.28642738e-09 | 0.00394536505 / 2.2475251e-06 | 1859.18519 | 1755.42647 | bounded / growing | materially_larger |
| chucxy | 300 | 2.0256266e-08 / 9.31322575e-10 | 6.40717887e-06 / 3.27534123e-07 | 1.25172082e-05 / 1.09151006e-06 | 0.00399385125 / 0.000390851963 | 11.4677901 | 10.2183221 | bounded / growing | materially_larger |
| chv2xy | 1 | 2.71946192e-07 / 2.12341547e-07 | 5.18244183e-06 / 3.87017978e-06 | 2.71946192e-07 / 2.12341547e-07 | 5.18244183e-06 / 3.87017978e-06 | 1.28070175 | 1.33907005 | bounded / growing | comparable |
| chv2xy | 2 | 2.4959445e-07 / 1.37835741e-07 | 4.67107412e-06 / 2.43119712e-06 | 2.71946192e-07 / 2.12341547e-07 | 5.18244183e-06 / 3.87017978e-06 | 1.28070175 | 1.33907005 | bounded / growing | comparable |
| chv2xy | 5 | 4.33400273e-05 / 7.07805157e-08 | 0.000709986286 / 1.26875207e-06 | 4.57316637e-05 / 2.12341547e-07 | 0.000759084199 / 3.87017978e-06 | 215.368421 | 196.136677 | bounded / growing | materially_larger |
| chv2xy | 10 | 2.4959445e-07 / 1.78813934e-07 | 4.43413385e-06 / 3.31401722e-06 | 4.57316637e-05 / 2.38418579e-07 | 0.000759084199 / 4.43478985e-06 | 191.8125 | 171.165766 | bounded / growing | materially_larger |
| chv2xy | 30 | 3.50177288e-07 / 2.23517418e-07 | 6.37363409e-06 / 3.83775408e-06 | 0.000288061798 / 2.4959445e-07 | 0.00537622223 / 4.43478985e-06 | 1154.1194 | 1212.28343 | bounded / growing | materially_larger |
| chv2xy | 100 | 4.95314598e-05 / 1.2665987e-07 | 0.000923366613 / 2.35573888e-06 | 0.000409949571 / 2.68220901e-07 | 0.00687150274 / 4.99028419e-06 | 1528.40278 | 1376.97624 | bounded / growing | materially_larger |
| chv2xy | 300 | 4.76837158e-07 / 7.82310963e-08 | 8.62683209e-06 / 1.46192734e-06 | 0.000409949571 / 5.39757311e-05 | 0.00687150274 / 0.00101348716 | 7.59507212 | 6.78005897 | bounded / growing | materially_larger |
| chvxy | 1 | 2.42143869e-07 / 1.97440386e-07 | 6.14796157e-06 / 4.83289931e-06 | 2.42143869e-07 / 1.97440386e-07 | 6.14796157e-06 / 4.83289931e-06 | 1.22641509 | 1.27210628 | bounded / growing | comparable |
| chvxy | 2 | 2.27242708e-07 / 1.34110451e-07 | 5.78478641e-06 / 3.15792133e-06 | 2.42143869e-07 / 1.97440386e-07 | 6.14796157e-06 / 4.83289931e-06 | 1.22641509 | 1.27210628 | bounded / growing | comparable |
| chvxy | 5 | 3.87355685e-05 / 7.07805157e-08 | 0.000839591037 / 1.7090702e-06 | 4.07360494e-05 / 1.97440386e-07 | 0.000888120818 / 4.83289931e-06 | 206.320755 | 183.765636 | bounded / growing | materially_larger |
| chvxy | 10 | 2.23517418e-07 / 1.67638063e-07 | 5.57957452e-06 / 4.2466175e-06 | 4.07360494e-05 / 2.19792128e-07 | 0.000888120818 / 5.5812725e-06 | 185.338983 | 159.125149 | bounded / growing | materially_larger |
| chvxy | 30 | 3.16649675e-07 / 1.97440386e-07 | 7.60133043e-06 / 4.43207996e-06 | 0.000321000814 / 2.23517418e-07 | 0.00809662732 / 5.5812725e-06 | 1436.13333 | 1450.67766 | bounded / growing | materially_larger |
| chvxy | 100 | 4.59328294e-05 / 1.2665987e-07 | 0.0011599386 / 3.19293078e-06 | 0.000518780202 / 2.4959445e-07 | 0.0115590811 / 6.31812256e-06 | 2078.49254 | 1829.512 | bounded / growing | materially_larger |
| chvxy | 300 | 4.32133675e-07 / 7.82310963e-08 | 1.48481716e-05 / 1.99945786e-06 | 0.000518780202 / 5.0984323e-05 | 0.0115900463 / 0.00129754771 | 10.1752886 | 8.93226985 | bounded / growing | materially_larger |
| chxy | 1 | 2.23517418e-07 / 1.75088644e-07 | 6.16139022e-06 / 4.70138738e-06 | 2.23517418e-07 / 1.75088644e-07 | 6.16139022e-06 / 4.70138738e-06 | 1.27659574 | 1.31054723 | bounded / growing | comparable |
| chxy | 2 | 2.04890966e-07 / 1.1920929e-07 | 5.73652376e-06 / 3.08210605e-06 | 2.23517418e-07 / 1.75088644e-07 | 6.16139022e-06 / 4.70138738e-06 | 1.27659574 | 1.31054723 | bounded / growing | comparable |
| chxy | 5 | 3.48649919e-05 / 6.33299351e-08 | 0.000829971118 / 1.67436365e-06 | 3.66643071e-05 / 1.75088644e-07 | 0.000876672599 / 4.70138738e-06 | 209.404255 | 186.471041 | bounded / growing | materially_larger |
| chxy | 10 | 2.01165676e-07 / 1.52736902e-07 | 5.61347542e-06 / 4.25922119e-06 | 3.66643071e-05 / 2.01165676e-07 | 0.000876672599 / 5.61605818e-06 | 182.259259 | 156.101054 | bounded / growing | materially_larger |
| chxy | 30 | 2.83122063e-07 / 1.78813934e-07 | 7.3935722e-06 / 4.37540661e-06 | 0.000288899988 / 2.01165676e-07 | 0.0079570287 / 5.61605818e-06 | 1436.12963 | 1416.83516 | bounded / growing | materially_larger |
| chxy | 100 | 4.13395464e-05 / 1.1920929e-07 | 0.00114459953 / 3.28375479e-06 | 0.000466901809 / 2.23517418e-07 | 0.0113572438 / 6.21853293e-06 | 2088.88333 | 1826.35421 | bounded / growing | materially_larger |
| chxy | 300 | 3.87430191e-07 / 7.4505806e-08 | 1.48481716e-05 / 2.08652006e-06 | 0.000466901809 / 4.58881259e-05 | 0.0113572438 / 0.00127580322 | 10.1747849 | 8.90203412 | bounded / growing | materially_larger |
| cmxy | 1 | 4.47034836e-08 / 3.16649675e-08 | 4.25563757e-06 / 3.1354143e-06 | 4.47034836e-08 / 3.16649675e-08 | 4.25563757e-06 / 3.1354143e-06 | 1.41176471 | 1.35728078 | bounded / growing | comparable |
| cmxy | 2 | 4.00468707e-08 / 2.14204192e-08 | 4.8624967e-06 / 2.07671043e-06 | 4.47034836e-08 / 3.16649675e-08 | 4.8624967e-06 / 3.1354143e-06 | 1.41176471 | 1.55083068 | bounded / growing | comparable |
| cmxy | 5 | 6.17559999e-06 / 1.02445483e-08 | 0.000578564899 / 1.02241943e-06 | 6.71297312e-06 / 3.16649675e-08 | 0.000608315987 / 3.1354143e-06 | 212 | 194.014547 | bounded / growing | materially_larger |
| cmxy | 10 | 3.81842256e-08 / 2.79396772e-08 | 3.87550446e-06 / 2.92399998e-06 | 6.71297312e-06 / 3.81842256e-08 | 0.000608315987 / 3.97506105e-06 | 175.804878 | 153.033118 | bounded / growing | materially_larger |
| cmxy | 30 | 5.58793545e-08 / 3.63215804e-08 | 5.1150228e-06 / 3.2004719e-06 | 5.23850322e-05 / 3.81842256e-08 | 0.0052319185 / 3.97506105e-06 | 1371.90244 | 1316.1857 | bounded / growing | materially_larger |
| cmxy | 100 | 7.8426674e-06 / 2.23517418e-08 | 0.000798907316 / 2.26883416e-06 | 7.58506358e-05 / 4.3772161e-08 | 0.00718815411 / 4.53302905e-06 | 1732.85106 | 1585.72867 | bounded / growing | materially_larger |
| cmxy | 300 | 7.35744834e-08 / 1.49011612e-08 | 1.482254e-05 / 1.56170938e-06 | 7.76536763e-05 / 8.7050721e-06 | 0.00718815411 / 0.000884835285 | 8.92050925 | 8.12372001 | bounded / growing | materially_larger |
| deeprechxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| deeprechxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| deeprechxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| deeprechxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| deeprechxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| deeprechxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| deeprechxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| eahxy | 1 | 0.00109863281 / 0.00048828125 | 7.20864403e-07 / 3.48951805e-07 | 0.00109863281 / 0.00048828125 | 7.20864403e-07 / 3.48951805e-07 | 2.25 | 2.06579932 | bounded / growing | comparable |
| eahxy | 2 | 0.0009765625 / 0.000122070312 | 6.39342756e-07 / 1.11172108e-07 | 0.00109863281 / 0.00048828125 | 7.20864403e-07 / 3.48951805e-07 | 2.25 | 2.06579932 | bounded / growing | comparable |
| eahxy | 5 | 0.0327148438 / 0.000366210938 | 2.5764665e-05 / 2.44086536e-07 | 0.0327148438 / 0.00109863281 | 2.5764665e-05 / 7.23972116e-07 | 29.7777778 | 35.5879244 | bounded / growing | materially_larger |
| eahxy | 10 | 0.00109863281 / 0.000122070312 | 7.87394617e-07 / 1.18900494e-07 | 0.0327148438 / 0.00109863281 | 2.5764665e-05 / 7.23972116e-07 | 29.7777778 | 35.5879244 | bounded / growing | materially_larger |
| eahxy | 30 | 0.00280761719 / 0.000366210938 | 2.10976908e-06 / 2.78743832e-07 | 0.124389648 / 0.001953125 | 8.46097729e-05 / 1.33010804e-06 | 63.6875 | 63.6112031 | bounded / growing | materially_larger |
| eahxy | 100 | 0.0202636719 / 0 | 3.0171077e-05 / 0 | 3.90722656 / 0.001953125 | 0.00265623338 / 1.33010804e-06 | 2000.5 | 1997.00572 | bounded / growing | materially_larger |
| eahxy | 300 | 0.00860595703 / 0.000305175781 | 1.53239882e-05 / 5.70124713e-07 | 3.96972656 / 0.0180664062 | 0.00274585213 / 3.43661364e-05 | 219.72973 | 79.8999371 | bounded / growing | materially_larger |
| ecanxy | 1 | 2.11002771e-10 / 0 | 0.00158308241 / 0 | 2.11002771e-10 / 0 | 0.00158308241 / 0 | inf | inf | bounded / growing | materially_larger |
| ecanxy | 2 | 3.12866177e-10 / 0 | 0.0221311327 / 0 | 3.12866177e-10 / 0 | 0.0221311327 / 0 | inf | inf | bounded / growing | materially_larger |
| ecanxy | 5 | 4.07453626e-10 / 7.63975549e-11 | 0.00227469774 / 1.8680688e-06 | 4.07453626e-10 / 1.63709046e-10 | 0.0221311327 / 3.52643076e-06 | 2.48888889 | 6275.78824 | bounded / growing | comparable |
| ecanxy | 10 | 5.54791768e-10 / 2.72848411e-11 | 4.61129668e-05 / 2.67246721e-06 | 3.05226422e-09 / 1.63709046e-10 | 0.0221311327 / 7.1188599e-06 | 18.6444444 | 3108.80295 | bounded / growing | materially_larger |
| ecanxy | 30 | 8.64019967e-10 / 5.27506927e-11 | 5.70727571e-05 / 1.01230661e-05 | 3.56267265e-08 / 3.9653969e-10 | 0.0221311327 / 1.19433779e-05 | 89.8440367 | 1853.00448 | bounded / growing | materially_larger |
| ecanxy | 100 | 6.83894541e-09 / 3.5015546e-11 | 0.00170556595 / 9.03348302e-06 | 1.05374056e-07 / 3.9653969e-10 | 0.0221311327 / 1.81349371e-05 | 265.733945 | 1220.35894 | bounded / growing | materially_larger |
| ecanxy | 300 | 2.58069122e-09 / 5.72981662e-11 | 0.000687789834 / 7.67464944e-06 | 1.05374056e-07 / 9.2522896e-09 | 0.0329084974 / 0.00181006714 | 11.3889708 | 18.1808158 | bounded / growing | materially_larger |
| edirxy | 1 | 3.54702934e-11 / 3.45607987e-11 | 0.000641900333 / 1.79223747e-05 | 3.54702934e-11 / 3.45607987e-11 | 0.000641900333 / 1.79223747e-05 | 1.02631579 | 35.815585 | bounded / bounded | comparable |
| edirxy | 2 | 5.54791768e-11 / 4.82032192e-11 | 3.65438416e-05 / 1.11413073e-05 | 5.54791768e-11 / 4.82032192e-11 | 0.000641900333 / 1.79223747e-05 | 1.1509434 | 35.815585 | bounded / bounded | comparable |
| edirxy | 5 | 3.73074727e-09 / 3.3651304e-11 | 0.000924330665 / 9.36885133e-06 | 3.73438525e-09 / 4.82032192e-11 | 0.000924330665 / 1.79223747e-05 | 77.4716981 | 51.5741179 | bounded / bounded | materially_larger |
| edirxy | 10 | 5.45696821e-11 / 4.82032192e-11 | 6.75592479e-05 / 1.16819653e-05 | 3.73438525e-09 / 4.82032192e-11 | 0.000924330665 / 1.79223747e-05 | 77.4716981 | 51.5741179 | bounded / bounded | materially_larger |
| edirxy | 30 | 7.45785655e-11 / 1.36424205e-11 | 0.00030125328 / 1.8888449e-05 | 3.73438525e-09 / 5.09317033e-11 | 0.00158822627 / 1.8888449e-05 | 73.3214286 | 84.0845254 | bounded / bounded | materially_larger |
| edirxy | 100 | 4.42014425e-10 / 3.35376171e-12 | 0.000531617446 / 1.1186115e-05 | 3.78804543e-08 / 6.0936145e-11 | 0.0590611624 / 1.8888449e-05 | 621.641791 | 3126.84024 | bounded / bounded | materially_larger |
| edirxy | 300 | 1.58252078e-10 / 4.66116035e-12 | 0.00169224593 / 1.118615e-05 | 3.79714038e-08 / 1.8272317e-10 | 0.228570068 / 0.0004575112 | 207.808368 | 499.594475 | bounded / bounded | materially_larger |
| eflxbxy | 1 | 9.53674316e-07 / 0 | 1.61226105e-07 / 0 | 9.53674316e-07 / 0 | 1.61226105e-07 / 0 | inf | inf | growing / growing | materially_larger |
| eflxbxy | 2 | 1.43051147e-06 / 0 | 2.19950782e-07 / 0 | 1.43051147e-06 / 0 | 2.19950782e-07 / 0 | inf | inf | growing / growing | materially_larger |
| eflxbxy | 5 | 9.53674316e-07 / 0 | 1.46659134e-07 / 0 | 1.43051147e-06 / 0 | 2.19950782e-07 / 0 | inf | inf | growing / growing | materially_larger |
| eflxbxy | 10 | 1.43051147e-06 / 0 | 2.20051988e-07 / 0 | 1.43051147e-06 / 0 | 2.20051988e-07 / 0 | inf | inf | growing / growing | materially_larger |
| eflxbxy | 30 | 1.43051147e-06 / 0 | 2.20311113e-07 / 0 | 1.90734863e-06 / 0 | 2.20311113e-07 / 0 | inf | inf | growing / growing | materially_larger |
| eflxbxy | 100 | 1.23977661e-05 / 0 | 1.9170367e-06 / 0 | 1.33514404e-05 / 0 | 2.06438188e-06 / 0 | inf | inf | growing / growing | materially_larger |
| eflxbxy | 300 | 2.00271606e-05 / 1.43051147e-06 | 3.13295804e-06 / 2.15479378e-07 | 2.28881836e-05 / 1.43051147e-06 | 3.57424276e-06 / 2.15479378e-07 | 16 | 16.5874006 | growing / growing | materially_larger |
| emiss | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / growing | both_exact |
| emiss | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / growing | both_exact |
| emiss | 5 | 5.96046448e-08 / 0 | 5.98395916e-08 / 0 | 5.96046448e-08 / 0 | 6.26876083e-08 / 0 | inf | inf | bounded / growing | materially_larger |
| emiss | 10 | 5.96046448e-08 / 0 | 5.98398745e-08 / 0 | 5.96046448e-08 / 0 | 6.26876083e-08 / 0 | inf | inf | bounded / growing | materially_larger |
| emiss | 30 | 5.96046448e-08 / 0 | 6.26889405e-08 / 0 | 1.1920929e-07 / 0 | 1.19680687e-07 / 0 | inf | inf | bounded / growing | materially_larger |
| emiss | 100 | 1.1920929e-07 / 0 | 1.19676841e-07 / 0 | 1.1920929e-07 / 5.96046448e-08 | 1.19680687e-07 / 5.97955626e-08 | 2 | 2.0014978 | bounded / growing | comparable |
| emiss | 300 | 5.96046448e-08 / 5.96046448e-08 | 6.27031818e-08 / 5.9830079e-08 | 1.1920929e-07 / 5.96046448e-08 | 1.19680687e-07 / 5.98310813e-08 | 2 | 2.00030961 | bounded / growing | comparable |
| etranxy | 1 | 5.52972779e-10 / 9.82254278e-11 | 5.3072345e-05 / 1.25878459e-05 | 5.52972779e-10 / 9.82254278e-11 | 5.3072345e-05 / 1.25878459e-05 | 5.62962963 | 4.21615782 | bounded / bounded | materially_larger |
| etranxy | 2 | 3.60159902e-10 / 4.36557457e-11 | 2.64880919e-05 / 3.27069409e-06 | 5.52972779e-10 / 9.82254278e-11 | 5.3072345e-05 / 1.25878459e-05 | 5.62962963 | 4.21615782 | bounded / bounded | materially_larger |
| etranxy | 5 | 3.62451829e-08 / 6.18456397e-11 | 0.00143577578 / 1.59986523e-06 | 3.62451829e-08 / 1.27329258e-10 | 0.0014750196 / 1.25878459e-05 | 284.657143 | 117.178079 | bounded / bounded | materially_larger |
| etranxy | 10 | 2.58296495e-10 / 7.63975549e-11 | 4.61856971e-05 / 3.3803831e-06 | 3.62451829e-08 / 1.85536919e-10 | 0.0014750196 / 1.25878459e-05 | 195.352941 | 117.178079 | bounded / bounded | materially_larger |
| etranxy | 30 | 3.20142135e-10 / 1.34605216e-10 | 5.75366188e-05 / 1.01053479e-05 | 3.62451829e-08 / 3.3469405e-10 | 0.00341342301 / 1.25878459e-05 | 108.293478 | 271.168159 | bounded / bounded | materially_larger |
| etranxy | 100 | 2.12355644e-09 / 9.43600753e-12 | 0.00171420569 / 8.96618194e-06 | 1.7025377e-07 / 3.3469405e-10 | 0.00496654618 / 1.80019207e-05 | 508.684783 | 275.889793 | bounded / bounded | materially_larger |
| etranxy | 300 | 5.16592991e-10 / 1.31876732e-11 | 9.30453911e-05 / 9.66057648e-06 | 1.87574187e-07 / 2.02521733e-09 | 0.0329858141 / 0.00182345414 | 92.6192882 | 18.0897415 | bounded / bounded | materially_larger |
| evbxy | 1 | 3.05175781e-05 / 0.000141143799 | 0.000641898059 / 0.000245737366 | 3.05175781e-05 / 0.000141143799 | 0.000641898059 / 0.000245737366 | 0.216216216 | 2.61213046 | growing / bounded | within |
| evbxy | 2 | 0.000150680542 / 0.000186920166 | 3.64994513e-05 / 0.000137569602 | 0.000150680542 / 0.000186920166 | 0.000641898059 / 0.000245737366 | 0.806122449 | 2.61213046 | growing / bounded | within |
| evbxy | 5 | 0.000148773193 / 0.000123977661 | 0.000924341785 / 7.2130157e-05 | 0.000150680542 / 0.000186920166 | 0.000924341785 / 0.000245737366 | 0.806122449 | 3.76150278 | growing / bounded | within |
| evbxy | 10 | 0.000152587891 / 0.000190734863 | 6.75804569e-05 / 6.01360187e-05 | 0.000537872314 / 0.000190734863 | 0.0326428292 / 0.000245737366 | 2.82 | 132.836246 | growing / bounded | comparable |
| evbxy | 30 | 0.000247955322 / 9.15527344e-05 | 0.000301252789 / 5.38067739e-05 | 0.000537872314 / 0.000194549561 | 0.0326428292 / 0.000305841511 | 2.76470588 | 106.731193 | growing / bounded | comparable |
| evbxy | 100 | 0.000453948975 / 6.58631325e-06 | 0.000309137382 / 2.304418e-05 | 0.00764846802 / 0.000213623047 | 0.0590611397 / 0.0123434576 | 35.8035714 | 4.78481326 | growing / bounded | materially_larger |
| evbxy | 300 | 0.000465393066 / 7.15255737e-06 | 0.00169216234 / 1.2280108e-05 | 0.0127139315 / 0.000213623047 | 1.39780749 / 0.0123434576 | 59.5157296 | 113.242783 | growing / bounded | materially_larger |
| evcxy | 1 | 0.000534057617 / 0 | 0.00158314542 / 0 | 0.000534057617 / 0 | 0.00158314542 / 0 | inf | inf | growing / growing | materially_larger |
| evcxy | 2 | 0.000778198242 / 0 | 0.0221311597 / 0 | 0.000778198242 / 0 | 0.0221311597 / 0 | inf | inf | growing / growing | materially_larger |
| evcxy | 5 | 0.00102233887 / 0.000190734863 | 0.0134814414 / 0.000341589481 | 0.00102233887 / 0.000411987305 | 0.0221311597 / 0.000341589481 | 2.48148148 | 64.7887625 | growing / growing | comparable |
| evcxy | 10 | 0.0013961792 / 6.86645508e-05 | 4.61799678e-05 / 2.69444563e-06 | 0.00765991211 / 0.000411987305 | 0.0221311597 / 0.000341589481 | 18.5925926 | 64.7887625 | growing / growing | materially_larger |
| evcxy | 30 | 0.00217056274 / 0.000133514404 | 5.70693528e-05 / 1.01306653e-05 | 0.0894393921 / 0.000991821289 | 0.0221311597 / 0.000341589481 | 90.1769231 | 64.7887625 | growing / growing | materially_larger |
| evcxy | 100 | 0.017168045 / 8.86917114e-05 | 0.00170552188 / 9.11453382e-06 | 0.264533997 / 0.000991821289 | 0.0221311597 / 0.000341589481 | 266.715385 | 64.7887625 | growing / growing | materially_larger |
| evcxy | 300 | 0.00733947754 / 0.000143051147 | 0.000687789072 / 7.63249011e-06 | 0.636817455 / 0.0232276917 | 0.137256297 / 0.00181012518 | 27.416304 | 75.8269642 | growing / growing | materially_larger |
| evgxy | 1 | 0.000101089478 / 7.82012939e-05 | 1.74277885e-05 / 1.7106404e-05 | 0.000101089478 / 7.82012939e-05 | 1.74277885e-05 / 1.7106404e-05 | 1.29268293 | 1.01878738 | bounded / bounded | comparable |
| evgxy | 2 | 0.000141143799 / 0.000112533569 | 1.9444595e-05 / 1.01913085e-05 | 0.000141143799 / 0.000112533569 | 1.9444595e-05 / 1.7106404e-05 | 1.25423729 | 1.13668513 | bounded / bounded | comparable |
| evgxy | 5 | 0.0104064941 / 8.39233398e-05 | 0.00067155782 / 8.5398503e-06 | 0.0104198456 / 0.000112533569 | 0.00067155782 / 1.7106404e-05 | 92.5932203 | 39.2576851 | bounded / bounded | materially_larger |
| evgxy | 10 | 0.000137329102 / 0.000123977661 | 2.04794959e-05 / 1.06688147e-05 | 0.0104198456 / 0.000123977661 | 0.00067155782 / 1.7106404e-05 | 84.0461538 | 39.2576851 | bounded / bounded | materially_larger |
| evgxy | 30 | 0.000198364258 / 2.67028809e-05 | 1.14801967e-05 / 1.75182064e-05 | 0.0104198456 / 0.00012588501 | 0.000940746048 / 1.75182064e-05 | 82.7727273 | 53.7010484 | bounded / bounded | materially_larger |
| evgxy | 100 | 0.00118255615 / 8.64267349e-06 | 0.000550297966 / 1.0742563e-05 | 0.105621338 / 0.000156402588 | 0.00309857468 / 1.75182064e-05 | 675.317073 | 176.877394 | bounded / bounded | materially_larger |
| evgxy | 300 | 0.000392913818 / 1.21593475e-05 | 8.67458056e-05 / 1.10784105e-05 | 0.105895996 / 0.000508904457 | 0.0144277246 / 0.000479674293 | 208.086203 | 30.0781694 | bounded / bounded | materially_larger |
| fastcpxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| fastcpxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| fastcpxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| fastcpxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| fastcpxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| fastcpxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| fastcpxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| firaxy | 1 | 0.000358581543 / 0.000232696533 | 4.55977327e-06 / 3.73732305e-06 | 0.000358581543 / 0.000232696533 | 4.55977327e-06 / 3.73732305e-06 | 1.54098361 | 1.22006399 | bounded / growing | comparable |
| firaxy | 2 | 0.000381469727 / 0.000221252441 | 4.71932454e-06 / 2.34728997e-06 | 0.000381469727 / 0.000232696533 | 4.71932454e-06 / 3.73732305e-06 | 1.63934426 | 1.26275531 | bounded / growing | comparable |
| firaxy | 5 | 0.0360565186 / 0.000183105469 | 0.000522118444 / 2.04427612e-06 | 0.0373535156 / 0.000259399414 | 0.000538460676 / 3.73732305e-06 | 144 | 144.076567 | bounded / growing | materially_larger |
| firaxy | 10 | 0.000465393066 / 9.91821289e-05 | 7.046688e-06 / 1.10076002e-06 | 0.0373535156 / 0.000434875488 | 0.000538460676 / 4.64776998e-06 | 85.8947368 | 115.853555 | bounded / growing | materially_larger |
| firaxy | 30 | 0.000442504883 / 0.000213623047 | 7.02655046e-06 / 2.35448128e-06 | 0.0373916626 / 0.000434875488 | 0.000559430757 / 4.64776998e-06 | 85.9824561 | 120.365414 | bounded / growing | materially_larger |
| firaxy | 100 | 0.0347747803 / 0.000133514404 | 0.000518217953 / 2.21595101e-06 | 0.428459167 / 0.000534057617 | 0.00433535896 / 6.24811497e-06 | 802.271429 | 693.866707 | bounded / growing | materially_larger |
| firaxy | 300 | 0.000419616699 / 0.000190734863 | 6.70499491e-06 / 2.83535791e-06 | 0.428459167 / 0.0346832275 | 0.00516142775 / 0.000520266771 | 12.3534976 | 9.92073304 | bounded / growing | materially_larger |
| forcplsm | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forcplsm | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forcplsm | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forcplsm | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forcplsm | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forcplsm | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forcplsm | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forcqlsm | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forcqlsm | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forcqlsm | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forcqlsm | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forcqlsm | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forcqlsm | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forcqlsm | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forctlsm | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forctlsm | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forctlsm | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forctlsm | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forctlsm | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forctlsm | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forctlsm | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forcwlsm | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forcwlsm | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forcwlsm | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forcwlsm | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forcwlsm | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forcwlsm | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forcwlsm | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forczlsm | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forczlsm | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forczlsm | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forczlsm | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forczlsm | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forczlsm | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| forczlsm | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| fpicexy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| fpicexy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| fpicexy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| fpicexy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| fpicexy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| fpicexy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| fpicexy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| fsaxy | 1 | 1.52587891e-05 / 0 | 6.55411718e-08 / 0 | 1.52587891e-05 / 0 | 6.55411718e-08 / 0 | inf | inf | growing / growing | materially_larger |
| fsaxy | 2 | 6.10351562e-05 / 0 | 2.48105067e-07 / 0 | 6.10351562e-05 / 0 | 2.48105067e-07 / 0 | inf | inf | growing / growing | materially_larger |
| fsaxy | 5 | 6.10351562e-05 / 0 | 4.68857214e-07 / 0 | 6.10351562e-05 / 0 | 4.68857214e-07 / 0 | inf | inf | growing / growing | materially_larger |
| fsaxy | 10 | 0.000122070312 / 0 | 4.71887592e-07 / 0 | 0.000122070312 / 0 | 4.71887592e-07 / 0 | inf | inf | growing / growing | materially_larger |
| fsaxy | 30 | 4.57763672e-05 / 0 | 5.9289678e-07 / 0 | 0.000122070312 / 0 | 7.03175046e-07 / 0 | inf | inf | growing / growing | materially_larger |
| fsaxy | 100 | 0.000152587891 / 3.81469727e-06 | 2.55953867e-06 / 6.62644898e-08 | 0.000164031982 / 1.52587891e-05 | 2.89200759e-06 / 1.46798903e-07 | 10.75 | 19.7004714 | growing / growing | materially_larger |
| fsaxy | 300 | 0.0015411377 / 0.000350952148 | 8.6113665e-06 / 1.80896397e-06 | 1.61911011 / 0.000366210938 | 0.00773447802 / 1.93346233e-06 | 4421.25 | 4000.32516 | growing / growing | materially_larger |
| fvegxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| fvegxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| fvegxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| fvegxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| fvegxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| fvegxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| fvegxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| fwetxy | 1 | 8.19563866e-08 / 0 | 7.99896275e-07 / 0 | 8.19563866e-08 / 0 | 7.99896275e-07 / 0 | inf | inf | growing / growing | materially_larger |
| fwetxy | 2 | 1.49011612e-07 / 0 | 1.7393977e-06 / 0 | 1.49011612e-07 / 0 | 1.7393977e-06 / 0 | inf | inf | growing / growing | materially_larger |
| fwetxy | 5 | 2.08616257e-07 / 1.49011612e-08 | 4.41537678e-06 / 2.2394132e-07 | 2.38418579e-07 / 3.7252903e-08 | 4.41537678e-06 / 4.43141372e-07 | 6.4 | 9.96381077 | growing / growing | materially_larger |
| fwetxy | 10 | 9.9465251e-07 / 3.7252903e-08 | 0.000119582981 / 2.11027517e-06 | 1.2665987e-06 / 1.63912773e-07 | 0.000119582981 / 2.16459343e-05 | 7.72727273 | 5.52450077 | growing / growing | materially_larger |
| fwetxy | 30 | 1.55344605e-06 / 6.70552254e-08 | 0.000123157956 / 4.17818812e-06 | 1.66781247e-05 / 1.63912773e-07 | 0.00820200905 / 2.89291681e-05 | 101.75 | 283.520391 | growing / growing | materially_larger |
| fwetxy | 100 | 1.19451433e-05 / 7.4505806e-09 | 0.00154006894 / 1.76348897e-07 | 5.46947122e-05 / 1.63912773e-07 | 0.00820200905 / 2.89291681e-05 | 333.681818 | 283.520391 | growing / growing | materially_larger |
| fwetxy | 300 | 2.39014626e-05 / 1.08033419e-06 | 0.00034956151 / 1.70333116e-05 | 0.000203967094 / 1.8954277e-05 | 0.0102968789 / 2.89291681e-05 | 10.7610063 | 355.934153 | growing / growing | materially_larger |
| gddxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| gddxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| gddxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| gddxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| gddxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| gddxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| gddxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| ghbxy | 1 | 4.19616699e-05 / 0.000308990479 | 0.000519716321 / 6.88663549e-05 | 4.19616699e-05 / 0.000308990479 | 0.000519716321 / 6.88663549e-05 | 0.135802469 | 7.54673776 | growing / bounded | within |
| ghbxy | 2 | 9.91821289e-05 / 0.000324249268 | 0.000133540659 / 4.80866494e-05 | 9.91821289e-05 / 0.000324249268 | 0.000519716321 / 6.88663549e-05 | 0.305882353 | 7.54673776 | growing / bounded | within |
| ghbxy | 5 | 0.000175476074 / 0.000286102295 | 0.000546803628 / 2.5075643e-05 | 0.000175476074 / 0.000324249268 | 0.000546803628 / 6.88663549e-05 | 0.541176471 | 7.94006927 | growing / bounded | within |
| ghbxy | 10 | 0.000206232071 / 0.000293731689 | 0.000524986863 / 1.39568195e-05 | 0.00147390366 / 0.000324249268 | 0.000932209319 / 6.88663549e-05 | 4.54558824 | 13.5364986 | growing / bounded | comparable |
| ghbxy | 30 | 0.000385284424 / 0.000308990479 | 0.000365100245 / 1.80577732e-05 | 0.00147390366 / 0.000335693359 | 0.00920939892 / 0.000316309765 | 4.390625 | 29.1151268 | growing / bounded | comparable |
| ghbxy | 100 | 0.000984191895 / 0.000200033188 | 0.0176004841 / 6.49597203e-05 | 0.0179023743 / 0.000381469727 | 0.0176004841 / 0.00546260146 | 46.93 | 3.22199675 | growing / bounded | materially_larger |
| ghbxy | 300 | 0.00136184692 / 0.000335693359 | 0.00341709858 / 3.39638975e-05 | 0.466482162 / 0.000467300415 | 0.298664342 / 0.00546260146 | 998.24898 | 54.674379 | growing / bounded | materially_larger |
| ghvxy | 1 | 0.000473022461 / 0.00023651123 | 6.95254697e-06 / 4.1655839e-06 | 0.000473022461 / 0.00023651123 | 6.95254697e-06 / 4.1655839e-06 | 2 | 1.669045 | growing / growing | comparable |
| ghvxy | 2 | 0.00032043457 / 0.000244140625 | 5.84993483e-06 / 3.51665018e-06 | 0.000473022461 / 0.000244140625 | 6.95254697e-06 / 4.1655839e-06 | 1.9375 | 1.669045 | growing / growing | comparable |
| ghvxy | 5 | 0.0383720398 / 0.000305175781 | 0.000643655302 / 3.70695019e-06 | 0.0390815735 / 0.000411987305 | 0.000655669509 / 4.1655839e-06 | 94.8611111 | 157.401585 | growing / growing | materially_larger |
| ghvxy | 10 | 0.000473022461 / 0.000244140625 | 9.55610537e-06 / 1.87280056e-06 | 0.0390815735 / 0.000411987305 | 0.000655669509 / 4.1655839e-06 | 94.8611111 | 157.401585 | growing / growing | materially_larger |
| ghvxy | 30 | 0.000503540039 / 0.000358581543 | 1.35604416e-05 / 3.24226747e-06 | 0.045589447 / 0.000442504883 | 0.0012050241 / 9.06002265e-06 | 103.025862 | 133.004535 | growing / growing | materially_larger |
| ghvxy | 100 | 0.0358161926 / 2.67028809e-05 | 0.000797918765 / 6.42780514e-07 | 0.384239197 / 0.000549316406 | 0.00330940749 / 1.03533763e-05 | 699.486111 | 319.645243 | growing / growing | materially_larger |
| ghvxy | 300 | 0.00126647949 / 0.000541687012 | 2.74271723e-05 / 1.42388992e-05 | 0.798488617 / 0.0345573425 | 0.0215009611 / 0.00104344168 | 23.1061927 | 20.6058101 | growing / growing | materially_larger |
| gppxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| gppxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| gppxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| gppxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| gppxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| gppxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| gppxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| grainxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| grainxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| grainxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| grainxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| grainxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| grainxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| grainxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| grdflx | 1 | 0.000434875488 / 0.000244140625 | 0.000519716321 / 4.23276402e-06 | 0.000434875488 / 0.000244140625 | 0.000519716321 / 4.23276402e-06 | 1.78125 | 122.784147 | growing / growing | comparable |
| grdflx | 2 | 0.000297546387 / 0.00025177002 | 0.000133540659 / 3.95782054e-06 | 0.000434875488 / 0.00025177002 | 0.000519716321 / 4.23276402e-06 | 1.72727273 | 122.784147 | growing / growing | comparable |
| grdflx | 5 | 0.034538269 / 0.000297546387 | 0.00063489962 / 4.06442997e-06 | 0.0351715088 / 0.00040435791 | 0.000646935417 / 4.23276402e-06 | 86.9811321 | 152.839944 | growing / growing | materially_larger |
| grdflx | 10 | 0.000427246094 / 0.00025177002 | 0.000524986863 / 2.04138999e-06 | 0.0351715088 / 0.00040435791 | 0.000646935417 / 4.23276402e-06 | 86.9811321 | 152.839944 | growing / growing | materially_larger |
| grdflx | 30 | 0.000457763672 / 0.000350952148 | 0.000365100245 / 3.40289089e-06 | 0.0410270691 / 0.000427246094 | 0.00920939892 / 9.98112799e-06 | 96.0267857 | 922.681177 | growing / growing | materially_larger |
| grdflx | 100 | 0.0322380066 / 4.19616699e-05 | 0.00123495881 / 1.13163543e-06 | 0.345817566 / 0.000534057617 | 0.00920939892 / 4.83345374e-05 | 647.528571 | 190.534541 | growing / growing | materially_larger |
| grdflx | 300 | 0.00116729736 / 0.000518798828 | 0.00327309726 / 1.56029257e-05 | 0.765289307 / 0.031080246 | 0.298664342 / 0.00110050312 | 24.6230132 | 271.388911 | growing / growing | materially_larger |
| hfx | 1 | 0.00445556641 / 0.00373840332 | 0.000527682618 / 3.66389656e-05 | 0.00445556641 / 0.00373840332 | 0.000527682618 / 3.66389656e-05 | 1.19183673 | 14.4022248 | growing / growing | comparable |
| hfx | 2 | 0.00798034668 / 0.00389862061 | 0.000295833992 / 3.62480347e-05 | 0.00798034668 / 0.00389862061 | 0.000527682618 / 3.66389656e-05 | 2.04696673 | 14.4022248 | growing / growing | comparable |
| hfx | 5 | 0.281494141 / 0.00420379639 | 0.00590986307 / 4.5962959e-05 | 0.288467407 / 0.00420379639 | 0.00590986307 / 5.0655724e-05 | 68.6206897 | 116.667231 | growing / growing | materially_larger |
| hfx | 10 | 0.00868988037 / 0.00433349609 | 0.000543773686 / 5.87767138e-05 | 0.288467407 / 0.00434112549 | 0.00590986307 / 5.87767138e-05 | 66.4499121 | 100.547695 | growing / growing | materially_larger |
| hfx | 30 | 0.00445556641 / 0.00419616699 | 0.000506926444 / 4.49153423e-05 | 0.612792969 / 0.00854492188 | 0.00720043217 / 0.000116966027 | 71.7142857 | 61.5600305 | growing / growing | materially_larger |
| hfx | 100 | 0.281326294 / 1.52587891e-05 | 0.00412449787 / 3.99877291e-07 | 0.612792969 / 0.00854492188 | 0.11753305 / 0.000116966027 | 71.7142857 | 1004.84776 | growing / growing | materially_larger |
| hfx | 300 | 0.00794219971 / 2.28881836e-05 | 0.00149425228 / 3.33927725e-07 | 1.64685059 / 0.291473389 | 11.2830019 / 0.00388071366 | 5.650089 | 2907.45539 | growing / growing | materially_larger |
| irbxy | 1 | 5.7220459e-05 / 8.39233398e-05 | 1.6643488e-06 / 1.99157185e-06 | 5.7220459e-05 / 8.39233398e-05 | 1.6643488e-06 / 1.99157185e-06 | 0.681818182 | 0.835696088 | growing / bounded | within |
| irbxy | 2 | 6.48498535e-05 / 9.15527344e-05 | 1.70809741e-06 / 2.15344768e-06 | 6.48498535e-05 / 9.15527344e-05 | 1.70809741e-06 / 2.15344768e-06 | 0.708333333 | 0.793191968 | growing / bounded | within |
| irbxy | 5 | 0.00012588501 / 9.15527344e-05 | 3.22744447e-06 / 2.0115088e-06 | 0.00012588501 / 9.53674316e-05 | 3.22744447e-06 / 2.22315832e-06 | 1.32 | 1.45173847 | growing / bounded | comparable |
| irbxy | 10 | 0.000102996826 / 9.91821289e-05 | 2.71228421e-06 / 2.17210852e-06 | 0.000347137451 / 0.000122070312 | 7.42361912e-06 / 2.74582962e-06 | 2.84375 | 2.70359787 | growing / bounded | comparable |
| irbxy | 30 | 0.000129699707 / 8.39233398e-05 | 1.80647971e-06 / 1.51145215e-06 | 0.000354766846 / 0.00012588501 | 9.61114744e-06 / 2.74582962e-06 | 2.81818182 | 3.50027087 | growing / bounded | comparable |
| irbxy | 100 | 0.000198364258 / 8.01086426e-05 | 2.57292867e-06 / 1.75328449e-06 | 0.00413513184 / 0.00012588501 | 5.55384659e-05 / 2.74582962e-06 | 32.8484848 | 20.2264793 | growing / bounded | materially_larger |
| irbxy | 300 | 0.000267028809 / 7.62939453e-05 | 3.9509062e-06 / 1.51060551e-06 | 0.155818939 / 0.000186920166 | 0.00424923594 / 3.56012802e-06 | 833.612245 | 1193.56268 | growing / bounded | materially_larger |
| ircxy | 1 | 0.000640869141 / 0.000343322754 | 6.11277317e-06 / 5.19798009e-06 | 0.000640869141 / 0.000343322754 | 6.11277317e-06 / 5.19798009e-06 | 1.86666667 | 1.17599011 | bounded / growing | comparable |
| ircxy | 2 | 0.000556945801 / 0.00016784668 | 7.15198417e-06 / 2.74643877e-06 | 0.000640869141 / 0.000343322754 | 7.15198417e-06 / 5.19798009e-06 | 1.86666667 | 1.37591604 | bounded / growing | comparable |
| ircxy | 5 | 0.0577392578 / 0.00025177002 | 0.000777789587 / 3.01112062e-06 | 0.0587997437 / 0.000343322754 | 0.000801299963 / 5.19798009e-06 | 171.266667 | 154.156028 | bounded / growing | materially_larger |
| ircxy | 10 | 0.000556945801 / 5.34057617e-05 | 8.95829085e-06 / 5.66813231e-07 | 0.0587997437 / 0.000450134277 | 0.000801299963 / 5.19798009e-06 | 130.627119 | 154.156028 | bounded / growing | materially_larger |
| ircxy | 30 | 0.000640869141 / 0.000411987305 | 1.27063961e-05 / 5.05920488e-06 | 0.0587997437 / 0.000495910645 | 0.00117450582 / 5.19798009e-06 | 118.569231 | 225.954274 | bounded / growing | materially_larger |
| ircxy | 100 | 0.0545501709 / 0.000102996826 | 0.000837022476 / 1.79107044e-06 | 0.582511902 / 0.000854492188 | 0.00644146389 / 1.15274641e-05 | 681.705357 | 558.792794 | bounded / growing | materially_larger |
| ircxy | 300 | 0.000846862793 / 0.000213623047 | 1.30292441e-05 / 3.29378866e-06 | 0.582511902 / 0.0542488098 | 0.0110785384 / 0.000881496684 | 10.7377822 | 12.567873 | bounded / growing | materially_larger |
| ireloss | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| ireloss | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| ireloss | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| ireloss | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| ireloss | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| ireloss | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| ireloss | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irfivol | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irfivol | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irfivol | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irfivol | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irfivol | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irfivol | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irfivol | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irgxy | 1 | 0.000378847122 / 0.000129699707 | 0.00313099233 / 7.3531166e-05 | 0.000378847122 / 0.000129699707 | 0.00313099233 / 7.3531166e-05 | 2.92095588 | 42.5804798 | growing / growing | comparable |
| irgxy | 2 | 0.000303387642 / 0.000117778778 | 0.00765924192 / 2.07844611e-05 | 0.000378847122 / 0.000129699707 | 0.00765924192 / 7.3531166e-05 | 2.92095588 | 104.163205 | growing / growing | comparable |
| irgxy | 5 | 0.0243139267 / 0.000110149384 | 0.00270170916 / 8.87898438e-05 | 0.0243139267 / 0.000212073326 | 0.00765924192 / 0.000149078067 | 114.648679 | 51.3773897 | growing / growing | materially_larger |
| irgxy | 10 | 0.000244140625 / 0.000106215477 | 0.0114942529 / 8.95594579e-05 | 0.0243139267 / 0.000212073326 | 0.0138187974 / 0.000578357375 | 114.648679 | 23.893181 | growing / growing | materially_larger |
| irgxy | 30 | 0.000305891037 / 0.000207901001 | 0.000810591732 / 7.9415972e-05 | 0.0268859863 / 0.000250816345 | 2.31357549 / 0.0022174522 | 107.193916 | 1043.34853 | growing / growing | materially_larger |
| irgxy | 100 | 0.0219829082 / 2.45571136e-05 | 0.00634585403 / 1.2121757e-05 | 0.171171367 / 0.000341415405 | 2.31357549 / 0.00525356721 | 501.358066 | 440.381819 | growing / growing | materially_larger |
| irgxy | 300 | 0.000610351562 / 3.81469727e-05 | 0.00244217828 / 1.30206002e-05 | 0.24786377 / 0.021747306 | 2.31357549 / 0.139047447 | 11.3974471 | 16.6387484 | growing / growing | materially_larger |
| irmivol | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irmivol | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irmivol | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irmivol | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irmivol | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irmivol | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irmivol | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irnumfi | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irnumfi | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irnumfi | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irnumfi | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irnumfi | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irnumfi | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irnumfi | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irnummi | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irnummi | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irnummi | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irnummi | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irnummi | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irnummi | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irnummi | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irnumsi | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irnumsi | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irnumsi | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irnumsi | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irnumsi | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irnumsi | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irnumsi | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irrsplh | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irrsplh | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irrsplh | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irrsplh | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irrsplh | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irrsplh | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irrsplh | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irsivol | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irsivol | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irsivol | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irsivol | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irsivol | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irsivol | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irsivol | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irwatfi | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irwatfi | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irwatfi | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irwatfi | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irwatfi | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irwatfi | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irwatfi | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irwatmi | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irwatmi | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irwatmi | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irwatmi | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irwatmi | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irwatmi | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irwatmi | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irwatsi | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irwatsi | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irwatsi | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irwatsi | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irwatsi | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irwatsi | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| irwatsi | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| isnowxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| isnowxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| isnowxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| isnowxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| isnowxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| isnowxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| isnowxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| lai | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| lai | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| lai | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| lai | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| lai | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| lai | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| lai | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| lfmassxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| lfmassxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| lfmassxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| lfmassxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| lfmassxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| lfmassxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| lfmassxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| lh | 1 | 0.00148010254 / 0.000228881836 | 0.000641898059 / 1.52624206e-05 | 0.00148010254 / 0.000228881836 | 0.000641898059 / 1.52624206e-05 | 6.46666667 | 42.0574217 | growing / growing | materially_larger |
| lh | 2 | 0.00135803223 / 0.000122070312 | 3.64994513e-05 / 3.98017574e-06 | 0.00148010254 / 0.000228881836 | 0.000641898059 / 1.52624206e-05 | 6.46666667 | 42.0574217 | growing / growing | materially_larger |
| lh | 5 | 0.100357056 / 0.000274658203 | 0.00132533359 / 1.59671421e-06 | 0.100357056 / 0.000823974609 | 0.00135700139 / 1.52624206e-05 | 121.796296 | 88.9112823 | growing / growing | materially_larger |
| lh | 10 | 0.0012512207 / 0.000381469727 | 6.75804569e-05 / 3.88966598e-06 | 0.100357056 / 0.000839233398 | 0.00135700139 / 1.52624206e-05 | 119.581818 | 88.9112823 | growing / growing | materially_larger |
| lh | 30 | 0.00163269043 / 0.000442504883 | 0.000301252789 / 1.16963793e-05 | 0.181213379 / 0.00172424316 | 0.00281609732 / 1.52624206e-05 | 105.097345 | 184.511841 | growing / growing | materially_larger |
| lh | 100 | 0.0229187012 / 0.000120162964 | 0.00164116023 / 9.15499405e-06 | 0.503387451 / 0.00172424316 | 0.0590611397 / 1.78438866e-05 | 291.946903 | 3309.88091 | growing / growing | materially_larger |
| lh | 300 | 0.00696563721 / 9.91821289e-05 | 0.00169216234 / 4.27225469e-06 | 0.796089172 / 0.0287704468 | 0.228570109 / 0.0017307738 | 27.6703792 | 132.062381 | growing / growing | materially_larger |
| neexy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| neexy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| neexy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| neexy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| neexy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| neexy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| neexy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| nppxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| nppxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| nppxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| nppxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| nppxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| nppxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| nppxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| pahbxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| pahbxy | 2 | 3.19480896e-05 / 0 | 1.42133489e-05 / 0 | 3.19480896e-05 / 0 | 1.42133489e-05 / 0 | inf | inf | bounded / bounded | materially_larger |
| pahbxy | 5 | 6.38961792e-05 / 3.19778919e-05 | 0.000430526832 / 8.09195843e-05 | 6.43730164e-05 / 6.38961792e-05 | 0.000430526832 / 8.09195843e-05 | 1.00746269 | 5.32042812 | bounded / bounded | comparable |
| pahbxy | 10 | 6.38961792e-05 / 0 | 0.000110618499 / 0 | 0.00242829323 / 6.38961792e-05 | 0.0075187764 / 8.09195843e-05 | 38.0037313 | 92.9166463 | bounded / bounded | materially_larger |
| pahbxy | 30 | 6.43730164e-05 / 0 | 1.26722768e-05 / 0 | 0.00242829323 / 6.43730164e-05 | 0.0075187764 / 8.09195843e-05 | 37.7222222 | 92.9166463 | bounded / bounded | materially_larger |
| pahbxy | 100 | 6.38961792e-05 / 0 | 8.28896008e-06 / 0 | 0.0348277092 / 0.000127792358 | 0.0108695359 / 0.000597050648 | 272.533582 | 18.2053834 | bounded / bounded | materially_larger |
| pahbxy | 300 | 6.48498535e-05 / 0 | 0.000377313465 / 0 | 0.0348277092 / 0.000127792358 | 0.0238094577 / 0.000597050648 | 272.533582 | 39.8784555 | bounded / bounded | materially_larger |
| pahgxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| pahgxy | 2 | 6.05583191e-05 / 0 | 0.000177869247 / 0 | 6.05583191e-05 / 0 | 0.000177869247 / 0 | inf | inf | bounded / bounded | materially_larger |
| pahgxy | 5 | 6.05583191e-05 / 1.50799751e-05 | 0.000264820189 / 1.66161985e-05 | 6.05583191e-05 / 1.50799751e-05 | 0.000264820189 / 1.66161985e-05 | 4.01581028 | 15.9374714 | bounded / bounded | comparable |
| pahgxy | 10 | 6.04987144e-05 / 1.00117177e-08 | 0.000655709584 / 2.61468717e-06 | 0.0044798851 / 1.50799751e-05 | 0.00195175988 / 3.18697166e-05 | 297.075099 | 61.2418336 | bounded / bounded | materially_larger |
| pahgxy | 30 | 3.06367874e-05 / 1.08702807e-07 | 0.00106941286 / 0.000427528729 | 0.0044798851 / 6.05583191e-05 | 0.0111793015 / 0.000427528729 | 73.976378 | 26.1486555 | bounded / bounded | materially_larger |
| pahgxy | 100 | 6.05285168e-05 / 4.28408384e-07 | 0.000221784162 / 4.15275381e-05 | 0.0328734517 / 6.05583191e-05 | 0.0576984197 / 0.00167522779 | 542.839567 | 34.4421337 | bounded / bounded | materially_larger |
| pahgxy | 300 | 6.04391098e-05 / 2.41585076e-06 | 0.00114564838 / 9.41442563e-05 | 0.0328734517 / 6.05583191e-05 | 0.0736137899 / 0.00187092014 | 542.839567 | 39.3463026 | bounded / bounded | materially_larger |
| pahvxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| pahvxy | 2 | 0.000169754028 / 0 | 3.64868205e-05 / 0 | 0.000169754028 / 0 | 3.64868205e-05 / 0 | inf | inf | bounded / bounded | materially_larger |
| pahvxy | 5 | 0.000168800354 / 1.3589859e-05 | 0.000264845825 / 4.69134528e-06 | 0.000169754028 / 5.7220459e-05 | 0.000264845825 / 6.0754621e-06 | 2.96666667 | 43.5927047 | bounded / bounded | comparable |
| pahvxy | 10 | 0.000169754028 / 9.0803951e-09 | 0.000655734305 / 2.63495621e-06 | 0.0147304535 / 5.7220459e-05 | 0.00257739831 / 3.18356694e-05 | 257.433333 | 80.9594509 | bounded / bounded | materially_larger |
| pahvxy | 30 | 8.48770142e-05 / 9.78325261e-08 | 0.00106949254 / 0.000427528757 | 0.0147304535 / 0.000112533569 | 0.00257739831 / 0.000427528757 | 130.898305 | 6.02859638 | bounded / bounded | materially_larger |
| pahvxy | 100 | 0.000169277191 / 3.85567546e-07 | 0.000183951561 / 4.15275394e-05 | 0.123390198 / 0.000112533569 | 0.0162144939 / 0.00167523544 | 1096.47458 | 9.67893437 | bounded / bounded | materially_larger |
| pahvxy | 300 | 0.000169277191 / 2.17556953e-06 | 0.00114568089 / 9.42007122e-05 | 0.123390198 / 0.000112533569 | 0.049656939 / 0.00167523544 | 1096.47458 | 29.6417672 | bounded / bounded | materially_larger |
| pahxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| pahxy | 2 | 0.000115394592 / 0 | 1.84281732e-05 / 0 | 0.000115394592 / 0 | 1.84281732e-05 / 0 | inf | inf | bounded / bounded | materially_larger |
| pahxy | 5 | 0.000113487244 / 3.33786011e-06 | 1 / 1.57481909e-06 | 0.000115394592 / 6.38961792e-05 | inf / 7.6976607e-06 | 1.80597015 | inf | bounded / bounded | comparable |
| pahxy | 10 | 0.000115394592 / 0 | inf / 0 | 0.0109415054 / 6.38961792e-05 | inf / 7.6976607e-06 | 171.238806 | inf | bounded / bounded | materially_larger |
| pahxy | 30 | 6.38961792e-05 / 0 | inf / 0 | 0.0109415054 / 6.38961792e-05 | inf / 1.3825366e-05 | 171.238806 | inf | bounded / bounded | materially_larger |
| pahxy | 100 | 0.000115394592 / 0 | 2 / 0 | 0.0972867012 / 6.38961792e-05 | inf / inf | 1522.57463 | — | bounded / bounded | materially_larger |
| pahxy | 300 | 0.000115394592 / 0 | inf / 0 | 0.0972867012 / 6.38961792e-05 | inf / inf | 1522.57463 | — | bounded / bounded | materially_larger |
| pgsxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| pgsxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| pgsxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| pgsxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| pgsxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| pgsxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| pgsxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| pondingxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| pondingxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| pondingxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| pondingxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| pondingxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| pondingxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| pondingxy | 300 | 0 / 0 | 0 / 0 | 1.80006027e-05 / 3.60012054e-05 | 1 / 0.0425922008 | 0.5 | 23.4784768 | growing / growing | within |
| psnxy | 1 | 0 / 3.81469727e-05 | 0 / 2.70750078e-06 | 0 / 3.81469727e-05 | 0 / 2.70750078e-06 | 0 | 0 | bounded / bounded | within |
| psnxy | 2 | 3.6239624e-05 / 1.52587891e-05 | 5.31586382e-06 / 2.78244832e-06 | 3.6239624e-05 / 3.81469727e-05 | 5.31586382e-06 / 2.78244832e-06 | 0.95 | 1.91049868 | bounded / bounded | within |
| psnxy | 5 | 0.000213623047 / 1.52587891e-05 | 8.00726975e-05 / 8.81563682e-07 | 0.00125670433 / 3.81469727e-05 | 0.000622296343 / 2.78244832e-06 | 32.94375 | 223.650639 | bounded / bounded | materially_larger |
| psnxy | 10 | 2.86102295e-05 / 5.24520874e-06 | 5.33304816e-06 / 2.66186595e-06 | 0.00125670433 / 3.81469727e-05 | 0.000622296343 / 2.78244832e-06 | 32.94375 | 223.650639 | bounded / bounded | materially_larger |
| psnxy | 30 | 3.43322754e-05 / 1.33514404e-05 | 8.07826579e-06 / 8.07931953e-07 | 0.00288963318 / 3.81469727e-05 | 0.000622296343 / 2.85140983e-06 | 75.75 | 218.241635 | bounded / bounded | materially_larger |
| psnxy | 100 | 3.05175781e-05 / 0 | 5.436752e-06 / 0 | 0.00796699524 / 3.81469727e-05 | 0.000622296343 / 5.32115048e-06 | 208.85 | 116.947706 | bounded / bounded | materially_larger |
| psnxy | 300 | 2.28881836e-05 / 3.69548798e-06 | 7.68569319e-06 / 1.93793325e-06 | 0.00796699524 / 0.000257134438 | 0.000713918516 / 0.00016039035 | 30.9837738 | 4.45113135 | bounded / bounded | materially_larger |
| q2mbxy | 1 | 2.51457095e-08 / 1.11758709e-08 | 2.81487711e-06 / 1.25940487e-06 | 2.51457095e-08 / 1.11758709e-08 | 2.81487711e-06 / 1.25940487e-06 | 2.25 | 2.23508514 | bounded / bounded | comparable |
| q2mbxy | 2 | 2.51457095e-08 / 1.86264515e-08 | 2.98701743e-06 / 2.10026188e-06 | 2.51457095e-08 / 1.86264515e-08 | 2.98701743e-06 / 2.10026188e-06 | 1.35 | 1.42221189 | bounded / bounded | comparable |
| q2mbxy | 5 | 2.70083547e-08 / 1.11758709e-08 | 3.17559253e-06 / 1.25254201e-06 | 2.70083547e-08 / 2.04890966e-08 | 3.17559253e-06 / 2.2969427e-06 | 1.31818182 | 1.38253015 | bounded / bounded | comparable |
| q2mbxy | 10 | 2.51457095e-08 / 1.11758709e-08 | 2.9188678e-06 / 1.2609768e-06 | 2.70083547e-08 / 2.04890966e-08 | 3.17559253e-06 / 2.2969427e-06 | 1.31818182 | 1.38253015 | bounded / bounded | comparable |
| q2mbxy | 30 | 2.42143869e-08 / 1.3038516e-08 | 2.87121687e-06 / 1.62391893e-06 | 2.98023224e-08 / 2.14204192e-08 | 3.40295894e-06 / 2.58566738e-06 | 1.39130435 | 1.31608534 | bounded / bounded | comparable |
| q2mbxy | 100 | 2.70083547e-08 / 2.79396772e-09 | 3.35119869e-06 / 7.97068912e-07 | 1.62981451e-07 / 2.23517418e-08 | 1.87788027e-05 / 2.60070865e-06 | 7.29166667 | 7.22064836 | bounded / bounded | materially_larger |
| q2mbxy | 300 | 2.79396772e-08 / 5.82076609e-09 | 3.34968635e-06 / 1.65592282e-06 | 1.62981451e-07 / 2.23517418e-08 | 2.7448656e-05 / 2.60070865e-06 | 7.29166667 | 10.5542987 | bounded / bounded | materially_larger |
| q2mvxy | 1 | 5.58793545e-09 / 9.31322575e-10 | 6.75916585e-07 / 1.07891276e-07 | 5.58793545e-09 / 9.31322575e-10 | 6.75916585e-07 / 1.07891276e-07 | 6 | 6.2647937 | bounded / bounded | materially_larger |
| q2mvxy | 2 | 5.58793545e-09 / 9.31322575e-10 | 6.35793118e-07 / 1.22378252e-07 | 5.58793545e-09 / 9.31322575e-10 | 6.75916585e-07 / 1.22378252e-07 | 6 | 5.52317566 | bounded / bounded | materially_larger |
| q2mvxy | 5 | 3.7252903e-08 / 9.31322575e-10 | 4.70294993e-06 / 1.04726429e-07 | 3.7252903e-08 / 3.7252903e-09 | 5.9646254e-06 / 4.16092762e-07 | 10 | 14.3348454 | bounded / bounded | materially_larger |
| q2mvxy | 10 | 6.51925802e-09 / 1.86264515e-09 | 7.85995536e-07 / 2.16010854e-07 | 3.7252903e-08 / 3.7252903e-09 | 5.9646254e-06 / 4.16092762e-07 | 10 | 14.3348454 | bounded / bounded | materially_larger |
| q2mvxy | 30 | 5.58793545e-09 / 1.86264515e-09 | 6.95395704e-07 / 2.30246836e-07 | 4.83356416e-07 / 8.38190317e-09 | 5.45148311e-05 / 1.03306805e-06 | 57.6666667 | 52.7698356 | bounded / bounded | materially_larger |
| q2mvxy | 100 | 4.28408384e-08 / 4.65661287e-10 | 1.05983506e-05 / 1.31770613e-07 | 1.46282837e-05 / 8.38190317e-09 | 0.00166611048 / 1.03306805e-06 | 1745.22222 | 1612.77903 | bounded / bounded | materially_larger |
| q2mvxy | 300 | 1.60653144e-08 / 9.31322575e-10 | 4.20058691e-06 / 2.6141732e-07 | 1.46282837e-05 / 3.93483788e-08 | 0.00168452678 / 1.11044893e-05 | 371.763314 | 151.697817 | bounded / bounded | materially_larger |
| qdewcxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qdewcxy | 2 | 1.29896094e-14 / 0 | 8.47555054e-06 / 0 | 1.29896094e-14 / 0 | 8.47555054e-06 / 0 | inf | inf | bounded / bounded | materially_larger |
| qdewcxy | 5 | 3.88511445e-12 / 0 | 0.00227469774 / 0 | 4.41957582e-12 / 0 | 0.00227469774 / 0 | inf | inf | bounded / bounded | materially_larger |
| qdewcxy | 10 | 0 / 0 | 0 / 0 | 4.41957582e-12 / 0 | 0.0128744014 / 0 | inf | inf | bounded / bounded | materially_larger |
| qdewcxy | 30 | 0 / 0 | 0 / 0 | 4.41957582e-12 / 0 | 0.0128744014 / 0 | inf | inf | bounded / bounded | materially_larger |
| qdewcxy | 100 | 0 / 0 | 0 / 0 | 4.41957582e-12 / 0 | 0.0128744014 / 0 | inf | inf | bounded / bounded | materially_larger |
| qdewcxy | 300 | 0 / 0 | 0 / 0 | 4.41957582e-12 / 0 | 0.0128744014 / 0 | inf | inf | bounded / bounded | materially_larger |
| qdriprxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qdriprxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qdriprxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qdriprxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qdriprxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qdriprxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qdriprxy | 300 | 0 / 0 | 0 / 0 | 1.3038516e-08 / 1.01681508e-09 | 0.000148592106 / 3.33719509e-05 | 12.822898 | 4.45260473 | growing / growing | materially_larger |
| qdripsxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qdripsxy | 2 | 4.26325641e-12 / 0 | 6.23288139e-06 / 0 | 4.26325641e-12 / 0 | 6.23288139e-06 / 0 | inf | inf | growing / growing | materially_larger |
| qdripsxy | 5 | 4.14956958e-12 / 0 | 7.28398616e-06 / 0 | 4.63273864e-12 / 0 | 1.15747497e-05 / 0 | inf | inf | growing / growing | materially_larger |
| qdripsxy | 10 | 8.07176548e-12 / 1.76214598e-12 | 6.35268591e-06 / 2.58893687e-06 | 2.46700438e-11 / 2.16004992e-12 | 3.95843858e-05 / 3.14874349e-06 | 11.4210526 | 12.5714863 | growing / growing | materially_larger |
| qdripsxy | 30 | 4.88853402e-11 / 0 | 2.29319317e-05 / 0 | 1.22236088e-09 / 8.07176548e-12 | 0.000253477258 / 4.65562994e-06 | 151.43662 | 54.4453191 | growing / growing | materially_larger |
| qdripsxy | 100 | 1.07320375e-10 / 9.09494702e-13 | 2.10707268e-05 / 1.4999808e-07 | 3.08500603e-09 / 2.45563569e-11 | 0.000790787098 / 6.04383276e-06 | 125.62963 | 130.841989 | growing / growing | materially_larger |
| qdripsxy | 300 | 4.50518201e-09 / 3.35603545e-10 | 0.00114575662 / 2.80747394e-05 | 8.09177436e-09 / 1.42563295e-09 | 0.00170830353 / 0.000199534547 | 5.67591707 | 8.56144243 | growing / growing | materially_larger |
| qevacxy | 1 | 2.11002771e-10 / 0 | 4.38607238e-06 / 0 | 2.11002771e-10 / 0 | 4.38607238e-06 / 0 | inf | inf | growing / growing | materially_larger |
| qevacxy | 2 | 3.12866177e-10 / 0 | 9.40234134e-06 / 0 | 3.12866177e-10 / 0 | 9.40234134e-06 / 0 | inf | inf | growing / growing | materially_larger |
| qevacxy | 5 | 4.07453626e-10 / 7.63975549e-11 | 2.85059193e-05 / 1.8680688e-06 | 4.07453626e-10 / 1.63709046e-10 | 2.85059193e-05 / 3.52643076e-06 | 2.48888889 | 8.08350461 | growing / growing | comparable |
| qevacxy | 10 | 5.54791768e-10 / 2.72848411e-11 | 2.41820734e-05 / 2.67246721e-06 | 3.05226422e-09 / 1.63709046e-10 | 0.000149614253 / 7.1188599e-06 | 18.6444444 | 21.0166031 | growing / growing | materially_larger |
| qevacxy | 30 | 8.64019967e-10 / 5.27506927e-11 | 4.73009576e-05 / 3.75267516e-06 | 3.56267265e-08 / 3.9653969e-10 | 0.00340335066 / 1.19433779e-05 | 89.8440367 | 284.957129 | growing / growing | materially_larger |
| qevacxy | 100 | 6.83894541e-09 / 3.5015546e-11 | 0.00170556595 / 9.03348302e-06 | 1.05374056e-07 / 3.9653969e-10 | 0.00463674248 / 1.81349371e-05 | 265.733945 | 255.680097 | growing / growing | materially_larger |
| qevacxy | 300 | 1.46246748e-09 / 5.72981662e-11 | 3.82285426e-05 / 7.67464944e-06 | 1.65148595e-06 / 9.2522896e-09 | inf / 0.00181006714 | 178.494839 | inf | growing / growing | materially_larger |
| qfrocxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qfrocxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qfrocxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qfrocxy | 10 | 0 / 0 | 0 / 0 | 3.79696274e-14 / 0 | 2.98255805e-05 / 0 | inf | inf | bounded / bounded | materially_larger |
| qfrocxy | 30 | 0 / 0 | 0 / 0 | 8.70969963e-14 / 0 | 0.000108236703 / 0 | inf | inf | bounded / bounded | materially_larger |
| qfrocxy | 100 | 0 / 0 | 0 / 0 | 8.70969963e-14 / 0 | 0.000108236703 / 0 | inf | inf | bounded / bounded | materially_larger |
| qfrocxy | 300 | 0 / 0 | 0 / 0 | 8.70969963e-14 / 0 | 0.000108236703 / 0 | inf | inf | bounded / bounded | materially_larger |
| qfrzcxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qfrzcxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qfrzcxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qfrzcxy | 10 | 8.6916585e-14 / 0 | 0.00199601689 / 0 | 9.69446745e-13 / 0 | 0.00199601689 / 0 | inf | inf | growing / growing | materially_larger |
| qfrzcxy | 30 | 8.06039679e-11 / 5.04201125e-11 | 0.000673822776 / 6.04500153e-05 | 1.35678135e-10 / 5.04201125e-11 | 0.0071430436 / 6.04500153e-05 | 2.69095265 | 118.164463 | growing / growing | comparable |
| qfrzcxy | 100 | 5.09317033e-10 / 0 | 0.000100925265 / 0 | 4.23679012e-08 / 5.04201125e-11 | 0.0714108825 / 6.04500153e-05 | 840.297632 | 1181.32117 | growing / growing | materially_larger |
| qfrzcxy | 300 | 4.65740868e-09 / 0 | 0.00393711268 / 0 | 2.54953193e-07 / 3.776222e-09 | 0.384803096 / 0.000604640084 | 67.5154143 | 636.416781 | growing / growing | materially_larger |
| qfx | 1 | 5.89352567e-10 / 9.4587449e-11 | 0.000641900333 / 1.51728501e-05 | 5.89352567e-10 / 9.4587449e-11 | 0.000641900333 / 1.51728501e-05 | 6.23076923 | 42.3058509 | bounded / growing | materially_larger |
| qfx | 2 | 5.38420863e-10 / 5.09317033e-11 | 3.65438416e-05 / 3.96387376e-06 | 5.89352567e-10 / 9.4587449e-11 | 0.000641900333 / 1.51728501e-05 | 6.23076923 | 42.3058509 | bounded / growing | materially_larger |
| qfx | 5 | 3.99741111e-08 / 1.01863407e-10 | 0.00132532242 / 1.54410414e-06 | 3.99741111e-08 / 3.3469405e-10 | 0.00135709312 / 1.51728501e-05 | 119.434783 | 89.4422019 | bounded / growing | materially_larger |
| qfx | 10 | 5.02041075e-10 / 1.5279511e-10 | 6.75592479e-05 / 3.85585953e-06 | 3.99741111e-08 / 3.3469405e-10 | 0.00135709312 / 1.51728501e-05 | 119.434783 | 89.4422019 | bounded / growing | materially_larger |
| qfx | 30 | 6.54836185e-10 / 1.74622983e-10 | 0.00030125328 / 1.1710017e-05 | 7.21847755e-08 / 6.83940016e-10 | 0.00287175827 / 1.51728501e-05 | 105.542553 | 189.269534 | bounded / growing | materially_larger |
| qfx | 100 | 9.12950782e-09 / 4.72937245e-11 | 0.00164116147 / 9.04552648e-06 | 2.00525392e-07 / 6.83940016e-10 | 0.0590611624 / 1.78584106e-05 | 293.191489 | 3307.1903 | bounded / growing | materially_larger |
| qfx | 300 | 2.44926923e-09 / 4.00177669e-11 | 0.00169224593 / 4.32732432e-06 | 2.39990186e-07 / 1.1460088e-08 | 0.228570068 / 0.00173071108 | 20.9413912 | 132.067143 | bounded / growing | materially_larger |
| qintrxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qintrxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qintrxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qintrxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qintrxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qintrxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qintrxy | 300 | 0 / 0 | 0 / 0 | 1.30394255e-08 / 1.01681508e-09 | 0.00167355599 / 4.67459313e-05 | 12.8237925 | 35.801105 | growing / growing | materially_larger |
| qintsxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qintsxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qintsxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qintsxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qintsxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qintsxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qintsxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qmeltcxy | 1 | 9.86801751e-11 / 0 | 4.97211406e-05 / 0 | 9.86801751e-11 / 0 | 4.97211406e-05 / 0 | inf | inf | growing / growing | materially_larger |
| qmeltcxy | 2 | 4.97948349e-11 / 0 | 5.23724762e-05 / 0 | 9.86801751e-11 / 0 | 5.23724762e-05 / 0 | inf | inf | growing / growing | materially_larger |
| qmeltcxy | 5 | 7.27595761e-11 / 0 | 0.000228854641 / 0 | 9.86801751e-11 / 0 | 0.000228854641 / 0 | inf | inf | growing / growing | materially_larger |
| qmeltcxy | 10 | 1.93949745e-10 / 4.2746251e-11 | 0.00067255423 / 9.68448763e-06 | 6.20730134e-10 / 4.88853402e-11 | 0.00067255423 / 1.29702821e-05 | 12.6976744 | 51.8534776 | growing / growing | materially_larger |
| qmeltcxy | 30 | 4.02906153e-10 / 0 | 0.00145557357 / 0 | 2.79485448e-08 / 1.60071068e-10 | 0.0277782463 / 0.000145914137 | 174.600852 | 190.37392 | growing / growing | materially_larger |
| qmeltcxy | 100 | 8.45484465e-08 / 4.82032192e-10 | 0.00305263849 / 1.86381478e-05 | 8.45484465e-08 / 6.93376023e-10 | 0.124999635 / 0.00135151321 | 121.937367 | 92.4886521 | growing / growing | materially_larger |
| qmeltcxy | 300 | 3.78386176e-08 / 1.07684173e-09 | 0.00110336016 / 1.42202012e-05 | 7.9814231e-07 / 1.38639734e-07 | 0.734193669 / 0.00335417329 | 5.7569521 | 218.889605 | growing / growing | materially_larger |
| qmeltxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qmeltxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qmeltxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qmeltxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qmeltxy | 30 | 3.17922968e-08 / 0 | 0.000865324804 / 0 | 1.58943294e-07 / 0 | 0.00291540739 / 0 | inf | inf | growing / growing | materially_larger |
| qmeltxy | 100 | 2.38360371e-08 / 0 | 0.000146448608 / 0 | 1.58943294e-07 / 0 | 0.00291540739 / 0 | inf | inf | growing / growing | materially_larger |
| qmeltxy | 300 | 2.38505891e-08 / 0 | 0.000125916699 / 0 | 2.2252425e-06 / 6.0002003e-07 | 1 / 0.0425921954 | 3.70861369 | 23.4784798 | growing / growing | comparable |
| qrainxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qrainxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qrainxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qrainxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qrainxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qrainxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qrainxy | 300 | 0 / 0 | 0 / 0 | 1.3038516e-08 / 1.01499609e-09 | 0.000131692275 / 2.79832951e-05 | 12.8458781 | 4.70610322 | growing / growing | materially_larger |
| qsfc | 1 | 7.4505806e-09 / 2.79396772e-09 | 2.59943691e-06 / 2.78422713e-07 | 7.4505806e-09 / 2.79396772e-09 | 2.59943691e-06 / 2.78422713e-07 | 2.66666667 | 9.33629617 | bounded / bounded | comparable |
| qsfc | 2 | 6.98491931e-09 / 1.86264515e-09 | 2.64678122e-06 / 2.64557683e-07 | 7.4505806e-09 / 2.79396772e-09 | 2.64678122e-06 / 2.78422713e-07 | 2.66666667 | 9.50634089 | bounded / bounded | comparable |
| qsfc | 5 | 2.06753612e-07 / 2.79396772e-09 | 2.230015e-05 / 2.61995016e-07 | 2.06753612e-07 / 8.38190317e-09 | 2.230015e-05 / 7.70892537e-07 | 24.6666667 | 28.9277025 | bounded / bounded | materially_larger |
| qsfc | 10 | 6.75208867e-09 / 3.7252903e-09 | 2.68688315e-06 / 3.91230669e-07 | 2.06753612e-07 / 8.38190317e-09 | 2.230015e-05 / 7.70892537e-07 | 24.6666667 | 28.9277025 | bounded / bounded | materially_larger |
| qsfc | 30 | 1.49011612e-08 / 1.86264515e-09 | 2.69065777e-06 / 1.99460963e-07 | 7.84173608e-07 / 1.3038516e-08 | 7.41102719e-05 / 1.23487052e-06 | 60.1428571 | 60.0146093 | bounded / bounded | materially_larger |
| qsfc | 100 | 1.24797225e-07 / 9.31322575e-10 | 2.71361771e-05 / 2.56509391e-07 | 2.46763229e-05 / 1.3038516e-08 | 0.00230959283 / 1.23487052e-06 | 1892.57143 | 1870.31174 | bounded / bounded | materially_larger |
| qsfc | 300 | 5.3551048e-08 / 1.86264515e-09 | 1.36519047e-05 / 4.96750075e-07 | 2.50646845e-05 / 1.14087015e-07 | 0.00237297072 / 3.10048226e-05 | 219.697959 | 76.5355361 | bounded / bounded | materially_larger |
| qsnbotxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / bounded | both_exact |
| qsnbotxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / bounded | both_exact |
| qsnbotxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / bounded | both_exact |
| qsnbotxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / bounded | both_exact |
| qsnbotxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / bounded | both_exact |
| qsnbotxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / bounded | both_exact |
| qsnbotxy | 300 | 1.20817276e-08 / 0 | 0.000410117137 / 0 | 1.38443284e-08 / 0 | 0.300350992 / 0 | inf | inf | growing / bounded | materially_larger |
| qsnfroxy | 1 | 6.03961325e-14 / 0 | 2.35777412e-05 / 0 | 6.03961325e-14 / 0 | 2.35777412e-05 / 0 | inf | inf | growing / growing | materially_larger |
| qsnfroxy | 2 | 8.97060204e-14 / 0 | 3.65438416e-05 / 0 | 8.97060204e-14 / 0 | 3.65438416e-05 / 0 | inf | inf | growing / growing | materially_larger |
| qsnfroxy | 5 | 9.9475983e-14 / 0 | 0.000101278147 / 0 | 1.0125234e-13 / 0 | 0.00022174662 / 0 | inf | inf | growing / growing | materially_larger |
| qsnfroxy | 10 | 1.05249143e-13 / 0 | 6.23514926e-05 / 0 | 9.91651206e-13 / 0 | 0.000537773792 / 0 | inf | inf | growing / growing | materially_larger |
| qsnfroxy | 30 | 9.48352508e-13 / 7.54951657e-15 | 0.00030125328 / 2.65048106e-06 | 9.91651206e-13 / 7.54951657e-15 | 0.00158822627 / 2.65048106e-06 | 131.352941 | 599.221889 | growing / growing | materially_larger |
| qsnfroxy | 100 | 1.08157927e-12 / 0 | 0.000309122601 / 0 | 1.17950094e-12 / 7.10542736e-14 | 0.0590611624 / 3.5745956e-06 | 16.6 | 16522.4739 | growing / growing | materially_larger |
| qsnfroxy | 300 | 1.98241423e-12 / 0 | 0.00169224593 / 0 | 2.30215846e-12 / 1.45661261e-13 | 0.0893982046 / 1.28789635e-05 | 15.804878 | 6941.41299 | growing / growing | materially_larger |
| qsnowxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| qsnowxy | 2 | 4.26325641e-12 / 0 | 6.23288139e-06 / 0 | 4.26325641e-12 / 0 | 6.23288139e-06 / 0 | inf | inf | growing / growing | materially_larger |
| qsnowxy | 5 | 4.14956958e-12 / 0 | 7.28398616e-06 / 0 | 4.63273864e-12 / 0 | 1.15747497e-05 / 0 | inf | inf | growing / growing | materially_larger |
| qsnowxy | 10 | 8.07176548e-12 / 1.76214598e-12 | 6.35268591e-06 / 2.58893687e-06 | 2.46700438e-11 / 2.16004992e-12 | 3.95843858e-05 / 3.14874349e-06 | 11.4210526 | 12.5714863 | growing / growing | materially_larger |
| qsnowxy | 30 | 4.88853402e-11 / 0 | 2.29319317e-05 / 0 | 1.22236088e-09 / 8.07176548e-12 | 0.000253477258 / 4.65562994e-06 | 151.43662 | 54.4453191 | growing / growing | materially_larger |
| qsnowxy | 100 | 1.07320375e-10 / 9.09494702e-13 | 2.10707268e-05 / 1.4999808e-07 | 3.08500603e-09 / 2.45563569e-11 | 0.000790787098 / 6.04383276e-06 | 125.62963 | 130.841989 | growing / growing | materially_larger |
| qsnowxy | 300 | 4.50518201e-09 / 3.35603545e-10 | 0.00114575662 / 2.80747394e-05 | 8.09177436e-09 / 1.42563295e-09 | 0.00170830353 / 0.000199534547 | 5.67591707 | 8.56144243 | growing / growing | materially_larger |
| qsnsubxy | 1 | 3.38218342e-12 / 3.04112291e-12 | 0.000641900333 / 1.79223747e-05 | 3.38218342e-12 / 3.04112291e-12 | 0.000641900333 / 1.79223747e-05 | 1.11214953 | 35.815585 | growing / growing | comparable |
| qsnsubxy | 2 | 3.43902684e-12 / 1.66977543e-13 | 2.17744595e-05 / 3.96387376e-06 | 3.43902684e-12 / 3.04112291e-12 | 0.000641900333 / 1.79223747e-05 | 1.13084112 | 35.815585 | growing / growing | comparable |
| qsnsubxy | 5 | 3.18323146e-12 / 0 | 0.000924330665 / 0 | 3.48165941e-12 / 3.04112291e-12 | 0.000924330665 / 1.79223747e-05 | 1.14485981 | 51.5741179 | growing / growing | comparable |
| qsnsubxy | 10 | 3.32534e-12 / 3.24007488e-12 | 6.75592479e-05 / 1.16819653e-05 | 3.52429197e-12 / 3.24007488e-12 | 0.000924330665 / 1.79223747e-05 | 1.0877193 | 51.5741179 | growing / growing | comparable |
| qsnsubxy | 30 | 3.89377419e-12 / 3.6095571e-12 | 3.75793446e-05 / 1.8888449e-05 | 2.00600425e-10 / 3.6095571e-12 | 0.00153338136 / 1.8888449e-05 | 55.5748031 | 81.1809036 | growing / growing | materially_larger |
| qsnsubxy | 100 | 1.67062808e-10 / 3.35376171e-12 | 0.000531617446 / 1.1186115e-05 | 3.33955086e-10 / 3.86535248e-12 | 0.00274962938 / 1.8888449e-05 | 86.3970588 | 145.572004 | growing / growing | materially_larger |
| qsnsubxy | 300 | 3.55555585e-11 / 4.66116035e-12 | 0.00114711926 / 1.118615e-05 | 4.93875518e-09 / 1.8272317e-10 | 0.228570068 / 0.0004575112 | 27.0286203 | 499.594475 | growing / growing | materially_larger |
| qsubcxy | 1 | 4.32009983e-12 / 0 | 0.00158308241 / 0 | 4.32009983e-12 / 0 | 0.00158308241 / 0 | inf | inf | growing / growing | materially_larger |
| qsubcxy | 2 | 3.48286677e-12 / 0 | 0.0221311327 / 0 | 4.32009983e-12 / 0 | 0.0221311327 / 0 | inf | inf | growing / growing | materially_larger |
| qsubcxy | 5 | 5.96855898e-12 / 0 | 1.52325479e-05 / 0 | 1.20365939e-11 / 0 | 0.0221311327 / 0 | inf | inf | growing / growing | materially_larger |
| qsubcxy | 10 | 1.49213975e-11 / 0 | 4.61129668e-05 / 0 | 1.49213975e-11 / 0 | 0.0221311327 / 0 | inf | inf | growing / growing | materially_larger |
| qsubcxy | 30 | 2.72848411e-11 / 7.95807864e-12 | 5.70727571e-05 / 1.01230661e-05 | 3.42197382e-11 / 7.95807864e-12 | 0.0221311327 / 1.01230661e-05 | 4.3 | 2186.20845 | growing / growing | comparable |
| qsubcxy | 100 | 5.26370059e-11 / 0 | 4.84224479e-05 / 0 | 4.60642013e-09 / 1.56887836e-11 | 0.0221311327 / 1.0549157e-05 | 293.612319 | 2097.90532 | growing / growing | materially_larger |
| qsubcxy | 300 | 2.58069122e-09 / 0 | 0.000687789834 / 0 | 1.68168344e-06 / 1.33468347e-10 | 1 / 7.05146482e-05 | 12599.8671 | 14181.4506 | growing / growing | materially_larger |
| qtdrain | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qtdrain | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qtdrain | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qtdrain | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qtdrain | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qtdrain | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qtdrain | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qthrorxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qthrorxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qthrorxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qthrorxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qthrorxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qthrorxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qthrorxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qthrosxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qthrosxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qthrosxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qthrosxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qthrosxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qthrosxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| qthrosxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| radswdirfrac | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| radswdirfrac | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| radswdirfrac | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| radswdirfrac | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| radswdirfrac | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| radswdirfrac | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| radswdirfrac | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| radswvisfrac | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| radswvisfrac | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| radswvisfrac | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| radswvisfrac | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| radswvisfrac | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| radswvisfrac | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| radswvisfrac | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| rainlsm | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| rainlsm | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| rainlsm | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| rainlsm | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| rainlsm | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| rainlsm | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| rainlsm | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| rechxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| rechxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| rechxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| rechxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| rechxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| rechxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| rechxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| rs | 1 | 1.52587891e-05 / 0.000305175781 | 1.24897412e-07 / 2.44468906e-06 | 1.52587891e-05 / 0.000305175781 | 1.24897412e-07 / 2.44468906e-06 | 0.05 | 0.0510892834 | growing / growing | within |
| rs | 2 | 0.00122070312 / 0.000732421875 | 2.33184832e-06 / 9.38513301e-07 | 0.00122070312 / 0.000732421875 | 2.33184832e-06 / 2.44468906e-06 | 1.66666667 | 0.953842497 | growing / growing | comparable |
| rs | 5 | 0.0575256348 / 6.10351562e-05 | 0.000306214953 / 4.09294631e-07 | 0.128540039 / 0.000732421875 | 0.000306214953 / 2.44468906e-06 | 175.5 | 125.257219 | growing / growing | materially_larger |
| rs | 10 | 0.00134277344 / 0.000610351562 | 2.71099475e-06 / 5.70789092e-07 | 0.128540039 / 0.000732421875 | 0.00030652402 / 2.44468906e-06 | 175.5 | 125.383643 | growing / growing | materially_larger |
| rs | 30 | 0.00146484375 / 0.000122070312 | 5.62067684e-06 / 7.20935313e-07 | 0.128540039 / 0.0009765625 | 0.00030652402 / 2.44468906e-06 | 131.625 | 125.383643 | growing / growing | materially_larger |
| rs | 100 | 0.00364685059 / 0 | 2.2903233e-05 / 0 | 0.131225586 / 0.00146484375 | 0.000415313918 / 2.44468906e-06 | 89.5833333 | 169.884148 | growing / growing | materially_larger |
| rs | 300 | 0.0177001953 / 0.000366210938 | 1.43401149e-05 / 3.51061469e-07 | 0.63269043 / 0.0571289062 | 0.000497020419 / 5.22508155e-05 | 11.0747863 | 9.51220404 | growing / growing | materially_larger |
| rsshaxy | 1 | 0 / 0.0009765625 | 0 / 2.6964712e-06 | 0 / 0.0009765625 | 0 / 2.6964712e-06 | 0 | 0 | growing / growing | within |
| rsshaxy | 2 | 0.00341796875 / 0.001953125 | 3.64908644e-06 / 9.69132109e-07 | 0.00341796875 / 0.001953125 | 3.64908644e-06 / 2.6964712e-06 | 1.75 | 1.35328219 | growing / growing | comparable |
| rsshaxy | 5 | 0.236450195 / 0.000122070312 | 0.000422604612 / 2.84089214e-07 | 0.412597656 / 0.001953125 | 0.000422604612 / 2.6964712e-06 | 211.25 | 156.725061 | growing / growing | materially_larger |
| rsshaxy | 10 | 0.00390625 / 0.001953125 | 4.11844259e-06 / 5.77434551e-07 | 0.412597656 / 0.001953125 | 0.000422604612 / 2.6964712e-06 | 211.25 | 156.725061 | growing / growing | materially_larger |
| rsshaxy | 30 | 0.00390625 / 0.000396728516 | 7.70862971e-06 / 8.04048744e-07 | 0.412597656 / 0.0029296875 | 0.000422604612 / 2.6964712e-06 | 140.833333 | 156.725061 | growing / growing | materially_larger |
| rsshaxy | 100 | 0.0129699707 / 0 | 2.79070293e-05 / 0 | 0.522155762 / 0.00439453125 | 0.00104000885 / 2.6964712e-06 | 118.819444 | 385.692551 | growing / growing | materially_larger |
| rsshaxy | 300 | 0.0461425781 / 0.00268554688 | 1.27817687e-05 / 8.19459756e-07 | 1.86962891 / 0.182128906 | 0.00104407915 / 5.29753281e-05 | 10.2654155 | 19.7087812 | growing / growing | materially_larger |
| rssunxy | 1 | 0 / 0.0009765625 | 0 / 2.6964712e-06 | 0 / 0.0009765625 | 0 / 2.6964712e-06 | 0 | 0 | growing / growing | within |
| rssunxy | 2 | 0.00341796875 / 0.001953125 | 2.35217275e-06 / 1.2275675e-06 | 0.00341796875 / 0.001953125 | 2.35217275e-06 / 2.6964712e-06 | 1.75 | 0.872315178 | growing / growing | comparable |
| rssunxy | 5 | 0.116088867 / 0.000122070312 | 0.000213453089 / 2.84089214e-07 | 0.412597656 / 0.001953125 | 0.000213453089 / 2.6964712e-06 | 211.25 | 79.1601589 | growing / growing | materially_larger |
| rssunxy | 10 | 0.00390625 / 0.001953125 | 2.35445665e-06 / 5.77434551e-07 | 0.412597656 / 0.001953125 | 0.000219930443 / 2.6964712e-06 | 211.25 | 81.5623188 | growing / growing | materially_larger |
| rssunxy | 30 | 0.00390625 / 0.000305175781 | 4.17976352e-06 / 6.18499302e-07 | 0.412597656 / 0.0029296875 | 0.000219930443 / 2.6964712e-06 | 140.833333 | 81.5623188 | growing / growing | materially_larger |
| rssunxy | 100 | 0.0100708008 / 0 | 2.19213069e-05 / 0 | 0.808227539 / 0.00439453125 | 0.00177634035 / 2.6964712e-06 | 183.916667 | 658.764814 | growing / growing | materially_larger |
| rssunxy | 300 | 0.0461425781 / 0.00268554688 | 1.27817687e-05 / 8.19459756e-07 | 1.86962891 / 0.182128906 | 0.00177634035 / 5.29753281e-05 | 10.2654155 | 33.5314648 | growing / growing | materially_larger |
| rtmassxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| rtmassxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| rtmassxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| rtmassxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| rtmassxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| rtmassxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| rtmassxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| runsbxy | 1 | 7.27595761e-12 / 0 | 6.92340594e-08 / 0 | 7.27595761e-12 / 0 | 6.92340594e-08 / 0 | inf | inf | growing / bounded | materially_larger |
| runsbxy | 2 | 0 / 0 | 0 / 0 | 7.27595761e-12 / 0 | 6.92340594e-08 / 0 | inf | inf | growing / bounded | materially_larger |
| runsbxy | 5 | 1.45519152e-11 / 0 | 1.35186533e-07 / 0 | 1.45519152e-11 / 0 | 1.35186533e-07 / 0 | inf | inf | growing / bounded | materially_larger |
| runsbxy | 10 | 1.45519152e-11 / 0 | 1.38526527e-07 / 0 | 1.45519152e-11 / 0 | 1.38526527e-07 / 0 | inf | inf | growing / bounded | materially_larger |
| runsbxy | 30 | 1.67347025e-10 / 0 | 1.55645183e-06 / 0 | 2.98314262e-10 / 0 | 2.77429149e-06 / 0 | inf | inf | growing / bounded | materially_larger |
| runsbxy | 100 | 2.37196218e-09 / 0 | 2.21325725e-05 / 0 | 2.37196218e-09 / 0 | 2.21325725e-05 / 0 | inf | inf | growing / bounded | materially_larger |
| runsbxy | 300 | 3.9144652e-09 / 0 | 3.68660563e-05 / 0 | 4.31464287e-09 / 0 | 4.05837851e-05 / 0 | inf | inf | growing / bounded | materially_larger |
| runsfxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| runsfxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| runsfxy | 5 | 0 / 0 | 0 / 0 | 1.16415322e-10 / 0 | 6.65481754e-08 / 0 | inf | inf | growing / growing | materially_larger |
| runsfxy | 10 | 1.16415322e-10 / 0 | 8.33817017e-08 / 0 | 2.32830644e-10 / 0 | 1.34471419e-07 / 0 | inf | inf | growing / growing | materially_larger |
| runsfxy | 30 | 0 / 0 | 0 / 0 | 2.32830644e-10 / 0 | 1.34471419e-07 / 0 | inf | inf | growing / growing | materially_larger |
| runsfxy | 100 | 1.16415322e-10 / 0 | 6.57248039e-08 / 0 | 3.49245965e-10 / 0 | 2.64786261e-07 / 0 | inf | inf | growing / growing | materially_larger |
| runsfxy | 300 | 5.29456884e-07 / 0 | 0.000410503696 / 0 | 1.21560879e-05 / 2.42573442e-05 | 1 / 0.0426113564 | 0.501130207 | 23.4679223 | growing / growing | within |
| sagxy | 1 | 7.62939453e-06 / 0 | 1.84326905e-07 / 0 | 7.62939453e-06 / 0 | 1.84326905e-07 / 0 | inf | inf | growing / growing | materially_larger |
| sagxy | 2 | 3.05175781e-05 / 0 | 2.68738798e-07 / 0 | 3.05175781e-05 / 0 | 2.68738798e-07 / 0 | inf | inf | growing / growing | materially_larger |
| sagxy | 5 | 3.05175781e-05 / 0 | 4.68857214e-07 / 0 | 3.05175781e-05 / 0 | 4.68857214e-07 / 0 | inf | inf | growing / growing | materially_larger |
| sagxy | 10 | 3.05175781e-05 / 0 | 4.71887592e-07 / 0 | 3.05175781e-05 / 0 | 4.71887592e-07 / 0 | inf | inf | growing / growing | materially_larger |
| sagxy | 30 | 3.81469727e-05 / 3.81469727e-06 | 6.60427389e-07 / 9.97761622e-08 | 4.57763672e-05 / 3.81469727e-06 | 7.03175046e-07 / 9.97761622e-08 | 12 | 7.04752549 | growing / growing | materially_larger |
| sagxy | 100 | 0.000152587891 / 3.81469727e-06 | 2.55953867e-06 / 6.62644898e-08 | 0.000164031982 / 1.14440918e-05 | 2.89200759e-06 / 3.11606824e-07 | 14.3333333 | 9.28095076 | growing / growing | materially_larger |
| sagxy | 300 | 0.000461578369 / 0.00048828125 | 1.47070361e-05 / 1.41681973e-05 | 1.05268097 / 0.000492095947 | 0.0269910383 / 1.50728335e-05 | 2139.17829 | 1790.70765 | growing / growing | materially_larger |
| savxy | 1 | 1.52587891e-05 / 0 | 8.10940298e-08 / 0 | 1.52587891e-05 / 0 | 8.10940298e-08 / 0 | inf | inf | growing / growing | materially_larger |
| savxy | 2 | 6.10351562e-05 / 0 | 1.72610152e-07 / 0 | 6.10351562e-05 / 0 | 1.72610152e-07 / 0 | inf | inf | growing / growing | materially_larger |
| savxy | 5 | 6.10351562e-05 / 0 | 1.73107716e-07 / 0 | 6.10351562e-05 / 0 | 1.74185576e-07 / 0 | inf | inf | growing / growing | materially_larger |
| savxy | 10 | 6.10351562e-05 / 0 | 1.71213395e-07 / 0 | 6.10351562e-05 / 0 | 1.76712352e-07 / 0 | inf | inf | growing / growing | materially_larger |
| savxy | 30 | 3.05175781e-05 / 0 | 2.03098223e-07 / 0 | 6.10351562e-05 / 0 | 2.71640489e-07 / 0 | inf | inf | growing / growing | materially_larger |
| savxy | 100 | 6.10351562e-05 / 0 | 2.08623733e-07 / 0 | 9.15527344e-05 / 1.52587891e-05 | 4.90793812e-07 / 1.12547948e-07 | 6 | 4.36075308 | growing / growing | materially_larger |
| savxy | 300 | 0.00193786621 / 0.000137329102 | 1.05439447e-05 / 8.60759605e-07 | 2.67179871 / 0.000213623047 | 0.0156855006 / 1.50774269e-06 | 12507.0714 | 10403.3007 | growing / growing | materially_larger |
| sfcrunoff | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| sfcrunoff | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| sfcrunoff | 5 | 1.16415322e-10 / 0 | 6.65481754e-08 / 0 | 1.16415322e-10 / 0 | 6.65481754e-08 / 0 | inf | inf | growing / growing | materially_larger |
| sfcrunoff | 10 | 2.32830644e-10 / 0 | 1.34471419e-07 / 0 | 2.32830644e-10 / 0 | 1.34471419e-07 / 0 | inf | inf | growing / growing | materially_larger |
| sfcrunoff | 30 | 2.32830644e-10 / 0 | 1.34471419e-07 / 0 | 2.32830644e-10 / 0 | 1.34471419e-07 / 0 | inf | inf | growing / growing | materially_larger |
| sfcrunoff | 100 | 9.31322575e-10 / 0 | 1.46067519e-07 / 0 | 9.31322575e-10 / 0 | 2.00665849e-07 / 0 | inf | inf | growing / growing | materially_larger |
| sfcrunoff | 300 | 2.42702663e-05 / 2.43000686e-05 | 0.000638908832 / 0.000440731064 | 2.42702663e-05 / 2.43000686e-05 | 0.300350952 / 0.00226195072 | 0.99877357 | 132.784039 | growing / growing | within |
| sh2o | 1 | 0 / 1.63912773e-07 | 0 / 1.22403216e-06 | 0 / 1.63912773e-07 | 0 / 1.22403216e-06 | 0 | 0 | bounded / bounded | within |
| sh2o | 2 | 0 / 1.63912773e-07 | 0 / 1.22384177e-06 | 0 / 1.63912773e-07 | 0 / 1.22403216e-06 | 0 | 0 | bounded / bounded | within |
| sh2o | 5 | 0 / 1.49011612e-07 | 0 / 1.11227603e-06 | 0 / 1.78813934e-07 | 0 / 1.33489249e-06 | 0 | 0 | bounded / bounded | within |
| sh2o | 10 | 0 / 0 | 0 / 0 | 0 / 1.78813934e-07 | 0 / 1.33489249e-06 | 0 | 0 | bounded / bounded | within |
| sh2o | 30 | 6.70552254e-07 / 0 | 4.39819885e-06 / 0 | 6.70552254e-07 / 1.78813934e-07 | 4.39819885e-06 / 1.33489249e-06 | 3.75 | 3.29479632 | bounded / bounded | comparable |
| sh2o | 100 | 6.55651093e-07 / 0 | 4.26188137e-06 / 0 | 2.65240669e-06 / 1.78813934e-07 | 1.73911531e-05 / 1.33489249e-06 | 14.8333333 | 13.0281302 | bounded / bounded | materially_larger |
| sh2o | 300 | 6.70552254e-07 / 2.5331974e-07 | 4.93368254e-06 / 1.54395691e-06 | 2.65240669e-06 / 2.5331974e-07 | 1.73911531e-05 / 1.54395691e-06 | 10.4705882 | 11.2640146 | bounded / bounded | materially_larger |
| shbxy | 1 | 2.57492065e-05 / 0.000111818314 | 0.000527682618 / 5.52770798e-05 | 2.57492065e-05 / 0.000111818314 | 0.000527682618 / 5.52770798e-05 | 0.230277186 | 9.54613775 | growing / bounded | within |
| shbxy | 2 | 5.81741333e-05 / 0.00010061264 | 0.000295833992 / 3.01110385e-05 | 5.81741333e-05 / 0.000111818314 | 0.000527682618 / 5.52770798e-05 | 0.520255864 | 9.54613775 | growing / bounded | within |
| shbxy | 5 | 5.10215759e-05 / 9.3460083e-05 | 0.00590986307 / 1.87368048e-05 | 9.3460083e-05 / 0.000111818314 | 0.00590986307 / 5.52770798e-05 | 0.835820896 | 106.913446 | growing / bounded | within |
| shbxy | 10 | 0.00021648407 / 9.10758972e-05 | 0.000543773686 / 1.47879539e-05 | 0.00021648407 / 0.000111818314 | 0.00590986307 / 5.52770798e-05 | 1.93603412 | 106.913446 | growing / bounded | comparable |
| shbxy | 30 | 0.000180244446 / 0.000188827515 | 0.000506926444 / 2.4698137e-05 | 0.000915527344 / 0.000188827515 | 0.00590986307 / 0.000246568779 | 4.84848485 | 23.968416 | growing / bounded | comparable |
| shbxy | 100 | 0.000325620174 / 0.000113725662 | 0.00412449787 / 3.39296487e-05 | 0.00515043736 / 0.000215530396 | 0.11753305 / 0.000953336778 | 23.8965708 | 123.285971 | growing / bounded | materially_larger |
| shbxy | 300 | 0.000642776489 / 6.86645508e-05 | 0.00149425228 / 1.0186149e-05 | 0.417667389 / 0.000264883041 | 11.2830019 / 0.00384901097 | 1576.79928 | 2931.40289 | growing / bounded | materially_larger |
| shcxy | 1 | 0.00431060791 / 0.00384521484 | 6.7146977e-05 / 3.59172671e-05 | 0.00431060791 / 0.00384521484 | 6.7146977e-05 / 3.59172671e-05 | 1.12103175 | 1.86949015 | growing / growing | comparable |
| shcxy | 2 | 0.00790405273 / 0.00390625 | 5.85831218e-05 / 3.40392828e-05 | 0.00790405273 / 0.00390625 | 6.7146977e-05 / 3.59172671e-05 | 2.0234375 | 1.86949015 | growing / growing | comparable |
| shcxy | 5 | 0.293228149 / 0.00406646729 | 0.00353501565 / 4.43583539e-05 | 0.299407959 / 0.00406646729 | 0.00353501565 / 4.9655065e-05 | 73.6285178 | 71.1914414 | growing / growing | materially_larger |
| shcxy | 10 | 0.00854492188 / 0.00426483154 | 0.000107607991 / 5.34553684e-05 | 0.299407959 / 0.00427246094 | 0.00353501565 / 5.36001036e-05 | 70.0785714 | 65.951657 | growing / growing | materially_larger |
| shcxy | 30 | 0.00431060791 / 0.00421142578 | 5.866959e-05 / 4.66775045e-05 | 0.614562988 / 0.00847625732 | 0.00713364379 / 0.000107840981 | 72.5040504 | 66.1496561 | growing / growing | materially_larger |
| shcxy | 100 | 0.294197083 / 2.28881836e-05 | 0.00380356816 / 2.87311354e-07 | 0.642410278 / 0.00847625732 | 0.00713364379 / 0.000107840981 | 75.7893789 | 66.1496561 | growing / growing | materially_larger |
| shcxy | 300 | 0.00792694092 / 7.62939453e-06 | 8.88683687e-05 / 1.07811597e-07 | 1.76599121 / 0.303459167 | 0.0147108405 / 0.00404149259 | 5.81953488 | 3.63995235 | growing / growing | materially_larger |
| shgxy | 1 | 0.000208675861 / 0.000116825104 | 0.00326650852 / 0.00014367546 | 0.000208675861 / 0.000116825104 | 0.00326650852 / 0.00014367546 | 1.78622449 | 22.7353267 | growing / growing | comparable |
| shgxy | 2 | 0.000156402588 / 7.66515732e-05 | 0.000990059342 / 5.42222156e-05 | 0.000208675861 / 0.000116825104 | 0.00326650852 / 0.00014367546 | 1.78622449 | 22.7353267 | growing / growing | comparable |
| shgxy | 5 | 0.0158147812 / 0.000142782927 | 0.00400455488 / 0.000448936033 | 0.0158147812 / 0.0001475811 | 0.0580815178 / 0.000448936033 | 107.159935 | 129.375932 | growing / growing | materially_larger |
| shgxy | 10 | 0.000235557556 / 8.20159912e-05 | 0.0104199901 / 6.38150458e-05 | 0.0158147812 / 0.0001475811 | 0.0580815178 / 0.000448936033 | 107.159935 | 129.375932 | growing / growing | materially_larger |
| shgxy | 30 | 0.000245094299 / 0.000125169754 | 0.00181096902 / 3.98403533e-05 | 0.0193448067 / 0.000221252441 | 0.0909094156 / 0.000579567883 | 87.4331897 | 156.857235 | growing / growing | materially_larger |
| shgxy | 100 | 0.0143005848 / 5.00679016e-06 | 0.00731281062 / 6.53772407e-06 | 0.112110972 / 0.000221252441 | 0.0909094156 / 0.00330808028 | 506.710668 | 27.4810186 | growing / growing | materially_larger |
| shgxy | 300 | 0.000381469727 / 2.76565552e-05 | 0.00159466881 / 1.60631403e-05 | 0.20987165 / 0.0133239627 | 0.199998727 / 0.0365236022 | 15.7514438 | 5.47587627 | growing / growing | materially_larger |
| smcwtdxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smcwtdxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smcwtdxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smcwtdxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smcwtdxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smcwtdxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smcwtdxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smois | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / bounded | both_exact |
| smois | 2 | 0 / 2.98023224e-08 | 0 / 1.10361913e-07 | 0 / 2.98023224e-08 | 0 / 1.10361913e-07 | 0 | 0 | growing / bounded | within |
| smois | 5 | 0 / 2.98023224e-08 | 0 / 1.10336378e-07 | 0 / 2.98023224e-08 | 0 / 1.10361913e-07 | 0 | 0 | growing / bounded | within |
| smois | 10 | 0 / 1.1920929e-07 | 0 / 4.41175822e-07 | 0 / 1.1920929e-07 | 0 / 4.41243566e-07 | 0 | 0 | growing / bounded | within |
| smois | 30 | 1.78813934e-07 / 5.96046448e-08 | 5.76861619e-07 / 2.20252262e-07 | 1.78813934e-07 / 1.1920929e-07 | 5.76861619e-07 / 4.41243566e-07 | 1.5 | 1.30735418 | growing / bounded | comparable |
| smois | 100 | 5.36441803e-07 / 2.08616257e-07 | 1.63471378e-06 / 7.66922669e-07 | 5.96046448e-07 / 2.38418579e-07 | 1.92315089e-06 / 8.78454412e-07 | 2.5 | 2.18924382 | growing / bounded | comparable |
| smois | 300 | 8.94069672e-07 / 5.96046448e-08 | 2.88618503e-06 / 2.16017527e-07 | 1.13248825e-06 / 2.38418579e-07 | 3.65483015e-06 / 8.78454412e-07 | 4.75 | 4.16052341 | growing / bounded | comparable |
| smoiseq | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smoiseq | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smoiseq | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smoiseq | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smoiseq | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smoiseq | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smoiseq | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smstav | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smstav | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smstav | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smstav | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smstav | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smstav | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smstav | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smstot | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smstot | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smstot | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smstot | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smstot | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smstot | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| smstot | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| sneqvoxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| sneqvoxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| sneqvoxy | 5 | 9.31322575e-10 / 0 | 7.04847454e-08 / 0 | 9.31322575e-10 / 0 | 7.05938296e-08 / 0 | inf | inf | growing / growing | materially_larger |
| sneqvoxy | 10 | 3.7252903e-09 / 1.86264515e-09 | 2.10374285e-07 / 1.17215526e-07 | 3.7252903e-09 / 1.86264515e-09 | 2.10374285e-07 / 1.17775559e-07 | 2 | 1.78623041 | growing / growing | comparable |
| sneqvoxy | 30 | 1.11758709e-08 / 1.49011612e-08 | 1.83859547e-07 / 2.40941692e-07 | 1.11758709e-08 / 1.49011612e-08 | 7.0350459e-07 / 2.41270036e-07 | 0.75 | 2.91583904 | growing / growing | within |
| sneqvoxy | 100 | 1.90734863e-06 / 1.49011612e-08 | 6.70347933e-07 / 6.45886892e-08 | 1.90734863e-06 / 2.98023224e-08 | 1.01072032e-06 / 2.41270036e-07 | 64 | 4.18916638 | growing / growing | materially_larger |
| sneqvoxy | 300 | 3.61204147e-05 / 3.63588333e-05 | 5.00759816e-05 / 5.21642164e-05 | 3.61204147e-05 / 3.63588333e-05 | 5.08775111e-05 / 5.54914648e-05 | 0.993442623 | 0.916852913 | growing / growing | within |
| snicexy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / bounded | both_exact |
| snicexy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / bounded | both_exact |
| snicexy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / bounded | both_exact |
| snicexy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / bounded | both_exact |
| snicexy | 30 | 9.53674316e-06 / 0 | 1.26212731e-06 / 0 | 9.53674316e-06 / 0 | 1.26212731e-06 / 0 | inf | inf | growing / bounded | materially_larger |
| snicexy | 100 | 1.28746033e-05 / 0 | 1.79092491e-06 / 0 | 1.28746033e-05 / 0 | 1.79092491e-06 / 0 | inf | inf | growing / bounded | materially_larger |
| snicexy | 300 | 0.000231266022 / 0 | 3.82914709e-05 / 0 | 0.000249862671 / 0 | 4.01029881e-05 / 0 | inf | inf | growing / bounded | materially_larger |
| snliqxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / bounded | both_exact |
| snliqxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / bounded | both_exact |
| snliqxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / bounded | both_exact |
| snliqxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / bounded | both_exact |
| snliqxy | 30 | 9.53674316e-06 / 0 | 0.00117419128 / 0 | 9.53674316e-06 / 0 | 0.0029154519 / 0 | inf | inf | growing / bounded | materially_larger |
| snliqxy | 100 | 1.09672546e-05 / 0 | 2.00666212e-05 / 0 | 1.09672546e-05 / 0 | 0.0029154519 / 0 | inf | inf | growing / bounded | materially_larger |
| snliqxy | 300 | 0.000242590904 / 0 | 0.000196930268 / 0 | 0.000277876854 / 0 | 0.00780351779 / 0 | inf | inf | growing / bounded | materially_larger |
| snow | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| snow | 2 | 9.31322575e-10 / 0 | 6.84822733e-08 / 0 | 9.31322575e-10 / 0 | 6.84822733e-08 / 0 | inf | inf | growing / growing | materially_larger |
| snow | 5 | 9.31322575e-10 / 0 | 7.03811986e-08 / 0 | 9.31322575e-10 / 0 | 7.05938296e-08 / 0 | inf | inf | growing / growing | materially_larger |
| snow | 10 | 3.7252903e-09 / 1.86264515e-09 | 2.10091037e-07 / 1.17037308e-07 | 3.7252903e-09 / 1.86264515e-09 | 2.10374285e-07 / 1.17775559e-07 | 2 | 1.78623041 | growing / growing | comparable |
| snow | 30 | 1.11758709e-08 / 1.49011612e-08 | 1.83518318e-07 / 2.40628903e-07 | 1.11758709e-08 / 1.49011612e-08 | 7.0350459e-07 / 2.41270036e-07 | 0.75 | 2.91583904 | growing / growing | within |
| snow | 100 | 1.90734863e-06 / 1.49011612e-08 | 6.69374998e-07 / 6.44920215e-08 | 1.90734863e-06 / 2.98023224e-08 | 1.01072032e-06 / 2.41270036e-07 | 64 | 4.18916638 | growing / growing | materially_larger |
| snow | 300 | 3.61204147e-05 / 3.63588333e-05 | 5.00353096e-05 / 5.21124597e-05 | 3.61204147e-05 / 3.63588333e-05 | 5.07796095e-05 / 5.5233796e-05 | 0.993442623 | 0.919357587 | growing / growing | within |
| snowc | 1 | 2.98023224e-08 / 0 | 6.67848714e-08 / 0 | 2.98023224e-08 / 0 | 6.67848714e-08 / 0 | inf | inf | growing / growing | materially_larger |
| snowc | 2 | 8.94069672e-08 / 0 | 2.00356809e-07 / 0 | 8.94069672e-08 / 0 | 2.00356809e-07 / 0 | inf | inf | growing / growing | materially_larger |
| snowc | 5 | 8.94069672e-08 / 0 | 2.9086507e-07 / 0 | 8.94069672e-08 / 0 | 2.91460343e-07 / 0 | inf | inf | growing / growing | materially_larger |
| snowc | 10 | 5.96046448e-08 / 4.65661287e-10 | 8.38334347e-07 / 8.72146239e-08 | 8.94069672e-08 / 9.31322575e-10 | 8.38334347e-07 / 1.75062918e-07 | 96 | 4.78876028 | growing / growing | materially_larger |
| snowc | 30 | 6.55651093e-07 / 3.7252903e-09 | 1.43692998e-06 / 1.56190599e-07 | 6.55651093e-07 / 3.7252903e-09 | 1.43692998e-06 / 3.04880806e-07 | 176 | 4.71308769 | growing / growing | materially_larger |
| snowc | 100 | 5.96046448e-07 / 0 | 2.42529646e-06 / 0 | 6.85453415e-07 / 3.7252903e-08 | 2.9420744e-06 / 5.80548019e-07 | 18.4 | 5.06775376 | growing / growing | materially_larger |
| snowc | 300 | 1.71661377e-05 / 1.78813934e-05 | 4.29422574e-05 / 4.77204536e-05 | 1.93119049e-05 / 1.79409981e-05 | 4.99258778e-05 / 5.14251231e-05 | 1.07641196 | 0.970846054 | growing / growing | comparable |
| snowenergy | 1 | 0.000526428223 / 0 | 5.02913949e-06 / 0 | 0.000526428223 / 0 | 5.02913949e-06 / 0 | inf | inf | bounded / bounded | materially_larger |
| snowenergy | 2 | 0.000534057617 / 0 | 5.28571957e-06 / 0 | 0.000534057617 / 0 | 5.28571957e-06 / 0 | inf | inf | bounded / bounded | materially_larger |
| snowenergy | 5 | 0.000526428223 / 0 | 5.7798786e-06 / 0 | 0.000534057617 / 0 | 5.7798786e-06 / 0 | inf | inf | bounded / bounded | materially_larger |
| snowenergy | 10 | 0.00122070312 / 0 | 1.33456663e-05 / 0 | 0.00122070312 / 0 | 1.33456663e-05 / 0 | inf | inf | bounded / bounded | materially_larger |
| snowenergy | 30 | 0.00122070312 / 0 | 1.59746679e-05 / 0 | 0.00317382812 / 0 | 8.74568024e-05 / 0 | inf | inf | bounded / bounded | materially_larger |
| snowenergy | 100 | 0.00634765625 / 0 | 3.81805925e-05 / 0 | 0.00659179688 / 0 | 8.74568024e-05 / 0 | inf | inf | bounded / bounded | materially_larger |
| snowenergy | 300 | 0.009765625 / 0 | 3.66886208e-06 / 0 | 0.0102539062 / 0 | 0.0206888176 / 0 | inf | inf | bounded / bounded | materially_larger |
| snowh | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / growing | both_exact |
| snowh | 2 | 1.45519152e-11 / 0 | 8.6124922e-08 / 0 | 1.45519152e-11 / 0 | 8.6124922e-08 / 0 | inf | inf | growing / growing | materially_larger |
| snowh | 5 | 1.45519152e-11 / 0 | 8.58181404e-08 / 0 | 1.45519152e-11 / 0 | 8.6124922e-08 / 0 | inf | inf | growing / growing | materially_larger |
| snowh | 10 | 5.82076609e-11 / 1.45519152e-11 | 2.45802734e-07 / 1.04402715e-07 | 5.82076609e-11 / 1.45519152e-11 | 2.46070682e-07 / 1.05008275e-07 | 4 | 2.34334562 | growing / growing | comparable |
| snowh | 30 | 3.7252903e-08 / 5.82076609e-11 | 6.13958268e-07 / 1.02438581e-07 | 3.7252903e-08 / 5.82076609e-11 | 6.82348449e-07 / 1.16697362e-07 | 640 | 5.84716259 | growing / growing | materially_larger |
| snowh | 100 | 3.7252903e-08 / 0 | 1.28509267e-06 / 0 | 3.7252903e-08 / 1.16415322e-10 | 1.35748704e-06 / 1.16697362e-07 | 320 | 11.6325426 | growing / growing | materially_larger |
| snowh | 300 | 9.46223736e-07 / 3.80445272e-07 | 4.94004215e-05 / 5.24743688e-05 | 1.08778477e-06 / 3.80445272e-07 | 5.03748976e-05 / 5.54233473e-05 | 2.85924113 | 0.908911137 | growing / growing | comparable |
| snowlsm | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| snowlsm | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| snowlsm | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| snowlsm | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| snowlsm | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| snowlsm | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| snowlsm | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| soilenergy | 1 | 0 / 0.0078125 | 0 / 1.46647725e-06 | 0 / 0.0078125 | 0 / 1.46647725e-06 | 0 | 0 | bounded / bounded | within |
| soilenergy | 2 | 0 / 0.0078125 | 0 / 1.46791577e-06 | 0 / 0.0078125 | 0 / 1.46791577e-06 | 0 | 0 | bounded / bounded | within |
| soilenergy | 5 | 0 / 0.005859375 | 0 / 1.47099312e-06 | 0 / 0.0078125 | 0 / 1.47099312e-06 | 0 | 0 | bounded / bounded | within |
| soilenergy | 10 | 0 / 0.0078125 | 0 / 1.4766501e-06 | 0 / 0.0078125 | 0 / 1.59718561e-06 | 0 | 0 | bounded / bounded | within |
| soilenergy | 30 | 0.0234375 / 0.005859375 | 3.8301623e-06 / 1.49607262e-06 | 0.0234375 / 0.0078125 | 3.8301623e-06 / 1.60355802e-06 | 3 | 2.38853989 | bounded / bounded | comparable |
| soilenergy | 100 | 0.015625 / 0.005859375 | 1.91994302e-06 / 1.54777398e-06 | 0.0815429688 / 0.0078125 | 1.33271055e-05 / 1.67235675e-06 | 10.4375 | 7.96905653 | bounded / bounded | materially_larger |
| soilenergy | 300 | 0.0390625 / 0 | 2.1958135e-06 / 0 | 0.0815429688 / 0.0122070312 | 1.33271055e-05 / 3.46389732e-06 | 6.68 | 3.84743087 | bounded / bounded | materially_larger |
| stblcpxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| stblcpxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| stblcpxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| stblcpxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| stblcpxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| stblcpxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| stblcpxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| stmassxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| stmassxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| stmassxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| stmassxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| stmassxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| stmassxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| stmassxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| t2mbxy | 1 | 3.05175781e-05 / 3.05175781e-05 | 1.14132868e-07 / 1.05215135e-07 | 3.05175781e-05 / 3.05175781e-05 | 1.14132868e-07 / 1.05215135e-07 | 1 | 1.08475712 | growing / bounded | within |
| t2mbxy | 2 | 3.05175781e-05 / 3.05175781e-05 | 1.14128843e-07 / 1.05097292e-07 | 3.05175781e-05 / 3.05175781e-05 | 1.14132868e-07 / 1.05215135e-07 | 1 | 1.08475712 | growing / bounded | within |
| t2mbxy | 5 | 3.05175781e-05 / 3.05175781e-05 | 1.15086029e-07 / 1.05013337e-07 | 3.05175781e-05 / 3.05175781e-05 | 1.15086029e-07 / 1.05215135e-07 | 1 | 1.09381629 | growing / bounded | within |
| t2mbxy | 10 | 3.05175781e-05 / 3.05175781e-05 | 1.15056037e-07 / 1.04839188e-07 | 6.10351562e-05 / 3.05175781e-05 | 2.23611396e-07 / 1.11975638e-07 | 2 | 1.9969647 | growing / bounded | comparable |
| t2mbxy | 30 | 3.05175781e-05 / 0 | 1.149575e-07 / 0 | 6.10351562e-05 / 3.05175781e-05 | 2.23611396e-07 / 1.12817068e-07 | 2 | 1.98207061 | growing / bounded | comparable |
| t2mbxy | 100 | 3.05175781e-05 / 3.05175781e-05 | 1.15087301e-07 / 1.12075722e-07 | 0.000183105469 / 3.05175781e-05 | 6.28364302e-07 / 1.1337533e-07 | 6 | 5.54233714 | growing / bounded | materially_larger |
| t2mbxy | 300 | 3.05175781e-05 / 0 | 1.15116885e-07 / 0 | 0.0029296875 / 3.05175781e-05 | 1.08345602e-05 / 1.1337533e-07 | 96 | 95.5636489 | growing / bounded | materially_larger |
| t2mvxy | 1 | 0.000183105469 / 3.05175781e-05 | 6.27553555e-07 / 1.11904564e-07 | 0.000183105469 / 3.05175781e-05 | 6.27553555e-07 / 1.11904564e-07 | 6 | 5.60793529 | bounded / growing | materially_larger |
| t2mvxy | 2 | 0.000152587891 / 6.10351562e-05 | 5.27297228e-07 / 2.23355478e-07 | 0.000183105469 / 6.10351562e-05 | 6.27553555e-07 / 2.23355478e-07 | 3 | 2.80966269 | bounded / growing | comparable |
| t2mvxy | 5 | 0.00225830078 / 9.15527344e-05 | 8.22768906e-06 / 3.13999117e-07 | 0.00247192383 / 9.15527344e-05 | 9.00696739e-06 / 3.14376797e-07 | 27 | 28.6502295 | bounded / growing | materially_larger |
| t2mvxy | 10 | 0.000213623047 / 9.15527344e-05 | 7.78501092e-07 / 3.13421557e-07 | 0.00247192383 / 0.000152587891 | 9.00696739e-06 / 5.22767519e-07 | 16.2 | 17.2293937 | bounded / growing | materially_larger |
| t2mvxy | 30 | 0.000152587891 / 9.15527344e-05 | 5.56487177e-07 / 3.38540615e-07 | 0.00247192383 / 0.000152587891 | 9.08942887e-06 / 5.56443082e-07 | 16.2 | 16.3348762 | bounded / growing | materially_larger |
| t2mvxy | 100 | 0.00216674805 / 6.10351562e-05 | 7.92249789e-06 / 2.23661584e-07 | 0.0263671875 / 0.000152587891 | 9.02627869e-05 / 5.62916755e-07 | 172.8 | 160.348375 | bounded / growing | materially_larger |
| t2mvxy | 300 | 0.000152587891 / 3.05175781e-05 | 5.64800588e-07 / 1.11255347e-07 | 0.0282592773 / 0.00201416016 | 0.000104478223 / 7.37004187e-06 | 14.030303 | 14.1760691 | bounded / growing | materially_larger |
| tahxy | 1 | 9.15527344e-05 / 3.05175781e-05 | 3.1172465e-07 / 1.11168215e-07 | 9.15527344e-05 / 3.05175781e-05 | 3.1172465e-07 / 1.11168215e-07 | 3 | 2.80408075 | growing / growing | comparable |
| tahxy | 2 | 6.10351562e-05 / 0 | 2.09504507e-07 / 0 | 9.15527344e-05 / 3.05175781e-05 | 3.1172465e-07 / 1.11168215e-07 | 3 | 2.80408075 | growing / growing | comparable |
| tahxy | 5 | 0.00622558594 / 3.05175781e-05 | 2.25700942e-05 / 1.04057807e-07 | 0.00650024414 / 3.05175781e-05 | 2.35682848e-05 / 1.11168215e-07 | 213 | 212.005607 | growing / growing | materially_larger |
| tahxy | 10 | 6.10351562e-05 / 3.05175781e-05 | 2.24966893e-07 / 1.0373996e-07 | 0.00650024414 / 6.10351562e-05 | 2.35682848e-05 / 2.07743385e-07 | 106.5 | 113.449026 | growing / growing | materially_larger |
| tahxy | 30 | 6.10351562e-05 / 3.05175781e-05 | 2.24959277e-07 / 1.12160271e-07 | 0.00650024414 / 6.10351562e-05 | 2.35682848e-05 / 2.21760591e-07 | 106.5 | 106.278057 | growing / growing | materially_larger |
| tahxy | 100 | 0.00598144531 / 3.05175781e-05 | 2.17620511e-05 / 1.11252563e-07 | 0.0513305664 / 6.10351562e-05 | 0.000174372761 / 2.23850511e-07 | 841 | 778.96968 | growing / growing | materially_larger |
| tahxy | 300 | 9.15527344e-05 / 3.05175781e-05 | 3.32578012e-07 / 1.10748386e-07 | 0.0555419922 / 0.00592041016 | 0.000203766888 / 2.15554478e-05 | 9.3814433 | 9.45315034 | growing / growing | materially_larger |
| taussxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| taussxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| taussxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| taussxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| taussxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| taussxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| taussxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| tgbxy | 1 | 3.05175781e-05 / 3.05175781e-05 | 1.13973986e-07 / 1.12554067e-07 | 3.05175781e-05 / 3.05175781e-05 | 1.13973986e-07 / 1.12554067e-07 | 1 | 1.01261544 | growing / bounded | within |
| tgbxy | 2 | 3.05175781e-05 / 3.05175781e-05 | 1.14063493e-07 / 1.1252338e-07 | 3.05175781e-05 / 3.05175781e-05 | 1.14063493e-07 / 1.12554067e-07 | 1 | 1.01341067 | growing / bounded | within |
| tgbxy | 5 | 3.05175781e-05 / 3.05175781e-05 | 1.13880067e-07 / 1.12460171e-07 | 3.05175781e-05 / 3.05175781e-05 | 1.1451157e-07 / 1.12554067e-07 | 1 | 1.01739167 | growing / bounded | within |
| tgbxy | 10 | 3.05175781e-05 / 3.05175781e-05 | 1.14305924e-07 / 1.12405953e-07 | 9.15527344e-05 / 3.05175781e-05 | 3.37295203e-07 / 1.12554067e-07 | 3 | 2.99673937 | growing / bounded | comparable |
| tgbxy | 30 | 3.05175781e-05 / 3.05175781e-05 | 1.14380997e-07 / 1.12726914e-07 | 9.15527344e-05 / 3.05175781e-05 | 3.37295203e-07 / 1.12726914e-07 | 3 | 2.99214439 | growing / bounded | comparable |
| tgbxy | 100 | 3.05175781e-05 / 3.05175781e-05 | 1.14511111e-07 / 1.12226833e-07 | 0.000762939453 / 3.05175781e-05 | 2.61993732e-06 / 1.12818099e-07 | 25 | 23.2226686 | growing / bounded | materially_larger |
| tgbxy | 300 | 6.10351562e-05 / 0 | 2.28645823e-07 / 0 | 0.0354919434 / 3.05175781e-05 | 0.00013050128 / 1.12818099e-07 | 1163 | 1156.74064 | growing / bounded | materially_larger |
| tgvxy | 1 | 3.05175781e-05 / 3.05175781e-05 | 1.13973986e-07 / 1.11735339e-07 | 3.05175781e-05 / 3.05175781e-05 | 1.13973986e-07 / 1.11735339e-07 | 1 | 1.02003526 | bounded / growing | within |
| tgvxy | 2 | 3.05175781e-05 / 3.05175781e-05 | 1.14063493e-07 / 1.1167194e-07 | 3.05175781e-05 / 3.05175781e-05 | 1.14063493e-07 / 1.11735339e-07 | 1 | 1.02083632 | bounded / growing | within |
| tgvxy | 5 | 0.00183105469 / 3.05175781e-05 | 6.68516079e-06 / 1.1154201e-07 | 0.00186157227 / 3.05175781e-05 | 6.79743975e-06 / 1.11735339e-07 | 61 | 60.8351825 | bounded / growing | materially_larger |
| tgvxy | 10 | 3.05175781e-05 / 3.05175781e-05 | 1.14305924e-07 / 1.1141885e-07 | 0.00186157227 / 3.05175781e-05 | 6.79743975e-06 / 1.11735339e-07 | 61 | 60.8351825 | bounded / growing | materially_larger |
| tgvxy | 30 | 3.05175781e-05 / 3.05175781e-05 | 1.14380997e-07 / 1.04081981e-07 | 0.00186157227 / 3.05175781e-05 | 6.79743975e-06 / 1.11777754e-07 | 61 | 60.8120984 | bounded / growing | materially_larger |
| tgvxy | 100 | 0.00170898438 / 3.05175781e-05 | 6.23161881e-06 / 1.11349374e-07 | 0.0184631348 / 3.05175781e-05 | 6.25842042e-05 / 1.11886547e-07 | 605 | 559.354148 | bounded / growing | materially_larger |
| tgvxy | 300 | 6.10351562e-05 / 3.05175781e-05 | 2.28645823e-07 / 1.10961412e-07 | 0.0193786621 / 0.00170898438 | 6.55730933e-05 / 6.2196162e-06 | 11.3392857 | 10.5429485 | bounded / growing | materially_larger |
| tgxy | 1 | 3.05175781e-05 / 3.05175781e-05 | 1.13973986e-07 / 1.11816674e-07 | 3.05175781e-05 / 3.05175781e-05 | 1.13973986e-07 / 1.11816674e-07 | 1 | 1.01929329 | bounded / growing | within |
| tgxy | 2 | 3.05175781e-05 / 3.05175781e-05 | 1.14063493e-07 / 1.11756505e-07 | 3.05175781e-05 / 3.05175781e-05 | 1.14063493e-07 / 1.11816674e-07 | 1 | 1.02009377 | bounded / growing | within |
| tgxy | 5 | 0.00164794922 / 6.10351562e-05 | 6.02208768e-06 / 2.23266315e-07 | 0.0016784668 / 6.10351562e-05 | 6.1344096e-06 / 2.23266315e-07 | 27.5 | 27.4757507 | bounded / growing | materially_larger |
| tgxy | 10 | 6.10351562e-05 / 3.05175781e-05 | 2.23008948e-07 / 1.11516784e-07 | 0.0016784668 / 6.10351562e-05 | 6.1344096e-06 / 2.23266315e-07 | 27.5 | 27.4757507 | bounded / growing | materially_larger |
| tgxy | 30 | 3.05175781e-05 / 3.05175781e-05 | 1.14380997e-07 / 1.04209773e-07 | 0.0016784668 / 6.10351562e-05 | 6.1344096e-06 / 2.23266315e-07 | 27.5 | 27.4757507 | bounded / growing | materially_larger |
| tgxy | 100 | 0.00152587891 / 3.05175781e-05 | 5.56873924e-06 / 1.11436506e-07 | 0.0166320801 / 6.10351562e-05 | 5.64476997e-05 / 2.2393267e-07 | 272.5 | 252.074428 | bounded / growing | materially_larger |
| tgxy | 300 | 6.10351562e-05 / 0 | 2.28645823e-07 / 0 | 0.0174255371 / 0.00155639648 | 5.90395435e-05 / 5.66922727e-06 | 11.1960784 | 10.4140372 | bounded / growing | materially_larger |
| tradxy | 1 | 6.10351562e-05 / 6.10351562e-05 | 2.22172974e-07 / 2.20069333e-07 | 6.10351562e-05 / 6.10351562e-05 | 2.22172974e-07 / 2.20069333e-07 | 1 | 1.00955899 | bounded / growing | within |
| tradxy | 2 | 6.10351562e-05 / 3.05175781e-05 | 2.24346912e-07 / 1.11183479e-07 | 6.10351562e-05 / 6.10351562e-05 | 2.24346912e-07 / 2.20069333e-07 | 1 | 1.01943742 | bounded / growing | within |
| tradxy | 5 | 0.00759887695 / 3.05175781e-05 | 2.75279594e-05 / 1.03850021e-07 | 0.00787353516 / 6.10351562e-05 | 2.85254088e-05 / 2.20069333e-07 | 129 | 129.6201 | bounded / growing | materially_larger |
| tradxy | 10 | 0.000122070312 / 3.05175781e-05 | 4.44118609e-07 / 1.03953875e-07 | 0.00787353516 / 9.15527344e-05 | 2.85254088e-05 / 3.10959229e-07 | 86 | 91.7335977 | bounded / growing | materially_larger |
| tradxy | 30 | 9.15527344e-05 / 6.10351562e-05 | 3.12221212e-07 / 2.08255281e-07 | 0.00787353516 / 9.15527344e-05 | 2.85254088e-05 / 3.10959229e-07 | 86 | 91.7335977 | bounded / growing | materially_larger |
| tradxy | 100 | 0.00738525391 / 3.05175781e-05 | 2.68417429e-05 / 1.11061528e-07 | 0.073638916 / 9.15527344e-05 | 0.000249450521 / 3.12833787e-07 | 804.333333 | 797.389961 | bounded / growing | materially_larger |
| tradxy | 300 | 9.15527344e-05 / 3.05175781e-05 | 3.1087619e-07 / 1.10614783e-07 | 0.073638916 / 0.00738525391 | 0.000249450521 / 2.68535824e-05 | 9.97107438 | 9.28928281 | bounded / growing | materially_larger |
| trxy | 1 | 0.0013885498 / 0.000244140625 | 5.31251038e-05 / 1.26357929e-05 | 0.0013885498 / 0.000244140625 | 5.31251038e-05 / 1.26357929e-05 | 5.6875 | 4.20433482 | bounded / bounded | materially_larger |
| trxy | 2 | 0.000900268555 / 0.000106811523 | 2.65342998e-05 / 3.24459536e-06 | 0.0013885498 / 0.000244140625 | 5.31251038e-05 / 1.26357929e-05 | 5.6875 | 4.20433482 | bounded / bounded | materially_larger |
| trxy | 5 | 0.0909881592 / 0.000160217285 | 0.00143580569 / 1.65097597e-06 | 0.0909881592 / 0.00032043457 | 0.00147498593 / 1.26357929e-05 | 283.952381 | 116.730778 | bounded / bounded | materially_larger |
| trxy | 10 | 0.000648498535 / 0.000190734863 | 4.61740649e-05 / 3.41224081e-06 | 0.0909881592 / 0.000473022461 | 0.00147498593 / 1.26357929e-05 | 192.354839 | 116.730778 | bounded / bounded | materially_larger |
| trxy | 30 | 0.00080871582 / 0.000335693359 | 5.75079956e-05 / 1.01665724e-05 | 0.0909881592 / 0.000839233398 | 0.00341340423 / 1.26357929e-05 | 108.418182 | 270.137717 | bounded / bounded | materially_larger |
| trxy | 100 | 0.00533103943 / 2.36034393e-05 | 0.00171422609 / 8.93411658e-06 | 0.427406311 / 0.000839233398 | 0.00496651582 / 1.79857977e-05 | 509.281818 | 276.135421 | bounded / bounded | materially_larger |
| trxy | 300 | 0.00129699707 / 3.31401825e-05 | 9.30514367e-05 / 9.67045322e-06 | 0.47088623 / 0.00508403778 | 0.137100762 / 0.00182342984 | 92.6205215 | 75.1883942 | bounded / bounded | materially_larger |
| tsk | 1 | 6.10351562e-05 / 6.10351562e-05 | 2.22172974e-07 / 2.20069333e-07 | 6.10351562e-05 / 6.10351562e-05 | 2.22172974e-07 / 2.20069333e-07 | 1 | 1.00955899 | bounded / growing | within |
| tsk | 2 | 6.10351562e-05 / 3.05175781e-05 | 2.24346912e-07 / 1.11183479e-07 | 6.10351562e-05 / 6.10351562e-05 | 2.24346912e-07 / 2.20069333e-07 | 1 | 1.01943742 | bounded / growing | within |
| tsk | 5 | 0.00759887695 / 3.05175781e-05 | 2.75279594e-05 / 1.03850021e-07 | 0.00787353516 / 6.10351562e-05 | 2.85254088e-05 / 2.20069333e-07 | 129 | 129.6201 | bounded / growing | materially_larger |
| tsk | 10 | 0.000122070312 / 3.05175781e-05 | 4.44118609e-07 / 1.03953875e-07 | 0.00787353516 / 9.15527344e-05 | 2.85254088e-05 / 3.10959229e-07 | 86 | 91.7335977 | bounded / growing | materially_larger |
| tsk | 30 | 9.15527344e-05 / 6.10351562e-05 | 3.12221212e-07 / 2.08255281e-07 | 0.00787353516 / 9.15527344e-05 | 2.85254088e-05 / 3.10959229e-07 | 86 | 91.7335977 | bounded / growing | materially_larger |
| tsk | 100 | 0.00738525391 / 3.05175781e-05 | 2.68417429e-05 / 1.11061528e-07 | 0.073638916 / 9.15527344e-05 | 0.000249450521 / 3.12833787e-07 | 804.333333 | 797.389961 | bounded / growing | materially_larger |
| tsk | 300 | 9.15527344e-05 / 3.05175781e-05 | 3.1087619e-07 / 1.10614783e-07 | 0.073638916 / 0.00738525391 | 0.000249450521 / 2.68535824e-05 | 9.97107438 | 9.28928281 | bounded / growing | materially_larger |
| tslb | 1 | 0 / 3.05175781e-05 | 0 / 1.12605461e-07 | 0 / 3.05175781e-05 | 0 / 1.12605461e-07 | 0 | 0 | bounded / bounded | within |
| tslb | 2 | 0 / 3.05175781e-05 | 0 / 1.12599565e-07 | 0 / 3.05175781e-05 | 0 / 1.12605461e-07 | 0 | 0 | bounded / bounded | within |
| tslb | 5 | 0 / 3.05175781e-05 | 0 / 1.12580537e-07 | 0 / 3.05175781e-05 | 0 / 1.13866607e-07 | 0 | 0 | bounded / bounded | within |
| tslb | 10 | 0 / 3.05175781e-05 | 0 / 1.13862484e-07 | 0 / 3.05175781e-05 | 0 / 1.13866607e-07 | 0 | 0 | bounded / bounded | within |
| tslb | 30 | 0.000122070312 / 3.05175781e-05 | 4.51191258e-07 / 1.13849132e-07 | 0.000122070312 / 3.05175781e-05 | 4.51191258e-07 / 1.13866607e-07 | 4 | 3.96245457 | bounded / bounded | comparable |
| tslb | 100 | 9.15527344e-05 / 3.05175781e-05 | 3.16153583e-07 / 1.12161491e-07 | 0.000427246094 / 3.05175781e-05 | 1.5791377e-06 / 1.13866607e-07 | 14 | 13.8683125 | bounded / bounded | materially_larger |
| tslb | 300 | 0.000122070312 / 0 | 4.17205992e-07 / 0 | 0.000427246094 / 6.10351562e-05 | 1.5791377e-06 / 2.23444613e-07 | 7 | 7.06724442 | bounded / bounded | materially_larger |
| tsnoxy | 1 | 3.05175781e-05 / 0 | 1.12945114e-07 / 0 | 3.05175781e-05 / 0 | 1.12945114e-07 / 0 | inf | inf | growing / bounded | materially_larger |
| tsnoxy | 2 | 3.05175781e-05 / 0 | 1.12862308e-07 / 0 | 3.05175781e-05 / 0 | 1.12945114e-07 / 0 | inf | inf | growing / bounded | materially_larger |
| tsnoxy | 5 | 3.05175781e-05 / 0 | 1.12646457e-07 / 0 | 3.05175781e-05 / 0 | 1.12945114e-07 / 0 | inf | inf | growing / bounded | materially_larger |
| tsnoxy | 10 | 3.05175781e-05 / 0 | 1.14482035e-07 / 0 | 3.05175781e-05 / 0 | 1.1450095e-07 / 0 | inf | inf | growing / bounded | materially_larger |
| tsnoxy | 30 | 3.05175781e-05 / 0 | 1.14412457e-07 / 0 | 0.000183105469 / 0 | 6.70335862e-07 / 0 | inf | inf | growing / bounded | materially_larger |
| tsnoxy | 100 | 3.05175781e-05 / 0 | 1.14487841e-07 / 0 | 0.000183105469 / 0 | 6.70335862e-07 / 0 | inf | inf | growing / bounded | materially_larger |
| tsnoxy | 300 | 6.10351562e-05 / 0 | 2.28910294e-07 / 0 | 0.000366210938 / 0 | 1.34404026e-06 / 0 | inf | inf | growing / bounded | materially_larger |
| tvxy | 1 | 9.15527344e-05 / 3.05175781e-05 | 3.10978022e-07 / 1.14512488e-07 | 9.15527344e-05 / 3.05175781e-05 | 3.10978022e-07 / 1.14512488e-07 | 3 | 2.71566906 | bounded / growing | comparable |
| tvxy | 2 | 6.10351562e-05 / 3.05175781e-05 | 2.09015617e-07 / 1.14512488e-07 | 9.15527344e-05 / 3.05175781e-05 | 3.10978022e-07 / 1.14512488e-07 | 3 | 2.71566906 | bounded / growing | comparable |
| tvxy | 5 | 0.00689697266 / 3.05175781e-05 | 2.49582777e-05 / 1.14512488e-07 | 0.0071105957 / 3.05175781e-05 | 2.57340812e-05 / 1.14512488e-07 | 233 | 224.727291 | bounded / growing | materially_larger |
| tvxy | 10 | 6.10351562e-05 / 3.05175781e-05 | 2.22585804e-07 / 1.14512488e-07 | 0.0071105957 / 3.05175781e-05 | 2.57340812e-05 / 1.14512488e-07 | 233 | 224.727291 | bounded / growing | materially_larger |
| tvxy | 30 | 6.10351562e-05 / 3.05175781e-05 | 2.24455505e-07 / 1.14512488e-07 | 0.0071105957 / 6.10351562e-05 | 2.57340812e-05 / 2.08006611e-07 | 116.5 | 123.717612 | bounded / growing | materially_larger |
| tvxy | 100 | 0.00640869141 / 3.05175781e-05 | 2.3282616e-05 / 1.14512488e-07 | 0.0497741699 / 6.10351562e-05 | 0.000168600124 / 2.21108034e-07 | 815.5 | 762.523734 | bounded / growing | materially_larger |
| tvxy | 300 | 6.10351562e-05 / 6.10351562e-05 | 2.0805045e-07 / 2.21281261e-07 | 0.0522766113 / 0.00183105469 | 0.000177203682 / 6.68978508e-06 | 28.55 | 26.4886959 | bounded / growing | materially_larger |
| udrunoff | 1 | 7.27595761e-12 / 0 | 6.92340594e-08 / 0 | 7.27595761e-12 / 0 | 6.92340594e-08 / 0 | inf | inf | growing / bounded | materially_larger |
| udrunoff | 2 | 1.45519152e-11 / 0 | 6.92356221e-08 / 0 | 1.45519152e-11 / 0 | 6.92356221e-08 / 0 | inf | inf | growing / bounded | materially_larger |
| udrunoff | 5 | 5.82076609e-11 / 0 | 1.10784727e-07 / 0 | 5.82076609e-11 / 0 | 1.10784727e-07 / 0 | inf | inf | growing / bounded | materially_larger |
| udrunoff | 10 | 1.16415322e-10 / 0 | 1.10797714e-07 / 0 | 1.16415322e-10 / 0 | 1.38490632e-07 / 0 | inf | inf | growing / bounded | materially_larger |
| udrunoff | 30 | 9.31322575e-10 / 0 | 2.88538875e-07 / 0 | 9.31322575e-10 / 0 | 2.88538875e-07 / 0 | inf | inf | growing / bounded | materially_larger |
| udrunoff | 100 | 6.14672899e-08 / 0 | 5.7223396e-06 / 0 | 6.14672899e-08 / 0 | 5.7223396e-06 / 0 | inf | inf | growing / bounded | materially_larger |
| udrunoff | 300 | 3.91155481e-07 / 0 | 1.21949137e-05 / 0 | 3.91155481e-07 / 0 | 1.21949137e-05 / 0 | inf | inf | growing / bounded | materially_larger |
| waxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| waxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| waxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| waxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| waxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| waxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| waxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| wgapxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| wgapxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| wgapxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| wgapxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| wgapxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| wgapxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| wgapxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| woodxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| woodxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| woodxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| woodxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| woodxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| woodxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| woodxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| wslakexy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| wslakexy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| wslakexy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| wslakexy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| wslakexy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| wslakexy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| wslakexy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| wtxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| wtxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| wtxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| wtxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| wtxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| wtxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| wtxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| xsaixy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| xsaixy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| xsaixy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| xsaixy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| xsaixy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| xsaixy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| xsaixy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| z0 | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| z0 | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| z0 | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| z0 | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| z0 | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| z0 | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| z0 | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| znt | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| znt | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| znt | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| znt | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| znt | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| znt | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| znt | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| zsnsoxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / bounded | both_exact |
| zsnsoxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / bounded | both_exact |
| zsnsoxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / bounded | both_exact |
| zsnsoxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | growing / bounded | both_exact |
| zsnsoxy | 30 | 3.7252903e-08 / 0 | 1.15348965e-06 / 0 | 2.38418579e-07 / 0 | 1.21354908e-06 / 0 | inf | inf | growing / bounded | materially_larger |
| zsnsoxy | 100 | 2.38418579e-07 / 0 | 1.48592384e-06 / 0 | 2.38418579e-07 / 0 | 1.48592384e-06 / 0 | inf | inf | growing / bounded | materially_larger |
| zsnsoxy | 300 | 1.00024045e-06 / 0 | 3.58136689e-05 / 0 | 1.1920929e-06 / 0 | 4.00526212e-05 / 0 | inf | inf | growing / bounded | materially_larger |
| zwtxy | 1 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| zwtxy | 2 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| zwtxy | 5 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| zwtxy | 10 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| zwtxy | 30 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| zwtxy | 100 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
| zwtxy | 300 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | — | — | bounded / bounded | both_exact |
