# Third arm v2 — managed-memory isolation campaign

**VOID.** The per-file compiler wrapper never stripped `-acc=gpu`/`-gpu=...` from any Noah-MP source,
so arm F is simply the GPU arm rebuilt and arm E2 is flag-identical to arm E. Neither of the two
quantities this campaign existed to measure — the managed-memory tax on the upstream tree (E/E2) and
the tree conversion alone (E2/F) — was measured. The single salvageable result is that E/F = 2.3277
independently reproduces W8's 2.3251 GPU speedup on a different node, from separately built binaries.
The managed-memory question from `PHASE_NOAHMP_WRF_INTEGRATION_PLAN.md` §8.3 remains entirely open
after two campaigns.

## What was intended

Three arms, all normal full GPU builds with `-acc=gpu` and `mem:managed` intact for the whole of WRF,
differing only in the Noah-MP objects:

| arm | Noah-MP tree | Noah-MP flags | source |
|---|---|---|---|
| E | upstream | `-acc` + `mem:managed` | W8 pinned H binary, reused |
| E2 | upstream | GPU flags stripped | build job 5836497, casper36 |
| F | converted (C1/C5) | GPU flags stripped | build job 5836484, casper36 |

`configure.wrf` was left carrying all GPU flags; the flag removal was to be done by a wrapper injected
into `SFC`/`DM_FC` that stripped `-acc=gpu` and `-gpu=...` only for files under `phys/noahmp/`.

## Why it is void — the wrapper was inert

`configure.wrf:424`, the `.F90.o` suffix rule, invokes the compiler as:

```make
$(FC) -o $@ -c $(FCFLAGS) $(OMP) $(MODULE_DIRS) $(PROMOTION) $(FCSUFFIX) $*.tmp.f90
```

`make` runs with `phys/` as its working directory, so for target `noahmp/src/GpuFoo.o` the argument
handed to the compiler is `noahmp/src/GpuFoo.tmp.f90`. The wrapper's decision was:

```bash
if [[ "$INPUT_FILE" =~ phys/noahmp/ ]]; then STRIP_GPU_FLAGS=1; fi
```

The literal substring `phys/noahmp/` never appears in that argument, because `phys/` is the working
directory rather than part of the path. Every compile therefore took the pass-through branch and every
Noah-MP object was built with the full GPU flag set. A match on `noahmp/` alone, or a check against the
absolute path, would have worked.

## Evidence that the Noah-MP objects still carry device code

`nm <obj> | grep -c __pgi_uacc` on `phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.o`:

| tree | uacc symbols | device sections | object size |
|---|---:|---:|---:|
| F build (5836484) | 15 | 3 | 4,189,216 |
| accepted G source tree (5831530) | 15 | 3 | 4,189,200 |

Identical instruction-level content, 16 bytes apart. Across F's whole tree, **9 of 321** Noah-MP
objects carry OpenACC device code. The Noah-MP kernels are compiled and launched in arm F.

Device sections in nvhpc relocatable objects are named `.nvFatBinSegment`, `__nv_relfatbin` and
`__nv_module_id`. **The earlier `readelf -S | grep nv_fatbin` check used during this campaign matches
none of these and is vacuous**: run it against a known-ported object such as `phys/module_ra_rrtmg_lw.o`
and it also reports zero. That invalid check is why the inert wrapper survived to a full timing run.
The correct probe for a relocatable object is `nm | grep __pgi_uacc`.

## Measurements

Job 5836729, casper24 for all 12 runs, 400x400x100, 120 steps, 3 warmup discarded, max-rank median per
step, arms interleaved `E2 F E` x4. Medians recomputed independently from the raw `rsl.error.*` files.

| run | arm | median (s) | scored range |
|---|---|---:|---|
| 01 | E2 | 1.23250 | 1.22197-1.34352 |
| 02 | F | 0.53025 | 0.52194-0.53920 |
| 03 | E | 1.23823 | 1.22618-1.33224 |
| 04 | E2 | 1.23014 | 1.22092-1.33424 |
| 05 | F | 0.52908 | 0.52282-0.53542 |
| 06 | E | 1.23437 | 1.22471-1.33368 |
| 07 | E2 | 1.22942 | 1.21909-1.33317 |
| 08 | F | 0.53168 | 0.52434-0.53905 |
| 09 | E | 1.23141 | 1.22049-1.33604 |
| 10 | E2 | 1.22844 | 1.21819-1.32833 |
| 11 | F | 0.52899 | 0.52285-0.53677 |
| 12 | E | 1.23017 | 1.22118-1.33421 |

