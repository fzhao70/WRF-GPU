# dynfuse: dynamics kernel fusion in advance_mu_t, advance_w, advect_scalar (vertical), 2026-10-02

Source: copy of the production tree (42fe1a2e). Edit by Codex to a written spec (session 01a0fdb5), then reviewed;
Codex's added explicit data clauses (6 directives) were removed and the advance_w history comment restored.
Patch: `dynfuse.patch`. Build 7687316, wrf.exe `d3476d09`.

| routine | before (2-node 1 km, ms/step, job 7678341 trace) | change |
| --- | --- | --- |
| advance_mu_t | 3 kernels, 10.7 (gang-over-j kernel 7.3) | 2 kernels: thread-per-column (dvdxi -> module scratch `amt_dvdxi`), t_ave/t update merged into the wdtn/t kernel |
| advance_w | 10 kernels, 12.7 | 4 per call: rhs zeroing into the t_2ave/rhs kernel; phi-advection + ph-conversion merged; surface w unchanged; w update + top w + Thomas sweeps + damping + ph in one thread-per-column kernel |
| advect_scalar vert_order 3 | gang kernel with private vflux, 6.9 | collapse(3), both face fluxes in registers (ADVF pattern) |

Bit-identity rule used: a value whose last operation is a multiply must not reach an add/subtract in the same basic
block (the backend fuses it into an FMA); such values still pass through memory in a separate DO loop or come out of
an IF branch.

## A/B vs production 42fe1a2e (palindrome; 20-min windows; history at the end; cmp of wrfout at t=0 and end)

| case | job | P mean | F mean | mean | ordinary median P -> F | identity |
| --- | --- | ---: | ---: | ---: | --- | --- |
| 5 km, 4 A100 | 7687317 | 0.07368 | 0.07369 | +0.02% | 0.05347 -> 0.05328 (-0.36%) | 3/3 byte identical |
| 2.5 km, 4 A100 | 7687317 | 0.14958 | 0.14534 | **-2.83%** | 0.11349 -> 0.10916 (-3.81%) | 3/3 byte identical |
| 1 km, 4 A100 | 7687317 | 0.40985 | 0.39471 | **-3.69%** (-15.1 ms) | 0.35315 -> 0.33806 (-4.27%) | 3/3 byte identical |
| 1 km, 8 A100 (2 nodes, quilted) | 7687318 | 0.22871 | 0.22152 | **-3.15%** (-7.2 ms) | 0.19858 -> 0.19151 (-3.56%) | 5/5 byte identical |

Repeat spread of P: <= 0.19% in every case. 1 km 8 A100 vs 8 CPU nodes (0.39676 s): 1.735x (P, this job) -> 1.791x.
1 km 4 A100: 1.005x faster than 8 CPU nodes (was 1.03x slower).
5 km: no gain (125x125 patches = 15.6k columns per GPU; the thread-per-column kernels have too few threads there).

7-day 5 km gate (job 7687755, Cray MPICH, 4 ranks): **43/43 wrfout byte identical** to the COMB2 7-day reference; wall 1465 s
(ADVF2/M 7-day, job 7670277: 1465 s). PASS.
