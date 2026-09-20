# Phase 17 — porting the remaining surface_driver host loops

Branch `phase17_real_multi_resolution`. **Nothing here has been built or run.** The candidate
source, the patch and the scripts live in `patches/phase17_surface_driver_port/`; this directory
holds the build tree, the binaries, the run directories and the results, none of which are
tracked.

## The rule this phase works under

**The nine `real_case_*` arms are the baseline and do not change.** No port is installed in the
live tree until it has been A/B'd against the baseline binary, interleaved in one job on one
node, with bit-identity checked. That is the procedure that produced every attributable number in
phases 14, 15 and 16, and the reason those phases' percentages compound.

A 7-day production chain and a candidate A/B can run at the same time: the candidate build writes
only into this directory, never calls `stage_bins.sh`, and takes no arm `.job.lock`.

## Why surface_driver

Phase 15 action 3 ported one nest in it (`module_surface_driver.F:2832`) because the
unified-memory fault attribution named it as 15.9% of the residual CPU page faults, and stopped
there. Commit `1d5f40627` records the consequence plainly: **`surface_driver` is now the largest
single section at 23.95% of the step.**

The file carries 18 OpenACC regions in 7,791 lines. Of its 79 tile loops, 17 are on the GPU and
62 are on the host — but **most of those 62 are dead here**, sitting inside `CASE` arms for
schemes this configuration does not select:

| region | host tile loops | runs here? |
| --- | ---: | --- |
| Noah LSM | 9 | no (`sf_surface_physics=4`) |
| RUC / PX / CLM / CTSM / SSiB | 29 | no |
| MYJ / QNSE / GFS / MYNN / TEMF / IDEAL surface layer | 3 | no |
| Noah-MP | 10 | **yes** |
| sfclayrev | 1 | **yes** |
| common, before/between/after the selects | 10 | **yes** |

**21 live host tile loops.** Porting the dead ones costs compile time and risk for nothing, which
is the lesson phase 15 action 2 already recorded: *"Only the 5 nests of phy_prep_part2 that
execute in this configuration are ported, not all 78"*, and phase 14 reverted a whole-file port
of `advance_ppt` for the same reason.

## Candidates, ranked

| # | target | loops | state |
| --- | --- | ---: | --- |
| 01 | four elementwise loops: `ch=chs`, `vdfg=0`, `RAINBL=0`, the `Q2` cap | 4 | **patch written, not built** |
| 02 | the Noah-MP sea-ice / open-water blending block, HEAD 3524-3799 | 7 | needs a profile first |
| 03 | `RAINBL` accumulation, HEAD 1652 and 1688 | 2 | blocked: needs `drip_irrigation` and `channel_irrigation` as `routine seq` |
| — | urban, `slope_rad`, `distributed_ahe_opt`, fog deposition | 6 | guards are off in this configuration; do not port |

**Candidate 02 is the interesting one and it is not obviously worth doing.** `SEAICE == 0` at
every point of all three `wrfinput_d01` files, so those seven loops scan the whole tile every
step to take a false branch — the same shape of waste the lake model had. But they interleave
with `get_local_ice_tsk` calls, so this is not a directives-only change, and the saving is
unmeasured.

## Order of work

1. Let the baseline build finish and stage into the nine arms. That binary is the control.
2. **Profile it.** A fresh Nsight unified-memory pass at 2.5 km, with the fault instruction
   pointers resolved back to source lines, the way phase 15 did. The existing ranking was taken
   at 250x250x60 on a pre-phase-16 binary and its weights have moved.
3. Build candidate 01 and A/B it. Small expected effect; it also proves the harness.
4. Choose candidate 02's scope from the profile, not from the loop count.

**Do not skip step 2.** Phase 13 measured a group accounting for 55.3% of GPU page faults and got
3.6% of runtime for it; phase 14 measured five routines worth 0.10589 s of their own cost and got
0.15981 s of step. Fault rankings mispredict magnitude in both directions, so the profile picks
the target and the A/B sizes it.
