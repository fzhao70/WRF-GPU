PASS

# Applied fixture-patch rebuild and runtime proof

Date: 2026-09-05

The two already-applied live source changes were copied into an isolated clone of the accepted
Path A CPU tree, incrementally compiled with `-j 1` on a compute node, and exercised by all six
`fix4_*` fixtures. No clean was run. The protected
`diagnostics/pathA_20260822/build_cpu` tree retained its original source, archive, executable
hashes, and mtimes.

## Source and executable provenance

The live source hashes were checked before any copy or write and matched the required post-patch
values:

```text
7cba6aeaea4d5bc7edbef46be01a20b9ee0c09f9ddeeee59aa68d29b23508f69  dyn_em/module_initialize_ideal.F
d3fbc4d2be56917bb1a1813e7a87cd6a38be33c01f04f1fb26b17738407e167a  share/output_wrf.F
```

`diagnostics/pathA_20260822/build_cpu` was copied with `cp -a` to
`diagnostics/noahmp_port/build_fixture_cpu`. Different inode numbers confirmed an independent
copy. Before installing the live files, the copied files and executables were:

```text
71bbf5e5c7caf12bce29c5b18acfb1d239a974cd39138587455c6f6dd455cb31  dyn_em/module_initialize_ideal.F
154ed382b62b7cb8fdcf96b7edfafea9229ef8736e6324e68641f7488bc9dc14  share/output_wrf.F
269be02b83d9be06a8b03867239038213eef429df6df2001e053bd4c17c1833b  main/ideal.exe
210d1b8e3e5a343af9fbf0b786a101b3659e2b8ac83d52f489ccff5577ab0910  main/wrf.exe
```

After installing only the two live files into that copy, their hashes were:

```text
7cba6aeaea4d5bc7edbef46be01a20b9ee0c09f9ddeeee59aa68d29b23508f69  dyn_em/module_initialize_ideal.F
d3fbc4d2be56917bb1a1813e7a87cd6a38be33c01f04f1fb26b17738407e167a  share/output_wrf.F
bd7975fb28a8d962464b4017511746709b31eb8e30e540d16fd9dd21b9ce72bd  configure.wrf
```

The existing `configure.wrf` was not replaced. The new executable hashes are:

```text
c7888b37f19d362acab06e3735813e5dfe841cecb08b72ecdc82e136a0696930  main/ideal.exe
ff7d5a497537c59d5cbc77a3ce6473bc882f038e89bf541822a73028bdf257e7  main/wrf.exe
```

Both are ELF CPU executables and `wrf.exe` has no `.nv_fatbin` section. Their literal mtime
comparison is:

| File | Pre-build mtime | Pre-build epoch | Post-build mtime | Post-build epoch | Hash changed | Newer |
|---|---|---:|---|---:|---|---|
| `main/ideal.exe` | `2026-08-27 23:30:19 -0600` | 1787895019 | `2026-09-05 10:33:39 -0600` | 1788626019 | yes | yes |
| `main/wrf.exe` | `2026-08-27 23:29:58 -0600` | 1787894998 | `2026-09-05 10:33:21 -0600` | 1788626001 | yes | yes |

The protected Path A files were rechecked after the build and remained:

```text
71bbf5e5c7caf12bce29c5b18acfb1d239a974cd39138587455c6f6dd455cb31  dyn_em/module_initialize_ideal.F
154ed382b62b7cb8fdcf96b7edfafea9229ef8736e6324e68641f7488bc9dc14  share/output_wrf.F
269be02b83d9be06a8b03867239038213eef429df6df2001e053bd4c17c1833b  main/ideal.exe
210d1b8e3e5a343af9fbf0b786a101b3659e2b8ac83d52f489ccff5577ab0910  main/wrf.exe
91e697a9d1a7e2d715f4b979aef8b877a747a7396cf4f7f0e037ebaf5a544395  main/libwrflib.a
```

## Incremental build and archive proof

PBS job `5830801.casper-pbs` ran on `crhtc68` with one CPU. Its environment was
`ncarenv/25.10 nvhpc/25.9 openmpi/5.0.8 netcdf/4.9.3`, `NETCDF_classic=1`, unlimited stack,
and `./compile -j 1 em_les`. The compile command returned 0, both executable link steps reported
success, there was no NVVM failure, and the sole ignored make error was the calibrated offline
submodule check at `Makefile:454`.

