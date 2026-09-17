# Original-source local-array audit

Source: `sources/bl_ysu.original.F90`, SHA-256 `a392089879a92c22c87684709c045f4c9f0b8659d56ad7b48a9b71f5e6c9d139`.
All line numbers refer to that unmodified source, identical to the requested model-tree file.
There are **60 local arrays in bl_ysu_col**, not 171; the 61st audited scratch array is `aul` in its scalar solver.
This is a manual, element/range and branch-aware audit, not a claim of formal verification.
The ordinary-domain reasoning requires kts=kms=1 (source parameters), kte>=3, and kme>=kte+1.
All executable references are retained verbatim with line numbers in `provenance/local_array_inventory.json`.

| Array | Declaration | Writes | Reads | Status and path/range reasoning |
|---|---:|---|---|---|
| zq | 500 | 744; 746–750 | 747 onward | defined before read: Element 1 is seeded, then ascending recurrence writes 2:kte+1. Requires kme >= kte+1. |
| thx | 503 | 673–676 | 680 onward | defined before read: All 1:kte assigned; see separate topdown bounds caveat. |
| thvx | 503 | 678–681 | 821 onward | defined before read: All 1:kte assigned. |
| thlix | 503 | 673–676 | 822 onward | defined before read: All 1:kte assigned; see separate topdown bounds caveat. |
| del | 504 | 752–756 | 1215 onward | defined before read: All 1:kte assigned; p2di requires kte+1. |
| dza | 505 | 758; 760–762 | 1163 onward | defined before read: Element 1 seeded; 2:kte assigned. Reads use 2:kte or kpbl >= 2. |
| dzq | 506 | 752–756 | 1428 | defined before read: All 1:kte assigned. |
| xkzom | 507 | 804–807 | 1148–1150; 1196–1197; 1230; 1308; 1479 | defined before read: Only 1:kte-1 assigned. All reads are at k <= kte-1: k < kpbl <= kte, or an explicit loop bound. |
| xkzoh | 508 | 804–807 | 1148–1150; 1196–1197; 1230; 1308; 1479 | defined before read: Only 1:kte-1 assigned. All reads are at k <= kte-1: k < kpbl <= kte, or an explicit loop bound. |
| za | 509 | 752–756 | 758 onward | defined before read: All 1:kte assigned. Height interpolation requires kpbl >= 2; see bounds caveat. |
| xkzh | 522 | 765–773 | 1117 onward | defined before read: All 1:kte zeroed before conditional coefficient updates. |
| xkzm | 522 | 765–773 | 1117 onward | defined before read: All 1:kte zeroed before conditional coefficient updates. |
| xkzq | 522 | 765–773 | 1117 onward | defined before read: All 1:kte zeroed before conditional coefficient updates. |
| f1 | 523 | 1207–1212; 1283–1289; 1387–1393 | 1215 onward | defined before read: Full resets precede matrix recurrences; every cloudy/tracer solve copies its entire RHS. Solvers define first element then each forward/backward recurrence. |
| f2 | 523 | 1387–1393 | 1461 onward | defined before read: All 1:kte zeroed; first element then 2:kte assigned in all matrix branches. Momentum solver defines every output. |
| r1 | 524 | 1254–1257; 1283–1289; 1329–1332; 1343–1346; 1357–1360; 1372–1375; 1510–1514 | 1259; 1333; 1347; 1361; 1376; 1518 | defined before read: Full copy/reset before each solver call. |
| r2 | 524 | 1510–1514 | 1518 | defined before read: Full RHS copy immediately before momentum solve. |
| ad | 525 | 1207–1212; 1283–1289; 1387–1393 | 1214 onward | defined before read: Full resets before matrix assembly. Shifted solver cl(2:kte+1) maps to caller al(1:kte); reads cl(2:kte) consume al(1:kte-1). No lost offset. |
| au | 525 | 1207–1212; 1283–1289; 1387–1393 | 1214 onward | defined before read: Full resets before matrix assembly. Shifted solver cl(2:kte+1) maps to caller al(1:kte); reads cl(2:kte) consume al(1:kte-1). No lost offset. |
| cu | 526 | 1254–1257; 1329–1332; 1510–1514 | 1259; 1333; 1347; 1361; 1376; 1518 | defined before read: Full copy from defined au before each matrix family. Scalar solver does not modify cu. |
| al | 527 | 1207–1212; 1283–1289; 1387–1393 | 1214 onward | defined before read: Full resets before matrix assembly. Shifted solver cl(2:kte+1) maps to caller al(1:kte); reads cl(2:kte) consume al(1:kte-1). No lost offset. |
| zfac | 528 | 801–803; 1117–1155 | 1120 onward | defined before read: All 1:kte zeroed; conditional values assigned before their same-iteration use. |
| rhox2 | 529 | 746–750 | 1046; 1055–1056; 1064; 1073 | defined before read: All 1:kte assigned. |
| hgamt2 | 530 | 1074 | 1075 | defined before read: Only element k=kpbl-1 is assigned, but its sole read is the next statement in the same branch. |
| ad1 | 531 | 1498–1500 | 1503; 1518 | defined before read: All 1:kte copied from defined ad. |
| adm | 531 | none | none | unused: Declared but never referenced in the executable body. |
| adv | 531 | 1324–1327 | 1333 | defined before read: All 1:kte assigned before vapor solve. |
| r3 | 553 | none | none | unused: Declared but never referenced in the executable body. |
| f3 | 553 | none | none | unused: Declared but never referenced in the executable body. |
| wscalek | 575 | 796–799 | 1121 onward | defined before read: All 1:kte zeroed before conditional updates. |
| wscalek2 | 575 | 796–799 | 1121 onward | defined before read: All 1:kte zeroed before conditional updates. |
| xkzml | 578 | 765–773 | 1117 onward | defined before read: All 1:kte zeroed before conditional coefficient updates. |
| xkzhl | 578 | 765–773 | 1117 onward | defined before read: All 1:kte zeroed before conditional coefficient updates. |
| zfacent | 579 | 1117–1120 | 1224; 1302; 1470–1471 | defined before read: Assigned only for k < kpbl; all reads require pblflg and k < kpbl. kpbl is unchanged between assignment and reads. |
| entfac | 579 | 1107–1113 | 1227–1228; 1305–1306; 1476 | defined before read: Both branches assign every element 1:kte, including comparisons with no short-circuit guarantee. |
| qcxl | 580 | 653–661 | 675 onward | defined before read: Both f_qc branches assign all 1:kte; see separate topdown bounds caveat. |
| qixl | 581 | 663–671 | 675 onward | defined before read: Both f_qi branches assign all 1:kte. |
| fric | 596 | 1447–1448 | 1452; 1454; 1458 | defined before read: Only element 1 is used; it is assigned before all branches. |
| tke_ysu | 597 | 1397–1419 (1:kte-1 only) | 1426 (1:kte) | READ BEFORE WRITE: At k=kte the copy reads a never-assigned element on every invocation. |
| el_ysu | 598 | 1397–1419 | 1412 | defined before read: Only 1:kte-1 assigned; reads are inside the same loop, after assignment. Element kte is unused. |
| shear_ysu | 599 | 1397–1419 | 1412 | defined before read: Only 1:kte-1 assigned; reads are inside the same loop, after assignment. Element kte is unused. |
| buoy_ysu | 600 | 1397–1419 | 1412 | defined before read: Only 1:kte-1 assigned; reads are inside the same loop, after assignment. Element kte is unused. |
| a_u2d | 607 | 695–739 | 1218 onward | defined before read: BEP-present and default branches both assign every element 1:kte before any use. |
| a_v2d | 607 | 695–739 | 1218 onward | defined before read: BEP-present and default branches both assign every element 1:kte before any use. |
| a_t2d | 607 | 695–739 | 1218 onward | defined before read: BEP-present and default branches both assign every element 1:kte before any use. |
| a_q2d | 607 | 695–739 | 1218 onward | defined before read: BEP-present and default branches both assign every element 1:kte before any use. |
| a_e2d | 607 | 695–739 | none | write-only: Assigned in both branches but never read. |
| b_u2d | 607 | 695–739 | 1218 onward | defined before read: BEP-present and default branches both assign every element 1:kte before any use. |
| b_v2d | 607 | 695–739 | 1218 onward | defined before read: BEP-present and default branches both assign every element 1:kte before any use. |
| b_t2d | 607 | 695–739 | 1218 onward | defined before read: BEP-present and default branches both assign every element 1:kte before any use. |
| b_q2d | 607 | 695–739 | 1218 onward | defined before read: BEP-present and default branches both assign every element 1:kte before any use. |
| b_e2d | 607 | 695–739 | none | write-only: Assigned in both branches but never read. |
| sfk2d | 608 | 695–739 | 1218 onward | defined before read: BEP-present and default branches both assign every element 1:kte before any use. |
| vlk2d | 608 | 695–739 | 1218 onward | defined before read: BEP-present and default branches both assign every element 1:kte before any use. |
| dlu2d | 608 | 695–739 | none | write-only: Assigned in both branches but never read. |
| dlg2d | 608 | 695–739 | none | write-only: Assigned in both branches but never read. |
| thvx_1d | 612 | 1424–1429 | 1431 / get_pblh 1877; 1903–1905; 1925–1926 | defined before read: All 1:kte copied from defined source arrays. See separate get_pblh scan-bound caveat. |
| tke_1d | 612 | 1424–1429 | 1431 / get_pblh 1872; 1922–1923 | propagated undefined value: Top element inherits the undefined tke_ysu(kte). It can be consumed by the lowest-500-m scan if zq(kte) <= 500; usual deep-column scans exit below that level. |
| dzq_1d | 612 | 1424–1429 | 1431 / get_pblh 1877; 1903–1905; 1925–1926 | defined before read: All 1:kte copied from defined source arrays. See separate get_pblh scan-bound caveat. |
| zq_1d | 613 | 1424–1430 | 1431 / get_pblh | defined before read: All 1:kte+1 assigned, including the explicit final interface. |
| aul (tridin_ysu_col) | 1634 | 1642–1644; 1647; 1652 | 1651; 1656; 1660 | Entire kts:kte range zeroed before forward/back substitution. No unwritten read. |

