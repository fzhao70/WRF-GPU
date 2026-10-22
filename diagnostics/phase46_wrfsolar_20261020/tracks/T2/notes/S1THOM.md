# S1THOM: Thompson aerosol-aware (mp_physics=28) on the GPU (phase 46 E2 THOMAERO, 2026-10-21)

Tree `tracks/T2/tree/WRFV4.8.0`; reference = `tracks/OPT/tree/WRFV4.8.0`. Patch: `S1THOM.patch` (diff -u vs OPT).

## Files changed
- `phys/module_mp_thompson.F` (`mp_gt_driver` only; +148/-1 lines).
- `phys/module_microphysics_driver.F`: **unchanged** (cmp identical to OPT). The `THOMPSONAERO` case has no host loop
  over QNWFA/QNIFA in the default configuration. Only two hooks touch the case, both off by default:
  `Add/Remove_multi_perturb_mp_perturbations` (only with `multi_perturb=1`, and they touch qv/qc/qi/qs/qni, not
  aerosols) and `fire_emis_simple_plumerise` (only with `aer_fire_emit_opt>0`). Both stay on the host.

## What was ported (mp_gt_driver)
1. Selector: `thom_gpu = .not.is_hail_aware .and. PRESENT(snow*/graupel*)`, then, when `is_aerosol_aware`,
   `thom_gpu=.false.` unless nc, nwfa, nifa, nbca, nwfa2d, nifa2d, nbca2d, aer_init_opt and wif_input_opt are all present.
   The THOMPSONAERO call passes all of them. For mp=8 (`is_aerosol_aware=.false.`) the value is the same as before.
   The radar-diagnostic step (`diagflag .and. do_radar_ref==1`), WRF_CHEM and hail-aware mp=38 keep the host path.
