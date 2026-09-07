PASS

W6b G1 closure, 2026-09-05. PASS means arithmetic equivalence is proved with `-Mnofma`, every normal host difference is explained by a reproduced contraction tree, and device behavior is measured and classified. **It does not mean the device envelope is small, uniformly bounded, or an acceptance tolerance has been met.** No tolerance was introduced. The device has growing fields over the measured horizon; growth without bound is not established by a finite run.

The original W6 host-failure interpretation is superseded by this requested deviation from the plan. The correct host criterion is: **`-Mnofma` bit-identity is the arithmetic-equivalence proof; normal-codegen differences are a documented contraction envelope, with maxima per field.** The old requirement of bit-identity under both normal and `-Mnofma` code generation is withdrawn for this task. The proof applies to the covered fixture and capability envelope.

The RRTMG staging precedent is explicit in [LW16 discrepancy resolution](../../lw16_discrepancy/README.md): the accepted result is bit-identity with contraction disabled on host and device, backed by full WRF jobs 5560859/5560863. The [SW17 resolution](../../sw17_validation/README.md) uses the same acceptance wording, with strict job 5564453 and paired file identity. [RRTMG_GPU_DIAGNOSIS.md](../../../RRTMG_GPU_DIAGNOSIS.md) separately records that CPU/device EXP discrepancies persist in both normal and no-FMA builds. These records support distinguishing contraction from arithmetic defects and from device math differences; they do not authorize a numerical tolerance.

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

Device runs use the unchanged 128-column warm/mixed/snowy/patchy fixture, its deterministic forcing, a 60-second timestep, and independently executed step counts **1, 2, 5, 10, 30, 100, 300** (through five hours). [Harness-only diff](w6b/trajectory_driver.diff) adds an explicit choice: `replay` resets the port to the upstream state before every step; `independent` carries the port’s own state forward and applies the same forcing to both. Both start from identical fixture state. Physics objects and flags are reused unchanged from W6; 316 snapshot source hashes are verified. Device flags remain `-Mnofma -acc=gpu -gpu=cuda12.9,cc70,lineinfo,mem:managed,ptxinfo,nofma,noflushz -Minfo=accel`, with NVHPC 25.9.

Every shorter run is verified to be the exact binary prefix of its separately executed 300-step run, including both input and output streams. All 21 forcing/time fields match in both trajectories at every step; every replay input pair matches entirely; independent inputs match entirely at step 1. Each run completes all columns with no nonfinite outputs or incomplete dispatch steps and recorded GPU launches. The replay’s first 30 outputs exactly reproduce W6. The independent upstream trajectory matches replay, and a separate 300-step no-FMA **host independent** control is bit-identical for all **31,027,200 values**. This checks the harness change without making a WRF residency claim.

The old W6 maxima `canhsxy=0.631093085`, `hfx=0.608573914` are therefore **one-step discrepancies sampled along an evolving upstream state**, not accumulated device trajectory errors. The independent run is what measures propagation of earlier device differences. The same forcing does not imply equal states after step 1.

For a field, `E(n)` is the maximum absolute difference across columns, levels and the four fixtures **at step n**. Relative maxima use `abs(port-reference)/abs(reference)` independently, with infinity for a nonzero discrepancy against zero. `C(n)=max(E(1),...,E(n))` is the cumulative maximum; its monotonicity is automatic and is never used alone as evidence of accumulation. [device_envelope_vs_steps.tsv](device_envelope_vs_steps.tsv) contains endpoint and cumulative absolute/relative maxima, counts, locations, typical magnitudes and trends for every field, fixture and step count (11,830 rows). The JSON retains every individual step.

The step-1 injection is identical in replay and independent runs and has no previous trajectory error. The main fields are:

| Field | Step-1 max abs | Step-1 max relative | Reference mean absolute magnitude |
|---|---|---|---|
| canhsxy | 0.005084157 | 0.0039918766 | 1.6710264 |
| hfx | 0.0044555664 | 0.00052768262 | 65.888256 |
| shcxy | 0.0043106079 | 6.7146977e-05 | 64.433311 |
| lh | 0.0014801025 | 0.00064189806 | 66.651319 |
| eahxy | 0.0010986328 | 7.208644e-07 | 1395.9802 |
| trxy | 0.0013885498 | 5.3125104e-05 | 49.909676 |
| evcxy | 0.00053405762 | 0.0015831454 | 6.4500621 |
| grdflx | 0.00043487549 | 0.00051971632 | 61.614211 |
| soilenergy | 0 | 0 | 27819.829 |

Increasing-length cumulative maxima for the main fields follow. Each entry is **replay / independent**. These maxima bound the observed run of that length, not future steps:

| Field | 1 steps | 2 steps | 5 steps | 10 steps | 30 steps | 100 steps | 300 steps |
|---|---|---|---|---|---|---|---|
| canhsxy | 0.005084157 / 0.005084157 | 0.0083919764 / 0.0083246231 | 0.443995 / 0.44197738 | 0.443995 / 0.44197738 | 0.63109308 / 0.63527918 | 2.0029238 / 1.8025954 | 2.0029238 / 2.0420198 |
| hfx | 0.0044555664 / 0.0044555664 | 0.0079803467 / 0.0079803467 | 0.28149414 / 0.28846741 | 0.28149414 / 0.28846741 | 0.60857391 / 0.61279297 | 0.72218323 / 0.61279297 | 0.80125427 / 1.6468506 |
| shcxy | 0.0043106079 / 0.0043106079 | 0.0079040527 / 0.0079040527 | 0.29322815 / 0.29940796 | 0.29322815 / 0.29940796 | 0.61035919 / 0.61456299 | 0.82393646 / 0.64241028 | 0.99003601 / 1.7659912 |
| lh | 0.0014801025 / 0.0014801025 | 0.0014801025 / 0.0014801025 | 0.10115051 / 0.10035706 | 0.10115051 / 0.10035706 | 0.18113708 / 0.18121338 | 0.57748413 / 0.50338745 | 0.57748413 / 0.79608917 |
| eahxy | 0.0010986328 / 0.0010986328 | 0.0010986328 / 0.0010986328 | 0.012695312 / 0.032714844 | 0.012695312 / 0.032714844 | 0.12438965 / 0.12438965 | 3.9068604 / 3.9072266 | 3.9068604 / 3.9697266 |
| trxy | 0.0013885498 / 0.0013885498 | 0.0013885498 / 0.0013885498 | 0.092437744 / 0.090988159 | 0.092437744 / 0.090988159 | 0.092437744 / 0.090988159 | 0.45956421 / 0.42740631 | 0.45956421 / 0.47088623 |
| evcxy | 0.00053405762 / 0.00053405762 | 0.00077819824 / 0.00077819824 | 0.0009765625 / 0.0010223389 | 0.0009765625 / 0.0076599121 | 0.089324951 / 0.089439392 | 0.21918488 / 0.264534 | 0.21918488 / 0.63681746 |
| grdflx | 0.00043487549 / 0.00043487549 | 0.00043487549 / 0.00043487549 | 0.025100708 / 0.035171509 | 0.025100708 / 0.035171509 | 0.041038513 / 0.041027069 | 0.34754944 / 0.34581757 | 0.40692139 / 0.76528931 |
| soilenergy | 0 / 0 | 0 / 0 | 0.0078125 / 0 | 0.0078125 / 0 | 0.0078125 / 0.0234375 | 0.0234375 / 0.081542969 | 0.0234375 / 0.081542969 |
| savxy | 1.5258789e-05 / 1.5258789e-05 | 6.1035156e-05 / 6.1035156e-05 | 6.1035156e-05 / 6.1035156e-05 | 6.1035156e-05 / 6.1035156e-05 | 6.1035156e-05 / 6.1035156e-05 | 9.1552734e-05 / 9.1552734e-05 | 9.1552734e-05 / 2.6717987 |
| fsaxy | 1.5258789e-05 / 1.5258789e-05 | 6.1035156e-05 / 6.1035156e-05 | 6.1035156e-05 / 6.1035156e-05 | 0.00012207031 / 0.00012207031 | 0.00012207031 / 0.00012207031 | 0.00012207031 / 0.00016403198 | 0.00012207031 / 1.6191101 |
| rssunxy | 0 / 0 | 0.00024414062 / 0.0034179688 | 0.0009765625 / 0.41259766 | 0.0009765625 / 0.41259766 | 0.0009765625 / 0.41259766 | 0.0009765625 / 0.80822754 | 0.0009765625 / 1.8696289 |

Classification uses the actual step series, with no numerical tolerance. Fit `E(n)=a+b*n` by ordinary least squares over all 300 steps and independently over the last 150. `growing` means both slopes are positive and either (a) sampled endpoints are nondecreasing with an increase at the final sample, or (b) the maximum in steps 201–300 exceeds both disjoint earlier 100-step block maxima. Otherwise the finite-window label is `bounded` (flat or oscillating by this rule). Case (b) includes oscillations with expanding peaks; it does **not** claim monotone pointwise errors. The analogous 30-step classification and fits use three disjoint 10-step windows. These descriptive labels are not pass/fail tolerances, confidence tests, or proofs of an asymptotic bound.