The minimal definition for the confirmed unwritten element is `tke_ysu(kte) = 0._kind_phys` before the copy at line 1426. This removes the undefined read; whether zero is the best physical boundary condition for unusual shallow domains is a separate question. The one-step poison/minimal-fix experiments test whether it explains the reported divergence.

Additional bounds caveats in the **original** code (not errors introduced by P0.5):

- Line 1031 reads `thlix(k+2)`, `thx(k+2)`, `qcxl(k+2)` and input `qvx(k+2)`, with k=kpbl-1. If topdown mixing is enabled, pblflg is true, cloud water/ice exceeds the threshold and kpbl=kte, this requests kte+1 from arrays declared through kte. The source does not guard kpbl<kte at this site. These are out-of-bounds reads, distinct from in-bounds uninitialized scratch.
- Height interpolation at lines 852, 957, 1005 reads za(k-1). The first search guarantees kpbl>=2 for kte>=2; after the topdown search, a pathological path that only turns pblflg on at the final search level can retain kpbl=1 at line 957. Very small/invalid kte also violates the ordinary-domain precondition.
- `get_pblh` lowest-500-m search can reach kte. The later theta/TKE scans start at kthv+1 / ktke+1 and use an equality-only escape after increment (1908/1932). A shallow domain with maxima/minima near the top can start beyond that escape and then read outside the arrays. These cold-path bounds risks need separate configuration-specific tests; they are not evidence that the frozen one-step case takes such a path.

Source-level undefined copies and possible out-of-bounds accesses are reported even if compiler dead-store elimination or this case's branch choices prevent any history-field effect. Poison-pattern agreement alone cannot establish correctness for every possible physics configuration.
