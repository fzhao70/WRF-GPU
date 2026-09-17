# Phase 14 — where the time actually goes, 4×A100 vs 32 CPU ranks, RADIATION OFF

Derecho, account `WYOM0247`.  250×250×60 specified-BC real case, `ra_lw_physics=0`,
`ra_sw_physics=0`, fixed `dt=40` s, 20 simulated minutes = 30 steps, first 3 dropped.
Jobs: 7500039/7500040 builds, 7500043 GPU (`deg0069`), 7501303 CPU (`dec1456`),
7500736 control build, 7501258 control run, 7501266 CPU placement sweep.

## Headline

| | s/step |
| --- | --- |
| 4 × A100, **after the action-1 port** (job 7507028) | **0.30571** |
| 4 × A100, before it | 0.46448 |
| 32 CPU ranks, NUMA-bound | 0.32715 |
| 64 CPU ranks, NUMA-bound | **0.22789** |

**The action-1 port took the GPU step down 34.18%, and that flips the 32-rank verdict: four
A100s now beat 32 CPU ranks by 1.07×, having lost by 1.42× before.**  A full 64-rank CPU node is
still ahead, by 1.34×.  Radiation is off throughout, so this is the port at its most favourable;
phase 13 measured radiation costing the GPU more than the entire rest of the step.

Everything below the action-1 section is the ORIGINAL pre-port measurement campaign, kept because
it is what identified the target.  Where a number there disagrees with the action-1 section, the
action-1 section is current.

## ACTION 1 DONE — the five host-only routines are ported (job 7506118 build, 7507028 run)

49 lines added, **every one an `!$acc` directive**; not one executable statement, bound, guard or
expression was changed, which is also why the CPU arm is untouched by construction (directives are
comments without `-acc`).  Branch `phase14_port_host_only_bc`.

What was actually ported.  Three of the five named routines are dispatchers with no loops of their
own, so the work is one level down:

| named hotspot | where the loops actually are | directives |
| --- | --- | --- |
| `flow_dep_bdy` | itself, `share/module_bc.F` | 4 |
| `relax_bdy_dry`, `relax_bdy_scalar` | `relax_bdytend_core` (`share/module_bc.F`) + `mass_weight` (`dyn_em/module_bc_em.F`) | 4 + 1 |
| `calculate_phy_tend` | itself, `dyn_em/module_em.F` | 30 |
| `update_phy_ten` | the six `add_*` helpers in `phys/module_physics_addtendc.F` | 6 |

`phy_bl_ten` and the other six `phy_*_ten` contain **zero loops and zero array assignments** — 833
lines of nothing but `CALL add_a2a` / `add_a2c_u` / `add_a2c_v` — so porting the six helpers covers
the whole family.  Verified by inspection, not assumed.

### Result: −34.18%, and the answer does not change

Interleaved **A-B-B-A on one node inside one job**, so node drift cannot explain it:

| pass | binary | s/step |
| --- | --- | --- |
| preport_clean_1 | `bin_gpu` | 0.46388 |
| ported_clean_1 | `bin_gpu_ported` | **0.30539** |
| ported_clean_2 | `bin_gpu_ported` | **0.30603** |
| preport_clean_2 | `bin_gpu` | 0.46508 |
| ported_prof (`WRF_PROF=1`) | `bin_gpu_ported` | 0.30565 |

**0.46448 → 0.30571 s/step.**  The effect is 0.15877 s against a 0.00120 s within-arm repeat span:
**132× the repeat floor.**  Instrumentation overhead re-measured at −0.02% (0.30565 vs 0.30571).

**Correctness: BIT IDENTICAL.**  `wrfout` from the ported and pre-port runs *of this same job*,
compared on raw bits (floats viewed as unsigned ints, so a signed zero or NaN payload would show):
**269 variables, 174,165,470 elements, zero differences.**  `scripts/compare_wrfout.py`.

### Where the 0.15877 s came from — and it is not all from the five routines

| section | pre-port GPU | ported GPU | CPU | ported CPU/GPU |
| --- | ---: | ---: | ---: | ---: |
| `flow_dep_bdy` | 0.05205 | **0.00038** | 0.00093 | GPU **2.44× faster** |
| `relax_bdy_dry` | 0.04696 | 0.02509 | 0.00847 | still 3.0× slower |
| `update_phy_ten` | 0.01679 | **0.00014** | 0.00184 | GPU **13.2× faster** |
| `calculate_phy_tend` | 0.01200 | **0.00029** | 0.00084 | GPU **2.88× faster** |
| `relax_bdy_scalar` | 0.00699 | 0.00300 | 0.00088 | still 3.4× slower |
| **subtotal** | **0.13479** | **0.02891** | | |