Over 300 steps, pooled independent envelopes classify **67 fields as growing and 102 as bounded/oscillating**; replay classifies 22 growing and 147 bounded/oscillating. There are 89 fields growing in at least one individual fixture. A pooled maximum can hide growth in a smaller-magnitude fixture: `soilenergy`, for example, is pooled-oscillatory but grows in warm/snowy by the stated rule. The full per-fixture classification is retained in the TSV/JSON and the table below. Of the 169 fields, 59 are exact throughout the independent 300-step run; 66 are exact throughout replay.

The main trend evidence uses disjoint windows, avoiding the tautological growth of cumulative maxima. Slopes have field units per 60-second step; `a`, `b`, and R² describe the pooled independent `E(n)` fit. Low R² indicates that a straight line explains little of the intermittent variation:

| Field | Replay peaks 1–100 / 101–200 / 201–300 | Independent peaks 1–100 / 101–200 / 201–300 | a | b / step | R² | Verdict |
|---|---|---|---|---|---|---|
| canhsxy | 2.0029238 / 0.49312043 / 1.5861709 | 1.8025954 / 2.0420198 / 1.5824881 | 0.17773202 | -8.7912058e-06 | 5.5288962e-06 | bounded |
| hfx | 0.72218323 / 0.31095886 / 0.80125427 | 0.61279297 / 0.71961212 / 1.6468506 | 0.087074045 | 0.00016651044 | 0.005845076 | growing |
| shcxy | 0.82393646 / 0.32881165 / 0.99003601 | 0.64241028 / 0.82968903 / 1.7659912 | 0.092014217 | 0.00017852323 | 0.0056756421 | growing |
| lh | 0.57748413 / 0.20051575 / 0.23458862 | 0.50338745 / 0.60247803 / 0.79608917 | 0.043955097 | 5.1273409e-05 | 0.0017445295 | growing |
| eahxy | 3.9068604 / 0.11108398 / 0.27160645 | 3.9072266 / 3.9697266 / 0.27172852 | 0.15112667 | -0.00034347899 | 0.0030320091 | bounded |
| trxy | 0.45956421 / 0.092300415 / 0.094894409 | 0.42740631 / 0.47088623 / 0.17331767 | 0.030815768 | -1.7693259e-05 | 0.00054848429 | bounded |
| evcxy | 0.21918488 / 0.1076889 / 0.14224243 | 0.264534 / 0.23099518 / 0.63681746 | 0.019345803 | 5.5171933e-05 | 0.0067648082 | growing |
| grdflx | 0.34754944 / 0.04643631 / 0.40692139 | 0.34581757 / 0.36393738 / 0.76528931 | 0.011861623 | 6.4461982e-05 | 0.0049778187 | growing |
| soilenergy | 0.0234375 / 0.0078125 / 0.0078125 | 0.081542969 / 0.03125 / 0.046875 | 0.010673273 | 9.9282136e-05 | 0.44336442 | bounded |
| savxy | 9.1552734e-05 / 9.1552734e-05 / 9.1552734e-05 | 9.1552734e-05 / 9.1552734e-05 / 2.6717987 | -0.023924741 | 0.00027427109 | 0.013012306 | growing |
| fsaxy | 0.00012207031 / 0.00012207031 / 0.00012207031 | 0.00016403198 / 0.00032806396 / 1.6191101 | -0.014506451 | 0.00016753329 | 0.013225018 | growing |
| rssunxy | 0.0009765625 / 0.0009765625 / 0.0009765625 | 0.80822754 / 0.76571655 / 1.8696289 | 0.04915995 | 0.00013353048 | 0.0045957814 | growing |

Thus `canhsxy` has oscillating peaks, while `hfx`, `shcxy`, `lh`, `grdflx` and several radiation/state fields have expanding independent envelopes. At 30 steps, pooled `hfx` looks oscillatory; the extension to 300 reveals later larger peaks. Replay itself can have increasing peaks as the common upstream state changes, so a growing replay field is **not evidence of device accumulation**. For `hfx`, replay peaks are 0.722183, 0.310959, 0.801254 W/m², while independent peaks are 0.612793, 0.719612, 1.646851 W/m². The final independent maximum occurs at mixed step 273, `(23,1)`. No extrapolation of the fitted line beyond the tested five hours is justified. **Unbounded growth is unverified; a uniformly flat device envelope is refuted by these runs.** W7/W8 cannot claim a universally bounded rounding envelope from G1 and must measure integration, state/branch sensitivity and error growth in their own fixtures.

Physical magnitude matters particularly for canopy storage. Define “typical” as `mean(abs(reference))` over all columns/steps of the **fixture containing the worst absolute difference**, including zeros. This avoids signed-mean cancellation and a near-zero single reference denominator. These are measured field scales, not thresholds. Units come from [NoahmpIOVarType](snapshot_v1/common/NoahmpIOVarType.F90): canopy storage change and fluxes are W/m², canopy vapor pressure is Pa, resistance is s/m, soil energy is kJ/m².

| Run / steps | Field | Unit | Worst fixture | Max abs | Typical magnitude | Max abs / typical | Reference at max abs |
|---|---|---|---|---|---|---|---|
| replay/30 | canhsxy | W/m² | mixed | 0.63109308 | 1.2003762 | 52.574609% | 1.1278194 |
| replay/30 | hfx | W/m² | mixed | 0.60857391 | 78.270096 | 0.77753055% | 85.105026 |
| replay/30 | shcxy | W/m² | mixed | 0.61035919 | 77.090283 | 0.79174594% | 86.14994 |
| replay/30 | lh | W/m² | warm | 0.18113708 | 199.38218 | 0.090849185% | 237.61209 |
| replay/30 | eahxy | Pa | warm | 0.12438965 | 1409.1501 | 0.0088272816% | 1470.157 |
| replay/30 | trxy | W/m² | warm | 0.092437744 | 94.849378 | 0.097457406% | 129.74156 |
| replay/30 | evcxy | W/m² | warm | 0.089324951 | 77.051325 | 0.11592916% | 107.43782 |
| independent/300 | canhsxy | W/m² | warm | 2.0420198 | 1.5157122 | 134.72346% | -1.4704938 |
| independent/300 | hfx | W/m² | mixed | 1.6468506 | 79.08209 | 2.0824571% | 122.69492 |
| independent/300 | shcxy | W/m² | mixed | 1.7659912 | 76.315587 | 2.3140636% | 120.04693 |
| independent/300 | lh | W/m² | mixed | 0.79608917 | 59.146345 | 1.3459651% | 6.9679074 |
| independent/300 | eahxy | Pa | warm | 3.9697266 | 1431.2203 | 0.27736656% | 1445.7175 |
| independent/300 | trxy | W/m² | warm | 0.47088623 | 94.437153 | 0.49862392% | 119.14647 |
| independent/300 | evcxy | W/m² | mixed | 0.63681746 | 24.812899 | 2.5664775% | 4.7827077 |
| independent/300 | savxy | W/m² | mixed | 2.6717987 | 172.13339 | 1.5521676% | 170.33557 |
| independent/300 | fsaxy | W/m² | mixed | 1.6191101 | 242.27121 | 0.6683048% | 209.3367 |
| independent/300 | rssunxy | s/m | mixed | 1.8696289 | 3194.4756 | 0.058526943% | 3716.1113 |
| independent/300 | soilenergy | kJ/m² | mixed | 0.081542969 | 20362.732 | 0.00040045201% | -6118.5806 |

The original 0.6311 W/m² canopy-storage discrepancy is 52.6% of its mixed-fixture typical magnitude (about 1.20 W/m²), not a small fraction of O(100). The original 0.6086 W/m² `hfx` discrepancy is 0.778% of its mixed-fixture typical 78.27 W/m². At 300 independent steps, `canhsxy` reaches 2.0420 W/m², 134.7% of its worst-fixture typical 1.5157 W/m²; `hfx` reaches 1.64685 W/m², 2.082% of its typical 79.0821 W/m². These are maxima compared with typical scales, not typical errors. Pooled and endpoint scales are additionally retained in the TSV.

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

The following per-field table gives **independent endpoint max absolute / max relative** at every requested run length. Maxima are pooled over all four fixtures and all levels; the absolute and relative maxima may be at different coordinates. Relative infinity is retained where present. This table is separate from cumulative maxima above, so a late small endpoint cannot conceal an earlier large peak:

| Field | 1 steps: abs / rel | 2 steps: abs / rel | 5 steps: abs / rel | 10 steps: abs / rel | 30 steps: abs / rel | 100 steps: abs / rel | 300 steps: abs / rel |
|---|---|---|---|---|---|---|---|
| acc_dwaterxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0.00048828125 / 1 | 0.0009765625 / inf |
| acc_ecanxy | 1.2572855e-08 / 0.0015830516 | 1.8859282e-08 / 0.022131174 | 2.4447218e-08 / 0.0022747063 | 3.3294782e-08 / 4.6095401e-05 | 5.1804818e-08 / 5.7064395e-05 | 4.1033491e-07 / 0.0017055584 | 1.5483238e-07 / 0.00068774942 |
| acc_edirxy | 2.0954758e-09 / 0.00064192008 | 3.3178367e-09 / 3.6507479e-05 | 2.2386666e-07 / 0.00092434017 | 3.3178367e-09 / 6.7581654e-05 | 4.4819899e-09 / 0.00030124858 | 2.6542693e-08 / 0.0005316536 | 9.4296411e-09 / 0.0016922328 |
| acc_etranixy | 3.4816594e-13 / 5.3182911e-05 | 2.2382096e-13 / 2.6591511e-05 | 2.2758684e-11 / 0.0014358378 | 1.6342483e-13 / 4.6252191e-05 | 2.0072832e-13 / 5.7562663e-05 | 1.3500312e-12 / 0.0017143097 | 3.2329694e-13 / 9.3473037e-05 |
| acc_etranxy | 3.3061951e-08 / 5.3034183e-05 | 2.165325e-08 / 2.6521411e-05 | 2.1746382e-06 / 0.001435727 | 1.5599653e-08 / 4.6163156e-05 | 1.9092113e-08 / 5.7518438e-05 | 1.2741657e-07 / 0.0017142485 | 3.0966476e-08 / 9.3023365e-05 |
| acc_glaflwxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| acc_prcpxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| acc_qinsurxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 1.2081003e-11 / 0.00041009251 |
| acc_qsevaxy | 3.5527137e-14 / 3.1202721e-06 | 5.5067062e-14 / 5.7721842e-06 | 3.7312375e-12 / 0.00066196546 | 5.5067062e-14 / 5.2073657e-06 | 7.4606987e-14 / 5.9511234e-06 | 4.4231285e-13 / 3.0200667e-05 | 1.5809576e-13 / 9.0208295e-06 |
| acc_ssoilxy | 0.00043487549 / 0.00051971632 | 0.00029754639 / 0.00013354066 | 0.034538269 / 0.00063489962 | 0.00042724609 / 0.00052498686 | 0.00045776367 / 0.00036510025 | 0.032238007 / 0.0012349588 | 0.0011672974 / 0.0032730973 |
| acsnom | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 9.5367432e-06 / 0.0011741913 | 1.0967255e-05 / 2.0580753e-05 | 0.0002412796 / 0.00091049694 |
| acsnow | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| albedo | 2.9802322e-08 / 1.1916345e-07 | 1.1920929e-07 / 3.28173e-07 | 1.7881393e-07 / 2.8441581e-07 | 1.7881393e-07 / 3.2765203e-07 | 2.3841858e-07 / 4.3604025e-07 | 8.3446503e-07 / 1.2044401e-06 | 5.0365925e-06 / 1.8890856e-05 |
| alboldxy | 0 / 0 | 0 / 0 | 1.1920929e-07 / 1.8342244e-07 | 2.3841858e-07 / 3.6564044e-07 | 7.1525574e-07 / 1.0831134e-06 | 1.6093254e-06 / 2.337061e-06 | 2.9802322e-06 / 3.9912078e-06 |
| albsfcdifxy | 2.9802322e-08 / 7.465883e-08 | 8.9406967e-08 / 2.0376076e-07 | 1.1920929e-07 / 1.9017336e-07 | 1.7881393e-07 / 3.0311917e-07 | 1.7881393e-07 / 4.5312977e-07 | 7.7486038e-07 / 1.1210999e-06 | 1.4990568e-05 / 3.9289269e-05 |
| albsfcdirxy | 5.9604645e-08 / 1.5129648e-07 | 5.9604645e-08 / 2.2694754e-07 | 1.4901161e-07 / 3.3129881e-07 | 1.7881393e-07 / 3.021353e-07 | 1.7881393e-07 / 5.2697371e-07 | 7.7486038e-07 / 1.1210999e-06 | 1.5050173e-05 / 4.9385711e-05 |
| albsnowdifxy | 0 / 0 | 0 / 0 | 1.1920929e-07 / 1.8342244e-07 | 2.3841858e-07 / 3.6564044e-07 | 7.1525574e-07 / 1.0831134e-06 | 1.6093254e-06 / 2.337061e-06 | 2.9802322e-06 / 3.9912078e-06 |
| albsnowdirxy | 0 / 0 | 0 / 0 | 1.1920929e-07 / 1.8342244e-07 | 2.3841858e-07 / 3.6564044e-07 | 7.1525574e-07 / 1.0831134e-06 | 1.6093254e-06 / 2.337061e-06 | 2.9802322e-06 / 3.9912078e-06 |
| albsoildifxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 5.9604645e-08 / 4.871852e-07 | 1.5646219e-07 / 1.7155779e-06 | 0 / 0 |
| albsoildirxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 5.9604645e-08 / 4.871852e-07 | 1.5646219e-07 / 1.7155779e-06 | 0 / 0 |
| aparxy | 7.6293945e-06 / 8.2287223e-08 | 1.5258789e-05 / 1.5762235e-07 | 3.0517578e-05 / 1.4651905e-07 | 3.0517578e-05 / 1.5789051e-07 | 1.5258789e-05 / 1.4523177e-07 | 1.5258789e-05 / 1.5867414e-07 | 0.00093841553 / 8.9036521e-06 |
| bgapxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| canhsxy | 0.005084157 / 0.0039918766 | 0.0083246231 / 0.12962958 | 0.44197738 / 0.24772535 | 0.0082592964 / 0.038823262 | 0.0057160854 / 0.073014602 | 0.37124252 / 0.18660025 | 0.008829236 / 0.0060120917 |
| canicexy | 6.519258e-09 / 4.6592783e-07 | 9.3132257e-09 / 6.7837087e-07 | 1.3969839e-08 / 1.2947918e-06 | 5.2154064e-08 / 4.9056465e-06 | 1.8253922e-06 / 3.4954148e-05 | 5.0067902e-06 / 4.5633961e-05 | 0.00012005121 / 0.0011475915 |
| canliqxy | 1.2107193e-08 / 6.2137853e-05 | 2.3283064e-08 / 4.7927725e-05 | 2.7939677e-08 / 0.00016064257 | 8.5681677e-08 / 0.00017922589 | 1.6018748e-06 / 0.0007400676 | 4.5895576e-06 / 0.0023081174 | 0.0001347959 / 0.00052416788 |
| canwat | 1.2107193e-08 / 1.085983e-06 | 2.3283064e-08 / 2.7271257e-06 | 2.7939677e-08 / 6.7612033e-06 | 8.5681677e-08 / 0.00017922589 | 2.2351742e-07 / 0.00018451965 | 1.0374933e-06 / 0.0023081174 | 1.475215e-05 / 0.00052416788 |
| chb2xy | 2.6077032e-08 / 2.8931711e-06 | 4.3772161e-08 / 7.7058067e-06 | 4.6566129e-08 / 6.6012139e-06 | 2.4214387e-08 / 3.104394e-06 | 3.0733645e-08 / 3.6711818e-06 | 7.1711838e-08 / 8.140231e-06 | 7.7299774e-08 / 9.3595792e-06 |
| chbxy | 4.2375177e-08 / 5.7591769e-06 | 4.2840838e-08 / 1.1854053e-05 | 5.4482371e-08 / 1.072699e-05 | 3.8649887e-08 / 5.6489012e-06 | 3.6787242e-08 / 5.6497179e-06 | 9.033829e-08 / 1.2912893e-05 | 9.4529241e-08 / 1.4848172e-05 |
| chleafxy | 2.9802322e-08 / 1.9299704e-07 | 2.9802322e-08 / 1.9643602e-07 | 1.2218952e-06 / 7.8620784e-06 | 2.9802322e-08 / 2.0728346e-07 | 2.9802322e-08 / 2.1078658e-07 | 1.4454126e-06 / 9.4505702e-06 | 1.937151e-07 / 1.3413007e-06 |
| chucxy | 6.2864274e-09 / 2.0790731e-06 | 4.8894435e-09 / 1.7394766e-06 | 7.5972639e-07 / 0.00025872736 | 6.0535967e-09 / 2.1673727e-06 | 8.1490725e-09 / 2.5436451e-06 | 1.0000076e-06 / 0.00035969527 | 2.0256266e-08 / 6.4071789e-06 |
| chv2xy | 2.7194619e-07 / 5.1824418e-06 | 2.4959445e-07 / 4.6710741e-06 | 4.3340027e-05 / 0.00070998629 | 2.4959445e-07 / 4.4341339e-06 | 3.5017729e-07 / 6.3736341e-06 | 4.953146e-05 / 0.00092336661 | 4.7683716e-07 / 8.6268321e-06 |
| chvxy | 2.4214387e-07 / 6.1479616e-06 | 2.2724271e-07 / 5.7847864e-06 | 3.8735569e-05 / 0.00083959104 | 2.2351742e-07 / 5.5795745e-06 | 3.1664968e-07 / 7.6013304e-06 | 4.5932829e-05 / 0.0011599386 | 4.3213367e-07 / 1.4848172e-05 |
| chxy | 2.2351742e-07 / 6.1613902e-06 | 2.0489097e-07 / 5.7365238e-06 | 3.4864992e-05 / 0.00082997112 | 2.0116568e-07 / 5.6134754e-06 | 2.8312206e-07 / 7.3935722e-06 | 4.1339546e-05 / 0.0011445995 | 3.8743019e-07 / 1.4848172e-05 |
| cmxy | 4.4703484e-08 / 4.2556376e-06 | 4.0046871e-08 / 4.8624967e-06 | 6.1756e-06 / 0.0005785649 | 3.8184226e-08 / 3.8755045e-06 | 5.5879354e-08 / 5.1150228e-06 | 7.8426674e-06 / 0.00079890732 | 7.3574483e-08 / 1.482254e-05 |
| deeprechxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| eahxy | 0.0010986328 / 7.208644e-07 | 0.0009765625 / 6.3934276e-07 | 0.032714844 / 2.5764665e-05 | 0.0010986328 / 7.8739462e-07 | 0.0028076172 / 2.1097691e-06 | 0.020263672 / 3.0171077e-05 | 0.008605957 / 1.5323988e-05 |
| ecanxy | 2.1100277e-10 / 0.0015830824 | 3.1286618e-10 / 0.022131133 | 4.0745363e-10 / 0.0022746977 | 5.5479177e-10 / 4.6112967e-05 | 8.6401997e-10 / 5.7072757e-05 | 6.8389454e-09 / 0.0017055659 | 2.5806912e-09 / 0.00068778983 |
| edirxy | 3.5470293e-11 / 0.00064190033 | 5.5479177e-11 / 3.6543842e-05 | 3.7307473e-09 / 0.00092433067 | 5.4569682e-11 / 6.7559248e-05 | 7.4578566e-11 / 0.00030125328 | 4.4201443e-10 / 0.00053161745 | 1.5825208e-10 / 0.0016922459 |
| eflxbxy | 9.5367432e-07 / 1.6122611e-07 | 1.4305115e-06 / 2.1995078e-07 | 9.5367432e-07 / 1.4665913e-07 | 1.4305115e-06 / 2.2005199e-07 | 1.4305115e-06 / 2.2031111e-07 | 1.2397766e-05 / 1.9170367e-06 | 2.0027161e-05 / 3.132958e-06 |
| emiss | 0 / 0 | 0 / 0 | 5.9604645e-08 / 5.9839592e-08 | 5.9604645e-08 / 5.9839874e-08 | 5.9604645e-08 / 6.2688941e-08 | 1.1920929e-07 / 1.1967684e-07 | 5.9604645e-08 / 6.2703182e-08 |
| etranxy | 5.5297278e-10 / 5.3072345e-05 | 3.601599e-10 / 2.6488092e-05 | 3.6245183e-08 / 0.0014357758 | 2.582965e-10 / 4.6185697e-05 | 3.2014214e-10 / 5.7536619e-05 | 2.1235564e-09 / 0.0017142057 | 5.1659299e-10 / 9.3045391e-05 |
| evbxy | 3.0517578e-05 / 0.00064189806 | 0.00015068054 / 3.6499451e-05 | 0.00014877319 / 0.00092434178 | 0.00015258789 / 6.7580457e-05 | 0.00024795532 / 0.00030125279 | 0.00045394897 / 0.00030913738 | 0.00046539307 / 0.0016921623 |
| evcxy | 0.00053405762 / 0.0015831454 | 0.00077819824 / 0.02213116 | 0.0010223389 / 0.013481441 | 0.0013961792 / 4.6179968e-05 | 0.0021705627 / 5.7069353e-05 | 0.017168045 / 0.0017055219 | 0.0073394775 / 0.00068778907 |
| evgxy | 0.00010108948 / 1.7427789e-05 | 0.0001411438 / 1.9444595e-05 | 0.010406494 / 0.00067155782 | 0.0001373291 / 2.0479496e-05 | 0.00019836426 / 1.1480197e-05 | 0.0011825562 / 0.00055029797 | 0.00039291382 / 8.6745806e-05 |
| fastcpxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| firaxy | 0.00035858154 / 4.5597733e-06 | 0.00038146973 / 4.7193245e-06 | 0.036056519 / 0.00052211844 | 0.00046539307 / 7.046688e-06 | 0.00044250488 / 7.0265505e-06 | 0.03477478 / 0.00051821795 | 0.0004196167 / 6.7049949e-06 |
| forcplsm | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| forcqlsm | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| forctlsm | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| forcwlsm | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| forczlsm | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| fpicexy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| fsaxy | 1.5258789e-05 / 6.5541172e-08 | 6.1035156e-05 / 2.4810507e-07 | 6.1035156e-05 / 4.6885721e-07 | 0.00012207031 / 4.7188759e-07 | 4.5776367e-05 / 5.9289678e-07 | 0.00015258789 / 2.5595387e-06 | 0.0015411377 / 8.6113665e-06 |
| fvegxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| fwetxy | 8.1956387e-08 / 7.9989628e-07 | 1.4901161e-07 / 1.7393977e-06 | 2.0861626e-07 / 4.4153768e-06 | 9.9465251e-07 / 0.00011958298 | 1.5534461e-06 / 0.00012315796 | 1.1945143e-05 / 0.0015400689 | 2.3901463e-05 / 0.00034956151 |
| gddxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| ghbxy | 4.196167e-05 / 0.00051971632 | 9.9182129e-05 / 0.00013354066 | 0.00017547607 / 0.00054680363 | 0.00020623207 / 0.00052498686 | 0.00038528442 / 0.00036510025 | 0.00098419189 / 0.017600484 | 0.0013618469 / 0.0034170986 |
| ghvxy | 0.00047302246 / 6.952547e-06 | 0.00032043457 / 5.8499348e-06 | 0.03837204 / 0.0006436553 | 0.00047302246 / 9.5561054e-06 | 0.00050354004 / 1.3560442e-05 | 0.035816193 / 0.00079791877 | 0.0012664795 / 2.7427172e-05 |
| gppxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| grainxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| grdflx | 0.00043487549 / 0.00051971632 | 0.00029754639 / 0.00013354066 | 0.034538269 / 0.00063489962 | 0.00042724609 / 0.00052498686 | 0.00045776367 / 0.00036510025 | 0.032238007 / 0.0012349588 | 0.0011672974 / 0.0032730973 |
| hfx | 0.0044555664 / 0.00052768262 | 0.0079803467 / 0.00029583399 | 0.28149414 / 0.0059098631 | 0.0086898804 / 0.00054377369 | 0.0044555664 / 0.00050692644 | 0.28132629 / 0.0041244979 | 0.0079421997 / 0.0014942523 |
| irbxy | 5.7220459e-05 / 1.6643488e-06 | 6.4849854e-05 / 1.7080974e-06 | 0.00012588501 / 3.2274445e-06 | 0.00010299683 / 2.7122842e-06 | 0.00012969971 / 1.8064797e-06 | 0.00019836426 / 2.5729287e-06 | 0.00026702881 / 3.9509062e-06 |
| ircxy | 0.00064086914 / 6.1127732e-06 | 0.0005569458 / 7.1519842e-06 | 0.057739258 / 0.00077778959 | 0.0005569458 / 8.9582908e-06 | 0.00064086914 / 1.2706396e-05 | 0.054550171 / 0.00083702248 | 0.00084686279 / 1.3029244e-05 |
| ireloss | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| irfivol | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| irgxy | 0.00037884712 / 0.0031309923 | 0.00030338764 / 0.0076592419 | 0.024313927 / 0.0027017092 | 0.00024414062 / 0.011494253 | 0.00030589104 / 0.00081059173 | 0.021982908 / 0.006345854 | 0.00061035156 / 0.0024421783 |
| irmivol | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| irnumfi | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| irnummi | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| irnumsi | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| irrsplh | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| irsivol | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| irwatfi | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| irwatmi | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| irwatsi | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| isnowxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| lai | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| lfmassxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| lh | 0.0014801025 / 0.00064189806 | 0.0013580322 / 3.6499451e-05 | 0.10035706 / 0.0013253336 | 0.0012512207 / 6.7580457e-05 | 0.0016326904 / 0.00030125279 | 0.022918701 / 0.0016411602 | 0.0069656372 / 0.0016921623 |
| neexy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| nppxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| pahbxy | 0 / 0 | 3.194809e-05 / 1.4213349e-05 | 6.3896179e-05 / 0.00043052683 | 6.3896179e-05 / 0.0001106185 | 6.4373016e-05 / 1.2672277e-05 | 6.3896179e-05 / 8.2889601e-06 | 6.4849854e-05 / 0.00037731346 |
| pahgxy | 0 / 0 | 6.0558319e-05 / 0.00017786925 | 6.0558319e-05 / 0.00026482019 | 6.0498714e-05 / 0.00065570958 | 3.0636787e-05 / 0.0010694129 | 6.0528517e-05 / 0.00022178416 | 6.043911e-05 / 0.0011456484 |
| pahvxy | 0 / 0 | 0.00016975403 / 3.648682e-05 | 0.00016880035 / 0.00026484583 | 0.00016975403 / 0.00065573431 | 8.4877014e-05 / 0.0010694925 | 0.00016927719 / 0.00018395156 | 0.00016927719 / 0.0011456809 |
| pahxy | 0 / 0 | 0.00011539459 / 1.8428173e-05 | 0.00011348724 / 1 | 0.00011539459 / inf | 6.3896179e-05 / inf | 0.00011539459 / 2 | 0.00011539459 / inf |
| pgsxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| pondingxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| psnxy | 0 / 0 | 3.6239624e-05 / 5.3158638e-06 | 0.00021362305 / 8.0072697e-05 | 2.8610229e-05 / 5.3330482e-06 | 3.4332275e-05 / 8.0782658e-06 | 3.0517578e-05 / 5.436752e-06 | 2.2888184e-05 / 7.6856932e-06 |
| q2mbxy | 2.514571e-08 / 2.8148771e-06 | 2.514571e-08 / 2.9870174e-06 | 2.7008355e-08 / 3.1755925e-06 | 2.514571e-08 / 2.9188678e-06 | 2.4214387e-08 / 2.8712169e-06 | 2.7008355e-08 / 3.3511987e-06 | 2.7939677e-08 / 3.3496863e-06 |
| q2mvxy | 5.5879354e-09 / 6.7591659e-07 | 5.5879354e-09 / 6.3579312e-07 | 3.7252903e-08 / 4.7029499e-06 | 6.519258e-09 / 7.8599554e-07 | 5.5879354e-09 / 6.953957e-07 | 4.2840838e-08 / 1.0598351e-05 | 1.6065314e-08 / 4.2005869e-06 |
| qdewcxy | 0 / 0 | 1.2989609e-14 / 8.4755505e-06 | 3.8851145e-12 / 0.0022746977 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| qdriprxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| qdripsxy | 0 / 0 | 4.2632564e-12 / 6.2328814e-06 | 4.1495696e-12 / 7.2839862e-06 | 8.0717655e-12 / 6.3526859e-06 | 4.888534e-11 / 2.2931932e-05 | 1.0732037e-10 / 2.1070727e-05 | 4.505182e-09 / 0.0011457566 |
| qevacxy | 2.1100277e-10 / 4.3860724e-06 | 3.1286618e-10 / 9.4023413e-06 | 4.0745363e-10 / 2.8505919e-05 | 5.5479177e-10 / 2.4182073e-05 | 8.6401997e-10 / 4.7300958e-05 | 6.8389454e-09 / 0.0017055659 | 1.4624675e-09 / 3.8228543e-05 |
| qfrocxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| qfrzcxy | 0 / 0 | 0 / 0 | 0 / 0 | 8.6916585e-14 / 0.0019960169 | 8.0603968e-11 / 0.00067382278 | 5.0931703e-10 / 0.00010092526 | 4.6574087e-09 / 0.0039371127 |
| qfx | 5.8935257e-10 / 0.00064190033 | 5.3842086e-10 / 3.6543842e-05 | 3.9974111e-08 / 0.0013253224 | 5.0204108e-10 / 6.7559248e-05 | 6.5483619e-10 / 0.00030125328 | 9.1295078e-09 / 0.0016411615 | 2.4492692e-09 / 0.0016922459 |
| qintrxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| qintsxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| qmeltcxy | 9.8680175e-11 / 4.9721141e-05 | 4.9794835e-11 / 5.2372476e-05 | 7.2759576e-11 / 0.00022885464 | 1.9394975e-10 / 0.00067255423 | 4.0290615e-10 / 0.0014555736 | 8.4548446e-08 / 0.0030526385 | 3.7838618e-08 / 0.0011033602 |
| qmeltxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 3.1792297e-08 / 0.0008653248 | 2.3836037e-08 / 0.00014644861 | 2.3850589e-08 / 0.0001259167 |
| qrainxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| qsfc | 7.4505806e-09 / 2.5994369e-06 | 6.9849193e-09 / 2.6467812e-06 | 2.0675361e-07 / 2.230015e-05 | 6.7520887e-09 / 2.6868831e-06 | 1.4901161e-08 / 2.6906578e-06 | 1.2479722e-07 / 2.7136177e-05 | 5.3551048e-08 / 1.3651905e-05 |
| qsnbotxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 1.2081728e-08 / 0.00041011714 |
| qsnfroxy | 6.0396133e-14 / 2.3577741e-05 | 8.970602e-14 / 3.6543842e-05 | 9.9475983e-14 / 0.00010127815 | 1.0524914e-13 / 6.2351493e-05 | 9.4835251e-13 / 0.00030125328 | 1.0815793e-12 / 0.0003091226 | 1.9824142e-12 / 0.0016922459 |
| qsnowxy | 0 / 0 | 4.2632564e-12 / 6.2328814e-06 | 4.1495696e-12 / 7.2839862e-06 | 8.0717655e-12 / 6.3526859e-06 | 4.888534e-11 / 2.2931932e-05 | 1.0732037e-10 / 2.1070727e-05 | 4.505182e-09 / 0.0011457566 |
| qsnsubxy | 3.3821834e-12 / 0.00064190033 | 3.4390268e-12 / 2.1774459e-05 | 3.1832315e-12 / 0.00092433067 | 3.32534e-12 / 6.7559248e-05 | 3.8937742e-12 / 3.7579345e-05 | 1.6706281e-10 / 0.00053161745 | 3.5555558e-11 / 0.0011471193 |
| qsubcxy | 4.3200998e-12 / 0.0015830824 | 3.4828668e-12 / 0.022131133 | 5.968559e-12 / 1.5232548e-05 | 1.4921397e-11 / 4.6112967e-05 | 2.7284841e-11 / 5.7072757e-05 | 5.2637006e-11 / 4.8422448e-05 | 2.5806912e-09 / 0.00068778983 |
| qtdrain | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| qthrorxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| qthrosxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| radswdirfrac | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| radswvisfrac | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| rainlsm | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| rechxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| rs | 1.5258789e-05 / 1.2489741e-07 | 0.0012207031 / 2.3318483e-06 | 0.057525635 / 0.00030621495 | 0.0013427734 / 2.7109948e-06 | 0.0014648438 / 5.6206768e-06 | 0.0036468506 / 2.2903233e-05 | 0.017700195 / 1.4340115e-05 |
| rsshaxy | 0 / 0 | 0.0034179688 / 3.6490864e-06 | 0.2364502 / 0.00042260461 | 0.00390625 / 4.1184426e-06 | 0.00390625 / 7.7086297e-06 | 0.012969971 / 2.7907029e-05 | 0.046142578 / 1.2781769e-05 |
| rssunxy | 0 / 0 | 0.0034179688 / 2.3521728e-06 | 0.11608887 / 0.00021345309 | 0.00390625 / 2.3544566e-06 | 0.00390625 / 4.1797635e-06 | 0.010070801 / 2.1921307e-05 | 0.046142578 / 1.2781769e-05 |
| rtmassxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| runsbxy | 7.2759576e-12 / 6.9234059e-08 | 0 / 0 | 1.4551915e-11 / 1.3518653e-07 | 1.4551915e-11 / 1.3852653e-07 | 1.6734703e-10 / 1.5564518e-06 | 2.3719622e-09 / 2.2132572e-05 | 3.9144652e-09 / 3.6866056e-05 |
| runsfxy | 0 / 0 | 0 / 0 | 0 / 0 | 1.1641532e-10 / 8.3381702e-08 | 0 / 0 | 1.1641532e-10 / 6.5724804e-08 | 5.2945688e-07 / 0.0004105037 |
| sagxy | 7.6293945e-06 / 1.843269e-07 | 3.0517578e-05 / 2.687388e-07 | 3.0517578e-05 / 4.6885721e-07 | 3.0517578e-05 / 4.7188759e-07 | 3.8146973e-05 / 6.6042739e-07 | 0.00015258789 / 2.5595387e-06 | 0.00046157837 / 1.4707036e-05 |
| savxy | 1.5258789e-05 / 8.109403e-08 | 6.1035156e-05 / 1.7261015e-07 | 6.1035156e-05 / 1.7310772e-07 | 6.1035156e-05 / 1.712134e-07 | 3.0517578e-05 / 2.0309822e-07 | 6.1035156e-05 / 2.0862373e-07 | 0.0019378662 / 1.0543945e-05 |
| sfcrunoff | 0 / 0 | 0 / 0 | 1.1641532e-10 / 6.6548175e-08 | 2.3283064e-10 / 1.3447142e-07 | 2.3283064e-10 / 1.3447142e-07 | 9.3132257e-10 / 1.4606752e-07 | 2.4270266e-05 / 0.00063890883 |
| sh2o | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 6.7055225e-07 / 4.3981988e-06 | 6.5565109e-07 / 4.2618814e-06 | 6.7055225e-07 / 4.9336825e-06 |
| shbxy | 2.5749207e-05 / 0.00052768262 | 5.8174133e-05 / 0.00029583399 | 5.1021576e-05 / 0.0059098631 | 0.00021648407 / 0.00054377369 | 0.00018024445 / 0.00050692644 | 0.00032562017 / 0.0041244979 | 0.00064277649 / 0.0014942523 |
| shcxy | 0.0043106079 / 6.7146977e-05 | 0.0079040527 / 5.8583122e-05 | 0.29322815 / 0.0035350156 | 0.0085449219 / 0.00010760799 | 0.0043106079 / 5.866959e-05 | 0.29419708 / 0.0038035682 | 0.0079269409 / 8.8868369e-05 |
| shgxy | 0.00020867586 / 0.0032665085 | 0.00015640259 / 0.00099005934 | 0.015814781 / 0.0040045549 | 0.00023555756 / 0.01041999 | 0.0002450943 / 0.001810969 | 0.014300585 / 0.0073128106 | 0.00038146973 / 0.0015946688 |
| smcwtdxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| smois | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 1.7881393e-07 / 5.7686162e-07 | 5.364418e-07 / 1.6347138e-06 | 8.9406967e-07 / 2.886185e-06 |
| smoiseq | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| smstav | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| smstot | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| sneqvoxy | 0 / 0 | 0 / 0 | 9.3132257e-10 / 7.0484745e-08 | 3.7252903e-09 / 2.1037429e-07 | 1.1175871e-08 / 1.8385955e-07 | 1.9073486e-06 / 6.7034793e-07 | 3.6120415e-05 / 5.0075982e-05 |
| snicexy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 9.5367432e-06 / 1.2621273e-06 | 1.2874603e-05 / 1.7909249e-06 | 0.00023126602 / 3.8291471e-05 |
| snliqxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 9.5367432e-06 / 0.0011741913 | 1.0967255e-05 / 2.0066621e-05 | 0.0002425909 / 0.00019693027 |
| snow | 0 / 0 | 9.3132257e-10 / 6.8482273e-08 | 9.3132257e-10 / 7.0381199e-08 | 3.7252903e-09 / 2.1009104e-07 | 1.1175871e-08 / 1.8351832e-07 | 1.9073486e-06 / 6.69375e-07 | 3.6120415e-05 / 5.003531e-05 |
| snowc | 2.9802322e-08 / 6.6784871e-08 | 8.9406967e-08 / 2.0035681e-07 | 8.9406967e-08 / 2.9086507e-07 | 5.9604645e-08 / 8.3833435e-07 | 6.5565109e-07 / 1.43693e-06 | 5.9604645e-07 / 2.4252965e-06 | 1.7166138e-05 / 4.2942257e-05 |
| snowenergy | 0.00052642822 / 5.0291395e-06 | 0.00053405762 / 5.2857196e-06 | 0.00052642822 / 5.7798786e-06 | 0.0012207031 / 1.3345666e-05 | 0.0012207031 / 1.5974668e-05 | 0.0063476562 / 3.8180593e-05 | 0.009765625 / 3.6688621e-06 |
| snowh | 0 / 0 | 1.4551915e-11 / 8.6124922e-08 | 1.4551915e-11 / 8.581814e-08 | 5.8207661e-11 / 2.4580273e-07 | 3.7252903e-08 / 6.1395827e-07 | 3.7252903e-08 / 1.2850927e-06 | 9.4622374e-07 / 4.9400422e-05 |
| snowlsm | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| soilenergy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0.0234375 / 3.8301623e-06 | 0.015625 / 1.919943e-06 | 0.0390625 / 2.1958135e-06 |
| stblcpxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| stmassxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| t2mbxy | 3.0517578e-05 / 1.1413287e-07 | 3.0517578e-05 / 1.1412884e-07 | 3.0517578e-05 / 1.1508603e-07 | 3.0517578e-05 / 1.1505604e-07 | 3.0517578e-05 / 1.149575e-07 | 3.0517578e-05 / 1.150873e-07 | 3.0517578e-05 / 1.1511688e-07 |
| t2mvxy | 0.00018310547 / 6.2755355e-07 | 0.00015258789 / 5.2729723e-07 | 0.0022583008 / 8.2276891e-06 | 0.00021362305 / 7.7850109e-07 | 0.00015258789 / 5.5648718e-07 | 0.002166748 / 7.9224979e-06 | 0.00015258789 / 5.6480059e-07 |
| tahxy | 9.1552734e-05 / 3.1172465e-07 | 6.1035156e-05 / 2.0950451e-07 | 0.0062255859 / 2.2570094e-05 | 6.1035156e-05 / 2.2496689e-07 | 6.1035156e-05 / 2.2495928e-07 | 0.0059814453 / 2.1762051e-05 | 9.1552734e-05 / 3.3257801e-07 |
| taussxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| tgbxy | 3.0517578e-05 / 1.1397399e-07 | 3.0517578e-05 / 1.1406349e-07 | 3.0517578e-05 / 1.1388007e-07 | 3.0517578e-05 / 1.1430592e-07 | 3.0517578e-05 / 1.14381e-07 | 3.0517578e-05 / 1.1451111e-07 | 6.1035156e-05 / 2.2864582e-07 |
| tgvxy | 3.0517578e-05 / 1.1397399e-07 | 3.0517578e-05 / 1.1406349e-07 | 0.0018310547 / 6.6851608e-06 | 3.0517578e-05 / 1.1430592e-07 | 3.0517578e-05 / 1.14381e-07 | 0.0017089844 / 6.2316188e-06 | 6.1035156e-05 / 2.2864582e-07 |
| tgxy | 3.0517578e-05 / 1.1397399e-07 | 3.0517578e-05 / 1.1406349e-07 | 0.0016479492 / 6.0220877e-06 | 6.1035156e-05 / 2.2300895e-07 | 3.0517578e-05 / 1.14381e-07 | 0.0015258789 / 5.5687392e-06 | 6.1035156e-05 / 2.2864582e-07 |
| tradxy | 6.1035156e-05 / 2.2217297e-07 | 6.1035156e-05 / 2.2434691e-07 | 0.007598877 / 2.7527959e-05 | 0.00012207031 / 4.4411861e-07 | 9.1552734e-05 / 3.1222121e-07 | 0.0073852539 / 2.6841743e-05 | 9.1552734e-05 / 3.1087619e-07 |
| trxy | 0.0013885498 / 5.3125104e-05 | 0.00090026855 / 2.65343e-05 | 0.090988159 / 0.0014358057 | 0.00064849854 / 4.6174065e-05 | 0.00080871582 / 5.7507996e-05 | 0.0053310394 / 0.0017142261 | 0.0012969971 / 9.3051437e-05 |
| tsk | 6.1035156e-05 / 2.2217297e-07 | 6.1035156e-05 / 2.2434691e-07 | 0.007598877 / 2.7527959e-05 | 0.00012207031 / 4.4411861e-07 | 9.1552734e-05 / 3.1222121e-07 | 0.0073852539 / 2.6841743e-05 | 9.1552734e-05 / 3.1087619e-07 |
| tslb | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0.00012207031 / 4.5119126e-07 | 9.1552734e-05 / 3.1615358e-07 | 0.00012207031 / 4.1720599e-07 |
| tsnoxy | 3.0517578e-05 / 1.1294511e-07 | 3.0517578e-05 / 1.1286231e-07 | 3.0517578e-05 / 1.1264646e-07 | 3.0517578e-05 / 1.1448203e-07 | 3.0517578e-05 / 1.1441246e-07 | 3.0517578e-05 / 1.1448784e-07 | 6.1035156e-05 / 2.2891029e-07 |
| tvxy | 9.1552734e-05 / 3.1097802e-07 | 6.1035156e-05 / 2.0901562e-07 | 0.0068969727 / 2.4958278e-05 | 6.1035156e-05 / 2.225858e-07 | 6.1035156e-05 / 2.244555e-07 | 0.0064086914 / 2.3282616e-05 | 6.1035156e-05 / 2.0805045e-07 |
| udrunoff | 7.2759576e-12 / 6.9234059e-08 | 1.4551915e-11 / 6.9235622e-08 | 5.8207661e-11 / 1.1078473e-07 | 1.1641532e-10 / 1.1079771e-07 | 9.3132257e-10 / 2.8853888e-07 | 6.146729e-08 / 5.7223396e-06 | 3.9115548e-07 / 1.2194914e-05 |
| waxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| wgapxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| woodxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| wslakexy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| wtxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| xsaixy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| z0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| znt | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| zsnsoxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 3.7252903e-08 / 1.1534896e-06 | 2.3841858e-07 / 1.4859238e-06 | 1.0002404e-06 / 3.5813669e-05 |
| zwtxy | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |

