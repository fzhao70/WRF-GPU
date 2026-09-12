# Independent WRF-driver reader census

Verdict: **PASS for the six NoahmpIO components' Fortran consumers.** No such
consumer reads outside `1`, `NoahmpIO%KTS`, or `NoahmpIO%KTS+1`. The inventory
also found four real `io%DZ8W` reads missing from the plan; all read level 1.
No counterexample to Stage A was found, so the candidate was prepared only
after completing this check.

Method: `census_audit.py` walks every source file and scans characters into
case-insensitive identifier/punctuation tokens, independent of object name.
It inspects member selectors, statement sides, and balanced subscript lists;
it includes every target identifier, declarations, same-named input arguments,
and generated `.tmp.f90` files. This is not a search for `NoahmpIO%T_PHY` or a
repetition of the plan's grep. Unknown member uses and unapproved reader
subscripts stop the audit. The resulting statements were inspected in their
surrounding routines, including `io`'s declaration as `type(NoahmpIO_type)`
at `NoahmpGpuDriverMod.F90:1937`. `census_occurrences.json` retains the exact
source lines, classifications, repeated uses on the same line, and source
SHA-256 values. This is a lexical/statement audit, not a claim of compiler
based interprocedural proof.

All file:line references in the tables below are relative to
`phys/noahmp/drivers/wrf/` in the live source captured on 2026-09-10.
Generated files are a separate snapshot because another build is active.

Build scope was checked: `phys/Makefile:262` defines `NOAHMP_MODULES`, listing
`noahmp/drivers/wrf/*.o` (including host and GPU transfer modules at 297-306).
`phys/Makefile:594,611` incorporates these modules into the WRF physics build;
`615-618` explicitly checks for the WRF driver sources. Every driver object
in that makefile belongs to `drivers/wrf`. **`drivers/erf`, `drivers/lis`, and
`drivers/hrldas` are NOT built by WRF and are out of scope.**

## Reader maxima

“Reader” here means a Fortran consumer of the six NoahmpIO component values.
Data-management transfers and unrelated same-named WRF input arrays are
listed explicitly below rather than conflated with these consumers.

| Component | Every original-source Fortran READ, with exact k expression | Maximum k read |
| --- | --- | --- |
| DZ8W | `ConfigVarInTransferMod.F90:102` (k=`1`); `ConfigVarInTransferMod.F90:103` (k=`1`); `GpuConfigVarInTransferMod.F90:108` (k=`1`); `GpuConfigVarInTransferMod.F90:109` (k=`1`); `NoahmpGpuDriverMod.F90:1953` (k=`1`); `NoahmpGpuDriverMod.F90:1955` (k=`1`); `NoahmpGpuDriverMod.F90:1957` (k=`1`); `NoahmpGpuDriverMod.F90:1958` (k=`1`) | 1 |
| T_PHY | `ForcingVarInTransferMod.F90:40` (k=`1`); `GpuForcingVarInTransferMod.F90:46` (k=`1`) | 1 |
| QV_CURR | `ForcingVarInTransferMod.F90:43` (k=`1`, `1`); `GpuForcingVarInTransferMod.F90:49` (k=`1`, `1`) | 1 |
| U_PHY | `ForcingVarInTransferMod.F90:41` (k=`1`); `GpuForcingVarInTransferMod.F90:47` (k=`1`) | 1 |
| V_PHY | `ForcingVarInTransferMod.F90:42` (k=`1`); `GpuForcingVarInTransferMod.F90:48` (k=`1`) | 1 |
| P8W | `ForcingVarInTransferMod.F90:44` (k=`NoahmpIO%KTS`, `NoahmpIO%KTS+1`); `ForcingVarInTransferMod.F90:45` (k=`1`); `GpuForcingVarInTransferMod.F90:50` (k=`NoahmpIO%KTS`, `NoahmpIO%KTS+1`); `GpuForcingVarInTransferMod.F90:51` (k=`1`) | max(1, KTS+1) = 2 when KTS==1 |

## KTS assignment and permanent assertion