The five targets gave up **0.10589 s**.  The step fell **0.15981 s**.  The missing **0.05392 s —
34% of the whole win — came out of sections that were never touched**:

| spillover section | pre-port | ported |
| --- | ---: | ---: |
| scalar advection tendencies | 0.02479 | 0.00979 |
| horizontal diffusion | 0.00939 | 0.00321 |
| small step: sum fluxes | 0.00709 | 0.00103 |
| microphysics (WSM6) | 0.01376 | 0.00771 |
| small-step prep | 0.00763 | 0.00315 |
| step prep | 0.00698 | 0.00361 |
| update scalars | 0.00673 | 0.00363 |

**This is the direct measurement of the `mem:managed` mechanism.**  Those host loops were not
merely slow in themselves; each one dragged device-resident pages back to the host, and the next
kernel dragged them forward again.  Removing the host touches made seven *other* sections faster.
I predicted −26.2% by assuming the five sections would merely fall to CPU cost; the real answer is
−34.2% because that assumption ignored the spillover.

### The `rfield` trap was real and was handled — verified at runtime, not assumed

`relax_bdy_dry`/`relax_bdy_scalar` hold a local **automatic** scratch array (`rfield`, `rscalar`).
`-gpu=mem:managed` manages heap allocations, not stack ones, so a naive port would have had
`mass_weight` `copyout` it and `relax_bdytend_core` `copyin` it — adding two full copies per call
instead of removing any.  Fixed with `!$acc data create(...)` spanning producer and consumers.

The compiler log alone does **not** settle this: `-Minfo` still prints
`Generating implicit copyout(rfield(...)) [if not already present]`.  The qualifier is the whole
point, and only runtime shows which way it went.  The `NVCOMPILER_ACC_TIME=1` pass settles it: the
dump contains **75 transfer lines overall**, and **zero** belong to `mass_weight`,
`relax_bdytend_core`, `flow_dep_bdy`, `calculate_phy_tend` or any `add_*` helper.  No copy fires.

### What is now the hotspot

| section | GPU s | % step | CPU s | GPU is |
| --- | ---: | ---: | ---: | --- |
| surface layer + LSM driver | 0.05059 | **16.6%** | 0.00634 | 8.0× slower |
| PBL driver (YSU) | 0.03722 | 12.2% | 0.02183 | 1.7× slower |
| `relax_bdy_dry` | 0.02509 | 8.2% | 0.00847 | 3.0× slower |
| moist physics finish | 0.02022 | 6.6% | 0.01653 | 1.2× slower |
| set physical BCs (small step) | 0.00640 | 2.1% | 0.00079 | 8.1× slower |
| `cal_deform_and_div` | 0.00728 | 2.4% | 0.00352 | 2.1× slower |

Coverage fell from 84.7% to **78.1%** — not because anything was lost, but because the untimed
remainder (principally the halo exchanges) is now a larger share of a smaller step.

**`relax_bdytend_core` is the clearest remaining item, and the cause is measured, not guessed.**
The directive sits *inside* the outer boundary loop, which stays on the host, so with
`spec_bdy_width=15` it launches **156 kernels per rank per step** of 1–59 blocks each, averaging
20–26 µs.  Its total device time is **3.69 ms/rank/step against a 25.09 ms section — 15%.**  The
other 85% is launch overhead and the host outer loop.  Hoisting the outer loop into the kernel
(`collapse(3)` with `b_dist` computed inside) would take 156 launches down to about 4.

### Scope note

Codex also ported `advance_ppt` for "whole-file coverage".  I reverted it: that section costs
**0.000003 s/step (0.001% of the step)**, so a kernel launch costs more than the loop does, and
five of its six nests are dead under `cu_physics=0` and so would have shipped untested.

## The rank-placement error that nearly inverted this result

The first CPU arm used `mpiexec --bind-to core --map-by slot`.  A Derecho CPU node is **dual
socket, 8 NUMA domains**; `slot` fills core 0 upward, so all 33 ranks landed on socket 0, using
8 of the node's 16 memory channels with the second socket idle.  Measured cost on this
memory-bound case (sweep 7501266, one node, one job):

