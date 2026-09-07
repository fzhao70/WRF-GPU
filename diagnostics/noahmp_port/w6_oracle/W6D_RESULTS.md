PASS

W6d, 2026-09-05. The whole-field matched comparison completed and reached a **mixed verdict**. At 300 steps, all five named fields are within, below, or comparable to the control seed spread: device/control-median ratios are 0.99986–1.00256. Four precipitation-advected-heat fields remain **materially outside**: `pahbxy` 13.62×, `pahgxy` 7.01×, `pahvxy` 8.11×, and `pahxy` 8.67×. The 100-step comparison also remains materially outside for `canhsxy`, `lh`, and `eahxy`. PASS means a matched experiment and verdict, not blanket acceptance of the device arm. No tolerance was introduced.

The matched control reproduces the five named **300-step amplitudes** at roundoff input scale, supporting amplification by the scheme for those amplitudes. The solver probe directly confirms stopping-path differences: the largest `canhsxy` event has 11 host canopy iterations versus 6 device iterations. The four remaining heat-advection maxima follow another such event by one step; an exact offline reconstruction traces their values to incoming canopy/ground temperatures. This localizes their immediate cause, while their fixed-criterion magnitude verdict remains materially outside. A universal claim that G1 is inside the measured control sensitivity for every field and horizon is not supported. The initiating target operation and the absence of every possible port defect remain unverified.

The [predeclared recipe and decision rules](w6d/PREDECLARED.md) were written and hashed before the control job. The driver links the original no-FMA port, reference and common archives and the original `OracleOutputMod` object; none of that physics was recompiled for the control. Only [the perturbation module](w6d/W6DWholeFieldMod.F90) and [host observation driver](w6d/matched_driver.F90) were compiled, using the unchanged host flags `-O3 -Mpreprocess -Mextend -Kieee -Mnofma`, with no `-acc`. See [PBS commands](run_w6d.pbs), [compiler](w6d/runs/5831866.casper-pbs/compiler.txt), [build log](w6d/runs/5831866.casper-pbs/build.log), [source/library pins](w6d/runs/5831866.casper-pbs/pins_before.sha256), and [post-run hash checks](w6d/runs/5831866.casper-pbs/pins_after_check.txt).

Every real element of all **193 mapped input arrays** was perturbed once: 29,572 binary32 words, all 128 columns, all allocated levels, forcing arrays, state/restart/diagnostic inputs, static spatial arrays and the four-element `zsoil` array. The [complete field list](w6d/input_recipe.json) comes from the frozen 201-array input inventory. The eight integer arrays and the 44 appended scalar configuration/time values stay exact; integer categories have no floating ULP, and timestep, clock, grid configuration, options and tables must remain matched. This is the complete real **array** state observed by the existing input writer, not a perturbation of integer options or physical parameter tables.

Each value moves to the adjacent binary32 number toward positive or negative infinity, with a pseudorandom sign per element. This means one representable step in the chosen direction; the upward and downward distances can differ at powers of two. Bit operations implement the change without intermediate floating addition. Zero becomes ±2⁻¹⁴⁹, the smallest signed subnormal. There is no clipping, zero exemption, discarded seed or nonfinite input. Signs use `s=(48271*s) mod 2147483647` in int64, positive iff `s>1073741823`. The multiplication cannot overflow int64, and the positive/negative halves of the generator state space have equal size. The three fixed, separately initialized streams start at 104729, 130363 and 155921. They are pseudorandom replicates; three seeds give an observed range, not a confidence bound.

The stream resets per seed/fixture/horizon and advances in frozen inventory and Fortran storage order using source-column coordinates. Patchy applies the fixture’s existing permutation to the perturbations as well as the state. Its outputs remain the exact corresponding permutation of mixed. Thus the four-fixture maximum retains exactly W6b’s domain support. The initial impulse is applied **after the step-1 forcing update and immediately before the port call**. Later forcing updates run unchanged, with no reinjection. All forcing/time values match from step 2 onward. This matches the spatial footprint; device arithmetic continues to inject differences at later operations, which the one-time control does not reproduce.

The unchanged warm/mixed/snowy/patchy fixtures have 128 columns, four soil layers, up to three snow layers, original parameters/options and a 60-second step. Each seed and seed-0 baseline independently runs 1, 2, 5, 10, 30, 100 and 300 steps: **112 runs, including 84 perturbed runs**. All completed with full clean dispatch. A separate Python/NumPy `nextafter` audit reproduces every initial perturbed word and verifies every untouched word. All shorter input/output streams are exact prefixes of their own 300-step run. The unperturbed driver reproduces the retained W6b host inputs and both its host-port and device-reference outputs bit for bit: 36,768,000 input words and 31,027,200 output values.

| Seed | Positive / negative changes | Initial zero values: warm / mixed / snowy / patchy |
| --- | --- | --- |
| 104729 | 14738 / 14834 | 8924 / 8404 / 7754 / 8404 |
| 130363 | 14833 / 14739 | 8924 / 8404 / 7754 / 8404 |
| 155921 | 14834 / 14738 | 8924 / 8404 / 7754 / 8404 |

The comparison imports **the unchanged `metrics`, `merge`, and `classify` functions from [compare_w6b_steps.py](compare_w6b_steps.py)**, the same implementation used for the device envelope. At step n, E(n) is the maximum over all columns, levels and four fixtures. C(n) is the maximum of E(1)…E(n). For each seed, that domain-wide envelope is computed separately; the seed min/median/max are then taken over the three envelopes. No median is taken across columns or fixtures. Absolute and relative maxima are independent; relative difference is `abs(candidate-host)/abs(host)`, with nonzero/zero infinity. The reference is the same original host trajectory in every comparison.

The primary C(300) magnitude label is within spread if D lies in [control minimum, control maximum], below spread if smaller, comparable if above the maximum but ≤2× the median, and materially outside otherwise. These are the requested descriptive verdicts, never acceptance tolerances. The TSV retains all 169 fields × seven horizons × five fixture scopes = **5,915 rows**, including every individual seed envelope, endpoint/cumulative absolute and relative maxima, locations, differing/element counts, ratios, slopes and classifications: [matched_control_envelope.tsv](matched_control_envelope.tsv). It preserves zero denominators and undefined ratios without floors.

At 300 steps, both envelopes on the same domain-wide basis are:

| Field [unit] | Device C(300) | Control min | Control median | Control max | D / median | Verdict |
| --- | --- | --- | --- | --- | --- | --- |
| canhsxy [W/m²] | 2.04201984 | 2.04213309 | 2.0422051 | 2.05307484 | 0.999909289 | below spread (no excess) |
| hfx [W/m²] | 1.64685059 | 0.801254272 | 1.64264679 | 1.64677429 | 1.00255916 | comparable |
| shcxy [W/m²] | 1.76599121 | 0.99004364 | 1.76198578 | 1.76966858 | 1.00227325 | within spread |
| lh [W/m²] | 0.796089172 | 0.604675293 | 0.796203136 | 0.874668598 | 0.999856866 | within spread |
| eahxy [Pa] | 3.96972656 | 3.97009277 | 3.97009277 | 3.99975586 | 0.999907758 | below spread (no excess) |

