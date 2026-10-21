# Phase 46: WRF-Solar on the GPU — porting plan (2026-10-20)

Branch `phase46_wrfsolar` (from d10a13d9b). Static survey of the working tree (= production source of `53327d25`;
`git status` shows no edits under phys/ dyn_em/ share/ Registry/) plus the phase-44 tree
`diagnostics/phase44_myj_hail_20261019/tracks/COMBINED2/tree/WRFV4.8.0` (MYNN/MYJ/HAILCAST; being installed by
another session). No source edits, builds or jobs were done for this plan. Line numbers refer to the working tree
unless the COMBINED2 tree is named. "UNVERIFIED" = not checked against a file or a run.

## 0. Review and revisions (2026-10-20, reviewer; supersedes conflicting text below)

Checked against the files: `residency_supported` (`module_radiation_driver.F:1352-1370`, incl. `solar_opt_local`),
`thom_gpu` (`module_mp_thompson.F:1875`), 0 `!$acc` in `module_shcu_deng.F` (5440 lines), `module_ra_farms.F` (626),
`module_diag_solar.F` (430), `module_ra_aerosol.F` (1470); 0 `!$acc` in `horizontal_diffusion*`
(`module_big_step_utilities_em.F:3012-3357`); `t2_batch` excludes `diff_opt=1` (`solve_em.F:703`); COMBINED2 MYNN
selector (`module_pbl_driver.F:1805-1813`); `solar_diag` call `module_diagnostics_driver.F:1239-1242`; no
`ALBEDO12M` in the CONUS `wrfinput_d01`. All as stated.

Revisions:
1. **MYNN widening is small.** Registry defaults equal the selector except `bl_mynn_edmf` (1) and
   `bl_mynn_tkeadvect` (.false.); the WRF-Solar reference changes exactly those two (+ `icloud_bl=0`, not in the
   selector). The generated GPU MYNN dropped only `edmf_dd>0`, `mixscalars==1`, `output>0`, `tke_budget==1`, debug
   and init blocks (`tracks/MYNN/SPEC.md:37-39`); the `edmf=0` path and the `qke_adv` gather
   (`tools/driver_gpu.F.in:246-252`) are present. Stage 1 = widen two conditions + gate.
2. **Daylight (data, CONUS run 7792233 wrfout):** fraction of columns with SWDOWN>0 is 0.00/0.13/0.00/0.09/0.66/1.00
   at 00/03/06/09/12/15 UTC (SWDOWN>300: 0.21 at 12, 0.76 at 15); cloudy columns (max QCLOUD>1e-5) 0.00 at 00 UTC
   (cold start), 0.17-0.34 after. The 00-02 UTC cold-start window exercises neither FARMS' daylit branch nor Deng
   clouds. No CONUS restart files exist. Replace the section 4 "second job" by **Stage 0b**: one REF host-fallback
   run 00->12 UTC with `restart_interval=720` (12 UTC is a multiple of the 6 h LBC interval; ~1110 steps at
   ~9 s/step ≈ 3 h, walltime 5 h). Every daylit gate/timing window (host reference and all GPU tracks) restarts
   from this REF restart at 12 UTC and runs 12->14 UTC. Partial arms (S_*, base physics + one solar option) do not
   restart: they run 00->14 UTC continuously (no MYNN host cost, ~1300 steps) and are timed over 12-14 UTC from the
   per-step rsl times. No run restarts from a different configuration's restart.
3. **Order (dependency on the phase 44 install):** stages 2, 3, 4 need only production; stages 1 and 5 need the
   installed MYNN/MYJ. Run order: 0 -> 0b -> 2 RADRES -> 3 FARMS -> 4 SOLDIAG -> (phase 44 installed) 1 MYNNSOL ->
   5 DENG -> D1 -> 6 COMBINED. Tracks 2-4 start from the current production tree and are rebased (patch re-applied)
   on the post-phase-44 tree before stage 6.
4. **Q3 resolved by default: D1 (`diff_opt=1` horizontal diffusion) is core scope**, after DENG, because the
   reference configuration uses `diff_opt=1` and its host fallback runs every step for every species. Pure stencil
   -> expect byte identity vs host with `-Mnofma` on both sides; `t2_batch` stays disabled for `diff_opt=1` in this
   phase (no RK-batching change).
5. **Gating default (Q2):** propose the same GPU-vs-GPU exception the user accepted for MYJ/MYNN (repeat identity +
   `hport` exact + shared-libm/no-FMA oracle 0 + 7-day pass) for FARMS, Deng and the MYNN envelope; stages 2, 4 and
   D1 must still meet the normal <=1 ULP rule. Needs the user's confirmation before stage 3 is accepted.
