# Phase 48: NBA subfilter-stress model (`sfs_opt = 1, 2`) on the GPU — plan (2026-10-20)

Branch `phase48_les_nba` (from d10a13d9b). Static survey only: no source edited, nothing built or run.
Line numbers are for the repo files, which are identical to the production build tree for every NBA file
(`dyn_em/module_sfs_nba.F`, `module_sfs_driver.F`, `module_diffusion_em.F`, `module_first_rk_step_part2.F`,
`Registry/registry.les`; checked with `cmp` against `real_case_multires_derecho_build/build/WRFV4.8.0`).
Both NBA files are byte identical to pristine v4.8.0 (`CPU_WRF/wrf/dyn_em/`).

## 0. Review and revisions (2026-10-20, reviewer; supersedes conflicting text below)

Checked against the files: `module_sfs_nba.F` 1229 lines, 0 `!$acc`; `smag_km` (`module_diffusion_em.F:1955-2107`)
0 `!$acc`; single call site `module_first_rk_step_part2.F:685` (RK stage 1 only); `sfs_opt=2`/`km_opt` check
commented out (`module_sfs_driver.F:138-146`); `calc_m12` uses `s12` (`module_sfs_nba.F:729`). Repo HEAD vs production
build tree: 7 files differ (`module_advect_em.F`, `module_big_step_utilities_em.F`, `module_em.F`,
`module_small_step_em.F`, `solve_em.F`, `share/module_bc.F`, `phys/module_ra_rrtmg_lw.F`) = the ACCQ queue and
T2-periodic (IDLE) work merged from gpu-porting (8e50c8d3c, 31fb72c84), which is in neither production 53327d25 nor
the phase 44 COMBINED2 tree. All as stated.

Revisions:
1. **Open questions resolved by default** (user may override):
   - Q6: **port `smag_km` as stage 1b** (track `SMAG3`). `sfs_opt=1` is documented for `km_opt=2` or `3`; with
     km_opt=3 on the host the NBA port would not remove the host fallback for that combination.
     Same gates as stage 1 (`**0.33333333`, `**0.5` -> libm question 6.1 applies).
   - Q2: keep the `s12` term bit for bit and add it to README.GPU.md "Upstream WRF defects".
   - Q3: no new check_a_mundo guard (stock behaviour; outside the port).
   - Q4: the dry 129^2 and 400x400x100 cases suffice (NBA is pure dynamics); a moist/radiation LES arm is not planned.
   - Q1 gating: propose the GPU-vs-GPU exception if `hport` = `smnf` = 0 and `prod` > 1 ULP; needs the user's
     confirmation before stage 1 is accepted.
2. **Base binary for timing.** em_les is periodic; the T2-periodic RK batching (31fb72c84) exists only on HEAD, not in
   production. Stage 0 and all A/B timing use the installed production at the time (sha recorded); if the
   gpu-porting merges are installed later, redo the stage 3 timing on that binary. `km_opt=2` disables `t2_batch`
   regardless (`solve_em.F:708`), so the gate configurations are unaffected.
3. **Shared files with other phases:** stage 1 touches only `module_sfs_nba.F`; stage 1b touches
   `module_diffusion_em.F` (`smag_km` only). Phase 46 D1 touches `module_big_step_utilities_em.F`; phase 47 fire
   cases also run km_opt=2. No line overlap.
4. Order: 0 -> 1 (NBA1) -> 1b (SMAG3) -> 2 (NBA2, conditional) -> 3 install.

## 1. Findings

**Where NBA runs.** `solve_em.F:928` `rk_step_is_one` -> `first_rk_step_part2` (`solve_em.F:992`) ->
`module_first_rk_step_part2.F:683-689`: `IF (sfs_opt > 0 .AND. diff_opt == 2) CALL sfs_driver(...)`.
So NBA runs **once per time step** (RK stage 1 only), after `cal_deform_and_div` (`:517`), `HALO_EM_TKE_D` (`:571`),
`calculate_km_kh` and `phy_bc` (`:664`), and before `HALO_EM_PHYS_DIFFUSION`, `vertical_diffusion_2` (`:1064`) and
`horizontal_diffusion_2` (`:1098`).

