# G2 identical-output relink experiment

**NOT SUBMITTED; RELINK OUTCOME UNMEASURED.** These files author an experiment for a human to submit. Only syntax checks, input validation, trace-reader checks, and a binary-hash negative control have run. No WRF/Fortran compilation, link, WRF execution, PBS submission, qstat, or Git state change was performed.

The question is whether correcting R3's output argument to literal `-o wrf.exe` reproduces the H/G binaries already used by R5/G3, R6, and R7. A hash mismatch is an observation to present to the owner; this experiment neither adopts new binaries nor initiates downstream runs.

`r8/R8_AUDIT.md:130` and `r8/rrtmg_residency_result_reference.json:gates.G2` record the historical failure. `WRFROOT/UNIVERSAL_PORT_GATE.md:61` now contains the 2026-09-08 clarification: preparation requires `(compiles, ar, ranlib) = (0, 1, 1)` **per arm**; each link requires `(0, 0, 0)` and one command byte-identical to the supplied clean base, including its output argument. This experiment addresses that command defect; it does not revise R8 or close unrelated audit findings.

## Inputs and procedure

The implementation reuses `g2/run_g2_relink.py:185`'s immutable-archive copy, common `main/` layout, three-member substitution, direct link, and descendant `strace` method. `arms/build_arm.pbs`, `arms/make_arm_tree.py`, and `arms/README.md` describe the original full builds; they are read as evidence and are never executed by this experiment. No fresh source tree or compilation is needed.

The retained immutable input is `/glade/derecho/scratch/fzhao/tmp/rrtmg-g2-relink.oyk954qv/immutable_libwrflib.a`, mode `0444`, 265124458 bytes, SHA-256 `4de4f4ba287555cffb19422f321f7575914328dbf3e90eef190ca668d11270b7`. Source: `g2/G2_RESULTS.json:1540`. Its 745 member occurrences preserve both `track_driver.o` entries. The new run copies this archive, restores it separately for H and G, and replaces exactly:

- `module_ra_rrtmg_lw.o`
- `module_ra_rrtmg_sw.o`
- `module_radiation_driver.o`

R3 invoked `ar r` and `ranlib` only for G (`g2/run_g2_relink.py:200`). To satisfy the clarified per-arm preparation rule, this experiment also performs exactly one `ar r` and one `ranlib` for H, using the retained H objects. The dry run established their raw bytes equal H's immutable members. This is the required extension to the R3 preparation method. Archive membership/order must remain identical; every nonselected member stays byte-identical, H has zero changed member contents, and G has exactly three raw and `.text` changes. Archive-wide hash equality with the R3 prepared archive is recorded separately because index/header bytes are distinct from member contents.

Each arm links in its own `run.<job>.<suffix>/experiment/H` or `G` directory, with sibling `main/module_wrf_top.o`, its own `wrf.o` and archive, and the original absolute H paths for common external inputs. The output argument is always `wrf.exe`. H/G command strings, their recorded files, the observed successful `mpif90` argv, and the supplied base command are checked for exact equality. There is no output substitution or other normalization in these comparisons. `strace` wrappers have different evidence filenames; the wrapped link command is identical.

The canonical supplied command is `g2/G2_RESULTS.json:1347` (`base_link.command`), also represented by `g2/run_g2_relink.py:47`. The historical clean build's recorder-wrapped line is corroborating evidence at `/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/logs/compile.log:16482`. That log contains `time`, the recorder, an absolute compiler path, and make whitespace; it is not itself the supplied direct-link command. The program verifies the retained raw log line and its compiler arguments without using that wrapped text as the new command.

Exact supplied base command, one line:

```text
mpif90 -o wrf.exe -O2 -tp=skylake -acc=gpu -gpu=cuda12.9,cc70,lineinfo,mem:managed -Minfo=accel -Mfree -byteswapio wrf.o ../main/module_wrf_top.o libwrflib.a /glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/fftpack/fftpack5/libfftpack.a /glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/io_grib1/libio_grib1.a /glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/io_grib_share/libio_grib_share.a /glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/io_int/libwrfio_int.a -L/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/esmf_time_f90 -lesmf_time /glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/RSL_LITE/librsl_lite.a /glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/frame/module_internal_header_util.o /glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/frame/pack_utils.o -L/glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/external/io_netcdf -lwrfio_nf -L/glade/u/apps/casper/25.10/spack/opt/spack/netcdf/4.9.3/nvhpc/25.9/ajfv/lib -L/glade/u/apps/casper/25.10/spack/opt/spack/netcdf/4.9.3/nvhpc/25.9/ajfv/lib64 -lnetcdff -lnetcdf
```

