# Phase 15, action 1 (UVM attribution) — which arrays ping-pong, and which host code moves them

Derecho A100, 2026-09-18.  Build job **7527545** (`b925c445…`), run job **7527628** (`deg0034`).
Phase-13 real case, 4×A100, radiation off, 60 steps, the eight steps 21–28 captured by the
model's own NVTX range.  Reference step time: phase 15's 0.30953 s.

## What was added

`frame/module_wrf_addrmap.F` walks `grid%head_statevars` — WRF's own runtime field list, the one
`share/output_wrf.F` walks to write history — and writes `name, base address, extent` for every
registry state field.  It runs once, on the first timestep, only under `WRF_ADDRMAP=1`, and it
reads pointer associations and bounds without touching field data.

**Cost: none.**  The clean pass with the map enabled ran 0.31153 s/step against phase 15's
0.30953 s on a different node (+0.65%, within the node-to-node spread).  915 fields mapped,
617.8 MB of registry state per rank.

## Result: 54% of the migration is 20 named fields

Per rank per step, radiation off, 4×A100 — 492.8 MB migrated in total (245 MB each way, matching
phase 15).  **53.9% lands in named registry state fields; 111 of the 915 fields move at all.**

| field | MB/step (both ways) | field size | round trips per step |
| --- | ---: | ---: | ---: |
| `rv_tend` | 24.75 | 4.30 MB | **2.88** |
| `ru_tend` | 24.62 | 4.30 MB | **2.89** |
| `moist` | 24.75 | 30.07 MB | 0.41 |
| `t_2` | 17.00 | 4.30 MB | 1.98 |
| `p_hyd_w` | 10.00 | 4.30 MB | 1.16 |
| `qc_diabatic` | 9.62 | 4.30 MB | 1.12 |
| `t_phy` | 9.12 | 4.30 MB | 1.06 |
| `u_2` | 9.07 | 4.30 MB | 1.05 |
| `u_phy` | 9.00 | 4.30 MB | 1.05 |
| `rqcblten` | 9.00 | 4.30 MB | 1.05 |
| `qv_diabatic` | 9.00 | 4.30 MB | 1.05 |
| `ph_2` | 8.70 | 4.30 MB | 1.01 |
| `rqiblten`, `rqvblten`, `rthblten`, `rublten`, `rvblten` | ~8.5 each | 4.30 MB | ~1.0 |
| `h_diabatic`, `v_phy`, `v_2`, `p_hyd`, `th_phy_m_t0` | ~8.2 each | 4.30 MB | ~1.0 |

**Host-to-device and device-to-host are equal for every field**, which is the ping-pong stated
at field granularity rather than in aggregate.  `ru_tend` and `rv_tend` cross the bus nearly
three times in each direction every step.  About twenty 4.3 MB fields make one full round trip
per step; the top 25 rows are 50.7% of all migrated bytes.

## Which routine touches which field

The CPU fault records carry both the faulting instruction pointer and the faulting address, so
the two attributions cross directly.  Rank 0, 7,252 CPU faults in the window:

| routine | faults | the fields it faults on |
| --- | ---: | --- |
| `spec_bdytend` (**0 `!$acc`**) | 19.5% | `ru_tend` 384, `rv_tend` 312, unattributed 720 |
| `moist_physics_finish_em` (**0 `!$acc`**) | 15.1% | `moist` 248, `h_diabatic` 175, `qc_diabatic` 160, `t_2` 152, `th_phy_m_t0` 128, `qv_diabatic` 104 |
| `spec_bdy_final` (**0 `!$acc`**) | 12.1% | `t_2` 152, `u_2` 136, `ph_2` 136, `v_2` 112, `moist` 112 |
| `phy_prep_part2` (**0 `!$acc`**) | 11.2% | `rqiblten` 168, `rthblten` 156, `rvblten` 128, `rqvblten` 120, `rublten` 112, `rqcblten` 104 |
| `pbl_driver` (ported) | 9.8% | `u_phy` 152, `p_hyd_w` 144, `v_phy` 112, unattributed 296 |
| `surface_driver` (ported) | 8.9% | `t_phy` 136, `p_hyd` 104, unattributed 352 |
| `noahmpwrfmain` (ported) | 6.8% | `xland`/`hfx`/`lh`/`canwat`/`qsfc`/`znt` 16 each, unattributed 325 |
| `curvature` (partly ported) | 5.6% | **100% unattributed** — it touches only non-registry scratch |
| `libnvc.so` (compiler runtime) | 8.5% | unattributed 542, `ru_tend`/`rv_tend` 24 each |

