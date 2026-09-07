FAILED: G2 raw common .text check differs in set_timekeeping.o; G3: new G3 differences exceed the carried G1 device envelope: chleafxy, chucxy, edirxy, evgxy, forcplsm, forcqlsm, forctlsm, forcwlsm, forczlsm, lai, qsnfroxy, xsaixy, znt

W5B is **PASS** on the existing build. The named generated exclusions are `phys/module_mp_wsm6.f90` and `phys/module_surface_driver.f90`, each asserted against its unchanged tracked `.F` input and recorded preprocessing chain. The counter now pins 867 accelerator-generation messages (including implicit routines), 157 within Noah-MP, and three Noah-MP parallel loop launch sites. See [W5B_GATE_CLOSE.md](../w5_build/W5B_GATE_CLOSE.md).

G2 is **FAILED**. Its literal checks and `.text` comparison are in [G2_RESULTS.md](G2_RESULTS.md). G3 exact controls, measured exercise, fallback and mask comparisons, and every new G1 excess are in [G3_RESULTS.md](G3_RESULTS.md). The active-device history has 78 differing variables across the diagnostic matrix. No tolerance was introduced.

PBS records: [pbs_records_final.txt](pbs_records_final.txt). Node identity is read from the retained PBS record:

| Job | Purpose | Node | PBS exit |
| --- | --- | --- | --- |
| 5831530 | Existing W5 build | casper25 | 1 |
| 5832083 | Pre-install baseline build | casper36 | 0 |
| 5832107 | G2 controlled relinks | casper25 | 1 |
| 5832084 | G original model matrix | casper28 | 0 |
| 5832090 | Read-only dispatch probes | casper28 | 0 |
| 5832111 | Read-only dispatch probes | casper28 | 0 |
| 5832117 | G diagnostic history matrix | casper28 | 0 |
| 5832108 | P and P0 original model matrices | casper28 | 0 |
| 5832119 | P and P0 diagnostic history matrices | casper08 | 0 |
| 5832112 | Original all-field comparisons | crhtc70 | 0 |
| 5832120 | Expanded all-field comparisons / history observation | crhtc70 | 0 |
| 5832121 | W5 G history observation | crhtc66 | 0 |
| 5832179 | Exact G2 G original and diagnostic matrices | casper30 | 0 |
| 5832180 | Exact G2 G all-field comparisons | crhtc71 | 0 |
| 5832182 | Exact G2 G read-only dispatch probes | casper30 | 0 |

The two failed preparation jobs and initial debugger failures are preserved in the PBS record and SESSION_STATUS.md. W5's old PBS exit 1 is the original false source gate, closed by the new evidence without a rebuild.

Final input integrity is **PASS**: 1660 unique files hashed; 397 protected files unchanged; failures=`[]`. The protected-file observation began during this W7 session. Fixture originals, frozen experiment definitions, stage inputs, runtime initial files, dispatch logs, immutable archive and output binaries were rechecked. See [final_input_verification.json](final_input_verification.json).

Unverified:

- The initiating operation and mechanism for any newly enlarged G3 field differences; no new matched WRF perturbation control was run.
- The seven G1 arrays not exposed through the WRF output wrapper: acc_glaflwxy, albsfcdifxy, albsfcdirxy, albsnowdifxy, albsnowdirxy, radswdirfrac, radswvisfrac.
- A capable device tile containing sea ice: the current predicate rejects such tiles. Mixed 2x2 verifies capable land/water packing alongside host sea-ice tiles.
- Changing masks, list rebuilds, changing IO owners/allocations, multiple domains/tiles per rank, and non-clean status replay; these fixtures are static and replay counts are zero.
- Noah-MP internal state at every intermediate step beyond the two retained history records, rare branches and positive capability controls outside this fixture matrix.
- Resolution of W6D's four precipitation-heat excesses, longer-horizon behavior and a unique initiating operation for the canopy iteration differences.
- W8 timing and performance. The historical W5 build and W7 G2 relinks used casper25; node identities are recorded and no timing comparison is claimed.

Report cross-check: **PASS**. The link literals were re-derived from raw process traces, archive-order records and commands; GNU objcopy independently confirmed the four relevant `.text` sections. This verifies the retained FAILED verdict, without waiving a failed check. See [report_verification.json](report_verification.json). Baseline build/source/archive gate records are also copied under [baseline_evidence](baseline_evidence/).
