# RRTMG overlap/RNG performance protocol

`perf_overlap_hp_matrix.pbs` measures the final normal production binary (P)
against the scientifically reachable reference (R).  The meaning of R is
deliberately different in the two RNG strata:

| Stratum | R implementation | P implementation | Estimand |
|---|---|---|---|
| `rrtmg_irng=0` | retained historical pre-step18 normal executable | final controlled normal production | final production minus pre-step18 (historical before/after; build/link layout not controlled) |
| `rrtmg_irng=1` | final-source normal host oracle | final normal production | final production minus final host oracle |

The historical `hp` filename is retained so existing submission notes keep
working; the emitted arm labels are now R and P.  At irng 0, the retained
executable preserves the real pre-step18 behavior: mode 2 already used its
tuned device path, while non-default modes 1, 3, 4, and 5 used their reachable
host fallback.

The irng-0 reference is a faithful historical before binary, but it came from
the earlier full-build workflow.  It is therefore not a selected-LW/SW-only
relink from the new controlled base.  Its elapsed-time delta includes any
uncontrolled build/link-layout effect and must be labelled that way; it is not
the clean code-only estimator used for irng=1.  The irng-1 host and production
arms, by contrast, are both produced from one controlled archive and differ
only in the selected RRTMG LW/SW implementations.

The pre-step18 build could not select `rrtmg_irng=1`, so it cannot be an
irng-1 baseline.  Conversely, substituting the final host oracle for the
reachable irng-0 pre-step18 executable would throw away the actual
before/after comparison.  Therefore the summarizer emits exactly two
reference-homogeneous group rows, `irng0_vs_pre18` and
`irng1_vs_host_oracle`; it never emits an all-RNG, all-scope, core, or idcor
aggregate that mixes those causal meanings.

Every configuration runs R/P/R/P on one four-V100 node through the
checksum-pinned `phase0/gpu_bind_pbs.sh`.  The full default scope contains all
14 validation configurations:

- ten `cldovrlp` x `rrtmg_irng` combinations at `idcor=0`;
- four supplementary mode-4/5, RNG-0/1 combinations at `idcor=1`.

The case is the established cloud-producing 100x100x100 `run_rad_cloud`
profile.  Each arm runs eight simulated minutes at a one-second time step and a
one-minute radiation interval.  Radiation records are selected only by the
known 60-step cadence (steps 1, 61, ..., 421), never by a runtime threshold.
Calls 1 and 2 are warm-up/cloud-spin-up calls; calls 3--8 are scored.  Thus
every configuration has 12 steady radiation observations per variant, slightly
more than the ten observations used in the accepted LW16/SW17 A/B runs.  A
two-record history file limits I/O while the final record must pass the existing
cloud/radiation activity audit for every one of the 56 arms.

The sizing evidence is the prior strict cloudy run: its two 12-minute WRF arms
took about 108--112 seconds of reported main-loop time each.  Scaling those
runs to eight minutes is about 69 minutes for 56 arms.  One ideal
initialization, activity scans, file
staging, and slower host `rrtmg_irng=1` paths add uncertainty, so the script
reserves three hours.  The default `all14` run is therefore affordable without
sacrificing same-node interleaving.

If the first observed host-MT timings invalidate that estimate, the supported
fallback is `PERF_SCOPE=core10` followed by `PERF_SCOPE=idcor4`.  Each job still
has complete R/P/R/P comparisons.  Report the jobs separately; never pool them
into a fabricated same-node all-14 effect.

## Identity and namelist contract

The irng-0 reference is fixed to
`diagnostics/sw17_validation/wrf.exe.normal_sw17_5564440`, SHA-256
`effb9842b1b804a1837c915b3fcaf2dcd0f2bb069d4a87a8a22304cc40fdd368`.
The harness also pins its manifest and checksum bundle, verifies their exact
records, and verifies that the executable does not contain the later
`rrtmg_irng` Registry key.  The retained manifest truthfully records committed
HEAD `a099ba8b871c3c688eb1669a91722dda1946de85` plus the exact uncommitted SW17
source hash later committed in `fa63eca`; it is not described as a clean
`fa63eca` build.

The old executable receives a legacy namelist containing `cldovrlp` and
`idcor` but no `rrtmg_irng` assignment.  The final host and production
executables receive a final-schema namelist containing exactly one assignment
for all three controls.  `namelist.output` must mirror the applicable schema.
Every raw wall row carries an exact implementation label, executable SHA-256,
and namelist SHA-256.  The summarizer fails closed unless the mapping is:

- irng-0 R: `pre18_irng0` and the hard-coded retained-executable hash;
- irng-1 R: `final_host_oracle_irng1` and the submitted build's host hash;
- every P: `final_production` and the submitted build's production hash.

Reference and production repeats must retain one namelist identity per arm.
For irng 0 their namelist hashes must differ because only the final schema has
the selector; for irng 1 the hashes must be identical.  The three executable
hashes must also be distinct.

Before submission, tell the user that the job contains guarded deletion of its
unique node-local `mktemp` tree and generated files in that tree.  It does not
delete or modify any shared file.  Then submit:

```bash
qsub -v OVERLAP_BUILD_TAG=<successful-build-job> \
  diagnostics/rrtmg_overlap_all/perf_overlap_hp_matrix.pbs
```

The retained build/job-tagged directory contains:

- the exact build manifest/checksum verification and binary identities;
- raw rank logs and one-second GPU-memory telemetry for every arm;
- `radiation.tsv` with every call and its cadence-selected steady marker;
- `ordinary.tsv` with all 472 non-radiation timing records per arm;
- run wall times, peak memory, namelist activation, wrfout/activity hashes, and
  the small activity JSON for every arm;
- `normal_repro.tsv`, which requires literal repeat determinism separately for
  R1=R2 and P1=P2.  Cross-arm file identity is not a timing criterion because
  the irng-0 arms differ in both source generation and namelist schema and
  normal host/device FMA placement may differ.  Strict no-FMA H/L/S/B
  validation remains the bit-identity acceptance test;
- `config_summary.tsv` with means, medians, MADs, paired-block effects,
  between-repeat floors, ordinary-step/main-loop totals, and memory;
- `group_summary.tsv` with only the two separate RNG/reference estimands.

The headline for each configuration is production minus that row's stated
reference over the 12 scored calls.  Negative is faster.  The two R/P block
effects must agree in sign and scale before interpreting a small change.  The
summary's `resolved_vs_repeat_floor` field only says whether the absolute
effect exceeds the larger R or P between-repeat difference; it is a
repeatability diagnostic, not a confidence interval.  Ordinary-step and
peak-memory results are reported alongside the radiation effect so migration
or whole-step regressions are not hidden.