`NoahmpWRFinitMod.F90:197` assigns **`NoahmpIO%kts = kts`**, with `kts` the
initialization wrapper's WRF input argument. Line 198 similarly sets `kte`.
The main wrapper does not assign KTS; its assertion therefore checks the
initialized IO member before any per-column copies. It executes once per
wrapper invocation, outside both I/J loops, including subsequent invocations
and domains; it is not hidden behind a process-wide SAVE flag.

The existing hardcoded level 1 and pressure KTS conventions motivate the
requested permanent assertion. They do not mathematically prove that arbitrary
WRF vertical decompositions must have KTS=1. The assertion makes that supported
contract explicit. The candidate retains all three requested P8W statements,
even though level 1 and KTS coincide when the assertion holds.

## How classifications handle data directives and homonyms

READ = a value consumed; WRITE = a component value assigned; METADATA =
declaration, allocation/lifetime, allocated/loc/lbound/ubound query, or the
requested special category for initialization to `undefined_real`.
The whole-component OpenACC `copyin`/`update device` mentions are explicitly
**READ / WRITE (conditional host-to-device transfer)**, with implicit extent
`KMS:KME`; they are not metadata-only queries. The runtime may omit those
transfers for managed allocations; M0 measures that. Thus the literal statement
“no operation ever touches other levels” would be false for initializations
and potentially transfers. The safety claim about *Fortran consumers* survives.
Stage A deliberately leaves these directives and allocations intact.

Unqualified `DZ8W`, `U_PHY`, and `V_PHY` in the urban driver are original WRF
dummy arguments, not aliases of these IO allocations: see declarations at
`NoahmpUrbanDriverMainMod.F90:92,93,100` and the `noahmp_urban` call in
`phys/module_surface_driver.F:3399` (original WRF arguments passed independently
of `NoahmpIOdom`). The urban code does read k=`K` through the atmospheric loop
and passes whole WRF arrays to BEP/BEP_BEM. Those homonyms do not invalidate
restricting the separate NoahmpIO copies. In `NoahmpWRFmainMod` the original
WRF RHS arrays are READ at k=`:` while the NoahmpIO LHS is WRITE. The complete
inventory includes these occurrences so neither distinction is hidden.

## Complete per-component inventory

Each row is one source line mentioning that identifier. Repeated occurrences
on one line are shown together. Exact source text is in the JSON sidecar.

### DZ8W

