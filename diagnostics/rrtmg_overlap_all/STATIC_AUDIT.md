# RRTMG overlap/RNG static acceptance audit

`audit_overlap_all.py` is the fail-closed source gate for the complete LW/SW
cloud-overlap and RNG port.  It complements, but does not replace, the strict
H/L/S/B numerical matrix.

## Accepted inputs (2026-08-12)

The successful audit pinned every file that carries the new namelist setting
or implements the overlap walk:

| File | SHA-256 |
|---|---|
| `Registry/Registry.EM_COMMON` | `3fbe3500cb1cf1830b8425fc5dd2d1ec3a5c31526b36c7e5dbd2215fea6f488d` |
| `dyn_em/module_first_rk_step_part1.F` | `9bd301692d439ebb4c64b1606b8d1b9c713879827870e06d9e4c50bfbd0b10a8` |
| `phys/module_radiation_driver.F` | `d60003d0213f0eb69647284f85edf24bdad396acc7c74269affbd3203aefd518` |
| `phys/module_ra_rrtmg_lw.F` | `3be41414e85f6dc560a1355170d0985852c3a603f708e2179da4de763b050f24` |
| `phys/module_ra_rrtmg_sw.F` | `dbd73e7adeed5fd392fe3cc0ae4c75ad0f17a3a95cfedac8b81fa3f2ce49a7e1` |
| `share/output_wrf.F` | `154ed382b62b7cb8fdcf96b7edfafea9229ef8736e6324e68641f7488bc9dc14` |
| `run/README.namelist` | `9e2110c0e14072c223c0f24dddc4b7de2038cf516d6335b606b6d6e9e24226ff` |
| `configure.wrf` | `6de5195d78040d823cc2423336fd115e748105918f9d4395c7154d95d38c48db` |

The audit script itself has SHA-256
`0ebe0232484d445efb5de081fca749eecf0797d531ec721a51768b95ca2fdb10`.

## Exact acceptance command

Run from the WRF source root:

```bash
python3 diagnostics/rrtmg_overlap_all/audit_overlap_all.py \
  --expect-hash Registry/Registry.EM_COMMON=3fbe3500cb1cf1830b8425fc5dd2d1ec3a5c31526b36c7e5dbd2215fea6f488d \
  --expect-hash dyn_em/module_first_rk_step_part1.F=9bd301692d439ebb4c64b1606b8d1b9c713879827870e06d9e4c50bfbd0b10a8 \
  --expect-hash phys/module_radiation_driver.F=d60003d0213f0eb69647284f85edf24bdad396acc7c74269affbd3203aefd518 \
  --expect-hash phys/module_ra_rrtmg_lw.F=3be41414e85f6dc560a1355170d0985852c3a603f708e2179da4de763b050f24 \
  --expect-hash phys/module_ra_rrtmg_sw.F=dbd73e7adeed5fd392fe3cc0ae4c75ad0f17a3a95cfedac8b81fa3f2ce49a7e1 \
  --expect-hash share/output_wrf.F=154ed382b62b7cb8fdcf96b7edfafea9229ef8736e6324e68641f7488bc9dc14 \
  --expect-hash run/README.namelist=9e2110c0e14072c223c0f24dddc4b7de2038cf516d6335b606b6d6e9e24226ff \
  --expect-hash configure.wrf=6de5195d78040d823cc2423336fd115e748105918f9d4395c7154d95d38c48db
```

Result at `2026-08-12T23:47:08-06:00`:

```text
exit code: 0
RRTMG OVERLAP STATIC AUDIT: PASS (120 semantic checks, 9 negative mutations)
```

The concise execution record is `static_audit_20260812.log`.

## Guard coverage

The 120 positive checks cover:

- the scalar `rrtmg_irng` Registry default, documentation, output metadata,
  all three McICA-control bounds checks, and complete first-RK -> radiation
  driver -> LW/SW plumbing;
- absence of an executable hardcoded `irng=0`, and absence of accidental
  `WRF_CHEM`/`WRF_CMAQ` scoping around the new plumbing;
- exact KISS draw strides for modes 1--5, mode-dependent jump-cache keys,
  one-draw maximum overlap, and ordered two-draw exponential overlap;
- the MT prefix size/cache and exact per-mode index maps, preserving the
  historical seed-reset-per-physical-column semantics, with defined dummy
  KISS mapping state on MT-only launches;
- strict `>`, `>=`, and `<` overlap/cloud predicates and the exact mode-5
  clear-after-cloud reset;
- host computation of `alpha` followed by explicit kernel `copyin`, preserving
  host `EXP` bits;
- LW and SW band maps, every stochastic output layout, and all SW clear defaults
  (including `ssac=1`, plus the deliberate absence of LW-style unused-slot
  zero-fill);
- dedicated accepted mode-2/KISS fast kernels.  The LW executable fast block is
  pinned to `6dfeb5a9bcdc15c34f28e40a99f37f1f9c531e1fd3c1d8966a76ef514f22b924`;
  the SW tuned kernel body is pinned to
  `d2d395e47046da6fdf9f31614c475696e2080731d7a9f7c3de818b828793b47a`;
- production preprocessing retaining exactly the default and generic collapsed
  kernels while excluding executable CDF/CDF2/isCloudy fallback code;
- scheme-specific oracle preprocessing retaining all five modes, both RNGs,
  the realization/scatter path, and historical one-column MT call geometry;
- the active `WRF_CHEM=0`/`WRF_CMAQ=0` contract and continued CPP guards around
  the deliberately unported chemistry/coupling branches.

The nine mutations are performed only on in-memory strings.  They prove that
the gate rejects a wrong KISS stride, wrong maximum-random predicate, missing
exponential second draw, wrong SW band map, dropped first-RK RNG plumbing,
host-fallback leakage into production, wrong mode-5 reset, wrong SW clear
single-scattering default, and wrong MT second-draw index.

Any intentional edit to one of the eight inputs requires a new hash on the
command line and a fresh review of the semantic result; the audit never silently
accepts an unreviewed source revision.
