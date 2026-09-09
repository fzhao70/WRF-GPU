# Retained WSM567 calibration fixture failure

This is a harness diagnosis, not a WSM source result.  Nothing from the three
result directories was removed or reused.

| Scheme | PBS job | Exit/walltime | First arm | Job-log SHA-256 | First-output SHA-256 |
|---|---:|---|---|---|---|
| WSM5 (`mp_physics=4`) | 5565704 | 2 / 00:01:36 | normal pristine-control host, warm, r4 | `dc5d68826b1e4e4ee4b378f1dd858a62da760f6c406307a772f16275dd2a7990` | `b2e98479bdce813471f16341810838d22eb94620ecaebd60c2f6259eb13e7555` |
| WSM6 (`mp_physics=6`) | 5565705 | 2 / 00:01:16 | normal base GPU, warm, r4 | `99f979d04ca7e01b5fbc2ef8567a45bf0110a9a96c2943375dae1f0a894ce7e6` | `f91caf389ff3179e90975c001fe3c4b6beee08362d4b8f09ef6c7f403c264eaa` |
| WSM7 (`mp_physics=24`) | 5565706 | 2 / 00:02:00 | normal pristine-control host, warm, r4 | `0be9a450c5f9ef7250e02d1f7674d831a0f745c37ef9651c98b20cbb10ea688f` | `fe6163654526d213fa3aaee5e8d6b1b40d5d7d2208d50a144ab1bdf53571d4ce` |

All three first executions completed WRF successfully, produced two-record
history output, and then stopped at the unchanged `--require-radii` gate:

```
WSM WRF ACTIVATION FAIL: RE_CLOUD outside [2.490000000e-06,
5.000000000e-05] m: [0.000000000e+00, 0.000000000e+00]
```

The submitted `namelist.output` files prove `USE_MP_RE=1` but also prove
`RA_LW_PHYSICS=0` and `RA_SW_PHYSICS=0`.  In standard WRF,
`phys/module_physics_init.F` initializes `has_reqc`, `has_reqi`, and
`has_reqs` to zero at lines 1072--1074.  Lines 1075--1112 set them to one only
when `use_mp_re=1`, the microphysics option is supported (including WSM5,
WSM6, and WSM7), and both radiation choices are compatible RRTMG/Goddard
schemes.  Therefore the all-zero radii are the expected result of the original
fixture and are common to every source arm.

The corrected consumer derives `RA_LW_PHYSICS=4`, `RA_SW_PHYSICS=4`, and
`RADT=1000` for every run.  The longest case is twelve minutes, so this gives
the required initialization call without repeated scheduled radiation calls.
All twelve RRTMG coefficient/ozone/aerosol inputs are pinned by
`wsm_rrtmg_inputs.sha256`, verified at the canonical source, copied and
reverified in both templates, and reverified through per-run links.  The radius
range/activity gate is not weakened.
