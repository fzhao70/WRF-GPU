# Phase 17 — the real case at three resolutions, 1 to 4 GPUs

Branch `phase17_real_multi_resolution`, opened 2026-09-20 off `phase16_async_overlap` at
`a0ca77806`. This file is the phase design. Nothing in it has been run.

## Why this phase exists

Every performance number this project has (phases 13-16, and the RRTMG column work) was measured
on one grid: **250x250x60**. The port's standing weaknesses are all size-dependent, and none of
them has been observed at a size where it would show:

- **Multi-GPU scaling is the open problem.** At 250x250x60, 2->4 GPUs is 1.376x and 1->4 is
  2.576x (64.4%), and phase 16 established that the async port did not move the 2->4 slope
  because it removed host- and launch-side stalls rather than anything about the halo. A 2x2
  decomposition of a 250x250 domain gives each rank 125x125 with `spec_bdy_width=15` — a large
  surface-to-volume ratio. **Sublinear scaling at that size may be a small-domain artifact
  rather than a property of the port**, and only a larger domain separates the two.
- **RRTMG `COLMAX` = 16384 was tuned at 15,625 columns per rank**, which is what a 250x250 domain
  on four ranks happens to give. Commit `a7b593a3c` measured that the optimum is a column count
  near 16k rather than a share of the device, and predicted 16384 would still be right at
  500x500 on four ranks (16,250 columns). **That prediction has never been tested.** The 1 km
  arms put 249,500-998,001 columns on a rank and stage in 16-61 launches.
- **Managed-memory behaviour is untested past 250x250x60.** The whole port rests on
  `-gpu=mem:managed`, and phases 14-15 showed that most of what it won came from stopping page
  migration rather than from moving arithmetic. A domain that does not fit a 40 GB A100 does not
  fail, it migrates — so the 1 km 1-GPU arm is the first place this port can be slow for a reason
  it has never had before.

## The arms

Nine, one binary, one statistic. 20 simulated minutes everywhere, adaptive stepping off, first 3
steps dropped, `radt=5` min so every arm has 4 radiation calls in its window.

| resolution | grid | dt | steps | GPUs | decomposition |
| --- | --- | ---: | ---: | --- | --- |
| 5 km | 250x250x60 | 40 s | 30 | 1, 2, 4 | 1x1, 2x1, 2x2 |
| 2.5 km | 500x500x60 | 20 s | 60 | 1, 2, 4 | 1x1, 2x1, 2x2 |
| 1 km | 1000x1000x60 | 8 s | 150 | 1, 2, 4 | 1x1, 2x1, 2x2 |

Case directories are `real_case_{5km,2.5km,1km}_derecho_{1,2,4}a100/`; the shared build is
`real_case_multires_derecho_build/`. Each arm's own README states what it assumes and what it
does not establish.

**The 5 km arms must be re-run on the phase-17 binary.** Their published numbers (1.00787 s/step
on 4xA100, job 7499011) are phase-13 measurements on a binary predating phases 14, 15 and 16.
Comparing them to a 2.5 km or 1 km number taken on this binary would attribute three phases of
port work to a change of resolution.

## Decisions taken, and their basis

- **dt/dx is held at 8.0 s/km** (40/5, 20/2.5, 8/1). The 5 km value is what the adaptive stepper
  settled on in production job 5938244; the other two are **scaled from it, not measured**. No
  adaptive run has been made at 2.5 km or 1 km on this case. If the real CFL limit is tighter at
  those resolutions the run blows up rather than merely running slowly. Establishing the adaptive
  step at each resolution is one short job per resolution and is the first thing to do if a run
  fails.
- **Fixed simulated interval, not fixed step count.** 20 minutes everywhere keeps the
  ordinary/radiation split measured identically at every resolution. The cost is 150 steps at
  1 km against 30 at 5 km.
- **One binary for all nine arms**, staged with its hash and checked at launch.
- **`nproc_x`/`nproc_y` follow the 5 km arms** (1x1, 2x1, 2x2) so the decomposition shape is the
  same function of GPU count at every resolution.

## Facts checked in the supplied inputs

- Both new domains are **entirely water**: `XLAND == 2` at all 249,001 (2.5 km) and 998,001
  (1 km) mass points, no other value present. Noah-MP (`sf_surface_physics=4`) and the lake
  model (`sf_lake_physics=1`) are configured but have nothing to act on, exactly as at 5 km.
- **`wrffdda_d01` is the 5 km file at all three resolutions** — 250x250, `DX=5000`, the same
  1,744,605,991-byte file dated 14 Sep in all three source directories. `grid_fdda = 0` so it is
  never opened. Every phase-17 run script refuses to launch if `grid_fdda` is set nonzero.
- `vario.txt` is readable in the new source directories (322 bytes, mode 0755), unlike the 5 km
  case where it was mode 0600. It is copied to each arm's `provenance/`. The custom output
  streams it defines remain **off**, because turning them on would change what a step costs.
- The source namelists differ from each other in exactly four lines: `e_we`, `e_sn`, `dx`, `dy`.
  Everything else — physics, `spec_bdy_width=15`, `specified=.true.`, `radt=5` — is identical.

## Production runs are a separate thing

The nine arms above are the **timing** configuration: 20 simulated minutes, fixed dt, one job per
arm. Each arm also carries `namelist.input.7day` and `run_7day.pbs`, which run the source
namelist's full **7 simulated days** with the adaptive stepper and hourly history, as a chain of
restart segments. Estimated cost, extrapolated from the one measured anchor and never verified at
these resolutions: **1.4 h** (5 km), **8.1 h** (2.5 km) and **64 h** (1 km) on 4 x A100, rising to
3.5 h / 21 h / 165 h on one. History output is 60 GB / 241 GB / 963 GB. Derivation, assumptions
and limits: `RUNTIME_7DAY.md`.

Do not read a scaling number off a 7-day job: with adaptive stepping the arms do not take the
same number of steps.

## Order of work

1. `bash real_case_multires_derecho_build/refresh_sources.sh`
2. `qsub real_case_multires_derecho_build/build_a100.pbs` (stages into all nine arms)
3. 2.5 km, 4 GPU first — the cheapest arm that is new in both grid size and per-rank column
   count. If it is stable, run the rest; if it blows up, the fixed dt is the first suspect.
4. 1 km, 4 GPU next, then the 2- and 1-GPU arms of each resolution, then re-run the three 5 km
   arms on this binary.
5. Only then compare. A scaling curve built from arms run on different binaries is not a scaling
   curve.

## What would make this phase succeed or fail

The phase answers one question: **does 2->4 GPU scaling improve when each rank has more work?**
At 5 km on 4 GPUs a rank owns 15,625 columns; at 1 km it owns 249,500, sixteen times as many,
with the halo growing only fourfold. If 2->4 stays near 1.376x at 1 km, the sublinearity is a
property of the port and phase 16's stage 1 (overlap the exchange with interior compute) becomes
the next thing to build despite measuring +1.5% at 250x250x60. If it approaches 2x, the 5 km
scaling number was a small-domain artifact and the project's scaling target was met all along at
the sizes that matter.
