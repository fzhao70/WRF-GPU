# Coastal (half land) case: urban columns put Noah-MP on the CPU (2026-10-02)

Binary 42fe1a2e (production). The cases are described in `real_case_coast_inputs/README.md`.

## Measurements (20-minute window, first 3 steps dropped)

| run | job | mean s/step | ordinary | radiation |
|---|---|---:|---:|---:|
| 5 km 4 A100, ocean case (reference, RESULTS phase 21) | - | 0.075 | ~0.066 | - |
| 5 km 4 A100, coastal | 7689815 | 0.37449 | 0.35239 | 0.55128 |
| 5 km 4 A100, coastal, 277 urban cells set to class 2 (ablation) | 7690082 | 0.11370 | 0.09335 | 0.27645 |
| 1 km 8 A100, ocean case (production) | - | 0.22856 | - | - |
| 1 km 8 A100, coastal | 7690033 | 2.40567 | 2.37568 | 3.84504 |

## Cause

`NoahmpGpuCapable` (phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:123,124,142,143) refuses the GPU
path for a rank whose tile has any urban column (IVGTYP == ISURBAN_TABLE, USGS 1), any glacier column
(USGS 24) or any sea ice. A refused rank runs `NoahmpDriverHostLoop` over all its land columns on the host.
nsys CPU sampling on rank 3 (NE, land; job 7690072) shows NoahmpDriverHostLoop -> NoahmpMain ->
Energy/Water/SoilWater and per-call managed allocations in the steady window. Rank 0 (SW, mostly ocean;
job 7690050) spends its time in MPI waits for the land ranks. GPU kernel time is the same as in the ocean case.
The ablation removes about 70% of the 5 km step.

The remaining +0.027 s/step (ordinary 0.093 vs about 0.066) relative to the ocean case is the cost of GPU land
physics plus the different weather in this case. It has not been decomposed.

## Consequence for the test campaign

At 2.4 s/step the 1 km 72 h correctness runs need about 22 h (8 GPUs) and about 40 h (4 GPUs). Both were cancelled
(7690034, 7690032). The 5 km and 2.5 km correctness runs and all CPU references continue. With urban present,
they test the CPU-fallback path for Noah-MP, not the GPU Noah-MP kernel.

## Fix: urban (sf_urban_physics=0) and glacier columns on the GPU (user decision 2026-10-02)

Track `tracks/URBAN` = copy of phase21 `combo/tree` (faa3ab67 source, commit dd258be8d) + Noah-MP edits (Codex, reviewed) +
`phys/Makefile` dependency lines. Binary **cdec3cf4** (build 7690602). Edits: urban VegType/FlagUrban, SoilHeatCapacity 3.0e6
and urban soil-moisture limits restored in the GPU in-transfers; glacier split (IndicatorIceSfc, 263.15 K cap,
NoahmpMainGlacier) in NoahmpGpuDriverColumn; 35 glacier routines made `routine seq` (fixed-size scratch, status instead of
stop/print); glacier out-transfer blocks restored; payload + isurban_table, urbtype_beg, albice_table; the four
has_urban/has_glacier rejections removed from NoahmpGpuCapable. Upstream (host) Noah-MP files unchanged.
Codex audit: `tracks/URBAN/tree/WRFV4.8.0/phys/noahmp/urban_glacier_audit/` (ALL PASS).

Gates (5 km, 4 A100, fixed dt 40 s, 3 steps, history every step; runner `infra/gate_arms.pbs`, baseline 7690472, new 7690623):

| gate | result |
|---|---|
| ocean case, cdec3cf4 vs faa3ab67 | all float fields bit-identical |
| coastal case with urban removed (ordinary land only), new vs old | bit-identical |
| coastal (urban) repeat, new | bit-identical |
| glacier test case (198 cells set to USGS 24) repeat, new | bit-identical |
| step 1, GPU urban vs old CPU fallback | TSK/T2/TG/SMOIS/TSLB 0 ULP, HFX <= 4 ULP, LH/QFX <= 2 ULP (other land: TSK 222 ULP, HFX 21104 ULP = accepted host-vs-GPU level) |
| step 1, GPU glacier vs old CPU fallback | all listed fields identical |

20-minute performance (mean s/step; ocean column = 42fe1a2e ocean case; CPU = WRF 4.8.0 ifort on the same coastal inputs):

| case | old 42fe1a2e | new cdec3cf4 | ocean case | CPU coastal | GPU vs CPU |
|---|---:|---:|---:|---:|---:|
| 5 km, 4 A100 (job 7690646) | 0.37449 | 0.11295 | 0.07502 | 0.21466 (1 node) | 1.90x |
| 2.5 km, 4 A100 (7690647) | 1.28218 | 0.23771 | 0.15408 | 0.43847 (2 nodes) | 1.84x |
| 1 km, 4 A100 (7690648) | 4.73920 | 0.69707 | 0.40934 | pending (8 nodes) | |
| 1 km, 8 A100 (7690649) | 2.40567 | 0.38837 | 0.22856 | pending (8 nodes) | |

## Correctness: GPU cdec3cf4 vs WRF 4.8.0 CPU (ifort), same coastal inputs and tables

Hourly `wrfverify` stream (auxhist11). Quilting must be OFF for it: through the quilt server the serial-netCDF auxhist11
files get 0 records (jobs 7690653/7690654/7690656, cancelled/discarded); `NOQUILT=1` in the arm run scripts.
Comparator `real_case_coast_verify/compare_coast.py` (frame 0 excluded from pooled stats); outputs `real_case_coast_verify/out_<grid>/`.

| grid | GPU job | CPU job | t0 | land T2 bias / RMSE (K) | land TSK bias / RMSE (K) | SMOIS1 RMSE | rain total land / water |
|---|---|---|---|---|---|---|---|
| 5 km 7 d | 7690828 | 7689817 | identical | +0.0008 / 0.164 | +0.0012 / 0.203 | 3.5e-4 | +1.5% / +11.3% |
| 2.5 km 7 d | 7690829 | 7689828 | identical | -0.0006 / 0.228 | -0.0009 / 0.250 | 5.7e-4 | -0.4% / -7.6% |
| 1 km 72 h, 8 A100 | 7690830 | 7690035 | identical | +0.0001 / 0.201 | -0.00001 / 0.216 | 6.1e-5 | -0.1% / +0.3% |
| 1 km 72 h, 4 A100 | 7690655 | 7690035 | identical | +0.0001 / 0.200 | -0.00001 / 0.215 | 6.0e-5 | -0.3% / -4.0% |

RMSE grows from round-off and saturates (5 km land T2 0.004 K at 1 h, ~0.1 K from day 3 to day 7); biases are 2-3
orders of magnitude below RMSE; the largest relative differences are ocean rain and cloud (convective chaos).
No chaos-floor (1-ULP perturbed) run was made for this case.
