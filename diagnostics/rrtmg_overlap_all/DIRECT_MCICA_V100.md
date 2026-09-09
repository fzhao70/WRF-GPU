# Direct McICA NVFORTRAN/V100 validation

Job `5565043.casper-pbs` completed successfully on 2026-08-13.  It compiled
the exact McICA module closure extracted from the final frozen radiation
sources twice: strict no-FMA production and strict no-FMA retained host
oracle.  This is focused generator validation; it supplements rather than
replaces the end-to-end WRF H/L/S/B matrix and performance jobs.

## Frozen inputs

```text
3be41414e85f6dc560a1355170d0985852c3a603f708e2179da4de763b050f24  phys/module_ra_rrtmg_lw.F
dbd73e7adeed5fd392fe3cc0ae4c75ad0f17a3a95cfedac8b81fa3f2ce49a7e1  phys/module_ra_rrtmg_sw.F
36f94da53c3feaa122f9f92fd6f95f11c4fe06659567bbbc424b0c1a4c822094  extract_direct_mcica.py
7cd925cc728cdc63276a633b6b1c77714b56583c1d8a9671a81e105261ba9a29  direct_mcica_validate.F90
b23a54f0202d9f0832401a5e04e3affc842a75c11b4f8fff208632a7c7765d95  direct_mcica_v100.pbs
8121446ead2ee402cd4623c95ca930ccf17c9d336812706f8c90193edf49d656  extracted direct_mcica_core.F90
```

The job ran on `casper08`, GPU `Tesla V100-SXM2-32GB`, with NVFORTRAN 25.9.
PBS reported exit status zero and 35 seconds wall time.  Compilation used
`-Mnofma` and device `nofma`, did not use Fortran `-w`, and reported no fatal
diagnostics or refused guarded loops.

## Coverage and result

The first 14 tests are the complete meaningful
`(cldovrlp,rrtmg_irng,idcor)` matrix: modes 1--3 with both RNGs and inactive
`idcor=0`, plus modes 4--5 with both RNGs and both `idcor` values.  Thirteen
additional tests vary `ncol` from 1 to 257, `nlay` from 4 to 73, exercise KISS
and MT cache-key A/B/A switching (including the specialized mode-2 cache), and
run two irregular decomposition-like column groupings.

Both generator routines reported zero host-oracle kernels and two production
kernels.  Runtime notification recorded 363 launches of
`generate_stochastic_clouds` and 363 launches of
`generate_stochastic_clouds_sw` on the V100.

All comparisons were literal byte comparisons:

```text
host production exact:                  162 / 162
host full vs irregular grouping:        108 / 108
production full vs irregular grouping:  108 / 108
total:                                  378 / 378
```

Thus all 27 tests and 54 LW/SW scheme records were bit-identical between the
production device implementation and the retained host oracle, and every
full result was invariant under both tested column groupings.

## Retained evidence

Evidence is under `direct_mcica_job5565043/`.  Principal final hashes are:

```text
29a96ffdd71564fb554154b133da2df8e13f068509484d3d298d2cc82b76f949  manifest
edbaa34c261870ef56c61e3dd0047c670c700b93e2c9ca5fdbde22420f99b203  comparisons.tsv
7f1af6b4896621cd403a5fce980e96abb1d925515c31ab32f792bfa4aad0385b  codegen.tsv
05387372938206f47889f08ef63da877635eb3f7f06d962d961db63c5fa8917e  prod_run.log
dabaf008c86292475810e71da50905abc13e7f42b660fd881fa09f656e0c6fe4  host_run.log
c0cb5115be616ad10a48c7d28348773029014019ef91e394320fa056389338e6  final closed job.log
2d4c0cb12477f6c38e73e8c00753db2df2e3432079d95f1a8ac291feac8c25ea  PBS output
```

`retained.sha256` verifies every stable retained artifact.  Its one expected
failure after job completion is `job.log`: it captured that file before the
final manifest/PASS lines finished flowing through `tee` (`4e275c...`), while
the independently recomputed closed-log hash is `c0cb5115...` above.  The PBS
output differs from `job.log` only by the 107-byte module-purge notice emitted
before logging was redirected.

The already-notified EXIT trap removed only the guarded job-private directory
`/glade/derecho/scratch/fzhao/tmp/rrtmg_direct_mcica.5565043.XW1Sjk`; raw
binary streams and temporary executables were intentionally not retained.
