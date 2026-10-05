# Phase 23: toward 1.90x vs 8 CPU nodes at 1 km (2026-10-04)

Goal: 1 km 8 A100 (2 nodes) from 1.82x to 1.90x vs 8 CPU nodes = about -9 to -10 ms/step (-4%).
Ocean target 0.2088 s (CPU 0.39676); coastal target 0.2163 s (CPU 0.41093). Base d87a3cd0: ocean 0.21763, coast 0.22534
(phase22 06_combined/RESULT.md, job 7706144).

## Base (do not modify)

| what | path |
|---|---|
| source tree = d87a3cd0 exactly (06_combined tree with the later glacier/Noah LSM edits reverted; verified vs 03 tree + nomalloc.patch) | `base/tree/WRFV4.8.0` |
| reference binary d87a3cd0 | `base/bin/wrf.exe` |
| sync-map profile of d87a3cd0 (ocean traced p1_n2, untraced p3_n2c, coastal traced p4_coast) | job 7708773, `prof/runs/7708773.desched1/<pass>/` (`traces/rank*.sqlite`, `analysis.txt`) |
| 5 km 7-day of d87a3cd0 vs the COMB2 reference | job 7708774, `logs/base_7day.log` |

d87a3cd0 is NOT installed and will not be: Noah-MP is being changed further in another session. Phase 23 tracks are
measured against d87a3cd0 and combined later.

## Tracks (one subagent each)

| track | lever (phase21 RESULTS.md §16, radprof/RESULT.md) | basis on 8a877747, ms/step |
|---|---|---|
| `tracks/T1_wsm6_async` | WSM6 chunk loop on one async queue, one wait | 371 syncs/step, 4.9 ms GPU idle |
| `tracks/T2_dyn_async` | async + batched waits: scalar advection/update, boundary routines, other dynamics regions | 153+107+225 syncs, 2.1+1.2+3.9 ms idle |
| `tracks/T3_raddrv_host` | host work after the every-step `radiation_driver` kernel (.f90 line 3144 in 8a877747) | 7 syncs, 1.5 ms idle |
| `tracks/T4_sw_datamove` | remove SW zero-fill/copy/transpose round trips (RRTMG SW) | 118 ms/call = 2.4 ms/step |

## Rules for every track

1. Work only inside your own `tracks/<name>/`. Make your tree with `cp -a base/tree tracks/<name>/tree`. Never edit
   `base/`, `infra/`, other tracks, the repo checkout, production arms (`real_case_*`), `real_case_multires_derecho_build`,
   or anything under phase22. Never touch Noah-MP sources (`phys/noahmp`, Noah-MP drivers, `module_sf_noahlsm.F`).
   No install, no git commit, no push. Do not delete files outside your track.
2. Scripts (copy into your track if you need to change them; otherwise use in place with `OUTDIR=<your track dir>`):
   * build: `qsub -v TREE=tracks/<name>[,TOUCH="phys/x.F"] -o tracks/<name>/logs/build.log infra/build.pbs` -> `tracks/<name>/bin/wrf.exe`
     (single core, develop queue; never compile on login nodes with -j > 1).
   * 5 km byte-identity gate (4 A100, 3 steps, history every step): `qsub -v ARMS_FILE=<abs arms.txt>,OUTDIR=<track> infra/gate.pbs`;
     arms format = `phase22_land_performance_20261003/06_combined/specs/gate.txt` (label | run dir | bin dir | env). Compare with
     `infra/cmp_wrfout.py DIR_A DIR_B`. Required: ocean and coast track vs base byte identical, coast track repeat byte identical.
   * timing A/B: `qsub -v GRID=1km,NG=8,SPEC=<abs spec>,ORDER="A B B A",CASES="ocean coast",OUTDIR=<track>[,KEEP=1] -l select=2:ncpus=64:mpiprocs=5:ngpus=4:mem=480GB -l walltime=02:00:00 infra/ab.pbs`
     (spec format = `06_combined/specs/ab.txt`; check the 2-node select line against `06_combined/logs/ab_1km8.log` / job 7706144's
     `qstat -xf` if unsure). KEEP=1 keeps wrfout for a 1 km byte-identity cmp. Also run 5 km / 2.5 km / 1 km 4 A100 (1 node) once the 1 km 8 A100 result is in.
     Metric = mean s/step of the 20-min window (first 3 steps dropped), palindrome repeats agree within ~0.7%.
   * 7-day 5 km: `qsub -v W=<abs track dir> infra/long_5km_7day.pbs` (expects `<track>/bin/wrf.exe`); pass = 43/43 byte identical
     to the COMB2 reference. Required for any track that is byte identical and gains; mandatory for async changes and any RRTMG SW
     change (short runs contain no cloudy SW g-point layers; clouds start near call 117).
   * profile: `infra/sync_sites.py RANK.sqlite [--marker PREFIX]`, `infra/halo_seq.py`, `infra/analyze_nsys.py PASS_DIR`. The default
     marker `module_diagnostics_driver_update_phys_fields_1264` may have a different line number in d87a3cd0; check the kernel names.
   * every PBS job: `-l job_priority=premium` (already in the scripts), account WYOM0247.
3. Acceptance: wrfout byte identical to d87a3cd0 (5 km gate ocean + coast, 1 km 8 A100 KEEP=1 run), repeat identical, 7-day 43/43.
   Bit-identity traps that bit earlier work: the backend fuses a multiply into an add within one basic block (FMA); keep products
   that must round separately in a separate loop/statement block; device libm differs from host libm; never let Codex add explicit
   copy/copyin data clauses (WRF runs `-gpu=mem:managed`); `-Minfo` cannot tell whether a copy fires at run time.
   Async-specific: a host read of managed data written by an async kernel needs the wait first; MPI halo packs read device buffers;
   queue numbers must be consistent between producer and consumer regions; prove each removed sync with repeat identity.
4. Codex may implement to a written spec (codex skill, confined to your track folder, never deletes); you must review its diff line by
   line and verify against the built binary and the gates.
5. Deliverable: `tracks/<name>/RESULT.md` (what changed, patch file `tracks/<name>/<name>.patch` vs base, build job/hash, gate jobs,
   A/B table with job IDs, 7-day job, verdict) and a short final report.
