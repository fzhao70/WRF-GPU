FAILED: the normal host arm is not bit-identical to pinned upstream (`soilenergy`, 231 differing values).

W6 G1 oracle, 2026-09-05. The required `-Mnofma` host arm is exact; the normal host arm fails. This is a port failure under the stated gate, separate from the reported device envelope. No tolerance, fixture, baseline, physical source, or frozen flag was changed to obtain a pass.

`oracle_driver.F90` is a new paired driver using the existing `soa_c10/c0b_project_gpu/src/StandaloneFixtureMod.F90` verbatim. Both implementations execute in one process. The complete upstream WRF driver has only its module name changed; reference sources are checked against commit `5da0b241e48ecfd9a2a1bd667ed554765856d589`. The W3/W4c dispatcher and S9GPU physics are copied from the W5 manifest; the only primary-driver addition is a read-only packed-column/status observer. All fixture/table support executes on the host using fixed `-Mnofma` code generation. The host-services module supplies the fixture's declared namelist values and the existing standalone calendar adapter; no physics is stubbed.

The frozen matrix is **128 columns × 30 steps × four unchanged scenarios**: `warm`, `mixed`, `snowy`, `patchy`. Before each pair, the port receives a deep copy of that codegen's upstream trajectory state and forcing. Both copies of all 201 mapped input arrays and defined control scalars are retained and byte-identical for every pair. Normal and no-FMA reference trajectories differ from each other, as expected when codegen changes; each comparison uses its own identical input pair. The device reference uses `-Mnofma`. This is a paired arithmetic replay, not a free-running device trajectory or a W7 residency/model test.

The boundary includes **169 arrays / 202 scalar-level elements per column-step**: all 162 WRF-supported exports, six non-WRF-exported radiation outputs, and `acc_glaflwxy`. The seven extra arrays receive an oracle-only readback; ordinary WRF outputs are observed after their normal per-step return. Raw binary32/int32 words are compared, including signed zero, all levels, every column, and every step. [Field inventory](snapshot_v1/field_inventory.json), [source pins](snapshot_v1/manifest.json), [complete comparisons](runs/5831552.casper-pbs/comparison.json).

Host and device arm measurements:

| Arm | Fixture | Exact / total values | Differing fields / values | Result |
|---|---|---:|---:|---|
| normal | warm | 775,680 / 775,680 | 0 / 0 | BIT-IDENTICAL |
| normal | mixed | 775,611 / 775,680 | 1 / 69 | FAILED |
| normal | snowy | 775,587 / 775,680 | 1 / 93 | FAILED |
| normal | patchy | 775,611 / 775,680 | 1 / 69 | FAILED |
| nofma | warm | 775,680 / 775,680 | 0 / 0 | BIT-IDENTICAL |
| nofma | mixed | 775,680 / 775,680 | 0 / 0 | BIT-IDENTICAL |
| nofma | snowy | 775,680 / 775,680 | 0 / 0 | BIT-IDENTICAL |
| nofma | patchy | 775,680 / 775,680 | 0 / 0 | BIT-IDENTICAL |
| device | warm | 643,595 / 775,680 | 69 / 132,085 | reported envelope |
| device | mixed | 665,480 / 775,680 | 94 / 110,200 | reported envelope |
| device | snowy | 733,789 / 775,680 | 43 / 41,891 | reported envelope |
| device | patchy | 665,480 / 775,680 | 94 / 110,200 | reported envelope |

Every baseline run reports 3,840 ported column calls, zero incomplete steps, zero nonfinite output values. Each device fixture logs 61 actual GPU launches: 30 timestep kernels, 30 accumulator-reset kernels, and one configuration kernel. The compile transcript has zero `NVFORTRAN-W`, 77 generated `acc routine seq` sites, and three gang/vector loops. The independent raw reader verifies 22,267 checks and reproduces the FAILED verdict; [source/binary verification](verification.json) and [verification log](verification.log).

