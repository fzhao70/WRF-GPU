The six requested files are in `src/`. `./check_prof.sh` completed successfully on
2026-09-23 with NVHPC 25.9. Its full output, source diffs, exact compile commands,
per-file compiler output, changed-line counts, and symbol/library evidence are in
`compile_check/run.kBnnplKT/`.

Source generation and scope
---------------------------

`python3 scripts/generate_prof_sources.py` copies `orig/` into a fresh directory under
`generation/`, runs the copied phase-14 `apply_instrumentation.py`, then runs the
copied `fix_physics_block.py`. It applies the exact configure.wrf insertion from
`build_gpu15.pbs` and copies the six resulting files to `src/`. Existing generated
sources are copied into the new generation directory before being refreshed. Nothing
is deleted, renamed, or moved. `orig/` still matches the original SHA-256 hashes.

Both explicitly requested historical scripts were run, including their four extra
halo/physics timer calls and the outer physics timer rename. These exceed a literal
reading of requirement (1)'s list of changes; they were retained to reproduce the
requested scripts and are counted separately below and in the verifier. No model,
OpenACC, communication, preprocessing, comment, or whitespace statements changed.
The verifier authorizes these specific historical edits at their exact boundaries;
it rejects any other added, removed, or changed line.

The only adaptation to `scripts/apply_instrumentation.py` is its profiler input path:
`../src/module_wrf_prof.F` becomes `../reference/module_wrf_prof.F`. This keeps `src/`
limited to the six requested files. All source anchors matched. The copy of
`fix_physics_block.py` is byte-for-byte identical to phase 14. The generation script
copies the base tree's `compile` file into its staging tree solely to satisfy the
historical script's tree-presence check; it never executes that file.

`frame/module_wrf_prof.F` is an unchanged, 282-line copy of the phase-16 module:

```
6a85a3c797cc5611bc4da5fed2698c4644d8a478470acf98d0cf5083f7950fda
```

Historical sequence: phase 14 installed the profiler as the first object in frame's
MODULES list, rewrote the BENCH calls, and added step begin/report and timer repairs;
the phase-14 build used `./compile -j 1 em_real`. Phase 15 inherited that
instrumentation, replaced the profiler module with the NVTX version, inserted
`LIB_LOCAL       =    -lnvhpcwrapnvtx` immediately before LIB, then compiled and
checked executable/library symbols. This variant uses the later phase-16 module
with the same source installation and LIB_LOCAL insertion. The current tree builds
the framework before dyn_em; the frame MODULES ordering matches phase 14 exactly.

Changed-line counts
-------------------

Each rewrite removes one original BENCH line and adds one CALL line. A rename in
the physics-start column is separate from same-name start rewrites.

| File under src/ | USE added | Same-name START rewrites | END rewrites | Step calls added | Historical edits | Total removed/added |
| --- | ---: | ---: | ---: | ---: | --- | ---: |
| dyn_em/solve_em.F | 1 | 33 | 33 | 2 | 1 outer START renamed; 1 STOP added | 67 / 71 |
| dyn_em/module_first_rk_step_part1.F | 1 | 8 | 9 | 0 | 2 STARTs and 1 STOP added | 17 / 21 |
| dyn_em/module_first_rk_step_part2.F | 1 | 11 | 11 | 0 | none | 22 / 23 |
| frame/Makefile | — | — | — | — | MODULES head puts module_wrf_prof.o first | 1 / 2 |
| configure.wrf | — | — | — | — | exact LIB_LOCAL insertion | 0 / 1 |
| frame/module_wrf_prof.F | — | — | — | — | new file; zero changes versus phase 16 | 0 / 282 |

The two solve_em step calls are `wrfprof_step_begin()` immediately after
`bench_solve_em_init.h` and `wrfprof_report(grid%itimestep)` immediately before
`bench_solve_em_end.h`.

The historical repairs are exactly:

* Rename the outer `calc_p_rho_tim` start to `physics_block_tim`, and insert its
  stop immediately before `END IF rk_step_is_one`. The later, paired
  `calc_p_rho_tim` interval retains its name.
* Bracket the `HALO_EM_PHYS_A.inc` preprocessor block with `halo_phys_a_tim`
  start/stop, then add `phy_prep_tim` start to match its existing BENCH_END.

