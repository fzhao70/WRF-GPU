# Phase 17 porting session — 2026-09-20 to 2026-09-22

Branch `phase17_real_multi_resolution`, repository HEAD `6f29cbd67` throughout.
All timing on **4 x A100 (Derecho)**, `real_case_5km_derecho_4a100`, 250x250x60, `dt=40`,
`radt=5`, **radiation on**, 60-step window, first three steps discarded.

> **Update 2026-09-23: S2 source COMMITTED as `8bc389b3b` (four files, hash-identical to `bin_S2`'s sources), NOT rebuilt or staged.** At the time of writing (2026-09-22) nothing had been installed. The repository working tree is
> clean for `dyn_em phys share frame external Registry main`; all nine arms still hold the
> baseline binary `adf1584708903e9d`. Every candidate lives in `patches/phase17_candidates/`
> and every binary under `diagnostics/phase17_surface_driver_port_20260920/bin_*/`.

---

## 1. Headline

**`S2` = −7.256% on the mean 5 km step, bit identical, +28/−4 lines across four files (`git show --stat 8bc389b3b`; an earlier "16 lines" count was wrong).**

| | baseline | S2 | effect |
| --- | ---: | ---: | ---: |
| ordinary step | 0.15605 s | 0.14966 s | **−4.092%** (23.1x noise floor) |
| radiation step | 1.45051 s | 1.30998 s | **−9.688%** (26.4x) |
| mean step | 0.31502 s | 0.29216 s | **−7.256%** (44.3x) |

Job 7551507, binary `d417be8d5f956d71`. Both self-controls identical; S2 bit identical to the
baseline over the full 612,413,624-byte `wrfout` (2 time records, 60 evolved steps).

Its four components, each measured on its own first:

| component | file | mean step | radiation step |
| --- | --- | ---: | ---: |
| `cu` — guard the `cu_physics=0` cumulus call | `dyn_em/module_first_rk_step_part1.F` | −2.31% | −0.89% |
| `RC` — `cal_cldfra1`, `PRESENT()` hoisted | `phys/module_radiation_driver.F` | −1.365% | −2.35% |
| `R4` — four arithmetic-only driver loops | `phys/module_radiation_driver.F` | −0.687% | −1.03% |
| `M1` — the two McICA wrappers | `phys/module_ra_rrtmg_{lw,sw}.F` | −3.192% | −5.702% |

The parts predicted the whole: −2.31 + −2.06 (RCR4) = −4.37% predicted for `S` vs −4.384%
measured; `S` + `M1` = −7.58% predicted for `S2` vs −7.256% measured, slightly sub-additive as
expected when two changes cut traffic on the same radiation step.

---

## 2. The full ledger

| candidate | what it is | mean step | identity | verdict |
| --- | --- | ---: | --- | --- |
| **S2** | cu + RCR4 + M1 | **−7.256%** | PASS | **ready, not installed** |
| S | cu + RCR4 | −4.384% | PASS | superseded by S2 |
| cu | 2 lines: `IF (cu_physics /= 0)` around the cumulus call | −2.31% | PASS | in S2 |
| M1 | 4 lines: `!$acc kernels` on the McICA wrappers' array copies | −3.192% | PASS | in S2 |
| RCR4 | RC + R4 | −2.064% | PASS | in S2 |
| RC | `cal_cldfra1` on the device | −1.365% | PASS | in RCR4 |
| R4 | 4 loops in `radiation_driver` | −0.687% | PASS | in RCR4 |
| R | R4 + `calc_coszen` | −0.420% | **FAIL** | rejected — device libm |
| A | 6 host tile loops in `surface_driver` | −0.125%, −0.101% | PASS | rejected — null twice |
| A5 | A minus the Q2 hunk | inside noise | PASS | rejected — null |
| NM | Noah-MP output map on the device | **+0.902%** | PASS | rejected — regression |
| PF | `cudaMemPrefetchAsync` on the A1 forcing map | **+0.315%** | PASS | rejected — regression |
| NMC | NM + its immediate consumers | **+0.644%** (ordinary +1.551%, 2.2x floor) | **FAIL** — wrfout differs | rejected (job 7567202); Noah-MP output-map track closed |

---

## 3. Method

`patches/phase17_candidates/` — candidates are declared as `(label, file, kind, anchor,
replacement)` tuples and regenerated from `git show HEAD:<file>` on every build.

* `kind='acc'` is gated: strip every `!$acc` line from anchor and replacement and require byte
  equality, so the hunk provably cannot change an executable statement. `kind='stmt'` prints the
  full diff and its sha256.
* Every anchor must occur **exactly once**. This matters because `surface_driver` repeats the
  same loop text once per land-surface scheme — porting the dead copy and leaving the live one on
  the host would produce no symptom at all. Two hunks (2471, 3892) needed widened anchors for
  exactly this reason.
* `build_candidate.pbs` shares one build tree, restoring every candidate-touchable file before
  each build so one candidate's edit cannot leak into another's binary.
* `ab_job.pbs` runs a **palindrome** (base, cand, cand, base) in one job on one node, gives every
  arm two passes, and uses the largest within-arm repeat span as the noise floor. It compares each
  arm against itself on raw bits as well as against the baseline — phase 16 stage 2b passed a
  single comparison by luck and was still a race. Effects are quoted separately on the ordinary,
  radiation and mean step, because a radiation-side change is diluted 8x in the mean at
  `radt=5`/`dt=40`.

Two harness defects found and fixed mid-session, both of which would have been silent:

1. **`phys/noahmp` is a recorded-but-not-checked-out submodule** (`git submodule status` prints
   `-5da0b241…`). `git show HEAD:phys/noahmp/...` fails, so the restore loop would have
   **truncated the ported Noah-MP source to an empty file**. Those paths now restore from a
   pristine copy in `baseline/`, pinned by sha256 and verified before every build.
2. The object-removal and object-check logic assumed `.F` and silently missed `.F90`.

---

## 4. What was measured about where the time is

### 4.1 CPU page faults (job 7550668, baseline, rank 0, 32,885 faults)

| faults | share | symbol |
| ---: | ---: | --- |
| 7,667 | **23.31%** | `noahmpwrfmain` |
| 6,293 | 19.14% | `mcica_subcol_lw` |
| 4,494 | 13.67% | `__c_mset16_avx` |
| 2,506 | 7.62% | `surface_driver` |
| 1,664 | 5.06% | `mcica_subcol_sw` |
| 1,528 | 4.65% | `cal_deform_and_div` |
| 1,442 | 4.38% | `cal_cldfra1` |

### 4.2 CPU sampling (job 7551971, 110,132 call chains, dwarf backtraces)

| leaf | share |
| --- | ---: |
| `libcuda.so` — mostly `cuStreamSynchronize` | **70.1%** |
| `[vdso]` | 7.2% |
| **`noahmpwrfmain`** | **4.6%** |
| profiler overhead | 6.6% |
| `surface_driver`'s own code | **0.09%** |

### 4.3 The two metrics measure different things

**Neither is sufficient alone, and reading one as the other cost a whole hypothesis.**

| | faults | CPU samples | measured |
| --- | ---: | ---: | ---: |
| cumulus guard | (inside the mset rows) | **0 chains** | **−2.31%** |
| `cal_cldfra1` | 4.38% | 0.2% | **−1.365%** |
| McICA wrappers | 24.2% | 0.3% | **−3.192%** |
| `surface_driver`'s own loops | 7.62% | **0.09%** | **null, twice** |
| `noahmpwrfmain` | **23.31%** | **5.6%** | +0.902% (NM) |

`cumulus_driver` returns immediately, so a 1 ms sampler never catches it — yet guarding it was
worth −2.31%. A CPU profile alone would have ranked it at zero; the fault table alone ranked
`surface_driver` at 7.62% when it was worth nothing.

**Also corrected:** a section timer's "host time" computed as wall minus kernel-union *includes
waiting on the GPU*. `surf_driver_tim`'s 0.04047 s was read as host compute for most of this
session; sampling puts `surface_driver`'s own instructions at 0.09%, with 1,267 of its 2,288
chains having `noahmpwrfmain` as the leaf.

---

## 5. Rules corrected by measurement

### 5.1 The wrapper-copy rule now has two halves

The phase-12 rule was *move a host copy to the device when a device kernel last wrote the data*.
It is incomplete — it says nothing about who next **reads** the destination.

> **Corrected:** move a host copy to the device when a device kernel last wrote the **source**
> *and* a device kernel next reads the **destination**. If the consumers are on the host, the
> port relocates the migration instead of removing it.

| | source | destination | measured |
| --- | --- | --- | ---: |
| A1 forcing map (phase 12) | host | device kernel | −18.7% |
| M1 McICA wrappers | device | device | −3.192% |
| RC `cal_cldfra1` | device | device | −1.365% |
| A `surface_driver` loops | mixed | mixed | null |
| A2 resident state (phase 12) | device | host | +1.570% |
| **NM output map** | **device** | **host** | **+0.902%** |

### 5.2 A large fault share does not mean the algorithm is unported

The "29.7% unported McICA" was **not** the stochastic cloud generator —
`generate_stochastic_clouds` already carries nine directives and its main
`(ncol × nsubcol × nlay)` kernel with the KISS jump-ahead is on the device. The 19.14% was
`mcica_subcol_lw`, a **wrapper** whose entire executable body is four whole-array assignments
shuttling device-resident arrays through the host. Two `!$acc kernels` pairs — four lines — bought
−3.192%. **Read the routine before planning the port.**

### 5.3 Transcendentals on the device break bit identity

Candidate `R` moved `calc_coszen`'s `sin`/`cos` to the device and **58 of 279 `wrfout` variables
differed**, the shortwave family at ~5.2e-3 relative. `R4`, the same candidate minus that one
hunk, was bit identical — which isolates the cause. Device libm differs from host libm in the
last ULP; a 1-ULP seed in `coszen` feeds the SW solver and WRF's chaos does the rest. Same floor
the slab-LSM port hit with `EXP`. It cost nothing to drop: `calc_coszen` is 0.09% of faults.

### 5.4 No `PRESENT()` inside a kernel

`module_surface_driver.F:3386` already records it: *"present() cannot be evaluated inside a
kernel and an absent argument cannot be referenced there at all … since the compiler still builds
a data clause for it."* Three hunks this session had to be split or hoisted around it — 3782
(three optionals), `cal_cldfra1` (four), 3799 (eleven derived-type components of static module
data that `mem:managed` does not manage).

---

## 6. Two regressions, diagnosed rather than abandoned

### 6.1 `NM` (+0.902%) is a GPU fault storm, not a transfer

`NVCOMPILER_ACC_TIME` (job 7552399): **zero data transfers** under either region — the implicit
copy clauses are no-ops under `mem:managed`, including the twelve `copy(...)` arrays from the
dead `IOPT_ALB==3` / `IOPT_WETLAND>0` branches that I had predicted were the cost. The cost is
the kernel: **8.007 ms per launch**. 189 fields × 15,625 columns × 4 B × 2 ≈ 23.6 MB, which A100
HBM would move in ~16 µs — 500x slower, one thread per column, so neither bandwidth nor occupancy.
It is demand paging on ~90 host-resident WRF destinations.

### 6.2 `PF` (+0.315%) — the prefetch works, the economics do not

The mechanism is established and reusable: an `ISO_C_BINDING` interface to
`cudaMemPrefetchAsync`, `TARGET` on the helper's dummy so callers need no change,
`integer(c_intptr_t)` for the stream (**not** `type(c_ptr)`), and `LDFLAGS_LOCAL = -cuda`
(`ldd` showing libcudart proves runtime presence, not link-time availability;
`-cudalib=cudart` is not a valid keyword).

**The kernel really did speed up — 5,590 → 5,281 µs/step, −309 µs.** But the eleven prefetches
cost ~960 µs/step, moving ~27 MB at ~28 GB/s. The kernel needs the k=1 planes plus five 2-D
arrays ≈ **800 KB**: the prefetch moved **34x more than required**. My assumption that demand
paging "already pulls in the whole array" was wrong — the driver migrates only touched pages.

**The more valuable finding:** only 309 of the forcing kernel's 5,590 µs is demand-fault stall.
**94.5% survives having its inputs pre-staged**, which refutes the inference that a map kernel
running far below HBM bandwidth must be fault-bound. What remains is `NoahmpIO%<field>(I,J)`
derived-type access — the shape already measured at 58.4% integer address math in the SASS.

---

## 7. Phase-17 infrastructure — open and blocking

Independent of porting, and none of it touches model source.

1. **5 km 4×A100 7-day production COMPLETE**: 15,120 steps, 0.32289 s/step, 4,917 s = **1.37 h**
   against the 1.4 h estimate. Runs on the **old** baseline, so it is stale the moment S2 lands.
2. **2.5 km chain is broken.** The quilt rank called `MPI_ABORT` writing the restart:
   `collect_on_comm.c:139 buffer offset overflow, displace[2] = -1236231992` — a signed-int
   overflow in the quilt gather, the same failure the 1 km arms already avoid by running
   unquilted. Fix: run 2.5 km unquilted. The 3.5 simulated days before it are valid at
   0.73637 s/step.
3. **A latent second bug behind it.** `run_7day.pbs:134` builds `NEXT_RST="wrfrst_d01_…%H:00:00"`
   with colons; WRF writes `…_12_00_00` with underscores. This stops **every** multi-segment arm,
   and has not bitten only because the 5 km arms need one segment.
4. **Six of nine arms have never run** — every 1- and 2-GPU arm. Phase 17 exists to produce
   multi-resolution scaling numbers and currently has three 4-GPU points, one of which failed
   mid-chain.

---

## 8. Recommended order

1. **Install and commit S2** — a verified −7.256% that has been sitting uninstalled.
2. **Re-time the arms** against it; everything measured so far is on the old binary.
3. **Fix the two chain bugs** (2, 3 above).
4. **Run the six missing arms** — the actual phase-17 deliverable.
5. Revisit porting only if `NMC` (job 7567202) flips NM's sign. If it does not, the Noah-MP track
   closes on measurement and the remaining named targets are either owned by no routine
   (the 22.3% in `__c_mset*`) or have measured ceilings under ~0.2% of the step.

---

## 9. Artifacts

| file | contents |
| --- | --- |
| `STATIC_SCAN.md` | which of 2,260 tile-loop nests are live in this configuration (761 device, 1,499 host, ~1,000 unreachable) |
| `PORT_TARGETS.md` | line-anchored candidates in the three target files |
| `AB_RESULTS.md` | every A/B, in order, with the raw per-pass numbers |
| `FAULT_ATTRIBUTION.md` | the CPU page-fault table and what it settles |
| `CPU_SAMPLING.md` | the sampling run, and the automatic-array hypothesis it killed |
| `static_scan/` | `hostscan.py`, `hostscan2.py`, `arrayscan.py`, `autoscan.py`, `scan3.json` |
| `patches/phase17_candidates/` | `candidates.py`, `make_candidate.py`, `build_candidate.pbs`, `ab_job.pbs`, `nsys_uvm.pbs`, `nsys_backtrace.pbs`, `acctime.pbs`, `baseline/`, `ldflags/` |
| `bin_*/` | one binary per candidate, each with `build.ok` recording HEAD, base sha and candidate sha |

---

## 10. Addendum 2026-09-23 — production results, the restart bug, and the RRTMG plan

Update: S2 source committed as `8bc389b3b` (source only). All nine arms still hold baseline `adf1584708903e9d`
(= md5 `bfc4e65e`). S2 (`d417be8d`) is still only in `bin_S2/`. `NMC` is closed (§2 ledger).

### 10.1 The three 4xA100 production runs (baseline binary, from `rsl.out.0000`)

| arm | grid | dt | steps | mean s/step | ordinary (median) | wall |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| 5 km | 250x250x60 | 40 s | 15,120 | 0.32341 | 0.16052 | 4,917 s, 7 days complete |
| 2.5 km | 500x500x60 | 20 s | 30,240 | 0.74141 | 0.41709 | 22,467 s, 7 days complete |
| 1 km | 1000x1000x60 | 8 s | 6,300 | 2.75897 | 2.30805 | 17,526 s, segment 0 of 12 only |

§7.2 is resolved: the 2.5 km arm ran unquilted and completed in one segment. The adaptive stepper
sat at its cap in all three runs.

### 10.2 Radiation costs the same per column at every resolution

Radiation steps separated from ordinary steps (> 1.5x median), excess over the ordinary median, per
column, grouped by UTC hour. The domain is centred at 28 N, 130 W, so 04–13 UTC is night (LW only).

| us per column per radiation call | 5 km | 2.5 km | 1 km |
| --- | ---: | ---: | ---: |
| columns per GPU | 15,625 | 62,500 | 250,000 |
| day (LW + SW) | 20.9 | 20.6 | 20.1 |
| night (LW only) | 14.5 | 14.3 | 14.1 |

* Flat to 3–4% over a 16x range in columns per GPU. **There is no fixed overhead to amortise;
  radiation cost is set by the column count alone.** LW is ~14.3 of the ~20.6 us, i.e. ~70% of
  the call.
* Correction: a first estimate of 16.9 us/column at 1 km was a window artifact — segment 0
  covers 00–14 UTC, 9 of which are night hours. On matched hours the three agree.
* Radiation's share of wall time falls as resolution rises (calls per simulated hour are fixed by
  `radt=5`, while steps scale with 1/dt): **53% at 5 km, 46% at 2.5 km, 14% at 1 km**
  (first 14 h only). RRTMG is the lever at 5 and 2.5 km; the non-radiation step is the lever at 1 km.