6. **Cross-phase file overlap:** phase 48 (LES NBA) touches `dyn_em/module_diffusion_em.F`/`solve_em.F`; D1 touches
   `module_big_step_utilities_em.F` and must not change the `t2_batch` condition in `solve_em.F`. Phase 47 (fire)
   changes only `phys/module_fr_fire_*.F`; phase 49 (WRF-Hydro) touches the Noah-MP coupling. Merge order at
   install: whichever finishes first rebases the others' patches; no shared file between 46 and 47.
7. **Repo HEAD is not the production source.** 7 files differ between HEAD (d10a13d9b, which these branches
   point at) and the production build tree (`module_advect_em.F`, `module_big_step_utilities_em.F`, `module_em.F`,
   `module_small_step_em.F`, `solve_em.F`, `share/module_bc.F`, `phys/module_ra_rrtmg_lw.F`: ACCQ + T2-periodic
   merges from gpu-porting, absent from 53327d25 and from the phase 44 COMBINED2 tree). Track trees are copied from the
   installed production build tree (`real_case_multires_derecho_build/build/WRFV4.8.0`), never from the git checkout.

## 1. What "WRF-Solar" is in this tree

WRF-Solar is not one switch. It is a set of runtime options in standard WRF 4.8.0, all compiled into our binary.

**Official reference configuration** (RAL "WRF-Solar Reference Configuration" page and its `namelist.input_solar`,
fetched 2026-10-20; not stored in the tree — `test/em_real/examples.namelist:465-473` only shows `solar_diagnostics`):

| record | reference value | our CONUS 6 km case (`real_case_ecearth3_2030_6km_30d_derecho_8a100/runs/7792233/namelist.input`) |
|---|---|---|
| mp_physics | 8 (Thompson, **not** 28) | 8 |
| ra_lw/ra_sw_physics, radt | 4 / 4, 5 min | 4 / 4, 9 min |
| sf_sfclay_physics | 1 | 1 |
| sf_surface_physics, num_soil_layers | 2 (Noah), 4 | 4 (Noah-MP), 4 |
| bl_pbl_physics | 5 (MYNN), `bl_mynn_tkeadvect=.true.`, `bl_mynn_edmf=0`, `icloud_bl=0` | 1 (YSU) |
| cu_physics / shcu_physics | 0 / 5 (Deng) | 0 / 0 |
| icloud, cu_rad_feedback | 1, .false. | 1, (default .false.) |
| aer_opt, swint_opt | 1 (Tegen climatology), 2 (FARMS every step) | 0, 0 |
| usemonalb | .true. | (default .false.) |
| &diags solar_diagnostics | 1 | (absent) |
| diff_opt / km_opt / zdamp | 1 / 4 / 5000 | 2 / 4 / 10000 |

Namelist constraints enforced in `share/module_check_a_mundo.F`: Deng needs MYJ or MYNN (600-611); Deng forbids
`icloud=3` (614-627) and `icloud_bl=1` (634-647); `bl_mynn_edmf>0` forbids any shcu (1785-1797); `couple_farms`
needs `swint_opt=2` (654-657); `multi_perturb=1` is fatal with adaptive dt (328-334); `solar_diagnostics=1` + tslist
sets `process_time_series=2` (2272-2276).

**All WRF-Solar options and their code paths:**

