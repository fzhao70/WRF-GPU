This experiment tests the existing phase13_real_case_1 executable without rebuilding
or changing model source. All run products are private to this directory.

One exclusive allocation requests four V100 32 GB GPUs, four compute ranks and
one quilting rank, matching the original run. Three interleaved repetitions use
1, 2 and 4 GiB NVHPC device heaps in orders 1/2/4, 4/1/2 and 2/4/1.
Each run advances 24 steps at dt=40 seconds. The first 8 steps are warmup;
steps 9-24 cover two complete eight-step radiation cycles. Unprofiled run means
are the primary performance measure; report their median and min/max range.
The run preserves the attribution fixture's physics and changes only duration
and history cadence. It writes initial/final standard history output. Selected
surface fields and Times are compared exactly between runs using ncdump.

A separate Nsight Systems run traces CUDA activity with unified-memory fault
collection and CPU sampling disabled. It measures YSU kernel durations without
the fault-collection overhead of the existing attribution trace. A final,
time-bounded Nsight Compute attempt targets one YSU launch after eight warmup
launches. Counter permission errors are recorded, not bypassed. Profiler runs
are excluded from the unprofiled timing comparison.

Heap sensitivity can establish whether heap capacity/layout changes performance.
It cannot alone apportion time to device allocation, temporary-array accesses,
register pressure and arithmetic. Nsight Compute samples may help locate that
work; causal separation would still require later controlled implementation
variants, which are outside this experiment's authorization.

The frozen binary must match phase13_real_case_1/bin/SHA256SUMS. The driver never
links existing namelist.output, rsl.*, wrfout*, restart files or generated output
into a new run. Existing forecast and attribution directories are read only.

Submit run.pbs. Results are written under jobs/<PBS_JOBID>/summary.json, with
individual result.json files and profiler reports retained alongside each run.

Protocol amendment: the user requested only two completed 4 GiB trials while
the third was warming up. Job 5941856.casper-pbs was stopped after that trial's
eighth step. Its partial third 4 GiB run is excluded. `run_resume.pbs` resumes
the remaining 1 GiB baseline and profiler checks on the same node, casper08,
as job 5942026.casper-pbs. Its result directory links the seven completed earlier
trials and records the allocation boundary in `provenance.json`. The final
planned counts are three trials each at 1 and 2 GiB and two at 4 GiB.
