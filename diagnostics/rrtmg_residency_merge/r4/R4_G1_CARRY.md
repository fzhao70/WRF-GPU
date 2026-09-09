# R4 / G1 — carried by hash

Written 2026-09-07. **G1 was CARRIED BY HASH and NOT re-executed in this phase.**
The numerical-oracle evidence is inherited from the original ABC23 campaign.
The checks performed for this record are source SHA-256 comparisons, read-only
Git provenance queries, and positive/negative tests of the hash verifier.

## 1. The equality licensing the carry

The [phase plan, R4 and R8](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/PHASE_RRTMG_RESIDENCY_MERGE_PLAN.md)
licenses G1 carry when the patched tree's three radiation sources have exactly the
ABC23 identities recorded in the readiness assessment. These four sources of
SHA-256 values were read and compared mechanically on 2026-09-07:

1. Live files under `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/`.
2. [r0/target_pin.json](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r0/target_pin.json),
   JSON path `arms.G.abc23_sources["<file>"]`.
3. [Original readiness assessment](/glade/derecho/scratch/fzhao/WRF-GPU/rrtmg_residency/work/abc23_merge_review_20260907/assessment.json),
   JSON path `source_files["<file>"]["ABC23"]`.
4. The same assessment, independent isolated-patch result field
   `isolated_patch_result_sha256["<file>"]`.

Assessment absolute path:

    /glade/derecho/scratch/fzhao/WRF-GPU/rrtmg_residency/work/abc23_merge_review_20260907/assessment.json

SHA-256 of that assessment file itself, computed for this record:

    4b448bbee5dee57c279f14090eb431d5c301f942a88e60cb2956b923676798f1

| source file | live worktree SHA-256 | target_pin.json arm-G SHA-256 | assessment.json source_files[*].ABC23 SHA-256 | assessment.json isolated_patch_result_sha256 |
|---|---|---|---|---|
| `phys/module_ra_rrtmg_lw.F` | `b95fba0406425938ce985e68a17a01ccc82faec76a3271a54c1d8b689e19d8c6` | `b95fba0406425938ce985e68a17a01ccc82faec76a3271a54c1d8b689e19d8c6` | `b95fba0406425938ce985e68a17a01ccc82faec76a3271a54c1d8b689e19d8c6` | `b95fba0406425938ce985e68a17a01ccc82faec76a3271a54c1d8b689e19d8c6` |
| `phys/module_ra_rrtmg_sw.F` | `4281d3206047e840626db7445d196133fe648bc12d60b4d59cd64017b238338f` | `4281d3206047e840626db7445d196133fe648bc12d60b4d59cd64017b238338f` | `4281d3206047e840626db7445d196133fe648bc12d60b4d59cd64017b238338f` | `4281d3206047e840626db7445d196133fe648bc12d60b4d59cd64017b238338f` |
| `phys/module_radiation_driver.F` | `abfcd5db97d97fe21400fff2751878f92ff490c7b57a0d3b1aaaaae8b244ed7a` | `abfcd5db97d97fe21400fff2751878f92ff490c7b57a0d3b1aaaaae8b244ed7a` | `abfcd5db97d97fe21400fff2751878f92ff490c7b57a0d3b1aaaaae8b244ed7a` | `abfcd5db97d97fe21400fff2751878f92ff490c7b57a0d3b1aaaaae8b244ed7a` |

**All four values agree for each of the three files.** The earlier assessment
records `isolated_patch_reproduces_ABC23: true`: its earlier isolated application
of the patch reproduced these exact three sources. That patch application was
not repeated here; this session rechecked its recorded result hashes.

For contrast, the pre-ABC23 values also agree between the two artifacts and are
different from arm G in every row:

| source file | target_pin.json arms.H.abc23_sources | assessment.json source_files[*].P | H differs from G |
|---|---|---|---|
| `phys/module_ra_rrtmg_lw.F` | `3be41414e85f6dc560a1355170d0985852c3a603f708e2179da4de763b050f24` | `3be41414e85f6dc560a1355170d0985852c3a603f708e2179da4de763b050f24` | yes |
| `phys/module_ra_rrtmg_sw.F` | `dbd73e7adeed5fd392fe3cc0ae4c75ad0f17a3a95cfedac8b81fa3f2ce49a7e1` | `dbd73e7adeed5fd392fe3cc0ae4c75ad0f17a3a95cfedac8b81fa3f2ce49a7e1` | yes |
| `phys/module_radiation_driver.F` | `d60003d0213f0eb69647284f85edf24bdad396acc7c74269affbd3203aefd518` | `d60003d0213f0eb69647284f85edf24bdad396acc7c74269affbd3203aefd518` | yes |

