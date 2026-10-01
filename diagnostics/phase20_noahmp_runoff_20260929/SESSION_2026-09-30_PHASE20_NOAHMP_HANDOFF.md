# Phase 20 Noah-MP handoff (2026-09-30)

Start here for the Noah-MP option work. Detail and all measurements: `RESULTS.md` in this folder.
Branch `phase20_whole_fix` (pushed; another session's "whole fix" work shares it - never commit its files).

## 1. State

| item | state |
| --- | --- |
| Stage 07: `opt_runsrf`/`opt_runsub` 1,2,4,5,7,8 (+`opt_infdv` 0-3) on GPU; VIC (`opt_runsrf=6`) CPU only; STEPWTD restart fix | committed `8df7c9a2d`, pushed |
| Stage 08: `opt_rad` 1,2,3 on GPU (one line in `NoahmpGpuCapable`) | committed `66ffd0535`, pushed |
| README: phase-20 section, VIC reason (README.GPU.md §5a), GPU sizing table, UW banner | committed `9ef3e6074`, `4acbe6483`, `f9c086ac3`, pushed |
| **Stage 09 (in progress): `opt_tksno` 2-5, `opt_btr` 2-3, `opt_inf` 2, `opt_stc` 2-3, `opt_gla` 2, `opt_rsf` 2-4, `opt_snf` 2-5** | Codex running on track `tracks/OPTS`; 17 CPU refs queued |
| Production (`real_case_multires_derecho_build`) | production is `65f32017` (B10, another session, `441e3873d`); its Noah-MP sources are stage 06 (checked `build/.../NoahmpGpuDriverMod.F90`), so **stages 07-09 are NOT in it**; their install is DEFERRED by the user |

**User decisions (binding):**
- After the seven options of stage 09, **port nothing else in Noah-MP** (no opt_alb/scf/compact/sfc/crs/frz, dveg,
  crop, irrigation, tile drainage, wetland, urban, glacier, sea ice, MODIS).
- Gate = GPU vs GPU (byte identity / <=1 ULP vs the previous GPU build) + repeat identity; accuracy vs CPU judged by
  48 h against pristine WRF 4.8.0 (ifort, 128 ranks) with a per-option 1-ULP chaos floor. GPU and host Noah-MP
  cannot be bit-identical (host vs CUDA fp32 libm differ; canopy solver amplifies) - see RESULTS.md.
- VIC stays on the CPU (fp32 cancellation in the upstream formula).
- Production install waits until the other session's work on this branch is settled and the 1 km chain arms carry
  `HOLD_BINARY`; `refresh_sources.sh` builds from committed HEAD and refuses a dirty tree.
- Do not submit jobs for documentation-only questions (the GPU sizing table was built from existing data only).
- Commit/push only the user's own phase-20 files; check `git diff --cached --name-only` before committing.

## 2. Running when this was written

- **Codex** on `tracks/OPTS/tree/WRFV4.8.0` (prompt `tracks/OPTS/codex/codex_prompt_opts.txt`). Its last message
  goes to the old session scratchpad
  `/glade/derecho/scratch/fzhao/tmp/claude-35686/-glade-derecho-scratch-fzhao-WRF-GPU-WRFV4-8-0/c5011b90-f05e-4574-96f1-a8b735e4830a/codex_last_opts.txt`
  (stdout `codex_stdout_opts.txt` there). Check `pgrep -af "codex exec"`. Its audit script: `tree/.../opts_audit/`.
- **17 CPU reference jobs** (develop queue), list in `arms/opts_cpu_jobs.txt`, outputs `verify48/cpu_<opt><val>/`
  (`tksno2..5 btr2 btr3 inf2 stc2 stc3 gla2 rsf2..4 snf2..5`). Script `infra/run_cpu_ref.pbs`
  (`NMEXTRA=opt_x=v` sets any `&noah_mp` key).

## 3. Next steps for stage 09

1. **Verify Codex** (never trust its report):
   - deletion check: `cd tracks/OPTS/tree/WRFV4.8.0 && find . -type f | sort | comm -23 ../../codex/codex_manifest_opts.txt -`
     (ignore .o/.mod/.tmp.f90); restore from `../../codex/codex_backup_opts_src.tar.gz` if needed;
   - diff every changed source against the RAD track (`tracks/RAD/tree/WRFV4.8.0`); host (non-Gpu) Noah-MP files must
     be unchanged; predicate: exactly the seven ranges; nothing else enabled;
   - read its "values left excluded" section.
2. **Build**: `qsub -v TRACK=OPTS infra/build_tree.pbs` (from this folder) -> `tracks/OPTS/bin/`.
3. **Gates** (runner `infra/run_arms.pbs`, arms files in `arms/`, see `arms/rad_*.txt` for the format):
   - water 5 km vs production COMB2 byte identical (`cases/water5km`, copy `arms/rad_water.txt` with the OPTS bin);
   - defaults on land byte identical to the RAD build `tracks/RAD/bin` (d5c1a4c7) - one step on `cases/land5km_wet_rst33`;
   - for each of the 17 values: one step GPU vs `NOAHMP_GPU_FORCE_HOST=1` on `cases/land5km_wet_rst33` (+1-2 GPU
     repeats); confirm GPU differs from host (really on the device); compare with the default's level
     (TSK ~264 ULP; `records/opt_rad_one_step_*.txt` has the format);
   - coverage caveats: July case, no frozen soil (opt_inf 2 is inert) and no glacier columns (opt_gla 2 is inert on
     the GPU anyway: glacier tiles go to the host) - say so in the results.
4. **48 h accuracy**: GPU `g48_<opt><val>` on `cases/land5km_wet` and chaos floors `p48_...` on
   `cases/land5km_wet_pert` (T48 override string in `arms/rad_g48.txt`), then
   `OPTS=33,<opt><val>,... CPU_FLOOR=0 python3 infra/verify48.py --pert cases/land5km_wet_pert/runs/7648388 <pert runs> -- cases/land5km_wet/runs/7646124 <gpu runs>`
   (the 3/3 base GPU run is 7646124, its floor 7648388; CPU base `verify48/cpu_r33`). Limit so far:
   `err <= 1.10 x max(base, floor)`; accepted band 1.11-1.47x with single-realization floors (runoff, opt_rad).
   Use `/glade/u/apps/opt/conda/envs/npl/bin/python`; the verifier needs a compute-sized memory budget only per field.
5. **Performance**: mean/median step of each 48 h GPU run (`Timing for main` in `rsl.error.0000`, drop 3 steps) vs
   the default GPU run (0.1182 s mean / 0.0971 s median) and vs its CPU reference (`rsl.out.0000`; default 0.2020 s).
6. **Commit** as carrier stage `patches/noahmp_gpu_port/09_*.patch` (diff RAD -> OPTS for Noah-MP sources, test-apply
   with `patch --fuzz=0 -p0` on a copy of the RAD tree), update `SHA256SUMS.txt` (patch hashes + live sources, verify
   with `sha256sum -c` against the OPTS tree), carrier README, README.md phase-20 table, RESULTS.md; `git add -f` the
   records under this folder; push `phase20_whole_fix`.

## 4. Facts worth knowing

- Tracks here: RUNOFF (stage 07, e02e3bb6), RAD (stage 08, d5c1a4c7), OPTS (stage 09); diagnostic-only: NOFMA,
  DBLM, DBLMS, TRACE (host-vs-GPU libm investigation; not for installation).
- Land test cases: `cases/land5km` (dry), `land5km_wet` (snow melt), `land5km_wet_rst33` / `_rst55` (restart at
  01 UTC from host spin-ups; restart needs the colon-named link), `land5km_wet_pert` (THM/T +-1 ULP), `water5km`.
- Performance on land (5 km, 4 A100): 1.71x a 128-core CPU node (water 2.57x); Noah-MP ~37 ms/step for 62k columns.
- Traps: `mpiexec` inside `while read` eats stdin (`< /dev/null`); `-Mnofma` is host only (`-gpu=nofma` device);
  perturbing T is inert (THM is the prognostic); main CPU queue can wait hours for exclusive nodes - develop runs at
  once; the CPU build writes no HFX/LH/SMOIS (use QFX, ACHFX/ACLHF, SH2O); one-step tests on a dry case exercise no
  surface runoff; `wtddt` changes the MMF cold-start state.

## 5. Update: Codex finished (2026-09-30)

Its final report is saved as `tracks/OPTS/codex/codex_last_opts.txt`. Not yet verified: start at section 3 step 1.

## 6. Stage 09 closed (2026-09-30, later)

Codex work verified (source checks, RESULTS.md "Soil and snow options"); built (`d219e42b`); one-step and water
gates PASS; committed as carrier stage 09. The 48 h accuracy test was NOT run: the user stopped the Noah-MP work
here and it is recorded as future work in README.GPU.md. **The Noah-MP port is finished; port nothing else.**

## 7. Installed (2026-10-01)

Production is `7f5b7c88` (B10 + stages 07-09), staged into all arms; record `records/install_7f5b7c88.txt`.
