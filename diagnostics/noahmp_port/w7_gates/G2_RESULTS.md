FAILED: raw common .text difference in set_timekeeping.o

Baseline build `5832083.casper-pbs` ran on `casper36` from the pre-install backup. Its literal build result is `PASS`: compile_rc=0, Noah-MP objects=160, Noah-MP warnings={}, archive member occurrences=584, share members=49. Full log: [baseline_compile.log](baseline_compile.log).

The restoration verified 244 regular files and four internal table links against the pre-install manifest. The 160 `.o` and 160 `.tmp.f90` products absent from the source backup were individually asserted against their restored `.F90` parents. The backed-up phys/Makefile is pinned; the live tree was not reverted. The configure matches W5 byte-for-byte after substituting only the scratch-tree path: no `-w`, `-j 1`, `-gpu=cuda12.9,cc70,lineinfo,mem:managed`, and unchanged compiler/module versions.

G2 job `5832107.casper-pbs` ran on `casper25`. The single clean W5 build supplies the immutable archive, canonical module set, main objects, external libraries, and exact link command. P and G each restore that archive and replace only `NoahmpDriverMainMod.o`; G restores the original bytes. Both invoke only `make -r em_wrf SOLVER=em`. The archive replacement is outside the measured link interval. `strace` execve records, compiler recorder JSON, and before/after archive payloads ground the literals:

| Literal | P | G |
| --- | --- | --- |
| compile_count | 0 | 0 |
| ranlib_count | 1 | 1 |
| ar_count | 0 | 0 |
| link_command_byte_identical | true | true |
| archive_membership_and_order_unchanged | true | true |
| archive_payloads_unchanged_during_link | true | true |
| selected_object_unchanged_during_link | true | true |
| archive_member_occurrences | 745 | 745 |

Among 584 common archive member occurrences, 582 have identical `.text`. Unexpected common `.text` differences: `['set_timekeeping.o']`. Raw object differences: 584; object-byte identity is not used as the code comparison. The intended dispatcher `.text` is 5244 bytes in pre-port and 8908 bytes in W5; identical=False. Full table: [5832107.casper-pbs/clean_build_text_comparison.tsv](g2_runs/5832107.casper-pbs/clean_build_text_comparison.tsv).

The additional `set_timekeeping.o` difference is fully localized: 196 of 73240 `.text` bytes change from 103 to 106, each the immediate character-length argument of the absolute `__FILE__` path passed to `wrf_check_error`. The tracked `.F` and generated `.inc` inputs are exact; the preprocessed source differs only in that scratch path. This explains the raw comparison failure without changing its verdict or normalizing any artifact. Both controlled P/G arms use the identical W5 timekeeping member. Source hashes, byte offsets, raw disassembly and preprocessing diffs are in [set_timekeeping_text_finding/finding.json](set_timekeeping_text_finding/finding.json).

G relink equals the existing W5 executable byte-for-byte: `False`. W5 was not recompiled. Immutable archive SHA-256: `20810da78e51879de509eb410ed3cfc28e9b04e16a68634a1853829b70e33ea7`.

Although the executable container hash differs, host `.text` is exact and the extracted device ELF has no differing sections, including all 640 device `.text` sections. The container/section comparisons are retained in [G_relink_binary_difference.json](G_relink_binary_difference.json) and [G_relink_device_elf_comparison.json](G_relink_device_elf_comparison.json). G3 reran all 16 cases in both history matrices with the exact G2 executable; it did not substitute the earlier W5 runs.

| Executable | SHA-256 |
| --- | --- |
| P | 368a1e945f737827e99327a794b31fd27b0aae3ff07ef707e8a33c03c5a7ca5f |
| G | 2dd69845251244f766ff9ce9f9bb5fcfd133c3c28b499d010729e1c636170392 |
| P0 native baseline | 3821a9214e2c61f545e368d41914de96962b340716efeb35cc26ed7cb83ee076 |
