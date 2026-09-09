# Noah-MP standalone: AoS -> SoA conversion results — 2026-08-30

## Decision

The standalone Noah-MP GPU port's per-column state has been converted from Array-of-Structures to
Structure-of-Arrays. All 784 fields across all five state objects are converted. Every stage is
bit-for-bit identical to the accepted baseline. At the realistic column count the fused stage-4
kernel is **1.341x faster** and end-to-end throughput is **1.299x faster**.

This does not change Noah-MP physics, and it does not make the port faster than the CPU node it
runs on. WRF production dispatch remains disabled; no WRF source was compiled, edited, or
dispatched.

## Headline measurement

Job `5772586.casper-pbs`, strict stage 4, mixed fixture, three repeats, median.
Baselines are the accepted C8 numbers from job `5678526.casper-pbs`.

| columns | kernel col-steps/s | vs baseline | end-to-end col-steps/s | vs baseline |
|---:|---:|---:|---:|---:|
| 8,192   | 550,031   | 1.004x | 502,984 | 0.996x |
| 131,072 | 1,113,964 | **1.341x** | 997,315 | **1.299x** |

Per-repeat kernel values at 131,072: 1,130,541 / 1,113,964 / 1,102,276 — the effect is far
outside run-to-run variability.

### The 8,192 result is the control, not a failure

At 8,192 columns the kernel launches 256 blocks over 80 SMs — 3.2 blocks/SM. The GPU is starved
of thread blocks, so memory behaviour is not the binding limit and coalescing cannot help. It
didn't (1.004x). At 131,072 columns the machine is saturated and memory access dominates, and
that is exactly where the 34% appears. A speedup visible at both sizes, or only at the small
size, would have indicated a different cause.

## Against the CPU

| | before SoA | after SoA |
|---|---:|---:|
| one V100, end-to-end @131,072 | 767,700 | 997,315 |
| one 36-core Casper node | 2,460,337 | 2,460,337 |
| **CPU / GPU** | **3.205x** | **2.467x** |

The port still loses to its host node, by 2.47x instead of 3.20x — roughly **one third of the way
to parity**. This is progress, not a fix.

## What was converted

| step | object | fields | ref rewrites | body rewrites | gate job |
|---:|---|---:|---:|---:|---|
| 1 | forcing scalars | 26 | 132 | 0 | `5770617` |
| 2 | biochem scalars | 117 | 377 | 0 | `5770691` |
| 3 | config scalars | 76 | 453 | 0 | `5771989` |
| 4 | water scalars | 190 | 808 | 0 | `5772070` |
| 5 | energy scalars | 213 | 919 | 0 | `5772581` |
| 6 | biochem arrays | 12 | 24 | 18 | `5772582` |
| 7 | config arrays | 5 | 81 | 343 | `5772583` |
| 8 | energy arrays | 84 | 321 | 548 | `5772584` |
| 9 | water arrays | 59 | 381 | 1,348 | `5772585` |
| | **total** | **784** | **3,496** | **2,257** | |

5,753 line edits in total. `GridIndexI`/`GridIndexJ` are permanently excluded — they are the
column index itself, so converting them would require the column index to read the column index.

Every step reproduced baseline md5 `d6d92ffb318070873bbe224f5bc9fe5c` (74,641,117 bytes) at
4,096 columns x 30 steps, mixed, stage 4, strict flags.

## Verification independent of the generators

Checked against the final tree `soa_c10/s9_tree` with a parser written separately from the
generators and their audits:

| check | result |
|---|---|
| residual convertible AoS refs, all five objects | 0 |
| `GridIndexI`/`GridIndexJ` refs surviving | 683 (correctly excluded) |
| array associate targets that are sections, not whole components | **0** |
| `soa_icol_` declarations vs captures | 133 / 133, no mismatches |
| per-file array-reference counts vs input tree at each step | identical |
| prior steps' SoA reference counts preserved at each step | yes |