| Field | Seed 104729 C(300) | Seed 130363 C(300) | Seed 155921 C(300) |
| --- | --- | --- | --- |
| canhsxy | 2.04213309 | 2.0422051 | 2.05307484 |
| hfx | 1.64677429 | 1.64264679 | 0.801254272 |
| shcxy | 1.76966858 | 1.76198578 | 0.99004364 |
| lh | 0.874668598 | 0.796203136 | 0.604675293 |
| eahxy | 3.97009277 | 3.97009277 | 3.99975586 |

Across all 169 fields, 59 device envelopes are within the observed seed range, 57 are below it, 24 are comparable above it, 25 have zero absolute magnitude in both arms, and 4 are materially outside. For the 144 defined finite D/control-median ratios, the minimum / 25th percentile / median / 75th percentile / 90th percentile / 95th percentile / maximum are 0 / 0.254228868 / 0.999788448 / 1.00055321 / 1.14195 / 1.528125 / 13.6215964. There are 25 undefined 0/0 ratios and no infinite final absolute ratios. Zeros in this distribution include fields with exact device outputs and perturbed control outputs; see the individual rows.

The TSV’s inherited `both_exact` **magnitude** label means zero absolute error, which includes signed-zero-only changes. Each control has 17 fields bit-identical throughout; eight additional fields have only signed-zero differences: `deeprechxy`, `ireloss`, `irfivol`, `irmivol`, `irrsplh`, `irsivol`, `qtdrain`, `rechxy`. Thus the 25 zero-magnitude fields must not be read as 25 bit-identical fields. The device’s historical 59 bit-identical fields are unchanged.

The exceptions at 300 steps all have units W/m² and all attain their device maximum at **warm, step 96, column (23,1)**:

| Field | Device C(300) | Control min / median / max | D / median | D / max | Verdict |
| --- | --- | --- | --- | --- | --- |
| pahbxy | 0.0348277092 | 0.00242900848 / 0.00255680084 / 0.00262069702 | 13.6215964 | 13.2894833 | materially outside |
| pahgxy | 0.0328734517 | 0.00466161966 / 0.00469188765 / 0.00469188765 | 7.00644478 | 7.00644478 | materially outside |
| pahvxy | 0.123390198 | 0.0151224136 / 0.0152072906 / 0.0152072906 | 8.11388436 | 8.11388436 | materially outside |
| pahxy | 0.0972867012 | 0.0111703873 / 0.01121521 / 0.0112400055 | 8.67453231 | 8.65539623 | materially outside |

The source maps `pahvxy` to canopy precipitation heat, `pahgxy` to under-canopy ground, `pahbxy` to bare ground and `pahxy` to their surface total. [GpuMainMod](snapshot_v1/port/GpuMainMod.F90) calls precipitation heat advection before the current energy solve. At the preceding dry step 95, column 23 has **11 host versus 6 device canopy iterations**. The outgoing canopy temperatures are 295.2202453613281 / 295.27001953125 K (difference 0.049774169921875 K); ground temperatures are 294.6458435058594 / 294.6624755859375 K (difference 0.016632080078125 K). The retained step-96 input records contain exactly these values. The fixture then supplies 0.03 mm of rain at step 96 (`mod(96+23,7)==0`); step 95 is dry.

[The offline reconstruction](analyze_w6d_precip_event.py) evaluates the unchanged [precipitation heat formulas](snapshot_v1/port/GpuPrecipitationHeatAdvectMod.F90) and [surface weighted sum](snapshot_v1/port/GpuEnergyMainMod.F90) with explicit binary32 operations, using saved incoming temperatures/forcing and the saved drip/throughfall rates. It reproduces all **20 values exactly**: four heat fields for the host, device and three controls at that coordinate. An analytical substitution of only the two host incoming temperatures into the device tuple reproduces all four host outputs exactly, with zero residual. See [values and reconstruction](w6d/precipitation_event.json). This is direct evidence of propagation of the preceding temperature event into precipitation heat, rather than a newly demonstrated arithmetic defect in those four heat-advection expressions. It is an offline diagnostic, not a modified trajectory or replacement comparison.

The suspected upstream mechanism remains repeatedly injected target-math differences changing the stopping path of the canopy energy iteration. The target-math and integer-power mechanisms are established in the carried W6b evidence, and differing iteration counts are now measured on the unchanged trajectories. The particular elementary operation that initiates each stopping difference has not been isolated. The three one-time controls do not sample every event timing; the fact that their later amplitudes match does not remove the measured precipitation-heat excess.

Every requested horizon is retained. The following table gives domain-wide cumulative absolute magnitudes for the five named fields; units are W/m² except `eahxy` in Pa:

| Field | Steps | Device C(n) | Control min / median / max | D / median | Verdict |
| --- | --- | --- | --- | --- | --- |
| canhsxy | 1 | 0.00508415699 | 0.00523519516 / 0.00773954391 / 0.459311008 | 0.656906537 | below spread (no excess) |
| canhsxy | 2 | 0.00832462311 | 0.00773954391 / 0.00816634297 / 0.459311008 | 1.01938201 | within spread |
| canhsxy | 5 | 0.441977382 | 0.442362547 / 0.461732984 / 0.461971045 | 0.957214229 | below spread (no excess) |
| canhsxy | 10 | 0.441977382 | 0.442362547 / 0.461732984 / 0.461971045 | 0.957214229 | below spread (no excess) |
| canhsxy | 30 | 0.635279179 | 0.498174906 / 0.63516897 / 0.635200024 | 1.00017351 | comparable |
| canhsxy | 100 | 1.80259538 | 0.506109476 / 0.635200024 / 0.658423051 | 2.83783896 | materially outside |
| canhsxy | 300 | 2.04201984 | 2.04213309 / 2.0422051 / 2.05307484 | 0.999909289 | below spread (no excess) |
| hfx | 1 | 0.00445556641 | 0.00457763672 / 0.00814819336 / 0.289245605 | 0.546816479 | below spread (no excess) |
| hfx | 2 | 0.00798034668 | 0.00814819336 / 0.00814819336 / 0.289245605 | 0.979400749 | below spread (no excess) |
| hfx | 5 | 0.288467407 | 0.288452148 / 0.288452148 / 0.289245605 | 1.0000529 | within spread |
| hfx | 10 | 0.288467407 | 0.288452148 / 0.288452148 / 0.289245605 | 1.0000529 | within spread |
| hfx | 30 | 0.612792969 | 0.288452148 / 0.612953186 / 0.612968445 | 0.999738614 | within spread |
| hfx | 100 | 0.612792969 | 0.309646606 / 0.612968445 / 0.62361908 | 0.999713727 | within spread |
| hfx | 300 | 1.64685059 | 0.801254272 / 1.64264679 / 1.64677429 | 1.00255916 | comparable |
| shcxy | 1 | 0.00431060791 | 0.00428771973 / 0.00804138184 / 0.298217773 | 0.536053131 | within spread |
| shcxy | 2 | 0.00790405273 | 0.00804138184 / 0.00807189941 / 0.298217773 | 0.979206049 | below spread (no excess) |
| shcxy | 5 | 0.299407959 | 0.2993927 / 0.299438477 / 0.299438477 | 0.999898084 | within spread |
| shcxy | 10 | 0.299407959 | 0.2993927 / 0.299438477 / 0.299438477 | 0.999898084 | within spread |
| shcxy | 30 | 0.614562988 | 0.305366516 / 0.614578247 / 0.614593506 | 0.999975172 | within spread |
| shcxy | 100 | 0.642410278 | 0.319847107 / 0.614593506 / 0.640991211 | 1.04526044 | comparable |
| shcxy | 300 | 1.76599121 | 0.99004364 / 1.76198578 / 1.76966858 | 1.00227325 | within spread |
| lh | 1 | 0.00148010254 | 0.00143432617 / 0.00164794922 / 0.11630249 | 0.898148148 | within spread |
| lh | 2 | 0.00148010254 | 0.00143432617 / 0.00164794922 / 0.11630249 | 0.898148148 | within spread |
| lh | 5 | 0.100357056 | 0.0987854004 / 0.179351807 / 0.179534912 | 0.559554194 | within spread |
| lh | 10 | 0.100357056 | 0.0987854004 / 0.179351807 / 0.179534912 | 0.559554194 | within spread |
| lh | 30 | 0.181213379 | 0.179534912 / 0.200775146 / 0.200805664 | 0.902568779 | within spread |
| lh | 100 | 0.503387451 | 0.193450928 / 0.200805664 / 0.20199585 | 2.50683891 | materially outside |
| lh | 300 | 0.796089172 | 0.604675293 / 0.796203136 / 0.874668598 | 0.999856866 | within spread |
| eahxy | 1 | 0.00109863281 | 0.00231933594 / 0.00244140625 / 0.0144042969 | 0.45 | below spread (no excess) |
| eahxy | 2 | 0.00109863281 | 0.00231933594 / 0.00244140625 / 0.0144042969 | 0.45 | below spread (no excess) |
| eahxy | 5 | 0.0327148438 | 0.0329589844 / 0.0825195312 / 0.0827636719 | 0.396449704 | below spread (no excess) |
| eahxy | 10 | 0.0327148438 | 0.0329589844 / 0.0825195312 / 0.0827636719 | 0.396449704 | below spread (no excess) |
| eahxy | 30 | 0.124389648 | 0.0482177734 / 0.124511719 / 0.124511719 | 0.999019608 | within spread |
| eahxy | 100 | 3.90722656 | 0.114501953 / 0.125610352 / 0.127441406 | 31.1059281 | materially outside |
| eahxy | 300 | 3.96972656 | 3.97009277 / 3.97009277 / 3.99975586 | 0.999907758 | below spread (no excess) |

At 100 steps, `canhsxy`, `lh`, and `eahxy` are materially outside by **2.83784×, 2.50684× and 31.10593× their control medians**, respectively. Comparable control peaks arrive later. Therefore the five-field 300-step result describes matched amplitudes over five hours, not matching event times or a matched envelope at every shorter horizon. Overall horizon counts are:

| Steps | Within spread | Below spread | Comparable above spread | Both zero magnitude | Materially outside |
| --- | --- | --- | --- | --- | --- |
| 1 | 14 | 122 | 0 | 33 | 0 |
| 2 | 14 | 124 | 0 | 31 | 0 |
| 5 | 45 | 90 | 2 | 30 | 2 |
| 10 | 43 | 82 | 14 | 29 | 1 |
| 30 | 44 | 76 | 19 | 27 | 3 |
| 100 | 15 | 63 | 15 | 27 | 49 |
| 300 | 59 | 57 | 24 | 25 | 4 |

Endpoint and cumulative relative results for the named fields at 300 steps follow. Each control entry is min / median / max; exact endpoint timing can differ sharply even when cumulative amplitudes agree.

| Field | Device E(300) abs | Control E(300) abs | Device C(300) relative | Control C(300) relative |
| --- | --- | --- | --- | --- |
| canhsxy | 0.00882923603 | 0.00623440742 / 0.00827121735 / 0.00828325748 | 4.27148069 | 2.80769005 / 3.16053673 / 3.17531265 |
| hfx | 0.00794219971 | 0.00463104248 / 0.00778198242 / 0.00779724121 | 11.2830019 | 0.22442223 / 0.396673902 / 5.24468227 |
| shcxy | 0.00792694092 | 0.00518035889 / 0.00772094727 / 0.00772094727 | 0.0147108405 | 0.00809234605 / 0.0146774749 / 0.0148863653 |
| lh | 0.00696563721 | 0.00177001953 / 0.0070476532 / 0.0177936554 | 0.228570109 | 0.802149104 / 0.988901526 / 1.00160791 |
| eahxy | 0.00860595703 | 0.00378417969 / 0.00854492188 / 0.0216674805 | 0.00274585213 | 0.00274610544 / 0.00274610544 / 0.00275525412 |

The growing/bounded comparison uses W6b’s unchanged classifier on each full 300-step E(n) series. Both whole-window and last-150-step fitted slopes must be positive, with either increasing monotone sampled endpoints or a last-100-step peak larger than both earlier disjoint block peaks. Otherwise the field is labeled bounded/oscillating over this observed window. Automatic monotonicity of C(n) is not growth evidence and no asymptotic claim follows.

The seed-median aggregate below classifies the **pointwise median of the three E(n) series**. That is distinct from the median of their C(n) maxima used for magnitude verdicts. The pointwise maximum is also reported to match W6c’s pooling method. Against device **67 growing / 102 bounded**:

| Control | Growing / bounded | Both growing | Both bounded | D growing / C bounded | D bounded / C growing | Disagree / 169 |
| --- | --- | --- | --- | --- | --- | --- |
| seed 104729 | 71 / 98 | 63 | 94 | 4 | 8 | 12 |
| seed 130363 | 60 / 109 | 58 | 100 | 9 | 2 | 11 |
| seed 155921 | 36 / 133 | 34 | 100 | 33 | 2 | 35 |
| pointwise seed median | 71 / 98 | 63 | 94 | 4 | 8 | 12 |
| pointwise seed maximum | 64 / 105 | 61 | 99 | 6 | 3 | 9 |
| W6c single-value pooled | 70 / 99 | 51 | 83 | 16 | 19 | 35 |

