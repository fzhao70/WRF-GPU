# R2 — capability interaction decision

Written 2026-09-07. Decision: **(a) validate the combination**. The guard
`residency_supported` is **UNCHANGED** by this decision. No ABC23 source file is edited.

## 1. Decision and frozen pin

This records the choice in the [phase plan, R2](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/PHASE_RRTMG_RESIDENCY_MERGE_PLAN.md)
after the R5 comparisons passed within the scope below. It agrees exactly with
[r0/target_pin.json](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r0/target_pin.json),
JSON path `decisions.R2`:

> (a) validate the combination; guard unchanged; G1 carries by hash

The plan recommends (a), with (b) as the documented fallback if R5 fails. R5 was
performed and passed on the three recorded fixtures; this decision is supported by
that earlier evidence. It does not treat the deferred fixtures as tested.

## 2. Evidence licensing the decision

The following are **earlier R5 results**, recorded in
[r5/R5_RESULTS.md, sections 1–5](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r5/R5_RESULTS.md),
job **5847896**, 2026-09-07. They were read for this decision, not re-executed here.
Both arms completed every fixture. The recorded comparator result is **EXACT** on
every output variable and record, with every wrfout byte-identical between arms:

| fixture | variables | differing variables | differing elements | result |
|---|---:|---:|---:|---|
| `combo_2x2` | 281 | 0 | 0 | EXACT |
| `noah_rrtmg_2x2` | 200 | 0 | 0 | EXACT |
| `null_rad_2x2` | 249 | 0 | 0 | EXACT |

R5 reports empty `issues` for all six comparisons, no initial-wrfinput byte
disagreement, and no widened tolerance. These constitute R5 PASS for this scope,
not completion of the full fixture matrix required by plan R5.

R5 section 2 records device execution, so the output agreement is accompanied by
evidence that the changed residency code actually ran:

| fixture | H ACC trace lines / distinct functions | G ACC trace lines / distinct functions | G-only functions |
|---|---|---|---|
| `combo_2x2` | 88,833 / 82 | 89,273 / 85 | `radiation_driver`, `ozn_time_int`, `ozn_p_int_resident` |
| `noah_rrtmg_2x2` | 88,952 / 81 | 89,392 / 84 | `radiation_driver`, `ozn_time_int`, `ozn_p_int_resident` |
| `null_rad_2x2` | 83,233 / 75 | 83,233 / 75 | none |

In that earlier record, H has zero functions absent from G on every fixture. Each
radiation fixture has 440 additional G trace lines and three G-only functions;
the null control has zero G-only functions. R5 section 4 also records nine of nine
available radiative fields spatially varying at t = 20 s on each radiation fixture,
zero of nine at t = 0 s, and zero of three on both null-control records.

## 3. Options not taken

These reasons follow plan R2:

- **(b) Narrow the guard:** adding `sf_surface_physics == 2` would restrict the
  residency path to the previously measured Noah configuration and defer Noah-MP
  coexistence. The plan calls this safe, but says the merged branch then cannot
  use residency and Noah-MP together, which is most of the purpose of the merge.
  It remains the documented fallback if R5 fails; the recorded R5 comparisons
  passed, so that fallback is not taken.
- **(c) Explicit opt-in:** a namelist switch must enable all of A/B/C and assert
  the supported scope. A and C sit outside the driver guard, so the switch must
  also be threaded into `module_ra_rrtmg_lw.F` and `module_ra_rrtmg_sw.F`.
  The plan explicitly says this is not a one-line change. That additional
  implementation is not taken under the plan's recommended (a) and its tested scope.

## 4. Consequence for R4 / G1

**(a) edits no ABC23 source file -> the three live SHA-256 values remain equal to
the readiness assessment's ABC23 values -> R4's G1 carry by hash remains licensed.**
This is also the consequence recorded at `target_pin.json.G1_carry_license`.

The four-way equality is mechanically checked and recorded, with all values, in
[r4/R4_G1_CARRY.md](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r4/R4_G1_CARRY.md):
live sources = `arms.G.abc23_sources` in the pin = `source_files[*].ABC23` in the
readiness assessment = its `isolated_patch_result_sha256[*]`.

Either (b) or (c) would edit `phys/module_radiation_driver.F`, break that file's
equality, and require a G1 re-run for it. Option (c) additionally reaches the LW
and SW files; each changed source would lose its carry. Any byte edit to any of
the three files, including instrumentation, invalidates the carry for that file.
G1 is **carried by hash, not re-executed** in this phase.

## 5. Supported scope and open items

The live [driver guard](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_radiation_driver.F:1191)
was read directly: it includes `id == 1`, `num_tiles == 1`, and `kts == 1` and does
not test `sf_surface_physics`. This decision is bounded to **single domain,
id == 1**, the existing capability restrictions, and the actual R5 fixtures:
`combo_2x2`, `noah_rrtmg_2x2`, `null_rad_2x2`, at **100x100x100, 2x2, 20 s**.
It does not admit nesting or a second domain. A and C remain outside the driver
guard; leaving that guard unchanged does not create a global ABC23 scope switch.

The "existing capability restrictions" above are not left vague. Read directly from
`phys/module_radiation_driver.F:1191-1209`, `residency_supported` is `.false.` unless
**all** of the following hold, and the whole R2(a) decision is bounded by them:

    lw_physics == RRTMG_LWSCHEME    sw_physics == RRTMG_SWSCHEME    mp_physics == 6
    icloud == 1                     swint_opt == 0                  solar_opt_local == 0
    sw_eclipse == 0                 icloud_cu == 0                  aercu_opt == 0
    aer_opt == 0                    id == 1                         num_tiles == 1
    kts == 1                        F_QV .and. F_QC .and. F_QI .and. F_QS
    QI_BL present

and, **only if the optional argument is present** (`module_radiation_driver.F:1198-1203`),
`slope_rad == 0` and `topo_shading == 0`; an absent optional does not reject capability.

and the whole block is inside `#if (EM_CORE == 1) && (WRF_CHEM == 0) && (WRF_CMAQ == 0)`.
Two consequences worth stating plainly: `mp_physics == 6` means **residency engages only
with WSM6**, so this decision says nothing about any other microphysics; and
`sf_surface_physics` does not appear in the predicate at all, which is exactly the gap R2
was raised to resolve and which (a) resolves by evidence (R5) rather than by narrowing.

[R1_VERIFICATION.md](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/R1_VERIFICATION.md)
distinguishes static predicate predictions from runtime observations. Its earlier
not-yet-run status is not used as runtime evidence here; the subsequent R5 record
supplies the output comparisons and ACC execution evidence quoted above. This
decision does not claim to have obtained new predicate prints or run a model.

The following open-item list is quoted verbatim from **R5_RESULTS.md section 5**
and must remain open in the R8 packet:

> NOT established here, and to be recorded as open in the R8 packet:
> - `combo_1x2` -- decomposition coverage (plan §7 defers it);
> - `night` -- an inactive-SW configuration (plan §7 defers it);
> - longer integrations, larger grids, and the 400^3 case;
> - performance, which is R7 and is a separate estimand.

R2 does not establish the R6 lifecycle/memory work, R7 performance, or R8 packet
completion. No compilation, WRF run, batch submission, or source change was made
to write this decision.