**The four routines carrying no OpenACC directives fault on exactly the fields at the top of the
migration table.**  `spec_bdytend` owns `ru_tend`/`rv_tend`, the two hottest arrays in the model;
`phy_prep_part2` owns the whole six-member `r*blten` PBL-tendency family; `moist_physics_finish_em`
owns `moist` and the diabatic set; `spec_bdy_final` owns the `_2` prognostics.  Porting those four
routines, the phase-14 playbook, removes the host touch on every field in the top ten.

## The other 46%

1,815.5 MB per rank per eight steps (226.9 MB/step) falls outside the registry state list.  It is
not diffuse — it clusters into a few regions, and the small ones are the hottest:

| region span | moved per 8 steps | over-migration | position |
| ---: | ---: | ---: | --- |
| 70.3 MB | 513.0 MB | 7.3× | interleaved with the state region |
| 15.0 MB | 327.2 MB | **21.8×** | below the state region |
| 4.0 MB | 192.0 MB | **48×** | below |
| 4.0 MB | 192.0 MB | **48×** | below |
| 13.3 MB | 135.0 MB | 10.2× | below |
| 5.0 MB | 81.8 MB | 16.4× | below |

Two 4 MB buffers each cross the bus **six times per step in each direction**.  These are
allocations the registry does not own — candidates are the YSU workspace pool, the Noah-MP SoA
arrays, the RRTMG pools, `solve_em`'s automatic scratch and the RSL_LITE halo buffers — but this
run cannot name them, and nothing here asserts which they are.  `curvature`'s faults are 100% in
this category, which is consistent with it operating on `solve_em` scratch.  Naming them needs
allocation-site instrumentation, which is a separate decision.

## What this decides

* **The direct fix is to port the four unported routines**, not to reach for `cudaMemAdvise`
  first.  The field evidence says those routines are the host end of the hottest arrays, and
  phase 14 already measured what this class of change is worth: −34.18% for five of them.
* `cudaMemAdvise` remains the fallback for the residual host touches inside `pbl_driver`,
  `surface_driver` and `noahmpwrfmain`, which are ported yet still fault on `u_phy`, `v_phy`,
  `t_phy`, `p_hyd`, `p_hyd_w` and the Noah-MP surface fields.
* The 46% unattributed share means porting the four routines **cannot** remove all the migration.
  Any prediction of the payoff should be bounded by the 54% that is named.

## A trap this run walked into

The job ran two passes and each wrote its address map into its own run directory, then copied
both to the job root — so the second pass overwrote the first.  Joining the profiled trace
against the *other* pass's map returns **"100.0% unattributed"**, which reads exactly like a
scientific finding ("the state fields are not the ones migrating") rather than the bug it is.
Addresses differ between processes; the map must come from the same process as the trace.  The
per-pass copies under `jobs/<id>/<pass>/` are the correct ones.

## Directory rename

This work was created as `phase16_uvm_attrib_20260918` and renamed to
`phase15_uvm_attrib_20260918`: it is action 1 of the phase-15 findings, not a new phase.  The
job logs under `logs/` were written before the rename and still quote the old path; they are the
record of what actually ran and were not rewritten.

## Artifacts

- `results/attrib_rank0.csv` — per-field H2D/D2H bytes, transfer counts, CPU and GPU fault counts
- `results/routine_field_crosstab.txt` — the routine × field fault table above
- `jobs/7527628.desched1/uvm_addrmap/wrf_addrmap_rank*.txt` — the address maps that match the trace
- `src/module_wrf_addrmap.F`, `scripts/join_addrmap.py`