2. New device branch `IF (is_aerosol_aware)` around a copy of the mp=8 chunk loop. The mp=8 kernel is unchanged and
   sits in the ELSE branch. It reuses the phase-38 heavy-first order (`thom_key`/`thom_perm`) and the slot workspace.
   - Kernel 1 (`default(present)`, same private list as mp=8): the host i_loop body in host order. Gather now reads
     nc/nwfa/nifa from the fields, and nbca when wif_input_opt==2 (else 0). Graupel ng/qb init is the non-hail branch
     as in mp=8. Then `mp_thompson(aer_opt_d, wif_opt_d, ...)`, precipitation, and the surface emissions
     `nwfa1d(kts) += nwfa2d*dt_in`, `nifa1d(kts) += nifa2d*dt_in`. If wif_input_opt/=2: `nbca1d(kts)=0` and `nbca=0`.
     Then the scatter of nc/nwfa/nifa, the scatter of qv..th with the negative-qv fix, and calc_effectRad.
   - Kernel 2 (wif_input_opt==2 only, `default(present)`): `nbca1d(kts) += nbca2d*dt_in`, then scatter of nbca from the
     same slot. It is separate because `grid%qnbca2d` is a 1x1 placeholder unless package `use_wif_input_bc`
     (wif_input_opt==2) is active. Kernel 1 never names nbca2d. Per element the values are the same as the host
     (the nbca statements depend only on nbca's own slot).
   - Not copied (no effect on results): the host's dead `nwfa1 = nwfa2d(i,j)` and `pcp_*` stores, and the debug-only
     qc_max..ni_max/WARNING bookkeeping (wrf_debug 150; mp=8 device path also omits it).
3. `mp_thompson` / `calc_effectRad` (`routine seq`, shared with mp=8, not modified). Every `is_aerosol_aware`,
   `aer_init_opt` and `wif_input_opt` branch is device-clean:
   - Only PARAMETER constants: ta_Na/ta_Ww/ta_Tk, naIN1, naCCN*, Nt_c_max, R_uni, ar_volume.
   - Only declare-create tables: tnccn_act, t_Nc, tpc_wev/tnc_wev.
   - Called functions are `routine seq`: activ_ncloud, iceDeMott, iceKoop, Eff_aero.
   - No WRITE, STOP, wrf_debug or array-section actuals.
   The aerosol process rates (pna_*, pnd_*, pnb_*, pni/pri_iha) and nwfa/nifa/nbcaten are zeroed in the existing
   zeroing loop. No new uninitialised reads were found and no locals had to be initialised. When aerosol-aware,
   mp_thompson gets the same values and the same present() status as on the host.
4. Tables: `is_aerosol_aware` and `tnccn_act` were already in `!$acc declare create` and in the one-time
   `update device` (`thom_dev_ready`). That update runs at the first GPU call, after thompson_init/table_ccnAct
   (CCN_ACTIVATE.BIN read + bcast), so the device sees the read table. No change was needed.

## Transcendentals newly executed on the device (only with mp=28; GPU-vs-GPU gating)
These were compiled before but unreachable on the device:
- activ_ncloud: 4x LOG.
- iceDeMott: 2x pow (`(-tempc)**3.33`, `nifa_cc**(...)`).
- iceKoop: ALOG, 2x EXP, `10.**`.
- Aerosol droplet-evaporation branch: DSQRT (correctly rounded), DLOG, ALOG10.
Everything else in the mp=28 column path is also used by mp=8. No reassociation was done: kernel 1 is a statement
copy of the host body.

## Checks
- Compile check (`infra/cc1.sh` flags; run through a Casper copy of the script, same nvhpc 25.9 install, because the
  Derecho environment.sh does not load on crlogin): rc=0, severe=0, warnings 2 = base 2 (the same W-0093),
  implicit-copy lines 9 = base 9 (all in the unchanged existing kernels). New kernels: `Generating default present(...)`,
  no implicit copy. Logs: `cc_S1THOM/module_mp_thompson.log`, `cc_S1THOM/base/module_mp_thompson.log`.
- SASS (cuobjdump, addresses and line-number kernel names stripped): `mp_thompson`, `mp_thompson_$39`,
  `calc_effectRad`, activ_ncloud, iceDeMott, iceKoop, Eff_aero, rslf/rsif and the mp=8 driver kernel (old 1916 -> new
  2067) are **identical** to base. The key kernel (1881 -> 1888) differs only in the embedded file identifier.
  No malloc/free in any kernel. So mp=8 device code is unchanged, and the host changes are the selector and one IF.
- `scan_byref.py --loose` on both files: 0 candidates (`cc_S1THOM/scan_byref.tsv`).

## Does wrf.exe start from our CONUS wrfinput with mp=28? Yes, by code reading
- `real_case_ecearth3_inputs/2030_real1/wrfinput_d01`: global attribute MP_PHYSICS=51. It has QNCLOUD, QNICE and QNRAIN,
  and no QNWFA/QNIFA/QNBCA/QNWFA2D/QNIFA2D. wrfbdy has only QNCLOUD/QNICE/QNRAIN boundaries.
- Package `thompsonaero` allocates qnc,qnwfa,qnifa,qnbca, qnwfa2d and qnifa2d. Missing input fields are not fatal:
  the generated reads (e.g. `inc/wrf_bdyin.inc`) never test `ierr`, so the fields stay 0. The same wrfinput already
  runs with mp=8.
- No use_aero_icbc, so `aer_init_opt=0`. `wif_input_opt=0` by default, so `qnbca2d` is the 1x1 placeholder and is
  never read (the kernel-2 split above). With aer_init_opt=0, aerosol BCs are `flow_dep_bdy` (solve_em ~3208), so no
  aerosol wrfbdy is needed.
- `thompson_init` (start_of_simulation): the domain max of nwfa < eps, so it builds the climatological profile
  (module_mp_thompson.F 1166-1186: naCCN1+naCCN0*exp(-dz/h_01-scaled)). It also sets
  `nwfa2d = nwfa(k=1)*0.000196*(50/z1)`. nifa gets the same kind of profile (1204-1218). nifa2d is not an argument of
  thompson_init and is not in wrfinput, so it stays 0 (no IN surface emission unless dust_emis=1).
- `table_ccnAct` opens `CCN_ACTIVATE.BIN` (fatal if missing). It is in the case `run/` (symlink to
  phase13_real_case_1/inputs/assets), and `infra/conus.pbs` line 29 links `run/*` into every arm.
  qr_acr_qg_V4/qr_acr_qsV2/freezeH2O are the same non-hail tables as mp=8 (conus.pbs line 30).
- QNCLOUD from wrfinput (real.exe mp=51) becomes the initial nc. check_a_mundo only resets grav_settling to 0 for
  mp=28, and has no fatal check for aer_init_opt=0 / qna_update=0.

## Other mp=28 costs outside my files (for the lead)
- `t2_batch` stays .false. for mp=28: the scalar clause allows only mp_physics==THOMPSON (solve_em.F 700-701).
  Six scalars are advected instead of two.
- Radiation residency for mp=28 is the other agent's change (module_radiation_driver.F).
- `bulk_dust_emis` (solve_em ~3982, dust_emis=1) and multi_perturb hooks are host and off by default.

## Test for the lead (CONUS 6 km, `infra/conus.pbs`)
1. mp=8 byte identity: production arm (no edits) with T2 bin vs OPT bin. All wrfout md5 identical.
   Optional: the phase 26 Thompson gates (ocean/coast dry + wet).
2. mp=28 arms, edits `mp_physics=28` (leave wif_input_opt/aer_init_opt default), RUNH=2:
   `t2_mp28` (T2 bin) twice (repeat identity) and `opt_mp28` (OPT bin = host mp=28).
   - Compare QNWFA, QNIFA, QNWFA2D (h flag), QNCLOUD, QNRAIN, QNICE, QCLOUD, QRAIN, QICE, QSNOW, QGRAUP, QVAPOR, T,
     RAINNC, SNOWNC, GRAUPELNC, T2.
   - Also RE_CLOUD/RE_ICE/RE_SNOW if output. QNBCA must be 0 everywhere.
   - Expected: T2 repeats byte identical; T2 vs OPT differ only at libm/ULP level, growing with time (GPU-vs-GPU
     gating accepted).
   - Sanity: QNWFA at t=0 is non-zero (climatological profile, ~3.5e8 kg-1 near the surface over low terrain).
   - Timing: mp=28 microphysics step time should be close to mp=8 on GPU (OPT/host mp=28 is far slower).
3. Optional, exercises kernel 2: one extra T2 arm with `mp_physics=28; wif_input_opt=2`. thompson_init then also builds
   the nbca climatology and nbca2d. Pass only if it starts (it needs the use_wif_input_bc package fields; untested here).
   Otherwise kernel 2 stays untested and the risk is limited to wif_input_opt=2 runs.