Thus the matched median agrees on **157/169 fields**, and the maximum aggregate on **160/169**, versus 134/169 for W6c. Individual seeds disagree on 12, 11 and 35 fields: two improve, one ties the old result. The aggregate agreement improves substantially, while membership remains seed-sensitive. The median’s 12 disagreements are `acc_dwaterxy`, `chucxy`, `chvxy`, `chxy`, `cmxy`, `eflxbxy`, `q2mbxy`, `qsnfroxy`, `snowenergy`, `soilenergy`, `t2mvxy`, `tsnoxy`. [analysis.json](w6d/analysis.json) contains every seed’s membership, slopes, block peaks, exactness and all 300 per-step extrema/counts.

| Arm: growing / bounded | Warm | Mixed | Snowy | Patchy | Pooled fixtures |
| --- | --- | --- | --- | --- | --- |
| seed 104729 | 7 / 162 | 81 / 88 | 16 / 153 | 81 / 88 | 71 / 98 |
| seed 130363 | 5 / 164 | 61 / 108 | 15 / 154 | 61 / 108 | 60 / 109 |
| seed 155921 | 5 / 164 | 64 / 105 | 18 / 151 | 64 / 105 | 36 / 133 |
| pointwise median | 6 / 163 | 91 / 78 | 18 / 151 | 91 / 78 | 71 / 98 |
| pointwise maximum | 6 / 163 | 67 / 102 | 15 / 154 | 67 / 102 | 64 / 105 |
| Device | 7 / 162 | 73 / 96 | 49 / 120 | 73 / 96 | 67 / 102 |

The solver probe observes warm and mixed because they contain the named worst events. A new copy of the vegetated energy module adds only **two integer stores** of the completed canopy and ground loop counts; the conditions and floating-point expressions are unchanged. [The complete source diff](w6d/iteration_observation.diff) and [observer](w6d/W6DIterationMod.F90) are retained. Arrays reset to zero before each call, so zero means the vegetated solve was inactive. Canopy count is `min(IndIter,20)` after its loop, and ground count is `min(IndIter,5)` after its loop. Only this module and the observation code were recompiled, using the original host/device flags. All other archive member bytes were checked against the original archive before building a new archive in scratch: [archive construction](w6d/make_observed_archive.py).

**Noninterference passed:** warm/mixed host/device inputs and all 31,027,200 output words are bit-identical to the original uninstrumented arms. Thus these counts refer to the measured trajectories. The device build retains `-acc=gpu -gpu=cuda12.9,cc70,lineinfo,mem:managed,ptxinfo,nofma,noflushz -Minfo=accel` and the common no-FMA host flags. The logs record NVIDIA execution and 601 driver-module kernel launches per fixture, including reset launches. Full per-column/per-step counts are in [solver_iterations.tsv](w6d/solver_iterations.tsv), with [audit and events](w6d/iteration_analysis.json).

| Fixture | Active canopy calls per arm | Canopy counts differ | Affected columns / steps | Largest count difference | Ground counts differ |
| --- | --- | --- | --- | --- | --- |
| warm | 38400 | 71 / 38,400 | 46 / 63 | 5 | 0 |
| mixed | 28800 | 50 / 38,400 | 37 / 49 | 5 | 0 |

| Event | Fixture / step / column | Canopy host / device | Ground host / device |
| --- | --- | --- | --- |
| canhsxy | warm / 142 / 115 | 11 / 6 | 5 / 5 |
| eahxy | warm / 135 / 38 | 6 / 11 | 5 / 5 |
| pahxy | warm / 96 / 23 | 15 / 15 | 5 / 5 |
| pahxy_previous_step | warm / 95 / 23 | 11 / 6 | 5 / 5 |
| hfx_shcxy_lh | mixed / 273 / 23 | 9 / 8 | 5 / 5 |

At the worst `canhsxy` point (warm 142,115), host/device outputs are −1.4704937934875488 / −3.5125136375427246 W/m², giving the recorded 2.042019844055176 W/m² maximum and an 11-versus-6 canopy solve. At the worst `eahxy` point (warm 135,38) the counts reverse, 6 versus 11. At the largest `hfx`/`shcxy`/`lh` point (mixed 273,23) they are 9 versus 8. The first count difference is warm step 4, column 126 (15 versus 14), and mixed step 3, column 22 (9 versus 10). Both arms have the same active-column support, and every active ground solve executes five iterations. These observations support canopy stopping-path amplification directly, without proving which target operation first changed each path.

The independent [NumPy verifier](verify_w6d.py) recomputed **124,108,800 raw paired values**, including the retained device arm, and passed **360,815 exact extrema/count/block/spread/ratio/verdict checks** plus **5,070 independently calculated classifications**. [Verification result](w6d/independent_verification.json), [comparison log](w6d/analysis_v2.log), [verification log](w6d/independent_verification.log) and the input/prefix audit in [analysis.json](w6d/analysis.json) ground the tables. The audit verifies 316 snapshot hashes and retains 29 comparison/historical evidence pins. The original contraction proof’s internal pins are separately rechecked in [final artifact verification](w6d/final_verification.json).

The following PBS jobs requested account WYOM0247, queue casper, one `v100_32gb`, and used `../gpu_bind_pbs.sh`. The control executable is host-only even though allocated on a GPU node:

| Job | Node | Purpose | PBS exit |
| --- | --- | --- | --- |
| 5831866.casper-pbs | casper29 | 112 matched control/baseline runs | 0 |
| 5831868.casper-pbs | casper29 | Initial mixed iteration probe; host complete, device link failed | 2 |
| 5831870.casper-pbs | casper29 | Initial warm iteration probe; host complete, device link failed | 2 |
| 5831885.casper-pbs | casper29 | Final warm/mixed host/device iteration probe | 0 |
| 5831640.casper-pbs | casper36 | Historical W6b device envelope / power probe; reused unchanged | historical |
| 5831821.casper-pbs | casper29 | Historical W6c single-value control; reused unchanged | historical |

[Scheduler records for the first jobs](w6d/qstat_first_jobs.txt), [final probe scheduler record](w6d/qstat_iteration_v2_final.txt), [control job/node](w6d/runs/5831866.casper-pbs/job.txt), [probe job/node/GPU](w6d/iterations/5831885.casper-pbs/job.txt), [probe GPU details](w6d/iterations/5831885.casper-pbs/gpu.csv), and [final probe PBS script](run_w6d_iterations_v2.pbs) are retained. The original two device links failed because NVHPC’s device linker also pulled the unobserved canopy definition from the original archive. The fix constructed a **new** scratch archive with exactly that member replaced; every original library remained unchanged. These failed build logs remain in their original run directories. The first analysis attempt failed before reading data because the default Python lacked NumPy; the successful comparison used the existing `wrf_validate` Python also used by W6c. No scientific check was relaxed.

