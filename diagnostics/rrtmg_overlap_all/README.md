# RRTMG overlap and RNG validation

This directory contains the private-tree build and validation harness for all
meaningful `cldovrlp`, `rrtmg_irng`, and `idcor` combinations in the standard
RRTMG LW/SW schemes (`BUILD_RRTMG_FAST=0`). It does not modify a physics source
and none of these scripts submits another job.

## Binary arms

The build produces two normal binaries and four strict binaries. Strict means
FMA contraction is disabled for both host and device compilation of the LW/SW
RRTMG module objects; common non-RRTMG code is identical across the four arms.

| Arm | LW overlap/RNG | SW overlap/RNG |
|---|---|---|
| H | host oracle | host oracle |
| L | production port | host oracle |
| S | host oracle | production port |
| B | production port | production port |

The host arms are selected at compile time with
`RRTMG_LW_OVERLAP_HOST_ORACLE` and `RRTMG_SW_OVERLAP_HOST_ORACLE`.  The builder
forces Registry regeneration, verifies that `rrtmg_irng` reached the generated
namelist code, compiles every touched source without Fortran `-w`, and checks
the frozen kernel/refused-loop contract.

The builder is frozen to the final source hashes and expected code-generation
counts; it aborts on any source, working-tree diff, flag, or kernel-count drift.

```bash
qsub diagnostics/rrtmg_overlap_all/build_overlap_binaries.pbs
qsub -v OVERLAP_BUILD_TAG=<build-job-number> \
  diagnostics/rrtmg_overlap_all/gate_normal_production.pbs
qsub -v OVERLAP_BUILD_TAG=<build-job-number> \
  diagnostics/rrtmg_overlap_all/run_strict_matrix.pbs
qsub diagnostics/rrtmg_overlap_all/idcor_alpha_micro.pbs
qsub -v OVERLAP_BUILD_TAG=<build-job-number> \
  diagnostics/rrtmg_overlap_all/perf_overlap_hp_matrix.pbs
```

## Fourteen-case matrix

Modes 1--3 do not consume `idcor`, so each is tested with both RNGs at
`idcor=0`.  Modes 4--5 are tested with both RNGs and both decorrelation-length
choices: `3*2 + 2*2*2 = 14` configurations.

Each configuration receives its own ideal-generated `wrfinput_d01`.  Every H,
L, S, and B run must report the requested values in `namelist.output`.  The
matrix requires 194 numeric variables at each of 13 records (2,522
field-records) to match exactly for H/L, H/S, and H/B, then performs literal
`cmp` checks for all six arm pairs.  NetCDF files live only in the guarded
node-local tree; persistent logs retain the checksums and comparison evidence.

Before each node-local configuration is reclaimed, `check_runtime_activity.py`
audits its H output.  It proves that fractional cloud and cloud water are
active, that instantaneous LW and SW fluxes are nonzero and varying, and that
both schemes have a nonzero all-sky/clear-sky cloud effect.  It then persists
exact LW and SW radiation fingerprints.  After all 14 cases, controlled RNG,
overlap-mode, and `idcor` contrast families must each change at least one LW
and one SW fingerprint.  Every controlled pair is reported as `SAME` or
`DIFFERENT`; no assertion is made that every pair must differ when two settings
happen to be physically equivalent for this atmosphere.

`idcor_alpha_micro.F90` separately compares the historical one-column host
formula with both batched LW and SW spellings bit for bit.  Its fixture uses
latitudes -90, 0, and 90 degrees, dates on both sides of the `juldat > 181`
branch, unequal layer spacing, and exact cloudy-to-clear transitions for the
mode-5 alpha reset.  `idcor_alpha_micro.pbs` compiles and runs this check in
normal and host-no-FMA modes.

The normal production gate independently requires the accepted default-path
six-case table to reproduce all 92 rows exactly with `cldovrlp=2`,
`rrtmg_irng=0`, and `idcor=0` active.

## Performance reference contract

The performance job uses R/P/R/P rather than the strict matrix's H/L/S/B arm
names.  For `rrtmg_irng=0`, R is the checksum-pinned pre-step18 SW17 executable
and P is the final normal production executable, so the result is a true
before/after measurement.  That old binary does not know the `rrtmg_irng`
Registry key and receives a legacy namelist with the key omitted.  For
`rrtmg_irng=1`, which was unreachable before step18, R is the final-source
normal host oracle and P is final production; both receive the same final
namelist.

Raw wall rows bind each arm to an implementation label, executable hash, and
namelist hash, and the summarizer rejects any mismatch.  It reports
`irng0_vs_pre18` and `irng1_vs_host_oracle` separately and emits no aggregate
that mixes their different comparators.  Normal timing runs require exact
repeat determinism within R and within P.  Cross-arm identity is not their
acceptance rule; strict no-FMA H/L/S/B validation supplies the bit-identity
acceptance result.  See `PERFORMANCE.md` for the complete pins and measurement
schema.

## Port boundary

For every supported overlap/RNG combination, the stochastic vertical walk and
direct stochastic-output realization run in GPU kernels. The standalone
OpenACC regions still use compiler-managed array mappings; this is not a claim
of persistent device residency. Pressure conversion, particle-size copies,
cloud-fraction clipping, KISS seed setup/advance and jump operators, the
immutable legacy-compatible MT prefix, and the modes-4/5 `alpha` table remain
on the host. The latter cannot be moved without changing bits: the V100 EXP
microtest found 312,040 differences in 1,000,000 values in both normal and
no-FMA builds. SW daylit-column compaction, WRF_CHEM/CMAQ branches, and the
separate FAST RRTMG modules are outside this port. The end-to-end matrix covers
the active four-rank V100 configuration; other decompositions, GPU models,
nesting, and FAST RRTMG are not claimed by that runtime evidence.
