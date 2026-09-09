# K11 arithmetic micro-harness

This directory isolates the two possible causes of the strict cloudy K11
residual without rebuilding or running WRF. It does not modify the live physics
source and does not submit a job automatically.

`k11_micro.F90` evaluates more than 1.2 million layer cases with a pressure
geometry matching the 99-layer `radcloud` column and its four-hPa artificial
upper buffer. It compares the original NVHPC CPU `O3DATA` result with:

1. the current sequential GPU K11 numerator and normalized value;
2. ordinary device division and CUDA `__fdiv_rn`, each fed the already-computed
   CPU numerator; and
3. two scalar-register GPU candidates whose explicitly written eight-lane
   reduction tree matches the AVX-512 tree disassembled from strict LW15
   `O3DATA`: one using ordinary operators and one using CUDA round-to-nearest
   intrinsics for every arithmetic step.

The two candidates use eight named scalars. An earlier exact micro-test used a
private `lanes(8)` array, but NVHPC placed that array in local memory; the named
scalars are intended to retain the tree in registers.

The numerator is saved before division in every arm. This makes the result
decisive:

- current-numerator mismatches plus an exact division-isolate row mean the
  reduction tree is the cause;
- ordinary division inexact but `GPU __fdiv_rn(host numerator)` exact means the
  device division must be made explicitly correctly rounded;
- zero mismatches in both candidate rows qualifies the tree formulation for a
  full node-local WRF build; it is not by itself the acceptance gate.

Run on an allocated V100 node:

```bash
cd /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/lw16_discrepancy/variant_work
./run_micro.sh strict
```

Or submit the supplied wrapper manually:

```bash
qsub k11_micro.pbs
```

Use `qsub -v MODE=both k11_micro.pbs` to additionally characterize the normal
FMA-enabled build. The strict arm uses the project's proven pair of controls,
`-Mnofma` and `-gpu=...,nofma`. Outputs are `compile.<mode>.log` and
`run.<mode>.log` in this directory.

Before treating the CPU-tree result as meaningful, check that
`compile.strict.log` reports host vectorization for the `HJJ` loop. Once a
candidate is exact here, splice the same tree into a job-private LW16 copy and
run the existing `nofma_lw15_lw16.pbs` and `nofma_radcloud_runonly.pbs` gates.
Only the full 194-field `radshort` and `radcloud` comparisons establish WRF
bit identity.

## Measured micro-results

Job 5560705 first verified the disassembled tree with an eight-element private
array. In 1,216,512 strict cases, current K11 differed in 88,694 numerators,
while the CPU-tree numerator, ordinary normalization, and `__fdiv_rn`
normalization were all exact. Feeding the host numerator to either GPU division
was also exact, proving that division is not the residual's cause.

Job 5560709 tested the register-only forms under host-and-device no-FMA:

- scalar ordinary tree: zero numerator and normalized mismatches;
- scalar all-RN-intrinsic tree: zero numerator and normalized mismatches;
- resource report for the ordinary candidate kernel: 55 registers, zero stack,
  zero local memory, and zero shared memory.

Job 5560710 repeated with normal FMA-enabled compilation. The scalar ordinary
tree again had zero numerator and normalized mismatches. The all-RN form had
4,707 numerator mismatches because it deliberately prevents the contraction
used by the normal host build. Therefore the production candidate is the
ordinary-operator scalar tree: it follows the active build's contraction policy
and reproduces the host result in both modes.

Raw evidence is retained in `k11_micro.5560705.pbs.log`,
`k11_micro.scalar.pbs.log`, `k11_micro.scalar.normal.pbs.log`, and
`resource.scalar.5560709.log`.
