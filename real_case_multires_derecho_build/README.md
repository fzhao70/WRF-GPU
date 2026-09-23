# Phase 17: the shared A100 build for every multi-resolution arm

One executable serves all nine arms. `e_we`, `e_sn` and `dx` are run-time namelist values, so a
single `wrf.exe` runs 5 km, 2.5 km and 1 km at 1, 2 and 4 GPUs. **If the arms ever run different
executables, neither the scaling comparison nor the resolution comparison means anything**, so
the hash travels with the binary and every run script verifies it before launching.

## What the source tree is

`build/WRFV4.8.0` is produced by `refresh_sources.sh`. It starts as a byte copy of the phase-13
private tree (`real_case_5km_derecho_4a100/build/WRFV4.8.0`, frozen at commit `0f8242fcc`, known
to build and run on A100) and then replaces every `.F`/`.F90` file that differs between
`0f8242fcc` and the repository HEAD with `git show HEAD:<path>`. That is 14 files — the phase-14,
phase-15 and phase-16 ports plus the RRTMG SW/LW column work. The script then asserts that every
tracked model source in `dyn_em/`, `phys/`, `share/`, `frame/`, `main/` and
`external/RSL_LITE/` is byte-identical to HEAD, and writes the whole thing to
`provenance/SOURCE_REFRESH.txt`. `build_a100.pbs` refuses to compile without that manifest.

Deliberately **not** refreshed: `Makefile`, `arch/configure.defaults` and `configure.wrf` (build
configuration — the frozen `provenance/configure.wrf.a100_derecho` is copied over `configure.wrf`
by the build job anyway), and `run/*.TBL`, `run/namelist.input`, `test/`, `var/test/` (run-time
data and fixtures, not compiled).

Inherited property, stated rather than fixed: `external/fftpack/fftpack5/*.f90` (87 files) are
tracked in the repository but absent from the phase-13 private tree, which nonetheless built and
ran. They are not restored, because restoring source the verified build did not contain would
change the build rather than reproduce it.

## Order of operations

```bash
cd /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_multires_derecho_build
bash refresh_sources.sh      # ~1.5 GB copy, then 14 file replacements and the HEAD assertion
qsub build_a100.pbs          # compiles on a CPU node, verifies, and runs stage_bins.sh
```

`build_a100.pbs` keeps every check the phase-13 build job had, and they are there because each
one has caught a broken "successful" build before: NVVM failures the makefile swallows, a missing
`phys/` half of `libwrflib.a`, a `cc70` fatbin in an A100 build, an unresolved shared library.
See README.GPU.md §3a.

`stage_bins.sh` copies the binary into all nine arms, **including the three 5 km ones**. That is
deliberate: re-running 5 km on this binary is what makes 5 km → 2.5 km → 1 km a comparison of
resolution rather than of build. The published phase-13 5 km numbers (1.00787 s/step on 4×A100,
job 7499011) were taken on the OLD binary, sha256 `9c35494e…` at commit `0f8242fcc`, before
phases 14, 15 and 16 — **they are not comparable to anything produced here** and the ordinary
step alone has since fallen 64.98% at 250×250×60.

## What this has not established

Nothing here has been built or run. The tree, the scripts and the checks exist; no job has been
submitted.
