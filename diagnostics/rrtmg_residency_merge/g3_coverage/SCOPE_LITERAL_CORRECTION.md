# Correction: false `scope=` in job 5859459's terminal literal

`g3_coverage.o5859459` (combo_1x2, node casper36, exit 0) ends with:

    G3_COVERAGE_TERMINAL=COMPLETE_EXACT scope=combo_1x2,night

**`night` did not run in that job.** The job was submitted with `G3_CASES=combo_1x2`
so that the 2-rank fixture could use a 2-GPU allocation while the 4-rank `night`
fixture waited for a 4-GPU block. The `scope=` field was a hardcoded string literal at
`run_g3_coverage.py:544`, not derived from the cases executed, so `--cases` did not
narrow it.

Nothing else in that job is affected:
- `summary.json` carries `cases: ['combo_1x2']` only — correct.
- The per-fixture literal `G3_COVERAGE_FIXTURE case=combo_1x2 ... status=EXACT` is correct.
- The comparison, trace and field evidence are for combo_1x2 alone and stand as recorded.

Fixed 2026-09-08: `scope` is now `",".join(sorted(summary["cases"]))`. The stale literal
remains in `g3_coverage.o5859459` because job output is evidence and is not edited.
Any audit reading that file must treat its `scope=` field as void and use `summary.json`.
The `night` result comes from a separate job and must be pinned separately.
