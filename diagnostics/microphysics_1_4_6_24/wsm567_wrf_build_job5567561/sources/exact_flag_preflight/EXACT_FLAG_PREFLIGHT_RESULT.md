# Exact-flag selected-object preflight

Status: **PASS; local only; no PBS submission and no deletion**.

This preflight replays the current WRF preprocessing pipeline and the exact
selected-object compiler flags from `build_wsm567_wrf_arms.pbs`, including
`-Mnofma -Kieee` and device `nofma` in strict GPU arms.  All inputs come from
the durable `frozen_inputs/` package.  It does not build or run full WRF.

## Calibration history

The first, retained run at `exact_flag_preflight/` correctly failed the old
single WSM5 ceiling:

```
ABORT: wsm5_strict_gpu module_mp_wsm5.o max REG 168 > 128
```

Every already-built object from that run was audited before revising policy.
The failed directory was not removed or reused.  The revised script wrote a
new directory, `exact_flag_preflight_v2/`, and added two diagnostic-only WSM5
arms to isolate the cause:

| WSM5 flags | kernels | functions | max registers | stack/local |
|---|---:|---:|---:|---:|
| production | 36 | 40 | 121 | 0 / 0 |
| `-Mnofma` + device `nofma` only | 36 | 40 | 119 | 0 / 0 |
| `-Kieee` only | 36 | 40 | 168 | 0 / 0 |
| strict (`-Mnofma -Kieee`, device `nofma`) | 36 | 40 | 168 | 0 / 0 |

In both 168-register objects the maximum is solely
`module_mp_wsm5_nislfv_rain_plm_1471_gpu`.  This supports separate fail-closed
ceilings: production remains 128; only the strict diagnostic arm is 168.

## Exact builder-arm replay

| Arm/object | arm kernels | functions | max registers | stack/local |
|---|---:|---:|---:|---:|
| WSM5 normal / wrapper | 36 | 40 | 121 | 0 / 0 |
| WSM5 strict / wrapper | 36 | 40 | 168 | 0 / 0 |
| WSM6 base normal / core | 37 | 37 | 162 | 0 / 0 |
| WSM6 base normal / effectRad | 37 | 0 | 0 | 0 / 0 |
| WSM6 base normal / wrapper | 37 | 6 | 86 | 0 / 0 |
| WSM6 candidate normal / core | 45 | 37 | 162 | 0 / 0 |
| WSM6 candidate normal / effectRad | 45 | 10 | 48 | 0 / 0 |
| WSM6 candidate normal / wrapper | 45 | 8 | 86 | 0 / 0 |
| WSM6 candidate strict / core | 45 | 37 | 162 | 0 / 0 |
| WSM6 candidate strict / effectRad | 45 | 10 | 48 | 0 / 0 |
| WSM6 candidate strict / wrapper | 45 | 8 | 86 | 0 / 0 |
| WSM7 normal / wrapper | 41 | 46 | 130 | 0 / 0 |
| WSM7 strict / wrapper | 41 | 46 | 128 | 0 / 0 |

Every one of the 15 selected GPU objects has exactly one sm70 image.  This
includes base WSM6 effectRad: it has one fatbinary even though it has zero
device functions and contributes zero generated kernels.  There were zero
severe/fatal diagnostics, zero refused loops, and zero unclassified warnings.
The 15 compiler warnings are all NVFORTRAN W0016 path-derived identifier
truncation; the builder explicitly recognizes only that warning class.

## Retained integrity evidence

- Preflight script SHA-256:
  `88828cfa08ff2aa1772b4ae468cbd9411b9492546e9d23248d5cbb59c6c96e6c`
- `exact_flag_preflight_v2/resources.tsv` SHA-256:
  `561a1051a1f26446d4be28db25267dd253be566f3d31bb06783643149b88d275`
- `exact_flag_preflight_v2/checksums.sha256` SHA-256:
  `80e4b1be072b83a6d41fca53e62cec85d6b955df6d39d3a26547e1fb6f45bcdb`
- `exact_flag_preflight_v2/checksum_check.log` SHA-256:
  `2372eee597f2dde52e7a46eb40f905c82946ccd50ad5d50b407c142e64cf0fdc`
- `exact_flag_preflight_v2/preflight.log` SHA-256:
  `9a6c2faf2314deac90aaccffdb7450f6421e40895f1bc53a7cdcbd15d5c95818`
- Checksum inventory: 5,905 files listed and 5,905 independently reported
  `OK`; zero failed/warning rows.

The first failed calibration and all supplemental `*.root_resources` files are
also retained as negative/control evidence.  Neither run executed `qsub`, WRF,
cleanup, unlink, or removal commands.
