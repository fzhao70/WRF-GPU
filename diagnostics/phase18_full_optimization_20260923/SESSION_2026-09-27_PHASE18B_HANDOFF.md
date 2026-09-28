# Phase 18b handoff — 2026-09-26 to 2026-09-27

**Start here.** Supersedes `SESSION_2026-09-26_PHASE18_HANDOFF.md` for current state (that file keeps
the phase-18 traps, §5, and harness notes, §6). The measured record is `PHASE18_LESSONS_AND_PLAN.md`
§13 (13.1–13.6).

## 1. State
* Branch `phase18_full_optimization`: `24e48c54c` (CDD + HRD + SER + RAD13) and the H2 commit on
  top. Model sources equal track `FINAL3` (`wrf.exe` `75d1f935`).
* 4xA100 mean step vs N16 (same-job A/Bs 7621399/400/401): 5 km 0.16112 -> **0.11719 s (-27.3%)**,
  2.5 km 0.32711 -> **0.23642 s (-27.7%)**, 1 km 1.0643 -> **0.8026 s (-24.6%)**; wrfout
  byte-identical to N16 in all three and over the 7-day 5 km run (43/43, job 7621402, wall 2,012 s;
  CPU node 3,482 s). 5 km mean step is 1.83x the 128-core CPU node.
* Production: `real_case_multires_derecho_build/` rebuilt from `5b5acd1d0` (all 2,020 sources equal
  FINAL3; the four submodule files set by hand, recorded in `provenance/SOURCE_REFRESH.txt`), clean
  build 7622033, `wrf.exe` **`d548df21`**; A/B 7622034: wrfout byte-identical to FINAL3, 0.11750 vs
  0.11728 s. Staged into 8 arms (each keeps `bin/prev_c43dbbe4/` and `bin/prev_adf15847/`); previous
  trees kept as `build.c43dbbe4/`, `bin.c43dbbe4/`. `real_case_1km_derecho_4a100` stays
  held on `adf15847` (its 7-day chain is at segment 5 of 14 on it) — decision still open.
* Submodule carriers: `patches/noahmp_gpu_port/` stages 01–05 (`sha256sum -c
  patches/noahmp_gpu_port/SHA256SUMS.txt` must pass); YSU unchanged
  (`patches/ysu_pool_slot_first/`).

## 2. Acceptance rule (owner, 2026-09-27)
First-order difference <= 1 ULP on every WRF-facing output of a call (double-call oracle on
identical inputs), same-binary repeat identity, 7-day PASS. "Identical with FMA contraction off +
7-day PASS" is not evidence of it: the fused SW solver (4,068 ULP) and staged YSU (`delta` 2 ULP)
both had it and both failed. Report ULPs, never `maxabs`.

## 3. Rejected / kept for a retry
* `tracks/YSU_intracol` (staged YSU; -2.6/-4.7/-4.3%): retry must make `delta` (`bl_ysu_col`
  line 1116) round exactly as the N8 kernel does. Oracle: `tracks/YSU_oracle` (v3, `parse_ulp.py`).
* `tracks/RAD_density` rad2/rad3 total-sky fused SW path: retry must keep the cloudy optics,
  `reftra_sw` and the combine loop evaluated as in `spcvmc_sw_gpt`. Oracle: `tracks/RAD_oracle`.
* TH2 on the device: passes (1 ULP) but inside noise; not taken.

## 4. Traps found in 18b
1. A 25 h run's last wrfout holds 2 frames and a 7-day run's holds 4: whole-file `cmp` across run
   lengths always says DIFFER. Compare frame by frame (`tracks/RAD_density/frame_cmp.py`).
2. nsys `All event sources failed`: see trap 7.
3. `qstat -u` can omit a just-submitted job; a watcher that loops on `qstat -u` exits early. Loop on
   `qstat -x <id>` state `F`.
4. The permission classifier blocks overwriting live source files without explicit owner approval
   in the conversation.
5. `measure/ab/ab_job.pbs` checks identity only against S2; `cmp` candidate vs N16 yourself.
6. **`build_a100.pbs` ends by calling `stage_bins.sh`, which copied into all 9 arms, including the
   held 1 km arm** (build 7622033 overwrote its `adf15847`; restored from `bin.adf15847/` before any
   run). `stage_bins.sh` now skips an arm that has a `HOLD_BINARY` file;
   `real_case_1km_derecho_4a100/HOLD_BINARY` is set. Also found: every other arm's
   `bin/prev_adf15847/` actually held `c43dbbe4` since 2026-09-26; now corrected.
7. nsys N2 fails with "All event sources failed" whenever it runs at the same time as another nsys
   job (4 of 4 concurrent runs failed, 2 of 2 solo runs passed). Run profiling jobs one at a time.

## 5. Next steps (ranked from the N16/ALL fault traces; the FINAL3 re-profile is jobs 7621649/50)
See `PHASE18_LESSONS_AND_PLAN.md` §13.5 and the FINAL3 budget in `measure/nsys/results/`.