| component | switch | file:lines | called | GPU status today (verified) |
|---|---|---|---|---|
| Radiation driver residency envelope | any of the below | `phys/module_radiation_driver.F:1352-1370` | every call | `residency_supported` requires `swint_opt==0`, `solar_opt==0`, `aer_opt==0`, `icloud==1`, `mp_physics` 6 or 8, `sw_eclipse==0`. **Any WRF-Solar switch turns it off** -> all 32 `if(residency_supported)` loops of the driver run on the host |
| Solar_step every step | `swint_opt==2` or `solar_diagnostics==1` | `module_radiation_driver.F:1372-1812`, restore 3346-3400 | **every step** (not only radiation steps) | radconst, `calc_coszen` (host), qc/qi backup, CLDFRA zero, `cal_cldfra1` (device kernel at 4072, unconditional), Deng block, qc/qi restore: host when residency is off |
| SW interpolation | `swint_opt=1` | 1323-1341, 3171-3177, 3203-3219; `update_swinterp_parameters` 3787-3868, `interp_sw_radiation` 3870-3905 | every step (2-D) | host, 0 `!$acc`; log/`**` |
| FARMS | `swint_opt=2` (+`couple_farms`) | driver block 3222-3340; `phys/module_ra_farms.F` (626 lines): `Farms_driver` 33-197, `FARMS` 240-394, `BIRD` 483-538, `WATERMODEL`/`ICEMODEL` 541-621 | **every step**, daylit columns | host, 0 `!$acc`; acos/exp/log10/`**`; array-section actuals `qv(i,:,j)`, `qc(i,:,j)+qi(i,:,j)+qs(i,:,j)`, automatic `rhodz(kms:kme)` |
| Solar diagnostics | `&diags solar_diagnostics=1` | `phys/module_diag_solar.F:31-387` (+`Integrate_1var/2var` 390-427); call `phys/module_diagnostics_driver.F:1239-1271`; qc_tot/qi_tot copies `module_radiation_driver.F:3353-3375`; fields `Registry/registry.solar_fields` | every step (diagnostics_driver, `dyn_em/module_after_all_rk_steps.F:151`) | host, 0 `!$acc`; ACOS; `MAXVAL(cldfrac3d(i,kts:kte-1,j))`, `rho(i,:,j)` sections |
| Tegen aerosol | `aer_opt=1` | `aer_time_int` 5520-5627, `aer_p_int` 5629-5790 (call 2050-2061); RRTMG SW device path already reads `aerod` (`module_ra_rrtmg_sw.F:14529-14555`) | radiation steps | interpolation host; RRTMG kernel side done |
| Ruiz-Arias aerosol | `aer_opt=2`, `aer_*_opt/val`, auxinput15 | allocation 1839-1864; `calc_aerosol_rrtmg_sw` `phys/module_ra_aerosol.F:397-766` (+spectral helpers 1021-1437); RRTMG reads `tauaer3d_sw` (`module_ra_rrtmg_sw.F:14504-14515`, device) | radiation steps | host; 3 x 4-D arrays ALLOCATEd and freed every radiation call (1856-1858, 3194-3196) |
| Thompson aerosol AOD | `aer_opt=3` + mp 28 | `gt_aod` 5795-6032; 1866-1915, 2546-2570 | radiation steps | host |
| Thompson aerosol-aware | `mp_physics=28` | `phys/module_mp_thompson.F:1875-1882` | every step | **host**: `thom_gpu = .not.is_aerosol_aware ...`; column code `mp_thompson` (2372, `routine seq`) already has the aerosol branches; `tnccn_act` already `declare create` (668) |
| Thompson cloud fraction | `icloud=3` | 1677-1723; `cal_cldfra3` 4257-4404 (+`find_cloudLayers`, `adjust_cloudFinal`) | Solar_step | host column loop with `wrf_debug` WRITEs; uses `rslf/rsif` (already `routine seq`, mp_thompson 6225/6261) |
| Deng shallow cumulus | `shcu_physics=5` | `phys/module_shallowcu_driver.F:640-712` (MYJ/MYNN TKE copy loops 644-669); `phys/module_shcu_deng.F` (5440 lines): `deng_shcu_driver` 17-426, column `deng_shcu` 429-~3570, `deng_shcu_init` 3574-3679, `time_avg_2d/3d` 3682-3766, `TPMIX` 4265 etc.; radiation coupling `module_radiation_driver.F:1781-1791`; tendencies `phys/module_physics_addtendc.F:1864-1900` (`add_a2a`, device) | **every step** (no cudt) | host, 0 `!$acc` in module_shcu_deng.F; ~150 `kts:kte` automatic arrays; GOTO; `STOP 901-904/907`, `STOP` in time_avg (3700, 3741) and ice settling (3414); debug WRITEs behind `wrf_dm_on_monitor()`+`dbg_level>=10` (2276-2810) and `#ifdef DENG_SHCU1D`; `get_wrf_debug_level` per column (613); `KF_LUTAB` tables only used by `TPMIX2/TPMIX2DD`, whose calls are commented out |
| MYNN for WRF-Solar | `bl_pbl_physics=5`, `bl_mynn_edmf=0`, `bl_mynn_tkeadvect=.true.` | COMBINED2 `phys/module_pbl_driver.F:1784-1813` | every step | **host**: phase-44 GPU selector requires `bl_mynn_edmf==1` and `.NOT.bl_mynn_tkeadvect`; production 53327d25 has no MYNN port at all |
| Noah LSM | `sf_surface_physics=2` | `phys/module_sf_noahlsm.F` (55 `!$acc`), `module_sf_noahdrv.F` (8) | every step | GPU (phase 25 + August port) |
| Horizontal diffusion | `diff_opt=1` (reference dynamics) | `dyn_em/module_em.F:842-918, 1451-1490`; `horizontal_diffusion` `module_big_step_utilities_em.F:3012-3247`, `horizontal_diffusion_3dmp` 3251-3357 | every step, every species | **host**, 0 `!$acc`; also `t2_batch=.false.` for `diff_opt=1` (`dyn_em/solve_em.F:703`) |
| WRF-Solar EPS | `&stoch multi_perturb=1`, `pert_*` | `dyn_em/module_stoch.F:274-446` (STOCHPERT.TBL), `RAND_PERT_UPDATE` from `module_first_rk_step_part2.F:157-362`; Add/Remove hooks in rad driver 3291-3315, mp driver (THOMPSONAERO), shcu driver 671-711, pbl, Noah | every step | host, 0 `!$acc` in module_stoch.F |
| MAD-WRF | `mp_physics=96`, `madwrf_opt`, `madwrf_cldinit` | `phys/module_madwrf.F` (994 lines) | | host |
| RRTMG-fast | `ra_sw_physics=24` | | | not built (`configure.wrf:246 -DBUILD_RRTMG_FAST=0`) |
| Time series | tslist + `solar_diagnostics=1` | `ts_*` in registry.solar_fields | | host (point reads) |

