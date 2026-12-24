# Phase 61: integration branch `phase61_integration` (Morrison mp_physics = 10 + CFBM ifire = 1 on gpu-porting)

2026-12-19. Worktree `/glade/derecho/scratch/fzhao/WRF-GPU/phase61_wt`, branch `phase61_integration` (local only, no
upstream tracking, nothing pushed). Paths are relative to this folder unless absolute. Not installed, not merged into
`gpu-porting`.

## 1. Branch and commits

| commit | what |
|---|---|
| `5d92efebf` | base: `origin/gpu-porting` (fetched 2026-12-19) |
| `cd37d79fa` | `git merge --no-ff origin/phase58_morrison_mp` (`1986c407a`, 6 commits): "Merge phase58_morrison_mp: Morrison mp_physics=10 on the GPU". No conflicts. 5 files: `dyn_em/solve_em.F`, `phys/Makefile`, `phys/module_mp_morr_two_moment.F`, `phys/module_physics_addtendc.F`, `phys/module_radiation_driver.F` |
| `210c10f32` | "Phase 61: CFBM (ifire = 1) on the GPU; phys/fire_behavior submodule at the fzhao70 fork": WRF-side files of `1b5cd3c75..b757c9a8f` (`Makefile`, `clean`, `configure`, `dyn_em/Makefile`, `dyn_em/module_first_rk_step_part1.F`, `frame/Makefile`, `phys/Makefile`), `.gitmodules` url, gitlink `phys/fire_behavior` = `605c993d3` |
| `7ac78ad06` | "Phase 61: documentation for Morrison and CFBM on the integration branch": README.md, README.GPU.md, README_Build_Run.md, README_Build_Run_Full.md, README_Run_From_Release.md, doc/README.cfbm, the 21 `diagnostics/phase60_cfbm_20261215/**/*.md` records |
| (records commit) | this file |

**How CFBM was brought in.** `phase60_cfbm` (`b757c9a8f`) sits on the release commit `1b5cd3c75` (submodules made
in-tree), which is never merged into `gpu-porting`. So no branch merge: `git diff --binary 1b5cd3c75 b757c9a8f -- .
':(exclude)phys/fire_behavior'` was applied with `git apply --3way`, code files first (commit `210c10f32`), docs and
records second (commit `7ac78ad06`).

**Conflicts.**
- Code: none. `phys/Makefile` (touched by Morrison, the release commit and phase 60) applied cleanly: the phase 60 hunks
  (`CFBM_MODULES`, `cfbm` target, CFBM prerequisites) are in places the other two do not touch; the release commit's
  change to the `submodules` target (dropping `git submodule update`) is not in the patch, so the gpu-porting text
  stays. `git diff origin/gpu-porting -- phys/Makefile` = Morrison's 2 lines + the 67 phase 60 lines.
- `README.GPU.md` (section "Noah-MP and MMM physics sources"): the phase 60 text described the release-line layout
  ("ordinary directories ... until 2026-12-01", "the build does not call git"). Resolved by hand: MYNN-EDMF, MYNN-SFC,
  TEMPO, GFL remain submodules; `phys/fire_behavior` is a submodule at the fork; table with the fork commit.
- `README_Run_From_Release.md`: phase 60's line was written against the release-line text ("ordinary directories").
  Kept gpu-porting's submodule text and added one line on the fork.
- `README.md`, `README_Build_Run*.md`, `doc/README.cfbm` applied cleanly; then edited so the text is true on this branch
  (branch `phase61_integration` instead of `phase60_cfbm`; Morrison rows; sections "Phase 58" and "Phase 61" in
  README.GPU.md; build region counts of this branch). Morrison's branch had no README text. The ifire = 2 model is
  called WRF-Fire throughout (0 "SFIRE" in README*.md and doc/README.cfbm).

**Check that nothing of the release commit came in** (step 5): `git diff origin/gpu-porting --stat` = 40 files: the 5
Morrison files, the 7 WRF-side CFBM files, `.gitmodules`, the gitlink `phys/fire_behavior`, 6 docs and 21 phase 60
records (`*.md`). `git diff origin/gpu-porting -- .gitattributes LICENSING.md phys/MYNN-EDMF phys/MYNN-SFC phys/TEMPO
phys/GFL .ci` = 0 lines; `git ls-files -s` shows all 6 submodules as gitlinks (mode 160000; MYNN-EDMF `8f8e8b59`,
MYNN-SFC `b66187f5`, TEMPO `881614f6`, GFL `873b4146`, hpc-workflows `043a4b67` unchanged); `phys/fire_behavior` has
no tracked files in the superproject; `.gitmodules` differs only in the fire_behavior url; README_Run_From_Release.md
+2 lines (fork note), none of the release-only text (export-ignore, ordinary directories).

