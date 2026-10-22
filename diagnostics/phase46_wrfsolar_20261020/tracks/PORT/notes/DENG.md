# DENG: OpenACC port of the Deng shallow cumulus scheme (shcu_physics=5), phase 46 stage 5

Agent DENG, 2026-10-20. Tree `tracks/PORT/tree/WRFV4.8.0`, base = COMBINED2 (phase 44).
Patch: `notes/DENG.patch` (diff -u vs COMBINED2). Generator and inputs: `cc_DENG/gen.py`, `cc_DENG/hdr.F90`,
`cc_DENG/drv_gpu.F90` (gen.py builds `module_shcu_deng.F` from the pristine COMBINED2 copy).

## Files changed
- `phys/module_shcu_deng.F` (5440 -> 9971 lines). All original routines are kept byte-identical; only the
  original `deng_shcu_driver` is renamed `deng_shcu_driver_host` (SUBROUTINE/END lines). New code is added.
- `phys/module_shallowcu_driver.F`, DENG case only (old lines 644-675): TKE copy loops -> device kernels,
  `!$acc wait(1)` inside the EPS `pert_deng` branch. Other schemes' paths unchanged.

## Structure
| routine | what | where it runs |
|---|---|---|
| `deng_shcu_driver` (new wrapper, same interface) | `get_wrf_debug_level`; debug level >= 10 or `DENG_SHCU1D` defined -> `!$acc wait(1)`, `!$acc update self(tke,kth,bbls)`, `deng_shcu_driver_host`; else `deng_shcu_driver_gpu` | host |
| `deng_shcu_driver_host` | original driver, unchanged (calls original `deng_shcu` with its monitor-rank prints) | host |
| `deng_shcu_driver_gpu` | device driver, all kernels `async(1)`, `default(present)`, one `wait(1)` at the end | device |
| `deng_shcu_gpu` | `routine seq` twin of `deng_shcu`, one column per thread | device |
| `CONDLOAD_GPU, DTFRZNEW_GPU, ENVIRTHT_GPU, PROF5_GPU, TPDDBG_GPU, TPMIX_GPU, GAMMA_GPU, MINIM_GPU, MAXIM_GPU` | `routine seq` twins of the callees | device |
| `deng_ws_alloc`, `deng_time_avg_fctr` | pool allocation (grow on demand); scalar part of time_avg_2d/3d incl. the TST<=0 check (now `wrf_error_fatal`, same message) | host |

`deng_shcu_driver_gpu` kernels (same statements per element/column as the host driver):
1. w half-level average + 10-min running mean -> W0AVG (collapse(3); `w_at_half`, `w_at_half_mean` tile
   automatics become kernel scalars); PBLHAVG (collapse(2)); TKEAVG (collapse(3)). All three IF branches of
   `if_avg_w/pbl/tke` are ported (only the `1/0/0` branches are live).
2. RH / CS / CA_RAD / CLDFRA_SH / CW_RAD (collapse(3)); tile automatic `RH` -> persistent `dg_rh`.
3. Column kernel per batch of up to `deng_maxslot = 65536` columns (one batch for tiles <= 65536 columns):
   zero tendencies, gather into the slot-first pool `dw_*(islot,k)`, `CALL deng_shcu_gpu`, scatter to
   R*SHTEN, XTIME1/MAVAIL/RAINSHVB, AINCKFSA shift, RADSAVE/CAPESAVE. Tile automatics CAPEI/RADIUSC/AINCKFI
   -> persistent `dg_capei/dg_radiusc/dg_ainckfi`; per-column error code -> `dg_ierr(i,j)`.
4. `reduction(max)` over `dg_ierr` (one small kernel, explicit `copy(dengerr)`).
5. NBC leapfrog: the two original 3-D loops fused element-wise (CLDAREAC/CLDLIQC tile automatics -> scalars;
   both loops touch only element (i,k,j) plus CLDDPTHB(i,j)).
6. `!$acc wait(1)`; if an error code is set: `wrf_error_fatal` ('deng_shcu: STOP 901..904/907' or the
   original ice-settling text 'IN SUB. SHALLOW (ICE SETTLING), NSTEP TOO LARGE, PROBABLY NAN').