Every field’s 300-step classification follows. `B=bounded/oscillating in the observed window`, `G=growing by the descriptive rule above`. “Replay” and “pooled” classify maxima over all four fixtures. Warm/mixed/snowy/patchy columns classify the independent trajectories separately. `b` and R² are the pooled independent all-step fit, not a fit to cumulative maxima. The 30-step fits and every fixture’s full coefficients remain in the JSON; per-fixture slopes also appear in the TSV.

| Field | Replay | Independent pooled | warm | mixed | snowy | patchy | Independent b / step | R² |
|---|---|---|---|---|---|---|---|---|
| acc_dwaterxy | B | G | B | B | G | B | 2.4875493e-06 | 0.36289416 |
| acc_ecanxy | B | B | B | B | B | B | 1.0159323e-10 | 8.7175125e-05 |
| acc_edirxy | B | B | B | B | G | B | -1.0190796e-10 | 0.00077613235 |
| acc_etranixy | B | B | B | B | B | B | -7.2745891e-15 | 0.0015234706 |
| acc_etranxy | B | B | B | B | B | B | -6.8950376e-10 | 0.0014927148 |
| acc_glaflwxy | B | B | B | B | B | B | 0 | 1 |
| acc_prcpxy | B | B | B | B | B | B | 0 | 1 |
| acc_qinsurxy | G | G | B | G | B | G | 1.6218551e-13 | 0.085009691 |
| acc_qsevaxy | B | B | B | B | B | B | -2.0088448e-15 | 0.0010864576 |
| acc_ssoilxy | B | G | B | G | B | G | 6.4461982e-05 | 0.0049778187 |
| acsnom | B | G | B | G | B | G | 5.6554045e-07 | 0.51400008 |
| acsnow | B | B | B | B | B | B | 0 | 1 |
| albedo | B | G | B | G | G | G | 5.9159317e-07 | 0.013244396 |
| alboldxy | B | G | G | G | G | G | 8.3208081e-09 | 0.91204846 |
| albsfcdifxy | B | G | B | G | G | G | 1.9465245e-06 | 0.013088129 |
| albsfcdirxy | B | G | B | G | G | G | 1.9740134e-06 | 0.013083436 |
| albsnowdifxy | B | G | G | G | G | G | 8.3208081e-09 | 0.91204846 |
| albsnowdirxy | B | G | G | G | G | G | 8.3208081e-09 | 0.91204846 |
| albsoildifxy | B | B | B | B | B | B | 2.4028058e-10 | 0.05558517 |
| albsoildirxy | B | B | B | B | B | B | 2.4028058e-10 | 0.05558517 |
| aparxy | B | G | B | G | B | G | 0.00011163868 | 0.013080694 |
| bgapxy | B | B | B | B | B | B | 0 | 1 |
| canhsxy | B | B | B | B | B | B | -8.7912058e-06 | 5.5288962e-06 |
| canicexy | G | G | B | G | B | G | 3.8359592e-07 | 0.40824362 |
| canliqxy | G | G | B | G | B | G | 3.9381829e-07 | 0.4050676 |
| canwat | B | G | B | G | B | G | 1.3157156e-08 | 0.2213604 |
| chb2xy | B | G | B | G | G | G | 3.496827e-09 | 0.022833552 |
| chbxy | B | G | B | G | G | G | 4.1305334e-09 | 0.023313673 |
| chleafxy | G | G | B | G | B | G | 2.1690371e-10 | 0.00016771495 |
| chucxy | B | B | B | G | B | G | -6.646743e-10 | 0.0010118498 |
| chv2xy | B | B | B | G | B | G | -1.7905996e-08 | 0.00059002202 |
| chvxy | B | B | B | G | G | G | -2.8769323e-08 | 0.0010049495 |
| chxy | B | B | B | G | G | G | -2.5997335e-08 | 0.0010140324 |
| cmxy | B | B | B | G | G | G | -3.8437213e-09 | 0.00078441533 |
| deeprechxy | B | B | B | B | B | B | 0 | 1 |
| eahxy | B | B | B | B | B | B | -0.00034347899 | 0.0030320091 |
| ecanxy | B | B | B | B | B | B | 1.6925737e-12 | 8.7109407e-05 |
| edirxy | B | B | B | B | G | B | -1.6985609e-12 | 0.00077621138 |
| eflxbxy | B | G | B | G | G | G | 6.4425443e-08 | 0.8614196 |
| emiss | B | B | B | B | B | B | 4.4942402e-11 | 0.035734478 |
| etranxy | B | B | B | B | B | B | -1.1491803e-11 | 0.0014927228 |
| evbxy | G | G | B | G | G | G | 2.5648495e-06 | 0.045585793 |
| evcxy | B | G | B | G | B | G | 5.5171933e-05 | 0.0067648082 |
| evgxy | B | B | B | B | B | B | -4.7884191e-06 | 0.00079230702 |
| fastcpxy | B | B | B | B | B | B | 0 | 1 |
| firaxy | B | B | B | B | G | B | -1.0330022e-05 | 0.00026185299 |
| forcplsm | B | B | B | B | B | B | 0 | 1 |
| forcqlsm | B | B | B | B | B | B | 0 | 1 |
| forctlsm | B | B | B | B | B | B | 0 | 1 |
| forcwlsm | B | B | B | B | B | B | 0 | 1 |
| forczlsm | B | B | B | B | B | B | 0 | 1 |
| fpicexy | B | B | B | B | B | B | 0 | 1 |
| fsaxy | B | G | B | G | G | G | 0.00016753329 | 0.013225018 |
| fvegxy | B | B | B | B | B | B | 0 | 1 |
| fwetxy | B | G | B | G | B | G | 2.0335909e-07 | 0.23059666 |
| gddxy | B | B | B | B | B | B | 0 | 1 |
| ghbxy | G | G | B | G | B | G | 5.1278257e-05 | 0.01495647 |
| ghvxy | B | G | B | G | B | G | 6.5998786e-05 | 0.0045207754 |
| gppxy | B | B | B | B | B | B | 0 | 1 |
| grainxy | B | B | B | B | B | B | 0 | 1 |
| grdflx | B | G | B | G | B | G | 6.4461982e-05 | 0.0049778187 |
| hfx | B | G | B | G | G | G | 0.00016651044 | 0.005845076 |
| irbxy | G | G | B | G | G | G | 1.6356778e-05 | 0.013805769 |
| ircxy | B | B | B | B | B | B | 5.3062698e-06 | 3.1794114e-05 |
| ireloss | B | B | B | B | B | B | 0 | 1 |
| irfivol | B | B | B | B | B | B | 0 | 1 |
| irgxy | B | G | B | G | B | G | 1.4997125e-05 | 0.0018315235 |
| irmivol | B | B | B | B | B | B | 0 | 1 |
| irnumfi | B | B | B | B | B | B | 0 | 1 |
| irnummi | B | B | B | B | B | B | 0 | 1 |
| irnumsi | B | B | B | B | B | B | 0 | 1 |
| irrsplh | B | B | B | B | B | B | 0 | 1 |
| irsivol | B | B | B | B | B | B | 0 | 1 |
| irwatfi | B | B | B | B | B | B | 0 | 1 |
| irwatmi | B | B | B | B | B | B | 0 | 1 |
| irwatsi | B | B | B | B | B | B | 0 | 1 |
| isnowxy | B | B | B | B | B | B | 0 | 1 |
| lai | B | B | B | B | B | B | 0 | 1 |
| lfmassxy | B | B | B | B | B | B | 0 | 1 |
| lh | B | G | B | G | G | G | 5.1273409e-05 | 0.0017445295 |
| neexy | B | B | B | B | B | B | 0 | 1 |
| nppxy | B | B | B | B | B | B | 0 | 1 |
| pahbxy | B | B | B | B | G | B | -5.2243099e-07 | 0.00048618221 |
| pahgxy | B | B | B | B | B | B | -3.8303987e-07 | 0.00024353801 |
| pahvxy | B | B | B | B | B | B | -1.7411758e-06 | 0.00037771146 |
| pahxy | B | B | B | B | G | B | -1.419305e-06 | 0.00041251292 |
| pgsxy | B | B | B | B | B | B | 0 | 1 |
| pondingxy | B | G | B | G | B | G | 8.1873452e-09 | 0.059832104 |
| psnxy | B | B | B | B | B | B | -1.3861906e-06 | 0.0096901656 |
| q2mbxy | B | B | B | G | B | G | 1.5002635e-11 | 0.016573687 |
| q2mvxy | B | B | B | B | B | B | -1.2208439e-09 | 0.0028399716 |
| qdewcxy | B | B | B | B | B | B | -1.0645288e-15 | 0.038583298 |
| qdriprxy | G | G | B | G | B | G | 2.2100559e-12 | 0.037332092 |
| qdripsxy | B | G | B | G | B | G | 1.4672397e-11 | 0.38777945 |
| qevacxy | B | G | B | G | B | G | 1.4229315e-10 | 0.011403192 |
| qfrocxy | B | B | B | B | B | B | -7.4733273e-18 | 0.014000706 |
| qfrzcxy | G | G | B | G | B | G | 5.3502219e-11 | 0.027266814 |
| qfx | B | B | B | B | G | B | -3.8503804e-12 | 8.1415779e-05 |
| qintrxy | G | G | B | G | B | G | 2.2094893e-12 | 0.037313389 |
| qintsxy | B | B | B | B | B | B | 0 | 1 |
| qmeltcxy | G | G | B | G | B | G | 2.1734343e-10 | 0.081905677 |
| qmeltxy | B | G | B | G | B | G | 4.2996162e-10 | 0.03813164 |
| qrainxy | G | G | B | G | B | G | 2.2092757e-12 | 0.037305972 |
| qsfc | B | B | B | B | G | B | -2.1755409e-09 | 0.0030511213 |
| qsnbotxy | G | G | B | G | B | G | 3.1160511e-11 | 0.48461036 |
| qsnfroxy | G | G | B | G | G | G | 6.1593027e-15 | 0.86325501 |
| qsnowxy | B | G | B | G | B | G | 1.4668476e-11 | 0.38750273 |
| qsnsubxy | G | G | B | G | G | G | 6.4123148e-13 | 0.019844238 |
| qsubcxy | G | G | B | G | B | G | 1.5824054e-10 | 0.013645752 |
| qtdrain | B | B | B | B | B | B | 0 | 1 |
| qthrorxy | B | B | B | B | B | B | 0 | 1 |
| qthrosxy | B | B | B | B | B | B | 0 | 1 |
| radswdirfrac | B | B | B | B | B | B | 0 | 1 |
| radswvisfrac | B | B | B | B | B | B | 0 | 1 |
| rainlsm | B | B | B | B | B | B | 0 | 1 |
| rechxy | B | B | B | B | B | B | 0 | 1 |
| rs | G | G | B | G | B | G | 6.8610938e-05 | 0.015689517 |
| rsshaxy | B | G | B | G | B | G | 0.00017244284 | 0.0093952933 |
| rssunxy | B | G | B | G | B | G | 0.00013353048 | 0.0045957814 |
| rtmassxy | B | B | B | B | B | B | 0 | 1 |
| runsbxy | B | G | B | G | G | G | 1.3339992e-11 | 0.88700406 |
| runsfxy | G | G | B | G | B | G | 6.6488269e-09 | 0.087231565 |
| sagxy | B | G | B | G | G | G | 0.00010798899 | 0.012995918 |
| savxy | B | G | B | G | B | G | 0.00027427109 | 0.013012306 |
| sfcrunoff | G | G | G | G | B | G | 3.7261711e-08 | 0.40446461 |
| sh2o | B | B | G | B | G | B | 6.6786753e-10 | 0.042744777 |
| shbxy | G | G | B | G | G | G | 4.3988229e-05 | 0.013668655 |
| shcxy | B | G | B | G | B | G | 0.00017852323 | 0.0056756421 |
| shgxy | G | G | B | G | B | G | 7.8535329e-06 | 0.0010337996 |
| smcwtdxy | B | B | B | B | B | B | 0 | 1 |
| smois | B | G | G | G | G | G | 3.0253601e-09 | 0.81958657 |
| smoiseq | B | B | B | B | B | B | 0 | 1 |
| smstav | B | B | B | B | B | B | 0 | 1 |
| smstot | B | B | B | B | B | B | 0 | 1 |
| sneqvoxy | B | G | B | G | G | G | 9.5416476e-08 | 0.67794335 |
| snicexy | B | G | B | G | G | G | 5.5465085e-07 | 0.52107485 |
| snliqxy | B | G | B | G | B | G | 6.0547675e-07 | 0.50616911 |
| snow | B | G | B | G | G | G | 9.561938e-08 | 0.67997203 |
| snowc | B | G | B | G | G | G | 4.2560123e-08 | 0.54913161 |
| snowenergy | B | B | B | G | G | G | 3.5242926e-05 | 0.84253545 |
| snowh | B | G | B | G | G | G | 2.436258e-09 | 0.54974364 |
| snowlsm | B | B | B | B | B | B | 0 | 1 |
| soilenergy | B | B | G | B | G | B | 9.9282136e-05 | 0.44336442 |
| stblcpxy | B | B | B | B | B | B | 0 | 1 |
| stmassxy | B | B | B | B | B | B | 0 | 1 |
| t2mbxy | B | G | B | G | G | G | 3.1139805e-07 | 0.015117517 |
| t2mvxy | B | B | B | G | B | G | -7.1692013e-07 | 0.00024668089 |
| tahxy | B | G | B | G | B | G | 8.4596345e-07 | 8.3317891e-05 |
| taussxy | B | B | B | B | B | B | 0 | 1 |
| tgbxy | B | G | B | G | G | G | 3.6708307e-06 | 0.013352084 |
| tgvxy | B | B | B | B | G | B | -1.6296432e-06 | 0.0029821024 |
| tgxy | B | B | B | B | G | B | -1.1715964e-06 | 0.0018902002 |
| tradxy | B | B | B | B | G | B | -5.3985517e-07 | 2.2861288e-05 |
| trxy | B | B | B | B | B | B | -1.7693259e-05 | 0.00054848429 |
| tsk | B | B | B | B | G | B | -5.3985517e-07 | 2.2861288e-05 |
| tslb | B | B | B | B | G | B | 2.0164883e-07 | 0.11951969 |
| tsnoxy | B | G | B | B | G | B | 8.5714657e-08 | 0.017441948 |
| tvxy | B | B | B | B | B | B | -4.7116884e-06 | 0.003331761 |
| udrunoff | B | G | B | G | G | G | 1.4595619e-09 | 0.9700079 |
| waxy | B | B | B | B | B | B | 0 | 1 |
| wgapxy | B | B | B | B | B | B | 0 | 1 |
| woodxy | B | B | B | B | B | B | 0 | 1 |
| wslakexy | B | B | B | B | B | B | 0 | 1 |
| wtxy | B | B | B | B | B | B | 0 | 1 |
| xsaixy | B | B | B | B | B | B | 0 | 1 |
| z0 | B | B | B | B | B | B | 0 | 1 |
| znt | B | B | B | B | B | B | 0 | 1 |
| zsnsoxy | G | G | B | G | G | G | 2.3843977e-09 | 0.55913979 |
| zwtxy | B | B | B | B | B | B | 0 | 1 |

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

