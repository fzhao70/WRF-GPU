P1b acceptance: PASS (A1–A6).

Review/install outputs: [src_out/bl_ysu.F90](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/src_out/bl_ysu.F90) and [src_out/module_bl_ysu.F](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/src_out/module_bl_ysu.F). The three src_in files and both frozen reference sources retain their original SHA-256 checksums. No live WRF sources were modified. The P1a workspace module was used unchanged; compile it before bl_ysu, then module_bl_ysu.

All 58 PUBLIC pooled arrays are used, with the slot last. These are 57 column locals plus scalar-solver aul. Original declarations are retained with `!POOLED (phase13 P1b)` markers:

`ws_thx` `ws_thvx` `ws_thlix` `ws_del` `ws_dza` `ws_dzq` `ws_xkzom` `ws_xkzoh` `ws_za` `ws_xkzh` `ws_xkzm` `ws_xkzq` `ws_f1` `ws_f2` `ws_r1` `ws_r2` `ws_ad` `ws_au` `ws_cu` `ws_al` `ws_zfac` `ws_rhox2` `ws_hgamt2` `ws_ad1` `ws_adv` `ws_wscalek` `ws_wscalek2` `ws_xkzml` `ws_xkzhl` `ws_zfacent` `ws_entfac` `ws_qcxl` `ws_qixl` `ws_fric` `ws_tke_ysu` `ws_el_ysu` `ws_shear_ysu` `ws_buoy_ysu` `ws_a_u2d` `ws_a_v2d` `ws_a_t2d` `ws_a_q2d` `ws_a_e2d` `ws_b_u2d` `ws_b_v2d` `ws_b_t2d` `ws_b_q2d` `ws_b_e2d` `ws_sfk2d` `ws_vlk2d` `ws_dlu2d` `ws_dlg2d` `ws_thvx_1d` `ws_tke_1d` `ws_dzq_1d` `ws_zq` `ws_zq_1d` `ws_aul`

r3 and f3 retain their original declaration verbatim and remain unused/unpooled. adm remains unused/unpooled with its original real kind and kts:kte bounds. Because its original declaration also contains pooled names, that entire original declaration is retained as a comment and adm has an equivalent standalone active declaration. The 55 column level vectors and solver aul use nlev; ws_zq uses nlevm; ws_zq_1d uses nlev+1. The original source explicitly fixes kts=kms=1 in both bl_ysu_run and bl_ysu_col.

The mechanical audit reverses pooled accesses and the added solver argument to the exact original executable token stream. It also checks byte equality for tridi2n_col, the original row solvers, get_pblh, the wrapper host fallback, and the r3/f3 declaration. See [logs/source_audit.txt](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/logs/source_audit.txt) and [scripts/source_audit.py](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/scripts/source_audit.py).

T5 numerical contracts:

| Contract | Preservation evidence |
|---|---|
| a: shifted scalar-solver lower bound | `cl(kts+1:kte+1)` is unchanged; contiguous `ws_al(:,islot)` starts at caller al(kts), so callee cl(k+1) still maps to caller al(k). |
| b: distinct storage | ws_au/ws_cu and ws_f1/ws_r1 are distinct P1a allocatables. Every explicit copy before the solves remains. |
| c: solver order and endpoints | Forward elimination, terminal pivot/RHS initialization, and descending back substitution retain their original arithmetic and order. Scalar aul initialization is preserved as ws_aul(:,islot) element assignments. |
| d: coupled recurrence | tridi2n_col is byte-for-byte unchanged, including the shared au recurrence used by both RHS solves. Only its caller actual arguments use slot sections. |
| e: CCPP bitwise path | Both preprocessor branches remain. Column ttend still multiplies by pi2d; the wrapper still divides by pi3d_col. The corresponding dtsfc division also remains. |
| f: BEP vectors | All 14 s_a/s_b/sfk/vlk/dlu/dlg host staging vectors, optional presence handling, a_*/b_* assignments, and fallback coefficients remain. Tests cover BEP on, BEP off, all absent, and each optional absent individually. |