Host failure detail: only `soilenergy` differs: `mixed` 69, `snowy` 93, `patchy` 69. Maximum absolute difference is **0.0009765625** in all three; maximum relative differences are `1.2428572991020604e-7`, `6.081576441918968e-8`, and `1.2428572991020604e-7`. The first/worst-absolute example is step 2, column `(28,1)` (`patchy`: `(103,1)`), upstream `-16061.7705078125` / `C67AF715`, port `-16061.771484375` / `C67AF716`. This is a contraction-sensitive snow/soil energy reduction at `reference/EnergyVarOutTransferMod.F90:181` and `port/GpuEnergyVarOutTransferMod.F90:163`. The expressions have the same multiplication/addition order in source, with AoS accesses replaced by SoA accesses; both normal objects contain FMA instructions. The no-FMA arm removes the discrepancy. That local attribution is an inference from codegen isolation and source/object inspection; a complete instruction-by-instruction causal trace was not performed. The gate does not excuse this host difference.

Build flags are fixed in [CMakeLists.txt](CMakeLists.txt): shared support `-O3 -Mpreprocess -Mextend -Kieee -Mnofma`; normal reference/port `-O3 -Mpreprocess -Mextend -Kieee`; strict reference/port adds `-Mnofma`. Host builds have **no `-acc`**. Device compilation/link adds exactly:

```text
-acc=gpu -gpu=cuda12.9,cc70,lineinfo,mem:managed,ptxinfo,nofma,noflushz -Minfo=accel
```
All builds use `-j 1`; no warnings are suppressed. Compiler: NVHPC 25.9.

The device differences have two measured mechanisms:

1. **M1 — CPU/device elementary-math implementations.** The no-FMA operation probe differs for `EXP` (6,107/20,000, max 2 ULP), `LOG` (1,335, 1 ULP), `LOG10` (7,887, 2 ULP), `TANH` (987, 2 ULP), and real power (983, 1 ULP). `SQRT`, explicit division, and plain arithmetic are exact in that probe. On the fixtures' **actual** arguments to `ProcessAtmosForcing`'s EXP snow-density expression, the density differs in 124 mixed, 124 patchy, and 65 snowy column-steps; the warm density is clamped and does not differ. Raw EXP differs in 1,202 warm, 1,191 mixed/patchy, and 1,183 snowy column-steps. [Operation probe](runs/5831552.casper-pbs/math_probe_nofma.csv), [exact-argument probe](forcing_exp_probe.F90), [retained exact arguments/results](runs/5831569.casper-pbs/).
2. **M2 — integer-power intermediate precision.** The original `CONTROL_INT4` fails (9,983/20,000, max 2 ULP), so the envelope cannot be called an EXP-only floor. A separate probe shows host `y**4` equals double products rounded to single in all 20,000 cases, while device `y**4` equals single-precision products in all 20,000. Explicit single products agree host/device, and explicit double products also agree host/device. The host operation calls `__ps_powi_1`, as retained in [disassembly](attribution_v1/operation_host.asm). The power operation occurs in the reachable surface-energy longwave flux and derivative expressions. [Power probe](runs/5831569.casper-pbs/power_lowering.csv).

The larger flux changes arise downstream of these differing operations in the coupled surface-energy/water iterations; per-field source-path assignments below are **inferences**, not separate interventions proving one unique operation for each field. No per-output decomposition of M1 versus M2 was verified. Normal math-probe arithmetic controls also change with host FMA enabled; the reported device envelope uses the no-FMA reference and excludes that additional host contraction effect. No device tolerance or bounded-pass verdict is assigned. Relative differences use `abs(port-reference)/abs(reference)`; for zero-crossing quantities such as `irgxy`, read the absolute difference first.

Device envelope over all four fixtures. Coordinates are original fixture `(i,j)`, with step `s` and vertical/band index `k`. Each maximum is taken independently. [TSV](device_envelope.tsv) and [JSON](device_envelope.json) retain both worst locations, and exact counts; the JSON additionally lists every differing column per fixture. The full comparison JSON retains every fixture/field separately. M1 rows follow snow-cover/canopy-radiation paths; M1+M2 rows follow coupled flux/state paths.

