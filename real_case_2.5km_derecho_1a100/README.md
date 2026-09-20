# Phase 17: the 2.5km real case on 1 Derecho A100

Same case, same binary and the same statistic as every other phase-17 arm; only the grid
spacing, the time step and the GPU count differ. The phase-17 question is how the port behaves
as the domain grows: phases 14-16 were all measured at 250x250x60, and nothing in this project
has ever been run at 500x500x60.

| | |
| --- | --- |
| Grid | **500 x 500 x 60**, dx = dy = 2500 m, one domain, specified lateral boundaries |
| Mass points | 249,001 per level, 14,940,060 in the column set |
| GPUs used | **1 x A100 40 GB** (Derecho `deg*` node) |
| MPI ranks | 2: 1 compute (`1x1`) + 1 quilting (async I/O) rank |
| Columns per compute rank | 249,001 |
| Time step | **fixed 20 s**, adaptive stepping off |
| Window | 20 simulated minutes = **60 steps**; first 3 dropped |
| Radiation | `radt=5` min, so 4 radiation calls in the window |
| Account / queue | `WYOM0247`, `main` (routes to `gpu`) |
| Walltime requested | 03:00:00 |
| Binary | built once in `real_case_multires_derecho_build`, staged here by its `stage_bins.sh` |
| Target flags | `-tp=zen3 -acc=gpu -gpu=cuda12.9,cc80,lineinfo,mem:managed` |

A Derecho GPU job is allocated a whole 4-GPU node whatever it asks for, so this arm holds the
node privately and leaves 3 A100(s) idle. `gpu_bind_pbs.sh` restricts each rank to one device
via `CUDA_VISIBLE_DEVICES`; the quilting rank shares the first compute GPU, exactly as in the
validated 5 km layout, because it still needs a CUDA context for this managed-memory build.

## Running

```bash
# once, for all nine arms
cd /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_multires_derecho_build
bash refresh_sources.sh          # builds the private source tree from HEAD
qsub build_a100.pbs              # compiles and stages the binary into every arm

# then, in this case
cd /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_2.5km_derecho_1a100
qsub run_a100.pbs
```

Each run job creates its own `runs/<jobid>/`, so no run can overwrite another's products. The
per-step statistics are printed at the end of `logs/run.<jobid>/job.log`.

## What was chosen here, and on what basis

**The time step is a scaling choice, not a measured one.** dt = 20 s holds dt/dx at 8.0 s/km,
which is the ratio the 5 km arm runs at (40 s / 5 km). The 5 km value itself came from the
adaptive stepper in production job 5938244. **No adaptive run has been made at this resolution**,
so if the real CFL limit here is tighter than 8.0 s/km the run will blow up rather than merely
be slow, and if it is looser this arm is doing more substeps than it needs. Establishing the
adaptive step at 2.5km is one short job and has not been done.

**20 simulated minutes, not a fixed step count.** Holding the simulated interval fixed keeps
`radt=5` min giving 4 radiation calls in every arm at every resolution, so the
ordinary/radiation split is measured the same way everywhere. The cost is that the step count
rises with resolution (60 steps here against 30 at 5 km).

**Everything else is byte-copied from the 5 km arm's namelist**, including the two adaptations
that arm made to the source configuration and that still apply here:

- `&noah_mp`: `opt_som=1` belongs to the source's custom WRF 4.7 soil code and is absent in
  WRF 4.8; `opt_run=5` is replaced by `opt_runsrf=3` / `opt_runsub=3`.
- the custom `iofields_filename = "vario.txt"` output streams are disabled. Unlike the 5 km
  case, `vario.txt` IS readable in this source directory (mode 0755, 322 bytes) and is copied
  to `provenance/`; re-enabling those streams is possible but would change what each step costs,
  so it is left off.

## Facts about the supplied inputs, checked rather than assumed

- **The domain is entirely water.** `XLAND == 2` at all 249,001 mass points of `wrfinput_d01`,
  with no other value present. So `sf_surface_physics=4` (Noah-MP) and `sf_lake_physics=1` are
  configured but have no land or lake cell to act on, exactly as in the 5 km case. Any land
  surface result read off this arm would be an artifact.
- **`wrffdda_d01` is the wrong grid.** The file in `/glade/derecho/scratch/srahimi/GPUTesting/2.5km/em_real` is 250x250 with
  `DX = 5000`, i.e. the 5 km file, at 1 km and 2.5 km alike (all three are the same 1,744,605,991
  byte file from 14 Sep). `grid_fdda = 0`, so it is never opened, and it is linked here only
  because it was named as an input. **`run_a100.pbs` refuses to launch if `grid_fdda` is ever
  set nonzero**, because the run would then read a grid that does not match the domain.
- The inputs are symlinked read-only out of `/glade/derecho/scratch/srahimi/GPUTesting/2.5km/em_real`, not copied. Nothing here
  writes to them.

## The 7-day production run

`namelist.input` above is the **timing** configuration: 20 simulated minutes, fixed dt, one job.
`namelist.input.7day` plus `run_7day.pbs` is the **production** configuration the source namelist
asks for: the full 7 simulated days, the **adaptive** time step, hourly history, run as a chain of
6 restart segment(s) of 28 simulated hours each because a single job cannot hold it.

| | |
| --- | --- |
| Estimated wall clock, 7 days | **21.0 h** (0.9 days) on 1 A100(s) |
| Estimated per segment | 3.5 h; walltime requested 07:00:00 |
| History output | 169 frames x 1.43 GB = **241 GB** |

```bash
qsub run_7day.pbs      # segment 0; each segment resubmits the next
```

**The estimate is an extrapolation and the step count is not known in advance** — the adaptive
stepper has never been run at this resolution on this case. The first segment prints the mean dt
it chose and the mean s/step; rescale before committing to the rest of the chain. The derivation,
its assumptions and the disk and queue limits are in
`diagnostics/phase17_multires_20260920/RUNTIME_7DAY.md`.

## What has not been established

- **Nothing in this directory has been run.** There is no reference number for this resolution
  on any hardware, GPU or CPU, so a first run has nothing to be checked against except WRF's own
  stability.
- **Device memory is untested at this size.** This arm puts 249,001 columns x 60 levels on
  each A100. The build is `-gpu=mem:managed`, so exceeding the 40 GB card does not fail, it
  migrates -- the run gets slower instead of stopping, which is the failure mode that is easiest
  to misread as a port problem. Record `nvidia-smi` memory from the job log before interpreting
  any timing.
- **The RRTMG shortwave batch was tuned at 15,625 columns per rank.** `RRTMG_SW_COLMAX` is 16384
  (commit `287158b24`), measured optimal on A100 at the 5 km per-rank size and shown NOT to want
  raising toward device fill (`a7b593a3c`). At 249,001 columns per rank this arm stages in
  16 launch(es) per radiation call rather than 1. The measurement says the optimum is a
  column count near 16k rather than a share of the device, so 16384 should still be right here --
  but that is an extrapolation from two measured points, not a measurement at this size.
- **A CPU arm has not been run at this resolution.** The 1.397x figure for 4xA100 over a 128-rank
  Derecho CPU node is a 5 km result and does not transfer.
