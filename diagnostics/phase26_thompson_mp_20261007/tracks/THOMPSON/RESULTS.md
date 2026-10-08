# Thompson OpenACC port: PASS

All SPEC section 6 checks pass for the modified module, with the three exceptions
explicitly approved by the track owner. Only `phys/module_mp_thompson.F` was edited
in the tree; its standalone compile regenerated the permitted `.f90`, `.o`, and
`main/module_mp_thompson.mod` outputs. Runtime CPU/GPU bit identity remains for the
track owner's gates; no WRF build, PBS job, runtime gate, or timing run was performed.

## Changes by SPEC section

1. Added `declare create` and a first-GPU-call `update device` for 107 original
   non-PARAMETER module variables. `thom_dev_ready` is PRIVATE and SAVE. The four
   shadowed scalars are absent from both device lists; their original module
   declarations are retained. Full variable list below and in
   `logs/module_variables.txt`.
2. Added PRIVATE, SAVE, slot-first persistent pools and PRIVATE host allocator
   `thom_ws_alloc`. It reuses sufficient capacity with matching kts/kte; otherwise
   it deallocates every allocated pool and reallocates with the original bounds.
   There are no enter/exit-data operations. WRF_CHEM=0 has 193 arrays: 108 REAL,
   79 DOUBLE PRECISION, 1 INTEGER, and 5 LOGICAL. WRF_CHEM=1 adds two REAL arrays.
   Nine REAL arrays extend through kte+1. Driver density is `tw_drho`; the six
   effective-radius locals use separate `te_*` pools. The complete typed inventory
   is `logs/pool_inventory.csv`.
3. Converted `mp_thompson` to `routine seq` with a scalar interface and `islot`
   after jj. The saved Python script performs whole-word, case-insensitive array
   renaming only within the three converted routines, excluding strings/comments.
   Replaced two fixed-array assignments and ten ANY operations by explicit loops.
   Removed two active printing-only debug blocks and the CHARACTER debug buffer.
   All 934 original comment lines, including commented-out code, remain verbatim.
4. Converted `calc_effectRad` and all 11 transitive helpers to `routine seq`.
   Its three whole-array initializations became explicit loops. RE_QC_BG,
   RE_QI_BG, and RE_QS_BG are PARAMETERs in module_model_constants.F:62-64.
   `theta_wetb` c/d DATA arrays became REAL*8 PARAMETER arrays with the identical
   literals, types, ordering, and bounds; neither is assigned. `calc_refl10cm`
   remains host-only and byte-identical, receiving pool-row sections on the host.
5. Added the prescribed synchronous column kernel in batches of at most 32768
   slots, with the specified private scalars and no explicit data clauses.
   Preserved host setup and the original host fallback, including aerosol/hail
   branches, radar, diagnostics, and negative-qv repair order. WRF_CHEM disables
   GPU dispatch; the unreachable kernel is also preprocessed out in that build
   so its GPU call has the required chemistry-free interface.
6. Executed production sed/cpp/standard.exe/cpp preprocessing and the standalone
   production mpif90 command with NVHPC 25.9, cc80, CUDA 12.9, mem:managed,
   -O2, and -Minfo=accel. The successful attempt is `compile.J9l7jm`; its logs,
   preprocessing files, extracted cubin, and complete SASS are retained. Compiler
   inputs, flags, working directory, and include/module paths use the track tree.

## Approved exceptions applied

* `bfall` is an ordinary local REAL with no initializer or SAVE attribute.
  The first executable statement is `bfall = 3*b_coeff - 1`. The original
  `bfall = bv_g_old` statement remains unchanged. On the non-hail path it precedes
  every surviving use; on the hail path the per-call initializer supplies the
  original initial value.
* `Eff_aero` takes an INTEGER selector: 1='r', 2='s', 3='g'. Only the selector
  declaration, three comparisons, and nine call-site actuals changed. All nine
  callers are inside mp_thompson; there are no host-only call sites to update.
  Every helper numerical expression remains unchanged.
* Same-named local REAL scalars `rho_s`, `t1_qg_qc`, `t2_qg_sd`, and `t2_qg_me`
  shadow their module copies in mp_thompson. Their numerical assignments and
  reads retain their original expressions and order. Each is assigned before its
  reads in the same loop iteration. They are removed from module device lists.

The original debug block at lines 3129-3143 only calculates values for WRITE:
vtg1/vtg2 have no other uses; xrho_g/afall are reassigned at 3751-3755 before their
subsequent reads. Removing this block does not change surviving calculations.

## Verification

Standalone compile exited 0. NVFORTRAN reported:

```
  0 inform,   2 warnings,   0 severes, 0 fatal for mp_thompson
```

Full compiler output: `logs/minfo_thompson.txt`; complete traced command and
compiler output: `logs/compile.J9l7jm.txt`. Minfo checker output (line numbers refer
to preprocessed module_mp_thompson.f90):

```
mp_thompson:   2261, Generating acc routine seq
calc_effectrad:   6262, Generating acc routine seq
eff_aero:   5629, Generating acc routine seq
activ_ncloud:   5841, Generating acc routine seq
rslf:   6047, Generating acc routine seq
rsif:   6083, Generating acc routine seq
icedemott:   6113, Generating acc routine seq
icekoop:   6188, Generating acc routine seq
theta_e:   6703, Generating acc routine seq
t_lcl:   6738, Generating acc routine seq
t_dew:   6762, Generating acc routine seq
theta_wetb:   6785, Generating acc routine seq
compt_fr_the:   6823, Generating acc routine seq
mp_gt_driver:         Generating NVIDIA GPU code
mp_gt_driver:       1862, !$acc loop gang, vector(128) ! blockidx%x threadidx%x
NVFORTRAN-S/F diagnostics: 0
Implicit pool/module copies: 0
PASS
```