| mapping | 32 ranks | 64 ranks |
| --- | --- | --- |
| `--map-by slot` | 0.98152 | 0.39741 |
| `--map-by numa` | **0.32418** | **0.22789** |

**A factor of 3.03 at 32 ranks from placement alone.**  With the bad mapping the GPU appeared
2.16× faster than the CPU; with the correct one the CPU is 1.42× faster.  Any CPU/GPU comparison
on this machine that does not state its mapping is unusable.

Two consequences for earlier numbers in this project:

* The Casper figure of **0.28032 s/step** (32 ranks, non-radiation steps) was **correct**.
  `crhtc83` is single-socket, so `slot` mapping was harmless there, and 0.28032 (Genoa) vs
  0.32418 (Milan) is a plausible 1.16× hardware gap.
* The quoted **0.2490 s/step at 128 ranks** on `dec0855` is consistent with the 64-rank NUMA
  point (0.22789) and should be treated as plausible.  Note separately that the Aug-24 binary in
  `cpu_tree_head` cannot run on Derecho at all: it was configured against Casper netcdf paths,
  built on a Casper node, and carries **4,482 AVX-512 (`%zmm`) instructions**, so it SIGILLs on
  Milan (job 7500671, signal 4).  Cause: `FCNOOPT = -O0` and `CFLAGS_LOCAL` with no `-tp`, which
  lets `-O0` and C objects inherit the build host's native arch.

## Did the GPU port damage the CPU path?  No.

| 32 ranks, radiation off, same node type | s/step |
| --- | --- |
| Aug-24 tree rebuilt on Derecho (control, uninstrumented) | 0.98051 (slot) / 0.32418 (numa) |
| Phase-14 tree, GPU-port source compiled without `-acc` | 0.98152 (slot) / 0.32692 (numa) |

Within 0.8%.  The phase-14 CPU arm is a fair reference.  (The control tree carries 1,803 `!$acc`
directives against the phase-14 tree's 2,937, so it is a mid-port snapshot, not pristine WRF;
with no `-acc` those directives are inert, so what it controls for is the later restructuring —
YSU scratch pool, phase-13 BC work, Noah-MP SoA.)

## How it was measured

WRF ships 55 named section timers (`BENCH_START`/`BENCH_END`) that are dead code: both
`module_first_rk_step_part1.F` and `part2.F` open with `#define BENCH_START(A)` expanding to
nothing, so every physics-driver timer compiles away.  `frame/module_wrf_prof.F` (new) replaces
the accumulator and the 55 markers were rewritten mechanically into `CALL wrfprof_start('x')` /
`wrfprof_stop('x')`.  **The section names and boundaries are upstream WRF's.**  The identical
patch went into both build trees (verified byte-identical).

Two upstream defects fixed on the way: `phy_prep_tim` had a `BENCH_END` with no `BENCH_START`,
and `calc_p_rho_tim` was opened around the whole physics block and never closed, colliding with a
correct pair 2,300 lines later; the outer one is renamed `physics_block_tim` and closed.

Host-side wall timers are valid for the GPU arm because every **physics and dycore** accelerator
region in this port is synchronous, so each ends with an implicit barrier.

CORRECTION (2026-09-17): an earlier version of this paragraph claimed the port has *zero* `async`
clauses.  That is wrong.  `external/RSL_LITE/f_pack.F90:153` and `:422` both carry `async(1)`,
joined by `acc_wait(1)` in `RSL_LITE_EXCH_*` (`external/RSL_LITE/c_code.c:1045,1092`) -- the halo
pack was made asynchronous deliberately on 2026-07-25 so consecutive `RSL_LITE_PACK` calls in one
pack phase overlap.  The section timings stand, because the pack is launched and waited inside the
same halo macro and the halos lie *between* timed sections, but the justification given above is
the correct one and the blanket "zero async" statement should not be reused.

One section boundary is also wider than its name: `surf_driver_tim` starts at
`dyn_em/module_first_rk_step_part1.F:553`, which is **before** `HALO_PWP.inc` at :575, so an MPI
halo exchange is inside the 0.05075 s attributed to `surface_driver`.  `HALO_EM_HYDRO_NOAHMP` is
also inside it but inactive here (`opt_runsub=3`).  See `SFC_DRIVER_DIAGNOSIS.md`.

