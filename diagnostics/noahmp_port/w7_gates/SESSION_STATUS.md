FAILED: G2 raw common .text check differs in set_timekeeping.o; G3: new G3 differences exceed the carried G1 device envelope: chleafxy, chucxy, edirxy, evgxy, forcplsm, forcqlsm, forctlsm, forcwlsm, forczlsm, lai, qsnfroxy, xsaixy, znt

All authorized W7 builds, model runs, dispatch probes and comparisons have finished. This is a completed verification task with retained failed checks, not a pending job.

W5B: PASS on the existing GPU build; no GPU recompilation. Baseline build: 5832083/casper36, PASS. G2: 5832107/casper25; both link disciplines PASS, extra raw set_timekeeping.o .text comparison FAILED. All 96 primary model runs completed; all exact null/fallback/pure-water/pure-seaice controls pass in 1x2 and 2x2. Thirteen mapped absolute and ten relative G3 excess fields are retained.

Primary evidence and complete nodes/exits: W7_RESULTS.md, G2_RESULTS.md, G3_RESULTS.md, pbs_records_final.txt, pbs_jobs.json. The original experiment definitions and original W5/G comparison artifacts remain intact. The exact G2 executable was rerun after its file hash differed from W5; all 32 repeated model output files match W5 byte-for-byte, and its own 16-case read-only probe reproduces normal output exactly.

Resolved preparation failures: 5832067 and 5832073 on casper36, no compilation (internal backup links and named source-snapshot product omissions). Resolved debugger harness failures: 5832087 on casper08 and 5832089 on casper28; plain GDB command probes replaced unsupported command/Python forms. Those failed logs are retained.

All writes are in noahmp_port or authorized scratch. No files were deleted, renamed or moved by W7 diagnostic commands. The WRF build itself ran its original intermediate-file recipes in fresh scratch. Final input integrity PASS: 1660 unique files hashed, including 397 protected-file observations, with no failures.