Host calls allocate at least one slot, zero it before every column, and pass islot=1. The source explicitly documents that concurrent OpenMP host calls would race on slot 1. The build currently disables OMP: configure.wrf lines 129–131 comment out OMPCPP/OMP/OMPCC. Thread-local slots were not implemented.

The GPU wrapper allocates nlev=kte-kts+1, nlevm=kme-kms+1, and ncol=(ite-its+1)*(jte-jts+1) before launch. Every column computes `(j-jts)*(ite-its+1)+(i-its)+1`, zeros that slot on its own commented line, and passes islot. The horizontal loop order, collapse(2), and private staging arrays are preserved; only islot was added to the private list.

V1 compiled both edited files, the workspace, and PRE without -w using NVHPC 25.9 on V100. Both code generations include `-DEM_CORE=1 -Mfree -r4 -i4 -acc=gpu -gpu=cuda12.9,cc70,lineinfo,mem:managed,ptxinfo -Minfo=accel`. Optimized uses `-O2`; strict uses `-O0 -Mnofma -Kieee`.

The .F sources use WRF’s apostrophe-comment sed step, `/lib/cpp -P -nostdinc -DEM_CORE=1 -DWRF_OPENACC`, tools/standard.exe, then a second cpp pass. Every intermediate is retained. Every module load in every PBS script is followed immediately by re-exporting private TMPDIR/TMP/TEMP; CUDA and XDG caches also point inside the workspace.

There are zero NVFORTRAN-S- or NVFORTRAN-F- diagnostics in either code generation. The only compiler warnings are the existing three W-0435 zero-size declaration warnings for native nmix=0 tracer storage. No warning mentions temporaries, copies, or descriptors. Minfo reports implicit copies of wrapper inputs/outputs; none involves the private *_col staging arrays or pooled workspace arrays. Compilation logs:

- optimized: [column](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/verification/5949764.casper-pbs/device_optimized/column.compile.log), [wrapper](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/verification/5949764.casper-pbs/device_optimized/wrapper.compile.log).
- strict: [column](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/verification/5949764.casper-pbs/device_strict/column.compile.log), [wrapper](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/verification/5949764.casper-pbs/device_strict/wrapper.compile.log).

V2 uses final linked executables, not objects or compile messages. cuobjdump extracts the final cubin; readelf relocations resolve each SASS CALL, and a graph traversal checks every reachable routine. PRE’s malloc/free/vprintf are explicitly recorded as CUDA runtime imports (UND symbols); the pooled graph has no allocator imports or unresolved calls. Linked EIATTR_FRAME_SIZE supplies each routine’s frame size; cuobjdump’s function STACK=0 is not mistaken for a zero frame.

| Routine / build | Reachable malloc sites before | After | Reachable free sites before → after | Registers before → after | Frame bytes before → after |
|---|---:|---:|---:|---:|---:|
| bl_ysu_col including inlined solvers, optimized | 62 | 0 | 62 → 0 | 255 → 254 | 840 → 144 |
| bl_ysu_col including inlined solvers, strict | 62 | 0 | 62 → 0 | 255 → 254 | 864 → 128 |
| tridin_ysu_col, five inlined call sites | 5 (included above) | 0 | 5 → 0 | Inlined into column | Inlined into column |
| tridi2n_col / get_pblh | 0 | 0 | 0 → 0 | Inlined into column | Inlined into column |
| ysu_ws_zero_slot | — | 0 | — → 0 | — → 46 | — → 0 |

nvdisasm line information attributes 57 PRE malloc sites to column entry and the remaining five to scalar solve calls at PRE lines 1259, 1333, 1347, 1361, and 1376. Matching frees comprise 57 at column exit plus five at those solve calls. There are no separate linked scalar/coupled solver symbols after compiler inlining, so their individual registers/frames cannot be reported. For the standalone launcher, linked total STACK changes 1704→1016 bytes (optimized), 1728→1000 bytes (strict); its own frame changes 848→872 bytes in both builds.