Reported per section: **mean over steps of the max over compute ranks** (ranks run in lockstep
between halos, so the slowest sets the step), with the per-rank mean alongside as an imbalance
ratio.  Instrumentation overhead, measured on the same node: GPU +0.40%, CPU +0.10%.

## The hotspot: 60.6% of the GPU step is in sections the CPU does faster

| section | GPU s | % GPU step | CPU s | GPU is |
| --- | --- | --- | --- | --- |
| `flow_dep_bdy` | 0.05205 | 11.2% | 0.00093 | **56.2× slower** |
| surface layer + LSM driver | 0.05075 | 10.9% | 0.00634 | **8.0× slower** |
| `relax_bdy_dry` | 0.04696 | 10.1% | 0.00847 | **5.5× slower** |
| PBL driver (YSU) | 0.03737 | 8.0% | 0.02183 | 1.7× slower |
| moist physics finish | 0.02049 | 4.4% | 0.01653 | 1.2× slower |
| `update_phy_ten` | 0.01679 | 3.6% | 0.00184 | **9.1× slower** |
| `calculate_phy_tend` | 0.01200 | 2.6% | 0.00084 | **14.2× slower** |
| `relax_bdy_scalar` | 0.00699 | 1.5% | 0.00088 | 8.0× slower |
| set physical BCs (small step) | 0.00689 | 1.5% | 0.00079 | 8.7× slower |
| `cal_deform_and_div` | 0.00675 | 1.5% | 0.00352 | 1.9× slower |
| **subtotal (17 sections)** | **0.28197** | **60.6%** | | |

Sections where the GPU wins: microphysics 3.3×, small-step `advance_u,v` 13.0×, `advance_w` 3.2×,
`calc p,rho` 12.6×, horizontal diffusion 1.9×, RK tendencies 1.3×.  The dycore port works.

### Five of the worst are not ported at all

Checked for `!$acc` inside each routine body:

| routine | file | `!$acc` |
| --- | --- | --- |
| `flow_dep_bdy` | `share/module_bc.F` | **0 — host only** |
| `relax_bdy_dry` | `dyn_em/module_bc_em.F` | **0 — host only** |
| `relax_bdy_scalar` | `dyn_em/module_bc_em.F` | **0 — host only** |
| `calculate_phy_tend` | `dyn_em/module_em.F` | **0 — host only** |
| `update_phy_ten` | `phys/module_physics_addtendc.F` | **0 — host only** |
| `spec_bdyupdate`, `zero_grad_bdy`, `set_physical_bc3d` | `share/module_bc.F` | 4, 4, 10 — ported (phase 13) |
| `surface_driver` | `phys/module_surface_driver.F` | 17 — ported |

Together those five cost **GPU 0.13479 s/step against CPU 0.01296 — 10.4×, 29.0% of the GPU
step.**  Under `mem:managed` every host touch of a device-resident field drags its pages back
across PCIe and the next kernel drags them forward again.  Phase 13 ported part of the
specified-BC path and stopped; this is the unfinished half.

### Porting them is necessary but NOT sufficient

If all five dropped to CPU cost: step **0.46504 → 0.34321 (−26.2%)**, which is still **1.049×**
the CPU.  Reaching parity needs the other two problems as well:

* **`surface_driver` is ported and still 8.0× slower than the CPU** at 10.9% of the step.
  Unexplained by anything measured here; it needs its own diagnosis and is the second action.
* **YSU is ported and still 1.7× slower** at 8.0% of the step, after the phase-13 scratch pool.

## Which kernels, exactly (NVCOMPILER_ACC_TIME pass)

Ranking only: the profiler moved the step 0.46361 → 0.51340 s (+10.7%).  Summed over ranks:
24.269 rank-s kernel, 0.131 rank-s data movement.

| source | routine | line | kernel s | % | launches |
| --- | --- | --- | --- | --- | --- |
| `external/RSL_LITE/f_pack.f` | `f_pack_int_ikj` | 152 | 3.4944 | **14.40%** | **66,736** |
| `phys/module_bl_ysu.f90` | `ysu` | 373 | 2.4331 | 10.03% | 120 |
| `dyn_em/module_advect_em.f90` | `advect_scalar` | 3526 | 1.0117 | 4.17% | 1,800 |
| `phys/noahmp/.../NoahmpWRFmainMod` | `noahmpwrfmain` | 545 | 0.7134 | 2.94% | 120 |
| `dyn_em/module_small_step_em.f90` | `sumflux` | 1614 | 0.7037 | 2.90% | 360 |
| `external/RSL_LITE/f_pack.f` | `f_unpack_int_ikj` | 200 | 0.5290 | 2.18% | 66,736 |
| `share/module_bc.f90` | `set_physical_bc3d` | 924 | 0.4912 | 2.02% | 9,114 |