| arm | run medians | median of medians |
|---|---|---:|
| E | 1.23823, 1.23437, 1.23141, 1.23017 | **1.23289** |
| E2 | 1.23250, 1.23014, 1.22942, 1.22844 | **1.22978** |
| F | 0.53025, 0.52908, 0.53168, 0.52899 | **0.52967** |

| ratio | measured | predicted | what it actually is |
|---|---:|---|---|
| E/F | 2.3277 | ~1.5x | the GPU speedup, not a host effect — **VOID as a §8.3 result** |
| E/E2 | 1.0025 | 1.46-1.48x | a null by construction: E2 is flag-identical to E — **VOID** |
| E2/F | 2.3218 | 1.04-1.13x | the same GPU speedup again — **VOID** |

E2's binary (`eea542ca...`) differs from the reused H binary (`3821a921...`) by 280 bytes on a 77 MB
executable, consistent with embedded build-path strings rather than any functional change.

Binaries: E `3821a9214e2c61f545e368d41914de96962b340716efeb35cc26ed7cb83ee076`,
E2 `eea542caafb510eb7427cab0721bd7d504a041bf6bdca4907e18901b37e2e3fc`,
F `a2dd904dd0b45e8652bc50b7db469d2bb5e16381a67a0fc4e1aff6a1ffe0ff52`.

## The one result that stands

**E/F = 2.3277 on casper24 (job 5836729) independently reproduces W8's 2.3251 on casper30 (job
5832676).** Different node, separately built binaries, same protocol: 1.23289 -> 0.52967 s here against
1.201240 -> 0.516645 s there. The headline GPU speedup for the Noah-MP port now holds on two nodes.
This is a by-product of a void experiment, not its objective.

## The control result, which also stands

Job 5836496 settled the mechanism question that motivated the redesign. The same array, allocated two
ways, both linked with the full `-acc=gpu -gpu=cuda12.9,cc70,mem:managed` line, probed with
`cudaPointerGetAttributes`:

```
WITH gpu flags at compile     : MEMTYPE=MANAGED
WITHOUT gpu flags at compile  : MEMTYPE=UNREGISTERED_PAGEABLE
```

**Per-object compile flags govern whether `ALLOCATE` returns managed memory; the link-line flag does
not override them.** A per-file wrapper is therefore a sound mechanism for this experiment — it simply
was not working here. Any third attempt can build on this result rather than re-deriving it.

An earlier version of this control, using OpenACC `acc_is_present` instead of `cudaPointerGetAttributes`,
cannot answer the question: an array compiled without `-acc` is trivially absent from the device data
map whether or not its memory is managed. That version also printed a verdict contradicting its own
data. Neither should be cited.

## What this does NOT establish

- **The managed-memory tax on Noah-MP inside WRF.** Unmeasured. `COST_DECOMP_RESULTS_2026-09-03.md`'s
  1.46-1.48x remains a standalone-harness figure that has never been reproduced in WRF.
- **The value of the C1/C5 fixed-shape conversion on the host.** Unmeasured.
- **Any claim that the port's host benefit comes from eliminating allocations rather than escaping
  managed memory.** Neither term was measured; such a claim is unsupported.
- **That arm E2 had anything stripped at all.** The wrapper was inert for E2 as well; E/E2 = 1.0025 is
  what a null change produces.

## What a third attempt would need

1. Fix the wrapper path match: test `noahmp/` (or the absolute path), not `phys/noahmp/`.
2. Gate on `nm | grep __pgi_uacc` over the Noah-MP objects, and make the gate FAIL if the count is
   non-zero for a stripped arm. Assert a positive control in the same gate — a known-ported non-Noah-MP
   object such as `phys/module_ra_rrtmg_lw.o` must report a non-zero count — so a probe that silently
   matches nothing cannot pass.
3. Only then time. Both prior campaigns reached a full timing run on an unverified build.

## Prior campaign

`../THIRD_ARM_RESULTS.md` records the first attempt, also void: it removed `-acc` globally, which
removed `mem:managed` from both arms and disabled every other GPU port in WRF.
