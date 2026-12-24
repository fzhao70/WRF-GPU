# Phase 60 stage 13: documentation numbers and their records

2026-12-17. Documentation edits only (uncommitted): README.GPU.md, README.md, README_Build_Run.md,
README_Build_Run_Full.md, README_Run_From_Release.md, doc/README.cfbm. Record paths below are relative to
`diagnostics/phase60_cfbm_20261215/`. "git" = `git log` / `git diff` of the worktree.

## Numbers written, with their source
| Number / statement | Where written | Record |
| --- | --- | --- |
| commits 1b5cd3c75 (tag wrf-gpu-v4.8.1.1), bd49fae61, 8067a09a5, b856b6d0b; pushed to origin/phase60_cfbm; no tag contains b856b6d0b | GPU, Build_Run_Full, README.md | git (`git log -4`, `git branch -r --contains`, `git tag --contains`) |
| dates 2026-12-15/17 | GPU section title | stage1_case/RESULT.md (2026-12-15); git commit date of b856b6d0b (2026-12-17) |
| upstream fire_behavior `f456cd5f` | GPU (section, source table) | stage8_final/SUMMARY.md; commit bd49fae61 |
| 12 changed, 2 new files in phys/fire_behavior | GPU source section | git diff --name-status 1b5cd3c75 b856b6d0b -- phys/fire_behavior |
| 11 halo exchanges per step | GPU | stage8_final/SUMMARY.md |
| fire_output layout differs in attribute order only | GPU | stage12_speed1/RESULT.md section 1; commit b856b6d0b |
| configure option 86, nesting 1 | GPU, Build_Run_Full, README.cfbm | stage8_final/SUMMARY.md |
| 31 CFBM objects, 1656 accelerator regions (with WRF_CFBM=1, source b856b6d0b) | GPU | stage12_speed1/RESULT.md section 6 |
| 1075 compile lines, 1607 accelerator regions (without) | GPU | stage8_final/SUMMARY.md, RESULT.md section 1 |
| message "CFBM requires compilation with CMake" | GPU, Build_Run_Full, README.cfbm | stage1_case/RESULT.md 1.1 (start_em.F:2326; checked in tree) |
| CMake route has no OpenACC/GPU flags | GPU, Build_Run_Full, README.cfbm | PLAN.md "Facts already verified" |
| MAP_PROJ = 1, one fire domain, dt equal, num_tiles/tile_strategy equal, restart_interval = -1, interval_output multiple of dt; interval_output not checked | GPU, Build_Run, Build_Run_Full, README.cfbm | stage8_final/SUMMARY.md "Run"; stage1_case/RESULT.md 1.4 |
| hill 103x103x51, dx 50 m, dt 0.5 s, sr 4, fire grid 412x412 | GPU, Build_Run_Full | stage8_final/SUMMARY.md "Timing"; stage1_case/RESULT.md section 3 |
| reasonable_time_step_ratio = 11 (default 6, 10 s/km needed) | GPU, Build_Run_Full | stage1_case/RESULT.md "R1 first attempt" |
| switches WRF_CFBM_HOST, _LS, _PHYS, _COUPLING, _HALO, _OUTPUT | GPU, Build_Run, Build_Run_Full, README.cfbm | stage8_final/SUMMARY.md "Selectors"; stage12_speed1/RESULT.md section 1 (OUTPUT); names checked in source |
| without OpenACC every switch selects the host | GPU, README.cfbm | stage11_fixes/RESULT.md section 2 (F1b); stage12_speed1/RESULT.md section 1 |
| host path byte identical, stages 8, 11, 12 | GPU | stage8_final/RESULT.md 4; stage11_fixes/RESULT.md 3(b); stage12_speed1/RESULT.md G4 |
| 10634 burning cells; 1 GPU = 2x2 = 1x4 = 4x1; 4 tiles = 1 tile; restart at 300 s | GPU | stage8_final/SUMMARY.md, RESULT.md 6-7 |
| 1, 2, 4, 8 ranks (412x412); 1, 4, 8 ranks (1612x1612); 8 A100 on two nodes | GPU | stage9_scale/RESULT.md FINAL "Identity" |
| <= 2 ULP winds; area 6-7 digits; heat 5-6 digits; 1200 steps; spikes ~1e-2 | GPU | stage8_final/SUMMARY.md "Gates", defect (4) |
| rain wetting over 60 min; sr 2 and 10; dt 0.25 s; periodic; boundary stop; 14 error paths; 60-min strong fire in the 1-ULP envelope | GPU | stage9_paths/RESULT.md tests 2, 4a-4e, 5, 6a, 6d, 6e, 7, F7 |
| 29 option runs; 1, 4 and 8 A100 | GPU | stage12_speed1/RESULT.md G2, G3; commit b856b6d0b |
| upstream tests 90/90, 95/95, GNU 90/90 + 4/4, 95/95 + 8/8, byte identical to base | GPU | stage12_speed1/RESULT.md G5 |
| block 0.900/3.505/1.763/2.304 -> 0.690/2.839/1.598/2.042 ms; write 351/904/322/931 -> 80/306/61/315 ms; median step 0.0328/0.1920/0.0327/0.0729 s | GPU timing table | stage12_speed1/RESULT.md section 5 |
| whole step 0.0354/2.964/0.0401 (1 A100), 0.0345/0.832/0.0394 (4 A100), binary of bd49fae61 | GPU | stage8_final/SUMMARY.md "Timing" (RESULT.md 9: 0.03539, 2.96394, 0.04006, 0.03448, 0.83187, 0.03939) |
| fire cost 4.20 / 1.15 / 0.40-1.29 ms (1612x1612, 1/4/8 GPUs), 1.02 / 0.84 / 1.58-1.79 ms (412x412) | GPU | stage9_scale/RESULT.md FINAL "Timing" (8-GPU ranges = run and repeat) |
| +768 / +512 MiB per GPU (1612x1612, 1/4 GPUs); 3224x3224, sr 8, 8819 MiB on 1 A100 | GPU | stage9_scale/RESULT.md FINAL "Memory" |
| wrfout +1.0-1.1 s on hill_big; unchanged by speed batch 1 | GPU | stage9_scale/RESULT.md FINAL "Output steps"; stage12_speed1/RESULT.md section 5 |
| periodic 1x4 not decomposition invariant with the fire off | GPU | stage9_paths/RESULT.md F3 |
| fuel moisture stops when T2 or PSFC = 0 | GPU, Build_Run_Full, README.cfbm | stage8_final/SUMMARY.md defect (2); stage7_options/RESULT.md F2 |
| fast sweeping: a few ULP at the first call, not bit for bit across layouts | GPU, README.cfbm | stage8_final/SUMMARY.md defect (5), RESULT.md F5 |
| perimeter ignition stops at initialisation; fire grid does not wrap | GPU, README.md, README.cfbm | stage9_paths/RESULT.md test 1, test 4 code note |
| num_tiles = 4 about +0.06 s/step | GPU | stage9_scale/RESULT.md (hill, 1/2/4 GPUs) |
| 21-variable fire_output (output_level > 0) not run | GPU | stage12_speed1/RESULT.md section 7 |
| items 4-8 not done; block about 0.27 ms / 1.9 ms; narrow band; six wrfout fields (O3) | GPU | stage10_speed/SPEED_PLAN.md ranked plan row 7, class c table; stage12_speed1/RESULT.md section 7 |
| FIO-F-219; unallocated msg still in host Calc_tend_ls | GPU | stage7_options/RESULT.md F1; level_set_mod.F90:1144 in the tree |
| negative heat flux at a new cell; ignition outside silent; fire_upwinding_reinit not validated | GPU | stage9_paths/RESULT.md F5, F6 |
| nvfortran 25.9 host -O2 VALUE/inliner defect; repro/r4.F90 | GPU | stage11_fixes/RESULT.md section 1 |
| tested on A100 only | Build_Run, Build_Run_Full, README.cfbm | all stage records (Derecho A100 only) |

## Inconsistencies seen in the records
- SPEED_PLAN.md: the ranked table ends at 0.27 / 1.9 ms (item 7); the "Floor" paragraph says "The plan reaches about
  0.28 ms" (item 5 value). The docs use the table value.
- Accelerator regions with CFBM: 1659 (stage 8, source of bd49fae61) and 1656 (stage 12 clean build, source of
  b856b6d0b). The docs give 1656 (latest source).
- `num_tiles = 4` cost: stage 8 SUMMARY 0.065-0.07 s/step, stage 9 about 0.06 s/step (hill) and +0.053 at 8 ranks.
  The docs give stage 9.
- stage8_final/SUMMARY.md still lists "periodic domains" and "more than one node" as not tested and says "not
  committed"; stage 9 later tested both, and the work was committed. The docs follow the later records.