Not a WRF-Solar switch but needed: `swddir/swddni/swddif/swddirc/swddnic` are computed by the RRTMG SW device
path (`module_ra_rrtmg_sw.F:13792-13797`, flux kernels) but have no `h` I/O flag (`Registry.EM_COMMON:1733-1745`,
`rd`), so gates must add them to history with an iofields file.

## 2. Scope decision

**In scope (core = the RAL reference configuration fully on the GPU):**
radiation-driver residency for `swint_opt=2`, `solar_diagnostics=1`, `aer_opt=1`, `shcu_physics=5`;
Tegen aerosol interpolation; FARMS (incl. `couple_farms`); `solar_diag`; Deng shallow cumulus (MYNN and MYJ
branches); MYNN GPU envelope widened to `bl_mynn_edmf=0` + `bl_mynn_tkeadvect=.true.`.

**In scope, second tier (WRF-Solar options outside the reference config, ported after the core):**
`swint_opt=1` (2-D, cheap), `mp_physics=28` (Thompson aerosol-aware), `aer_opt=3` (`gt_aod`), `aer_opt=2`
(Ruiz-Arias), `icloud=3` (`cal_cldfra3`).

**Separate dynamics item (needs user decision, Q3):** `diff_opt=1` horizontal diffusion + `t2_batch` audit.

**Out of scope, with reason:**
- WRF-Solar EPS (`multi_perturb`): spectral random-pattern generator (`module_stoch.F`, FFT + MPI) on the host, and
  fatal with adaptive dt (check_a_mundo 328-334) while every case here uses adaptive dt. Separate phase.
- MAD-WRF (`mp_physics=96`, `madwrf_*`): nowcasting variant with its own microphysics; separate phase.
- RRTMG-fast / RRTMK: not compiled.
- `sw_eclipse`, `slope_rad`/`topo_shading` (halo `halo_toposhad_sub`), tslist time series, `cu_rad_feedback` with
  GD/GF/KF-CuP cumulus: not part of the reference config; they keep the host path (residency stays off for them).
- `usemonalb=.true.`: no input in this project has `ALBEDO12M` (checked CONUS and coast `wrfinput_d01`); arms use the
  case default `.false.`.

## 3. Ordered stages (one track per stage, phase-44 workflow)

Workflow per track (copy of `phase44_myj_hail_20261019/tracks/MYJ`): `tracks/<NAME>/{src_orig,tree,work,infra,
harness,gates,cc,sass,scan,RESULT.md,SPEC.md}`; tree = copy of the production source after the phase-44 install
(base binary rebuilt unchanged and proven = production first); patch file `<NAME>_port.patch` with round-trip check;
build with `infra/build.pbs` (batch, `-j 1`, premium, WYOM0247); compile the touched files without `-w` (0 warnings);
`nvdisasm` 0 `(malloc)`/`(free)` in the new device functions; phase-29 lost-store scanner 0 candidates.

Standard gate ladder used below:
- **G-off**: options off -> wrfout byte identical to base (5 km ocean + coast 3 steps; CONUS 6 km 2 h md5 set);
  final install also 7-day ocean 43/43 + coast 37/37.
- **G-rep**: GPU repeat identity with the options on (5 km + CONUS).
- **G-1**: per-call oracle (dump inputs from a hooks-only base binary, as phase 44 `bin_dump`): GPU port vs original
  host code <=1 ULP on every output; if not met, `hport` (port compiled for host) = original bitwise, and
  shared-libm + FMA-off + host `-Mnovect` oracle = 0 differences, then GPU-vs-GPU gating needs the user's decision.
- **G-diag**: for diagnostic-only options, prognostic history fields byte identical option on vs off (see 5.2).

### Stage 0 — baseline (no code)
See section 4. Output: per-arm s/step, attribution of the host-fallback cost per component, host-fallback reference
wrfout for later gates, and the two UNVERIFIED feasibility checks (Noah LSM on the CONUS input; restart with
WRF-Solar options from a base-config restart).

### Stage 1 — MYNN envelope (track `MYNNSOL`) — dependency: phase-44 MYNN installed
- Patch: COMBINED2 `phys/module_pbl_driver.F:1805-1813` selector: allow `bl_mynn_edmf` in {0,1} and
  `bl_mynn_tkeadvect` .true./.false.; `module_bl_mynnedmf_gpu.F` already keeps the runtime branches
  (`IF (bl_mynn_tkeadvect)` at 1048, `bl_mynn_edmf>0` at 1422, `==1` at 2997/3944) — verify those branches against
  the generator's dead-block list (SPEC: `edmf_dd`, mixscalars etc. removed; edmf=0 not listed).