SoA references in the final tree: forcing 210, config 777, biochem 788, water 1,936, energy 2,131.

Each step also ran a negative control: revert exactly one rewrite, confirm the audit exits
nonzero and names the file, restore and verify by SHA-256.

## The three defects the gates caught

**1. Device descriptors were never refreshed after allocation.** Each container declares
`!$acc declare create(<obj>)`, which makes the device copy at program start when every allocatable
component is unallocated. `SoaAllocateAll` allocated on the host but nothing updated the device
descriptors, so the first kernel to dereference them died with `CUDA_ERROR_ILLEGAL_ADDRESS`.
Fixed by adding `!$acc update device(<obj>)` after allocation in `SoaAllocMod` /
`WaterSoaAllocMod`. The null control (step 0b) could not catch this: it passed *because* nothing
dereferenced SoA data in a kernel.

**2. The column index was destroyed mid-routine.** `ConfigVarInitMod.F90:78` sets
`noahmp%config%domain%GridIndexI = undefined_int`, and 28 later lines in the same routine kept
using it as a subscript. Under AoS there was no subscript so the ordering never mattered. This
cost four gate runs on step 3 — wrong column, then undefined value, then a segfault. Fixed by a
rule change, not a patch: every converted procedure captures the index once at entry into a
routine-local `soa_icol_` and subscripts with that. `ConfigVarInTransfer` captures from its dummy
argument instead, since it only assigns the struct copy at line 92.

**3. The harness lives outside the generated tree.** `c0b_project/src/StandaloneC6DriverMod.F90`
writes 7 config scalars and 2 config arrays every timestep, and `noahmp_c6_gpu.F90` holds 3 more
config-array references. The generator never sees these files. Left unconverted they wrote into
the now-unread AoS struct, producing `NOAHMP_STATUS code=401`. Fixed by *mirroring* — keeping the
AoS assignment and adding the SoA one beside it — so every intermediate tree stays buildable and
reproducible from the same shared project.

Two entry points needed the index established before any converted routine ran:
`NoahmpC6InitializeColumnConfig` and `pack_guard_column`.

## Known limitations

- **`column_state` is still 9,208 bytes.** Each step deliberately kept `type(X) :: X` declared in
  `NoahmpVarType.F90` so the step stayed reversible. Those components are now dead — never read —
  but still allocated: about 1.2 GB of wasted device memory at 131,072 columns. The speedup comes
  from relocating reads to coalesced arrays, not from shrinking the struct.
- The measurement is one V100 versus 36 CPU cores. A fully used four-GPU node would now be about
  4.0M col-steps/s against the CPU's 2.46M, but that has not been measured.
- The win is size-dependent. LES per-rank land columns must stay in the 10^4-10^5 range for it to
  appear.
- All results are the frozen synthetic standalone capability, not WRF or LES claims.

## Next candidates, in order

1. Delete the five dead AoS components from `noahmp_type`. Reclaims ~1.2 GB and may add a little
   more by relieving cache pressure. Gated by the same byte-identity test.
2. Re-run the `maxregcount` sweep. The previous sweep (job `5765421`) showed throughput falling
   monotonically to 0.598x at 50% occupancy, but that was measured against the AoS access
   pattern; the register/occupancy tradeoff may be entirely different now.
3. Only then revisit kernel splitting / outlining.

## Reproduce

    cd .../diagnostics/noahmp_standalone/soa_c10
    python3 generate_s<N>_<obj>.py && python3 audit_s<N>_<obj>.py && ./build_s<N>.sh
    qsub run_s<N>.pbs        # byte-identity gate
    qsub run_s9_perf.pbs     # performance, C8 protocol

Noah-MP gitlink `5da0b241e48ecfd9a2a1bd667ed554765856d589`; NVHPC 25.9, CUDA 12.9,
`cc70,nofma,noflushz`, `mem:managed`, vector length 32, single precision.
