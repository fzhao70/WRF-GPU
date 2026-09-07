PASS

W5B closes job `5831530.casper-pbs` on the EXISTING build at
`/glade/derecho/scratch/fzhao/tmp/w5-build.5831530.casper-pbs.jKX9Aj`.
No GPU source was recompiled. The original failed gate log is retained.

The named, asserted generated-source exclusion set is:

- `phys/module_mp_wsm6.f90` ← tracked `phys/module_mp_wsm6.F`.
- `phys/module_surface_driver.f90` ← tracked `phys/module_surface_driver.F`.

The original verifier stopped at WSM6; exhaustive comparison found the second
regenerated file. Both exclusions require presence in the pre-copy manifest,
untracked generated output, unchanged tracked parent SHA-256, and the three
recorded `.F → .G → .bb → .f90` preprocessing commands. Any other changed
physics source is a hard failure. There is no lowercase-extension waiver.
The exact commands and hashes are in `w5b_gate_evidence_v2/generated_source_exclusions.json`.

Command run:

```text
python3 w5_build/build_support.py check --run /glade/derecho/scratch/fzhao/tmp/w5-build.5831530.casper-pbs.jKX9Aj --compile-rc 0 --output w5_build/w5b_gate_evidence_v2
W5_NOAHMP_WARNING_CODES={}
W5_BUILD=PASS
```

The updated counter is pinned in `generated_loop_count.pinned.json`:

| Counter | Measured | Definition |
|---|---:|---|
| Whole-build accelerator generation diagnostics | 867 | Lines matching `Generating.*(?:acc routine|NVIDIA)` |
| NVIDIA GPU code generation diagnostics | 718 | `Generating NVIDIA GPU code` |
| Explicit routine diagnostics | 145 | `Generating acc routine seq` |
| Implicit routine diagnostics | 4 | `Generating implicit acc routine seq` |
| Noah-MP accelerator generation diagnostics | 157 | The same generation expression in the 321 per-object compiler logs |
| Noah-MP parallel loop launch sites | 3 | Numbered `!$acc loop` diagnostics containing gang/worker/vector |

867 is a diagnostic count, not 867 unique kernels. Three counts Noah-MP launch
sites and never represented the whole accelerator footprint. The original
`generated_loops=3` candidate is retained as historical evidence.

| Re-check | Result |
|---|---|
| compile_rc | 0 |
| Noah-MP objects / Gpu-prefixed objects | 321 / 160 |
| Noah-MP warning codes, including W-1054 | `{}` |
| share members required / pre-build / post-build | 49 / 49 / 49 |
| share unique / track_driver.o multiplicity | 48 / 2 |
| wrf.exe / ideal.exe bytes | 81,647,160 / 58,117,248 |
| Binary device sections | ELF and `.nv_fatbin` in both executables |
| Device ELF | `cuobjdump --list-elf` exit 0, one ELF entry |
| Noah-MP GPU name evidence | 793 case-sensitive `strings` lines; 499 case-insensitive `nm -a` lines |
| W4c parent and member copyin | Compiler diagnostics at source lines 931–982; parent at 931 |
| Ignored make errors | 1 bounded metadata-only submodules error; 0 others |
| PBS job / node | 5831530.casper-pbs / casper25 |

The original supplied 793 count is reproduced by `strings`, not a literal
symbol-table count. Full lines, executable hashes, section tables, and device
ELF listing are retained under `w5b_gate_evidence_v2/`. PBS node and status were
re-read with `/opt/pbs/bin/qstat -xf 5831530.casper-pbs`. No timing conclusion
is drawn from casper25.

Three deliberate audit mutations were rejected: change the WSM6 tracked input,
change an unrelated tracked physics source, and change an unproved lowercase
`.f90`. The positive fixture passed. See `source_gate_negative_controls.json`.

This closes W5 build acceptance only. W6D's non-exact device envelope and W7's
whole-model checks remain separate requirements; no numerical tolerance was introduced.

Unchanged non-excluded copied physics sources checked: 976.