- Data: `qke_adv` scalar must be present on the device (scalar array, already managed); check the generated driver
  writes `qke_adv` in-kernel and that no host `qke_adv=qke` copy remains on this path.
- Traps: none new expected (generated code checked by `tools/check_gpu.py`).
- Gate: G-off; G-rep; G-1 with the phase-44 MYNN oracle (`oracle/module_mynn_oracle.F`) on edmf=0/tkeadvect dumps
  (CONUS steps 1/2/60 + 5 km coast). MYNN is already accepted GPU-vs-GPU (user 2026-10-20), so the acceptance is
  P-H exact and shared-libm G-P = 0.
- Also check `t2_batch`: with mp=8 the condition at `solve_em.F:708-709` admits any scalar set, so `QKE_ADV` enters
  the batched path although only qni/qnr were audited (F2_audit). Audit the scalar advection/BC path for QKE_ADV.
- Effort: 1-2 days. Expected: removes the largest single host cost (host MYNN = 8.62 s/step on CONUS, phase 44).

### Stage 2 — radiation-driver residency envelope (track `RADRES`)
- Patch `phys/module_radiation_driver.F` only:
  - `residency_supported` (1355-1358): allow `swint_opt` in {0,2}, `solar_opt` in {0,1}, `aer_opt` in {0,1},
    keep `icloud==1`, mp 6/8 (28 added in stage E2).
  - Solar_step every-step block: already `if(residency_supported)` kernels; add device loops for the Deng block
    (1781-1791) and the qc_tot/qi_tot copies (3353-3375).
  - `coszen_loc`/`hrang_loc` (automatic, 1002) -> SAVE allocatable + `enter data create` (pattern 1095-1190);
    keep `calc_coszen` and `radconst` on the host (trap 5: device sin/cos broke identity before) and
    `!$acc update device` the 2-D result.
  - `aer_opt=1`: `aer_time_int` + `aer_p_int` device versions following `ozn_time_int(..., residency_acc)` and
    `ozn_p_int_resident` (5118-5518); `aerodm` (ims:ime,levsiz,jms:jme,12,6) enter data once; `aodtot` 2-D.
  - FARMS-side 2-D loops (3232-3279) and `couple_farms` copy (3323-3338) as device loops.
  - FARMS call itself stays host in this stage (stage 3).
- Traps: (2) pass arrays as dummies, no `grid%` inside kernels (driver already uses dummies); (6) runtime-k
  implicit copyin — use explicit `present`/`default(present)` on new kernels.
- Gate: G-off (production configs unaffected by construction: the envelope only grows); G-rep; **whole-model
  byte identity vs the stage-0 host-fallback reference** for arms `S_diag`, `S_aer` and `S_farms` (only copies,
  zeroing and interpolation without transcendentals move; FARMS still host) — if `aer_p_int` differs, G-1 on it.
- Effort: 2 days.

### Stage 3 — FARMS (track `FARMS`)
- Patch `phys/module_ra_farms.F`: `Farms_driver` -> one `parallel loop gang vector collapse(2)` over (i,j);
  `FARMS`, `SUNEARTH`, `CLEARSKYALL`, `CLEARSKY`, `BIRD`, `WATERMODEL`, `ICEMODEL`, `Integrate_1var/2var`
  `routine seq`; replace the array-section actuals (`qv(i,:,j)`, `qc+qi+qs` sums) and `rhodz/re_*_k(kms:kme)`
  automatics by in-kernel k loops over the 3-D arrays (traps 1, 6); module constants are all PARAMETERs
  (`module_ra_farms.F:12-20`; `G` from module_model_constants), so no `declare` is needed.
- Order dependency: FARMS reads qc/qi/qs after the cloud/Deng modification and before the restore (3303 vs 3346);
  keep the call position.
- Gate: G-off; G-rep; G-diag (with `couple_farms=.false.` prognostics byte identical FARMS on vs off);
  G-1 on SWDOWN2/SWDDNI2/SWDDIF2/SWDDIR2/SWDOWNC2/SWDDNIC2 — acos/exp/log10/`**` make >1 ULP likely -> shared-libm
  oracle 0 -> GPU-vs-GPU (decision). `couple_farms=.true.` arm: G-rep only (prognostic).
- Effort: 1-1.5 days.

### Stage 4 — solar diagnostics (track `SOLDIAG`)
- Patch `phys/module_diag_solar.F`: one collapse(2) kernel; inline the k integrals (no array-section actuals,
  no `MAXVAL` on a section, `rhodz` recomputed per k); `ghi_accum` update stays in the same kernel.
  `phys/module_diagnostics_driver.F:1242` call unchanged (dummies only).