| Field | Exact values | Max abs | Max rel | Worst abs: fixture; step; column; level | Mechanism |
|---|---:|---:|---:|---|---|
| acc_dwaterxy | 15,360 | 0 | 0 | — | exact |
| acc_ecanxy | 9,490 | 2.135057e-06 | 0.0221311741 | warm; s20; (80,1); k1 | M1+M2 |
| acc_edirxy | 2,787 | 2.23866664e-07 | 0.00104884827 | warm; s5; (15,1); k1 | M1+M2 |
| acc_etranixy | 41,993 | 2.31175079e-11 | 0.00341347903 | warm; s3; (108,1); k3 | M1+M2 |
| acc_etranxy | 8,839 | 2.20956281e-06 | 0.00341340597 | warm; s3; (108,1); k1 | M1+M2 |
| acc_glaflwxy | 15,360 | 0 | 0 | — | exact |
| acc_prcpxy | 15,360 | 0 | 0 | — | exact |
| acc_qinsurxy | 15,360 | 0 | 0 | — | exact |
| acc_qsevaxy | 10,033 | 3.73123754e-12 | 0.00030973775 | warm; s5; (15,1); k1 | M1+M2 |
| acc_ssoilxy | 3,307 | 0.0410385132 | 0.00613959928 | mixed; s27; (119,1); k1 | M1+M2 |
| acsnom | 15,344 | 1.90734863e-06 | 0.000200574982 | mixed; s25; (87,1); k1 | M1+M2 |
| acsnow | 15,360 | 0 | 0 | — | exact |
| albedo | 13,745 | 1.1920929e-07 | 3.28175149e-07 | mixed; s2; (112,1); k1 | M1 |
| alboldxy | 13,694 | 5.96046448e-08 | 9.17558304e-08 | warm; s3; (1,1); k1 | M1 |
| albsfcdifxy | 27,772 | 1.1920929e-07 | 3.01861914e-07 | mixed; s4; (100,1); k2 | M1 |
| albsfcdirxy | 26,043 | 1.49011612e-07 | 3.55148382e-07 | mixed; s3; (23,1); k2 | M1 |
| albsnowdifxy | 27,388 | 5.96046448e-08 | 9.17558304e-08 | warm; s3; (1,1); k1 | M1 |
| albsnowdirxy | 27,388 | 5.96046448e-08 | 9.17558304e-08 | warm; s3; (1,1); k1 | M1 |
| albsoildifxy | 30,720 | 0 | 0 | — | exact |
| albsoildirxy | 30,720 | 0 | 0 | — | exact |
| aparxy | 14,765 | 4.57763672e-05 | 2.11890654e-07 | warm; s3; (36,1); k1 | M1 |
| bgapxy | 15,360 | 0 | 0 | — | exact |
| canhsxy | 7,102 | 0.631093085 | 0.559569266 | mixed; s12; (70,1); k1 | M1+M2 |
| canicexy | 14,472 | 1.68010592e-06 | 4.28196116e-05 | mixed; s27; (119,1); k1 | M1+M2 |
| canliqxy | 11,325 | 2.13552266e-06 | 0.00156656039 | warm; s20; (80,1); k1 | M1+M2 |
| canwat | 11,965 | 2.13552266e-06 | 0.000477286078 | warm; s20; (80,1); k1 | M1+M2 |
| chb2xy | 12,840 | 4.14438546e-08 | 5.96940531e-06 | warm; s3; (46,1); k1 | M1+M2 |
| chbxy | 12,785 | 6.28642738e-08 | 9.23411372e-06 | warm; s18; (18,1); k1 | M1+M2 |
| chleafxy | 14,795 | 1.71363354e-06 | 1.12987878e-05 | mixed; s12; (70,1); k1 | M1+M2 |
| chucxy | 8,979 | 7.1534887e-06 | 0.00260921413 | mixed; s12; (70,1); k1 | M1+M2 |
| chv2xy | 9,907 | 0.000287979841 | 0.00537469264 | mixed; s12; (70,1); k1 | M1+M2 |
| chvxy | 8,951 | 0.000320922583 | 0.00809465409 | mixed; s12; (70,1); k1 | M1+M2 |
| chxy | 8,904 | 0.000288829207 | 0.00795507923 | mixed; s12; (70,1); k1 | M1+M2 |
| cmxy | 9,057 | 5.23710623e-05 | 0.00523052327 | mixed; s12; (70,1); k1 | M1+M2 |
| deeprechxy | 15,360 | 0 | 0 | — | exact |
| eahxy | 10,968 | 0.124389648 | 8.46097729e-05 | warm; s13; (75,1); k1 | M1+M2 |
| ecanxy | 9,418 | 3.55830707e-08 | 0.0221311327 | warm; s20; (80,1); k1 | M1+M2 |
| edirxy | 2,728 | 3.73074727e-09 | 0.00104887238 | warm; s5; (15,1); k1 | M1+M2 |
| eflxbxy | 14,203 | 1.90734863e-06 | 2.20311113e-07 | warm; s29; (1,1); k1 | M1+M2 |
| emiss | 15,212 | 1.1920929e-07 | 1.19680687e-07 | mixed; s23; (115,1); k1 | M1 |
| etranxy | 8,763 | 3.68236215e-08 | 0.00341342301 | warm; s3; (108,1); k1 | M1+M2 |
| evbxy | 3,556 | 0.000171661377 | 0.0326428292 | warm; s29; (92,1); k1 | M1+M2 |
| evcxy | 9,224 | 0.0893249512 | 0.0221311597 | warm; s20; (80,1); k1 | M1+M2 |
| evgxy | 6,871 | 0.0104064941 | 0.000939503318 | warm; s5; (15,1); k1 | M1+M2 |
| fastcpxy | 15,360 | 0 | 0 | — | exact |
| firaxy | 3,284 | 0.037399292 | 0.000559430757 | warm; s13; (75,1); k1 | M1+M2 |
| forcplsm | 15,360 | 0 | 0 | — | exact |
| forcqlsm | 15,360 | 0 | 0 | — | exact |
| forctlsm | 15,360 | 0 | 0 | — | exact |
| forcwlsm | 15,360 | 0 | 0 | — | exact |
| forczlsm | 15,360 | 0 | 0 | — | exact |
| fpicexy | 15,360 | 0 | 0 | — | exact |
| fsaxy | 13,387 | 0.000122070312 | 3.20501144e-07 | warm; s6; (12,1); k1 | M1 |
| fvegxy | 15,360 | 0 | 0 | — | exact |
| fwetxy | 12,128 | 1.66073442e-05 | 0.000318285601 | warm; s20; (80,1); k1 | M1+M2 |
| gddxy | 15,360 | 0 | 0 | — | exact |
| ghbxy | 4,193 | 0.000129699707 | 0.00613959928 | warm; s25; (96,1); k1 | M1+M2 |
| ghvxy | 6,928 | 0.0455970764 | 0.00120522576 | mixed; s27; (119,1); k1 | M1+M2 |
| gppxy | 15,360 | 0 | 0 | — | exact |
| grainxy | 15,360 | 0 | 0 | — | exact |
| grdflx | 3,307 | 0.0410385132 | 0.00613959928 | mixed; s27; (119,1); k1 | M1+M2 |
| hfx | 4,719 | 0.608573914 | 0.0118196484 | mixed; s12; (70,1); k1 | M1+M2 |
| irbxy | 5,971 | 8.39233398e-05 | 1.783365e-06 | warm; s25; (77,1); k1 | M1+M2 |
| ircxy | 8,150 | 0.0585632324 | 0.00117450582 | warm; s13; (75,1); k1 | M1+M2 |
| ireloss | 15,360 | 0 | 0 | — | exact |
| irfivol | 15,360 | 0 | 0 | — | exact |
| irgxy | 6,917 | 0.0268859863 | 2.31357549 | mixed; s27; (119,1); k1 | M1+M2 |
| irmivol | 15,360 | 0 | 0 | — | exact |
| irnumfi | 15,360 | 0 | 0 | — | exact |
| irnummi | 15,360 | 0 | 0 | — | exact |
| irnumsi | 15,360 | 0 | 0 | — | exact |
| irrsplh | 15,360 | 0 | 0 | — | exact |
| irsivol | 15,360 | 0 | 0 | — | exact |
| irwatfi | 15,360 | 0 | 0 | — | exact |
| irwatmi | 15,360 | 0 | 0 | — | exact |
| irwatsi | 15,360 | 0 | 0 | — | exact |
| isnowxy | 15,360 | 0 | 0 | — | exact |
| lai | 15,360 | 0 | 0 | — | exact |
| lfmassxy | 15,360 | 0 | 0 | — | exact |
| lh | 3,678 | 0.181137085 | 0.00281622541 | warm; s20; (80,1); k1 | M1+M2 |
| neexy | 15,360 | 0 | 0 | — | exact |
| nppxy | 15,360 | 0 | 0 | — | exact |
| pahbxy | 15,360 | 0 | 0 | — | exact |
| pahgxy | 15,360 | 0 | 0 | — | exact |
| pahvxy | 15,360 | 0 | 0 | — | exact |
| pahxy | 15,360 | 0 | 0 | — | exact |
| pgsxy | 15,360 | 0 | 0 | — | exact |
| pondingxy | 15,360 | 0 | 0 | — | exact |
| psnxy | 14,659 | 5.7220459e-06 | 3.47500061e-07 | warm; s7; (67,1); k1 | M1+M2 |
| q2mbxy | 6,612 | 2.98023224e-08 | 3.40295894e-06 | warm; s28; (63,1); k1 | M1+M2 |
| q2mvxy | 10,596 | 4.83356416e-07 | 5.45148311e-05 | warm; s13; (75,1); k1 | M1+M2 |
| qdewcxy | 15,316 | 4.41957582e-12 | 0.0128744014 | mixed; s3; (39,1); k1 | M1+M2 |
| qdriprxy | 15,360 | 0 | 0 | — | exact |
| qdripsxy | 15,360 | 0 | 0 | — | exact |
| qevacxy | 10,028 | 3.55830707e-08 | 0.00340359 | warm; s20; (80,1); k1 | M1+M2 |
| qfrocxy | 15,356 | 8.70969963e-14 | 0.000108236703 | mixed; s20; (50,1); k1 | M1+M2 |
| qfrzcxy | 15,196 | 8.48103809e-11 | 0.00714313179 | mixed; s29; (102,1); k1 | M1+M2 |
| qfx | 3,748 | 7.21483957e-08 | 0.00287183695 | warm; s20; (80,1); k1 | M1+M2 |
| qintrxy | 15,360 | 0 | 0 | — | exact |
| qintsxy | 15,360 | 0 | 0 | — | exact |
| qmeltcxy | 14,580 | 2.79492269e-08 | 0.0277777192 | mixed; s27; (119,1); k1 | M1+M2 |
| qmeltxy | 15,344 | 3.17886588e-08 | 0.000399910046 | mixed; s25; (87,1); k1 | M1+M2 |
| qrainxy | 15,360 | 0 | 0 | — | exact |
| qsfc | 11,111 | 7.84173608e-07 | 7.41102719e-05 | warm; s13; (75,1); k1 | M1+M2 |
| qsnbotxy | 15,360 | 0 | 0 | — | exact |
| qsnfroxy | 14,060 | 1.93622895e-13 | 0.000896343428 | snowy; s22; (26,1); k1 | M1+M2 |
| qsnowxy | 15,360 | 0 | 0 | — | exact |
| qsnsubxy | 9,505 | 2.00600425e-10 | 0.00104887238 | mixed; s27; (119,1); k1 | M1+M2 |
| qsubcxy | 14,798 | 2.59774424e-11 | 0.0221311327 | mixed; s29; (102,1); k1 | M1+M2 |
| qtdrain | 15,360 | 0 | 0 | — | exact |
| qthrorxy | 15,360 | 0 | 0 | — | exact |
| qthrosxy | 15,360 | 0 | 0 | — | exact |
| radswdirfrac | 15,360 | 0 | 0 | — | exact |
| radswvisfrac | 15,360 | 0 | 0 | — | exact |
| rainlsm | 15,360 | 0 | 0 | — | exact |
| rechxy | 15,360 | 0 | 0 | — | exact |
| rs | 14,799 | 0.000366210938 | 1.00825733e-06 | mixed; s4; (18,1); k1 | M1+M2 |
| rsshaxy | 14,868 | 0.0009765625 | 4.57779937e-07 | mixed; s4; (18,1); k1 | M1+M2 |
| rssunxy | 14,722 | 0.0009765625 | 4.57779937e-07 | mixed; s4; (18,1); k1 | M1+M2 |
| rtmassxy | 15,360 | 0 | 0 | — | exact |
| runsbxy | 14,688 | 2.18278728e-11 | 2.00657877e-07 | mixed; s11; (2,1); k1 | M1+M2 |
| runsfxy | 15,354 | 2.32830644e-10 | 1.34471419e-07 | mixed; s6; (106,1); k1 | M1+M2 |
| sagxy | 12,783 | 3.05175781e-05 | 3.64568333e-07 | warm; s2; (64,1); k1 | M1 |
| savxy | 14,107 | 6.10351562e-05 | 2.71640489e-07 | warm; s2; (77,1); k1 | M1 |
| sfcrunoff | 15,356 | 2.32830644e-10 | 1.34471419e-07 | mixed; s6; (106,1); k1 | M1+M2 |
| sh2o | 61,424 | 1.49011612e-08 | 9.7871941e-08 | mixed; s19; (55,1); k1 | M1+M2 |
| shbxy | 4,253 | 5.81741333e-05 | 0.0118196484 | warm; s2; (24,1); k1 | M1+M2 |
| shcxy | 8,575 | 0.610359192 | 0.00708484752 | mixed; s12; (70,1); k1 | M1+M2 |
| shgxy | 6,841 | 0.0193448067 | 0.0909094156 | mixed; s27; (119,1); k1 | M1+M2 |
| smcwtdxy | 15,360 | 0 | 0 | — | exact |
| smois | 61,248 | 2.98023224e-08 | 1.10167878e-07 | mixed; s25; (4,1); k1 | M1+M2 |
| smoiseq | 61,440 | 0 | 0 | — | exact |
| smstav | 15,360 | 0 | 0 | — | exact |
| smstot | 15,360 | 0 | 0 | — | exact |
| sneqvoxy | 15,360 | 0 | 0 | — | exact |
| snicexy | 46,064 | 1.90734863e-06 | 2.54755943e-07 | mixed; s25; (87,1); k-1 | M1+M2 |
| snliqxy | 46,064 | 1.90734863e-06 | 0.000200574982 | mixed; s25; (87,1); k-1 | M1+M2 |
| snow | 15,350 | 1.11758709e-08 | 7.0350459e-07 | mixed; s12; (70,1); k1 | M1+M2 |
| snowc | 12,867 | 8.94069672e-08 | 2.26150788e-07 | mixed; s2; (3,1); k1 | M1 |
| snowenergy | 15,336 | 0.00263214111 | 6.88649008e-05 | mixed; s27; (119,1); k1 | M1+M2 |
| snowh | 15,330 | 7.4505806e-09 | 6.82348449e-07 | mixed; s18; (91,1); k1 | M1+M2 |
| snowlsm | 15,360 | 0 | 0 | — | exact |
| soilenergy | 15,349 | 0.0078125 | 1.48257529e-06 | warm; s3; (108,1); k1 | M1+M2 |
| stblcpxy | 15,360 | 0 | 0 | — | exact |
| stmassxy | 15,360 | 0 | 0 | — | exact |
| t2mbxy | 14,621 | 3.05175781e-05 | 1.15086029e-07 | warm; s1; (82,1); k1 | M1+M2 |
| t2mvxy | 11,693 | 0.00244140625 | 8.75278336e-06 | warm; s20; (80,1); k1 | M1+M2 |
| tahxy | 12,624 | 0.00567626953 | 1.96924663e-05 | warm; s13; (75,1); k1 | M1+M2 |
| taussxy | 15,360 | 0 | 0 | — | exact |
| tgbxy | 14,926 | 3.05175781e-05 | 1.1451157e-07 | warm; s1; (101,1); k1 | M1+M2 |
| tgvxy | 14,594 | 0.00149536133 | 5.09546987e-06 | warm; s13; (75,1); k1 | M1+M2 |
| tgxy | 14,686 | 0.00134277344 | 4.58064173e-06 | warm; s13; (75,1); k1 | M1+M2 |
| tradxy | 10,595 | 0.00650024414 | 2.21096762e-05 | warm; s13; (75,1); k1 | M1+M2 |
| trxy | 8,548 | 0.0924377441 | 0.00341340423 | warm; s3; (108,1); k1 | M1+M2 |
| tsk | 10,595 | 0.00650024414 | 2.21096762e-05 | warm; s13; (75,1); k1 | M1+M2 |
| tslb | 61,433 | 3.05175781e-05 | 1.12510542e-07 | warm; s3; (108,1); k1 | M1+M2 |
| tsnoxy | 46,060 | 0.000152587891 | 5.58755798e-07 | mixed; s27; (119,1); k-1 | M1+M2 |
| tvxy | 12,968 | 0.0061340332 | 2.24216697e-05 | mixed; s27; (119,1); k1 | M1+M2 |
| udrunoff | 15,165 | 2.32830644e-10 | 1.05548673e-07 | snowy; s21; (126,1); k1 | M1+M2 |
| waxy | 15,360 | 0 | 0 | — | exact |
| wgapxy | 15,360 | 0 | 0 | — | exact |
| woodxy | 15,360 | 0 | 0 | — | exact |
| wslakexy | 15,360 | 0 | 0 | — | exact |
| wtxy | 15,360 | 0 | 0 | — | exact |
| xsaixy | 15,360 | 0 | 0 | — | exact |
| z0 | 15,360 | 0 | 0 | — | exact |
| znt | 15,360 | 0 | 0 | — | exact |
| zsnsoxy | 107,474 | 2.38418579e-07 | 2.46600002e-07 | mixed; s28; (3,1); k4 | M1+M2 |
| zwtxy | 15,360 | 0 | 0 | — | exact |