Compilation and linkage evidence
--------------------------------

The verifier loads exactly:

```
module --force purge
module load ncarenv/25.10 nvhpc/25.9 openmpi/5.0.9 netcdf/4.9.3
```

It replays each production sed, cpp, standard.exe, second cpp, and mpif90 command,
retaining intermediates under `compile_check/`. The profiler uses solve_em's
production flags. Compiler commands start with
`mpif90 -module ./compile_check -I./compile_check`; all WRF include paths are
redirected to the read-only phase-18 base tree, including main/ and dyn_em/.
The production NetCDF include path stays pointed at the loaded NetCDF installation.
The original optimization, ABI, OpenACC, CUDA 12.9, cc80, managed-memory, and zen3
flags are preserved. The local part1/part2 modules are built before solve_em.
TMPDIR/TMP/TEMP are set inside the local verification directory after module loading,
because ncarenv resets TMPDIR. No production cleanup commands are executed.

| Source | Compiler exit | NVFORTRAN-S-/F- lines | Elapsed |
| --- | ---: | ---: | ---: |
| frame/module_wrf_prof.F | 0 | 0 | 0.3 s |
| dyn_em/module_first_rk_step_part1.F | 0 | 0 | 25.1 s |
| dyn_em/module_first_rk_step_part2.F | 0 | 0 | 5.6 s |
| dyn_em/solve_em.F | 0 | 0 | 19.4 s |

No required base-tree .mod file was missing. This verifies the four objects and
wrapper symbol availability; it does not build or run a complete wrf.exe.

`nm -u compile_check/module_wrf_prof.o` filtered for NVTX:

```
                 U __nvhpc_nvtxRangeEnd
                 U __nvhpc_nvtxRangePop
                 U nvtxrangepush_
                 U nvtxrangestart_
```

`ls` of the loaded compiler's equivalent `compilers/lib/libnvhpcwrapnvtx*`:

```
/glade/u/apps/casper/24.12/spack/opt/spack/nvhpc/25.9/gcc/12.4.0/luur/Linux_x86_64/25.9/compilers/lib/libnvhpcwrapnvtx.a
/glade/u/apps/casper/24.12/spack/opt/spack/nvhpc/25.9/gcc/12.4.0/luur/Linux_x86_64/25.9/compilers/lib/libnvhpcwrapnvtx.so
```

The verifier also checked that the shared wrapper exports all four undefined
symbols above. No profiler-module source changes were needed to compile.

Runtime profiler variables
--------------------------

These are the exact four environment variables read by the profiler. They are
read once, on its first call. No compile-time profiling define is required.

| Variable | Effect |
| --- | --- |
| `WRF_PROF=1` | Enables host wall timers and per-step section reports on unit 0 (the rank's rsl.error file), including SOLVE_EM_TOTAL and the one-time WRFPROF_CONFIG record. |
| `WRF_NVTX=1` | Enables named section NVTX start/end ranges and one `solve_em_step` range per solve_em call. Text reports still require WRF_PROF. Internal clocks/accumulators also run in NVTX-only mode, as in the unchanged phase-16 module. |
| `WRF_PROF_SYNC=1` | When WRF_PROF or WRF_NVTX is enabled, waits on every queue of the current OpenACC device before interval clock reads. It serializes asynchronous work for attribution and changes timing. By itself it performs no waits. |
| `WRF_NVTX_CAPTURE=a:b` | With WRF_NVTX enabled and valid positive integers `a <= b`, pushes `wrf_capture` at solve_em call a and pops it at the report for call b, inclusive. Counts calls since profiler initialization, across domains in that process; it does not use grid%itimestep and is not a restart timestep selector. By itself it does not enable NVTX. |

The three boolean gates test whether the successfully read, nonempty value starts
with character `1` (the module uses a 32-character buffer). Unset/empty/other values
leave them off. Capture defaults to disabled.

With WRF_PROF and WRF_NVTX off, every inserted profiler call performs one-time
environment initialization on the first call, then only the initialization and
enablement logical guards plus normal call/return overhead. It returns before
clock reads, name lookup, counters, output, NVTX calls, and device waits. Thus the
requested all-unset run has no profiling or synchronization side effects after
initialization; claiming literally zero initialization work would be inaccurate.
