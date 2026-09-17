# The universal port gate

Written 2026-08-16, replacing the seven-gate durable-packet chain as the default acceptance
procedure for a GPU port in this tree.

**Four gates and one packet.**  It applies to any scheme — microphysics, radiation, surface
layer, land surface, dycore — because it is built out of the failures that actually occurred
in this project, not out of one scheme's risk profile.

---

## 0. Why this replaces the seven-gate chain

The seven-gate chain (`direct oracle → controlled build → calibration → independent no-margin
policy freeze → fresh acceptance → separated performance → durable packet`) is what the four
microphysics schemes ran.  It was fitted to *their* risk: schemes with regime-dependent
branches whose honest claim was "bounded", not "exact".  Three of its seven gates —
calibration, freeze, fresh acceptance — exist for one reason: **to stop you choosing a
tolerance after seeing whether your change passes it.**

That machinery is dead weight for a port whose claim is exactness, because there is no
tolerance to calibrate.  It is also not what the project actually requires: the combined-build
admission layer enforces only `FINAL_STATES = {"accepted", "accepted-existing-port"}` over the
16 rows of `accepted_source_inputs.tsv`, and the ledger already carries three different
evidence shapes —

| rows | state | evidence |
|---|---|---|
| the six microphysics sources | `accepted` | seven-gate chain, five-record packet |
| RRTMG lw/sw + driver + registry + `module_bc` … | `accepted` | six-record packet: build/gate/strict/decomposition/performance/boundary |
| `sfclay_wrapper`, `sfclay_core` | `accepted-existing-port` | **no packet at all** |

So the invariant was never "run seven gates".  It is: **no source enters the combined binary
without a published, hash-pinned, independently audited evidence record.**  This document is
the smallest thing that satisfies that invariant for any port.

---

## 1. The four gates

| gate | the question it answers | it FAILS if |
|---|---|---|
| **G1 ORACLE** | is the restructured code the same code? | a host arm is not bit-identical to the pre-port scheme, under normal **and** no-FMA codegen; or any deliberate mutant survives |
| **G2 BUILD** | is the experiment controlled? | arms differ in more than the intended object; the link recompiles anything; the link command differs from the clean base; archive membership or order changes |
| **G3 MODEL** | does the whole model agree, and did the scheme actually run? | any comparison claimed exact differs; the null control differs; the scheme did no work, or did spatially uniform work |
| **G4 AUDIT** | did the harness measure what it claims? | a second program cannot re-derive the verdict from the retained evidence; or any stage's declared input hash does not match the previous stage's output hash |

### G1 — Oracle

A standalone driver, outside WRF, that runs the pre-port routine and the ported routine over
identical pinned inputs in one process and compares every output bit-for-bit.

- Both codegens: normal, and `-Mnofma` + device `nofma`.
- Both placements: the restructured code on the host (isolation build) and on the device.
- Coverage is chosen to hit branches the whole-model fixture cannot reach — every mask
  combination, every loop-count regime, the rare branches.
- **Negative controls are mandatory.**  At least three mutants of the ported source, each
  changing a different kind of thing (a constant, a branch, a mask), each of which must be
  caught.  A validator that has never failed is not known to be a validator.

### G2 — Controlled build

One clean full build supplies an immutable archive, the canonical module set, and the exact
base link command.  Each arm then restores that archive, replaces **only** its own member, and
runs the link target alone.

The procedure has two phases, and the checks below are per phase.  Conflating them makes this
gate unsatisfiable: replacing an archive member *requires* `ar`, so a single list demanding both
"replace only its own member" and "zero `ar` invocations" can never be met.  (Clarified
2026-09-08 after the RRTMG-residency phase's G2 was graded FAILED on that contradiction; this
corrects the wording of the gate, and does not lower what it requires.)

**Preparation** (per arm, before the link).  Checked, not assumed: exactly one `ar r` replacing
exactly the intended member(s), exactly one `ranlib` re-indexing the result, zero compiles, and
archive membership and order unchanged apart from the replaced member's content.