The device differs in 94 fields; the remaining 75 are bit-identical. Largest absolute difference is `canhsxy = 0.6310930848121643` at mixed step 12, column `(70,1)`; `hfx = 0.6085739135742188` at the same point.

Mutants are isolated scratch copies. Each comparison below is against the **clean port with the same normal host codegen**, so the existing reference/port `soilenergy` failure cannot falsely count as mutant detection. All mutant input streams match the corresponding clean input stream.

| Mutant | Literal change | Catching fixtures (differing values) | Catching arm; largest observed abs difference |
|---|---|---|---|
| constant | canopy ice capacity coefficient `6.6` → `6.6000003814697265625`; binary32 `40D33333` → `40D33334`, exactly 1 ULP | mixed: 5,046, patchy: 5,046 | host normal; `eahxy` 0.000122070312; mixed; s14; (83,1); k1 |
| branch | first rain-interception condition `(LeafAreaIndEff+StemAreaIndEff) > 0.0` → `<= 0.0` | warm: 217,648, mixed: 149,197, patchy: 149,197 | host normal; `eahxy` 166.014893; warm; s7; (105,1); k1 |
| mask | add `if (I == NoahmpIO%ITE .and. J == NoahmpIO%JTE) cycle` in both count/fill loops; drop column `(128,1)` | warm: 3,055, mixed: 2,401, snowy: 2,401, patchy: 2,401 | host normal; `forcplsm` 99749; warm; s1; (128,1); k1 |

