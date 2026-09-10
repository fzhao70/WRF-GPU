Statistics use active column-steps only. Counts are total executed iterations per loop per column-step; invocation statistics are also preserved in count_statistics.json. p95 is nearest-rank. Histograms are sparse: every unlisted integer bin has frequency zero. Inactive loops have no mean/percentiles and fraction-at-cap is undefined, not zero. A solver can be invoked more than once per column-step; cap proofs apply to each invocation.

| Scenario | ID | Active column-steps | Invocations | Mean | Median | p95 | Max | Count at cap | Fraction at cap | Full histogram (iterations: column-steps) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| warm | 1 | 122880 | 122880 | 12.3346 | 12 | 16 | 20 | 1591 | 0.0129476 | 6: 5681, 7: 673, 8: 922, 9: 537, 10: 9821, 11: 23735, 12: 24475, 13: 30839, 14: 3945, 15: 12083, 16: 6658, 18: 541, 19: 1379, 20: 1591 |
| warm | 2 | 122880 | 122880 | 5 | 5 | 5 | 5 | 122880 | 1 | 5: 122880 |
| warm | 3 | 122880 | 122880 | 5 | 5 | 5 | 5 | 122880 | 1 | 5: 122880 |
| warm | 4 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 5 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 6 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 7 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 8 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 9 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 10 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 11 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 12 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 13 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 14 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 15 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 16 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 17 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 18 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 19 | 122880 | 122880 | 3 | 3 | 3 | 3 | 0 | 0 | 3: 122880 |
| mixed | 1 | 92160 | 92160 | 11.6054 | 12 | 16 | 20 | 2253 | 0.0244466 | 6: 17451, 7: 3778, 8: 722, 9: 578, 10: 4198, 11: 9701, 12: 11297, 13: 13793, 14: 10686, 15: 15336, 16: 1897, 17: 41, 18: 43, 19: 386, 20: 2253 |
| mixed | 2 | 92160 | 92160 | 5 | 5 | 5 | 5 | 92160 | 1 | 5: 92160 |
| mixed | 3 | 122880 | 122880 | 5 | 5 | 5 | 5 | 122880 | 1 | 5: 122880 |
| mixed | 4 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 5 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 6 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 7 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 8 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 9 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 10 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 11 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 12 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 13 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 14 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 15 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 16 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 17 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 18 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 19 | 122880 | 122880 | 3 | 3 | 3 | 3 | 0 | 0 | 3: 122880 |