| File:line | Classification | k expression(s) for READ | Context |
| --- | --- | --- | --- |
| `ConfigVarInTransferMod.F90:102` | READ | `1` | Fortran consumer |
| `ConfigVarInTransferMod.F90:103` | READ | `1` | Fortran consumer |
| `GpuConfigVarInTransferMod.F90:108` | READ | `1` | Fortran consumer |
| `GpuConfigVarInTransferMod.F90:109` | READ | `1` | Fortran consumer |
| `GpuIOVarInitMod.F90:71` | METADATA | — | allocated/allocate |
| `GpuIOVarInitMod.F90:575` | METADATA | — | undefined_real |
| `NoahmpGpuDriverMod.F90:945` | READ / WRITE | `all allocated k (implicit transfer)` | data directive: whole host payload to device if implemented; not a physics consumer (M0) |
| `NoahmpGpuDriverMod.F90:1035` | METADATA | — | device mapping lifetime; no copyout |
| `NoahmpGpuDriverMod.F90:1121` | METADATA | — | device mapping lifetime; no copyout |
| `NoahmpGpuDriverMod.F90:1255` | METADATA | — | loc |
| `NoahmpGpuDriverMod.F90:1256` | METADATA | — | lbound |
| `NoahmpGpuDriverMod.F90:1257` | METADATA | — | ubound |
| `NoahmpGpuDriverMod.F90:1953` | READ | `1` | Fortran consumer |
| `NoahmpGpuDriverMod.F90:1955` | READ | `1` | Fortran consumer |
| `NoahmpGpuDriverMod.F90:1957` | READ | `1` | Fortran consumer |
| `NoahmpGpuDriverMod.F90:1958` | READ | `1` | Fortran consumer |
| `NoahmpGpuDriverMod.F90:2088` | READ / WRITE | `all allocated k (implicit transfer)` | data directive: whole host payload to device if implemented; not a physics consumer (M0) |
| `NoahmpGpuDriverMod.F90:2215` | METADATA | — | allocated |
| `NoahmpIOVarInitMod.F90:71` | METADATA | — | allocated/allocate |
| `NoahmpIOVarInitMod.F90:578` | METADATA | — | undefined_real |
| `NoahmpIOVarType.F90:92` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpUrbanDriverMainMod.F90:17` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpUrbanDriverMainMod.F90:100` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpUrbanDriverMainMod.F90:442` | READ | `1` | same-named original WRF argument, NOT NoahmpIO storage |
| `NoahmpUrbanDriverMainMod.F90:677` | READ | `whole component/argument` | same-named original WRF argument, NOT NoahmpIO storage |
| `NoahmpUrbanDriverMainMod.F90:713` | READ | `whole component/argument` | same-named original WRF argument, NOT NoahmpIO storage |
| `NoahmpUrbanDriverMainMod.F90:765` | READ | `K` | same-named original WRF argument, NOT NoahmpIO storage |
| `NoahmpUrbanDriverMainMod.F90:766` | READ | `K` | same-named original WRF argument, NOT NoahmpIO storage |
| `NoahmpUrbanDriverMainMod.F90:767` | READ | `K` | same-named original WRF argument, NOT NoahmpIO storage |
| `NoahmpUrbanDriverMainMod.F90:768` | READ | `K` | same-named original WRF argument, NOT NoahmpIO storage |
| `NoahmpUrbanDriverMainMod.F90:773` | READ | `1` | same-named original WRF argument, NOT NoahmpIO storage |
| `NoahmpUrbanDriverMainMod.F90:776` | READ | `1` | same-named original WRF argument, NOT NoahmpIO storage |
| `NoahmpUrbanDriverMainMod.F90:779` | READ | `1` | same-named original WRF argument, NOT NoahmpIO storage |
| `NoahmpUrbanDriverMainMod.F90:782` | READ | `1` | same-named original WRF argument, NOT NoahmpIO storage |
| `NoahmpWRFmainMod.F90:14` | READ | `whole component/argument` | same-named original WRF argument, NOT NoahmpIO storage |
| `NoahmpWRFmainMod.F90:113` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpWRFmainMod.F90:558` | WRITE | — | NoahmpIO assignment; RHS is original WRF input; same-named WRF RHS also READ at k=: |

### T_PHY

| File:line | Classification | k expression(s) for READ | Context |
| --- | --- | --- | --- |
| `ForcingVarInTransferMod.F90:40` | READ | `1` | Fortran consumer |
| `GpuForcingVarInTransferMod.F90:46` | READ | `1` | Fortran consumer |
| `GpuIOVarInitMod.F90:72` | METADATA | — | allocated/allocate |
| `GpuIOVarInitMod.F90:582` | METADATA | — | undefined_real |
| `NoahmpGpuDriverMod.F90:978` | READ / WRITE | `all allocated k (implicit transfer)` | data directive: whole host payload to device if implemented; not a physics consumer (M0) |
| `NoahmpGpuDriverMod.F90:1068` | METADATA | — | device mapping lifetime; no copyout |
| `NoahmpGpuDriverMod.F90:1126` | METADATA | — | device mapping lifetime; no copyout |
| `NoahmpGpuDriverMod.F90:1651` | METADATA | — | loc |
| `NoahmpGpuDriverMod.F90:1652` | METADATA | — | lbound |
| `NoahmpGpuDriverMod.F90:1653` | METADATA | — | ubound |
| `NoahmpGpuDriverMod.F90:2087` | READ / WRITE | `all allocated k (implicit transfer)` | data directive: whole host payload to device if implemented; not a physics consumer (M0) |
| `NoahmpGpuDriverMod.F90:2347` | METADATA | — | allocated |
| `NoahmpIOVarInitMod.F90:72` | METADATA | — | allocated/allocate |
| `NoahmpIOVarInitMod.F90:585` | METADATA | — | undefined_real |
| `NoahmpIOVarType.F90:102` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpWRFmainMod.F90:559` | WRITE | — | NoahmpIO assignment; RHS is original WRF input |

### QV_CURR

| File:line | Classification | k expression(s) for READ | Context |
| --- | --- | --- | --- |
| `ForcingVarInTransferMod.F90:43` | READ | `1`; `1` | Fortran consumer |
| `GpuForcingVarInTransferMod.F90:49` | READ | `1`; `1` | Fortran consumer |
| `GpuIOVarInitMod.F90:73` | METADATA | — | allocated/allocate |
| `GpuIOVarInitMod.F90:583` | METADATA | — | undefined_real |
| `NoahmpGpuDriverMod.F90:968` | READ / WRITE | `all allocated k (implicit transfer)` | data directive: whole host payload to device if implemented; not a physics consumer (M0) |
| `NoahmpGpuDriverMod.F90:1058` | METADATA | — | device mapping lifetime; no copyout |
| `NoahmpGpuDriverMod.F90:1125` | METADATA | — | device mapping lifetime; no copyout |
| `NoahmpGpuDriverMod.F90:1531` | METADATA | — | loc |
| `NoahmpGpuDriverMod.F90:1532` | METADATA | — | lbound |
| `NoahmpGpuDriverMod.F90:1533` | METADATA | — | ubound |
| `NoahmpGpuDriverMod.F90:2087` | READ / WRITE | `all allocated k (implicit transfer)` | data directive: whole host payload to device if implemented; not a physics consumer (M0) |
| `NoahmpGpuDriverMod.F90:2307` | METADATA | — | allocated |
| `NoahmpIOVarInitMod.F90:73` | METADATA | — | allocated/allocate |
| `NoahmpIOVarInitMod.F90:586` | METADATA | — | undefined_real |
| `NoahmpIOVarType.F90:103` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpWRFmainMod.F90:560` | WRITE | — | NoahmpIO assignment; RHS is original WRF input |