**The hottest kernel in the model is the MPI halo pack.**  `f_pack_int_ikj` + `f_unpack_int_ikj`
are 16.6% of all kernel time across **133,472 launches** — about 1,112 per rank per step on grids
of 60–242 blocks.  Launch-rate-bound, not arithmetic-bound, and it is the mechanism behind phase
13's 70% scaling efficiency from 2→4 GPUs: more ranks means more halo faces means more tiny
launches.  `set_physical_bc3d` has the same shape.

Explicit data movement is **0.5% of device time**.  The managed-memory cost does not show up as
transfers; it shows up as host stall inside the unported sections above.

## Ranked actions

1. ~~**Port `flow_dep_bdy`, `relax_bdy_dry`, `relax_bdy_scalar`, `calculate_phy_tend`,
   `update_phy_ten`.**~~  **DONE — measured −34.18%, bit identical.  See the action-1 section
   above.**  (Predicted −26.2%; the extra came from spillover into seven untouched sections.)
1a. **Hoist the outer boundary loop in `relax_bdytend_core` into the kernel.**  New, and the
   clearest remaining dycore item: 156 launches/rank/step, device time only 15% of its section.
2. **Diagnose `surface_driver`** — **DONE, see `SFC_DRIVER_DIAGNOSIS.md`.**  Now the largest
   single item at **16.6%** of the ported step.  The finding: the domain is pure ocean
   (`LANDMASK=0` in all 62,001 cells), so Noah-MP returns before its land kernel, yet a forcing-map
   kernel and an accumulator-reset kernel still run — **7.109 ms/rank/step of measured device time
   for zero land** — behind 273 host mapping assignments (41.4 MB/rank/step of logical traffic).
   Total device time under this section is only 10.216 ms of the 50.752 ms, so ~79.7% remains
   unattributed and needs a same-run UVM/API timeline to split.  Lake physics and unmanaged stack
   arrays were both checked and ruled out.
3. **Batch the halo pack.**  1,112 tiny launches per rank per step is the structural ceiling on
   multi-GPU scaling; fusing or batching the per-variable packs attacks both the kernel time and
   the scaling slope.
4. **Set the rank mapping per node type, and never take the default on trust.**  The best
   mapping is OPPOSITE on the two node types (job 7501400, below).

## Coverage and limits

Leaf sections sum to 0.39371 s of the 0.46504 s GPU step (**84.7%**) and 0.31374 of 0.32715 on
the CPU (**95.9%**).  The GPU's missing 15.3% (0.071 s/step) is untimed code inside `solve_em`,
principally the halo exchanges between timed sections.  Given the halo pack is also the hottest
kernel that is likely more halo cost, but it is **not measured** and nothing here rests on it.

Other limits: CPU is `-O3 -fast`, GPU `-O2` (each config as it would be deployed).  Radiation is
off throughout.

## The GPU arm's placement was already right — and the correct mapping is the opposite one

Job 7501400, `deg0057`, single socket, 4 NUMA domains, `nvidia-smi topo -m` affinity
GPU3→cores 0-15 (NUMA 0), GPU2→16-31, GPU1→32-47, GPU0→48-63:

| mapping | GPU 4×A100 s/step |
| --- | --- |
| `--bind-to core --map-by slot` (what the arm used) | **0.46364** |
| `--bind-to core --map-by numa` | 1.51746 |
| `--bind-to numa --map-by numa` | 1.52372 |

`slot` reproduces the measured arm exactly (0.46364 vs 0.46361) and is **3.27× better** than
`numa`.  So the GPU number does not carry the CPU arm's defect, and the 1.42× CPU win stands.

Note the asymmetry: **the CPU node wants `numa` (3.03× better than `slot`) and the GPU node wants
`slot` (3.27× better than `numa`).**  Taking either default on trust costs a factor of three in
one direction or the other.  Why spreading the GPU ranks across NUMA domains is so expensive was
not measured; the plausible candidate is host access to managed-memory pages from a domain other
than the one the allocation was first touched in, given that 60.6% of the GPU step is host-side
work on device-resident fields — but that is a hypothesis, not a measurement.
