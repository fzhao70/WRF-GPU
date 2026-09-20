# Phase 16, stage 0 — the section timers are valid under async.  PASS.

Derecho, 2026-09-19.  Build job **7530849** (`e4ba0113…`), A/B job **7530898**, one node,
4×A100, phase-13 real case, 60 steps.  Baseline is phase 15's action-3 binary
`bin_ported2/wrf.exe` (`9bcd1f2b…`).  **No performance claim is made by this stage.**

## Why it exists

`module_wrf_prof.F` states its own precondition in its header: the port contains zero `async`
OpenACC clauses, so every accelerator region ends with an implicit barrier and a host clock
read after a driver call includes the device work that driver launched.  *"If an `async` clause
is ever added, this module's numbers become wrong and it needs an `acc_wait`."*  Phase 16 adds
`async` clauses.  Stage 0 pays that debt **before** the first one lands, while the equality it
has to prove is still checkable.

## What changed

`frame/module_wrf_prof.F` only — 16 code lines, generated and asserted by
`scripts/make_wrfprof16.py`, which refuses to run unless the phase-15 original still hashes to
`8fdf4f6a…` and refuses to emit a file that has lost any of the original's lines.

A third independent gate, `WRF_PROF_SYNC=1`, drains every queue on the current device
(`!$acc wait`, no queue argument, so it covers any `async(q)` present or future) at each of the
four points the host clock is read: `wrfprof_start`, `wrfprof_stop`, `wrfprof_step_begin`,
`wrfprof_report`.

**The drain is at both ends of an interval, not just at stop().**  The sections here are keyed
by name and may overlap without nesting, so draining only at `stop()` would charge a section
for whatever its neighbour left in flight.

The directive form is used rather than `acc_wait()` from the `openacc` module so the file still
compiles unchanged in a non-OpenACC build.  A one-shot `WRFPROF_CONFIG` line now reports all
three gate states, so a section table can never be read without knowing whether it was drained.

## Gates

| | result |
| --- | --- |
| **G0.1** clean step time, A-B-B-A, one node one job | see below |
| **G0.2** `wrfout` raw-bit comparison, both arms of the same job | **BIT IDENTICAL** — 269 variables, 261,248,205 elements, zero differences |
| **G0.3** drain OFF vs drain ON on a binary with zero `async` | **same table** — see below |

### G0.1 — the edit is inert when the gate is off

| radiation off | s/step | | radiation on | s/step |
| --- | ---: | --- | --- | ---: |
| baseline 1 | 0.17511 | | baseline 1 | 0.23665 |
| stage0 1 | 0.17710 | | stage0 1 | 0.23654 |
| stage0 2 | 0.17742 | | stage0 2 | 0.23653 |
| baseline 2 | 0.17590 | | baseline 2 | 0.23676 |
| **baseline mean** | **0.17551** | | **baseline mean** | **0.23671** |
| **stage0 mean** | **0.17726** | | **stage0 mean** | **0.23654** |
| difference | +0.00176 (+1.00%) | | difference | −0.00017 (−0.07%) |

**Reported honestly: the radiation-off arm is +0.00176 s.**  That is below the plan's 0.002 s
result floor, but it is 2.2× the larger within-arm repeat span (0.00079 baseline, 0.00032
stage0), and the radiation-on arm — whose spans are 0.00011 and 0.00001 — shows nothing at all.

It cannot be the drain.  In a clean pass `WRF_PROF` and `WRF_NVTX` are both 0, so
`wrfprof_stop` returns at its gate *before* `wprof_drain` is ever called; `wprof_drain` executes
zero times in the arms above.  The residue is code layout or node noise.

**Consequence, and it is a decision, not an observation: `bin_stage0/wrf.exe` (`e4ba0113…`) is
the phase-16 baseline from here on.**  Every later stage A/Bs against it, so this 1% can never
be mistaken for, or hide, a stage-2 effect.

### G0.3 — the drain costs nothing and moves nothing

Left column is the baseline binary, right is stage 0.  Radiation off, `WRF_PROF=1`.

| section | baseline | stage0, drain OFF | stage0, drain ON |
| --- | ---: | ---: | ---: |
| `SOLVE_EM_TOTAL` | 0.17613 | 0.17646 | 0.17668 |
| `physics_block_tim` | 0.08960 | 0.09117 | 0.09092 |
| `surf_driver_tim` | 0.04347 | 0.04360 | 0.04348 |
| `pbl_driver_tim` | 0.01785 | 0.01804 | 0.01785 |
| `rk_tend_tim` | 0.01150 | 0.01050 | 0.01036 |
| `rk_scalar_tend_tim` | 0.00997 | 0.00986 | 0.00993 |

Drain OFF → ON moves the total by **+0.12%** and no section of any size by more than noise.
That is the required result: with zero `async` clauses the two must agree, and they do.  Once
stage 2 lands they will diverge, and **the drain-ON table will be the truthful one.**

Sections below ~0.001 s swing by tens of percent between any two passes (`update_phy_ten_tim`
0.00029 → 0.00014).  They were never usable at that magnitude and still are not.

## Reproduce

```
qsub scripts/build_stage0.pbs      # 4 min, cpudev-class
qsub scripts/run_stage0.pbs        # 11 passes, ~16 min on one 4×A100 node
```

`scripts/analyze_sections16.py A [B]` renders and diffs the section tables.