## 2. Fork `fzhao70/fire_behavior`

Local repository `/glade/derecho/scratch/fzhao/WRF-GPU/fire_behavior_fork` (clone of https://github.com/NCAR/fire_behavior.git;
remotes: `upstream` = NCAR (fetch), `origin` = git@github.com:fzhao70/fire_behavior.git, not pushed). Branch `wrf-gpu`
from `f456cd5f0`, then `git format-patch --relative=phys/fire_behavior 1b5cd3c75..b757c9a8f -- phys/fire_behavior`
applied with `git am` (author and committer Fanghe Zhao; messages kept; each already ends with a Co-Authored-By line):

| fork commit | phase 60 commit |
|---|---|
| `85c46ed` | `bd49fae61` Phase 60: CFBM (ifire = 1) on the GPU |
| `023e901` | `8067a09a5` Phase 60: CFBM host-only build fixes; path, scale and speed records |
| `605c993d311885f8855ba25e519e6c218d3f4fcc` (head) | `b856b6d0b` Phase 60: CFBM speed batch 1 |

`e09e00085` and `b757c9a8f` have no `phys/fire_behavior` part (skipped). Verified: tree of `wrf-gpu` = `1f410decb` =
`b757c9a8f:phys/fire_behavior`; tree of `f456cd5f` = `a4a15394a` = `1b5cd3c75:phys/fire_behavior`. 14 files (12
changed, 2 new). No README commit (upstream README.md is 6 lines, no natural place). On GitHub (2026-12-19,
`git ls-remote`): the fork exists, `develop` = `f456cd5f`, no `wrf-gpu` yet.
To publish: `git -C /glade/derecho/scratch/fzhao/WRF-GPU/fire_behavior_fork push origin wrf-gpu` (must come before
`phase61_integration` is pushed, or a recursive clone cannot fetch `605c993d`).

**Submodule in the worktree.** The gitlink was set with `git update-index --cacheinfo 160000,605c993d...,phys/fire_behavior`
and the working copy filled with `git -c protocol.file.allow=always -c submodule.phys/fire_behavior.url=<local fork>
submodule update --init phys/fire_behavior` (one-off `-c`; the shared `.git/config` was not changed and still names
NCAR, which the other worktrees use). The submodule's git dir is per worktree
(`.git/worktrees/phase61_wt/modules/phys/fire_behavior`), remote `origin` = the local fork path. The other four
submodules were filled with `git submodule update --init` from GitHub. The build step that runs git
(`phys/Makefile` `submodules`: `git submodule update --init --recursive` whenever a link is missing, which is every fresh
build since it tests `run/NoahmpTable.TBL` relative to `phys/`) checks out the gitlink commit: in `phase61_wt` that commit
is local, so no network is used; in the build copies git is masked (`nogit/git`, exit 99; 16 masked calls logged in
`logs/git_calls.log`), as in phase 60. **For a user cloning from GitHub:** `fzhao70/fire_behavior` must be public and
carry `wrf-gpu` (or any ref containing `605c993d`); `git clone --recurse-submodules` or
`git submodule update --init --recursive` then fetches it. A checkout that already has the submodule from NCAR needs
`git submodule sync phys/fire_behavior` first (its configured url is NCAR).

## 3. Builds (step 6)

