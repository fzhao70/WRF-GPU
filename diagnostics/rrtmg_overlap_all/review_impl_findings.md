# Independent implementation review (2026-08-12)

## Source under test

The direct test log binds its result to these source hashes:

```text
2d987c9199bf4c3fb6f785eab53a18f8f8585bc53a7174cbe5bca4b6aad33d79  phys/module_ra_rrtmg_lw.F
09698fa453f74fe8fa9895beccf26a9421928319bde751f2b0cf18ddf2352fa3  phys/module_ra_rrtmg_sw.F
```

## Finding and fix made during review

LW's public `generate_stochastic_clouds` declares `changeSeed` optional, but the first draft used it
directly in the KISS advance loop and MT cache. A direct caller omitting it would therefore reference
an absent optional argument. The implementation now matches SW: local `iseed` defaults to one,
is replaced only when `present(changeSeed)`, and is used by the KISS advance, MT constructor, and MT
cache key. The initial MT construction is also oracle-only; production constructs it only on a cache
miss.

No remaining semantic discrepancy was found in the reviewed code.

## Exact semantics checked

- KISS draw strides are `nlay` for modes 1/2, one for mode 3, and `2*nlay` for modes 4/5. The source
  jump operators were checked against sequential KISS states at strides 1, 8, 16, 102, 204, 297,
  and 594 (272 state comparisons, zero mismatches).
- MT uses an immutable seed-reset prefix for every physical column. This reproduces pre-batching WRF,
  which invoked McICA with `ncol=1` and reconstructed seed 150 (LW) or seed 1 (SW) for every column.
- Mode 2 carries only when the previous CDF is strictly greater than `1-cldf`; equality takes the
  scaling arm. The final cloud predicate is greater-than-or-equal.
- Modes 4/5 consume two draws at every layer, including layer one; correlation occurs only when the
  second draw is strictly less than alpha. Mode 5 resets alpha only for exact current cleaned cloud
  fraction zero following a positive previous fraction.
- LW output order is `(subcolumn,column,level)` and uses `ngb(subcolumn)`. SW output order is
  `(subcolumn,level,column)` and uses `ngb(subcolumn)-(ngb(1)-1)`. SW clear defaults are
  `tau=0, ssa=1, asm=0, fsf=0`; LW clear optical depth is zero.
- The scheme-specific host-oracle macros exclude production executable fallback code. MT oracle
  driver calls retain rank with one-column slices and reset the generator for every physical column;
  KISS oracle calls remain batched because their streams are column-independent.
- `rrtmg_irng` is threaded Registry -> first RK step -> radiation driver -> both standard RRTMG
  drivers, validated as 0/1 on the host, and written to WRF metadata.

## Executed evidence

`review_direct_mcica.sh` compiles the actual current McICA modules twice with GNU Fortran 12.5
OpenACC host execution: once with the generic production kernels and once with both retained host
oracles. It runs both LW and SW for the complete 14-configuration matrix and serializes all 13
stochastic output arrays. The two 163,240-byte streams compare byte-for-byte:

```text
PASS direct current-source McICA configurations=14
PASS direct current-source McICA configurations=14
PASS direct production generic kernels == retained host oracle byte-for-byte
0fa3f07397009b2a39bd3e7aeb98e9b32505bd0f9a2d68856382852a11bdec0c  review_direct_prod.bin
0fa3f07397009b2a39bd3e7aeb98e9b32505bd0f9a2d68856382852a11bdec0c  review_direct_oracle.bin
```

See `review_direct_mcica.log`, `review_direct_mcica_driver.F90`, and `review_direct_mcica.sh`.

`review_overlap_semantics.py` is an implementation-independent binary32 model. It separately checks
the strict thresholds, reset predicate, layouts, band maps, clear defaults, source jump formulas,
and all 14 overlap/RNG/idcor configurations. See `review_overlap_semantics.log`; result: 14/14 and
zero CDF-bit/cloud-decision mismatches.

## Remaining validation boundary

These focused checks validate logic, Fortran syntax in production/oracle preprocessing, OpenACC
construct syntax, cache switching, and direct current-source equivalence on an OpenACC host target.
They do not replace the required NVHPC/V100 build, kernel/refused-loop inspection, or the full-WRF
H/L/S/B checksum matrix. In particular, NVHPC mapping of the saved allocatable MT prefix and actual
device execution remain build/run gates.