- Gate: G-off; G-rep; G-diag (solar_diagnostics 0 vs 1: prognostics byte identical with Noah LSM; see 5.2);
  G-1 on the 25 outputs: sums are in source order so <=1 ULP expected except `SZA` (device acosf) — UNVERIFIED.
- Effort: 0.5 day.

### Stage 5 — Deng shallow cumulus (track `DENG`)
- Patch `phys/module_shallowcu_driver.F` (TKE copy loops 644-669 -> device; `shc_*_scr` already device-created)
  and `phys/module_shcu_deng.F`:
  - `deng_shcu_driver`: the 3-D pre-loops (w half-level average, `time_avg_3d/2d`, RH/cloud-fraction loop,
    cloud-area leapfrog 383-424) -> collapse(3) kernels; the column loop -> one kernel per batch of columns
    (KF-Eta/Tiedtke pattern, `module_cu_kfeta.F:785-862`): gather -> `deng_shcu` `routine seq` -> scatter.
  - `deng_shcu` and its callees (`CONDLOAD`, `DTFRZNEW`, `ENVIRTHT`, `ENVIRTHT2`, `PROF5`, `TPDD`, `TPDDBG`,
    `TPMIX`, `TPMIXBG`, `GAMMA`, `MINIM`, `MAXIM`) `routine seq`; `TPMIX2/TPMIX2DD/KF_LUTAB` stay host (unused).
  - ~150 per-column `kts:kte` automatics and the tile automatics `CAPEI, RADIUSC, AINCKFI` (79) -> slot-first
    persistent pool (`declare create`, grow on demand; Tiedtke: 123 arrays) (trap 1).
  - `STOP 901-904/907/3414` and the `time_avg` STOPs -> error code returned to the host, raised with the same
    message after the kernel (RRTMG SW `rrtmg_sw_ierr` pattern); `dbg_level` read once on the host; if
    `dbg_level>=10` run the unchanged host path (keeps the monitor diagnostics).
  - `#ifdef DENG_SHCU1D` blocks: not compiled; leave.
  - `AINCKFSA(i,1:100,j)` shift loop, `XTIME1/MAVAIL/RADSAVE/CAPESAVE` 2-D updates inside the column kernel.
- Traps: (3) many by-ref calls with outputs (TPMIX etc.) -> phase-29 scanner; (4) GOTO-based iterations with
  loop-carried locals -> compare -O1/-O2 device results on the oracle, `VOLATILE` where needed (HAILCAST precedent);
  (6) `ITERATIONS`/`NSTEP` data-dependent trip counts -> divergence only.
- Gate: G-off; G-rep (MYNN+Deng and MYJ+Deng arms); G-1 on all `deng_shcu_driver` outputs (RTHSHTEN, RQVSHTEN,
  RQCSHTEN, RQRSHTEN, RDCASHTEN, RQCDCSHTEN, CLDFRA_SH, CA_RAD, CW_RAD, CLDAREA*, CLDLIQ*, RAINSH*, MAVAIL, ...):
  KF-type iterations -> expect >1 ULP -> shared-libm oracle 0 -> GPU-vs-GPU (decision, as phases 24/27/28).
- Effort: 4-6 days (largest code; template KF-Eta phase 24).

### Stage 6 — combined + verification + install (track `COMBINED`)
- Merge stages 1-5 on the post-phase-44 production tree; full ladder: G-off incl. 7-day ocean/coast; G-rep CONUS
  24 h with the reference config; CONUS 7 h timing ABBA (base YSU vs REF) in one allocation; CPU comparison (5.3).
- Effort: 2 days + queue time.

### Second-tier stages (after stage 6, each its own track)
- **E1 `SWINT1`**: `swint_opt=1` 2-D routines as device loops; extend residency. G-1 (log/`**`). 0.5 day.
- **E2 `THOMAERO`**: `mp_physics=28` on the GPU: in `mp_gt_driver` drop `.not.is_aerosol_aware` from `thom_gpu`
  (1875), add the aerosol gathers/emissions/scatters (host versions 2097-2108, 2176-2198) to the device driver,
  check every `is_aerosol_aware`/`wif_input_opt` branch in `mp_thompson` and `calc_effectRad` is device-clean,
  `tnccn_act` update after init; microphysics driver `THOMPSONAERO` case unchanged (perturbation hooks only with
  multi_perturb); add mp 28 to `residency_supported`. Needs mp=28 inputs: without QNWFA/QNIFA in wrfinput
  `thompson_init` builds a climatological profile (1156-1186) — UNVERIFIED that wrf.exe starts from our wrfinput
  with mp=28. Gate as phase 26 (GPU-vs-GPU, shared-libm oracle). `t2_batch` stays off for mp=28 (extra scalars)
  unless audited. 2-3 days.
- **E3 `GTAOD`**: `aer_opt=3`: `gt_aod` collapse(3) kernel (lookup table -> PARAMETER/declare), the `taod5502d`
  sum, `calc_aerosol_rrtmg_sw` (shared with E4). Needs E2. 1-2 days.
