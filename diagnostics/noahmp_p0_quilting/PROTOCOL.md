P0 uses only the copied `wrf.exe.G` and `ideal.exe`. Binary verification and input hashes are retained under results/ and in input_manifest.json. No rebuild or new dependency installation occurs.

Measured schedule: repeat 1..3, cadence A then B, q0 then q1 then q2. Compute layout is always 2x2, with 4, 5 and 6 total MPI ranks. Cadence A writes at simulation seconds 0 and 600; cadence B at seconds 0,60,...,600. time_step_sound remains 6.

The original template, sounding, iofields, GPU binder and comparator are byte-preserving copies. The 85 assets are copied from WRFV4.8.0/run (inside the allowed read tree) and all match the prior runner's manifest SHA256 values. Comparator support tables are copied into the same relative layout that its unchanged code expects. The existing Python interpreter identified by the comparator's prior PBS script supplies netCDF4 and numpy; no packages are installed.

The fixture is made with ideal.exe on one MPI rank. Its derived namelist changes only nproc_x and nproc_y from 2 to 1: frame/module_dm.F requires their product to equal MPI size, and main/ideal_em.F calls that initialization. This change applies only to fixture generation. Every measured WRF namelist is diffed against the original q0-A template and changes only nio_tasks_per_group and history_interval_s.

The requested modules are explicitly loaded; their actual resolved versions are saved. TMPDIR is created afterward under results/job.../tmp..., and Python bytecode and CUDA/XDG caches are disabled or redirected into the authorized folder. All PROHIBITED_ENV entries are unset, including LD_PRELOAD.

PBS requests place=excl. The runner refuses casper25, a changed exec_vnode, or any pbsnodes snapshot containing a job other than this allocation. It saves qstat/pbsnodes snapshots before and after every launch and every 20 seconds during launches.

The unchanged binder is followed by rank_exec.py, which records rank, PID, role and CUDA_VISIBLE_DEVICES, then execs the pinned binary. Separate unscored CUDA driver probes verify all compute devices and the I/O rank wrapping for 4, 5 and 6 ranks. During every run, nvidia-smi saves GPU index/memory, index/UUID/memory/utilization, and process PID/UUID/memory snapshots. No compiler profiling variables are enabled.

Validation requires MPI exit 0, SUCCESS COMPLETE WRF in rsl.error.0000, no requested error signatures in any rsl.error.*, all 600 ordered timing records in rsl.out.0000, and the expected history files and Timing for Writing records. The first three step timings are discarded. The cell estimator is the median of three run medians, with floor/max and max-minus-min span defined over those run medians.

After all timed launches, for each repeat and cadence the unchanged compare_model.py compares each q1/q2 run to that repeat's q0. Its stdout, stderr, variable/record tables and JSON summaries are retained. Its process exit code alone is insufficient: the harness also requires comparator summary status EXACT, which includes byte-identical files and exact variables/metadata. Comparison failures are reported and the remaining cells continue; they are never converted to passes using tolerances.

Blocking-write seconds refer to the sum reported by compute rank 0. Under quilting these lines can describe asynchronous handoff rather than disk completion. Full launch wall time includes final I/O drain. The second normalized denominator is 597 times that run's median step time, a proxy rather than measured summed step time. Differences inside the larger paired repeat span are unresolved.

The first PBS submission was cancelled while queued because the PATH-resolved qstat wrapper attempted to append a site usage log outside the authorized folder. No model launched. The corrected script calls /opt/pbs/bin/qstat directly. Cancellation did not delete any files.