### U_PHY

| File:line | Classification | k expression(s) for READ | Context |
| --- | --- | --- | --- |
| `ForcingVarInTransferMod.F90:41` | READ | `1` | Fortran consumer |
| `GpuForcingVarInTransferMod.F90:47` | READ | `1` | Fortran consumer |
| `GpuIOVarInitMod.F90:74` | METADATA | — | allocated/allocate |
| `GpuIOVarInitMod.F90:584` | METADATA | — | undefined_real |
| `NoahmpGpuDriverMod.F90:981` | READ / WRITE | `all allocated k (implicit transfer)` | data directive: whole host payload to device if implemented; not a physics consumer (M0) |
| `NoahmpGpuDriverMod.F90:1071` | METADATA | — | device mapping lifetime; no copyout |
| `NoahmpGpuDriverMod.F90:1127` | METADATA | — | device mapping lifetime; no copyout |
| `NoahmpGpuDriverMod.F90:1693` | METADATA | — | loc |
| `NoahmpGpuDriverMod.F90:1694` | METADATA | — | lbound |
| `NoahmpGpuDriverMod.F90:1695` | METADATA | — | ubound |
| `NoahmpGpuDriverMod.F90:2087` | READ / WRITE | `all allocated k (implicit transfer)` | data directive: whole host payload to device if implemented; not a physics consumer (M0) |
| `NoahmpGpuDriverMod.F90:2361` | METADATA | — | allocated |
| `NoahmpIOVarInitMod.F90:74` | METADATA | — | allocated/allocate |
| `NoahmpIOVarInitMod.F90:587` | METADATA | — | undefined_real |
| `NoahmpIOVarType.F90:104` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpUrbanDriverMainMod.F90:15` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpUrbanDriverMainMod.F90:92` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpUrbanDriverMainMod.F90:432` | READ | `1` | same-named original WRF argument, NOT NoahmpIO storage |
| `NoahmpUrbanDriverMainMod.F90:433` | READ | `1` | same-named original WRF argument, NOT NoahmpIO storage |
| `NoahmpUrbanDriverMainMod.F90:678` | READ | `whole component/argument` | same-named original WRF argument, NOT NoahmpIO storage |
| `NoahmpUrbanDriverMainMod.F90:714` | READ | `whole component/argument` | same-named original WRF argument, NOT NoahmpIO storage |
| `NoahmpUrbanDriverMainMod.F90:767` | READ | `K` | same-named original WRF argument, NOT NoahmpIO storage |
| `NoahmpUrbanDriverMainMod.F90:774` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpUrbanDriverMainMod.F90:777` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpUrbanDriverMainMod.F90:784` | READ | `1` | same-named original WRF argument, NOT NoahmpIO storage |
| `NoahmpUrbanDriverMainMod.F90:785` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpUrbanDriverMainMod.F90:788` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpWRFmainMod.F90:25` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpWRFmainMod.F90:162` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpWRFmainMod.F90:561` | WRITE | — | NoahmpIO assignment; RHS is original WRF input; same-named WRF RHS also READ at k=: |

### V_PHY

| File:line | Classification | k expression(s) for READ | Context |
| --- | --- | --- | --- |
| `ForcingVarInTransferMod.F90:42` | READ | `1` | Fortran consumer |
| `GpuForcingVarInTransferMod.F90:48` | READ | `1` | Fortran consumer |
| `GpuIOVarInitMod.F90:75` | METADATA | — | allocated/allocate |
| `GpuIOVarInitMod.F90:585` | METADATA | — | undefined_real |
| `NoahmpGpuDriverMod.F90:982` | READ / WRITE | `all allocated k (implicit transfer)` | data directive: whole host payload to device if implemented; not a physics consumer (M0) |
| `NoahmpGpuDriverMod.F90:1072` | METADATA | — | device mapping lifetime; no copyout |
| `NoahmpGpuDriverMod.F90:1127` | METADATA | — | device mapping lifetime; no copyout |
| `NoahmpGpuDriverMod.F90:1699` | METADATA | — | loc |
| `NoahmpGpuDriverMod.F90:1700` | METADATA | — | lbound |
| `NoahmpGpuDriverMod.F90:1701` | METADATA | — | ubound |
| `NoahmpGpuDriverMod.F90:2087` | READ / WRITE | `all allocated k (implicit transfer)` | data directive: whole host payload to device if implemented; not a physics consumer (M0) |
| `NoahmpGpuDriverMod.F90:2363` | METADATA | — | allocated |
| `NoahmpIOVarInitMod.F90:75` | METADATA | — | allocated/allocate |
| `NoahmpIOVarInitMod.F90:588` | METADATA | — | undefined_real |
| `NoahmpIOVarType.F90:105` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpUrbanDriverMainMod.F90:15` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpUrbanDriverMainMod.F90:93` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpUrbanDriverMainMod.F90:432` | READ | `1` | same-named original WRF argument, NOT NoahmpIO storage |
| `NoahmpUrbanDriverMainMod.F90:434` | READ | `1` | same-named original WRF argument, NOT NoahmpIO storage |
| `NoahmpUrbanDriverMainMod.F90:678` | READ | `whole component/argument` | same-named original WRF argument, NOT NoahmpIO storage |
| `NoahmpUrbanDriverMainMod.F90:714` | READ | `whole component/argument` | same-named original WRF argument, NOT NoahmpIO storage |
| `NoahmpUrbanDriverMainMod.F90:768` | READ | `K` | same-named original WRF argument, NOT NoahmpIO storage |
| `NoahmpUrbanDriverMainMod.F90:774` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpUrbanDriverMainMod.F90:777` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpUrbanDriverMainMod.F90:785` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpUrbanDriverMainMod.F90:787` | READ | `1` | same-named original WRF argument, NOT NoahmpIO storage |
| `NoahmpUrbanDriverMainMod.F90:788` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpWRFmainMod.F90:25` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpWRFmainMod.F90:163` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpWRFmainMod.F90:562` | WRITE | — | NoahmpIO assignment; RHS is original WRF input; same-named WRF RHS also READ at k=: |