The compiler reports implicit copies for driver arguments/grid arrays, as expected
with the prescribed compute construct. There are zero implicit copies of any
`tw_*`/`te_*` pool or module table. The vertical qv-repair loop stays sequential.

`cuobjdump -xelf all module_mp_thompson.o` extracted one sm_80 cubin in the fresh
in-track `tmp/cubin.BWLSwL`. `nvdisasm` disassembled it successfully. The required
`\(malloc\)|\(free\)` search returned zero matches in every one of 22 functions,
including the kernel, both mp_thompson versions, all helpers, and CUDA math
support. Full per-function counts are in `logs/malloc_check.txt`; SASS is
`tmp/cubin.BWLSwL/module_mp_thompson.sm_80.cubin.sass`.

Substitution proof (`python3 tools/subst_check.py`):

```
Original SHA256: PASS (fabf19e2a9073cff886e882b187080bfdf089d3fd40c0fce1d19bc93b1e5e802)
mp_thompson: 1384 computing lines / 1150 assignments matched; 2 SPEC scalarizations; 20 SPEC bookkeeping assignments; 10 approved exception assignments; sequence PASS
calc_effectrad: 50 computing lines / 35 assignments matched; 3 SPEC scalarizations; 0 SPEC bookkeeping assignments; 0 approved exception assignments; sequence PASS
mp_gt_driver: 211 computing lines / 211 assignments matched; 0 SPEC scalarizations; 12 SPEC bookkeeping assignments; 0 approved exception assignments; sequence PASS
Helpers: 11 routines, 96 ordered numerical assignments unchanged
theta_wetb DATA -> PARAMETER: identical literals/types/bounds; no writes to c/d
Original comments: 934 retained verbatim
Unconverted routines: 16 byte-identical
Unmatched statements/lines or other failures: 0
PASS
```

The 10 approved exception assignments are the added bfall initializer and nine
Eff_aero selector actuals. They are reported separately from pure pool renaming.
The checker verifies complete assignments, all their physical continuation lines,
and ordered assignment sequences, accounting explicitly for SPEC scalar loops
and GPU dispatch. The original SHA-256 is verified on every run. Helpers have 96
unchanged ordered numerical assignments; all 16 unconverted routines are
byte-identical. `logs/subst_line_audit.txt` records each computing line and
`logs/changed_line_review.txt` records the reverse-renaming/structural review of
all lines in the three converted routines. `tools/source_audit.py` also passes
with zero storage/call-graph/geometry errors.

## Reproduction and provenance

Run inside this track:

```bash
python3 tools/port_thompson.py --integer-species --local-scalars
python3 tools/subst_check.py
python3 tools/source_audit.py
bash tools/compile_thompson.sh
python3 tools/check_minfo.py
bash tools/check_malloc.sh
```

`tools/module_mp_thompson.F.orig` remains unchanged. `logs/thompson.diff` is the
full final source diff; `tools/port_manifest.json` records pool mappings, types,
module variables, and approved exceptions. Source, generated files, object,
module, cubin, SASS, and Minfo SHA-256 hashes are in `logs/verification_sha256.txt`.
All explicitly created files from the earlier attempts were retained; no existing
files were deleted, moved, or renamed.

The first attempt in the previous turn encountered environment loading that
reset TMPDIR and consequently wrote two preprocessing files outside the track.
The owner approved leaving those files in place; they have not been touched in
this turn. Both verification scripts now restore TMPDIR/TMP/TEMP and cache paths
after sourcing the production environment. The successful compile and disassembly
used fresh directories inside this track. Details: `logs/environment_issue.txt`.

No required verification remains unfinished. The only deviations from the original
SPEC are the approved exceptions and the already reported first-attempt TMPDIR
incident. Runtime correctness/performance gates remain with the track owner.

## Module variables in declare create and update device (107)

```
is_aerosol_aware, is_hail_aware, dimNRHG, mu_c, av_g, bv_g, Sc3
D0i, xm0s, xm0g, nic1, nic2, nii2, nii3
nir2, nir3, nis2, nig2, nig3, niIN2, xDx
Dc, dtc, Di, dti, Dr, dtr, Ds
dts, Dg, dtg, t_Nc, tcg_racg, tmr_racg, tcr_gacr
tnr_racg, tnr_gacr, tcs_racs1, tmr_racs1, tcs_racs2, tmr_racs2, tcr_sacr1
tms_sacr1, tcr_sacr2, tms_sacr2, tnr_racs1, tnr_racs2, tnr_sacr1, tnr_sacr2
tpi_qcfz, tni_qcfz, tpi_qrfz, tpg_qrfz, tni_qrfz, tnr_qrfz, tps_iaus
tni_iaus, tpi_ide, t_Efrw, t_Efsw, tnr_rev, tpc_wev, tnc_wev
tnccn_act, cce, ccg, ocg1, ocg2, cie, cig
oig1, oig2, obmi, cre, crg, ore1, org1
org2, org3, obmr, cse, csg, oams, obms
ocms, cge, cgg, oge1, ogg1, ogg2, ogg3
obmg, oamg, ocmg, t1_qr_qc, t1_qr_qi, t2_qr_qi, t1_qs_qc
t1_qs_qi, t1_qr_ev, t2_qr_ev, t1_qs_sd, t2_qs_sd, t1_qg_sd, t1_qs_me
t2_qs_me, t1_qg_me
```