- **E4 `RUIZARIAS`**: `aer_opt=2`: `calc_aerosol_rrtmg_sw` + spectral helpers (`module_ra_aerosol.F:397-1437`)
  as kernels; replace the per-call ALLOCATE/deallocate of `tauaer_sw/ssaaer_sw/asyaer_sw` by persistent arrays;
  auxinput15 path (`aer_*_opt=2`) stays host I/O. 1-2 days.
- **E5 `CLDFRA3`**: `icloud=3`: column loop 1683-1715 -> collapse(2) kernel, `cal_cldfra3`, `find_cloudLayers`,
  `adjust_cloudFinal` `routine seq`; drop the `wrf_debug` WRITE at 1701 from device code (debug only); fixed-size
  column arrays. Not usable with Deng (check_a_mundo). 1-2 days.
- **D1 `DIFF1` (only if Q3 = yes)**: `horizontal_diffusion`/`horizontal_diffusion_3dmp` collapse(3) kernels
  (pure stencils) and the `t2_batch` audit for `diff_opt=1`. Gate G-1 (FMA only; expect byte identity with
  `-Mnofma` comparison). 2 days.

## 4. Stage 0 baseline job

`infra/baseline.pbs` = copy of `phase44_myj_hail_20261019/infra/baseline.pbs` (CONUS 6 km, 8 A100 4x2, one quilt
server per node, `select=2:ncpus=64:mpiprocs=5:ngpus=4`, premium, WYOM0247), binary = current production
(checked by sha at start; the post-phase-44 binary if installed by then — MYNN falls back to the host under the
WRF-Solar options in both). Each arm 2 h cold start (00-02 UTC, history at 0 and 2 h, wrfout of repeat 1 kept as
the host-fallback reference), plus GPU memory peak and an iofields file adding
`SWDDIR,SWDDNI,SWDDIF,SWDDIRC,SWDDNIC,SWDDIR2,SWDDNI2,SWDDIF2,SWDOWN2,SWDOWNC2,SWDDNIC2,CLDFRA,COSZEN` to `h`.

Namelist diff against `runs/7792233/namelist.input` (all records are re-read after REWIND, `inc/config_reads.inc`,
so record order does not matter):

```
&physics   (REF arm; partial arms take subsets as listed below)
-  bl_pbl_physics = 1,          + bl_pbl_physics = 5,
+  bl_mynn_tkeadvect = .true.,
+  bl_mynn_edmf = 0,
+  icloud_bl = 0,
+  shcu_physics = 5,
-  sf_surface_physics = 4,      + sf_surface_physics = 2,
-  radt = 9,                    + radt = 5,
+  aer_opt = 1,
+  swint_opt = 2,
+&diags
+  solar_diagnostics = 1,
+/
(unchanged: mp_physics 8, ra 4/4, sf_sfclay 1, cu 0, icloud 1, usemonalb default .false., dynamics)
```

| arm | change vs base | measures |
|---|---|---|
| base | none | reference (0.2369 s/step mean on 7 h, phase 44) |
| S_diag | `solar_diagnostics=1` | every-step Solar_step + solar_diag host cost |
| S_farms | `swint_opt=2` | FARMS + every-step Solar_step |
| S_aer | `aer_opt=1` | residency off on radiation steps + Tegen interpolation |
| S_rad | S_diag + S_farms + S_aer | radiation-side total |
| P_noah | `sf_surface_physics=2` | Noah on this input (feasibility, UNVERIFIED) |
| P_mynn | bl 5 + edmf 0 + tkeadvect + icloud_bl 0 | host MYNN (expected ~8.6 s/step) |
| P_deng | P_mynn + `shcu_physics=5` | Deng host cost |
| REF | full diff above | total host-fallback cost |
| REF_d1 | REF + `diff_opt=1, zdamp=5000.` | reference dynamics (host horizontal diffusion) |

Daytime: the 00-02 UTC cold-start window is night and cloud-free (measured, section 0 item 2). Daylit windows use
Stage 0b (section 0 item 2): REF host-fallback 00->12 UTC writing a 12 UTC restart, then 12->14 UTC restart arms
for REF; partial S_* arms run 00->14 UTC continuously and are timed over 12-14 UTC.
Walltime: base-type arms ~1 min each; MYNN-host arms ~30 min each for 2 h (8.6 s/step x ~190 steps) -> split
into two jobs of <=3 h; Stage 0b ~3 h (walltime 5 h).

Optional: one nsys run of REF (2 h) to attribute the host fallback by UVM fault PC (addr2line method of
`uvm-fault-pc-names-the-host-routine`).

## 5. Validation and gate plan

### 5.1 Cases
- CONUS 6 km (`real_case_ecearth3_2030_6km_30d_derecho_8a100`, 1130x800x51, 8 A100, Thompson, moist): main case
  for all options-on gates and timing; cold-start night windows + the 18 UTC restart for daylit gates.