`input_pins.json` pins 63 retained input files, libraries, and tool paths, including the authority and prior evidence. Its own SHA-256 is embedded in the Python program. Historical archive/object/binary pins are checked against R3/R8. Where no historical tool/library digest exists, the manifest explicitly labels the digest as captured now; same paths do not establish historical tool bytes. All explicit link inputs, all candidate libraries present in the explicit `-L` directories, selected objects, binaries, recorded log/traces, and direct tools are checked. This does not claim to enumerate every implicit compiler-runtime or operating-system library. Input content and mutation-sensitive metadata are rechecked after the job. No compiler or other external tool is executed by `--dry-run`.

The ELF64 and GNU/BSD archive readers follow R3's standard-library reader method, preserving duplicate member occurrences and rejecting malformed data. Both preparation commands and each link get separate full stdout/stderr logs and descendant exec traces. Counts include failed exec attempts. Unparsed/truncated/incomplete traces and unexpanded response files refuse a measurement; a missing trace cannot become a zero count. A compiler source invocation or front-end compilation is counted, while the retained `nvlink`, assembler, and fatbinary link helpers are not source compilations. Archive contents/order and `.o`/`.mod` stamps are checked across each link; selected external objects are covered by the before/after input checks.

## Binary interlock and three possible outcomes

| Reference | SHA-256 |
| --- | --- |
| `arms/binaries/wrf.exe.H` | `92b401f5d6d42a432a7118f47fc55040c525ddf5e97f3ff336a250c2ab327373` |
| `arms/binaries/wrf.exe.G` | `673cd431df64511db92e5065259c5949e00c3f1828f751e5062b6ee1ab0c8b17` |
| `arms/binaries/ideal.exe` | `c4d56a4a77b14f7c3c6b1919a6e2b636615622c5bd6e589210b6cad0b833ae41` |

`ideal.exe` is the shared H initializer required by `g2/G2_SUPERVISOR_VERIFICATION.md:72`. It is copied into the new experiment and rehashed, including `.text`; **it is not relinked or executed**. H/G comparisons are each against their own validated reference, not against one another. Both relinks run even if the first whole-file comparison mismatches.

These outcomes apply only when all controlled-build checks pass:

1. **Whole-file MATCH for H, G, and ideal:** `WHOLE_FILE_MATCH_G2_CLOSES_FREE`; the command defect closes at zero downstream cost, and existing R5/G3, R6, and R7 hash interlocks remain valid. Unrelated R8 findings remain as recorded.
2. **H/G `.text` MATCH but at least one whole-file MISMATCH:** `TEXT_ONLY_MATCH_OWNER_DECISION`; these are new binary identities, so automatic carry of R5/G3, R6, and R7 is not licensed. The gate's nvfortran module-consistency warning explains why object metadata may differ, but does not establish the cause of this binary difference. Executable `.text` equality does not cover all data or embedded GPU code. The owner must decide whether to investigate/accept a documented disposition or authorize the re-validation cascade; this is not a plain failure or a free closure.
3. **Any H/G `.text` MISMATCH:** `TEXT_MISMATCH_REVALIDATION_REQUIRED_IF_ADOPTED`; adopting the new binaries requires full R5/G3, R6, and R7 re-validation, approximately six hours per the project estimate. Submission/adoption is the owner's decision, and the experiment performs neither.

A tool failure, changed input, count discrepancy, malformed trace, or command mismatch instead yields `INVALID_EXPERIMENT` with exit 1; it is not evidence for any of the three binary outcomes. Exit 0 means a valid measurement was completed, including a valid mismatch observation. Read the outcome literal, not just the job exit code.

## Human submission and walltime

From the packet directory, a human may submit exactly:

```bash
cd /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge
qsub g2_relink/relink_identical_o.pbs
```

Both entry points refuse execution without `PBS_JOBID`; Python `--dry-run` is the explicit exception. The PBS wrapper loads `ncarenv/25.10 nvhpc/25.9 openmpi/5.0.8 netcdf/4.9.3` before creating the run directory and private mode-0700 `TMPDIR`. The runner checks that the temporary directory is inside the run. `r7/run_r7.pbs:16` documents the module's shared-TMPDIR reset and job 5848761's refusal; R8 distinguishes the submitter-attributed 12-second duration from independently retained refusal evidence (`r8/R8_AUDIT.md:349`).

Requested walltime is **00:10:00**, with 8 CPUs, 16 GB host memory, and one V100 32 GB GPU, retaining the original arm-build architecture and module family. The R3 record starts at `2026-09-07T21:35:25.862879+00:00` (`g2/G2_RESULTS.json:3`) and finishes at `2026-09-07T21:35:38.239998+00:00` (`:12252`): 12.377119 seconds for its complete controlled-relink harness. Ten minutes allows substantial headroom for shared-filesystem hashing/copying, the additional H preparation, and tracing two serial links. This is a historical basis for an allocation request, not a measurement or guarantee of the new job's runtime; the six-hour model campaign is outside this job.