### P8W

| File:line | Classification | k expression(s) for READ | Context |
| --- | --- | --- | --- |
| `ForcingVarInTransferMod.F90:44` | READ | `NoahmpIO%KTS`; `NoahmpIO%KTS+1` | Fortran consumer |
| `ForcingVarInTransferMod.F90:45` | READ | `1` | Fortran consumer |
| `GpuForcingVarInTransferMod.F90:50` | READ | `NoahmpIO%KTS`; `NoahmpIO%KTS+1` | Fortran consumer |
| `GpuForcingVarInTransferMod.F90:51` | READ | `1` | Fortran consumer |
| `GpuIOVarInitMod.F90:76` | METADATA | — | allocated/allocate |
| `GpuIOVarInitMod.F90:590` | METADATA | — | undefined_real |
| `NoahmpGpuDriverMod.F90:960` | READ / WRITE | `all allocated k (implicit transfer)` | data directive: whole host payload to device if implemented; not a physics consumer (M0) |
| `NoahmpGpuDriverMod.F90:1050` | METADATA | — | device mapping lifetime; no copyout |
| `NoahmpGpuDriverMod.F90:1125` | METADATA | — | device mapping lifetime; no copyout |
| `NoahmpGpuDriverMod.F90:1438` | METADATA | — | loc |
| `NoahmpGpuDriverMod.F90:1439` | METADATA | — | lbound |
| `NoahmpGpuDriverMod.F90:1440` | METADATA | — | ubound |
| `NoahmpGpuDriverMod.F90:2088` | READ / WRITE | `all allocated k (implicit transfer)` | data directive: whole host payload to device if implemented; not a physics consumer (M0) |
| `NoahmpGpuDriverMod.F90:2276` | METADATA | — | allocated |
| `NoahmpIOVarInitMod.F90:76` | METADATA | — | allocated/allocate |
| `NoahmpIOVarInitMod.F90:593` | METADATA | — | undefined_real |
| `NoahmpIOVarType.F90:108` | METADATA | — | declaration / dummy argument list (no component data access) |
| `NoahmpWRFmainMod.F90:567` | WRITE | — | NoahmpIO assignment; RHS is original WRF input |

