Completed measurement: see [RESULTS.md](RESULTS.md). Stable casper24 result: 0.187751 s input map, 35.38% of a 0.530710 s G step, 0.326% input-map repeat spread. Both measurement jobs exited PBS 0; five submissions total. Full driver/sample profiling remains unavailable.

G wrapper input-map measurement, 2026-09-11.

Final build scope: an isolated relink of the retained W8 em_les G build, enabling existing wrapper timers in exactly NoahmpIOVarType.o and NoahmpWRFmainMod.o. Raw source bytes are unchanged. Both macro-off objects match W8 machine code. Every other archive member, including the original surface driver and all GPU physics/dispatch objects, is retained byte for byte in original order. No physics source, configuration, original fixture, or current main executable is modified.

The fixture and parser are unchanged copies of noahmp_n0b_reanchor. Each run changes only the executable hash in its own inputs.md5; the original host pin and an exact diff are retained. The strict detail parser is executed and its failure recorded: G has no DRIVER/COLUMN/CORE timers, and the outer SURFACE timer remains disabled. The same unmodified parser without strict expectations produces the available wrapper metrics, checked independently for one record per rank per step. No wider driver boundary is substituted for column-loop cost.

Three timed detail runs: 120 steps, first 3 discarded. Additional controls: original W8 G, relinked G with profiling disabled at runtime, and a separate NVCOMPILER_ACC_NOTIFY=1 trace. Input checksums before and after, nodes, allocation, unique GPU bindings, and output history hashes are retained and checked. Account WYOM0200, Casper V100 32GB, exclusive allocation; casper25 is discarded. Submission maximum is five; all attempts are recorded in submission_*.json and jobs/.

The completed macro-off wrapper objects from attempt 2 are reused. Attempts 1-3 stopped in build/preflight guards before WRF launch; evidence/*.md records each reason. Attempt 4 is 5903625.casper-pbs.

Current tropical-cyclone executables were copied before any build to ysu_build_tc_artifacts/pre_noahmp_g_input_map_20260911/. This isolated relink leaves main/wrf.exe and main/ideal.exe in place.