Linked audits: [optimized](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/verification/5949781.casper-pbs/device_optimized/audit/audit.json), [strict](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/verification/5949781.casper-pbs/device_strict/audit/audit.json). Each directory includes full SASS, ELF metadata, symbols, relocation tables, and executable SHA-256. The source-line attribution is in [logs/allocation_source_lines.json](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/logs/allocation_source_lines.json).

V3: the existing frozen-reference column oracle passes all four cloud/topdown combinations and 26 optional/BEP profiles (64 columns, 60 levels, 61 interfaces, three tracers). The same host oracle also compares PRE directly with POOLED. The standalone device driver reuses those deterministic inputs and comparisons with only a vertical-first test storage layout and direct column calls. PRE and POOLED run on the GPU in separate parallel loops, with all outputs checked. Pool allocation grows from one to 64 slots, then slots are reused across all 104 cases. No physics source is replaced in the test.

The following per-field results are identical in the host PRE comparison, optimized GPU comparison, and strict GPU comparison. ndiff uses exact real bit representations and rejects nonfinite values. max ULP is `abs(real(PRE,8)-real(POOLED,8))/real(spacing(PRE),8)`, not integer bit-pattern distance. Results accumulate over all 104 cases.

| Output field (oracle name) | ndiff | max abs | max ULP (spacing) |
|---|---:|---:|---:|
| rublten | 0 | 0 | 0 |
| rvblten | 0 | 0 | 0 |
| rthblten | 0 | 0 | 0 |
| rqvblten | 0 | 0 | 0 |
| rqcblten | 0 | 0 | 0 |
| rqiblten | 0 | 0 | 0 |
| rqmixblten | 0 | 0 | 0 |
| exch_hx | 0 | 0 | 0 |
| exch_mx | 0 | 0 | 0 |
| hpbl | 0 | 0 | 0 |
| kpbl2d | 0 | — | — |
| wstar | 0 | 0 | 0 |
| delta | 0 | 0 | 0 |
| u10 | 0 | 0 | 0 |
| v10 | 0 | 0 | 0 |
| dusfc | 0 | 0 | 0 |
| dvsfc | 0 | 0 | 0 |
| dtsfc | 0 | 0 | 0 |
| dqsfc | 0 | 0 | 0 |
| errflg | 0 | — | — |
| errmsg | 0 | — | — |

rublten/rvblten/rthblten/rqvblten/rqcblten/rqiblten/rqmixblten are the oracle’s names for utnp/vtnp/ttnp/qvtnp/qctnp/qitnp/qmixtnp. Each regular column field has 399,360 comparisons per build; tracer tendencies have 1,198,080; each scalar output has 6,656. Integer/status/string outputs are exact comparisons, with ULP inapplicable.

Numerical logs: [frozen](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/verification/5949764.casper-pbs/column_control/frozen.stdout.txt), [host PRE](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/verification/5949764.casper-pbs/column_control/pre.stdout.txt), [GPU optimized](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/verification/5949781.casper-pbs/device_optimized/device.stdout.txt), [GPU strict](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/verification/5949781.casper-pbs/device_strict/device.stdout.txt).

The frozen wrapper oracle passes native and test-only tracer P1–P4, plus P6. Its original disabled-cloud exclusions/positive-zero checks remain unchanged. Separate GPU PRE-versus-POOLED wrapper runs compare every field, including disabled clouds, with no exclusions, in both code generations. Those GPU runs use 32×32 tiles with negative memory halos and three-tracer probes. The full 125×125 native P1 tile additionally passes PRE-versus-POOLED bitwise, and P6 passes its finite-output smoke check. Runtime launch logs confirm PRE, POOLED, and P6 each use grid=123, block=128. [Full-tile log](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/verification/5950021.casper-pbs/fulltile/stdout.txt).