The constant survives `warm` and `snowy`; the branch survives `snowy`. These are retained findings, not fixtures omitted from the matrix. The mask additionally reports 3,810 column calls and 30 incomplete steps. Its maximum is `forcplsm`: processed pressure 89,750 versus skipped-column sentinel −9,999. [Mutation literals, hashes, commands, and scratch paths](runs/5831552.casper-pbs/mutants.json).

```text
W6_MUTANT_CONSTANT_CAUGHT=true
W6_MUTANT_BRANCH_CAUGHT=true
W6_MUTANT_MASK_CAUGHT=true
W6_HOST_NORMAL_BIT_IDENTICAL=false
W6_HOST_MNOFMA_BIT_IDENTICAL=true
W6_ORACLE_STATUS=FAILED
```

Measured coverage (column-steps, unless a row explicitly counts layer/branch executions):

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

Input-state counts are read from the unmodified paired fixture stream; branch/loop counts come from an additional host probe copy with 1,544 probes in 113 files. It observed **827 of 2,837 instrumented edges**; **2,010 edges were not observed** across any fixture. [All branch edges and per-fixture counts](coverage_summary_v1/branch_edges.tsv); [explicit complete unobserved-edge list](coverage_summary_v1/unreached_branches.tsv). The catalog includes retained option-disabled and glacier routines, so 827/2,837 is not a percentage of reachable capability-envelope code. Scalar utility/solver subroutines without an IO/column dummy and most functions are not instrumented; [probe manifest and omitted procedures](coverage_snapshot_v1/coverage_manifest.json).

