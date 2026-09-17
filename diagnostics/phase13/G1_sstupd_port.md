# Phase 13A (second half) — sst_update GPU port, G1 ORACLE

**Date:** 2026-09-15. **Reference commit:** `039a7c8c0`.
**Accepted run:** job 5941649 (casper36), oracle v4.
**Superseded runs:** 5941642 (v1, invalid — see §5), 5941644 (v2), 5941648 (v3).
**Artifacts:** `oracle/` (`sstupd_oracle.F90` = v4, three `.bak` predecessors,
`sstupd_stub.F90`, `sstupd_pre/posth/postd.F90`, `g1_sstupd.pbs`, `g1_sstupd.log`,
plus `g1_sstupd_v1_noEMCORE.log`, `_v2.log`, `_v3.log`).

## 1. What changed

`phys/module_surface_driver.F:1719-1875`, the `IF (sst_update .EQ. 1)` tile loop, becomes two
kernels. The loop is point-local: every `(i,j)` reads and writes only its own `(i,j)` and its
own `(i,1:num_soil_layers,j)` soil column.

**This is not a directive-only change.** Two things forced real restructuring:

1. **`wrf_error_fatal` cannot be called from a device kernel.** The body had two call sites,
   both the same check with the same message (`ALBSI < -1.E6` under `SEAICE_ALBEDO_OPT==2`).
   They are hoisted into a `reduction(+:nbadalbsi)` pre-check kernel that replicates both
   guard chains exactly — including the lake-model zeroing of `xice` that precedes them,
   recomputed into a side-effect-free local `xice_eff` so the pre-check has no side effects and
   the main kernel still performs the real write. One scalar returns to the host, which aborts.
   The pre-check is skipped entirely unless `SEAICE_ALBEDO_OPT==2`.

   **Behaviour difference, stated not buried:** the original aborts at the FIRST offending
   point; this aborts if ANY point offends. Since the abort terminates the run with the same
   message either way, the observable outcome is identical.

2. **`EMISS` and `TSK_SAVE` are OPTIONAL** and are referenced mid-body, so the block cannot be
   split around them. The whole GPU path sits behind one host-side `PRESENT()` test with the
   original host loop kept verbatim as a fall-back — the sfclayrev shape. Every EM_CORE caller
   supplies both (`first_rk_step_part1.F:278,1077,1094`), so the GPU path is always taken.

## 2. Design

Three arms (PRE host / POSTH host / POSTD device) over one deterministic input set.
Because the abort stub does not actually stop the run, field values are only comparable where
no abort fires, so the oracle runs four configurations:

| config | `SEAICE_ALBEDO_OPT` | ALBSI | what is compared |
| --- | --- | --- | --- |
| 1 | 1 | valid | all 24 output fields, bitwise |
| 2 | 2 | valid | all 24 output fields, bitwise (drives the CASE(2) albedo arithmetic) |
| 3 | 2 | bad **only at site (a)-eligible points** | abort decision only |
| 4 | 2 | bad **only at site (b)-eligible points** | abort decision only |

Seven designed input regions with a printed census, so every branch is driven and the coverage
is measured rather than asserted:

    CENSUS regions (water/w2i/i2w/frac/lake/land/rot): 423 416 409 408 408 408 408

## 3. Result (v4, accepted)

    CODEGEN normal  host-arm failures: 0   device-arm failures: 1
                    albedo  POSTH n=0  |  POSTD n=99  max=5.9605E-08  ulp=1.00
    CODEGEN nofma   host-arm failures: 0   device-arm failures: 0
    ABORT DECISION  site(a) 760/1/1 agree    site(b) 380/1/1 agree

**G1-SSTUPD-EXACT: PASS in both codegens** — the ported source is bit-identical to the
pre-port source on the host, across all 24 fields.

**Device: a 1-ULP contraction envelope on `albedo` alone.** `5.9605E-08` is exactly 2^-24, one
float32 ULP at that magnitude, and the measured ULP-at-magnitude is 1.00. It vanishes under
`nofma`. The source is `ALBEDO = SEAICE_ALBEDO_DEFAULT*XICE + 0.08*(1.0-XICE)`, a textbook
`a*b + c*d` fuse that host and device resolve differently. A logic or indexing defect would not
disappear under `nofma`. Same precedent as Noah-MP `soilenergy` and the RRTMG staging port.