- 5 km ocean/coast (4 A100, 3 steps / 400 s, history every step): G-off, G-rep, oracle dumps. Inputs are nearly
  dry (QVAPOR <= 6e-6), so clouds, Deng and FARMS' cloudy branch are not exercised there — use for code-path and
  repeat checks only.
- 7-day ocean/coast production arms: G-off only (43/43, 37/37).
- WUS 45 km (2 A100): cheap long runs of the REF config for crash/NaN screening over 30 days (UNVERIFIED that it
  runs with Noah LSM and Deng).

### 5.2 Diagnostic-only vs prognostic options
- Diagnostic-only: `solar_diagnostics`, `swint_opt=2` with `couple_farms=.false.`. The every-step Solar_step only
  recomputes CLDFRA and COSZEN (qc/qi are restored, 3346-3400). Consumers checked: `grid%cldfra` reaches the
  radiation driver, `solar_diag`, CAMUW PBL/shallow cu (`module_pbl_driver.F:2072`) and SSiB only; `grid%coszen`
  reaches Noah-MP (`module_surface_driver.F:3651`) and urban models. So with Noah LSM, no urban and MYNN, turning
  these options on must leave every prognostic history field byte identical (G-diag), and Stage 0 confirms it on
  the host (REF vs REF with `solar_diagnostics=0, swint_opt=0`). With Noah-MP the per-step COSZEN changes Noah-MP
  inputs (upstream behaviour), so G-diag is not applicable there.
- Diagnostic fields themselves (SWDOWN2..., CLRNIDX, SZA, LWP..., GHI_ACCUM): G-1 per call + repeat identity;
  report max ULP and relative error vs the host reference.
- Prognostic-changing: `aer_opt=1/2/3`, `shcu=5`, MYNN envelope, `mp=28`, `icloud=3`, `couple_farms=.true.`:
  full G-1 + G-rep + verification 5.3.

### 5.3 Verification against the CPU
Pristine WRF 4.8.0 ifort (`/glade/derecho/scratch/srahimi/wrf480/WRF/main/wrf.exe`, used by
`real_case_coast_cpu_ref/run_cpu.pbs`) runs the REF namelist unchanged. CONUS 6 km REF 24 h (daylit 12-24 UTC) on
CPU nodes vs GPU, judged against a 3-member GPU THM-perturbation spread (method of `case_comparision/`, memory
"Perturb THM, not T"). CPU node count/walltime for CONUS: UNVERIFIED (no CONUS CPU reference exists).

## 6. Risks and open questions for the user

1. **Scope (Q1)**: core = RAL reference configuration (mp=8, MYNN edmf=0 + tkeadvect, Deng, Noah, aer_opt=1,
   swint_opt=2, solar_diagnostics). Are mp=28 / aer_opt=3 / aer_opt=2 / icloud=3 / swint_opt=1 wanted (tier 2)?
2. **Gating (Q2)**: FARMS, Deng and the MYNN envelope will almost certainly fail <=1 ULP at first order (device
   libm + FMA, iterative schemes). Accept GPU-vs-GPU gating with the shared-libm oracle, as for MYNN/MYJ/cumulus?
3. **Dynamics (Q3)**: the reference uses `diff_opt=1`, whose horizontal diffusion has no `!$acc` and disables
   `t2_batch`. Port it (stage D1) or run WRF-Solar with the case's `diff_opt=2`?
4. **Base tree**: stage 1 depends on the phase-44 install (another session); phase 47 (WRF-Fire) is open in
   parallel — possible conflicts in `module_radiation_driver.F`/`module_first_rk_step_part1.F` (UNVERIFIED).
5. **Daylit testing** needs restarts; restarting WRF-Solar options from a base-config restart is UNVERIFIED.
6. **Moist data**: only the CONUS case has clouds; 5 km arms are dry; mp=28 needs aerosol inputs we do not have
   (climatological fallback in `thompson_init`).
7. **Noah LSM on the CONUS input** (made for Noah-MP) and **usemonalb** (no ALBEDO12M anywhere): reference
   deviations; Noah feasibility UNVERIFIED until Stage 0.
8. **t2_batch** silently admits extra scalars (QKE_ADV) when mp=8 (`solve_em.F:708-709`); audit in stage 1.
9. **Automatic arrays under `mem:managed`** (`coszen_loc`): whether device code may touch them is UNVERIFIED; the
   plan avoids the question by making them persistent.
10. **Upstream defect** (EPS only): `Add_multi_perturb_shcu_perturbations` scales `w` with `pert_deng_t`
    (`module_shallowcu_driver.F:763`) while the remove routine divides by `pert_deng_w` (799).
11. Deng is called every step with no `cudt` and its debug output is per-column on the monitor rank
    (`dbg_level>=10`); the device version must keep a host fallback for debug levels >= 10.