The verifier checks H = assessment P and H != G as well as the four-way
post-ABC23 equality. A tree still containing the H sources cannot pass.

## 2. Git provenance re-derived here

Repository: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0`, branch
`phase9-rrtmg-residency`. The commits resolved by `git rev-parse` were:

    ABC23 commit  a7e95a5eabeca9cad830cbcd8eacb6bcde527c5b
    HEAD          4f4b4b1ea53f0d27f3d38c98cf4d56343f40ba7c

For each source below, the Git blob IDs are identical at **a7e95a5, HEAD, and
the worktree**. Commit blob IDs were obtained with
`git -C <repository> rev-parse a7e95a5:<file> HEAD:<file>`.
Worktree blob IDs were computed with
`git -C <repository> hash-object --no-filters <file>`, without `-w`; no Git
object or index was written.

| source file | a7e95a5 blob ID | HEAD blob ID | worktree blob ID |
|---|---|---|---|
| `phys/module_ra_rrtmg_lw.F` | `51c77f50c1a3440c31835fca53d0045baf796597` | `51c77f50c1a3440c31835fca53d0045baf796597` | `51c77f50c1a3440c31835fca53d0045baf796597` |
| `phys/module_ra_rrtmg_sw.F` | `2885430af780270ae3b1e96c7e443239dc1aaf7f` | `2885430af780270ae3b1e96c7e443239dc1aaf7f` | `2885430af780270ae3b1e96c7e443239dc1aaf7f` |
| `phys/module_radiation_driver.F` | `6d48ae12551250e78a1ec2fc0bf9b98a24cf00e3` | `6d48ae12551250e78a1ec2fc0bf9b98a24cf00e3` | `6d48ae12551250e78a1ec2fc0bf9b98a24cf00e3` |

The read-only query
`git -C <repository> log --format='%H %s' a7e95a5..HEAD -- phys/module_ra_rrtmg_lw.F phys/module_ra_rrtmg_sw.F phys/module_radiation_driver.F`
returned no entries. No intervening commit changed these files, and their current
worktree bytes match the ABC23 commit.

## 3. Prior numerical evidence being carried

The **earlier** [ABC23 readiness review, Measured evidence](/glade/derecho/scratch/fzhao/WRF-GPU/rrtmg_residency/ABC23_CHANGES_AND_MERGE_READINESS.md)
reports that **A's copy oracle and the ozone helpers passed normal and no-FMA
direct comparisons and rejected their deliberate mutants**. Its Source identities
table names the post-hashes reproduced above. The earlier
[residency results](/glade/derecho/scratch/fzhao/WRF-GPU/rrtmg_residency/RRTMG_RESIDENCY_RESULTS.md:76)
identify the retained oracle logs and report three rejected mutants for each oracle.

Those earlier logs were read directly for this record; their tests were not
executed again:

| earlier retained evidence | successful direct comparisons | deliberate mutants rejected |
|---|---|---|
| [LW copy oracle, job 5834955](/glade/derecho/scratch/fzhao/WRF-GPU/rrtmg_residency/work/resume_20260906/lw_copy_oracle/5834955.casper-pbs.OU) | `normal rc=0`, `strict rc=0`; `COPY_DIFF_COUNT: 0` and `LW_COPY_ORACLE: PASS` in both | `offset rc=1` (918 differing), `heating rc=1` (32), `clean rc=1` (112) |
| [Ozone oracle, job 5834970](/glade/derecho/scratch/fzhao/WRF-GPU/rrtmg_residency/work/resume_20260906/ozone_oracle/5834970.casper-pbs.OU) | `normal rc=0`, `strict rc=0`; zero ozone time/pressure differences and `OZONE_ORACLE: PASS` in both | `reverse rc=1` (8,400 pressure differences), `row rc=1` (5,320 pressure), `month rc=1` (6,720 time) |

The retained logs end in `LW_ORACLE_AND_MUTANTS rc=0` and
`OZONE_ORACLE_AND_MUTANTS rc=0`, respectively. The review describes the normal
and strict comparisons as normal/no-FMA. The ozone log's zero cloud/solar counters
are unused counters, not tests of those helpers, as the earlier results explicitly
state. No claim is made here that the rejected cloud-fraction or solar-geometry
GPU variants passed.

## 4. When this carry dies, and the R2 consequence

**Any byte edit to any of the three source files breaks its equality to the
pinned ABC23 identity and invalidates G1 carry for that file. G1 must then be
re-run for the changed file.** This includes comments and diagnostic prints,
not only executable statements.

[R2_DECISION.md](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r2/R2_DECISION.md)
takes (a), consistent with `target_pin.json.decisions.R2`:
`(a) validate the combination; guard unchanged; G1 carries by hash`.
The consequence chain is:

**R2(a) edits no ABC23 source -> all three assessment hash equalities remain
true -> R4's G1 carry remains licensed.**

R2(b) or R2(c) would edit `phys/module_radiation_driver.F`, invalidate its carry,
and require a G1 re-run for that file. R2(c) must also thread the switch through
the LW and SW modules because A and C sit outside the driver guard; those edited
files would also lose their carry.

This record does not turn a carried numerical gate into a newly executed gate.
It does not close the R5 gaps, R6 work, R7 performance measurement, or R8 audit.
The [earlier R5 record, section 5](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r5/R5_RESULTS.md)
and R2 decision retain the actual single-domain fixture scope and open items.
R8 must explicitly report **G1 carried by hash, not re-executed**, and name the
four-way source equality in section 1.

## 5. Standalone mechanical verifier and acceptance

[verify_r4.py](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r4/verify_r4.py)
uses Python 3's standard library only. Its source-root, pin, and assessment paths
are absolute constants at the top. Expected hashes come from the two JSON
artifacts, not literals in the comparison logic. Missing/unreadable artifacts,
missing/malformed hash fields, or any hash mismatch produce
`R4 CARRY FAILED: <reason>` and exit 1. No Python assertions are needed to enforce
the verifier's checks, so optimization mode cannot disable them.

With `R4_SOURCE_ROOT` unset, it checks the real tree. An optional absolute
`R4_SOURCE_ROOT` overrides only source lookup for the copied-source negative
control; the pin and assessment remain the original artifacts. Under that
override the output label `live` means the selected copy. A pass on copies alone
does not certify the live tree.

The acceptance command was run against the live tree both before and after the
negative control, with identical output:

```sh
cd /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge
python3 r4/verify_r4.py ; echo "exit=$?"
```

Verbatim output:

```text
phys/module_ra_rrtmg_lw.F: live=b95fba0406425938ce985e68a17a01ccc82faec76a3271a54c1d8b689e19d8c6 target_pin.G=b95fba0406425938ce985e68a17a01ccc82faec76a3271a54c1d8b689e19d8c6 assessment.ABC23=b95fba0406425938ce985e68a17a01ccc82faec76a3271a54c1d8b689e19d8c6 assessment.isolated_patch_result=b95fba0406425938ce985e68a17a01ccc82faec76a3271a54c1d8b689e19d8c6
phys/module_ra_rrtmg_sw.F: live=4281d3206047e840626db7445d196133fe648bc12d60b4d59cd64017b238338f target_pin.G=4281d3206047e840626db7445d196133fe648bc12d60b4d59cd64017b238338f assessment.ABC23=4281d3206047e840626db7445d196133fe648bc12d60b4d59cd64017b238338f assessment.isolated_patch_result=4281d3206047e840626db7445d196133fe648bc12d60b4d59cd64017b238338f
phys/module_radiation_driver.F: live=abfcd5db97d97fe21400fff2751878f92ff490c7b57a0d3b1aaaaae8b244ed7a target_pin.G=abfcd5db97d97fe21400fff2751878f92ff490c7b57a0d3b1aaaaae8b244ed7a assessment.ABC23=abfcd5db97d97fe21400fff2751878f92ff490c7b57a0d3b1aaaaae8b244ed7a assessment.isolated_patch_result=abfcd5db97d97fe21400fff2751878f92ff490c7b57a0d3b1aaaaae8b244ed7a
R4 CARRY VERIFIED
exit=0
```

## 6. Negative control and restoration

The live sources are outside the authorized writable workspace. No append to
the live tree was attempted. Three source copies were placed in a temporary
directory **inside this workspace**, and `R4_SOURCE_ROOT` selected that directory.
Appending exactly `\n! r4 negative control\n` to the copied LW file caused
exit 1. The LW copy was then restored from the unchanged live source, and the
same verifier against the copies returned exit 0. The live-tree acceptance
command was subsequently repeated and also returned exit 0.

The following command performed the test. It leaves the three restored copies
in place because the standing rules prohibit deleting files; it creates no
backup or test script outside the workspace.

```sh
python3 - <<'PY'
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