PBS jobs and nodes:

| Job | Node | Purpose | Exit |
|---|---|---|---|
| 5831640.casper-pbs | casper36 | W6b replay/independent sweeps, 300-step host independent control, repeated integer-power probe | 0 |
| 5831552.casper-pbs | casper36 | Original W6 baseline arms and accepted mutants, carried forward | 1 under superseded normal-identity wording |
| 5831569.casper-pbs | casper36 | Original power/forcing attribution, carried forward | 0 |

The W6b job requested `casper`, account `WYOM0247`, `v100_32gb`, and used `../gpu_bind_pbs.sh`. It ran on Tesla V100-SXM2-32GB, driver 565.57.01; [GPU identity](w6b/runs/5831640.casper-pbs/gpu.csv), [job/node/scratch](w6b/runs/5831640.casper-pbs/job.txt), [final PBS state](w6b/runs/5831640.casper-pbs/qstat_final.txt), [stdout](noahmp_w6b.o5831640), and [binary/library hashes](w6b/runs/5831640.casper-pbs/binaries.sha256) are retained. Host wrapper/intervention builds ran serially on `crlogin2`. WRF build 5831530 was queried only and was running when checked; no source, build, job, or configuration outside the authorized diagnostics/scratch area was changed. No files were deleted, renamed or moved. No timing/performance claim is made.