This was an incremental build with no clean. The make dependency closure issued eight object
compile commands: `output_wrf.o`, `mediation_integrate.o`, `module_madwrf.o`,
`module_cumulus_driver.o`, `module_first_rk_step_part1.o`, `solve_em.o`,
`module_initialize_ideal.o`, and `ideal_em.o`. Only the two requested source files were installed
or edited in the build copy.

The complete ordered `ar t main/libwrflib.a` output was recorded before and after. Literal audit:

| Archive property | Before | After | Comparison |
|---|---:|---:|---|
| Ordered member occurrences | 584 | 584 | byte-identical, `cmp` exit 0 |
| Unique member names | 583 | 583 | identical under `LC_ALL=C`, `cmp` exit 0 |
| `share/`-derived occurrences | 49 | 49 | byte-identical, `cmp` exit 0 |
| Unique `share/`-derived names | 48 | 48 | identical |
| Ordered manifest SHA-256 | `bc61d61b18390abb28ce1f5e17ae6b6dfacb6c520e572ed8f1ac11a6465a84ff` | `bc61d61b18390abb28ce1f5e17ae6b6dfacb6c520e572ed8f1ac11a6465a84ff` | equal |
| C-locale member-set SHA-256 | `1d89403387491868b6f15fabcb1d542051693b2f8e9a88489d4093fc2e2aaac5` | `1d89403387491868b6f15fabcb1d542051693b2f8e9a88489d4093fc2e2aaac5` | equal |
| `share/` manifest SHA-256 | `b7bb6a72625f7b65bb1771e4bd585db4ee20efe7fe22b271621b7828d2285aa0` | `b7bb6a72625f7b65bb1771e4bd585db4ee20efe7fe22b271621b7828d2285aa0` | equal |
| Archive file SHA-256 | `91e697a9d1a7e2d715f4b979aef8b877a747a7396cf4f7f0e037ebaf5a544395` | `7ba5c7d8258e88a70029f3d500a623eee94df61011887782cffbba9db51839f8` | changed as expected |
| Archive size, bytes | 213238328 | 213238416 | changed as expected |
| Archive mtime epoch | 1787895019 | 1788626018 | newer |

The 49/48 distinction is intentional: `share/Makefile` supplies `track_driver.o` twice. The
rebuilt local `share/output_wrf.o` and the member read back with
`ar p main/libwrflib.a output_wrf.o` both have SHA-256
`3c4a5bfe21d4048d3e379398da175af31c2e74d59edbe0edd0fa551356ed6e8c`.

Full manifests are in `rebuild_evidence/archive_members.before.txt` and
`rebuild_evidence/archive_members.after.txt`; the `share/` slices are in
`rebuild_evidence/archive_share_members.before.txt` and
`rebuild_evidence/archive_share_members.after.txt`.

The PBS audit wrapper itself exited 1 after the successful build. It first recorded the stronger
`ARCHIVE_ORDERED_MANIFEST_EQUAL=yes`, then compared two `sort -u` files made under different
login/compute locale collations and emitted a false `ARCHIVE_MEMBER_SET_EQUAL=no`. Both files had
583 lines. No second build was attempted. Re-sorting both raw, byte-identical manifests with
explicit `LC_ALL=C` produced the identical set hashes and `cmp` result above. Thus this wrapper
exit was an audit-script locale defect, not archive member loss or a compile failure.

## Runtime measurements

PBS job `5830810.casper-pbs` ran all fixtures sequentially on `crhtc66`, using direct singleton
MPI launch (one rank) and `OMP_NUM_THREADS=1`; it exited 0. For every fixture, the new executables
were copied into a fresh scratch directory, `ideal.exe` ran first, and `wrf.exe` then ran the
namelist's 20-second interval. Both executables returned 0 in every run.

The measured record is the final Time record in the lexically last `wrfout_d01_*`. Every output
has a 99x99 mass grid and two Time records. Classification is exactly: count
`SEAICE >= 0.5` first; among remaining cells count `XLAND - 1.5 >= 0` as open water; count the
remainder as land.

