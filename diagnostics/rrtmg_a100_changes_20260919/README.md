# Isolated RRTMG A100 changes campaign

Authorized September 19, 2026. All source copies, builds, executables, scripts,
runtime directories and analysis belong under this directory. The existing main
tree and earlier diagnostic campaigns are input references only.

Three GPT-5.6 Luna subagents prepare the builds, run/profiling harness, and
analysis/validation. The parent agent reviews their work, submits the PBS jobs,
supervises execution and assesses the results.

| Variant | Cumulative change |
| --- | --- |
| A0 | Unchanged Phase 16 stage-2c executable |
| A1 | SW batch limit 512 to 8192 |
| A2 | A1 plus SW columns mapped to vector lanes |
| A3 | A2 plus 39 SW transport-pool transposes; accepted full SW change |
| A4 | A3 plus LW `routine vector` to `routine seq` conversion |

The control is the measured stage-2c build, rather than a rebuild of a concurrently
changing production tree. All variants retain its async dycore implementation.

Before profiling, `repair_link.py` reconstructs each variant's link archive from
the frozen control and replaces only its intended RRTMG objects. It verifies all
747 archive members (including duplicate occurrences), standalone link objects,
and external libraries. This removes unrelated dependency rebuilds from the
comparison. The initial broad rebuilds are retained under
`bin/uncontrolled_rebuild/` for provenance and are not profiled.

Timing runs use the same 250 x 250 x 60 real case, four A100s, four compute ranks,
one quilting rank, timestep 40 s and radiation interval 5 min. History is disabled
for timing. Three interleaved repetitions and complete radiation cycles at steps
9 through 56 provide the primary timing comparison.

Correctness runs are separate and retain initial and final model outputs. The
SW variants are expected to preserve bits. The accepted LW change has documented
FMA differences under production flags; these must be quantified, not mislabeled
as bit-identical. A0 and A4 repeated runs must be deterministic.

Nsight Systems timelines and representative warmed Nsight Compute captures are
diagnostic runs. Their elapsed times are not benchmark evidence. Kernel selection
and warmup skip counts must be established for each variant because changing the
batch size changes launch counts.

Initial production-source hashes and working-tree status are recorded in
`control/main_tree_before.json`. `control/campaign.json` records experiment intent.
The final report will state job identifiers, exact executable hashes, timing
results, numerical comparisons, hardware counters and remaining limitations.
