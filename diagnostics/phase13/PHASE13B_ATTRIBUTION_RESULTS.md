# Phase 13B — attribution of the real case's host holdout

**Date:** 2026-09-15. **Job:** 5941495 (casper08, 4xV100, 2x2 + 1 quilt rank).
**Binary:** pre-port `phase13_real_case_1/bin/wrf.exe` (built 2026-09-14), unaffected by the
sst_skin source edits. **Case:** 250x250x60, 5 km, all water, `specified=.true.`,
`spec_bdy_width=15`, `sst_update=1`, `sst_skin=1`, fixed `time_step=40`.
**Artifacts:** `attrib/prof/fault_attrib_38.txt`, `fault_rank_38.txt`, `p13_rank0.sqlite`.
**Window:** 34 steps, marker `conv_t_tendf_to_moist_6686_gpu`, span 703663.8 ms (20.7 s/step).

## 0. Read this first: what these numbers are and are not

These are **unified-memory page-fault counts, not seconds.** `fault_attrib.py` joins the CPU
and GPU fault tables on the 64 KB page address and charges each GPU fault to the host symbol
that most often faulted the same page in the same window. A high rank means "this host code
is why the GPU had to fault pages back", which is what porting fixes. It does **not** license
a claim about percent of runtime. The step time printed by this run (20.67 s/step) is
nsys-inflated and is not a baseline.

This is the same evidence shape that justified the sfclayrev port before it was written.

## 1. GPU UM page faults charged to the host symbol that stole the page

Total **3,142,669 in window = 92,431/step**.

| rank | host symbol | faults/step | share | on Codex's list? |
| --- | --- | --- | --- | --- |
| 1 | `module_bc_spec_bdyupdate_` | 16,666 | 18.0% | P1 |
| 2 | `module_bc_set_physical_bc3d_` | 14,878 | 16.1% | P1 |
| — | **(no host fault)** | 13,860 | 15.0% | **not fixable** |
| 3 | `module_bc_em_spec_bdyupdate_ph_` | 13,358 | 14.5% | P1 |
| 4 | `module_advect_em_advect_scalar_pd_` | 10,878 | 11.8% | **NO** |
| 5 | `module_bc_set_physical_bc2d_` | 5,448 | 5.9% | P1 |
| 6 | `module_big_step_utilities_em_rhs_ph_` | 4,409 | 4.8% | **NO** |
| 7 | `module_bc_flow_dep_bdy_` | 2,942 | 3.2% | P3 |
| 8 | `module_big_step_utilities_em_moist_physics_prep_em_` | 2,055 | 2.2% | **NO** |
| 9 | `mcica_subcol_gen_sw_mcica_subcol_sw_` | 1,631 | 1.8% | no |
| 10 | `module_bc_em_mass_weight_` | 1,170 | 1.3% | P2 |
| 11 | `module_bc_zero_grad_bdy_` | 751 | 0.8% | P1 |
| 12 | `module_physics_addtendc_add_a2a_` | 742 | 0.8% | no |
| 13 | `module_bc_relax_bdytend_core_` | 683 | 0.7% | P2 |
| 14 | `__c_mcopy4_avx2` | 430 | 0.5% | no |

GPU faults are **100% inside a kernel, 0% in gaps**.

## 2. Host-side UM page faults (independent measure)

Total **235,688 in window = 6,932/step**.

| host symbol | faults/step | share |
| --- | --- | --- |
| `set_physical_bc3d` | 2,092 | 30.2% |
| `spec_bdyupdate` | 1,026 | 14.8% |
| `spec_bdyupdate_ph` | 627 | 9.1% |
| `flow_dep_bdy` | 545 | 7.9% |
| `advect_scalar_pd` | 463 | 6.7% |
| `rhs_ph` | 279 | 4.0% |
| `moist_physics_prep_em` | 259 | 3.7% |
| `spec_bdytend` | 193 | 2.8% |
| `smag2d_km` | 175 | 2.5% |
| `zero_grad_bdy` | 141 | 2.0% |
| `relax_bdytend_core` | 113 | 1.6% |
| `calculate_phy_tend` | 97 | 1.4% |
| `surface_driver` (whole driver) | 87 | 1.3% |
| `mass_weight` | 77 | 1.1% |
| `set_physical_bc2d` | 58 | 0.8% |

## 3. Verdict on the proposed port order