**What is already on the GPU (no work needed).**
- Producer of the rotation tensor: the NBA branches of `cal_deform_and_div` write `nba_rij` r12/r13/r23 in
  `!$acc parallel loop ... async(1)` kernels (`module_diffusion_em.F:686-761`, `971-1001`, `1161-1247`).
- Consumers of the stresses: the NBA branches of `cal_titau_11_22_33` (`:6028`), `cal_titau_12_21` (`:6201`),
  `cal_titau_13_31` (`:6376`), `cal_titau_23_32` (`:6558`) (`titau = rho*mtau`, async(1)); surface stress
  `nba_mij(i,kts,j,P_m13/P_m23) = -tao_xz/-tao_yz` in `vertical_diffusion_2` (`:4734-4798`, async(1)).
- Periodic copies in `set_physical_bc3d` (`share/module_bc.F:772-1249`, 13 directives; phase "periodic BC").
- Halos `HALO_EM_NBA_RIJ/MIJ`, `PERIOD_EM_NBA_RIJ/MIJ` are generated RSL_LITE 4-D pack loops (`inc/HALO_EM_NBA_RIJ_inline.inc`),
  the same code path as `moist`/`scalar` halos (device pack). UNVERIFIED for the nba arrays specifically (stage 0 nsys).
- LES diffusion `diff_opt=2` with `km_opt=2` (`tke_km` `:2266-2565`, 8/8 loop nests ported; `tke_rhs/shear/
  buoyancy/dissip`) and `km_opt=4` (`smag2d_km`) is device-resident; em_les periodic 1 and 4 A100 (km_opt=2) are
  standing production gates (phase 41/42, `diagnostics/phase41_periodic_diffmetrics_20261014`).
- **`km_opt=3` (3-D Smagorinsky, `smag_km` `:1955-2107`) is NOT ported**: 6 loop nests, 0 directives, automatic
  array `def2`. Any km_opt=3 run (with or without NBA) has a host fallback in the km step.

**What is on the host: all of `module_sfs_nba.F` (0 `!$acc`).** With `mem:managed`, every step pulls defor11..23 (6),
nba_rij (4), tke_2, rdzw to the host and pushes nba_mij (6) back: ~17 3-D fields of migration plus single-core loops.

**Data.** `Registry/registry.les:1-28`: `nba_mij` (m11,m22,m33,m12,m13,m23; io `h`) and `nba_rij` (r12,r13,r23,smnsmn;
no io) are 4-D `state` arrays allocated by packages `nba1`/`nba2` (`sfs_opt==1/2`, also `mout` for `m_opt==1`).
They are ordinary managed state (device-resident via mem:managed); the M fields are in wrfout, r/smnsmn are not.
None is an input field, so an `sfs_opt=0` wrfinput can be reused.

**Contradictions with the brief.**
1. `share/module_check_a_mundo.F` has **no** NBA/`sfs_opt` constraint. The only km_opt check
   (`sfs_opt=2` needs `km_opt=2`) is commented out (`module_sfs_driver.F:138-146`). `sfs_opt=2` with `km_opt/=2`
   runs silently with a non-prognostic `tke_2`.
2. NBA is not per RK substep: once per step (`rk_step == 1`).
3. The NBA **stress producers** are not in `module_diffusion_em.F`; only the rotation tensor (r_ij) producer and the
   consumers are there, and both are already ported. The port is confined to `module_sfs_nba.F` (+ nothing in the
   driver).
4. Not every LES diffusion option is device-resident: `km_opt=3` (`smag_km`) is host code (see above).
5. Repo HEAD (d10a13d9b) is **not** the production source: `dyn_em/module_advect_em.F`, `module_big_step_utilities_em.F`,
   `module_em.F`, `module_small_step_em.F`, `solve_em.F`, `share/module_bc.F` differ (ACCQ/H100 work merged from
   gpu-porting). Track trees must be copied from `real_case_multires_derecho_build/build/WRFV4.8.0`, as in phase 44.

**Upstream oddity to preserve (report, do not fix).** `calc_m12` sfs_opt=2 uses the un-halved `s12`
(`module_sfs_nba.F:729`: `2.0*sqrt(tked)*s12`), where every other component uses `ss = s/2`
(`:453`, `:467`, `:481`, `:966`, `:1203`). The port keeps it bit for bit.

