# Gated arms H and G

**These two independently built binaries are the GATED ARMS. Their three
radiation sources are hash-pinned to `r0/target_pin.json`. The instrumented
probe binary from `../probe/` is NOT either gated arm and must never be
substituted for one.**

| Arm | Commit | Source selection |
| --- | --- | --- |
| H | `3cad70d595d02808d8b9ac66bf7d5a396dbf28d2` | Frozen base, without ABC23 |
| G | `a7e95a5eabeca9cad830cbcd8eacb6bcde527c5b` | H plus the ABC23 residency patch |

From the packet directory, submit two separate build jobs:

```bash
cd /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge
qsub -v ARM=H arms/build_arm.pbs
qsub -v ARM=G arms/build_arm.pbs
```

`ARM` is required and must be exactly `H` or `G`. Each submission creates its
own fresh `rrtmg-arm-build.<arm>.<job>.*` directory under
`/glade/derecho/scratch/fzhao/tmp`, with an independent source copy, manifest,
compiler logs, `wrf.exe` and `ideal.exe`. Retain each job's PBS output together
with its evidence directory. No jobs are submitted by the tree builder or its
verification modes.

`make_arm_tree.py` uses the probe's exact `rsync -a` excludes: `/diagnostics/`,
`.git`, `*.o`, `*.mod`, `*.a` and `*.exe`. Excluding the transfer-root
`diagnostics/` avoids copying 572 GB of diagnostics from the 573 GB repository;
the source tree proper is 1.3 GB. Copying the working tree preserves the staged
Noah-MP GPU port, which is inside a submodule and is omitted by a parent-repo
`git archive`. The script requires exactly 160 `Gpu*.F90` paths in
`phys/noahmp` in the input and, for a real copy, in the destination.

It replaces only these three files, using the chosen commit's raw `git show`
bytes without decoding or instrumentation:

- `phys/module_ra_rrtmg_lw.F`
- `phys/module_ra_rrtmg_sw.F`
- `phys/module_radiation_driver.F`

Each written hash must equal the chosen arm's pin and differ from the opposite
arm's pin for that same file. All other regular files are hashed before and
after replacement; their metadata, directory modes and symlink targets are
also compared. The script aborts if anything outside the three targets changes.
Existing destinations and manifests are refused; nothing is deleted.
`<tree>/../arm_tree_manifest.json` records the arm, full commit, destination,
GPU count, three post-write hashes, pin identity, rsync command and audit result.

The PBS job retains the probe's modules, V100 target, exports, serial compiler
recorder, Registry regeneration, configure rewrite and `./compile -j 1 em_les`.
Both `-w` occurrences must be removed, with the `removed != 2` assertion intact.
The recorder is resolved from the **original repository** through `sys.argv[4]`;
the copy has no `diagnostics/` directory. After compilation, all three source
hashes are checked again before the binary paths and hashes are printed.

| Output line | Meaning |
| --- | --- |
| `ARM_NAME=H` or `ARM_NAME=G` | Which arm this job prepared and built; also printed by preparation |
| `ARM_BUILD_EVIDENCE=...` | Retained run directory containing `tree/`, the manifest, `prepare.log` and `logs/` |
| `ARM_BUILD_NODE=...` | Host running the build |
| `ARM_COMMIT=...` | Full commit supplying the three radiation sources |
| `ARM_SOURCE_SHA256 <path>=...` | Verified source digest; one line per radiation source |
| `ARM_OPPOSITE_HASHES_DIFFER=YES` | All three hashes differ individually from the opposite arm's pins |
| `ARM_GPU_F90_COUNT=160` | Count in the copied Noah-MP tree, or input tree for a dry run |
| `ARM_TREE_MANIFEST=...` | Manifest next to the destination tree |
| `ARM_NVFORTRAN_W_COUNT=...` | Number of radiation-source `NVFORTRAN-W` lines retained in `logs/nvfortran_w.txt` |
| `ARM_WRF_EXE=...` | Verified independent `tree/main/wrf.exe` |
| `ARM_IDEAL_EXE=...` | Verified independent `tree/main/ideal.exe` |
| `ARM_WRF_SHA256=...` | SHA-256 of the advertised WRF binary |
| `ARM_IDEAL_SHA256=...` | SHA-256 of the advertised ideal binary |
| `ARM_BUILD_FAILED=...` / `ARM_TREE_FAILED: ...` | Failure reason; inspect the indicated evidence |

The warning scan preserves lines containing `NVFORTRAN-W` and one of the three
source filenames, including compiler-generated `.f90` spelling. It runs even
when compilation returns nonzero and creates an empty file when there are no
matches. A nonzero warning count does **not** fail the build script: R3 decides
whether the recorded warnings pass its gate. A successful build alone does not
complete R3's warning or object-comparison checks.

Lightweight verification, without rsync, compilation or submission:

```bash
python3 -c "import ast;ast.parse(open('arms/make_arm_tree.py').read());print('SYNTAX OK')"
bash -n arms/build_arm.pbs && echo "PBS SYNTAX OK"
python3 arms/make_arm_tree.py --selftest
python3 arms/make_arm_tree.py --arm H --tree "$PWD/arms/dryrunH/tree" --dry-run
python3 arms/make_arm_tree.py --arm G --tree "$PWD/arms/dryrunG/tree" --dry-run
```

Selftest retains an `arms/selftest.*` directory containing small fixtures for
both arms. Each starts with the opposite arm's bytes, exercises all three
replacements and tests rejection of wrong hashes, identical opposite-arm pins
and changes to another file. The intentional tampered sentinel is retained.
Dry runs read commit bytes and check the input GPU count, then write manifests
marked `dry_run: true`; their source hashes are predictions, and their copied-tree
audit is explicitly unverified because no tree was copied. `DRY_RUN` and
`RSYNC_NOT_RUN` identify that rehearsal. Choose fresh dry-run parent directories
for repetitions, since existing manifests are never overwritten.