Existing mutants rerun with the original host-oracle flags (`-O0 -Mnofma -Kieee`) inside PBS on the V100 node. A detected mutant must compile and exit normally with status 1; crashes/build failures do not count.

| Mutant | Change | Result |
|---|---|---|
| M1 | Skip lowest-level momentum BEP forcing | CAUGHT; four ORACLE: FAIL verdicts |
| M2 | Negate first hgamt surface-heat term | CAUGHT; four ORACLE: FAIL verdicts |
| M3 | Swap terminal scalar-solver pivot and RHS initialization | CAUGHT; four ORACLE: FAIL verdicts |
| W1 | Gather u from j+1 | CAUGHT; P1/P2 rublten differences |
| W2 | Scatter momentum exchange into heat exchange | CAUGHT; P1/P2 exch_h differences |
| W3 | Omit upper pressure interface | CAUGHT; P1/P2 rqvblten differences |
| W4 | Omit ice-tendency initialization | CAUGHT; positive-zero check failures: P3 101,376, P4 79,872 |

All seven mutation edits retain the original meaning; M1/M3 mutation anchors were translated to ws accesses. The original wrapper-mutant verdict checker is retained unchanged. Detailed verdict and output paths are in [logs/acceptance.json](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/logs/acceptance.json).

PBS requested account WYOM0200, queue casper (routed to nvgpu), select=1:ncpus=4:ngpus=1:mem=40GB:gpu_type=v100_32gb, walltime 01:30:00. Every run guarded against casper25. qstat was polled through /opt/pbs/bin/qstat; completion is established by each job’s own JOB END marker. Absolute logs:

| PBS job | Result | Absolute job log |
|---|---|---|
| 5949764.casper-pbs | PASS: V1, frozen/host oracles, all mutants | [/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/verification/5949764.casper-pbs/job.log](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/verification/5949764.casper-pbs/job.log) |
| 5949777.casper-pbs | Audit-runner failure: runtime imports initially treated as missing SASS; corrected | [/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/verification/5949777.casper-pbs/job.log](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/verification/5949777.casper-pbs/job.log) |
| 5949781.casper-pbs | PASS: final-linked audits and both GPU column/wrapper code generations | [/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/verification/5949781.casper-pbs/job.log](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/verification/5949781.casper-pbs/job.log) |
| 5950015.casper-pbs | PRE full-tile runtime failure: 256 MiB device heap exhausted | [/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/verification/5950015.casper-pbs/job.log](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/verification/5950015.casper-pbs/job.log) |
| 5950021.casper-pbs | PASS: full-tile comparison and launch; PRE heap raised to 1 GiB | [/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/verification/5950021.casper-pbs/job.log](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/verification/5950021.casper-pbs/job.log) |

No acceptance item remains unfinished. No numerical difference was observed in the acceptance comparisons, so no read-before-write localization was needed. These deterministic suites do not establish that every possible atmospheric input is free of read-before-write; the required unconditional slot zeroing is retained. Standalone solver registers/frames are unavailable because the final executables inline them. End-to-end WRF performance/speedup and OpenMP host safety were not measured or implemented. The original frozen wrapper’s disabled-cloud limitation remains explicitly covered by its positive-zero checks; direct GPU PRE comparisons exclude nothing.

Review artifacts: [column diff](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/logs/bl_ysu.F90.patch), [driver diff](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/logs/module_bl_ysu.F.patch), [machine-readable acceptance evidence](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_p1b_20260916/logs/acceptance.json).

Output SHA-256:

- `bl_ysu.F90`: `1c9e136281624df4891cec96227656bf90d4bbbae8a89f747e92d0cf3cf54486`
- `module_bl_ysu.F`: `6a2a50b719a2b159c423cb37b1ae7d0f1722384d02f78a25069170c036d6990f`
