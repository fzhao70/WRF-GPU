# R-LW handoff (RRTMG LW GPU rewrite) — start here

Written 2026-09-24 for a separate session. Branch `phase18_full_optimization` (HEAD `dd027afe6`,
N8 committed and pushed). Everything below is on disk under
`/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/`.

## Read first, in this order

1. `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md`
   * §4.4 — LW is 3.18x off RRTMGP.jl per (column·layer·g-point); SW 1.75x.
   * §5.2 — R-LW: port **option 4** (`phys/module_ra_rrtmg_lw.F`, `ra_lw_physics = 4`). Option 24
     (`module_ra_rrtmg_lwf.F`, RRTMG-fast) is a **reading reference only** for kernel boundaries
     and launch geometry: its GPU mode was never tested upstream, it is not bit-for-bit with option 4,
     and its `_ACCEL` macro changes unrelated code. Do not build it.
   * §10, §10.1, §10.2 — everything measured so far.
2. `diagnostics/phase17_surface_driver_port_20260920/SESSION_2026-09-22_PHASE17.md`
   * §10.5 — diagnosis (`!$acc parallel loop gang num_gangs(ncol) vector_length(1)`: one thread per
     column, ~9.5 threads/SM) and the 5-step plan.
   * §10.6 — bit-identity rules: FMA contraction can move across a kernel boundary; **no parallel
     reductions** (no atomics, no `reduction`, no trees) — the g-point sum stays a sequential loop in
     band -> g-point order. Gate: literal-file identity; if normal flags differ, require identity
     under `-Mnofma -Kieee` on both sides.
3. Memory notes (auto-loaded): `rrtmg-lw-column-port`, `rrtmg-lw-colmax-1024-is-optimal`,
   `rrtmg-volta-vector-race`, `rrtmg-sw-mapping-needs-layout-and-batch`,
   `rrtmg-sw-gpoint-vectorisation-fails`, `column-collapse-pattern-limit`.

## State of R-LW

| step | state |
| --- | --- |
| 1 split the LW column kernel into two launches (optics / `rtrnmc`), arithmetic unchanged | **done** — this track. Radiation step +1.84%, bit identical (A/B job 7582620). |
| 1b per-stage cost on the split binary (nsys) | **not run** — the next action |
| 2 `rtrnmc` over (column x g-point), layer loop sequential, `(ncol,nlay,ngpt)` work arrays allocated once, ordered reduction kernel | not started |
| 3 `taumol`/`setcoef` over (column x layer), g-point loop sequential | not started |
| 4 same pattern for SW `spcvmc` (smaller ceiling; an earlier SW g-point attempt was 3.2x slower because of `routine vector` + automatic arrays -> device-heap descriptors — avoid both) | not started |

## Where things are

| what | path |
| --- | --- |
| this track (step 1) | `diagnostics/phase18_full_optimization_20260923/tracks/RLW1_split/` — `src/` (edited file), `orig/` (pre-edit), `tree/` (built tree), `bin/` (binary + `build.ok`) |
| the step-1 diff | `diff -u tracks/RLW1_split/orig/phys/module_ra_rrtmg_lw.F tracks/RLW1_split/src/phys/module_ra_rrtmg_lw.F` (kernel 1 ends after the `taut` combine; kernel 2 = `rtrnmc`; kernel 2 skipped when `ierr /= 0`) |
| track tooling | `diagnostics/phase18_full_optimization_20260923/infra/`: `make_track.sh <name>` (copy of the read-only base tree, objects included), `build_tree.pbs` (`qsub -v TRACK=<name> infra/build_tree.pbs`; `FULL=1` for a clean build, needed after any Registry edit), `track_diff.sh <name>` |
| base tree (read-only) | `diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0` = phase-17 HEAD source; **does not contain N8** (N8 touches only YSU, so it does not affect an RRTMG identity gate) |
| A/B harness | `diagnostics/phase18_full_optimization_20260923/measure/ab/ab_job.pbs` — `qsub -v ARMS="rlw2=bin:<track>/bin" ab_job.pbs` (baseline = S2 `d417be8d`; palindrome; noise floor; whole-file bit identity). README in the same folder. |
| profiling build (NVTX step markers) | `tracks/PROF_nvtx/bin` — for step 1b, build an NVTX variant of RLW1 (overlay `tracks/PROF_nvtx/src/*` onto a copy of the RLW1 tree) or read kernel times directly: the split already makes the two LW stages separate kernels in any nsys trace |
| nsys jobs / analysis | `diagnostics/phase18_full_optimization_20260923/measure/nsys/` (`n2_idle_budget.pbs`, `summarize_budget.py`; `analyze_steps.py` is patched for adaptive-dt timing lines) |
| RRTMG-fast reference | `phys/module_ra_rrtmg_lwf.F` launch geometry (the `dimGrid` line, then the `call ... _gpuchv` that uses it; checked 2026-09-24): line 8880 `taugb1g`..`taugb16g` gas optics, grid ((ncol+63)/64, (nlayers+1)/2), block (64,2) = column x layer; 14998 `cldprmcg`, grid ((pncol+255)/256, nlayers, ngptlw), block 256 = column x layer x g-point; 15066 `rtrnmcg`, grid ((pncol+255)/256, 70), block (256,2) = column x 140 g-points; 15096 `rtrnadd` reduction, grid ((pncol+255)/256, nlayers+1), block 256 = column x level |

## Rules for working in parallel with the other session

* Edit only inside your own track trees (`tracks/RLW*`); never edit the repository working tree, the
  base tree, or `real_case_multires_derecho_build/`.
* The production arms (`real_case_*`) and the 1 km chain are off limits; restaging a binary into the
  arms needs the user's explicit approval.
* Builds run as batch jobs (login nodes: `-j 1` only). Codex may be used; verify its output yourself.
* Commit only after the gate passes; `physics_mmm` edits (none expected for R-LW) go in `patches/`.

## Baseline numbers to beat (5 km, 4xA100, S2, job 7582620)

radiation step 1.31390 s; ordinary 0.15268 s; mean 0.29528 s. RRTMG per column per call: 20.6 µs
day / 14.3 µs LW-only night (flat across resolutions). Ceiling if LW reached RRTMGP.jl density:
~4.5 µs/column (−69% of LW).