Element-wise 3-D loops use loop nest (j,k,i) instead of (j,i,k) (coalescing); element-independent, no
result change. Dropped dead copies in the gather: `TH1D` (not an argument of deng_shcu) and `QC1D`
(`QC0_expl` is only read inside `#ifdef DENG_SHCU1D`).

`deng_shcu_gpu` = mechanical copy of `deng_shcu` (generated, verified by a reverse-mapped diff: the only
differences are listed here):
- the 21 column dummies (U0..TEN_RADS0, Q0, QVTEN..QCDCTEN), Z_AT_W0 and all 87 kts:kte + 6 kts:kte+1 local
  arrays -> module pool `dw_<name>(islot,k)` (`!$acc declare create`, slot first; 115 arrays);
  `QC0_expl` dropped (unreferenced outside DENG_SHCU1D);
- scalar dummies `VALUE`; new dummies `islot` (in) and `ierr` (out);
- `#ifdef DENG_SHCU1D` blocks and the 5 `wrf_dm_on_monitor()/dbg_level>=10` print blocks removed (the
  `IF(ISTOP.EQ.1)` block contained only a print), `CALL get_wrf_debug_level` removed;
- `STOP 907`, `STOP 901..904`, ice-settling `STOP` -> `ierr = code; RETURN`;
- calls to the `_GPU` twins; `MINIM(tlong,..)`/`MAXIM(tshort,..)` -> `MINIM_GPU(islot,..)`/`MAXIM_GPU(islot,..)`
  which read the pool rows `dw_tlong/dw_tshort` (no array section is passed: no device malloc);
- rule-7 initialisation block at entry (below); VOLATILE (below).
Callee twins: name, `!$acc routine seq`, `VALUE` on INTENT(IN) scalars, DATA constants -> PARAMETER with the
same literals (ENVIRTHT, PROF5, GAMMA); bodies unchanged.

Stays host only: the original routines (debug path); `TPDD`, `TPMIXBG`, `ENVIRTHT2`, `TPMIX2`, `TPMIX2DD`,
`KF_LUTAB(BG)`, `interp1d` (not called by deng_shcu; their calls are commented out), so the KF lookup tables
(TTAB/QSTAB/THE0K/ALU, only read by ENVIRTHT2/TPMIX2*) need no device copy; `deng_shcu_init`.

## Selector / residency
Device code runs only inside `CASE (DENGSHCUSCHEME)` (shcu_physics=5) and only for debug level < 10 without
`DENG_SHCU1D`. No other scheme, selector or production path changes. With debug level >= 10 the run uses the
unchanged host code (slow: managed-memory page migration) and keeps the monitor-rank diagnostics.

## Rule 7: locals the original can read before writing (initialised in deng_shcu_gpu only)
gfortran -O2 -Wmaybe-uninitialized on the original plus reading: `AINCM1` (real: `AINCMX=MIN(AINCMX,AINCM1)`
sits outside the `IF(UER-DER>0)` that sets it; KF-Eta has the MIN inside) -> 1000. (= AINCMX start value, the
MIN is then a no-op); `PPR, FRC, BCOEFF, ACOEFF` -> 0.; `L5, LVF, K0, LDT` -> 1 (indices, kept in bounds).
Arrays: the pool persists across columns and steps, so all 93 local work arrays are zeroed for the slot at
entry (e.g. `TVQU(KLCL)` is read before written when the PBL top is above the LCL, K=KKPBL>=KLCL). Cost
~93 coalesced stores per level per column; can be pruned to the proven read-before-write arrays later.

## Rule 4: VOLATILE
- `deng_shcu_gpu`: `TDER` (GOTO 141 loop), `NCOUNT, KFLAG, AINC, UPDINC, TDER2, PPTFL2, PPTML2` (GOTO 175 loop),
  `WTW, RL, IFLAG, QNWFRZ` (carried across loop60 levels and passed by reference to CONDLOAD_GPU/DTFRZNEW_GPU,
  the HAILCAST pattern).
- `TPMIX_GPU`: `T0, T1, F0, F1, ITCNT`; `TPDDBG_GPU`: `T0, T1, T2, F0, F1, F2, ITCNT` (GOTO 90 secant loops).