* Why it is flat — two different reasons:
  - **LW** runs in fixed batches of `RRTMG_LW_COLMAX = 1024` (`module_ra_rrtmg_lw.F:13721`). Every
    launch is the same size at every resolution, so the flat cost follows from the batching and says
    nothing about whether LW is starved (see 10.6).
  - **SW** runs in batches of up to `RRTMG_SW_COLMAX = 16384` (`module_ra_rrtmg_sw.F:12123`): 1
    batch at 5 km, 4 at 2.5 km, 16 at 1 km. SW is also flat, so SW really is bound by its per-column
    work at 15.6k columns.
* Prediction for the unrun 1/2-GPU arms: radiation per call ≈ 4 x 20.6 us x columns / N_GPU
  (valid between 15.6k and 250k columns per GPU; the 1 km 1/2-GPU points, 500k–1M columns per GPU,
  are outside that range). Any scaling loss in those arms should then show up in the
  non-radiation part.

### 10.3 The ordinary step does gain from more columns — except 1 km in steady state

| us per column, ordinary step | 5 km | 2.5 km | 1 km, first steps | 1 km, steady |
| --- | ---: | ---: | ---: | ---: |
| | 2.57 | 1.67 | **1.46** | 2.31 (cold start) / 3.64 (restart) |

From 5 km to 2.5 km the ordinary step gets 1.54x cheaper per column, and the first 1 km steps
continue that trend. But **both 1 km segments run ~1.46 s/step for a few steps, then jump**: segment 0
goes to 2.31 s at step 4, segment 1 to 3.64 s right after its first radiation call. The binary is the
same, and the namelists differ only in `start_hour`/`restart`. Cause unknown. Job **7578814**
(`diagnostics/phase17_1km_regime_20260923/regime_probe.pbs`) runs 1 km cold / 1 km restart /
2.5 km cold for 20 min each, sampling GPU memory every 500 ms and wrf.exe RSS every 2 s. The
hypothesis it tests is managed-memory oversubscription of the 40 GB A100 at 250k columns per GPU.