Commands executed, from `diagnostics/noahmp_port` unless the command explicitly changes directory:

```bash
python3 w6_oracle/prepare_w6b.py
bash w6_oracle/run_w6b_host.sh w6b/host_v1
bash w6_oracle/run_w6b_soil.sh w6b/soil_v1
PYTHONDONTWRITEBYTECODE=1 python3 w6_oracle/prove_w6b_contraction.py
# Submission from w6_oracle:
qsub run_w6b.pbs  # 5831640.casper-pbs
# Back in diagnostics/noahmp_port:
PYTHONDONTWRITEBYTECODE=1 python3 w6_oracle/compare_oracle.py \
  w6_oracle/w6b/runs/5831640.casper-pbs --step-scaling \
  --output w6_oracle/w6b/step_comparison_final.json \
  --envelope-tsv w6_oracle/device_envelope_vs_steps.tsv \
  --contraction-proof w6_oracle/w6b/contraction_proof.json
PYTHONDONTWRITEBYTECODE=1 python3 w6_oracle/verify_w6b_steps.py
python3 w6_oracle/render_w6b_results.py
```

Use fresh destinations for new executions: Fortran outputs use `status="new"`, and the run/build scripts create new result/scratch directories. The original comparison mode continues to reproduce the historical W6 gate; `--step-scaling --contraction-proof ...` is the W6b combined criterion. [Final comparison log](w6b/step_comparison_final_v2.log) reports PASS. [Independent raw-record verifier](verify_w6b_steps.py) confirms **70,980 exact extrema/count comparisons**, all 11,830 TSV rows, and 316 pinned sources: [verification result](w6b/independent_verification.json). The first comparison attempt failed because the legacy log parser only recognized `W6_`, not `W6B_`; the explicit trajectory parser was corrected before producing results, with the failure retained in [step_comparison.log](w6b/step_comparison.log).

Still unverified: behavior beyond 300 steps, asymptotic boundedness or unbounded growth, broader fixtures and unreached branches, a unique numerical cause for each device output discrepancy, GPU branch-counter equivalence, WRF G2/G3 integration/residency/fallback/decomposition, and performance. The integer-power probe and earlier elementary-math probes establish mechanisms, not a complete per-field causal decomposition. The 300-step experiment does not fill the original coverage gaps, and no device acceptance threshold follows from this PASS.
