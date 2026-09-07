# R1 — combined fixture: what is proven, and what is NOT

Written 2026-09-07 by the supervising session.  Companion to `FIXTURE_PROVENANCE.md`
(authored by the codex implementer).  This file records what the *supervisor*
independently re-derived, because a checker written by the same agent that wrote the
fixture cannot certify the fixture.

## 1. Independently verified against source (not taken from the implementer's report)

| claim | how it was checked | result |
|---|---|---|
| the residency guard has exactly 19 conditions | read `phys/module_radiation_driver.F:1191-1209` directly | 15 namelist-decidable + 4 not = 19; matches the checker's counts |
| `NoahmpGpuCapable` has exactly 84 rejection points | `sed -n '12,147p' NoahmpGpuDriverMod.F90 \| grep -c return` | **84**; matches the checker's 68 + 16 |
| `solar_opt_local` traces to a namelist key | `dyn_em/module_first_rk_step_part1.F:288` | `solar_opt=config_flags%solar_diagnostics` — the checker's mapping is correct |
| `sw_eclipse` traces to a namelist key | `dyn_em/module_first_rk_step_part1.F:486` | `SW_ECLIPSE=config_flags%ra_sw_eclipse` — correct |
| `icloud_cu` is 0 for this fixture | `phys/module_physics_init.F:1194-1207` | 0 unless `cu_rad_feedback` is true or `cu_physics==mskfscheme`; with `cu_physics=0` and `cu_rad_feedback=.false.` it is 0 — correct |
| `radt=0` really gives radiation every step | `phys/module_physics_init.F:2276-2277` | `STEPRA = nint(RADT*60./DT)` then `max(STEPRA,1)`: 0 -> clamped to 1 — correct |
| the nine Registry defaults the checker cited | grepped `Registry/Registry.EM_COMMON` for each | all nine as claimed; `use_theta_m` defaults to 1, so the two parent fixtures do **not** diverge on it |

## 2. Supervisor edit to the implementer's output

The implementer left six guard-relevant keys (`swint_opt`, `aer_opt`, `aercu_opt`,
`slope_rad`, `topo_shading`, `ra_sw_eclipse`) plus `cu_rad_feedback` implicit at their
Registry defaults.  Defensible, but a fixture whose correctness rests on a default is
one Registry edit away from silently testing the wrong thing.  All seven are now stated
explicitly in **both** fixtures, with the comment block naming the source lines.  The
two-line diff invariant between `combo_2x2` and `null_rad_2x2` was re-checked after the
edit and still holds.

## 3. WHAT THIS DOES NOT PROVE — read before quoting R1 as done

The checker is **static**.  It reads a namelist and evaluates the conditions that a
namelist can decide.  `RESIDENCY_SUPPORTED: TRUE` from `check_predicates.py` is a
*prediction*, not an observation.

The plan's R1 requires the opposite: "a recorded run on the H arm showing both
`residency_supported` **and** Noah-MP's `NoahmpGpuCapable` evaluate as intended.  Print
both, do not infer them.  A fixture that silently takes the host path on either side
proves nothing — this is exactly how Noah G3 job 5626319 produced 21 failures and a set
of vacuous `EXACT` rows."

**That run has not happened and cannot happen yet**, for a reason the plan did not
anticipate:

> **Neither predicate prints anything.**  `residency_supported` is consumed only by
> `if(residency_supported)` clauses in `module_radiation_driver.F`; `NoahmpGpuCapable`
> is consumed only at `NoahmpDriverMainMod.F90:16`.  There is no `wrf_message` on
> either.  Contrast `phys/module_sf_noahdrv.F:870-874`, where the unified-Noah port
> prints `NOAH_PATH=DEVICE|HOST_KERNEL|UPSTREAM_FALLBACK` — that line is what caught the
> ISICE defect, and the two GPU paths being merged here have no equivalent.

### The consequence, and the constraint on fixing it

R1's proof needs a **third, throwaway PROBE binary**: arm H plus `wrf_message` calls on
both predicates, and nothing else.  It is used only to observe that this fixture engages
both device paths, and is then discarded.

It must **not** be one of the gated arms:

- Arm G's three sources hash to the readiness assessment's ABC23 identities.  That
  equality is the entire license for **R4 carrying G1 by hash instead of re-running it**.
  A print added to `module_radiation_driver.F` changes that hash and G1 stops carrying.
- The Noah-MP half of the print lands in `phys/noahmp/...`, which is a **real git
  submodule** — nothing under it is tracked, and the port is carried in
  `patches/noahmp_gpu_port/`.  A probe edit made in the live submodule tree can be
  re-staged into a later build by `prepare_noahmp_gpu_sources.sh` and leak into a gated
  arm without appearing in `git status`.

**Therefore:** build the probe in a separate tree, or, if built in place, re-assert every
hash in `r0/target_pin.json` (`arms.H` and `arms.G`) *and* re-run the Noah-MP staging
verification before any gated build is started.  Treat a hash mismatch as voiding the
run, not as a thing to fix up afterwards.

## 4. Status

- `combo_2x2`, `null_rad_2x2`: authored, statically verified, hardened.  **Not yet run.**
- Deferred to a follow-on and to be recorded as open in the R8 packet, per plan §7:
  `combo_1x2`, `night`.
- Next blocking artifact: the probe binary, then R3's controlled build.