The site `qstat` cache wrapper initially attempted an out-of-scope usage log and failed on the read-only filesystem; subsequent queries used `/opt/pbs/bin/qstat` directly. [WRF build observation after the experiment](w6d/wrf_build_observed_after.txt) records job 5831530 still running on casper25. No WRF source/build/job configuration was changed. All new files are inside this diagnostic or the authorized scratch tree. No files were deleted, renamed or moved.

Commands executed for the successful comparison and follow-up analyses, from `diagnostics/noahmp_port`:

```bash
PYTHONDONTWRITEBYTECODE=1 python3 w6_oracle/w6d/prepare_matched.py
# qsub was executed from w6_oracle:
# /opt/pbs/bin/qsub run_w6d.pbs                 # 5831866.casper-pbs
# /opt/pbs/bin/qsub run_w6d_iterations.pbs      # 5831868.casper-pbs
# /opt/pbs/bin/qsub run_w6d_iterations_warm.pbs # 5831870.casper-pbs
# /opt/pbs/bin/qsub run_w6d_iterations_v2.pbs   # 5831885.casper-pbs
PYTHONDONTWRITEBYTECODE=1 /glade/u/apps/opt/conda/envs/wrf_validate/bin/python3.10 \
  w6_oracle/analyze_w6d.py w6_oracle/w6d/runs/5831866.casper-pbs
PYTHONDONTWRITEBYTECODE=1 /glade/u/apps/opt/conda/envs/wrf_validate/bin/python3.10 w6_oracle/verify_w6d.py
PYTHONDONTWRITEBYTECODE=1 /glade/u/apps/opt/conda/envs/wrf_validate/bin/python3.10 w6_oracle/analyze_w6d_iterations.py
PYTHONDONTWRITEBYTECODE=1 /glade/u/apps/opt/conda/envs/wrf_validate/bin/python3.10 w6_oracle/analyze_w6d_precip_event.py
PYTHONDONTWRITEBYTECODE=1 python3 w6_oracle/render_w6d_results.py
PYTHONDONTWRITEBYTECODE=1 python3 w6_oracle/verify_w6d_artifacts.py
```

These scripts use fresh destinations and exclusive output creation. Retained runs should be read in place; a new experiment needs a new run/output destination.

Still unverified: more seeds or a statistical bound; an injection matched to device arithmetic in time and operation as well as space; a unique initiating target operation for each canopy stopping difference; exact per-iteration residual histories; every possible port defect or its absence; iteration counts for snowy/patchy and the perturbed controls; behavior beyond 300 steps; asymptotic growth/boundedness; other fixtures and all historical coverage gaps; full GPU branch-counter equivalence; WRF integration/residency/fallback/decomposition and performance. The four final heat-advection excesses and earlier-horizon excesses remain findings, not tolerances.

All fields’ final matched envelopes are below. This is the same domain-wide C(300), with the control range and median over separate seeds; the full TSV supplies every earlier horizon and fixture. D/C trend uses the original device label and the pointwise seed-median label:

| Field | Device C(300) | Control min / median / max | D / median | D/C trend | Verdict |
| --- | --- | --- | --- | --- | --- |
| acc_dwaterxy | 0.00146484375 | 0.001953125 / 0.001953125 / 0.00244140625 | 0.75 | growing / bounded | below spread (no excess) |
| acc_ecanxy | 6.32251613e-06 | 5.39468601e-06 / 5.46197407e-06 / 5.51796984e-06 | 1.15755147 | bounded / bounded | comparable |
| acc_edirxy | 2.27824785e-06 | 2.27551209e-06 / 2.27626879e-06 / 2.27824785e-06 | 1.00086943 | bounded / bounded | within spread |
| acc_etranixy | 1.17511334e-10 | 1.17468701e-10 / 1.17468701e-10 / 1.17504229e-10 | 1.00036293 | bounded / bounded | comparable |
| acc_etranxy | 1.12543348e-05 | 1.12538692e-05 / 1.1254102e-05 / 1.1254102e-05 | 1.00002069 | bounded / bounded | comparable |
| acc_glaflwxy | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| acc_prcpxy | 0 | 3.7252903e-09 / 3.7252903e-09 / 3.7252903e-09 | 0 | bounded / bounded | below spread (no excess) |
| acc_qinsurxy | 3.00010683e-10 | 6.00020478e-10 / 6.00021366e-10 / 6.00021366e-10 | 0.5 | growing / growing | below spread (no excess) |
| acc_qsevaxy | 3.79714038e-11 | 3.79252185e-11 / 3.7937653e-11 / 3.79714038e-11 | 1.00088964 | bounded / bounded | within spread |
| acc_ssoilxy | 0.765289307 | 0.406929016 / 0.764858246 / 0.764896393 | 1.00056358 | growing / growing | comparable |
| acsnom | 0.000250339508 | 7.96318054e-05 / 0.000253677368 / 0.000507354736 | 0.986842105 | growing / growing | within spread |
| acsnow | 0 | 1.1920929e-07 / 2.38418579e-07 / 2.38418579e-07 | 0 | bounded / bounded | below spread (no excess) |
| albedo | 0.00566789508 | 1.43051147e-06 / 0.00566774607 / 0.00568595529 | 1.00002629 | growing / growing | within spread |
| alboldxy | 2.98023224e-06 | 6.55651093e-07 / 1.25169754e-06 / 3.09944153e-06 | 2.38095238 | growing / growing | within spread |
| albsfcdifxy | 0.0187770426 | 2.56299973e-06 / 0.0187769234 / 0.0188433826 | 1.00000635 | growing / growing | within spread |
| albsfcdirxy | 0.0190443695 | 2.56299973e-06 / 0.0190442204 / 0.0191117525 | 1.00000782 | growing / growing | within spread |
| albsnowdifxy | 2.98023224e-06 | 6.55651093e-07 / 1.25169754e-06 / 3.09944153e-06 | 2.38095238 | growing / growing | within spread |
| albsnowdirxy | 2.98023224e-06 | 6.55651093e-07 / 1.25169754e-06 / 3.09944153e-06 | 2.38095238 | growing / growing | within spread |
| albsoildifxy | 2.68220901e-07 | 3.27825546e-07 / 3.57627869e-07 / 4.17232513e-07 | 0.75 | bounded / bounded | below spread (no excess) |
| albsoildirxy | 2.68220901e-07 | 3.27825546e-07 / 3.57627869e-07 / 4.17232513e-07 | 0.75 | bounded / bounded | below spread (no excess) |
| aparxy | 1.08734894 | 0.00016784668 / 1.0873642 / 1.09893799 | 0.999985967 | growing / growing | within spread |
| bgapxy | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| canhsxy | 2.04201984 | 2.04213309 / 2.0422051 / 2.05307484 | 0.999909289 | bounded / bounded | below spread (no excess) |
| canicexy | 0.000226125121 | 5.01573086e-05 / 0.000226616859 / 0.000564292073 | 0.997830089 | growing / growing | within spread |
| canliqxy | 0.000224471092 | 4.7326088e-05 / 0.000224918127 / 0.000563591719 | 0.998012455 | growing / growing | within spread |
| canwat | 1.47521496e-05 | 5.46337105e-06 / 1.47819519e-05 / 3.901124e-05 | 0.997983871 | growing / growing | within spread |
| chb2xy | 2.29580328e-05 | 1.51712447e-06 / 2.2964552e-05 / 2.41054222e-05 | 0.999716116 | growing / growing | within spread |
| chbxy | 2.58879736e-05 | 2.30921432e-06 / 2.58944929e-05 / 2.74311751e-05 | 0.999748238 | growing / growing | within spread |
| chleafxy | 1.20103359e-05 | 8.85128975e-06 / 1.20103359e-05 / 1.20103359e-05 | 1 | growing / growing | within spread |
| chucxy | 1.25172082e-05 | 1.08690001e-05 / 1.25172082e-05 / 1.25172082e-05 | 1 | bounded / growing | within spread |
| chv2xy | 0.000409949571 | 0.000370770693 / 0.000370811671 / 0.000415612012 | 1.10554657 | bounded / bounded | within spread |
| chvxy | 0.000518780202 | 0.000476080924 / 0.000499896705 / 0.000507149845 | 1.0377748 | bounded / growing | comparable |
| chxy | 0.000466901809 | 0.00042848289 / 0.00044991076 / 0.000456437469 | 1.03776538 | bounded / growing | comparable |
| cmxy | 7.76536763e-05 | 6.98082149e-05 / 7.76546076e-05 / 8.19629058e-05 | 0.999988007 | bounded / growing | within spread |
| deeprechxy | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| eahxy | 3.96972656 | 3.97009277 / 3.97009277 / 3.99975586 | 0.999907758 | bounded / bounded | below spread (no excess) |
| ecanxy | 1.05374056e-07 | 8.99108272e-08 / 9.10313247e-08 / 9.19644663e-08 | 1.1575582 | bounded / bounded | comparable |
| edirxy | 3.79714038e-08 | 3.79259291e-08 / 3.7938662e-08 / 3.79714038e-08 | 1.00086302 | bounded / bounded | within spread |
| eflxbxy | 2.28881836e-05 | 0.00316095352 / 0.00316143036 / 0.00316143036 | 0.007239819 | growing / bounded | below spread (no excess) |
| emiss | 1.1920929e-07 | 1.1920929e-07 / 1.1920929e-07 / 1.78813934e-07 | 1 | bounded / bounded | within spread |
| etranxy | 1.87574187e-07 | 1.87566911e-07 / 1.87570549e-07 / 1.87570549e-07 | 1.0000194 | bounded / bounded | comparable |
| evbxy | 0.0127139315 | 0.0039024353 / 0.0127141885 / 0.013009347 | 0.999979783 | growing / growing | within spread |
| evcxy | 0.636817455 | 0.228523254 / 0.636906624 / 0.697463989 | 0.999859997 | growing / growing | within spread |
| evgxy | 0.105895996 | 0.105789185 / 0.105819702 / 0.105892181 | 1.00072098 | bounded / bounded | comparable |
| fastcpxy | 0 | 6.10351562e-05 / 6.10351562e-05 / 6.10351562e-05 | 0 | bounded / bounded | below spread (no excess) |
| firaxy | 0.428459167 | 0.366851807 / 0.367111206 / 0.370559692 | 1.16711002 | bounded / bounded | comparable |
| forcplsm | 0 | 0.0078125 / 0.0078125 / 0.0078125 | 0 | bounded / bounded | below spread (no excess) |
| forcqlsm | 0 | 9.31322575e-10 / 9.31322575e-10 / 9.31322575e-10 | 0 | bounded / bounded | below spread (no excess) |
| forctlsm | 0 | 3.05175781e-05 / 3.05175781e-05 / 3.05175781e-05 | 0 | bounded / bounded | below spread (no excess) |
| forcwlsm | 0 | 4.76837158e-07 / 4.76837158e-07 / 4.76837158e-07 | 0 | bounded / bounded | below spread (no excess) |
| forczlsm | 0 | 9.53674316e-07 / 9.53674316e-07 / 9.53674316e-07 | 0 | bounded / bounded | below spread (no excess) |
| fpicexy | 0 | 7.62939453e-06 / 7.62939453e-06 / 7.62939453e-06 | 0 | bounded / bounded | below spread (no excess) |
| fsaxy | 1.61911011 | 0.000366210938 / 1.61909485 / 1.63523865 | 1.00000942 | growing / growing | within spread |
| fvegxy | 0 | 1.1920929e-07 / 1.1920929e-07 / 1.1920929e-07 | 0 | bounded / bounded | below spread (no excess) |
| fwetxy | 0.000203967094 | 0.00010830164 / 0.000204443932 / 0.000625550747 | 0.997667638 | growing / growing | within spread |
| gddxy | 0 | 1.40129846e-45 / 1.40129846e-45 / 1.40129846e-45 | 0 | bounded / bounded | below spread (no excess) |
| ghbxy | 0.466482162 | 0.00254440308 / 0.466474533 / 0.473376274 | 1.00001636 | growing / growing | within spread |
| ghvxy | 0.798488617 | 0.452133179 / 0.798007965 / 0.798049927 | 1.00060231 | growing / growing | comparable |
| gppxy | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| grainxy | 0 | 6.9388939e-18 / 6.9388939e-18 / 6.9388939e-18 | 0 | bounded / bounded | below spread (no excess) |
| grdflx | 0.765289307 | 0.406929016 / 0.764858246 / 0.764896393 | 1.00056358 | growing / growing | comparable |
| hfx | 1.64685059 | 0.801254272 / 1.64264679 / 1.64677429 | 1.00255916 | growing / growing | comparable |
| irbxy | 0.155818939 | 0.00048828125 / 0.155845642 / 0.158416748 | 0.999828658 | growing / growing | within spread |
| ircxy | 0.582511902 | 0.527610779 / 0.527900696 / 0.532325745 | 1.10344977 | bounded / bounded | comparable |
| ireloss | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| irfivol | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| irgxy | 0.24786377 | 0.178646564 / 0.247802734 / 0.247802734 | 1.00024631 | growing / growing | comparable |
| irmivol | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| irnumfi | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| irnummi | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| irnumsi | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| irrsplh | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| irsivol | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| irwatfi | 0 | 1.40129846e-45 / 1.40129846e-45 / 1.40129846e-45 | 0 | bounded / bounded | below spread (no excess) |
| irwatmi | 0 | 1.40129846e-45 / 1.40129846e-45 / 1.40129846e-45 | 0 | bounded / bounded | below spread (no excess) |
| irwatsi | 0 | 1.40129846e-45 / 1.40129846e-45 / 1.40129846e-45 | 0 | bounded / bounded | below spread (no excess) |
| isnowxy | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| lai | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| lfmassxy | 0 | 1.90734863e-06 / 1.90734863e-06 / 1.90734863e-06 | 0 | bounded / bounded | below spread (no excess) |
| lh | 0.796089172 | 0.604675293 / 0.796203136 / 0.874668598 | 0.999856866 | growing / growing | within spread |
| neexy | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| nppxy | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| pahbxy | 0.0348277092 | 0.00242900848 / 0.00255680084 / 0.00262069702 | 13.6215964 | bounded / bounded | materially outside |
| pahgxy | 0.0328734517 | 0.00466161966 / 0.00469188765 / 0.00469188765 | 7.00644478 | bounded / bounded | materially outside |
| pahvxy | 0.123390198 | 0.0151224136 / 0.0152072906 / 0.0152072906 | 8.11388436 | bounded / bounded | materially outside |
| pahxy | 0.0972867012 | 0.0111703873 / 0.01121521 / 0.0112400055 | 8.67453231 | bounded / bounded | materially outside |
| pgsxy | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| pondingxy | 1.80006027e-05 | 3.60012054e-05 / 3.60012054e-05 / 3.60012054e-05 | 0.5 | growing / growing | below spread (no excess) |
| psnxy | 0.00796699524 | 0.0077419281 / 0.0077419281 / 0.00798797607 | 1.0290712 | bounded / bounded | within spread |
| q2mbxy | 1.62981451e-07 | 1.01048499e-07 / 1.04308128e-07 / 3.63215804e-07 | 1.5625 | bounded / growing | within spread |
| q2mvxy | 1.46282837e-05 | 1.45798549e-05 / 1.45798549e-05 / 1.47465616e-05 | 1.00332162 | bounded / bounded | within spread |
| qdewcxy | 4.41957582e-12 | 4.10427248e-12 / 4.80149254e-12 / 5.14521759e-12 | 0.92045875 | bounded / bounded | within spread |
| qdriprxy | 1.3038516e-08 | 3.30692274e-09 / 1.30166882e-08 / 1.35260052e-08 | 1.00167691 | growing / growing | within spread |
| qdripsxy | 8.09177436e-09 | 8.10950951e-09 / 2.02753654e-08 / 3.43343345e-08 | 0.399093886 | growing / growing | below spread (no excess) |
| qevacxy | 1.65148595e-06 | 9.10313247e-08 / 1.65145036e-06 / 1.82809481e-06 | 1.00002155 | growing / growing | within spread |
| qfrocxy | 8.70969963e-14 | 1.7841284e-13 / 1.85296223e-13 / 3.10640402e-12 | 0.470041941 | bounded / bounded | below spread (no excess) |
| qfrzcxy | 2.54953193e-07 | 2.42769602e-07 / 6.0772345e-07 / 2.20591227e-06 | 0.419521729 | growing / growing | within spread |
| qfx | 2.39990186e-07 | 2.38294888e-07 / 2.39961082e-07 / 2.40863301e-07 | 1.00012129 | bounded / bounded | within spread |
| qintrxy | 1.30394255e-08 | 3.29237082e-09 / 1.30285116e-08 / 1.35160008e-08 | 1.0008377 | growing / growing | within spread |
| qintsxy | 0 | 9.31322575e-10 / 1.78988557e-09 / 1.87719706e-09 | 0 | bounded / bounded | below spread (no excess) |
| qmeltcxy | 7.9814231e-07 | 5.27358679e-07 / 7.97658004e-07 / 7.97712119e-07 | 1.00060716 | growing / growing | comparable |
| qmeltxy | 2.2252425e-06 | 1.20004552e-06 / 2.2252425e-06 / 2.2252425e-06 | 1 | growing / growing | within spread |
| qrainxy | 1.3038516e-08 | 3.2960088e-09 / 1.30239641e-08 / 1.35114533e-08 | 1.00111732 | growing / growing | within spread |
| qsfc | 2.50646845e-05 | 2.50674784e-05 / 2.50674784e-05 / 2.52565369e-05 | 0.999888542 | bounded / bounded | below spread (no excess) |
| qsnbotxy | 1.38443284e-08 | 4.69844963e-09 / 1.39316398e-08 / 2.80415406e-08 | 0.993732863 | growing / growing | within spread |
| qsnfroxy | 2.30215846e-12 | 1.79234405e-12 / 1.80033766e-12 / 1.88826732e-12 | 1.27873705 | growing / bounded | comparable |
| qsnowxy | 8.09177436e-09 | 8.10950951e-09 / 2.02753654e-08 / 3.43343345e-08 | 0.399093886 | growing / growing | below spread (no excess) |
| qsnsubxy | 4.93875518e-09 | 1.70734893e-09 / 4.92639174e-09 / 4.93758989e-09 | 1.00250963 | growing / growing | comparable |
| qsubcxy | 1.68168344e-06 | 4.0587679e-08 / 1.68168344e-06 / 1.85890053e-06 | 1 | growing / growing | within spread |
| qtdrain | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| qthrorxy | 0 | 2.05545803e-10 / 3.88808985e-10 / 3.90173227e-10 | 0 | bounded / bounded | below spread (no excess) |
| qthrosxy | 0 | 2.40106601e-10 / 3.52883944e-10 / 4.2564352e-10 | 0 | bounded / bounded | below spread (no excess) |
| radswdirfrac | 0 | 5.96046448e-08 / 5.96046448e-08 / 5.96046448e-08 | 0 | bounded / bounded | below spread (no excess) |
| radswvisfrac | 0 | 5.96046448e-08 / 5.96046448e-08 / 5.96046448e-08 | 0 | bounded / bounded | below spread (no excess) |
| rainlsm | 0 | 1.91357685e-09 / 3.82715371e-09 / 3.82715371e-09 | 0 | bounded / bounded | below spread (no excess) |
| rechxy | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| rs | 0.63269043 | 0.239990234 / 0.637207031 / 0.638427734 | 0.992911877 | growing / growing | within spread |
| rsshaxy | 1.86962891 | 0.705810547 / 1.88330078 / 1.88720703 | 0.992740472 | growing / growing | within spread |
| rssunxy | 1.86962891 | 0.765899658 / 1.88330078 / 1.88720703 | 0.992740472 | growing / growing | within spread |
| rtmassxy | 0 | 3.05175781e-05 / 3.05175781e-05 / 3.05175781e-05 | 0 | bounded / bounded | below spread (no excess) |
| runsbxy | 4.31464287e-09 | 6.97036739e-09 / 7.4505806e-09 / 9.61881597e-09 | 0.579101562 | growing / growing | below spread (no excess) |
| runsfxy | 1.21560879e-05 | 2.4262059e-05 / 2.42888927e-05 / 2.43154354e-05 | 0.500479294 | growing / growing | below spread (no excess) |
| sagxy | 1.05268097 | 0.000499725342 / 1.05270386 / 1.06436157 | 0.999978258 | growing / growing | within spread |
| savxy | 2.67179871 | 0.000396728516 / 2.67178345 / 2.69961548 | 1.00000571 | growing / growing | within spread |
| sfcrunoff | 2.42702663e-05 | 2.4586916e-05 / 3.67350876e-05 / 3.68654728e-05 | 0.660683501 | growing / growing | below spread (no excess) |
| sh2o | 2.65240669e-06 | 7.04824924e-06 / 7.31647015e-06 / 7.31647015e-06 | 0.362525458 | bounded / bounded | below spread (no excess) |
| shbxy | 0.417667389 | 0.000857621431 / 0.417669296 / 0.419559479 | 0.999995433 | growing / growing | within spread |
| shcxy | 1.76599121 | 0.99004364 / 1.76198578 / 1.76966858 | 1.00227325 | growing / growing | within spread |
| shgxy | 0.20987165 | 0.122307301 / 0.209761024 / 0.209761024 | 1.00052739 | growing / growing | comparable |
| smcwtdxy | 0 | 2.98023224e-08 / 2.98023224e-08 / 2.98023224e-08 | 0 | bounded / bounded | below spread (no excess) |
| smois | 1.13248825e-06 | 1.78813934e-06 / 1.96695328e-06 / 2.20537186e-06 | 0.575757576 | growing / growing | below spread (no excess) |
| smoiseq | 0 | 2.98023224e-08 / 2.98023224e-08 / 2.98023224e-08 | 0 | bounded / bounded | below spread (no excess) |
| smstav | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| smstot | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| sneqvoxy | 3.61204147e-05 | 6.10351562e-05 / 6.10351562e-05 / 9.15527344e-05 | 0.591796875 | growing / growing | below spread (no excess) |
| snicexy | 0.000249862671 | 8.39233398e-05 / 0.000253200531 / 0.000502586365 | 0.986817326 | growing / growing | within spread |
| snliqxy | 0.000277876854 | 9.43541527e-05 / 0.000278949738 / 0.000559568405 | 0.996153846 | growing / growing | within spread |
| snow | 3.61204147e-05 | 6.10351562e-05 / 6.10351562e-05 / 9.15527344e-05 | 0.591796875 | growing / growing | below spread (no excess) |
| snowc | 1.93119049e-05 | 1.83880329e-05 / 2.59280205e-05 / 3.97861004e-05 | 0.744827586 | growing / growing | within spread |
| snowenergy | 0.0102539062 | 0.0246582031 / 0.0261230469 / 0.029296875 | 0.392523364 | bounded / growing | below spread (no excess) |
| snowh | 1.08778477e-06 | 7.15255737e-07 / 1.11758709e-06 / 2.25007534e-06 | 0.973333333 | growing / growing | within spread |
| snowlsm | 0 | 1.92085281e-09 / 3.75439413e-09 / 3.87080945e-09 | 0 | bounded / bounded | below spread (no excess) |
| soilenergy | 0.0815429688 | 0.719726562 / 0.729736328 / 0.729980469 | 0.111743058 | bounded / growing | below spread (no excess) |
| stblcpxy | 0 | 6.10351562e-05 / 6.10351562e-05 / 6.10351562e-05 | 0 | bounded / bounded | below spread (no excess) |
| stmassxy | 0 | 3.81469727e-06 / 3.81469727e-06 / 3.81469727e-06 | 0 | bounded / bounded | below spread (no excess) |
| t2mbxy | 0.0029296875 | 6.10351562e-05 / 0.0029296875 / 0.00305175781 | 1 | growing / growing | within spread |
| t2mvxy | 0.0282592773 | 0.0272521973 / 0.0281677246 / 0.0281677246 | 1.00325027 | bounded / growing | comparable |
| tahxy | 0.0555419922 | 0.0533447266 / 0.0555114746 / 0.0555114746 | 1.00054975 | growing / growing | comparable |
| taussxy | 0 | 1.40129846e-45 / 1.40129846e-45 / 1.40129846e-45 | 0 | bounded / bounded | below spread (no excess) |
| tgbxy | 0.0354919434 | 9.15527344e-05 / 0.0354919434 / 0.0360107422 | 1 | growing / growing | within spread |
| tgvxy | 0.0193786621 | 0.0193786621 / 0.0193786621 / 0.0196228027 | 1 | bounded / bounded | within spread |
| tgxy | 0.0174255371 | 0.0174255371 / 0.0174560547 / 0.0176391602 | 0.998251748 | bounded / bounded | within spread |
| tradxy | 0.073638916 | 0.0631103516 / 0.0631408691 / 0.0638122559 | 1.1662639 | bounded / bounded | comparable |
| trxy | 0.47088623 | 0.470863342 / 0.470870972 / 0.470870972 | 1.00003241 | bounded / bounded | comparable |
| tsk | 0.073638916 | 0.0631103516 / 0.0631408691 / 0.0638122559 | 1.1662639 | bounded / bounded | comparable |
| tslb | 0.000427246094 | 0.00119018555 / 0.0012512207 / 0.0012512207 | 0.341463415 | bounded / bounded | below spread (no excess) |
| tsnoxy | 0.000366210938 | 0.000244140625 / 0.000274658203 / 0.000366210938 | 1.33333333 | growing / bounded | within spread |
| tvxy | 0.0522766113 | 0.0522766113 / 0.0522766113 / 0.0528259277 | 1 | bounded / bounded | within spread |
| udrunoff | 3.91155481e-07 | 1.19581819e-06 / 1.29640102e-06 / 1.43423676e-06 | 0.301724138 | growing / growing | below spread (no excess) |
| waxy | 0 | 0.00048828125 / 0.00048828125 / 0.00048828125 | 0 | bounded / bounded | below spread (no excess) |
| wgapxy | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| woodxy | 0 | 3.05175781e-05 / 3.05175781e-05 / 3.05175781e-05 | 0 | bounded / bounded | below spread (no excess) |
| wslakexy | 0 | 1.40129846e-45 / 1.40129846e-45 / 1.40129846e-45 | 0 | bounded / bounded | below spread (no excess) |
| wtxy | 0 | 0.00048828125 / 0.00048828125 / 0.00048828125 | 0 | bounded / bounded | below spread (no excess) |
| xsaixy | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| z0 | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| znt | 0 | 0 / 0 / 0 | — | bounded / bounded | both zero magnitude |
| zsnsoxy | 1.1920929e-06 | 9.53674316e-07 / 1.1920929e-06 / 2.38418579e-06 | 1 | growing / growing | within spread |
| zwtxy | 0 | 2.38418579e-07 / 2.38418579e-07 / 2.38418579e-07 | 0 | bounded / bounded | below spread (no excess) |

The following historical evidence block is copied byte for byte from W6c. Its contraction proof, integer-power probe, mutant table, coverage table and unreached list are unchanged. References inside it to fresh executions describe W6b, not new W6d runs.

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