**The link itself.**  Checked, not assumed: zero compiles, zero `ar` invocations, zero `ranlib`
invocations, one link command **byte-identical** to the clean base, archive membership and order
unchanged, and the selected object's hash unchanged across the link.

Byte-identical means byte-identical, output path included: invoke each arm's link from its own
working directory with the *same* output argument, so the two command strings do not differ at
all.  A command that matches "apart from `-o`" has not met this check — record it as a deviation
rather than as a pass.

Two lessons already paid for:
- `rc=0` is not a build check.  `make -i` prints `Error 2 (ignored)`, the following `ar` then
  adds **none** of its objects, and `./compile` still exits 0.
- Objects compiled from identical source are not always byte-identical: nvfortran embeds a
  module-consistency hash derived from the interface of every module `USE`d.  Compare `.text`,
  not the object.

### G3 — Model

Whole-model runs of every arm on every fixture, compared over **every** output variable and
record — not a chosen subset.

Three things must be present or the comparison proves nothing:

1. **A null control** — a configuration in which the changed code cannot execute at all.  Its
   arms must be byte-identical.  This tests the experiment rather than the change.
2. **An exercise proof** — evidence the scheme did real, spatially varying work.  A fixture
   that produces zero flux, or uniform fields, validates nothing.  State the measured numbers.
3. **A masked-off proof, if the scheme has a mask** — a configuration where the scheme is
   called but must do nothing, and where the outputs it does not own must not move by a bit.

### G4 — Audit

A **separate program** re-reads the retained evidence and recomputes the verdict, and each
stage pins the artifact hashes of the stage before it.

This is the gate that is easy to skip and the only one this project has repeatedly needed.
Concretely, on 2026-08-16 a validation job printed **nine exact whole-model comparisons** —
correct statements, every one — while running on a fixture built from a stale `ideal.exe`.
The comparisons were blind to it because they compare arms *against each other* and every arm
shared the same wrong input.  It was caught by an unrelated sanity assertion, by luck.

So:
- The program that renders the verdict must not be the program that ran the experiment.
- Ordering is not identity.  A PBS `afterok` dependency proves job B ran after job A; it does
  **not** prove B used A's artifacts.  Pin hashes.
- A performance job must refuse to run unless the binaries it is about to time hash to the
  ones the model gate passed.

---

## 2. Performance is measured, not gated

A timing cannot falsify correctness; it can only be contaminated.  So it is not a gate.  It
is a measurement performed under G4's interlock, and it carries its own honesty rules:

- One estimand at a time, never pooled.
- Arms interleaved (`H G G H`, twice), so drift cannot masquerade as effect.
- Discard the first few steps; report per-run median, per-arm median of run medians, the
  floor–max range, and the repeat span.
- **Report the effect against the repeat span.**  If `|Δ|` is inside the span, say "below the
  repeat floor" — not a speedup, not a regression.
- Check co-tenancy by counting **distinct PBS job IDs** on the node.  `pbsnodes` lists one
  `jobs =` entry per allocated CPU slot, so a naive count calls a private node "shared".
- No speed number without a validated field comparison behind it.

---

## 3. The packet

One JSON, small enough to read. It exists so a later session, or the combined build, can
consume the result without rerunning anything.

```
{
  "format": "port-result-reference-v1",
  "status": "PASS",
  "scheme": "<name>",
  "sources":  { "<path>": "<sha256>", ... },          # every changed file, live-tree hashes
  "references":{ "<path>": "<sha256>", ... },          # the pre-port sources they are compared to
  "binaries": { "<arm>":  "<sha256>", ... },           # every arm actually run
  "records": {
     "oracle":      {"job": "...", "log_sha256": "...", "terminal_literal": "..."},
     "build":       {...},
     "model":       {...},
     "performance": {...}
  },
  "audit": { "path": "...", "sha256": "...", "terminal_literal": "..." }
}
```

Rules: every `sha256` is of a file that exists; every `terminal_literal` appears verbatim in
the named log; the audit record is produced by a different program from the records it covers.

---

## 4. Standing rules that outrank the gates