Instrumentation changes the normal-host `soilenergy` reduction by exactly the same 69/93/69 values; the other 168 observed fields are exact against the uninstrumented port. Counter observations therefore describe that probe build, with identical observed physical states/fluxes, and are not asserted to be a GPU instruction-level branch trace. The input snow/frozen-state counts are also available from each uninstrumented run.

Explicit gaps in these fixtures:

- One explicit snow layer; complete snow-layer removal/merging (`SnowIce <= 0.1`, thin-pack collapse, thickness below minimum); one-to-two-layer splitting and two-to-three-layer creation. Redistribution of already existing two/three-layer snow is reached.
- Nighttime (`CosSolarZenithAngle <= 0`, probe 3); invalid radiation fractions; southern-hemisphere phenology and December/January interpolation wrap; the cropland and wetland vegetation-type special cases (probes 122–123).
- Open-water masks, mixed land/water packing, zero-packed-column tiles, sea-ice masks, glacier and urban columns; all current fixtures are land, USGS vegetation class 7 and soil class 4. `patchy` rearranges thermal classes; it is not a land/water-mask fixture.
- Changing masks, multiple J rows, tiles/domains, IO owner/allocation changes after initial entry, changing parameter tables/static configuration, and non-clean status or parameter-pack fallback/replay. No claim of WRF residency correctness follows.
- The positive capability rejection branches: SNICAR, crop, dynamic vegetation, MMF/VIC/Xinanjiang/dynamic-VIC runoff, groundwater TOPMODEL/equilibrium-table/MMF, wetland, tile drainage, irrigation, BATS albedo, AR25 snow cover, Anderson compaction, Chen97 drag, Jarvis stomata, Koren supercooling, urban option/column, glacier, sea ice, WRF-Hydro, alternative land use, five soil layers, and surface scheme 2. All 27 positive-control returns are unobserved in this fixture matrix.
- Additional rare branches and false edges are enumerated individually, by exact predicate/source line and zero counts, in `unreached_branches.tsv`; the instrumented list is not asserted to cover uninstrumented utility/function branches.