| Fixture | Selector | Pre-patch runtime land / water / ice | Post-patch runtime land / water / ice | Required | Result |
|---|---:|---:|---:|---:|---|
| `fix4_fallback` | 1 | 9801 / 0 / 0 | 9801 / 0 / 0 | 9801 / 0 / 0 | PASS |
| `fix4_land` | 1 | 9801 / 0 / 0 | 9801 / 0 / 0 | 9801 / 0 / 0 | PASS |
| `fix4_mix` | 7 | 9801 / 0 / 0 | 3267 / 3267 / 3267 | 3267 / 3267 / 3267 | PASS |
| `fix4_seaice` | 6 | 9801 / 0 / 0 | 0 / 0 / 9801 | 0 / 0 / 9801 | PASS |
| `fix4_snow` | 4 | 9801 / 0 / 0 | 9801 / 0 / 0 | 9801 / 0 / 0 | PASS |
| `fix4_water` | 2 | 0 / 9801 / 0 | 0 / 9801 / 0 | 0 / 9801 / 0 | PASS |

The additivity regression check passes: `fix4_land` and `fix4_water` are unchanged from their
pre-patch runtime counts. Selectors 1 and 2 therefore show no mask regression.

Global metadata and completion results are:

| Fixture | Pre-patch `ISICE` | Post-patch `ISICE` in `wrfinput_d01` | `ideal.exe` rc | `wrf.exe` rc | `SUCCESS COMPLETE WRF` count |
|---|---:|---:|---:|---:|---:|
| `fix4_fallback` | 0 | 24 | 0 | 0 | 1 |
| `fix4_land` | 0 | 24 | 0 | 0 | 1 |
| `fix4_mix` | 0 | 24 | 0 | 0 | 1 |
| `fix4_seaice` | 0 | 24 | 0 | 0 | 1 |
| `fix4_snow` | 0 | 24 | 0 | 0 | 1 |
| `fix4_water` | 0 | 24 | 0 | 0 | 1 |

Scratch directories retained for inspection:

```text
fix4_fallback /glade/derecho/scratch/fzhao/tmp/noahmp_fix4_fallback_rebuilt.qULQwt
fix4_land     /glade/derecho/scratch/fzhao/tmp/noahmp_fix4_land_rebuilt.ZI50Un
fix4_mix      /glade/derecho/scratch/fzhao/tmp/noahmp_fix4_mix_rebuilt.hBm1So
fix4_seaice   /glade/derecho/scratch/fzhao/tmp/noahmp_fix4_seaice_rebuilt.XTHWZ0
fix4_snow     /glade/derecho/scratch/fzhao/tmp/noahmp_fix4_snow_rebuilt.QWKEFD
fix4_water    /glade/derecho/scratch/fzhao/tmp/noahmp_fix4_water_rebuilt.doLblt
```

## `verify_masks.py` runtime result

`verify_masks.py` now has an explicit `--runtime-map` mode that reads runtime NetCDF data with
the existing `ncdump` executable; it does not use `--source` or infer counts from selector
arithmetic. Command:

```text
python fixtures/verify_masks.py --runtime-map fixtures/rebuild_evidence/runtime_directories.txt
```

Literal output and exit code:

```text
METHOD=RUNTIME-MEASURED
RUNTIME_MAP=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/fixtures/rebuild_evidence/runtime_directories.txt
RECORD=final record of lexically last wrfout_d01_*
CLASSIFICATION=SEAICE>=0.5; then non-ice XLAND-1.5>=0; then land
fixture       selector  mass_grid  records  total  land  open_water  sea_ice  ISICE  success  XLAND_values  SEAICE_values
fix4_fallback        1   99x99         2   9801  9801           0        0     24      yes  [1.0]         [0.0]
fix4_land            1   99x99         2   9801  9801           0        0     24      yes  [1.0]         [0.0]
fix4_mix             7   99x99         2   9801  3267        3267     3267     24      yes  [1.0, 2.0]    [0.0, 1.0]
fix4_seaice          6   99x99         2   9801     0           0     9801     24      yes  [1.0]         [1.0]
fix4_snow            4   99x99         2   9801  9801           0        0     24      yes  [1.0]         [0.0]
fix4_water           2   99x99         2   9801     0        9801        0     24      yes  [2.0]         [0.0]
RESULT=PASS: runtime masks, ISICE attributes, and WRF completion markers match
exit code: 0
```

## Unverified items

Nothing required by this rebuild-and-runtime acceptance task remains unverified. This CPU fixture
exercise does not claim to verify future GPU packed-list dispatch, which was outside this task's
acceptance criteria.