1. **Exactness is the default claim.**  If a comparison cannot be exact, name the *mechanism*
   before bounding it — the specific operation responsible — then report the envelope rather
   than gating on it.  Never invent a tolerance to fit a result.
2. **Every gate needs something that must fail.**  Mutants for G1, a null control for G3, a
   corrupted-input rejection test for G4.
3. **Read `max_abs`, not `max_rel`, for fields that cross zero.**  LES velocity perturbations
   pass through zero; relative error and ULP distance against a near-zero reference are
   unbounded and meaningless.
4. **Recompile changed OpenACC sources by hand without `-w`** and require zero
   `NVFORTRAN-W`.  The build hides `NVFORTRAN-W-1054` — module variable used in an `acc
   routine` without `declare create` — which means the device reads garbage while the log
   stays clean.
5. **Confirm the kernels exist.**  `-Minfo=accel` must show the expected generated loops, with
   the count recorded.
6. **Test decompositions, not just rank counts.**  1×2 specifically.
7. **Recover the pre-port reference from a PINNED COMMIT, never from `HEAD`.**  The moment the
   port is committed, `HEAD` *is* the ported source, and every "did anything actually change?"
   check starts comparing the change against itself and passes vacuously.  The packet records
   `reference_commit` alongside `head_commit`, so it also states whether the port is committed.

---

## 5. When the microphysics chain is still the right shape

Keep calibration → independent no-margin freeze → fresh acceptance for the case it was built
for: **when the honest claim is a bound rather than exactness.**  Then, and only then, the
measurement of the bound and the judgement against it must be separate jobs with a reviewer's
freeze in between.  It is a specialisation of G3, not a replacement for this document.

---

## 6. Slab, scored against this gate

| gate | slab |
|---|---|
| G1 ORACLE | **PASS** — job 5617475, 8 configurations, both codegens, 3 mutants caught |
| G2 BUILD | **PASS** — 5617468 / 5618035, 8 arms, one member each, all link checks enforced |
| G3 MODEL | **PASS** — job 5618036, 9/9 exact, null control (`fix0_flux`), exercise proof, masked-off proof (`fix1_water`); decomposition 5618126, 6/6 exact including 1×2 |
| G4 AUDIT | **PASS** — `audit_slab_port.py`, **176 checks, 0 failed** |
| performance | measured — **−7.404001%** on the 400³ step, 27.4× the repeat span, job 5618127, under the G4 interlock |
| packet | **published** — `slab_port_result_reference.json`, audit `…audit.json` |

Slab is complete against this gate.  `slab_port_result_reference.json` sha256
`7f81962a8d215861f25dad186b075ac5f14076fe49707c7f6e356408146614a1`; auditor sha256
`dd29d558f2f272576a9d607b311b05bf369357877e83c4e1347706e3e7a8cf60`.

Two things the audit found that the experiments had not:

- **The build record was wrong in the write-up.**  Job 5617468's abort reason was
  `i0 compiled something other than the one initializer`, not the `ideal_em.o differs` reason
  I had recorded — that was a *later* job.  The check now **extracts** the abort line from
  the log and gates it against an allow-list, rather than asserting a remembered string.
  This is the audit doing its job on its own author.
- **The decomposition job's cross-geometry diagnostic was unusable.**  The project comparator
  refuses at the global attribute `NTASKS_X` (1 vs 2) before comparing a single field, so its
  "DIFFERENT" said nothing about physics.  The audit re-derives it ignoring global
  attributes, and the result is the attribution that matters:

  | comparison | P (pre-port) | H (ported, host) | G (ported, device) |
  |---|---|---|---|
  | r1x2 vs r1x4 | 0 differing | 0 | 0 |
  | r1x2 vs r2x1 | 24 | 24 | 24 |
  | r1x2 vs r4x1 | 24 | 24 | 24 |
  | r1x2 vs r2x2 | 24 | 24 | 24 |

  Identical for the pre-port arm and both ported arms.  WRF is not decomposition-invariant
  across x/y layout changes, and the port did not change that by one variable.
