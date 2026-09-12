Completed Stage A forcing-copy A/B against the pinned wrapper-profile W8 G
executable (`b0ded726b7e6c56260b97ab543c4608f`). Both gates passed; the live
source and carrier are landed in commit `a054ecb53161320372d3106b5d983f3831a65547`.
The baseline was never rerun. See [RESULTS.md](RESULTS.md) for the full report.
Three casper29 repeats give 0.072841 s input map and 0.399040 s WRF step. The
requested casper24 comparison implies 61.20% input-map reduction and 24.81%
step saving; the stored same-node comparison supports 60.06% and 21.46%.

The source patch is applied to `candidate_source/` only until the campaign
finishes. `run_campaign.py` enforces this sequence: isolated two-object relink,
candidate history SHA256 identity, separately built omitted-P8W(KTS+1) negative
control, then three timed candidate repeats. Each model run uses the unchanged
120-step fixture with four ranks and `phase0/gpu_bind_pbs.sh`. Timed summaries
use the unchanged parser, discard three steps, and score 117 steps. Correctness
and negative-control runs include GPU launch tracing and are excluded from timing.

The required history SHA256 is
`9143cb696c5acad3d1209956038567a0176cf9749a91f268b36390e92b44bb4d`.
A candidate mismatch stops the campaign. An identical mutant history voids the
campaign. Mutant executables have explicit `MUTANT_DO_NOT_USE` names and are
made non-executable after use; they never occupy a candidate binary path.

Submission 1 requested exclusive casper24 through account WYOM0200 and queue
casper. PBS estimated its start at 22:34 MDT, about 11 hours after submission.
The same queued job was changed to available casper29 without another submission.
`evidence/casper29_fallback_qalter.json` and the preceding qstat record retain
that decision. The requested casper24 baseline comparison therefore crosses
nodes; the final analysis also uses the already-recorded casper29 baseline.

Two submissions were used. Submission 1 passed candidate identity but stopped
before the mutant run on an object metadata comparison. Submission 2 reused
the exact candidate IO object in a fresh mutant relink and completed the
negative control and all timing repeats. Both allocations were on casper29;
none used casper25. The first attempt and its preflight analysis are retained.

The build copies all inputs from the preceding measurement, preserves all 745
archive members and their order, and replaces only `NoahmpIOVarType.o` and
`NoahmpWRFmainMod.o`. The same existing `-DNOAHMP_PROFILE` preprocessing and
NVHPC 25.9/OpenMPI 5.0.8 flags are used. All other archive member payloads remain
byte-identical, including the original surface driver and GPU dispatcher/physics.
Build command records, source hashes, history hashes, node snapshots, binding
probes, checksums before/after each run, and the strict parser's known missing-
timer failure are retained with each job.

No new instrumentation, allocation changes, or device-update changes are part
of this experiment. Only Stage A may be landed. Live-source and carrier landing
are separate from the isolated model runs; `main/wrf.exe` and the tropical-cyclone
executables are never rebuilt. Before records and preservation checks are in
`evidence/`.