### 10.4 The 1 km chain died from a stock-WRF adaptive-dt bug, not the port

Segment 1 (job 7569359, restart at 2020-07-15_14:00) ran 1,799 steps at dt=8 s. The next step went
**17:59:52 -> 20:00:00, dt = 7,208 s**. It produced 1e6–1.4e7 v_cfl violations per rank and
`W: *******`, wrote a garbage 20:00 frame, then hit FATAL on `wrflowinp_d01` (no 20:00 record).
The first CFL line (W = 0.02 m/s, w-cfl 37.7) is the signature: the time step broke before the flow
did.

`dyn_em/adapt_timestep_em.F:300`:
`bc_time = NINT((curr_secs + time_to_bc)/interval_seconds)*interval_seconds`, where `curr_secs`
counts from the (restart) start. This assumes the run starts on an LBC time. Restart at 14:00 with
`interval_seconds=21600`: NINT(14400/21600) = 1, so it steps to 21,600 s after 14:00 = 20:00.

**Every multi-segment arm is exposed** (segment length must be a multiple of 6 h):

| arm | SEG_HOURS now | aligned choice |
| --- | ---: | --- |
| 1 km 1xA100 | 4 | 6 x 28 |
| 1 km 2xA100 | 8 | 6 x 28 |
| 1 km 4xA100 | 14 | 12 x 14 |
| 2.5 km 1xA100 | 28 | 24 x 7 |
| 2.5 km 2xA100 | 56 | 42 x 4 |