**So the honest claim for sst_update is host-exact with a 1-ULP device contraction envelope** —
weaker than the flat host-and-device exactness the C1 boundary routines earned, stronger than
the sst_skin device-libm envelope.

Mutants, all five caught:

    m1_no_lake_zero        14 fields differ on the host arm, up to 1520 elements
    m2_flip_w2i_test       14 fields, up to 1520 elements
    m3_drop_soil_write     tslb, 3040 elements
    m4_no_xicem_rotate     2 fields, 380 elements
    m5_precheck_misses_b   ABORT DECISION: DISAGREE on the site(b) config

## 4. `m5` is the one that matters

The hoisted pre-check is the **only genuinely new logic in this port** — everything else is
directives around unchanged arithmetic. `m5` disables site (b) inside it, and is the only test
that covers it. It took three oracle revisions before it could fail (§5).

## 5. Three invalid predecessor runs, recorded because each one passed for the wrong reason

**v1 (5941642) — the whole run was invalid.** The oracle sources are `.F90`, which nvfortran
preprocesses, but the build never passed `-DEM_CORE=1`. So `#if (EM_CORE==1)` evaluated false
and the oracle compiled the **`#else` lake-model branch** (`ht(i,j)>=lake_min_elev`) instead of
the `EM_CORE` branch (`lakemask(i,j).eq.1.`) that WRF actually builds. Three blocks in this
code flip with that macro. Mutant `m1` targeted a line inside the stripped branch, so it
mutated unreachable code and reported a catch of 1 that was pure baseline noise. Adding
`-DEM_CORE=1` moved `m1` from 1 to 30 host-arm failures.

**v2 (5941644) — could not classify its own finding.** It reported only `ndiff`, never a
magnitude, so the `albedo` difference could not be told apart from a real defect. Fixed by
measuring ULP at magnitude via `spacing()`.

**v3 (5941648) — two mutants proved nothing, hidden by a contaminated baseline.** With a
nonzero device-arm baseline (the `albedo` contraction), a mutant reporting `failures: 1` was
indistinguishable from the baseline alone. Splitting the counters into host-arm and device-arm
exposed that `m4` and `m5` both had **0 host-arm failures** — neither was being caught:

  * `m4` (drop the trailing `XICEM = XICE` rotation) was inert because in all six original
    regions either a transition branch had already assigned `XICEM = XICE` or the two were
    already equal. **Fix:** region 7 — `xland=1.0, xice≈0.3, xicem≈0.1`, where no transition
    branch fires and the rotation is the only statement that can change `XICEM`.
  * `m5` (make the pre-check miss site (b)) was inert because bad-`ALBSI` points were scattered
    by `mod(i+j,7)==0` across all regions, and site (a) caught the region-3/4 offenders on its
    own, so the decision stayed "abort" either way. **Fix:** configs 3 and 4, each confining
    bad `ALBSI` to points where only one site can fire.

**The pattern across all three: a check that reported PASS without the power to report
anything else.** The port itself was unchanged throughout; every defect was in the verification.

## 6. Known limits

- The oracle's verdict aggregator does not fold the abort-decision test into its final line, so
  `m5` prints `G1-SSTUPD-EXACT: PASS` above its own `DECISION: DISAGREE`. The catch is real and
  visible; the summary line is incomplete. The G4 audit therefore scores mutants on primary
  evidence (`POSTH n=` and `DECISION: DISAGREE`), never on that summary line.
- `wrf_error_fatal` is a non-aborting stub, so field values in configs 3-4 are not comparable
  and are not compared.
- Single-tile, single-rank. `num_tiles>1` and multi-rank behaviour belong to G3.
- The ported block's `PRESENT()` host fall-back path is not exercised: the oracle always calls
  the GPU path, because that is the path every EM_CORE caller takes.

## 7. Next

G2 (job 5941662), G3 + performance (job 5941666), G4 (`phase0/audit_phase13.py`).