W7 G3 with `diagnostics/noahmp_port/fixtures/fix4_water`, `fix4_mix`, `fix4_seaice`, `fix4_fallback`, `fix4_land`, and `fix4_snow` is where some mask, fallback, and model-boundary gaps are to be tested. Those fixtures were neither modified nor run by W6, and they do not retroactively fill these gaps.

PBS jobs and verification limits:

| Job | Node | Purpose | PBS exit |
|---|---|---|---:|
| 5831552.casper-pbs | casper36 | All baseline arms, three mutants, normal/strict math probes | 1 (required host check failed) |
| 5831569.casper-pbs | casper36 | Integer-power precision and actual-forcing EXP diagnostics | 0 |
Both were requested through `casper`, account `WYOM0247`, `v100_32gb`, and used the byte-identical `../gpu_bind_pbs.sh` helper. Neither node was casper25. No timing claim is made. Host builds/preflight and coverage probes ran on `crlogin2`, always with one compilation at a time. Final PBS statuses, GPU identities, compiler records, stdout, raw data and binary hashes are retained under `runs/`. The separate WRF job 5831530 was only queried; it was not altered. Copies of all six executed oracle binaries are also retained under [binaries/](binaries/manifest.json).

Reproduce in a fresh W6/scratch destination (scripts never clean/delete existing trees):