`restart_interval` is hard-coded per arm in `namelist.input.7day` and must change with it. The 14:00
restart file cannot be used to continue: any run started from it hits the same step at 18:00. The
1 km 4xA100 chain must restart from segment 0, which frees it to run on S2 alongside the other arms.
The colon/underscore restart-name fix (§7.3) is in `real_case_1km_derecho_4a100/run_7day.pbs` only
(uncommitted); the other eight arms still lack it.

### 10.5 RRTMG: what limits it, and what to take from RTE+RRTMGP and RRTMGP.jl

**Diagnosis.** The LW kernel is `!$acc parallel loop gang num_gangs(ncol) vector_length(1)`
(`module_ra_rrtmg_lw.F:12932`): one thread per column, a one-thread block per column, at most 1,024
columns per launch. On 108 SMs that is ~9.5 active threads per SM out of 2,048. LW is the part the
2.5 km verification found 10.5x slower than the CPU reference at night. The code's own comment
(line 12935) names the untaken fix: vectorise `rtrnmc` over its 140 mutually independent g-points.

**RTE+RRTMGP (Fortran/OpenACC, `rte/kernels/accel/`, `rrtmgp/kernels/accel/`, cloned at `d8f1e8c`).**
Every stage is a flat loop nest, and arrays are laid out `(ncol, nlay, ngpt)`, column fastest:

| stage | parallel over | sequential inside |
| --- | --- | --- |
| gas optics (`gas_optical_depths_major`) | (lay, col) | g-point |
| optical path + source (`lw_solver_noscat`) | (gpt, lay, col), `collapse(3)` | — |
| transport (`lw_transport_noscat_dn/up`) | (gpt, col), `collapse(2)` | layer |
| broadband sum (`sum_broadband_factor`) | (lev, col) | g-point, fixed order |

At 1,024 columns the transport alone becomes 143k threads instead of 1,024. What makes this worth
borrowing: column-fastest layout (our SW port's largest single win); no `routine vector` and no
automatic arrays in kernels, which avoids both our cc70 race and the device-heap descriptors that
sank the earlier SW g-point attempt; and a separate, deterministic g-point reduction. It also has a
single-precision build switch (`RTE_USE_SP`), which changes answers.

**RRTMGP.jl (CUDA, `ext/cuda/rte_longwave_noscat.jl`, cloned at `3f90155`).** One thread per column,
but in 256-thread blocks with **all columns in one launch**. For each g-point it computes optical
properties, source and transport in one pass and adds into the broadband flux inside the g loop
(`lw_noscat_gpt_col!`). No (nlay x ngpt) per-column intermediates exist, which is why there is no
column cap. A `TransposedStateCache` copies the state column-first before each solve "for coalesced
reads". It needs many columns, which we have (62k–250k per GPU), but it requires rewriting RRTMG's
16 band-specific `taumol` routines to produce one g-point at a time.

The closed LW mapping path (column -> lane) does not rule this out: it kept parallelism capped at the
column count. Spreading over g-points is a different mechanism.

**Plan, each step A/B-gated with the palindrome harness:**
1. Split the LW kernel into three launches (cldprmc+setcoef+taumol | rtrnmc | tail) with no change
   to the arithmetic. This gives the per-stage cost the single kernel hides today.
2. `rtrnmc` RRTMGP-style: transport over (col, g-point) with the layer loop sequential,
   `(ncol, nlay, ngpt)` work arrays allocated once, and an ordered reduction kernel.
3. `taumol`/`setcoef` over (col, lay) with the g-point loop sequential.
4. Apply the same pattern to SW `spcvmc`.
5. Later, optional: RRTMGP.jl-style per-g-point fusion; single precision only with a physics check.

No savings have been measured; step 1 comes first.

### 10.6 Can these changes stay bit identical?

| step | same arithmetic per value | same summation order | expected |
| --- | --- | --- | --- |
| 1–4 | yes | yes, if the reduction runs band -> g-point as `rtrnmc` does (lines 447–448) | exact under `-Mnofma -Kieee`; normal flags must be measured |
| 5 (fusion) | only if each band routine's expressions are copied exactly | can be kept | possible, highest risk |
| single precision | no | — | never identical |

Where identity can break:
1. **FMA contraction** changes when values cross a kernel boundary. `lw_seq` hit this: 60 of 292
   fields differed under normal flags, exact under `-Mnofma -Kieee`. The SW mapping, layout and batch
   changes were all identical under normal flags. The outcome can only be measured.
2. **No parallel reductions.** The g-point sum must be a sequential loop per (col, lev). No atomics,
   no `reduction` clause, no tree. Reduction trees broke identity in steps 16 (K11) and 17 (K6).

Gate per step (same bar as steps 16/17 and `lw_seq`): baseline and candidate must be literal-file
identical under `-Mnofma -Kieee`, then compared under normal flags with the palindrome harness.
Building `module_ra_rrtmg_lw.F` with `-Mnofma` on both sides would force exact identity under
normal flags, at the cost of a new baseline and some speed. That is a decision to make, not a default.

### 10.7 Revised order

1. Read job 7578814 (1 km step-time jump) before any 1 km rerun.
2. Install and commit S2; rebuild; verify the hash equals `d417be8d`; stage it to all nine arms.
3. Align SEG_HOURS/NSEG/restart_interval in the five multi-segment arms (10.4); copy the
   restart-name fix to the other eight arms.
4. Restart the 1 km 4xA100 chain from segment 0 on S2; run the six missing arms.
5. RRTMG LW step 1 (10.5).

---

## 11. Phase 17 closed — 2026-09-23

Branch `phase17_real_multi_resolution`, local commits `8bc389b3b` and `3fca62c46` (not pushed,
not merged into `gpu-porting`).

**Delivered**

| item | state |
| --- | --- |
| S2 (−7.256% mean step, bit identical) | source committed `8bc389b3b`; **not rebuilt, not staged** — every arm still runs `adf1584708903e9d` |
| arm configuration used by the production runs | committed `3fca62c46` |
| chain fix 1 (colon restart name), all nine arms | committed `3fca62c46` |
| chain fix 2 (6 h-aligned segments), five multi-segment arms | committed `3fca62c46` |
| 5 km 4xA100 7-day + verification | done (baseline binary) |
| 2.5 km 4xA100 7-day + verification | done (baseline binary) |
| candidate ledger, radiation/ordinary-step analysis, RRTMG plan | §2, §10 |

**Handed over, not done in phase 17**

1. 1 km 4xA100 7-day chain: job 7578854, 14 x 12 h segments on the baseline binary. When it
   finishes, verify it against `srahimi/GPUTesting/1km/em_real` (43 `wrfout` files).
2. Probe 7578814 (§10.3) RAN (logs in `diagnostics/phase17_1km_regime_20260923/`). The jump is
   **reproducible and deterministic**: cold start 1.47 -> 2.14 -> 2.28 s from step 4 (production segment 0: 2.31);
   restart 1.46 -> 30.8 s (radiation, step 9) -> 3.63 s (production segment 1: 3.64). **GPU memory is NOT full**:
   peak memory.used 29.8 GB of 40 GB per GPU at 1 km (cold) and 30.8 GB (restart), against 19.4 GB at 2.5 km, and
   the restart step was already at 3.63 s when GPU memory was ~18 GB. The "device is full" form of the
   oversubscription hypothesis is refuted. Summed host RSS: 46.2 GB (1 km cold), 42.6 GB (restart), 13.8 GB (2.5 km).
   Cause still unknown; next is an nsys trace of steps 1-12 (kernel times + UVM migrations) around the jump.
3. S2 rebuild: `refresh_sources.sh`, then `build_a100.pbs` with its `stage_bins.sh` call
   (line 121) disabled, then stage by hand, skipping `real_case_1km_derecho_4a100` while its
   chain runs. If the hash differs from `d417be8d`, run an identity pass against `bin_S2`.
4. Six arms have never run (5/2.5/1 km on 1 and 2 GPUs). The new segment lengths are estimates.
   1 km 1xA100 at 6 h segments may not fit the 12 h walltime: by 4x linear scaling from the 4-GPU
   restart segment's 3.64 s/step, a 6 h segment is 2,700 x 14.6 s = 10.9 h plus 72 radiation calls x ~67 s = 1.3 h, ~12.3 h; and 1M columns may not fit on one 40 GB A100.
5. Clean up `real_case_1km_derecho_4a100/runs/7day`: move aside `wrfout_d01_2020-07-15_14_00_00`,
   `_20_00_00` (garbage from failed segment 1) and, after 7578814 has run, the 14:00 restart and
   its link.
6. RRTMG LW rewrite (§10.5) — a separate performance track.