## Transcendentals now on the device (accepted for the new scheme; gate GPU-vs-GPU + shared-libm oracle)
EXP (RH/CS kernel, saturation pressure, theta-e, CONDLOAD, PROF5), ALOG/LOG (LCL, ENVIRTHT, pressure
interpolation), SQRT, real `**` (powf: Exner, cloud radius, autoconversion, sedimentation), GAMMA_GPU
(EXP/LOG; SIN only for X<=0, not reached: X = 3.41, 3.8).

## Compile check (`infra/cc1.sh`, NVHPC 25.9, no -w)
| file | rc | NVFORTRAN-W (base) | severe | implicit copy |
|---|---|---|---|---|
| phys/module_shcu_deng.F | 0 | 0 (0) | 0 | 0 |
| phys/module_shallowcu_driver.F (after deng, same cc dir) | 0 | 0 (0) | 0 | 0 |

All new compute constructs report `Generating default present(...)`. cubin of module_shcu_deng.o
(`cuobjdump -xelf`, `nvdisasm`): 0 `(malloc)`/`(free)` calls; `deng_shcu_gpu` REG 254, STACK 0 (object);
column kernel REG 85.

## Scanner
`scan_byref.py --loose` on both files: **0 candidates**. `--pairs` (diagnostic) lists 4 S1->call pairs without
S2 (stores of TU/QU/RLIQ/RICE(NK1) right before the first TPMIX_GPU call in loop60), not the bug pattern.

## Risks
1. VOLATILE set is a judgement (rule 4); the -O0 vs -O2 device oracle / host replay must confirm it (HAILCAST).
2. Pool memory: (108 x nk + 7 x (nk+1)) x nslot x 4 B, e.g. 1.48 GB for nk=49 at 65536 slots (smaller
   tiles allocate only their column count). `deng_maxslot` is the knob.
3. `deng_shcu_gpu` uses 254 registers: low occupancy; performance not measured.
4. AINCM1 initial value (1000.) is a choice where the original reads garbage; the other initialisations only
   affect paths that read undefined values on the host as well.
5. Errors abort after the whole step's kernels (the original STOPs immediately); message text is
   'deng_shcu: STOP <code> ...' via wrf_error_fatal instead of a bare STOP.
6. Module pool is shared: OpenMP tiles (num_tiles>1) are not supported (same as KF-Eta/Tiedtke ports).
   Nested domains with different tile shapes reallocate the dg_* tile scratch on each switch (correct, slower).
7. Outputs (CA_RAD, CW_RAD, CLDFRA_SH, R*SHTEN, CLDAREA*/CLDLIQ*, ...) are written on the device; the driver
   waits queue 1 at exit, so later host readers (radiation-driver Deng block, owned by RADFARMS) see them.
8. Upstream EPS defect left as is (Add_ scales w with pert_deng_t, Remove_ divides by pert_deng_w).

## Run-time checks needed
- Namelists: `shcu_physics=5` with `bl_pbl_physics=5` (MYNN, `bl_mynn_edmf=0` since edmf>0 forbids shcu) and
  with `bl_pbl_physics=2` (MYJ, sf_sfclay_physics=2); `icloud /= 3`, `icloud_bl=0` (check_a_mundo 600-647,
  1785-1797). Daylit 12->14 UTC window from the REF restart (plan sec. 0.2) so convection and NBC are active.
- G-off (production arms without Deng) byte identical; G-rep (MYNN+Deng, MYJ+Deng) repeat identity.
- Compare RTHSHTEN, RQVSHTEN, RQCSHTEN, RQRSHTEN, RDCASHTEN, RQCDCSHTEN, CLDFRA_SH, CA_RAD, CW_RAD, CLDAREAA/B,
  CLDLIQA/B, WUB, W0AVG, TKEAVG, PBLHAVG, RAINSH, RAINSHV, RAINSHVB, MAVAIL, XTIME1, CAPESAVE, RADSAVE,
  AINCKFSA, CLDDPTHB, CLDTOPB, LTOPB, KDCLDTOP, KDCLDBAS, PBLMAX (needs IOFIELDS for the non-history ones).
- Host reference: same case with `debug_level=10` (host path) vs GPU; -O0 device build for the VOLATILE oracle.
- rsl: no 'deng_shcu: STOP' / ice-settling abort; nsys: no device malloc, Deng kernel time per step.
