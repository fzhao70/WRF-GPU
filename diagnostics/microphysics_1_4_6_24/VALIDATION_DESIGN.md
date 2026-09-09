# Microphysics 1/4/6/24 validation design

## 2026-08-13 status and acceptance correction

This section supersedes the older "current evidence", acceptance item 3, and
"known blockers" text below.  The older text is retained as the design record
that motivated the fixture and harness work.

Focused V100 validation is now complete for all four requested options:

- Kessler (`mp_physics=1`) shared-increment direct job 5565742 supersedes job
  5565350.  It passed the corrected `kts` and timestep-total `RAINNCV`
  contracts, exact normal and strict same-target baseline/candidate state plus
  `RAINNC`, a 32-call nonzero-accumulation oracle, deterministic GPU replay,
  production/strict SASS proof, and a complete 28-field/1,752-value
  host/device report.
- WSM5 (`4`) V2 job 5565452 passed exact pristine-versus-ported host source
  attribution, exact GPU repeat/chunk/group tests, all optional/radar/radius
  contracts, and field-aware host/device audits.
- WSM6 (`6`) V2 job 5565443 passed exact base-versus-fixed host attribution,
  exact same-target non-radius attribution, exact GPU repeats and chunking,
  optional/radar/nonunit-`kts` contracts, and all field-aware audits.
- WSM7 (`24`) V2 job 5565500 passed exact pristine-versus-ported host source
  attribution, exact host/GPU repeats and chunk invariants, hail/optional/radar
  coverage, and field-aware host/device audits.  The only prominent strict
  target difference was the documented effective-ice-radius endpoint choice;
  prognostic/state differences remained within their separately audited
  physical-unit limits.

The natural host fixtures are also closed: job 5565413 proves warm and cold
WSM5/WSM7 activation, and the WSM7 cold case naturally forms both `QHAIL` and
`HAILNC`, so no seeded hail-stress input is needed.  Existing WSM6 warm/cold
fixtures cover all WSM6 species and surface accumulators.

Blanket host/GPU bit identity is **not** a valid cross-target acceptance rule.
Even with FMA disabled, CPU and GPU transcendental evaluation and threshold
rounding can produce deterministic, physically tiny differences.  The full-WRF
policy is therefore:

1. Require exact source attribution on the host, exact GPU and host repeats,
   exact schema/nonnumeric/integer contracts, and exact correction-scope or
   same-target comparisons wherever an attribution control exists.
2. Compare every numeric variable at every history record for normal 4-rank
   and strict 1/2/4-rank strata.  First capture a separately labelled
   calibration, freeze its complete field/record maxima, then run an independent
   acceptance job against that frozen policy.  Calibration is never itself an
   acceptance result.
3. Require every output to pass `check_wsm_wrf.py`: exact scheme identity,
   natural zero-hydrometeor input, finite complete numeric state, physical
   thermodynamic/water bounds, final-record activation, and nondecreasing
   cumulative precipitation.  Because effective radii are Registry `r` fields
   and absent from default history output, the run harness must add
   `RE_CLOUD`, `RE_ICE`, and `RE_SNOW` through a pinned I/O-fields file and use
   `--require-radii`; the checker then enforces their source-level bounds and
   active cloud/ice/snow response rather than inferring that those kernels ran.
4. Report cross-rank host and GPU differences.  Require within-rank host/device
   acceptance and exact per-arm repeatability; require cross-rank identity only
   if the host control is itself decomposition-invariant.
5. Measure each scheme separately with same-node interleaved host/device arms.
   Do not aggregate the four schemes into one speedup.

Full-WRF builds, calibration/acceptance, and performance remain pending at this
point.  WSM6 also requires first-class `phys/physics_mmm` provenance before any
source commit; the current gitlink cannot represent its modified core.

## Current evidence and scope

- `mp_physics=1` (Kessler) and `6` (WSM6) are the only schemes in this set with project OpenACC
  ports. WSM5 (`4`) and WSM7 (`24`) are currently host implementations. A WSM5/WSM7 completion
  test is fixture discovery and integration evidence, not a GPU-port validation.
- Kessler's existing `run_moist_kessler2` naturally forms cloud and rain and reaches nonzero
  `RAINNC`. WSM6's existing cold sounding starts with every hydrometeor at zero and naturally forms
  `QCLOUD/QRAIN/QICE/QSNOW/QGRAUP`, with nonzero `RAINNC/SNOWNC/GRAUPELNC` after five steps.
- The existing WSM5 radiation smoke is warm-rain active but has `QICE=QSNOW=0`. There is no prior
  WSM7 fixture or result.

`host_activation_pilot.pbs` therefore regenerates scheme-specific `wrfinput_d01` files from the
warm and cold soundings and tests current WSM5/WSM7. It pins `ideal.exe.lw16`, `wrf.exe.lw16`, the
soundings, and the PBS-aware binder by SHA-256. It never modifies source or `phase0`.