## 2. Scope

`dyn_em/module_sfs_nba.F` (1229 lines, 6 routines; module variables `c1,c2,c3,ce,cb,cs` at `:47`).
Loop limits follow the `cal_titau_*` conventions; all 3-D loops are `DO j / DO k / DO i` (i fastest).

| routine | lines | per step | loops (kernels) | reads | writes | host-only / trap items | difficulty |
|---|---|---|---|---|---|---|---|
| `calc_mij_constants` | 54-80 | 1 (per tile) | scalar | - | module `c1..cs` | `**0.5`, `**(1/3)` on host: keep on host | trivial (stays host) |
| `calc_smnsmn` | 84-210 | 1 | 4 triple loops (157,172,184,196) | defor11..23 | nba_rij(smnsmn) interior | none | easy |
| `calc_mii` | 214-504 | 1 | halve 9 (327), k=kde zero 2-D (345), project to c 6 (362), M (394: sfs 1 / 2) | defor*, r12/13/23, smnsmn, tke, rdzw, dx, dy | m11, m22, m33 incl. is_ext/js_ext=1 | 15 automatic arrays (`:267-284`, runtime bounds its-1:ite+1); `kde` index (trap 6); `**0.33333333` (trap 5); module vars in kernel | easy-medium |
| `calc_m12` | 508-750 | 1 | halve 8 (622), kde zero (639), project to d 8 (656), M (694) | as above | m12 (ie/je_ext=1) | 16 automatic arrays (`:558-576`); same traps | easy-medium |
| `calc_m13` | 754-988 | 1 | halve 8 (869), project to e 8, k>=kts+1 (892), M (931) | + fnm, fnp | m13 k=kts+1..ktf | 16 automatic arrays (`:809-827`) | easy-medium |
| `calc_m23` | 992-1225 | 1 | halve 8 (1107), project to f 8 (1130), M (1168) | + fnm, fnp | m23 k=kts+1..ktf | 16 automatic arrays (`:1047-1065`) | easy-medium |

`sfs_driver` (`module_sfs_driver.F:48-442`): host control only (tile loops, `calc_mij_constants` `:158`, halos
`:193-194`, `:369-370`, 10 `set_physical_bc3d` calls `:201-229`, `:377-422`, each ending in `!$acc wait(1)`).
No WRITE, SAVE, MPI or `wrf_error_fatal` in either file. No change needed in the driver.

sfs_opt=1 vs 2: sfs 1 `a=-(cs*delta)**2`, eddy term `2*sqrt(2*Smn Smn)*S_ij`, no TKE; sfs 2 `a=-ce*delta`,
`b=c3*delta`, eddy term `2*sqrt(tke)*S_ij` (tke projected to d/e/f points). Same stencils otherwise.

Levels never written by NBA (preserved by the port, set elsewhere): m13/m23 at kts come from the surface stress in
`vertical_diffusion_2` (`:4735`, `:4755`), which runs after sfs_driver and before `horizontal_diffusion_2`;
m13/m23 at kde and m11..m33 at kde are never written (stay 0 from allocation).