workspace = Path("/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge")
source = Path("/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0")
copy_root = Path(tempfile.mkdtemp(prefix="negative_control_20260907_", dir=workspace / "r4"))
(copy_root / "phys").mkdir()
for name in ("module_ra_rrtmg_lw.F", "module_ra_rrtmg_sw.F", "module_radiation_driver.F"):
    shutil.copyfile(source / "phys" / name, copy_root / "phys" / name)

print(f"COPY_ROOT={copy_root}")
environment = dict(os.environ, R4_SOURCE_ROOT=str(copy_root))
def run_verifier():
    result = subprocess.run(
        ["python3", "r4/verify_r4.py"], cwd=workspace, env=environment,
        capture_output=True, text=True,
    )
    print(result.stdout, end="")
    if result.stderr:
        print(result.stderr, end="")
    print(f"exit={result.returncode}")
    return result

copied_lw = copy_root / "phys/module_ra_rrtmg_lw.F"
try:
    with copied_lw.open("ab") as stream:
        stream.write(b"\n! r4 negative control\n")
    failed = run_verifier()
finally:
    shutil.copyfile(source / "phys/module_ra_rrtmg_lw.F", copied_lw)
    print(f"RESTORED {copied_lw} from {source / 'phys/module_ra_rrtmg_lw.F'}")

