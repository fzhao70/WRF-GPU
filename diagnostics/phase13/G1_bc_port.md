# Phase 13C / C1 — specified-BC GPU port, G1 ORACLE

**Date:** 2026-09-15. **Reference commit (pre-port):** `039a7c8c0`.
**Job:** 5941639 (casper36). **Artifacts:** `oracle/` (`bcoracle.F90`, `bcorc_cfg.F90`,
`bc_pre.F90`, `bc_posth.F90`, `bc_postd.F90`, `g1_bc.pbs`, `g1_bc.log`).

## 1. Scope

Five routines, 24 new kernels, two files:

| routine | file | kernels | share of GPU UM faults/step |
| --- | --- | --- | --- |
| `spec_bdyupdate` | share/module_bc.F | 4 | 18.0% |
| `set_physical_bc3d` (open branches) | share/module_bc.F | 6 | 16.1% |
| `spec_bdyupdate_ph` | dyn_em/module_bc_em.F | 4 | 14.5% |
| `set_physical_bc2d` (open branches) | share/module_bc.F | 6 | 5.9% |
| `zero_grad_bdy` | share/module_bc.F | 4 | 0.8% |

55.3% of GPU unified-memory page faults per step, and 56.9% of host-side faults, per
`phase0/PHASE13B_ATTRIBUTION_RESULTS.md` (job 5941495).

**`share/module_bc.F` is a pure-insertion diff: `git diff` shows zero deleted lines.** Every
executable statement is untouched; the change is 24 directives plus four header comments.
`dyn_em/module_bc_em.F` has one substantive change, see §2.

**The SYMMETRY branches are deliberately not ported.** `symmetric_*` is a separate namelist
option and is false whenever `specified` is what activates this path, so porting them would be
dead code carrying live risk.

**Why this was worth doing at all:** only the PERIODIC branches of `set_physical_bc2d/3d` were
ported previously (the 12 pre-existing directives all sit inside `periodicity_x`/`_y`). The
`open_xs/xe/ys/ye` guards read `IF( open_?? .or. specified .or. nested )`, so for a real case
with `specified=.true.` they are live on every call and were entirely host-side. That is why
the earlier periodic-BC work bought nothing for a real case.

## 2. The one non-directive change

`spec_bdyupdate_ph` had a local automatic array `REAL, DIMENSION(its:ite,jts:jte) :: mu_old`.
It is written and read inside the same `(i,k,j)` iteration, its value does not depend on `k`,
and nothing outside the four strip loops reads it — it was only ever a temporary. As an array
inside a device kernel it would have become a device-heap allocation. It is now a private
scalar `mu_old_s`. Mutant `m4` exists specifically to prove that substitution carries the right
value.

## 3. Design

Three arms over one deterministic input set per (routine, variable) case:

| arm | source | runs on |
| --- | --- | --- |
| PRE | pre-port source, all `!$acc` commented | host |
| POSTH | ported source, all `!$acc` commented | host |
| POSTD | ported source, directives live | device |

**The claim is EXACTNESS on BOTH arms, which is stronger than the sst_skin port could make.**
These routines are copies and `+ - * /` only — no `exp`, no `sqrt`, no `x**y` — so the device
libm cannot enter and there is no legitimate source of any difference. Any nonzero `ndiff` is
a port defect, not a floating-point floor. `spec_bdyupdate_ph` is the only one doing real
arithmetic (three divides per point); if contraction ever mattered it would show there, and the
`nofma` arm settles it.

Geometry: 40x32x12, single tile covering the whole domain, so all four physical edges are
on-processor and every `open_??` branch and every strip is reachable. 12 variable codes
(`u v w t p m h x y U V T`) to reach the staggering, `k_end`, and `open_bc_copy` paths.

## 4. Result

    CODEGEN normal   cases compared: 60   failures: 0   G1-BC: PASS
    CODEGEN nofma    cases compared: 60   failures: 0   G1-BC: PASS

Every routine bit-identical on host AND device, all 12 variables, both codegens.
Elements written per case (proof the case did something): `spec_bdyupdate` 1496-1518,
`zero_grad_bdy` 1496-1632, `spec_bdyupdate_ph` 1496-1518, `set_physical_bc3d` 5346-5412,
`set_physical_bc2d` 474-480.

Mutants, all five required to fail:

    m1_wrong_src_plane    DIFFER  429-440/case   set_physical_bc3d reads the wrong plane
    m2_drop_yend_strip    DIFFER  429-468/case   all three strip routines
    m3_drop_third_write   DIFFER  429-440/case   set_physical_bc3d, one of three writes
    m4_mu_old_sign        DIFFER  1496-1518/case spec_bdyupdate_ph, EVERY written element
    m5_drop_inner_clamp   DIFFER  22-24/case     zero_grad_bdy i_inner/j_inner

`m4` moving every written element is the evidence that the `mu_old` -> scalar substitution
carries the array's value rather than accidentally agreeing with it.

## 5. Honest limits

- **4 of the 60 cases have no power.** `set_physical_bc3d` and `set_physical_bc2d` with
  lowercase `m` and `h` wrote ZERO elements, because those variable codes do not set
  `open_bc_copy`, so the open branches never fire. That is correct behaviour, not a defect,
  but those four cases prove nothing about the port. Real coverage is 56 cases, not 60. The
  oracle prints `<< wrote 0 elements: case has no power` rather than counting them as passes —
  a silent pass there would have been indistinguishable from a real one.
- G1 exercises a SINGLE-TILE, single-rank geometry. Multi-rank behaviour (which edges a given
  rank owns, and the `ips/ipe` patch tests) is not covered here and belongs to G3.
- `spec_zone` is fixed at 1 (the Registry default, `Registry.EM_COMMON:2980`). Wider spec zones
  change the outer strip-loop trip count, not the kernel, but are untested.
- The oracle links a 13-logical stand-in for `grid_config_rec_type` plus `bdyzone = 4`, not the
  real `module_configure`. Justified by extracting each of the five routines and finding no
  `USE` and no `CALL` inside any of them.
- The only preprocessor conditionals in these routines are `#if defined(INTEL_ALIGN64)` around
  `!DEC$` comment directives, which are inert in this build either way. (Contrast the
  `sst_update` oracle, where a missing `-DEM_CORE=1` silently compiled the wrong lake-model
  branch — see `phase0/sstupd_port/oracle/G1_RESULTS.md`.)

## 6. Next

G2 BUILD (one-object arms), G3 MODEL on `phase13_real_case_1` including a multi-rank
decomposition arm and the periodic 400^3 LES as a null control (the specified branch is
unreachable there, so that run must be byte-identical), then G4 AUDIT against
`--reference-commit 039a7c8c0`. Performance measured under the G4 interlock, never gated.