```bash
python3 prepare_oracle.py /glade/derecho/scratch/fzhao/tmp/w6-new-snapshot
# Submit from w6_oracle; default job builds both host codegens and the device serially.
qsub -v W6_SNAPSHOT=/glade/derecho/scratch/fzhao/tmp/w6-new-snapshot run_oracle.pbs
python3 compare_oracle.py runs/5831552.casper-pbs --output /glade/derecho/scratch/fzhao/tmp/w6-recomparison.json
# Expected comparison exit: 1, with the recorded host failures.
```
Coverage: `prepare_coverage.py SNAPSHOT NEW_PROBE_SNAPSHOT`, configure this CMake project with `W6_MODE=normal` and `W6_SNAPSHOT=NEW_PROBE_SNAPSHOT`, build `-j 1`, then run all four scenarios with `--columns 128 --steps 30 --prefix NEW_OUTPUT_PREFIX` from the snapshot parameter directory; `summarize_coverage.py PROBE_SNAPSHOT PROBE_RUNS CLEAN_NORMAL_RUNS NEW_SUMMARY_DIR` re-derives the tables.

Development findings are retained: the first coverage launch preceded completion of its link and exited 127 (`coverage_runs_v1/warm.log`); `coverage_runs_v2` contains the completed runs used above. Device SASS extraction through `cuobjdump`/`nvdisasm` failed with an ELF architecture diagnostic; the M2 evidence is the executed precision-equivalence probe plus the host call-site disassembly, not a claimed device disassembly.

Not verified: free-running device accumulation, exhaustive capability/utility/function branch coverage, GPU branch-counter equivalence, per-field isolation of one unique math operation, WRF G2/G3 integration/residency/fallback/decomposition, and performance. The observed host defect is left intact for a separate correction; W6 does not pass.