restored = run_verifier()
assert failed.returncode == 1 and failed.stdout.startswith("R4 CARRY FAILED:")
assert restored.returncode == 0 and restored.stdout.splitlines()[-1] == "R4 CARRY VERIFIED"
assert not failed.stderr and not restored.stderr
# Retain all three restored copies: the standing rules prohibit deleting files.
PY
```

Verbatim negative-control output, including both exit codes and the restore:

```text
COPY_ROOT=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r4/negative_control_20260907_qi3lykqm
R4 CARRY FAILED: phys/module_ra_rrtmg_lw.F: live=43269ab71ab0f60dbe0716fcea528155a9bc6d8193cb608b33caf8ace93ae3c1 != target_pin.G=b95fba0406425938ce985e68a17a01ccc82faec76a3271a54c1d8b689e19d8c6
exit=1
RESTORED /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r4/negative_control_20260907_qi3lykqm/phys/module_ra_rrtmg_lw.F from /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_ra_rrtmg_lw.F
phys/module_ra_rrtmg_lw.F: live=b95fba0406425938ce985e68a17a01ccc82faec76a3271a54c1d8b689e19d8c6 target_pin.G=b95fba0406425938ce985e68a17a01ccc82faec76a3271a54c1d8b689e19d8c6 assessment.ABC23=b95fba0406425938ce985e68a17a01ccc82faec76a3271a54c1d8b689e19d8c6 assessment.isolated_patch_result=b95fba0406425938ce985e68a17a01ccc82faec76a3271a54c1d8b689e19d8c6
phys/module_ra_rrtmg_sw.F: live=4281d3206047e840626db7445d196133fe648bc12d60b4d59cd64017b238338f target_pin.G=4281d3206047e840626db7445d196133fe648bc12d60b4d59cd64017b238338f assessment.ABC23=4281d3206047e840626db7445d196133fe648bc12d60b4d59cd64017b238338f assessment.isolated_patch_result=4281d3206047e840626db7445d196133fe648bc12d60b4d59cd64017b238338f
phys/module_radiation_driver.F: live=abfcd5db97d97fe21400fff2751878f92ff490c7b57a0d3b1aaaaae8b244ed7a target_pin.G=abfcd5db97d97fe21400fff2751878f92ff490c7b57a0d3b1aaaaae8b244ed7a assessment.ABC23=abfcd5db97d97fe21400fff2751878f92ff490c7b57a0d3b1aaaaae8b244ed7a assessment.isolated_patch_result=abfcd5db97d97fe21400fff2751878f92ff490c7b57a0d3b1aaaaae8b244ed7a
R4 CARRY VERIFIED
exit=0
```

The retained directory is
`/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r4/negative_control_20260907_qi3lykqm`.
Its three `phys/*.F` files are restored test copies, not additional phase source
changes. They are no longer needed for execution but were not deleted.

## 7. Status

**R4 carry verified**, with the copied-source negative control rejected and the
restored copy and live tree verified. No contradiction was found in the supplied
source hashes, artifact fields, frozen R2 choice, or Git provenance. R5 outcomes
above remain attributed to the earlier records. No model was compiled or run,
no batch job was submitted, and no Git state was changed for this work.