## Generated Fortran snapshot (also enumerated)

| Component | File:line | Classification | k expression(s) for READ | Context |
| --- | --- | --- | --- | --- |
| DZ8W | `ConfigVarInTransferMod.tmp.f90:102` | READ | `1` | Fortran consumer |
| DZ8W | `ConfigVarInTransferMod.tmp.f90:103` | READ | `1` | Fortran consumer |
| T_PHY | `ForcingVarInTransferMod.tmp.f90:40` | READ | `1` | Fortran consumer |
| U_PHY | `ForcingVarInTransferMod.tmp.f90:41` | READ | `1` | Fortran consumer |
| V_PHY | `ForcingVarInTransferMod.tmp.f90:42` | READ | `1` | Fortran consumer |
| QV_CURR | `ForcingVarInTransferMod.tmp.f90:43` | READ | `1`; `1` | Fortran consumer |
| P8W | `ForcingVarInTransferMod.tmp.f90:44` | READ | `NoahmpIO%KTS`; `NoahmpIO%KTS+1` | Fortran consumer |
| P8W | `ForcingVarInTransferMod.tmp.f90:45` | READ | `1` | Fortran consumer |
| DZ8W | `NoahmpIOVarInitMod.tmp.f90:71` | METADATA | — | allocated/allocate |
| T_PHY | `NoahmpIOVarInitMod.tmp.f90:72` | METADATA | — | allocated/allocate |
| QV_CURR | `NoahmpIOVarInitMod.tmp.f90:73` | METADATA | — | allocated/allocate |
| U_PHY | `NoahmpIOVarInitMod.tmp.f90:74` | METADATA | — | allocated/allocate |
| V_PHY | `NoahmpIOVarInitMod.tmp.f90:75` | METADATA | — | allocated/allocate |
| P8W | `NoahmpIOVarInitMod.tmp.f90:76` | METADATA | — | allocated/allocate |
| DZ8W | `NoahmpIOVarInitMod.tmp.f90:571` | METADATA | — | undefined_real |
| T_PHY | `NoahmpIOVarInitMod.tmp.f90:578` | METADATA | — | undefined_real |
| QV_CURR | `NoahmpIOVarInitMod.tmp.f90:579` | METADATA | — | undefined_real |
| U_PHY | `NoahmpIOVarInitMod.tmp.f90:580` | METADATA | — | undefined_real |
| V_PHY | `NoahmpIOVarInitMod.tmp.f90:581` | METADATA | — | undefined_real |
| P8W | `NoahmpIOVarInitMod.tmp.f90:586` | METADATA | — | undefined_real |
| DZ8W | `NoahmpIOVarType.tmp.f90:90` | METADATA | — | declaration / dummy argument list (no component data access) |
| T_PHY | `NoahmpIOVarType.tmp.f90:100` | METADATA | — | declaration / dummy argument list (no component data access) |
| QV_CURR | `NoahmpIOVarType.tmp.f90:101` | METADATA | — | declaration / dummy argument list (no component data access) |
| U_PHY | `NoahmpIOVarType.tmp.f90:102` | METADATA | — | declaration / dummy argument list (no component data access) |
| V_PHY | `NoahmpIOVarType.tmp.f90:103` | METADATA | — | declaration / dummy argument list (no component data access) |
| P8W | `NoahmpIOVarType.tmp.f90:106` | METADATA | — | declaration / dummy argument list (no component data access) |
| U_PHY | `NoahmpUrbanDriverMainMod.tmp.f90:15` | METADATA | — | declaration / dummy argument list (no component data access) |
| V_PHY | `NoahmpUrbanDriverMainMod.tmp.f90:15` | METADATA | — | declaration / dummy argument list (no component data access) |
| DZ8W | `NoahmpUrbanDriverMainMod.tmp.f90:17` | METADATA | — | declaration / dummy argument list (no component data access) |
| U_PHY | `NoahmpUrbanDriverMainMod.tmp.f90:92` | METADATA | — | declaration / dummy argument list (no component data access) |
| V_PHY | `NoahmpUrbanDriverMainMod.tmp.f90:93` | METADATA | — | declaration / dummy argument list (no component data access) |
| DZ8W | `NoahmpUrbanDriverMainMod.tmp.f90:100` | METADATA | — | declaration / dummy argument list (no component data access) |
| U_PHY | `NoahmpUrbanDriverMainMod.tmp.f90:432` | READ | `1` | same-named original WRF argument, NOT NoahmpIO storage |
| V_PHY | `NoahmpUrbanDriverMainMod.tmp.f90:432` | READ | `1` | same-named original WRF argument, NOT NoahmpIO storage |
| U_PHY | `NoahmpUrbanDriverMainMod.tmp.f90:433` | READ | `1` | same-named original WRF argument, NOT NoahmpIO storage |
| V_PHY | `NoahmpUrbanDriverMainMod.tmp.f90:434` | READ | `1` | same-named original WRF argument, NOT NoahmpIO storage |
| DZ8W | `NoahmpUrbanDriverMainMod.tmp.f90:442` | READ | `1` | same-named original WRF argument, NOT NoahmpIO storage |
| DZ8W | `NoahmpUrbanDriverMainMod.tmp.f90:677` | READ | `whole component/argument` | same-named original WRF argument, NOT NoahmpIO storage |
| U_PHY | `NoahmpUrbanDriverMainMod.tmp.f90:678` | READ | `whole component/argument` | same-named original WRF argument, NOT NoahmpIO storage |
| V_PHY | `NoahmpUrbanDriverMainMod.tmp.f90:678` | READ | `whole component/argument` | same-named original WRF argument, NOT NoahmpIO storage |
| DZ8W | `NoahmpUrbanDriverMainMod.tmp.f90:713` | READ | `whole component/argument` | same-named original WRF argument, NOT NoahmpIO storage |
| U_PHY | `NoahmpUrbanDriverMainMod.tmp.f90:714` | READ | `whole component/argument` | same-named original WRF argument, NOT NoahmpIO storage |
| V_PHY | `NoahmpUrbanDriverMainMod.tmp.f90:714` | READ | `whole component/argument` | same-named original WRF argument, NOT NoahmpIO storage |
| DZ8W | `NoahmpUrbanDriverMainMod.tmp.f90:765` | READ | `K` | same-named original WRF argument, NOT NoahmpIO storage |
| DZ8W | `NoahmpUrbanDriverMainMod.tmp.f90:766` | READ | `K` | same-named original WRF argument, NOT NoahmpIO storage |
| DZ8W | `NoahmpUrbanDriverMainMod.tmp.f90:767` | READ | `K` | same-named original WRF argument, NOT NoahmpIO storage |
| U_PHY | `NoahmpUrbanDriverMainMod.tmp.f90:767` | READ | `K` | same-named original WRF argument, NOT NoahmpIO storage |
| DZ8W | `NoahmpUrbanDriverMainMod.tmp.f90:768` | READ | `K` | same-named original WRF argument, NOT NoahmpIO storage |
| V_PHY | `NoahmpUrbanDriverMainMod.tmp.f90:768` | READ | `K` | same-named original WRF argument, NOT NoahmpIO storage |
| DZ8W | `NoahmpUrbanDriverMainMod.tmp.f90:773` | READ | `1` | same-named original WRF argument, NOT NoahmpIO storage |
| U_PHY | `NoahmpUrbanDriverMainMod.tmp.f90:774` | METADATA | — | declaration / dummy argument list (no component data access) |
| V_PHY | `NoahmpUrbanDriverMainMod.tmp.f90:774` | METADATA | — | declaration / dummy argument list (no component data access) |
| DZ8W | `NoahmpUrbanDriverMainMod.tmp.f90:776` | READ | `1` | same-named original WRF argument, NOT NoahmpIO storage |
| U_PHY | `NoahmpUrbanDriverMainMod.tmp.f90:777` | METADATA | — | declaration / dummy argument list (no component data access) |
| V_PHY | `NoahmpUrbanDriverMainMod.tmp.f90:777` | METADATA | — | declaration / dummy argument list (no component data access) |
| DZ8W | `NoahmpUrbanDriverMainMod.tmp.f90:779` | READ | `1` | same-named original WRF argument, NOT NoahmpIO storage |
| DZ8W | `NoahmpUrbanDriverMainMod.tmp.f90:782` | READ | `1` | same-named original WRF argument, NOT NoahmpIO storage |
| U_PHY | `NoahmpUrbanDriverMainMod.tmp.f90:784` | READ | `1` | same-named original WRF argument, NOT NoahmpIO storage |
| U_PHY | `NoahmpUrbanDriverMainMod.tmp.f90:785` | METADATA | — | declaration / dummy argument list (no component data access) |
| V_PHY | `NoahmpUrbanDriverMainMod.tmp.f90:785` | METADATA | — | declaration / dummy argument list (no component data access) |
| V_PHY | `NoahmpUrbanDriverMainMod.tmp.f90:787` | READ | `1` | same-named original WRF argument, NOT NoahmpIO storage |
| U_PHY | `NoahmpUrbanDriverMainMod.tmp.f90:788` | METADATA | — | declaration / dummy argument list (no component data access) |
| V_PHY | `NoahmpUrbanDriverMainMod.tmp.f90:788` | METADATA | — | declaration / dummy argument list (no component data access) |
| DZ8W | `NoahmpWRFmainMod.tmp.f90:14` | READ | `whole component/argument` | same-named original WRF argument, NOT NoahmpIO storage |
| U_PHY | `NoahmpWRFmainMod.tmp.f90:25` | METADATA | — | declaration / dummy argument list (no component data access) |
| V_PHY | `NoahmpWRFmainMod.tmp.f90:25` | METADATA | — | declaration / dummy argument list (no component data access) |
| DZ8W | `NoahmpWRFmainMod.tmp.f90:108` | METADATA | — | declaration / dummy argument list (no component data access) |
| U_PHY | `NoahmpWRFmainMod.tmp.f90:157` | METADATA | — | declaration / dummy argument list (no component data access) |
| V_PHY | `NoahmpWRFmainMod.tmp.f90:158` | METADATA | — | declaration / dummy argument list (no component data access) |
| DZ8W | `NoahmpWRFmainMod.tmp.f90:544` | WRITE | — | NoahmpIO assignment; RHS is original WRF input; same-named WRF RHS also READ at k=: |
| T_PHY | `NoahmpWRFmainMod.tmp.f90:545` | WRITE | — | NoahmpIO assignment; RHS is original WRF input |
| QV_CURR | `NoahmpWRFmainMod.tmp.f90:546` | WRITE | — | NoahmpIO assignment; RHS is original WRF input |
| U_PHY | `NoahmpWRFmainMod.tmp.f90:547` | WRITE | — | NoahmpIO assignment; RHS is original WRF input; same-named WRF RHS also READ at k=: |
| V_PHY | `NoahmpWRFmainMod.tmp.f90:548` | WRITE | — | NoahmpIO assignment; RHS is original WRF input; same-named WRF RHS also READ at k=: |
| P8W | `NoahmpWRFmainMod.tmp.f90:553` | WRITE | — | NoahmpIO assignment; RHS is original WRF input |
