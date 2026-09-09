---
name: les-correctness-test-has-no-power
description: A 600 s pointwise CPU-vs-GPU comparison of the 400x400x100 LES cannot detect a port defect — a 1-ULP CPU perturbation reproduces it exactly
metadata:
  type: project
---

Proven 2026-08-28 in `WRFV4.8.0/diagnostics/pathA_20260822`. The integrated
400x400x100 / 4-rank / dt=1 s / 600 s LES correctness test is **not a valid
acceptance gate**, because the configuration is chaotic at that horizon.

Control experiment: perturb `T` **and** `THM` in the seeded wrfinput by 1 ULP of
float32 (max relative 1.016e-07), rerun the SAME CPU binary 600 s, compare against
the unperturbed CPU run. Result — CPU-vs-CPU' and CPU-vs-GPU are indistinguishable:

| | CPU-vs-CPU' | CPU-vs-GPU |
|---|---|---|
| failing variables | 61 | 61 |
| SWDOWN max / rmse | 126.0 / 10.45 | 126.0 / 10.42 |
| CLDFRA max | 1.000 | 1.000 |
| TSK max | 4.533 | 3.386 |

TSK diverges MORE in the CPU control than in the GPU arm.

**Trap:** `use_theta_m=1` is the WRF 4.x Registry default, so **THM is the prognostic
thermodynamic variable and T is diagnosed from it**. A first control perturbed only
`T` and produced a bit-identical 600-step run — the perturbation was a complete no-op.
Perturb THM (or both). Also: the state is float32, eps ~ 1.19e-7, so a round-off-sized
control perturbation is ~1e-7 relative, NOT 1e-14.

Short-horizon run (30 s, output every 5 s) localizes the divergence mechanism:
all initial error points lie within 3 K of 273.15 K, in the k band where the
domain-mean temperature crosses freezing — **temperature-threshold branch flips in
WSM6 ice microphysics**, seeded by round-off. The difference JUMPS at the first
output then DECAYS (T: 0.708 -> 0.473 K); it does not grow exponentially.
At short range the heavily-ported components are clean: RTHRATEN/SWDOWN/GLW flat at
round-off (RRTMG fine), TSK at 30 ULP (Noah fine), QCLOUD difference exactly 0.

**What to use instead of a 600 s pointwise gate:** short-horizon comparison (a few
timesteps, before threshold flips propagate), per-component isolation tests, and
conservation checks. See [[universal-port-gate]] and [[rrtmg-port-completeness]].

The CPU model IS bit-reproducible run-to-run, so these differences are not run-to-run noise.