All new job output stays under `g2_relink/`: PBS stdout is directed there, and a fresh `run.<job>.<suffix>/` contains private temporary/cache paths, module list, and `experiment/`. The latter retains script/manifest copies, both archives and binaries, a shared `ideal.exe`, byte-identical `base.command.txt`, `H/link.command.txt`, `G/link.command.txt`, process logs/traces and parsed records, `report.json`, and `terminal.txt`. Existing experiment directories are refused. There is no write target under `arms/binaries/`, no source replacement, and no cleanup/deletion of retained evidence.

One terminal line starts `G2_RELINK_TERMINAL` and includes `outcome`, `protocol`, `command_byte_identity`, H/G preparation and link counts for each of `compiles`, `ar`, and `ranlib`, plus `H_whole`, `H_text`, `G_whole`, `G_text`, `ideal_whole`, and `ideal_text`. Incomplete phases remain `UNMEASURED`. The dry-run line instead starts `G2_RELINK_DRY_RUN` and explicitly reports `relink_outcome=UNMEASURED`.

## Acceptance run, 2026-09-08

Commands run from the packet directory:

```bash
bash -n g2_relink/relink_identical_o.pbs; echo "pbs_syntax_exit=$?"
python3 -m py_compile g2_relink/relink_identical_o.py; echo "py_compile_exit=$?"
python3 g2_relink/relink_identical_o.py --dry-run > /dev/null; echo "dryrun_exit=$?"
grep -n "TMPDIR" g2_relink/relink_identical_o.pbs; echo "tmpdir_exit=$?"
```

Verbatim output, also retained in `acceptance_output.txt`:

```text
pbs_syntax_exit=0
py_compile_exit=0
dryrun_exit=0
17:# Create TMPDIR AFTER modules: ncarenv/25.10 resets it to the shared scratch path.
20:export TMPDIR=$(mktemp -d "$RELINK_RUN/tmp.XXXXXX")
tmpdir_exit=0
```

To see the exact commands without running any tool, omit `> /dev/null`. `--run-dir g2_relink/<fresh-name>` optionally selects concrete preview paths; the default `DRY_RUN_NOT_CREATED` path is printed and not created. The PBS wrapper selects its own fresh path and prints actual runtime commands. `dryrun_attempt1.txt` retains the initial successful command preview. `logic_checks.txt` records seven in-memory trace-reader checks: preparation counts, compile detection, unfinished/resumed joining, failed-attempt counting, truncated argv, incomplete exec, and response-file refusal. These are parser checks, not process-count measurements of a new relink. `guard_checks.txt` records both entry points refusing with exit 1 when invoked with `PBS_JOBID` removed, before module loads or filesystem writes.

## Hash-gate negative control

A new file `g2_relink/negative_control.wrf.exe.H` was created by copying the pinned H binary, then appending the literal bytes `G2_RELINK_HASH_GATE_NEGATIVE_CONTROL\n` (37 bytes). It is 81652533 bytes and has SHA-256 `8b53936744084e49e7a58b7bfea044195f386ef170ad5d9708c2cada777ccdf0`. The original `arms/binaries/` files were read only. Appending leaves ELF `.text` untouched but must still fail the whole-file input interlock.

The documented flags `--reference-h`, `--reference-g`, and `--reference-ideal` accept alternate reference paths **only with `--dry-run`**, keeping the expected hashes fixed. The demonstration was:

```bash
python3 g2_relink/relink_identical_o.py --dry-run --reference-h g2_relink/negative_control.wrf.exe.H
echo "negative_control_exit=$?"
```

Verbatim output, also retained in `negative_control_output.txt`:

```text
G2_RELINK_REFUSED: HASH_MISMATCH path=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/g2_relink/negative_control.wrf.exe.H expected=92b401f5d6d42a432a7118f47fc55040c525ddf5e97f3ff336a250c2ab327373 actual=8b53936744084e49e7a58b7bfea044195f386ef170ad5d9708c2cada777ccdf0
negative_control_exit=1
```

No factual contradiction in the prompt was found in the checked evidence. The zero original-output-directory occurrence claim was corroborated by exact byte-string searches in both pinned arm binaries (0 each); this does not predict whether the corrected relinks will reproduce the hashes. The distinction that R3 prepared only G, whereas this task requires preparation for both arms, is handled explicitly above. **Nothing in these local checks establishes a corrected-relink outcome.**