Halos needed (already in the driver, unchanged): defor* 1 point (HALO_EM_TKE_D, 8-point, before); tke_2 1 point
(previous step's HALO_EM_PHYS_DIFFUSION); smnsmn + r_ij 1 point incl. corners (HALO_EM_NBA_RIJ, 8-point) and periodic
(PERIOD_EM_NBA_RIJ, width 3) between `calc_smnsmn` and `calc_mii`; M_ij after (HALO_EM_NBA_MIJ/PERIOD_EM_NBA_MIJ).

## 3. Test cases

Gate case = phase 41 em_les (`diagnostics/phase41_periodic_diffmetrics_20261014/case/`: `namelist.input`,
`wrfinput_d01` 2.8 MB from pristine CPU `ideal.exe` `ideal_cpu/WRFV4.8.0/main/ideal.exe`): 129x129x40 (128x128x39 mass
points), dx=dy=100 m, ztop 2 km, dt 1 s, periodic x/y, dry, `sf_sfclay_physics=1`, `isfflx=2`, `diff_opt=2`,
`km_opt=2`, 30 min, history every 2 min. The production `wrf.exe` (built `compile em_real`) runs it (phase 41/42 gates
7821571, 7836823). Namelist diff (in `&dynamics`, after `km_opt`):

```
 sfs_opt                             = 1,      (arm sfs1;  sfs2: = 2,; sfs1k3: = 1, with km_opt = 3, 3, 3,)
```

`sfs_opt=2` is run only with `km_opt=2` (needs prognostic TKE; not enforced, see 1.1). The `sfs1k3` arm also runs
the host `smag_km`; it is a baseline/robustness arm, and its timing is not an NBA number until `smag_km` is ported
(question 6.6). Short-window variant:
`run_minutes = 0, run_seconds = 10, history_interval_s = 1` (frames every step).

Performance case = 400x400x100 (e_we=e_sn=400, e_vert=100, same physics/dynamics as above; historical LES size,
`phase0/run_400_nophys/namelist.input`), 4 A100 2x2, 300 steps, history only at start/end. Needs a new
wrfinput from the phase 41 CPU `ideal.exe` (1 rank, develop queue, 64 GB). 15.8M mass points.

CPU reference: pristine ifort em_les `wrf.exe` at `phase41.../ideal_cpu/WRFV4.8.0/main/wrf.exe` (statistics only).

## 4. Stages (one track each; workflow = phase 44: `tracks/<NAME>/{tree,bin,harness,gates,RESULT.md}`)

Layout: `diagnostics/phase48_les_nba_20261020/{case,case400,infra,runs,tracks}`. `infra/build.pbs` = copy of
`phase41.../infra/build.pbs` with `P` repointed (builds only into `tracks/<T>/bin`, never `build_a100.pbs`, which
auto-stages). Compiles on login nodes `-j 1` or the develop-queue build job; all jobs `-A WYOM0247 -l job_priority=premium`.

### Stage 0 — baseline (production 53327d25, host fallback) — `infra/baseline.pbs`
- Template: `phase41.../infra/run_ab.pbs` (pass function, sha check of the binary) + `phase44.../infra/baseline.pbs`
  (steps.txt, mean after dropping 3 steps, gpumem peak, wrfout of repeat 1 kept as host-fallback reference).
- Arms, order palindromic, 2 repeats: 129^2 on 1 A100 (1x1) and 4 A100 (2x2): `sfs0`, `sfs1`, `sfs2`, `sfs1k3`
  (30 min); 400x400x100 on 4 A100 (2x2): `sfs0`, `sfs1`, `sfs2` (300 steps). One select=1:ngpus=4 node, walltime 3 h.
- Plus one `nsys --cuda-um-cpu-page-faults=true` arm (129^2 1 A100, sfs1, 20 steps) to attribute host faults to
  `calc_*` (fault PC -> addr2line) and to confirm the NBA halos do not fault (UNVERIFIED item above).
- Plus CPU pristine 129^2 sfs0/1/2 (1 CPU node, 64 ranks) to show NBA is stable on this case.
- Report: s/step per arm, NBA cost = sfs1 - sfs0 and sfs2 - sfs0, completion, M_ij statistics (exercise proof:
  nonzero, spatially varying), repeat identity of the host fallback. Expected NBA host cost: several times the
  sfs0 step on 129^2 (UNVERIFIED; this stage measures it).

### Stage 1 — track `NBA1`: structure-preserving port of `module_sfs_nba.F`
Kernel strategy (follow `module_diffusion_em.F` conventions):
- Every 3-D loop -> `!$acc parallel loop gang vector collapse(3) async(1)` over (j,k,i); the kde-zeroing loops ->
  `collapse(2)`; scalars `delta, a, b, tmp` in `private(...)` (as `private(tmpzx)` at `:659`). Same loop bounds,
  same statement order, same expressions: 18 kernels (smnsmn 4, mii 4, m12 4, m13 3, m23 3).
- Each `calc_*` ends with `!$acc wait(1)` (routine-exit drain, as `cal_titau_11_22_33` `:6074`); the host driver,
  halos and `set_physical_bc3d` then see finished data. No drain removal in this stage (phase 16 stage 2b race).
- Module constants: at routine entry copy `c1, c2, c3, ce, cs` to local scalars and use those in the kernels
  (firstprivate by default). Avoids NVFORTRAN-W-1054 (module variable in device code without `declare create`) and any
  per-step `update device`. `calc_mij_constants` stays on the host, unchanged (host `**` keeps constants bitwise equal).
- `dx, dy` used as kernel scalars (firstprivate), as `rdx` in `cal_deform_and_div`.
- Automatic arrays -> persistent device scratch: one module pool of 16 `REAL, ALLOCATABLE, SAVE, PRIVATE` arrays
  `(its-1:ite+1, kms:kme, jts-1:jte+1)` with the reallocate-on-bounds-change + `!$acc enter data create` pattern of
  `cdd_tmp1` (`module_diffusion_em.F:132-165`). Each `calc_X` (public interface unchanged) ensures the pool and calls
  a private `calc_X_k` whose former automatic arrays are explicit-shape dummies bound to pool arrays; kernels name
  them in `present(...)`. Routines run sequentially on queue 1, so one pool serves all four (memory: 16 x 4 B x
  202 x 100 x 202 = 261 MB per GPU at 400x400x100 2x2; 11 MB at 129^2 1x1).
- Kernels only inside `module_sfs_nba.F` routines whose arrays are dummies: no `grid%` in any kernel (trap 2).
  `sfs_driver` unchanged.
Trap checklist: (1) no `routine seq`, no automatic arrays left -> no device malloc; check nvdisasm `(malloc)/(free)` = 0.
(2) no `grid%` in kernels. (3) no calls inside kernels -> store-call-store n/a; run the phase 29 scanner anyway.
(4) no loop-carried locals (delta/a/b/tmp recomputed per point) -> VOLATILE not expected; scanner + repeat gate.
(5) `( dx*dy/rdzw )**0.33333333` becomes device `powf` (only libm call; `sqrt` is IEEE on both) -> expected
first-order source of >1 ULP, with FMA contraction of the long M expressions. (6) `ss13(i,kde,j)=0` uses a runtime k
index: scratch is `present(...)`, so no implicit whole-array copyin; confirm in `-Minfo=accel` (no "Generating implicit
copy" for any array) and with `NVCOMPILER_ACC_TIME=1` (no data transfers in calc_* on a 2-step run).
Effort: code ~0.5 day (~+250/-60 lines, one file); harness 1 day; gates 1 day.

### Stage 2 — track `NBA2` (only if stage 1 leaves NBA > ~3% of the sfs0 step on 400x400x100)
Fuse per component: one kernel per output (smnsmn, m11..m33, m12, m13, m23) computing the halved fields and the
projections inline from the managed inputs (`s/2.0` is exact, projections re-evaluated per point), scratch pool removed,
waits only at the end of `sfs_driver`'s NBA block inside an explicit batch ending in `!$acc wait(1)` (phase 18b SER
rule). Gate: NBA2 vs NBA1 byte identical in the harness and whole model; if not, name the contraction that moved
(an inlined product feeding an add may become an FMA) and fall back to the stage 1 form for that term.

### Stage 3 — install
Merge the track file into the production tree, full production identity suite (27 arms incl. em_les 1/4 A100, as
`phase42.../INSTALL_53327d25.md`), 7-day ocean 43/43 + coastal 37/37 byte identical, README.GPU.md phase section,
INSTALL record. sfs_opt=0 never calls the changed code, so identity is expected; it is still run (new binary).

## 5. Validation (per stage 1/2 track; UNIVERSAL_PORT_GATE G1-G4)

| gate | what | acceptance |
|---|---|---|
| G0 compile | recompile `module_sfs_nba.F` by hand without `-w`; `-Minfo=accel` kernel count; nvdisasm; phase 29 scanner | 0 NVFORTRAN-W; 18 generated kernels (stage 1); 0 malloc/free; 0 scanner candidates |
| G2 base | `tracks/BASE` = production tree rebuilt unchanged | wrfout byte identical to production 53327d25 on em_les 1/4 A100 sfs0/sfs1 |
| null control | port vs base, `sfs_opt=0`: em_les 1x1, 1x2, 2x2 + 5 km ocean/coast 3 steps | byte identical |
| repeat | port, sfs1/sfs2/sfs1k3, 1x1, 1x2, 2x1, 2x2, 30 min, 2 runs each | byte identical |
| G1 first order | dump binary `tracks/DUMP` (base + hooks in `sfs_driver`, env `WRF_NBA_DUMP_STEPS`; must be byte identical to base) writes per rank at steps 1, 2, 600, 1800: entry inputs (defor*, nba_rij r12/r13/r23, tke_2, rdzw, fnm, fnp, dx, dy, tile bounds, flags), smnsmn after its halo/BC, nba_mij after. Standalone harness (`phase44.../tracks/MYJ/harness/build.sh` pattern): original host routines (renamed module) vs port; variants `prod` (WRF flags, port on device), `hport` (port compiled without `-acc`, on host), `smnf` (one shared double-then-round `**` in both, `-Mnofma` host, `-gpu=nofma` device, host `-Mnovect`). Compare smnsmn and m11..m23 over every written point: max ULP, count >1 ULP, max_abs (fields cross zero: read max_abs, rule 3). 3 mutants (0.25->0.2501 in one projection; swap the sfs_opt branch; drop the kde zeroing) | `hport` = 0 and `smnf` = 0 (restructuring exact; any difference is libm/FMA only). `prod` <= 1 ULP passes the standard rule; otherwise user decision (see 6.1). Every mutant caught |
| G3 model | port vs base (host fallback), sfs1/sfs2: short window 10 steps, history every step; then 30 min | 10 steps: byte identical if G1 `prod` is 0, else differences attributed to G1. 30 min is chaotic (LES memory: a 1-ULP THM perturbation reproduces CPU-vs-GPU differences), so compare to a control: base vs base with THM +1 ULP; port-vs-base domain-mean profiles of U, V, TH, W variance, resolved TKE and M_ij means must lie inside the control spread. Exercise proof: M_ij nonzero, spatially varying (record numbers) |
| CPU sanity | 30 min sfs1/sfs2 GPU vs pristine ifort CPU | same statistics inside the THM-perturbation spread of the CPU run (no pointwise gate) |
| G4 audit | separate script recomputes all verdicts from retained wrfout/md5/dumps; perf job refuses binaries whose sha differs from the gated ones | re-derived verdicts match |
| perf | 400x400x100 4 A100 and 129^2 1 A100, sfs0/sfs1/sfs2, palindrome, after the gates | report s/step, NBA cost vs stage 0 (measured, not gated) |

## 6. Risks / open questions for the user

1. **The 1-ULP rule will probably not be met at first order** (UNVERIFIED until G1): device `powf` for `delta`
   and different FMA contraction in the M expressions, which subtract `smnsmn/3` and cross zero. If `hport`/`smnf` are 0
   and `prod` is not, do you accept GPU-vs-GPU gating (repeat identity + attribution), as for phases 24-28 and 44?
   (An exact-match alternative is the YSU rounded-mul helper technique; costly, not planned.)
2. `calc_m12` sfs_opt=2 `s12` vs `ss12` (factor 2 in the M12 eddy term) is upstream behaviour; keep it and note it in
   README "Upstream WRF defects", or leave unmentioned?
3. No `km_opt` check for `sfs_opt=2` (commented out upstream). Add a check_a_mundo guard (changes behaviour of a bad
   namelist only), or leave stock behaviour?
4. Gate configurations: is km_opt=2 + sfs 1/2 and km_opt=3 + sfs 1 on the 129^2 dry case enough, or do you want a
   moist/radiation LES (pathA-style 400x400x100 with WSM6/RRTMG/Noah) arm as well?
5. UNVERIFIED: production 53327d25 runs `sfs_opt>0` to completion (no such run found on disk); 4-D NBA halos pack on the device
   without host faults. Stage 0 answers both.
6. Port `smag_km` (km_opt=3) as a stage 1b track in this phase (6 elementwise nests + `def2` -> persistent scratch;
   it also has `**0.33333333` and `**0.5`, same libm question), or leave km_opt=3 on the host?
