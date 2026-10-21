# Phase 49 round 3 (hydro remaining components), 2026-10-21

Rules: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase46_wrfsolar_20261020/infra/PORT_RULES.md` and
`ROUND3_RULES.md` (same folder) apply, with:
- Tree: `diagnostics/phase49_wrfhydro_20261020/tracks/OPT2/tree/WRFV4.8.0` (= accepted OPT + communicator fix in
  `hydro/CPL/WRF_cpl/module_wrf_HYDRO.F90`). Reference: `tracks/OPT/tree`. Notes `tracks/OPT2/notes/<AGENT>.md` +
  `<AGENT>.patch` (diff -u vs OPT); compile dir `tracks/OPT2/cc_<AGENT>/`.
- Existing design to follow: `tracks/PORT/notes/HYDRT.md` (selector `hydro_gpu_enabled()`, `HYDRO_GPU_FORCE_HOST=1`
  host path unchanged = reference; `!$acc wait(1)` before host/MPI access; scatter-adds -> ordered gathers; ordered
  sums), `tracks/OPT/notes/FIX49.md` (grouped device halo `MPP_LAND_COM_GRP_DEV`; use it for new device halos),
  `tracks/PORT/notes/HYDNMP.md` (Noah-MP hydro maps).
- Shared file `hydro/HYDRO_drv/module_HYDRO_drv.F90`: several agents may need selector/call-site lines there. Keep
  your edits small, inside clearly commented blocks naming your agent, and re-read the file immediately before each
  edit (other agents edit it concurrently). Same for `hydro/MPP/mpp_land.F90`.
- Compile check: the Casper login node has no `mpif90`; run `infra/cc_hydro.sh` (and the WRF `cc1.sh`) on a
  Derecho login node (`ssh derecho` then the same command), compiling the hydro chain in dependency order into your
  cc dir (see `tracks/PORT/notes/HYDBUILD.md`). PBS jobs, if your brief allows them, go to Derecho with
  `qsub -q main@desched1` (or `develop@desched1`), account WYOM0247, `-l job_priority=premium`.
- Test cases: existing `case_T1`, `case_T1w` (synthetic Fulldom, `HYDCASE.md`, generator `case_T1/make_fulldom.py`).
  If your component is not exercised by them, create a variant `case_T1<x>/` (copy + your generator changes) and
  document how it exercises the component. Give the lead the exact arms (GPU vs `HYDRO_GPU_FORCE_HOST=1`, repeat).
- Acceptance: GPU vs host path byte identical where the arithmetic has no transcendentals (as HYDRT achieved);
  otherwise GPU-vs-GPU gating (accepted) with documented libm/FMA sites.