**Codex's Priority 1 is confirmed, and now has evidence rather than plausibility behind it.**
`spec_bdyupdate` + `set_physical_bc3d` + `spec_bdyupdate_ph` + `set_physical_bc2d` +
`zero_grad_bdy` = **55.3% of GPU UM faults/step** and **56.9% of host UM faults/step**. Two
independent measures agree within 2 points. Excluding the 15.0% that has no host toucher and
therefore cannot be fixed by porting anything, P1 is **65% of the addressable GPU faults.**

**Codex's Priorities 2 and 3 are worth far less than their billing.** P2
(`mass_weight` + `relax_bdytend_core`) is **2.0%**; P3 (`flow_dep_bdy` 3.2%, plus
`spec_bdytend` and `spec_bdy_final` which do not appear in the GPU-charged ranking at all) is
**3.2%**. Combined, the two lower-priority groups are ~5%.

**Three routines not on the list outrank most of it:**
- `advect_scalar_pd` at **11.8% GPU / 6.7% host** is rank 4 overall and by itself outranks all
  of P2 and P3 combined. `module_advect_em.F` is already partly ported (the kernels
  `advect_scalar_pd_6681_gpu` and `_6824_gpu` exist and are the two largest fault-*paying*
  kernels), so this is an unported branch inside a ported routine — the specified/open-BC
  index path.
- `rhs_ph` at **4.8% / 4.0%**.
- `moist_physics_prep_em` at **2.2% / 3.7%**.

This is consistent with `A0_ATTRIBUTION_RESULTS.md` having swept the dycore for host
whole-array statements and found nothing left — that sweep ran on the *periodic* 400^3 LES and
dismissed every `IF(open_* .or. specified .or. nested .or. polar)` branch as dead. In this
case those branches are live. `__c_mcopy4_avx2` still appearing at 0.5% is the direct trace of
that: compiler-emitted whole-array copies in branches A0 recorded as unreachable.

## 4. sst_skin: the port is a capability item, not a performance item

**Neither `sst_skin_update` nor any `sstskin` symbol appears anywhere in either ranking.**
The only related row is `module_surface_driver_surface_driver_` at 87 host faults/step (1.3%
of host faults, and absent from the GPU-charged table), and that single symbol covers *every*
host loop in the 7,000-line driver — including the `sst_update=1` block, which is far larger
than the `sst_skin` block ported here.

So phase 13A's performance ceiling is well under 1%, and the honest description of it is: it
makes `sst_skin=1` run on the GPU correctly, which was the requirement. It will not be
reported as a speedup. This is what plan step B1 was for, and the answer came out of the same
run rather than needing its own arm.

## 5. Revised order for 13C

1. **C1 = Codex P1 unchanged** (`spec_bdyupdate`, `spec_bdyupdate_ph`, `zero_grad_bdy`, and
   the `open_*`/`specified` branches of `set_physical_bc2d/3d`) — 55.3%. Port as one group;
   a partial port leaves a host reader mid-substep that faults everything back and can measure
   as a regression for reasons unrelated to the code.
2. **C2 = `advect_scalar_pd`'s specified/open branch** — 11.8%. Promoted above Codex's P2/P3
   on measurement.
3. **C3 = `rhs_ph` + `moist_physics_prep_em`** — 7.0% combined.
4. **C4 = Codex P3 `flow_dep_bdy`** — 3.2%.
5. **C5 = Codex P2 `mass_weight` + `relax_bdytend_core`** — 2.0%. Last, not second.

`spec_bdytend` and `spec_bdy_final` stay in scope only because they sit on the same arrays
(2.8% and ~0% respectively on the host side); they are not independently worth a gate run.

## 6. Caveats

- One rank (rank 0), one node, one 34-step window, one configuration. Fault counts on other
  ranks may differ; the boundary ranks in a 2x2 layout do not all own the same physical edges.
- The window's marker kernel was auto-selected from ~150 kernels that fire exactly 38 times.
  `fault_attrib.py`'s `NSTEP` argument is the marker's launch count, i.e. the step count — it
  aborts with an `IndexError` if given anything else, which is what the in-job sweep (20/25/
  30/35) hit before this analysis was redone by hand with 38.
- The in-job export and analysis never ran: job 5941495 ended after the WRF run and before its
  export step (`resources_used.walltime` 00:14:47 with no `Exit_status` recorded). The
  `.nsys-rep` files were complete, so the export and both scripts were run afterwards on the
  login node. Re-running the PBS script as-is would repeat the truncation.