The pilot has four classified rows: WSM5 warm (360 steps), WSM5 cold (120), WSM7 warm (360), and
WSM7 cold (720, with 120-step history frames). Each uses four MPI ranks and four distinct V100s in
one `WYOM0247` Casper allocation. A real execution, schema, physicality, or activation error marks
that row `FAIL`, continues the independent rows for fixture evidence, and leaves the job nonzero.
Only the WSM7-cold condition “all required mixed-phase fields active but `QHAIL` or `HAILNC` zero”
is classified `NEEDS_HAIL_STRESS` and leaves the overall pilot successful-but-incomplete.

Every run writes a never-reused `results_$PBS_JOBID` directory, freezes the executables, checker,
binder, namelist templates, soundings, and submitted script there, and hashes inputs and outputs.
The submitted script verifies its frozen copy against its runtime SHA, and verifies the frozen
checker against a fixed reviewed SHA. The LW16 executable hashes are authoritative; their source
commit is unknown, and the current checkout HEAD/status recorded at run time is context only.
It neither removes nor overwrites result/source/`phase0` files. Its sole removal path is `rm -f` of
an exact `mktemp` namelist partial, guarded to the new case directory and reached only if the awk
rewrite fails. There is no exit trap: interrupted or failed cases retain all partial evidence.

The WSM7 cold sounding is a strong natural-hail candidate: the analogous 720-step WSM6 host run
reaches graupel above WSM7's `6e-4` graupel-to-hail aggregation threshold. This is not proof. If
`QHAIL` or `HAILNC` stays zero, the pilot exits successfully only for the already-proven mixed path
and writes `NEEDS_HAIL_STRESS`; it never calls hail validated.

## Acceptance matrix after the ports exist

Use seven natural fixtures: Kessler warm; WSM5 warm and cold; WSM6 warm and cold; WSM7 warm and
cold. Add an eighth, explicitly labelled WSM7 hail-stress fixture only if the natural cold pilot
does not produce hail. The stress input must seed a compact interior, subfreezing region, conserve
water by subtracting the injected mass from `QVAPOR`, remain nonnegative, and be hashed. Its pass
condition includes both changed `QHAIL` and nonzero `HAILNC`; seeded nonzero state alone is not
activation.

For every fixture:

1. Generate `wrfinput_d01` once, hash it, and feed the identical file to every arm. Assert the
   namelist and NetCDF `MP_PHYSICS`, required variable presence, finite values in every numeric
   output, nonnegative/bounded water species, nonzero required hydrometeors, and the appropriate
   surface precipitation accumulators. A missing field or a skipped comparison is failure.
2. Build a same-source pair: `H` has only the selected microphysics scheme compiled from its host
   control; `G` has only that scheme ported. All other objects, flags, configuration, and link inputs
   must match. This isolates CPU-versus-GPU microphysics inside the same GPU WRF. A standalone CPU
   WRF is useful integration context but not the isolated port A/B.
3. Run normal `H/G` at four ranks for short-lead parity and physicality. Then build strict variants
   with host `-Mnofma` and device `-gpu=...,nofma`, and run `H/G` at 1, 2, and 4 ranks. Require exact
   equality of every numeric history field within each rank count. Report cross-decomposition
   differences; demand cross-rank identity only when the corresponding host controls are invariant.
4. Run the production `G` four-rank arm twice and a repeated `H` control. Repeats must be exactly
   identical. Run the existing broad normal regression gate separately; it cannot replace active
   per-scheme parity.
5. Prove the activation guards with negative controls: wrong `mp_physics`, absent required species,
   nonzero initial hydrometeors, NaN, nonphysical pressure, and a zeroed required accumulator must
   all produce nonzero checker exits. Separately prove the parity comparator with a one-value output
   mutation; the activation checker is intentionally not a reference-file comparator.

## Performance matrix

Use one proven active representative per scheme: Kessler warm, WSM5 cold, WSM6 cold, and WSM7
hail-active cold/stress. On one V100 node, use `gpu_bind_pbs.sh`, never activate conda in the WRF
launch shell, and interleave `H/G/G/H` twice. Discard allocation/warm-up calls. Report each scheme
separately: whole-step median and IQR, microphysics region/kernel time, launch count, and migration
or copy evidence. Only same-node `H` versus `G` is the port speedup; do not aggregate schemes and do
not substitute a full-CPU-node comparison.

Expected workload after fixtures exist: 14 normal parity arms, 42 strict rank-count arms, at least
21 repeat/control arms, and 32 same-node performance arms (`H/G/G/H` twice for four schemes), plus
builds and negative tests. At the historical 100-cubed cost this is roughly one half-day of V100
queue/runtime work; WSM7's 720-step natural-hail pilot is the largest uncertainty.

## Known blockers

- WSM5 and WSM7 still need actual ports and same-build host-control mechanisms.
- No strict/no-FMA WSM6 host/device pair exists. Historical WSM6 validation used tolerance after
  normal-codegen divergence; it does not satisfy the strict acceptance above.
- The existing `compare_nc.py` may skip absent variables, and `advfix_allfields.py` does not fail on
  missing variables, shape mismatches, integer variables, or NaNs. Neither is sufficient alone for
  this matrix.
- Historical binaries and outputs have hashes but incomplete source/configuration manifests. They
  remain supporting evidence, not a substitute for a fresh pinned build.