`build_cfbm.pbs` = copy of phase 60 `stage8_final/build_cfbm.pbs` (changes: paths, job name, `sync_tree.sh` copies the
`phase61_wt` worktree with the submodule contents and without any `.git`, 31 CFBM objects expected, the masked git's
"Error 99 (ignored)" excused like production's "Error 128"). A100, configure 86/1, `./compile -j 1 em_real`, then
`em_les` in the same tree; nothing staged into production. Develop queue, 1 GPU, account WYOM0247 (as phase 60).
Source: HEAD `210c10f32` (code commit) + the docs of `7ac78ad06`, then uncommitted (`build_*/WRF/SOURCE_STATE.txt`;
READMEs only, not compiled).

| | build_off (job 8600582) | build_on, `WRF_CFBM=1` (job 8600583) |
|---|---|---|
| result, em_real wall | BUILD OK, 4301 s | BUILD OK, 4673 s |
| `bin/wrf.exe` sha256 | `09117a864fa201709902976c86151281b54a151aef042dfedeff476ce707dc5d` | `aa72d41771698333639dfa64662539e8c4c6b63406124467d96c8493ff5cf736` |
| `bin/real.exe` | `765255f75147ac05c57cc92d69b374e5649bc47e72e9f3657b80c6f73e5d6a9c` | `1a95170b7f811c6622b1bb1ee411d39a219a3eed8622902c15eff9a850363e93` |
| `bin_les/wrf.exe` | `7d69bc30d3116411a3bbef121ba0bca37c9ae62398313c7134a2ccaf0c70c2f5` | `c78d9e94506d05c8773b92e6ec145c0fe6ada011f76ca4d5f9f74d8fc92afd18` |
| `bin_les/ideal.exe` | `e9cfd51e0a7a0e41a6880afee017e1f70379b4a1fce16821236ccb47f4c6a7b6` | `655b0a9587375558bdffeb2b0c50d83177dae37a3c9f232b2b168747b25f3790` |
| accelerator regions | **1618** | **1667** |
| compile lines (`time mpif90`) | 771 | 802 (+31 CFBM objects) |
| CFBM objects / state_mod symbols in wrf.exe | 0 / 0 | 31 / 557; 941 compile lines with -DWRF_CFBM |
| NVFORTRAN-W/S/F lines | 0 (build uses -w) | 0 |
| device code | sm_80 only; ldd clean | same |

**Region counts.** Expected off = gpu-porting 1607 (phase 60 `build_off`, release base, same code) + the Morrison
delta. Per object (`infra/regions_per_object.py`, phase 58 T_A45B incremental build log vs the phase 60 build_off log):
`module_mp_morr_two_moment.o` 0 -> 10, `module_physics_addtendc.o` 6 -> 7, all other recompiled objects equal
(`module_radiation_driver.o` 50, `module_cumulus_driver.o` 4, `solve_em.o` 0): 1607 + 11 = 1618 = measured. On = 1618 +
49 (phase 60: 1656 - 1607) = 1667 = measured. Checked on these builds' own logs: build_off vs phase 60 build_off per object
differs only in those two objects; build_on adds exactly the 9 CFBM objects with regions (level_set_mod 20, wrf_mod 11,
fmc_wrffire_mod 5, fire_physics_mod 4, fire_output_d_mod 2, ignition_line_mod 2, mpi_dev_mod 2, ros_wrffire_mod 2,
fire_driver_mod 1 = 49).


## 4. Gates (step 7)

Jobs in `jobs.txt` (names p61_*; account WYOM0247, premium). Large outputs of these runs were deleted after comparison;
every run keeps rsl files, namelists, `out.md5` (md5 of every wrfout / fire_output), and the comparisons are in `cmp/`.
Python `/glade/u/apps/opt/conda/envs/npl-2025b/bin/python -I`. Scripts in `infra/` are copies of the phase 58 / phase 60
scripts (header of each names its source and the changes); inputs `inputs/hill` (phase 60 stage11_fixes copies, sha256
in `inputs/hill/SHA256SUMS`) and `inputs/les` (release demo copies).

| gate | runs (dir) | reference | result |
|---|---|---|---|
| **G1** Morrison unchanged, 5 km | `runs/g12_8601688/s1` (job 8601688, `infra/g12_5km.pbs` -> `infra/gate5.pbs`): `morr_wet_coast_off`, `morr_wet_ocean_off` (mp 10, 600 s, history 40 s, 4 A100) | phase 58 step 13 T_A45B runs `phase58_wt/.../runs/step13_8586184/gate9/gate_8586184/morr_wet_*_a45b` | **PASS**: 2/2 files byte identical each; QN_NONZERO yes (ice, snow, rain, graupel numbers) |
| G1 non-Morrison 5 km | `runs/g12_8601688/s2`: `ocean_off` (production physics), `coast_off`, `thom_off` (mp 8), `kf_ocean_off` (cu 1), 120 s | phase 56 4.8.1 base `phase56_wrf481/gates/8311625/<arm>_n`; KF: phase 58 `runs/gate_8565827/kf_ocean_b` | **PASS**: 4/4 byte identical |
| G1 CONUS | `runs/conus_8602073` (job 8602073, `infra/conus.pbs`, 6 km 1 h, 8 A100, quilted): `morr_off`, `kfmorr_off` | expected wrfout md5 sets of T_A45B (phase 58 step 13): Morrison `bf73ccf0d766`, Morrison + KF-Eta `48c36563024f` | morr_off **PASS** (`bf73ccf0d766`, QN_NONZERO yes, 72 steps, mean 0.2522 s/step); kfmorr_off **PASS** (`48c36563024f`, mean 0.2792 s/step) |
| **G2** CFBM build, ifire = 0 = no CFBM | the same arms with build_on: `morr_wet_*_on`, `ocean_on`, `coast_on`, `thom_on`, `kf_ocean_on`, CONUS `morr_on`, `kfmorr_on` | the build_off runs | **PASS**: 5 km 6/6 pairs byte identical (and = the G1 references); CONUS morr_on `bf73ccf0d766` = morr_off; kfmorr_on `48c36563024f` = kfmorr_off |
| **G3** CFBM unchanged, device path | `runs/8600633` (1 GPU): D1 (default 420 s), sD1 (strong 600 s = 1200 steps), rwD (strong, restart write at 300 s), rrD (restart at 300 s); `runs/8600634` (4 GPU 2x2): D4, sD4, rwD4, rrD4 | phase 60 stage12 device runs (`phase60_wt/.../stage12_speed1/runs/8572802`, `8572803`, `8572804`, `8572805`: binary build_s1 255b16a0) | **PASS**: every wrfout and fire_output file byte identical (D1 15/15, sD1 21/21, rwD 21/21, rrD 10/10, D4 15/15, sD4 21/21, rwD4 21/21, rrD4 10/10; `cmp/g3_*_vs_p60.txt`); md5 sets as phase 60 (D1 4040c73d3046/b8886b1b157b, sD1 34c402ff1313/16c181efb979, D4 b19ad500cea3/b8886b1b157b, sD4 c44284ccc32a/16c181efb979) |
| G3 restart | rrD vs sD1, rrD4 vs sD4 (common frames 360-600 s) | the uninterrupted run | **PASS**: every variable of the 5 wrfout and 5 fire_output frames bit identical (`cmp/g3_rrD_vs_sD1.txt`, `cmp/g3_rrD4_vs_sD4.txt`; file bytes differ only by the START_DATE attribute, as in phase 60) |
| G3 host path | `runs/8600633/hH` (`WRF_CFBM_HOST=1`, default 420 s, 1 GPU; 4 host selector lines per rank) | phase 60 stage12 `runs/8572806/hH` | **PASS**: 15/15 files byte identical (`cmp/g3_hH_vs_p60.txt`); 2.95 s/step |
| **G4** release demo | `runs/les_8600632` (`infra/run_les.pbs`, em_les 40^3, 10 min, 1 A100), bin_les of build_off and build_on | v4.8.1.1 demo `phase57_release_tarball/demo/run.8364653.desched1` (wrfinput and wrfout; new = ref, md5 7a754791460becb9edc2f17fc306527e) | **PASS**: ideal.exe wrfinput byte identical to the demo (off, on); wrfout byte identical to the demo (off, on) and on = off |
| **G5** Morrison + CFBM in one run | see below | device vs `WRF_CFBM_HOST=1`; 1-ULP THM envelopes | **PASS** (criteria below) |

**G5.** Hill case, 4 A100 (2x2), 600 s (1200 steps), `mp_physics = 10` (token `mp10`), fire on, history and
fire_output every 60 s. The hill wrfinput as shipped (RH <= 0.78) left Morrison inactive: dry runs (`runs/8600635`,
default and strong fire) had QCLOUD = 0 in every frame (RH max 0.91 in the plume). So the G5 runs use
`inputs/hill/wrfinput_d01_hill_lc_moist` = QVAPOR x 1.25 capped at 0.99 qsat (`infra/make_moist.py`; RH max 0.969, nothing
else changed). With it Morrison is active from 60 s on: about 20,500 cloudy points, QCLOUD up to 5e-4 (default) and
8.9e-4 kg/kg (strong), QRAIN and QNRAIN nonzero (warm rain only; the 4 km domain has no ice). Runs `runs/8601258`:
m10mdD/m10mdDb/m10mdH (default fire, ignition at 120 s) and m10msD/m10msDb/m10msH (strong fire, ignition at 10 s);
envelopes `runs/8601538` (THM + 1 ULP input, the phase 60 stage 9 method: device m10mdP, m10msP, dry m10dP, m10sP,
no-Morrison sDP; host m10msHP). Comparison `infra/opt_cmp.py` (phase 60 copy), summary `infra/g5_summary.py`.

| pair | atmosphere before ignition | burning cells | burned area rel. max | heat flux rel. max (median) |
|---|---|---|---|---|
| moist default: device vs host | **wrfout byte identical at 0, 60, 120, 180, 240 s** (all variables, incl. QCLOUD/QRAIN/QNRAIN; first difference at 300 s, when the heat release reaches the atmosphere); fire grid winds uf/vf <= 2 ULP from 60 s and lfn <= 8 ULP at 180-240 s, as phase 60 without Morrison | equal in all 10 frames | 2.1e-6 | 1.8e-5 (2.9e-7) |
| moist default: device THM+1ULP envelope | - | equal | 7.8e-6 | 2.5e-5 (2.8e-6) |
| moist strong: device vs host | identical at 0 s (ignition at 10 s) | equal in 9 of 10 frames (600 s: 10500 vs 10501) | 5.2e-6 | 2.9e-3 (2.7e-6) |
| moist strong: device envelope | - | 1 frame differs by 1 cell (2409/2408) | 6.0e-6 | 5.0e-5 (9.9e-6) |
| moist strong: host envelope | - | 2 frames differ by 1 cell (120 s, 600 s) | 2.2e-6 | 2.9e-3 (2.2e-5) |
| no Morrison, strong (phase 60 sH4 vs this sD4) | identical at 0 s | equal | 8.2e-7 | 6.7e-6 (1.0e-6) |
| no Morrison, strong: device envelope (sDP) | - | equal | 1.8e-6 | 3.2e-3 (1.3e-6) |

Device repeats byte identical (m10mdD = m10mdDb, m10msD = m10msDb: 21/21 files by md5; dry pairs too). No non-finite
values in any G5 run. Reading: before ignition the two paths are byte identical with Morrison active, which is the
phase 60 criterion. After ignition the device-host differences are at most the 1-ULP envelopes of the same
configuration; with Morrison active the envelopes are themselves wider than without it (area 6e-6 against 1.8e-6), so
the phase 60 numbers without Morrison (area to 6-7 digits, cells equal in every frame) do not transfer as such: one
cell at one frame and area to 5-6 digits, the same size as a THM + 1 ULP perturbation. The heat-flux maxima of
2.9e-3 are single-frame spikes at lfn zero crossings, which phase 60 documented host vs host (up to ~1e-2) and which the
host envelope shows here too. Cost on 4 A100: device 0.047 s/step (Morrison active), host CFBM 0.84-0.85 s/step.


## 5. Open items

- Nothing is pushed. Order for the main session: (1) `git -C /glade/derecho/scratch/fzhao/WRF-GPU/fire_behavior_fork push
  origin wrf-gpu` (fork head `605c993d3`), (2) push `phase61_integration` (it has no upstream; e.g. `git push -u origin
  phase61_integration` from `phase61_wt`). Before (1), a recursive clone of `phase61_integration` fails at
  `phys/fire_behavior`.
- `phase58_morrison_mp` carries no records in git (`diagnostics/phase58_morrison_mp_20261215/STATE.md` is untracked in
  `phase58_wt`); README.GPU.md "Phase 58" cites it there.
- G5 used a moistened hill input (the shipped hill case never saturates); there is no real-data case with CFBM and
  Morrison (no fuel dataset on disk, as in phase 60).
- Phase 58 open item carried over unchanged: restart identity with KF-Eta, adaptive dt and hourly history (phase 58
  STATE.md steps 13-14). Not tested here.
- Not rerun here: the 7-day, nest, option-sweep and restart gates of phase 58, and the phase 60 option/scale matrix. The
  integration adds no code beyond the two branches (code diff = Morrison's 5 files + the 7 CFBM WRF-side files and the
  submodule, which applied without conflicts), and every rerun gate was byte identical to the branch binaries.
- Main queue jobs `8600630` (g12) and `8600631` (conus) waited > 1 h for nodes and were deleted unstarted; both ran on
  the develop queue instead (`8601688`, `8602073`), same scripts.
- Build trees `build_off/WRF`, `build_on/WRF` (2.2 GB each) are kept for incremental rebuilds; delete when done.

## 6. Merging the restart CFL fix (`899429864`) into this branch: tested tree (2026-12-23)

Folder `rstfix_20261223/`; jobs at the end of `jobs.txt`. No merge commit was made while testing (the worktree stayed at
`dfbb828b5`). The tested source is the tree `git merge-tree --write-tree origin/phase61_integration 899429864` would produce.

**Tree.** Merge result tree `7b13efdb0c3fa5aa7dbf4827dc4b6a5ff9575878` (clean, merge base `1986c407a`). `git diff dfbb828b5
7b13efdb0` = the 5 fix files only (`Registry/Registry.EM_COMMON`, `frame/module_domain_type.F`, `dyn_em/start_em.F`,
`dyn_em/adapt_timestep_em.F`, `dyn_em/solve_em.F`; +29/-12). `git diff 899429864 7b13efdb0 -- <those 5>` is empty. The
gitlink `phys/fire_behavior` is unchanged at `605c993d3`; MYNN-EDMF, MYNN-SFC, TEMPO and GFL are unchanged too. Source `rstfix_20261223/src`
was written with `git read-tree 7b13efdb0` + `git checkout-index` into a temporary index. `git archive` is not usable
because `.gitattributes` has `* export-ignore`. The 5 submodules were filled the same way from their pinned commits.
Check: 8252 files, every blob hash and mode equal to the tree listing (`logs/expected_tree.txt`); 0 mismatches.

**Builds** (`infra/build_rstfix.pbs` = `build_cfbm.pbs` with S = rstfix and rsync of `src/` in place of `sync_tree.sh`; develop
queue, configure 86/1, `./compile -j 1`, git masked: 16 masked `submodule update` calls + 4 `log`, as in section 3):

| | build_off (8669532) | build_on, `WRF_CFBM=1` (8669531) |
|---|---|---|
| em_real wall | 4478 s | 5110 s |
| `bin/wrf.exe` sha256 | `e085cfe4a6cf3ca9bedf91370df4ecbd176c682459aef594b1323a4cf3011e40` | `86c5cba81241d62a61a8a24b5c83c2b9a0d5623b2fe6e0b8b69c1de5929ce6a1` |
| `bin/real.exe` | `4e3a4d6650d13d471566de4ee796684e821b5fbf3f90a320f9eb585c9c1cd9da` | `dcf5af40bc634094cd39aa7e834eb0418b5be7d249f150ec0078af359cdf2a1c` |
| `bin_les/wrf.exe` | `1d44b1199ffb5e64424e061c0e8aed5cc37277419ef84c1500a65e17bdbb6843` | `22bdff847cf2606e31ff079e32b816937f0ea2659ae4696868aef149f1438def` |
| `bin_les/ideal.exe` | `945bf0009cad985a7f44cf8774105f2b9ac084e60de0d5ba7d52ace94ff490cc` | `fb743056df9d5686625383e10bd8a4578cfc2ec07caffe07ef177614f4f52fbe` |
| accelerator regions / compile lines | 1618 / 771 (= section 3) | 1667 / 802 (= section 3); 31 CFBM objects, 557 state_mod symbols, 941 -DWRF_CFBM lines |
| objects vs section 3 tree | `*.o` list identical (1077), libwrflib members identical (747) | identical (1108), (778) |

The 4 new fields are present in both builds: `inc/state_struct.inc` (4 lines; 0 in the section 3 trees),
`frame/module_domain_type.f90:211-214`, and `dummy_decl.inc`/`scalar_derefs.inc`. `strings wrf.exe` holds the DataNames
`LAST_MAX_VERT_CFL`, `LAST_MAX_HORIZ_CFL`, `MAX_VERT_CFL`, `MAX_HORIZ_CFL` (0 in the section 3 binaries). There are 0
NVFORTRAN-W/S/F lines.

**Gates** (main queue, premium; outputs `rstfix_20261223/runs/`, logs `rstfix_20261223/logs/hill_job.log`, `conus_rst.log`,
summary `rstfix_20261223/cmp/hill_summary_8670845.txt`). Cost: 8670845 1 node x 62 min + 8670846 2 nodes x 58 min = 2.96 node-h.

| gate | runs | reference | result |
|---|---|---|---|
| G1/G2 5 km | `runs/g12_8670845` (copy of `g12_5km.pbs`): Morrison wet coast/ocean 600 s, ocean, coast, thom, kf_ocean 120 s; off and on | same references as section 4 | **PASS** 18/18 byte identical |
| G1/G2 CONUS 1 h | `runs/conus_8670846`: morr_off/on, kfmorr_off/on | expected md5 sets `bf73ccf0d766`, `48c36563024f` | **PASS** 4/4 EXPECT PASS; QN_NONZERO yes; NFRESULT PASS |
| G3 CFBM device + host | `runs/hill_8670845`: D1, sD1, rwD, rrD, hH (1 GPU), D4, sD4, rwD4, rrD4 (4 GPU) | per-file md5 of the section 4 runs (`runs/8600633`, `8600634`) | **PASS** 9/9 runs, every wrfout and fire_output byte identical (15/21/21/10/15/15/21/21/10 files) |
| G4 release demo | `runs/les_8670845` | v4.8.1.1 demo | **PASS** ideal wrfinput and wrfout byte identical (off, on); on = off |
| G5 Morrison + CFBM (device) | m10mdD, m10msD (4 GPU, moist hill) | section 4 `runs/8601258` | **PASS** 21/21 files byte identical each. The host runs and envelopes were not rerun: hH shows the host path unchanged, and the device runs are byte identical, so the section 4 G5 comparison carries over |
| Restart CONUS, Morrison + KF-Eta (k) | `runs/rst_8670846/k_A` (0-12 h, restart file at 06 h), `k_B` (06->12 h); build_off, adaptive dt, hourly history | A: HEAD `1986c407a` continuous run (phase 58 step13 8586183); B: phase 58 fix binary T_RSTFIX2 restarted run (step16 8652315 k_B) | **PASS**: k_A 13/13 wrfout byte identical to HEAD; 07-12 h k_B vs k_A every variable bit identical; dt sequence identical (first restarted dt 33.66 = A); 12 h restart file differs only in STEPRA, CROPCAT; k_A 06 h restart file byte identical to T_RSTFIX2's; k_B 07-12 h byte identical to T_RSTFIX2's k_B |
| Restart CONUS, Morrison (n) | `n_A`, `n_B` | A: T_A45 continuous (step11 8580207); B: step16 n_B | **PASS**, as k (first restarted dt 33.76 = A) |
| Restart CFBM (fixed dt) | rwD -> rrD (1 GPU), rwD4 -> rrD4 (4 GPU), restart at 300 s; rrDw/rrD4w = the same restart writing again at 600 s | the uninterrupted sD1/sD4 of this job; rwD/rwD4 600 s restart files | **PASS**: 300-600 s every variable of 5 wrfout + 5 fire_output frames bit identical (both layouts); 600 s `wrfrst` all 610 variables bit identical (attributes START_DATE and alarm only); 600 s `fire_restart` byte identical; rrDw = rrD and rrD4w = rrD4 (10/10 files byte identical) |

At 06:00 the A and B history frames differ only in SST and LAI. This is the known restart-start frame difference,
the same as in phase 58 Steps 8-16. The ERRSCAN "fatal=1" line is the `ignore_iofields_warning` message (also in phase 58).

**CFBM and the adaptive time step.** CFBM restarts, and the fixed-dt pair above passes. CFBM cannot run with
`use_adaptive_time_step`. Its step is the fixed `dt` from `namelist.cfbm`, and `dyn_em/start_em.F:2280` (merged tree) checks it against WRF's dt only at
initialisation. CFBM's clock is `itimestep * dt` (`driver/advance_mod.F90:33`), so a changing WRF dt would
desynchronise the fire model. For that reason no adaptive-dt CFBM pair was run. With a fixed dt the fix only adds the 4 restart fields; they are 0.0 in
the hill restart files and are carried without effect. The fire state is in CFBM's own `fire_restart_<time>.nc`,
written at the WRF restart alarm; its 600 s file is byte identical between continuous and restarted runs.

**Disk.** After the md5 lists were written (`out.md5`, `rst.md5` per arm), the CONUS restart-pair outputs (243 GB) and the 5 km
gate outputs (33 GB) were deleted. The hill, LES and CONUS 1 h outputs are kept. Build trees `rstfix_20261223/build_{on,off}/WRF`
(about 2.2 GB each) are kept.
