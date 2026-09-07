# W2A SOURCE results — packed-column re-index

**READY FOR THE BYTE-IDENTITY GATE: YES.** The source-only W2A gates pass and
`diagnostics/noahmp_standalone/soa_c10/s9wrf_tree` is ready to be compiled and subjected to the frozen byte-identity
test. This statement does not claim that the compile/runtime gate itself passed; compiling, PBS,
and GPU execution were explicitly out of scope.

## Outcome and scope

- The generated SoA control subscript is now the parameterized domain component
  `ColumnIndex` in the WRF-indexed chain, while the parameter default remains
  `GridIndexI`.
- `ConfigVarType%domain` and `ConfigSoaVarType%domain` carry `ColumnIndex`;
  `SoaAllocMod` allocates and deallocates its SoA mirror.
- `ConfigVarInTransfer` has a distinct `ColumnIndex` dummy beside
  `GridIndexI, GridIndexJ`. The grid dummies and every checked
  `NoahmpIO%X(I,J)` address remain unchanged.
- The 128 generated conversion files were regenerated; none was hand-edited.
- No accepted `s*_tree` or `.work` tree was modified, and no W2A edit targeted tracked WRF
  source. The worktree's seven pre-existing tracked WRF-source modifications were present at the
  start and the same seven-path set remained at the end.
- The five dead AoS components remain in place. Their deletion is deliberately deferred to the
  byte-identity-gated follow-on step.

The final static scope check was:

```text
PYTHON_SYNTAX_CHECK=PASS
BASH_SYNTAX_CHECK=PASS
TRACKED_WRF_SOURCE_PREEXISTING_DIFF_FILES_AT_START=7
TRACKED_WRF_SOURCE_DIFF_FILES_AT_END=7
TRACKED_WRF_SOURCE_DIFF_PATH_SET_UNCHANGED=PASS
TRACKED_WRF_SOURCE_DIFF_PATH=arch/configure.defaults
TRACKED_WRF_SOURCE_DIFF_PATH=dyn_em/module_initialize_ideal.F
TRACKED_WRF_SOURCE_DIFF_PATH=phys/module_mp_wsm6.F
TRACKED_WRF_SOURCE_DIFF_PATH=phys/module_sf_noahdrv.F
TRACKED_WRF_SOURCE_DIFF_PATH=phys/module_sf_noahlsm.F
TRACKED_WRF_SOURCE_DIFF_PATH=phys/module_surface_driver.F
TRACKED_WRF_SOURCE_DIFF_PATH=share/module_bc.F
```

## Step 1 — pre-edit replay and parsed-manifest ruling

The original pre-edit replay terminal literal was:

```text
S1_GENERATE_SOURCE=./c0b_tree
S1_GENERATE_OUTPUT=./s1_tree
S1_GENERATE_FILES=183
S1_GENERATE_REWRITES=132
S1_GENERATE_ASSOCIATE=73
S1_GENERATE_DIRECT=59
S1_GENERATE_FILES_MODIFIED=30
S1_GENERATE_MANIFEST=./s1_tree/s1_manifest.json
S1_GENERATE_STATUS=PASS
S2_GENERATE_SOURCE=./s1_tree
S2_GENERATE_OUTPUT=./s2_tree
S2_GENERATE_FILES=184
S2_GENERATE_SCALAR_FIELDS=117
S2_GENERATE_ARRAY_FIELDS=12
S2_GENERATE_REWRITES=377
S2_GENERATE_ASSOCIATE=211
S2_GENERATE_DIRECT=166
S2_GENERATE_ARRAY_REFERENCES=24
S2_GENERATE_FILES_MODIFIED=14
S2_GENERATE_MANIFEST=./s2_tree/s2_manifest.json
S2_GENERATE_STATUS=PASS
S3V2_GENERATE_SOURCE=./s2_tree
S3V2_GENERATE_OUTPUT=./s3v2_tree
S3V2_GENERATE_FILES=185
S3V2_GENERATE_SCALAR_FIELDS=78
S3V2_GENERATE_CONVERTIBLE_SCALAR_FIELDS=76
S3V2_GENERATE_ARRAY_FIELDS=5
S3V2_GENERATE_REWRITES=453
S3V2_GENERATE_ASSOCIATE=313
S3V2_GENERATE_DIRECT=140
S3V2_GENERATE_ARRAY_REFERENCES=81
S3V2_GENERATE_SOURCE_GRIDINDEX_REFERENCES=551
S3V2_GENERATE_FILES_MODIFIED=95
S3V2_GENERATE_PROCEDURES_MODIFIED=98
S3V2_GENERATE_LOCAL_CAPTURES=98
S3V2_GENERATE_MANIFEST=./s3v2_tree/s3v2_manifest.json
S3V2_GENERATE_STATUS=PASS
S4_GENERATE_SOURCE=./s3v2_tree
S4_GENERATE_OUTPUT=./s4_tree
S4_GENERATE_FILES=186
S4_GENERATE_SCALAR_FIELDS=190
S4_GENERATE_ARRAY_FIELDS=59
S4_GENERATE_REWRITES=808
S4_GENERATE_ASSOCIATE=481
S4_GENERATE_DIRECT=327
S4_GENERATE_ARRAY_REFERENCES=381
S4_GENERATE_FILES_MODIFIED=93
S4_GENERATE_PROCEDURES_MODIFIED=96
S4_GENERATE_LOCAL_CAPTURES_ADDED=22
S4_GENERATE_LOCAL_CAPTURES_REUSED=74
S4_GENERATE_USES_ADDED=93
S4_GENERATE_MANIFEST=./s4_tree/s4_manifest.json
S4_GENERATE_STATUS=PASS
S5_GENERATE_SOURCE=./s4_tree
S5_GENERATE_OUTPUT=./s5_tree
S5_GENERATE_FILES=187
S5_GENERATE_SCALAR_FIELDS=213
S5_GENERATE_ARRAY_FIELDS=84
S5_GENERATE_REWRITES=919
S5_GENERATE_ASSOCIATE=582
S5_GENERATE_DIRECT=337
S5_GENERATE_ARRAY_REFERENCES=321
S5_GENERATE_FILES_MODIFIED=57
S5_GENERATE_PROCEDURES_MODIFIED=57
S5_GENERATE_LOCAL_CAPTURES_ADDED=8
S5_GENERATE_LOCAL_CAPTURES_REUSED=49
S5_GENERATE_USES_ADDED=57
S5_GENERATE_MANIFEST=./s5_tree/s5_manifest.json
S5_GENERATE_STATUS=PASS
S6_GENERATE_SOURCE=./s5_tree
S6_GENERATE_OUTPUT=./s6_tree
S6_GENERATE_FILES=188
S6_GENERATE_SCALAR_FIELDS=117
S6_GENERATE_ARRAY_FIELDS=12
S6_GENERATE_REWRITES=24
S6_GENERATE_ASSOCIATE=12
S6_GENERATE_DIRECT=12
S6_GENERATE_BODY_REWRITES=18
S6_GENERATE_FILES_MODIFIED=2
S6_GENERATE_PROCEDURES_MODIFIED=2
S6_GENERATE_LOCAL_CAPTURES_ADDED=0
S6_GENERATE_LOCAL_CAPTURES_REUSED=2
S6_GENERATE_USES_ADDED=0
S6_GENERATE_MANIFEST=./s6_tree/s6_manifest.json
S6_GENERATE_STATUS=PASS
S7_GENERATE_SOURCE=./s6_tree
S7_GENERATE_OUTPUT=./s7_tree
S7_GENERATE_FILES=189
S7_GENERATE_SCALAR_FIELDS=78
S7_GENERATE_ARRAY_FIELDS=5
S7_GENERATE_REWRITES=81
S7_GENERATE_ASSOCIATE=67
S7_GENERATE_DIRECT=14
S7_GENERATE_BODY_REWRITES=342
S7_GENERATE_FILES_MODIFIED=53
S7_GENERATE_PROCEDURES_MODIFIED=54
S7_GENERATE_LOCAL_CAPTURES_ADDED=0
S7_GENERATE_LOCAL_CAPTURES_REUSED=54
S7_GENERATE_USES_ADDED=2
S7_GENERATE_MANIFEST=./s7_tree/s7_manifest.json
S7_GENERATE_STATUS=PASS
S8_GENERATE_SOURCE=./s7_tree
S8_GENERATE_OUTPUT=./s8_tree
S8_GENERATE_FILES=190
S8_GENERATE_SCALAR_FIELDS=213
S8_GENERATE_ARRAY_FIELDS=84
S8_GENERATE_REWRITES=321
S8_GENERATE_ASSOCIATE=208
S8_GENERATE_DIRECT=113
S8_GENERATE_BODY_REWRITES=541
S8_GENERATE_FILES_MODIFIED=47
S8_GENERATE_PROCEDURES_MODIFIED=47
S8_GENERATE_LOCAL_CAPTURES_ADDED=1
S8_GENERATE_LOCAL_CAPTURES_REUSED=46
S8_GENERATE_USES_ADDED=21
S8_GENERATE_MANIFEST=./s8_tree/s8_manifest.json
S8_GENERATE_STATUS=PASS
S9_GENERATE_SOURCE=./s8_tree
S9_GENERATE_OUTPUT=./s9_tree
S9_GENERATE_FILES=191
S9_GENERATE_SCALAR_FIELDS=190
S9_GENERATE_ARRAY_FIELDS=59
S9_GENERATE_REWRITES=381
S9_GENERATE_ASSOCIATE=291
S9_GENERATE_DIRECT=90
S9_GENERATE_BODY_REWRITES=1339
S9_GENERATE_FILES_MODIFIED=58
S9_GENERATE_PROCEDURES_MODIFIED=60
S9_GENERATE_LOCAL_CAPTURES_ADDED=4
S9_GENERATE_LOCAL_CAPTURES_REUSED=56
S9_GENERATE_USES_ADDED=8
S9_GENERATE_MANIFEST=./s9_tree/s9_manifest.json
S9_GENERATE_STATUS=PASS
Files /glade/derecho/scratch/fzhao/tmp/w2a-replay-before-aKCRxl/s9_tree/s1_manifest.json and diagnostics/noahmp_standalone/soa_c10/s9_tree/s1_manifest.json differ
Files /glade/derecho/scratch/fzhao/tmp/w2a-replay-before-aKCRxl/s9_tree/s2_manifest.json and diagnostics/noahmp_standalone/soa_c10/s9_tree/s2_manifest.json differ
Files /glade/derecho/scratch/fzhao/tmp/w2a-replay-before-aKCRxl/s9_tree/s3v2_manifest.json and diagnostics/noahmp_standalone/soa_c10/s9_tree/s3v2_manifest.json differ
Files /glade/derecho/scratch/fzhao/tmp/w2a-replay-before-aKCRxl/s9_tree/s4_manifest.json and diagnostics/noahmp_standalone/soa_c10/s9_tree/s4_manifest.json differ
Files /glade/derecho/scratch/fzhao/tmp/w2a-replay-before-aKCRxl/s9_tree/s5_manifest.json and diagnostics/noahmp_standalone/soa_c10/s9_tree/s5_manifest.json differ
Files /glade/derecho/scratch/fzhao/tmp/w2a-replay-before-aKCRxl/s9_tree/s6_manifest.json and diagnostics/noahmp_standalone/soa_c10/s9_tree/s6_manifest.json differ
Files /glade/derecho/scratch/fzhao/tmp/w2a-replay-before-aKCRxl/s9_tree/s7_manifest.json and diagnostics/noahmp_standalone/soa_c10/s9_tree/s7_manifest.json differ
Files /glade/derecho/scratch/fzhao/tmp/w2a-replay-before-aKCRxl/s9_tree/s8_manifest.json and diagnostics/noahmp_standalone/soa_c10/s9_tree/s8_manifest.json differ
Files /glade/derecho/scratch/fzhao/tmp/w2a-replay-before-aKCRxl/s9_tree/s9_manifest.json and diagnostics/noahmp_standalone/soa_c10/s9_tree/s9_manifest.json differ
STEP1_REPLAY_DIR=/glade/derecho/scratch/fzhao/tmp/w2a-replay-before-aKCRxl
BYTE_DIFF_EXIT=1
```

Per the task ruling, `BYTE_DIFF_EXIT=1` is satisfied because every non-stage-manifest
payload matched (`NON_MANIFEST_HASH_LIST_CMP_EXIT=0`) and only the nine stage manifests
differed. The required record-by-record parsed-JSON assertion produced:

```text
MANIFEST_STAGE=s1 DIFFERING_RECORDS=2 RECORDS=phys/noahmp/src/SoaAllocMod.F90:corrected_source_hash;phys/noahmp/src/WaterSoaAllocMod.F90:corrected_source_hash
MANIFEST_STAGE=s2 DIFFERING_RECORDS=1 RECORDS=s1_manifest.json:transitive_manifest_hash
MANIFEST_STAGE=s3v2 DIFFERING_RECORDS=2 RECORDS=s1_manifest.json:transitive_manifest_hash;s2_manifest.json:transitive_manifest_hash
MANIFEST_STAGE=s4 DIFFERING_RECORDS=3 RECORDS=s1_manifest.json:transitive_manifest_hash;s2_manifest.json:transitive_manifest_hash;s3v2_manifest.json:transitive_manifest_hash
MANIFEST_STAGE=s5 DIFFERING_RECORDS=4 RECORDS=s1_manifest.json:transitive_manifest_hash;s2_manifest.json:transitive_manifest_hash;s3v2_manifest.json:transitive_manifest_hash;s4_manifest.json:transitive_manifest_hash
MANIFEST_STAGE=s6 DIFFERING_RECORDS=5 RECORDS=s1_manifest.json:transitive_manifest_hash;s2_manifest.json:transitive_manifest_hash;s3v2_manifest.json:transitive_manifest_hash;s4_manifest.json:transitive_manifest_hash;s5_manifest.json:transitive_manifest_hash
MANIFEST_STAGE=s7 DIFFERING_RECORDS=6 RECORDS=s1_manifest.json:transitive_manifest_hash;s2_manifest.json:transitive_manifest_hash;s3v2_manifest.json:transitive_manifest_hash;s4_manifest.json:transitive_manifest_hash;s5_manifest.json:transitive_manifest_hash;s6_manifest.json:transitive_manifest_hash
MANIFEST_STAGE=s8 DIFFERING_RECORDS=7 RECORDS=s1_manifest.json:transitive_manifest_hash;s2_manifest.json:transitive_manifest_hash;s3v2_manifest.json:transitive_manifest_hash;s4_manifest.json:transitive_manifest_hash;s5_manifest.json:transitive_manifest_hash;s6_manifest.json:transitive_manifest_hash;s7_manifest.json:transitive_manifest_hash
MANIFEST_STAGE=s9 DIFFERING_RECORDS=8 RECORDS=s1_manifest.json:transitive_manifest_hash;s2_manifest.json:transitive_manifest_hash;s3v2_manifest.json:transitive_manifest_hash;s4_manifest.json:transitive_manifest_hash;s5_manifest.json:transitive_manifest_hash;s6_manifest.json:transitive_manifest_hash;s7_manifest.json:transitive_manifest_hash;s8_manifest.json:transitive_manifest_hash
CORRECTED_SOURCE=phys/noahmp/src/SoaAllocMod.F90 CURRENT_SHA256=6bebee75e8203dce4b7dddb3332946da9fd434fba052e9e1395612cef52bc44c
CORRECTED_SOURCE=phys/noahmp/src/WaterSoaAllocMod.F90 CURRENT_SHA256=19043e55ca896fdf0a89e5a51b88e14fb2a0bb5133f875e5155c3ba17eacf8ab
MANIFEST_JSON_FILES_CHECKED=9
MANIFEST_JSON_DIFFERING_RECORDS=38
MANIFEST_JSON_DIFFERING_LEAVES=76
MANIFEST_JSON_CORRECTED_SOURCE_RECORDS=2
MANIFEST_JSON_TRANSITIVE_MANIFEST_RECORDS=36
MANIFEST_JSON_UNCLASSIFIED_DIFFERENCES=0
MANIFEST_JSON_DIFF_ASSERTION=PASS
```

This proves there is no third difference category: two corrected allocation-source records and
36 transitive earlier-manifest records account for all 38 record differences and all 76 changed
hash leaves.

## Step 2 — generator parameter and regenerated WRF-indexed chain

The complete 1,392-line unified generator/setup diff is both embedded below and stored as
[`W2A_GENERATOR_DIFF.patch`](W2A_GENERATOR_DIFF.patch), SHA-256
`760ef9f25deb4d53b2a92551bec28846286a9b7cead94aaa5c05ed4ade711b6f`.

<details>
<summary>Full generator and C0B setup diff</summary>

```diff
# W2A generator unified diff
# Baseline: generator copies captured before edits in /glade/derecho/scratch/fzhao/tmp/w2a-replay-before-aKCRxl
# setup_c0b.sh hunk is the pre-edit/current unified diff captured at edit time.

--- a/diagnostics/noahmp_standalone/soa_c10/generate_s1_forcing.py
+++ b/diagnostics/noahmp_standalone/soa_c10/generate_s1_forcing.py
@@ -14,10 +14,17 @@
 from dataclasses import dataclass
 from pathlib import Path
 
+from soa_generator_options import (
+    DEFAULT_SOA_INDEX_COMPONENT,
+    StageOptions,
+    parse_stage_options,
+)
+
 
 SCRIPT_DIR = Path(__file__).resolve().parent
 SOURCE_TREE = SCRIPT_DIR / "c0b_tree"
 OUTPUT_TREE = SCRIPT_DIR / "s1_tree"
+SOA_INDEX_COMPONENT = DEFAULT_SOA_INDEX_COMPONENT
 MANIFEST_REL = Path("s1_manifest.json")
 FORCING_TYPE_REL = Path("phys/noahmp/src/ForcingVarType.F90")
 
@@ -286,7 +293,7 @@
         field = match.group(1)
         return (
             f"forcing_soa%{field}"
-            "(noahmp%config%domain%GridIndexI)"
+            f"(noahmp%config%domain%{SOA_INDEX_COMPONENT})"
         )
 
     transformed = OLD_REFERENCE_RE.sub(replace, text)
@@ -372,8 +379,8 @@
     return {
         "schema_version": 1,
         "conversion": "s1_forcing",
-        "source_tree": "c0b_tree",
-        "output_tree": "s1_tree",
+        "source_tree": SOURCE_TREE.name,
+        "output_tree": OUTPUT_TREE.name,
         "files": files,
         "totals": {
             "files": len(records),
@@ -448,19 +455,28 @@
 
     totals = manifest["totals"]
     assert isinstance(totals, dict)
-    print("S1_GENERATE_SOURCE=./c0b_tree")
-    print("S1_GENERATE_OUTPUT=./s1_tree")
+    print(f"S1_GENERATE_SOURCE={SOURCE_TREE}")
+    print(f"S1_GENERATE_OUTPUT={OUTPUT_TREE}")
+    print(f"S1_GENERATE_SOA_INDEX_COMPONENT={SOA_INDEX_COMPONENT}")
     print(f"S1_GENERATE_FILES={totals['files']}")
     print(f"S1_GENERATE_REWRITES={totals['rewrites']}")
     print(f"S1_GENERATE_ASSOCIATE={totals['associate_rewrites']}")
     print(f"S1_GENERATE_DIRECT={totals['direct_rewrites']}")
     print(f"S1_GENERATE_FILES_MODIFIED={totals['files_modified']}")
-    print("S1_GENERATE_MANIFEST=./s1_tree/s1_manifest.json")
+    print(f"S1_GENERATE_MANIFEST={OUTPUT_TREE / MANIFEST_REL}")
     print("S1_GENERATE_STATUS=PASS")
     return 0
 
 
+def configure(options: StageOptions) -> None:
+    global SOURCE_TREE, OUTPUT_TREE, SOA_INDEX_COMPONENT
+    SOURCE_TREE = options.source_tree
+    OUTPUT_TREE = options.output_tree
+    SOA_INDEX_COMPONENT = options.soa_index_component
+
+
 def main() -> int:
+    configure(parse_stage_options(__doc__, SOURCE_TREE, OUTPUT_TREE))
     try:
         return generate()
     except (OSError, UnicodeError, GenerationError) as exc:
--- a/diagnostics/noahmp_standalone/soa_c10/generate_s2_biochem.py
+++ b/diagnostics/noahmp_standalone/soa_c10/generate_s2_biochem.py
@@ -13,10 +13,17 @@
 from dataclasses import dataclass
 from pathlib import Path
 
+from soa_generator_options import (
+    DEFAULT_SOA_INDEX_COMPONENT,
+    StageOptions,
+    parse_stage_options,
+)
+
 
 SCRIPT_DIR = Path(__file__).resolve().parent
 SOURCE_TREE = SCRIPT_DIR / "s1_tree"
 OUTPUT_TREE = SCRIPT_DIR / "s2_tree"
+SOA_INDEX_COMPONENT = DEFAULT_SOA_INDEX_COMPONENT
 MANIFEST_REL = Path("s2_manifest.json")
 BIOCHEM_TYPE_REL = Path("phys/noahmp/src/BiochemVarType.F90")
 
@@ -384,7 +391,7 @@
             return match.group(0)
         return (
             f"biochem_soa%{match.group('sub')}%{match.group('field')}"
-            "(noahmp%config%domain%GridIndexI)"
+            f"(noahmp%config%domain%{SOA_INDEX_COMPONENT})"
         )
 
     transformed = OLD_REFERENCE_RE.sub(replace, text)
@@ -485,8 +492,8 @@
     return {
         "schema_version": 1,
         "conversion": "s2_biochem_scalars",
-        "source_tree": "s1_tree",
-        "output_tree": "s2_tree",
+        "source_tree": SOURCE_TREE.name,
+        "output_tree": OUTPUT_TREE.name,
         "component_inventory": {
             "scalar_fields": sum(
                 not component.is_array for component in components.values()
@@ -570,8 +577,9 @@
     inventory_summary = manifest["component_inventory"]
     assert isinstance(totals, dict)
     assert isinstance(inventory_summary, dict)
-    print("S2_GENERATE_SOURCE=./s1_tree")
-    print("S2_GENERATE_OUTPUT=./s2_tree")
+    print(f"S2_GENERATE_SOURCE={SOURCE_TREE}")
+    print(f"S2_GENERATE_OUTPUT={OUTPUT_TREE}")
+    print(f"S2_GENERATE_SOA_INDEX_COMPONENT={SOA_INDEX_COMPONENT}")
     print(f"S2_GENERATE_FILES={totals['files']}")
     print(f"S2_GENERATE_SCALAR_FIELDS={inventory_summary['scalar_fields']}")
     print(f"S2_GENERATE_ARRAY_FIELDS={inventory_summary['array_fields']}")
@@ -580,12 +588,20 @@
     print(f"S2_GENERATE_DIRECT={totals['direct_rewrites']}")
     print(f"S2_GENERATE_ARRAY_REFERENCES={totals['array_references']}")
     print(f"S2_GENERATE_FILES_MODIFIED={totals['files_modified']}")
-    print("S2_GENERATE_MANIFEST=./s2_tree/s2_manifest.json")
+    print(f"S2_GENERATE_MANIFEST={OUTPUT_TREE / MANIFEST_REL}")
     print("S2_GENERATE_STATUS=PASS")
     return 0
 
 
+def configure(options: StageOptions) -> None:
+    global SOURCE_TREE, OUTPUT_TREE, SOA_INDEX_COMPONENT
+    SOURCE_TREE = options.source_tree
+    OUTPUT_TREE = options.output_tree
+    SOA_INDEX_COMPONENT = options.soa_index_component
+
+
 def main() -> int:
+    configure(parse_stage_options(__doc__, SOURCE_TREE, OUTPUT_TREE))
     try:
         return generate()
     except (OSError, UnicodeError, GenerationError) as exc:
--- a/diagnostics/noahmp_standalone/soa_c10/generate_s3_config.py
+++ b/diagnostics/noahmp_standalone/soa_c10/generate_s3_config.py
@@ -13,20 +13,29 @@
 from dataclasses import dataclass
 from pathlib import Path
 
+from soa_generator_options import (
+    DEFAULT_SOA_INDEX_COMPONENT,
+    SOA_INDEX_COMPONENTS,
+    StageOptions,
+    parse_stage_options,
+)
+
 
 SCRIPT_DIR = Path(__file__).resolve().parent
 SOURCE_TREE = SCRIPT_DIR / "s2_tree"
 OUTPUT_TREE = SCRIPT_DIR / "s3_tree"
+SOA_INDEX_COMPONENT = DEFAULT_SOA_INDEX_COMPONENT
 MANIFEST_REL = Path("s3_manifest.json")
 CONFIG_TYPE_REL = Path("phys/noahmp/src/ConfigVarType.F90")
 
 EXPECTED_SCALAR_FIELDS = 78
 EXPECTED_CONVERTIBLE_SCALAR_FIELDS = 76
 EXPECTED_ARRAY_FIELDS = 5
-EXCLUDED_SCALARS = {
+BASE_EXCLUDED_SCALARS = {
     ("domain", "gridindexi"),
     ("domain", "gridindexj"),
 }
+EXCLUDED_SCALARS = set(BASE_EXCLUDED_SCALARS)
 
 OLD_REFERENCE_RE = re.compile(
     r"\bnoahmp[ \t]*%[ \t]*config[ \t]*%[ \t]*"
@@ -107,6 +116,17 @@
     return hashlib.sha256(data).hexdigest()
 
 
+def configure_index_component(component: str) -> None:
+    """Select the control component without converting that component itself."""
+    if component not in SOA_INDEX_COMPONENTS:
+        raise GenerationError(f"unsupported SoA index component: {component}")
+    global SOA_INDEX_COMPONENT, EXCLUDED_SCALARS, EXPECTED_SCALAR_FIELDS
+    SOA_INDEX_COMPONENT = component
+    EXCLUDED_SCALARS = set(BASE_EXCLUDED_SCALARS)
+    EXCLUDED_SCALARS.add(("domain", component.lower()))
+    EXPECTED_SCALAR_FIELDS = 78 + int(component.lower() == "columnindex")
+
+
 def code_before_comment(line: str) -> str:
     """Return Fortran code before a comment, respecting quoted literals."""
     result: list[str] = []
@@ -216,7 +236,7 @@
     }
     if missing_exclusions or invalid_exclusions:
         raise GenerationError(
-            f"{source_label}: invalid GridIndex exclusion inventory; "
+            f"{source_label}: invalid index exclusion inventory; "
             f"missing={sorted(missing_exclusions)}, arrays={sorted(invalid_exclusions)}"
         )
     convertible_count = scalar_count - len(EXCLUDED_SCALARS)
@@ -419,7 +439,7 @@
             return match.group(0)
         return (
             f"config_soa%{match.group('sub')}%{match.group('field')}"
-            "(noahmp%config%domain%GridIndexI)"
+            f"(noahmp%config%domain%{SOA_INDEX_COMPONENT})"
         )
 
     transformed = OLD_REFERENCE_RE.sub(replace, text)
@@ -437,7 +457,7 @@
     expected_indices = counts.excluded_index + counts.scalar
     if surviving.excluded_index != expected_indices:
         raise GenerationError(
-            f"{source_label}: GridIndexI/J reference count is "
+            f"{source_label}: excluded index reference count is "
             f"{surviving.excluded_index}; expected {expected_indices} "
             f"({counts.excluded_index} carried + {counts.scalar} new)"
         )
@@ -529,8 +549,8 @@
     return {
         "schema_version": 1,
         "conversion": "s3_config_scalars",
-        "source_tree": "s2_tree",
-        "output_tree": "s3_tree",
+        "source_tree": SOURCE_TREE.name,
+        "output_tree": OUTPUT_TREE.name,
         "component_inventory": {
             "scalar_fields": sum(
                 not component.is_array for component in components.values()
@@ -619,8 +639,9 @@
     inventory_summary = manifest["component_inventory"]
     assert isinstance(totals, dict)
     assert isinstance(inventory_summary, dict)
-    print("S3_GENERATE_SOURCE=./s2_tree")
-    print("S3_GENERATE_OUTPUT=./s3_tree")
+    print(f"S3_GENERATE_SOURCE={SOURCE_TREE}")
+    print(f"S3_GENERATE_OUTPUT={OUTPUT_TREE}")
+    print(f"S3_GENERATE_SOA_INDEX_COMPONENT={SOA_INDEX_COMPONENT}")
     print(f"S3_GENERATE_FILES={totals['files']}")
     print(f"S3_GENERATE_SCALAR_FIELDS={inventory_summary['scalar_fields']}")
     print(
@@ -634,12 +655,20 @@
     print(f"S3_GENERATE_ARRAY_REFERENCES={totals['array_references']}")
     print(f"S3_GENERATE_SOURCE_GRIDINDEX_REFERENCES={totals['index_references']}")
     print(f"S3_GENERATE_FILES_MODIFIED={totals['files_modified']}")
-    print("S3_GENERATE_MANIFEST=./s3_tree/s3_manifest.json")
+    print(f"S3_GENERATE_MANIFEST={OUTPUT_TREE / MANIFEST_REL}")
     print("S3_GENERATE_STATUS=PASS")
     return 0
 
 
+def configure(options: StageOptions) -> None:
+    global SOURCE_TREE, OUTPUT_TREE
+    SOURCE_TREE = options.source_tree
+    OUTPUT_TREE = options.output_tree
+    configure_index_component(options.soa_index_component)
+
+
 def main() -> int:
+    configure(parse_stage_options(__doc__, SOURCE_TREE, OUTPUT_TREE))
     try:
         return generate()
     except (OSError, UnicodeError, GenerationError) as exc:
--- a/diagnostics/noahmp_standalone/soa_c10/generate_s3v2_config.py
+++ b/diagnostics/noahmp_standalone/soa_c10/generate_s3v2_config.py
@@ -14,11 +14,17 @@
 from pathlib import Path
 
 import generate_s3_config as s3
+from soa_generator_options import (
+    DEFAULT_SOA_INDEX_COMPONENT,
+    StageOptions,
+    parse_stage_options,
+)
 
 
 SCRIPT_DIR = Path(__file__).resolve().parent
 SOURCE_TREE = SCRIPT_DIR / "s2_tree"
 OUTPUT_TREE = SCRIPT_DIR / "s3v2_tree"
+SOA_INDEX_COMPONENT = DEFAULT_SOA_INDEX_COMPONENT
 MANIFEST_REL = Path("s3v2_manifest.json")
 CONFIG_TYPE_REL = Path("phys/noahmp/src/ConfigVarType.F90")
 SPECIAL_CAPTURE_REL = Path(
@@ -74,7 +80,7 @@
 CONFIG_SOA_LIVE_INDEX_RE = re.compile(
     r"\bconfig_soa[ \t]*%[ \t]*(?:nmlist|domain)[ \t]*%[ \t]*"
     r"[A-Za-z][A-Za-z0-9_]*[ \t]*\([ \t]*noahmp[ \t]*%[ \t]*"
-    r"config[ \t]*%[ \t]*domain[ \t]*%[ \t]*GridIndexI[ \t]*\)",
+    r"config[ \t]*%[ \t]*domain[ \t]*%[ \t]*(?:GridIndexI|ColumnIndex)[ \t]*\)",
     re.IGNORECASE,
 )
 
@@ -323,9 +329,9 @@
         newline = preferred_line_ending(text)
         declaration = f"{declaration_indent}integer :: soa_icol_{newline}"
         capture_rhs = (
-            "GridIndexI"
+            SOA_INDEX_COMPONENT
             if relative_path == SPECIAL_CAPTURE_REL
-            else "noahmp%config%domain%GridIndexI"
+            else f"noahmp%config%domain%{SOA_INDEX_COMPONENT}"
         )
         capture = f"{executable_indent}soa_icol_ = {capture_rhs}{newline}"
         insertions.setdefault(declaration_insertion, []).append(declaration)
@@ -422,7 +428,7 @@
         )
     if CONFIG_SOA_LIVE_INDEX_RE.search(transformed):
         raise GenerationError(
-            f"{source_label}: converted reference still uses the live GridIndexI component"
+            f"{source_label}: converted reference still uses a live index component"
         )
     non_special_captures = (
         0 if relative_path == SPECIAL_CAPTURE_REL else len(converted_procedures)
@@ -517,8 +523,8 @@
     return {
         "schema_version": 2,
         "conversion": "s3v2_config_scalars_local_capture",
-        "source_tree": "s2_tree",
-        "output_tree": "s3v2_tree",
+        "source_tree": SOURCE_TREE.name,
+        "output_tree": OUTPUT_TREE.name,
         "component_inventory": {
             "scalar_fields": sum(
                 not component.is_array for component in components.values()
@@ -571,6 +577,7 @@
 
 
 def generate() -> int:
+    s3.configure_index_component(SOA_INDEX_COMPONENT)
     source_files, source_directories = inventory(SOURCE_TREE)
     preflight_output(set(source_files), source_directories)
     if CONFIG_TYPE_REL not in source_files:
@@ -615,8 +622,9 @@
 
     inventory_summary = manifest["component_inventory"]
     assert isinstance(inventory_summary, dict)
-    print("S3V2_GENERATE_SOURCE=./s2_tree")
-    print("S3V2_GENERATE_OUTPUT=./s3v2_tree")
+    print(f"S3V2_GENERATE_SOURCE={SOURCE_TREE}")
+    print(f"S3V2_GENERATE_OUTPUT={OUTPUT_TREE}")
+    print(f"S3V2_GENERATE_SOA_INDEX_COMPONENT={SOA_INDEX_COMPONENT}")
     print(f"S3V2_GENERATE_FILES={totals['files']}")
     print(f"S3V2_GENERATE_SCALAR_FIELDS={inventory_summary['scalar_fields']}")
     print(
@@ -632,12 +640,20 @@
     print(f"S3V2_GENERATE_FILES_MODIFIED={totals['files_modified']}")
     print(f"S3V2_GENERATE_PROCEDURES_MODIFIED={totals['procedures_modified']}")
     print(f"S3V2_GENERATE_LOCAL_CAPTURES={totals['local_captures']}")
-    print("S3V2_GENERATE_MANIFEST=./s3v2_tree/s3v2_manifest.json")
+    print(f"S3V2_GENERATE_MANIFEST={OUTPUT_TREE / MANIFEST_REL}")
     print("S3V2_GENERATE_STATUS=PASS")
     return 0
 
 
+def configure(options: StageOptions) -> None:
+    global SOURCE_TREE, OUTPUT_TREE, SOA_INDEX_COMPONENT
+    SOURCE_TREE = options.source_tree
+    OUTPUT_TREE = options.output_tree
+    SOA_INDEX_COMPONENT = options.soa_index_component
+
+
 def main() -> int:
+    configure(parse_stage_options(__doc__, SOURCE_TREE, OUTPUT_TREE))
     try:
         return generate()
     except (OSError, UnicodeError, GenerationError) as exc:
--- a/diagnostics/noahmp_standalone/soa_c10/generate_s4_water.py
+++ b/diagnostics/noahmp_standalone/soa_c10/generate_s4_water.py
@@ -13,10 +13,17 @@
 from dataclasses import dataclass
 from pathlib import Path
 
+from soa_generator_options import (
+    DEFAULT_SOA_INDEX_COMPONENT,
+    StageOptions,
+    parse_stage_options,
+)
+
 
 SCRIPT_DIR = Path(__file__).resolve().parent
 SOURCE_TREE = SCRIPT_DIR / "s3v2_tree"
 OUTPUT_TREE = SCRIPT_DIR / "s4_tree"
+SOA_INDEX_COMPONENT = DEFAULT_SOA_INDEX_COMPONENT
 MANIFEST_REL = Path("s4_manifest.json")
 WATER_TYPE_REL = Path("phys/noahmp/src/WaterVarType.F90")
 
@@ -66,7 +73,7 @@
 LIVE_INDEX_REFERENCE_RE = re.compile(
     r"\bwater_soa[ \t]*%[ \t]*(?:flux|state|param)[ \t]*%[ \t]*"
     r"[A-Za-z][A-Za-z0-9_]*[ \t]*\([ \t]*noahmp[ \t]*%[ \t]*"
-    r"config[ \t]*%[ \t]*domain[ \t]*%[ \t]*GridIndexI[ \t]*\)",
+    r"config[ \t]*%[ \t]*domain[ \t]*%[ \t]*(?:GridIndexI|ColumnIndex)[ \t]*\)",
     re.IGNORECASE,
 )
 ANY_SOA_USE_RE = re.compile(
@@ -123,7 +130,7 @@
 )
 CAPTURE_STATEMENT_RE = re.compile(
     r"^soa_icol_[ \t]*=[ \t]*noahmp[ \t]*%[ \t]*config[ \t]*%[ \t]*"
-    r"domain[ \t]*%[ \t]*GridIndexI$",
+    r"domain[ \t]*%[ \t]*(?P<index>GridIndexI|ColumnIndex)$",
     re.IGNORECASE,
 )
 CAPTURE_ANY_RE = re.compile(r"^soa_icol_[ \t]*=", re.IGNORECASE)
@@ -190,6 +197,13 @@
     return hashlib.sha256(data).hexdigest()
 
 
+def is_expected_capture(code: str) -> bool:
+    match = CAPTURE_STATEMENT_RE.fullmatch(code)
+    return bool(
+        match and match.group("index").lower() == SOA_INDEX_COMPONENT.lower()
+    )
+
+
 def code_before_comment(line: str) -> str:
     """Return Fortran code before a comment, respecting quoted literals."""
     result: list[str] = []
@@ -477,7 +491,7 @@
     captures = [
         statement
         for statement in capture_any
-        if CAPTURE_STATEMENT_RE.fullmatch(statement.code)
+        if is_expected_capture(statement.code)
     ]
     proc_label = f"{source_label}:{procedure.name}"
     if len(declarations) != 1:
@@ -488,7 +502,7 @@
     if len(capture_any) != 1 or len(captures) != 1:
         raise GenerationError(
             f"{proc_label}: existing soa_icol_ captures={len(capture_any)}, "
-            "expected one exact noahmp GridIndexI capture"
+            f"expected one exact noahmp {SOA_INDEX_COMPONENT} capture"
         )
     executable = [
         statement
@@ -599,7 +613,7 @@
         )
         capture = (
             f"{executable_indent.group(0) if executable_indent else ''}"
-            f"soa_icol_ = noahmp%config%domain%GridIndexI{newline}"
+            f"soa_icol_ = noahmp%config%domain%{SOA_INDEX_COMPONENT}{newline}"
         )
         insertions.setdefault(declaration_insertion, []).append(declaration)
         insertions.setdefault(first_executable.start, []).append(capture)
@@ -751,7 +765,7 @@
         )
     if LIVE_INDEX_REFERENCE_RE.search(transformed):
         raise GenerationError(
-            f"{source_label}: converted water reference uses live GridIndexI"
+            f"{source_label}: converted water reference uses a live index"
         )
     if captures_added + captures_reused != len(procedures):
         raise GenerationError(
@@ -841,8 +855,8 @@
     return {
         "schema_version": 1,
         "conversion": "s4_water_scalars_local_capture",
-        "source_tree": "s3v2_tree",
-        "output_tree": "s4_tree",
+        "source_tree": SOURCE_TREE.name,
+        "output_tree": OUTPUT_TREE.name,
         "component_inventory": {
             "scalar_fields": sum(
                 not component.is_array for component in components.values()
@@ -946,8 +960,9 @@
 
     inventory_summary = manifest["component_inventory"]
     assert isinstance(inventory_summary, dict)
-    print("S4_GENERATE_SOURCE=./s3v2_tree")
-    print("S4_GENERATE_OUTPUT=./s4_tree")
+    print(f"S4_GENERATE_SOURCE={SOURCE_TREE}")
+    print(f"S4_GENERATE_OUTPUT={OUTPUT_TREE}")
+    print(f"S4_GENERATE_SOA_INDEX_COMPONENT={SOA_INDEX_COMPONENT}")
     print(f"S4_GENERATE_FILES={totals['files']}")
     print(f"S4_GENERATE_SCALAR_FIELDS={inventory_summary['scalar_fields']}")
     print(f"S4_GENERATE_ARRAY_FIELDS={inventory_summary['array_fields']}")
@@ -960,12 +975,20 @@
     print(f"S4_GENERATE_LOCAL_CAPTURES_ADDED={totals['local_captures_added']}")
     print(f"S4_GENERATE_LOCAL_CAPTURES_REUSED={totals['local_captures_reused']}")
     print(f"S4_GENERATE_USES_ADDED={totals['uses_added']}")
-    print("S4_GENERATE_MANIFEST=./s4_tree/s4_manifest.json")
+    print(f"S4_GENERATE_MANIFEST={OUTPUT_TREE / MANIFEST_REL}")
     print("S4_GENERATE_STATUS=PASS")
     return 0
 
 
+def configure(options: StageOptions) -> None:
+    global SOURCE_TREE, OUTPUT_TREE, SOA_INDEX_COMPONENT
+    SOURCE_TREE = options.source_tree
+    OUTPUT_TREE = options.output_tree
+    SOA_INDEX_COMPONENT = options.soa_index_component
+
+
 def main() -> int:
+    configure(parse_stage_options(__doc__, SOURCE_TREE, OUTPUT_TREE))
     try:
         return generate()
     except (OSError, UnicodeError, GenerationError) as exc:
--- a/diagnostics/noahmp_standalone/soa_c10/generate_s5_energy.py
+++ b/diagnostics/noahmp_standalone/soa_c10/generate_s5_energy.py
@@ -13,10 +13,17 @@
 from dataclasses import dataclass
 from pathlib import Path
 
+from soa_generator_options import (
+    DEFAULT_SOA_INDEX_COMPONENT,
+    StageOptions,
+    parse_stage_options,
+)
+
 
 SCRIPT_DIR = Path(__file__).resolve().parent
 SOURCE_TREE = SCRIPT_DIR / "s4_tree"
 OUTPUT_TREE = SCRIPT_DIR / "s5_tree"
+SOA_INDEX_COMPONENT = DEFAULT_SOA_INDEX_COMPONENT
 MANIFEST_REL = Path("s5_manifest.json")
 ENERGY_TYPE_REL = Path("phys/noahmp/src/EnergyVarType.F90")
 
@@ -66,7 +73,7 @@
 LIVE_INDEX_REFERENCE_RE = re.compile(
     r"\benergy_soa[ \t]*%[ \t]*(?:flux|state|param)[ \t]*%[ \t]*"
     r"[A-Za-z][A-Za-z0-9_]*[ \t]*\([ \t]*noahmp[ \t]*%[ \t]*"
-    r"config[ \t]*%[ \t]*domain[ \t]*%[ \t]*GridIndexI[ \t]*\)",
+    r"config[ \t]*%[ \t]*domain[ \t]*%[ \t]*(?:GridIndexI|ColumnIndex)[ \t]*\)",
     re.IGNORECASE,
 )
 ANY_SOA_USE_RE = re.compile(
@@ -123,7 +130,7 @@
 )
 CAPTURE_STATEMENT_RE = re.compile(
     r"^soa_icol_[ \t]*=[ \t]*noahmp[ \t]*%[ \t]*config[ \t]*%[ \t]*"
-    r"domain[ \t]*%[ \t]*GridIndexI$",
+    r"domain[ \t]*%[ \t]*(?P<index>GridIndexI|ColumnIndex)$",
     re.IGNORECASE,
 )
 CAPTURE_ANY_RE = re.compile(r"^soa_icol_[ \t]*=", re.IGNORECASE)
@@ -190,6 +197,13 @@
     return hashlib.sha256(data).hexdigest()
 
 
+def is_expected_capture(code: str) -> bool:
+    match = CAPTURE_STATEMENT_RE.fullmatch(code)
+    return bool(
+        match and match.group("index").lower() == SOA_INDEX_COMPONENT.lower()
+    )
+
+
 def code_before_comment(line: str) -> str:
     """Return Fortran code before a comment, respecting quoted literals."""
     result: list[str] = []
@@ -477,7 +491,7 @@
     captures = [
         statement
         for statement in capture_any
-        if CAPTURE_STATEMENT_RE.fullmatch(statement.code)
+        if is_expected_capture(statement.code)
     ]
     proc_label = f"{source_label}:{procedure.name}"
     if len(declarations) != 1:
@@ -488,7 +502,7 @@
     if len(capture_any) != 1 or len(captures) != 1:
         raise GenerationError(
             f"{proc_label}: existing soa_icol_ captures={len(capture_any)}, "
-            "expected one exact noahmp GridIndexI capture"
+            f"expected one exact noahmp {SOA_INDEX_COMPONENT} capture"
         )
     executable = [
         statement
@@ -599,7 +613,7 @@
         )
         capture = (
             f"{executable_indent.group(0) if executable_indent else ''}"
-            f"soa_icol_ = noahmp%config%domain%GridIndexI{newline}"
+            f"soa_icol_ = noahmp%config%domain%{SOA_INDEX_COMPONENT}{newline}"
         )
         insertions.setdefault(declaration_insertion, []).append(declaration)
         insertions.setdefault(first_executable.start, []).append(capture)
@@ -751,7 +765,7 @@
         )
     if LIVE_INDEX_REFERENCE_RE.search(transformed):
         raise GenerationError(
-            f"{source_label}: converted energy reference uses live GridIndexI"
+            f"{source_label}: converted energy reference uses a live index"
         )
     if captures_added + captures_reused != len(procedures):
         raise GenerationError(
@@ -841,8 +855,8 @@
     return {
         "schema_version": 1,
         "conversion": "s5_energy_scalars_local_capture",
-        "source_tree": "s4_tree",
-        "output_tree": "s5_tree",
+        "source_tree": SOURCE_TREE.name,
+        "output_tree": OUTPUT_TREE.name,
         "component_inventory": {
             "scalar_fields": sum(
                 not component.is_array for component in components.values()
@@ -946,8 +960,9 @@
 
     inventory_summary = manifest["component_inventory"]
     assert isinstance(inventory_summary, dict)
-    print("S5_GENERATE_SOURCE=./s4_tree")
-    print("S5_GENERATE_OUTPUT=./s5_tree")
+    print(f"S5_GENERATE_SOURCE={SOURCE_TREE}")
+    print(f"S5_GENERATE_OUTPUT={OUTPUT_TREE}")
+    print(f"S5_GENERATE_SOA_INDEX_COMPONENT={SOA_INDEX_COMPONENT}")
     print(f"S5_GENERATE_FILES={totals['files']}")
     print(f"S5_GENERATE_SCALAR_FIELDS={inventory_summary['scalar_fields']}")
     print(f"S5_GENERATE_ARRAY_FIELDS={inventory_summary['array_fields']}")
@@ -960,12 +975,20 @@
     print(f"S5_GENERATE_LOCAL_CAPTURES_ADDED={totals['local_captures_added']}")
     print(f"S5_GENERATE_LOCAL_CAPTURES_REUSED={totals['local_captures_reused']}")
     print(f"S5_GENERATE_USES_ADDED={totals['uses_added']}")
-    print("S5_GENERATE_MANIFEST=./s5_tree/s5_manifest.json")
+    print(f"S5_GENERATE_MANIFEST={OUTPUT_TREE / MANIFEST_REL}")
     print("S5_GENERATE_STATUS=PASS")
     return 0
 
 
+def configure(options: StageOptions) -> None:
+    global SOURCE_TREE, OUTPUT_TREE, SOA_INDEX_COMPONENT
+    SOURCE_TREE = options.source_tree
+    OUTPUT_TREE = options.output_tree
+    SOA_INDEX_COMPONENT = options.soa_index_component
+
+
 def main() -> int:
+    configure(parse_stage_options(__doc__, SOURCE_TREE, OUTPUT_TREE))
     try:
         return generate()
     except (OSError, UnicodeError, GenerationError) as exc:
--- a/diagnostics/noahmp_standalone/soa_c10/generate_s6_biochem.py
+++ b/diagnostics/noahmp_standalone/soa_c10/generate_s6_biochem.py
@@ -14,10 +14,17 @@
 from dataclasses import dataclass
 from pathlib import Path
 
+from soa_generator_options import (
+    DEFAULT_SOA_INDEX_COMPONENT,
+    StageOptions,
+    parse_stage_options,
+)
+
 
 SCRIPT_DIR = Path(__file__).resolve().parent
 SOURCE_TREE = SCRIPT_DIR / "s5_tree"
 OUTPUT_TREE = SCRIPT_DIR / "s6_tree"
+SOA_INDEX_COMPONENT = DEFAULT_SOA_INDEX_COMPONENT
 MANIFEST_REL = Path("s6_manifest.json")
 TYPE_REL = Path("phys/noahmp/src/BiochemVarType.F90")
 
@@ -121,7 +128,7 @@
 )
 CAPTURE_STATEMENT_RE = re.compile(
     r"^soa_icol_[ \t]*=[ \t]*noahmp[ \t]*%[ \t]*config[ \t]*%[ \t]*"
-    r"domain[ \t]*%[ \t]*GridIndexI$",
+    r"domain[ \t]*%[ \t]*(?P<index>GridIndexI|ColumnIndex)$",
     re.IGNORECASE,
 )
 CAPTURE_ANY_RE = re.compile(r"^soa_icol_[ \t]*=", re.IGNORECASE)
@@ -185,6 +192,13 @@
     return hashlib.sha256(data).hexdigest()
 
 
+def is_expected_capture(code: str) -> bool:
+    match = CAPTURE_STATEMENT_RE.fullmatch(code)
+    return bool(
+        match and match.group("index").lower() == SOA_INDEX_COMPONENT.lower()
+    )
+
+
 def mask_fortran(line: str) -> str:
     """Mask comments and quoted literals while retaining source positions."""
     chars = list(line)
@@ -531,7 +545,7 @@
     captures = [
         statement
         for statement in capture_any
-        if CAPTURE_STATEMENT_RE.fullmatch(statement.code)
+        if is_expected_capture(statement.code)
     ]
     proc_label = f"{source_label}:{procedure.name}"
     if len(declarations) != 1:
@@ -632,7 +646,7 @@
         )
         capture = (
             f"{executable_indent.group(0) if executable_indent else ''}"
-            f"soa_icol_ = noahmp%config%domain%GridIndexI{newline}"
+            f"soa_icol_ = noahmp%config%domain%{SOA_INDEX_COMPONENT}{newline}"
         )
         insertions.setdefault(declaration_insertion, []).append(declaration)
         insertions.setdefault(first_executable.start, []).append(capture)
@@ -1154,6 +1168,7 @@
     assert isinstance(inventory_summary, dict)
     print(f"S{STEP}_GENERATE_SOURCE=./{SOURCE_TREE.name}")
     print(f"S{STEP}_GENERATE_OUTPUT=./{OUTPUT_TREE.name}")
+    print(f"S{STEP}_GENERATE_SOA_INDEX_COMPONENT={SOA_INDEX_COMPONENT}")
     print(f"S{STEP}_GENERATE_FILES={totals['files']}")
     print(f"S{STEP}_GENERATE_SCALAR_FIELDS={inventory_summary['scalar_fields']}")
     print(f"S{STEP}_GENERATE_ARRAY_FIELDS={inventory_summary['array_fields']}")
@@ -1171,7 +1186,15 @@
     return 0
 
 
+def configure(options: StageOptions) -> None:
+    global SOURCE_TREE, OUTPUT_TREE, SOA_INDEX_COMPONENT
+    SOURCE_TREE = options.source_tree
+    OUTPUT_TREE = options.output_tree
+    SOA_INDEX_COMPONENT = options.soa_index_component
+
+
 def main() -> int:
+    configure(parse_stage_options(__doc__, SOURCE_TREE, OUTPUT_TREE))
     try:
         return generate()
     except (OSError, UnicodeError, GenerationError) as exc:
--- a/diagnostics/noahmp_standalone/soa_c10/generate_s7_config.py
+++ b/diagnostics/noahmp_standalone/soa_c10/generate_s7_config.py
@@ -14,10 +14,17 @@
 from dataclasses import dataclass
 from pathlib import Path
 
+from soa_generator_options import (
+    DEFAULT_SOA_INDEX_COMPONENT,
+    StageOptions,
+    parse_stage_options,
+)
+
 
 SCRIPT_DIR = Path(__file__).resolve().parent
 SOURCE_TREE = SCRIPT_DIR / "s6_tree"
 OUTPUT_TREE = SCRIPT_DIR / "s7_tree"
+SOA_INDEX_COMPONENT = DEFAULT_SOA_INDEX_COMPONENT
 MANIFEST_REL = Path("s7_manifest.json")
 TYPE_REL = Path("phys/noahmp/src/ConfigVarType.F90")
 SPECIAL_CAPTURE_REL = Path(
@@ -125,12 +132,13 @@
 )
 CAPTURE_STATEMENT_RE = re.compile(
     r"^soa_icol_[ \t]*=[ \t]*noahmp[ \t]*%[ \t]*config[ \t]*%[ \t]*"
-    r"domain[ \t]*%[ \t]*GridIndexI$",
+    r"domain[ \t]*%[ \t]*(?P<index>GridIndexI|ColumnIndex)$",
     re.IGNORECASE,
 )
 CAPTURE_ANY_RE = re.compile(r"^soa_icol_[ \t]*=", re.IGNORECASE)
 SPECIAL_CAPTURE_STATEMENT_RE = re.compile(
-    r"^soa_icol_[ \t]*=[ \t]*GridIndexI\Z", re.IGNORECASE
+    r"^soa_icol_[ \t]*=[ \t]*(?P<index>GridIndexI|ColumnIndex)\Z",
+    re.IGNORECASE,
 )
 SOA_ICOL_TOKEN_RE = re.compile(r"\bsoa_icol_\b", re.IGNORECASE)
 
@@ -192,6 +200,14 @@
     return hashlib.sha256(data).hexdigest()
 
 
+def is_expected_capture(code: str, special: bool = False) -> bool:
+    pattern = SPECIAL_CAPTURE_STATEMENT_RE if special else CAPTURE_STATEMENT_RE
+    match = pattern.fullmatch(code)
+    return bool(
+        match and match.group("index").lower() == SOA_INDEX_COMPONENT.lower()
+    )
+
+
 def mask_fortran(line: str) -> str:
     """Mask comments and quoted literals while retaining source positions."""
     chars = list(line)
@@ -538,11 +554,11 @@
     captures = [
         statement
         for statement in capture_any
-        if CAPTURE_STATEMENT_RE.fullmatch(statement.code)
+        if is_expected_capture(statement.code)
         or (
             source_label == SPECIAL_CAPTURE_REL.as_posix()
             and procedure.name.lower() == "configvarintransfer"
-            and SPECIAL_CAPTURE_STATEMENT_RE.fullmatch(statement.code)
+            and is_expected_capture(statement.code, special=True)
         )
     ]
     proc_label = f"{source_label}:{procedure.name}"
@@ -644,7 +660,7 @@
         )
         capture = (
             f"{executable_indent.group(0) if executable_indent else ''}"
-            f"soa_icol_ = noahmp%config%domain%GridIndexI{newline}"
+            f"soa_icol_ = noahmp%config%domain%{SOA_INDEX_COMPONENT}{newline}"
         )
         insertions.setdefault(declaration_insertion, []).append(declaration)
         insertions.setdefault(first_executable.start, []).append(capture)
@@ -1166,6 +1182,7 @@
     assert isinstance(inventory_summary, dict)
     print(f"S{STEP}_GENERATE_SOURCE=./{SOURCE_TREE.name}")
     print(f"S{STEP}_GENERATE_OUTPUT=./{OUTPUT_TREE.name}")
+    print(f"S{STEP}_GENERATE_SOA_INDEX_COMPONENT={SOA_INDEX_COMPONENT}")
     print(f"S{STEP}_GENERATE_FILES={totals['files']}")
     print(f"S{STEP}_GENERATE_SCALAR_FIELDS={inventory_summary['scalar_fields']}")
     print(f"S{STEP}_GENERATE_ARRAY_FIELDS={inventory_summary['array_fields']}")
@@ -1183,7 +1200,16 @@
     return 0
 
 
+def configure(options: StageOptions) -> None:
+    global SOURCE_TREE, OUTPUT_TREE, SOA_INDEX_COMPONENT, EXPECTED_SCALAR_FIELDS
+    SOURCE_TREE = options.source_tree
+    OUTPUT_TREE = options.output_tree
+    SOA_INDEX_COMPONENT = options.soa_index_component
+    EXPECTED_SCALAR_FIELDS = 78 + int(SOA_INDEX_COMPONENT.lower() == "columnindex")
+
+
 def main() -> int:
+    configure(parse_stage_options(__doc__, SOURCE_TREE, OUTPUT_TREE))
     try:
         return generate()
     except (OSError, UnicodeError, GenerationError) as exc:
--- a/diagnostics/noahmp_standalone/soa_c10/generate_s8_energy.py
+++ b/diagnostics/noahmp_standalone/soa_c10/generate_s8_energy.py
@@ -14,10 +14,17 @@
 from dataclasses import dataclass
 from pathlib import Path
 
+from soa_generator_options import (
+    DEFAULT_SOA_INDEX_COMPONENT,
+    StageOptions,
+    parse_stage_options,
+)
+
 
 SCRIPT_DIR = Path(__file__).resolve().parent
 SOURCE_TREE = SCRIPT_DIR / "s7_tree"
 OUTPUT_TREE = SCRIPT_DIR / "s8_tree"
+SOA_INDEX_COMPONENT = DEFAULT_SOA_INDEX_COMPONENT
 MANIFEST_REL = Path("s8_manifest.json")
 TYPE_REL = Path("phys/noahmp/src/EnergyVarType.F90")
 
@@ -124,7 +131,7 @@
 )
 CAPTURE_STATEMENT_RE = re.compile(
     r"^soa_icol_[ \t]*=[ \t]*noahmp[ \t]*%[ \t]*config[ \t]*%[ \t]*"
-    r"domain[ \t]*%[ \t]*GridIndexI$",
+    r"domain[ \t]*%[ \t]*(?P<index>GridIndexI|ColumnIndex)$",
     re.IGNORECASE,
 )
 CAPTURE_ANY_RE = re.compile(r"^soa_icol_[ \t]*=", re.IGNORECASE)
@@ -188,6 +195,13 @@
     return hashlib.sha256(data).hexdigest()
 
 
+def is_expected_capture(code: str) -> bool:
+    match = CAPTURE_STATEMENT_RE.fullmatch(code)
+    return bool(
+        match and match.group("index").lower() == SOA_INDEX_COMPONENT.lower()
+    )
+
+
 def mask_fortran(line: str) -> str:
     """Mask comments and quoted literals while retaining source positions."""
     chars = list(line)
@@ -534,7 +548,7 @@
     captures = [
         statement
         for statement in capture_any
-        if CAPTURE_STATEMENT_RE.fullmatch(statement.code)
+        if is_expected_capture(statement.code)
     ]
     proc_label = f"{source_label}:{procedure.name}"
     if len(declarations) != 1:
@@ -635,7 +649,7 @@
         )
         capture = (
             f"{executable_indent.group(0) if executable_indent else ''}"
-            f"soa_icol_ = noahmp%config%domain%GridIndexI{newline}"
+            f"soa_icol_ = noahmp%config%domain%{SOA_INDEX_COMPONENT}{newline}"
         )
         insertions.setdefault(declaration_insertion, []).append(declaration)
         insertions.setdefault(first_executable.start, []).append(capture)
@@ -1157,6 +1171,7 @@
     assert isinstance(inventory_summary, dict)
     print(f"S{STEP}_GENERATE_SOURCE=./{SOURCE_TREE.name}")
     print(f"S{STEP}_GENERATE_OUTPUT=./{OUTPUT_TREE.name}")
+    print(f"S{STEP}_GENERATE_SOA_INDEX_COMPONENT={SOA_INDEX_COMPONENT}")
     print(f"S{STEP}_GENERATE_FILES={totals['files']}")
     print(f"S{STEP}_GENERATE_SCALAR_FIELDS={inventory_summary['scalar_fields']}")
     print(f"S{STEP}_GENERATE_ARRAY_FIELDS={inventory_summary['array_fields']}")
@@ -1174,7 +1189,15 @@
     return 0
 
 
+def configure(options: StageOptions) -> None:
+    global SOURCE_TREE, OUTPUT_TREE, SOA_INDEX_COMPONENT
+    SOURCE_TREE = options.source_tree
+    OUTPUT_TREE = options.output_tree
+    SOA_INDEX_COMPONENT = options.soa_index_component
+
+
 def main() -> int:
+    configure(parse_stage_options(__doc__, SOURCE_TREE, OUTPUT_TREE))
     try:
         return generate()
     except (OSError, UnicodeError, GenerationError) as exc:
--- a/diagnostics/noahmp_standalone/soa_c10/generate_s9_water.py
+++ b/diagnostics/noahmp_standalone/soa_c10/generate_s9_water.py
@@ -14,10 +14,17 @@
 from dataclasses import dataclass
 from pathlib import Path
 
+from soa_generator_options import (
+    DEFAULT_SOA_INDEX_COMPONENT,
+    StageOptions,
+    parse_stage_options,
+)
+
 
 SCRIPT_DIR = Path(__file__).resolve().parent
 SOURCE_TREE = SCRIPT_DIR / "s8_tree"
 OUTPUT_TREE = SCRIPT_DIR / "s9_tree"
+SOA_INDEX_COMPONENT = DEFAULT_SOA_INDEX_COMPONENT
 MANIFEST_REL = Path("s9_manifest.json")
 TYPE_REL = Path("phys/noahmp/src/WaterVarType.F90")
 
@@ -124,7 +131,7 @@
 )
 CAPTURE_STATEMENT_RE = re.compile(
     r"^soa_icol_[ \t]*=[ \t]*noahmp[ \t]*%[ \t]*config[ \t]*%[ \t]*"
-    r"domain[ \t]*%[ \t]*GridIndexI$",
+    r"domain[ \t]*%[ \t]*(?P<index>GridIndexI|ColumnIndex)$",
     re.IGNORECASE,
 )
 CAPTURE_ANY_RE = re.compile(r"^soa_icol_[ \t]*=", re.IGNORECASE)
@@ -188,6 +195,13 @@
     return hashlib.sha256(data).hexdigest()
 
 
+def is_expected_capture(code: str) -> bool:
+    match = CAPTURE_STATEMENT_RE.fullmatch(code)
+    return bool(
+        match and match.group("index").lower() == SOA_INDEX_COMPONENT.lower()
+    )
+
+
 def mask_fortran(line: str) -> str:
     """Mask comments and quoted literals while retaining source positions."""
     chars = list(line)
@@ -534,7 +548,7 @@
     captures = [
         statement
         for statement in capture_any
-        if CAPTURE_STATEMENT_RE.fullmatch(statement.code)
+        if is_expected_capture(statement.code)
     ]
     proc_label = f"{source_label}:{procedure.name}"
     if len(declarations) != 1:
@@ -635,7 +649,7 @@
         )
         capture = (
             f"{executable_indent.group(0) if executable_indent else ''}"
-            f"soa_icol_ = noahmp%config%domain%GridIndexI{newline}"
+            f"soa_icol_ = noahmp%config%domain%{SOA_INDEX_COMPONENT}{newline}"
         )
         insertions.setdefault(declaration_insertion, []).append(declaration)
         insertions.setdefault(first_executable.start, []).append(capture)
@@ -1157,6 +1171,7 @@
     assert isinstance(inventory_summary, dict)
     print(f"S{STEP}_GENERATE_SOURCE=./{SOURCE_TREE.name}")
     print(f"S{STEP}_GENERATE_OUTPUT=./{OUTPUT_TREE.name}")
+    print(f"S{STEP}_GENERATE_SOA_INDEX_COMPONENT={SOA_INDEX_COMPONENT}")
     print(f"S{STEP}_GENERATE_FILES={totals['files']}")
     print(f"S{STEP}_GENERATE_SCALAR_FIELDS={inventory_summary['scalar_fields']}")
     print(f"S{STEP}_GENERATE_ARRAY_FIELDS={inventory_summary['array_fields']}")
@@ -1174,7 +1189,15 @@
     return 0
 
 
+def configure(options: StageOptions) -> None:
+    global SOURCE_TREE, OUTPUT_TREE, SOA_INDEX_COMPONENT
+    SOURCE_TREE = options.source_tree
+    OUTPUT_TREE = options.output_tree
+    SOA_INDEX_COMPONENT = options.soa_index_component
+
+
 def main() -> int:
+    configure(parse_stage_options(__doc__, SOURCE_TREE, OUTPUT_TREE))
     try:
         return generate()
     except (OSError, UnicodeError, GenerationError) as exc:
diff --git a/diagnostics/noahmp_standalone/soa_c10/setup_c0b.sh b/diagnostics/noahmp_standalone/soa_c10/setup_c0b.sh
index 4eb8877f1a38f0e372fbc0eea311936be535c9a1..d230b94577fc9eb260a95452d00850f28b6db36f
--- a/diagnostics/noahmp_standalone/soa_c10/setup_c0b.sh
+++ b/diagnostics/noahmp_standalone/soa_c10/setup_c0b.sh
@@ -3,8 +3,49 @@
 
 readonly script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
 readonly proj_dir="/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone"
-readonly project_dir="$script_dir/c0b_project"
-readonly tree_dir="$script_dir/c0b_tree"
+project_dir="$script_dir/c0b_project"
+tree_dir="$script_dir/c0b_tree"
+soa_index_component="GridIndexI"
+index_manifest="$script_dir/c0b_index_manifest.json"
+
+while (($#)); do
+  case "$1" in
+    --project-dir)
+      (($# >= 2)) || { echo "C0B setup failed: --project-dir needs a value" >&2; exit 1; }
+      project_dir="$2"
+      shift 2
+      ;;
+    --tree-dir)
+      (($# >= 2)) || { echo "C0B setup failed: --tree-dir needs a value" >&2; exit 1; }
+      tree_dir="$2"
+      shift 2
+      ;;
+    --soa-index-component)
+      (($# >= 2)) || { echo "C0B setup failed: --soa-index-component needs a value" >&2; exit 1; }
+      soa_index_component="$2"
+      shift 2
+      ;;
+    --index-manifest)
+      (($# >= 2)) || { echo "C0B setup failed: --index-manifest needs a value" >&2; exit 1; }
+      index_manifest="$2"
+      shift 2
+      ;;
+    *)
+      echo "C0B setup failed: unsupported argument: $1" >&2
+      exit 1
+      ;;
+  esac
+done
+
+case "$soa_index_component" in
+  GridIndexI|ColumnIndex) ;;
+  *)
+    echo "C0B setup failed: unsupported SoA index component: $soa_index_component" >&2
+    exit 1
+    ;;
+esac
+
+readonly project_dir tree_dir soa_index_component index_manifest
 readonly harness="$project_dir/src/noahmp_c6_gpu.F90"
 readonly -a soa_modules=(
   ForcingSoaVarType.F90
@@ -72,6 +113,14 @@
     fail "copied SoA module differs: $module"
 done
 
+python3 "$script_dir/configure_c0b_index.py" \
+  --tree "$tree_dir" \
+  --project "$project_dir" \
+  --manifest "$index_manifest" \
+  --soa-index-component "$soa_index_component"
+
 echo "C0B_PROJECT=$project_dir"
 echo "C0B_TREE=$tree_dir"
+echo "C0B_SOA_INDEX_COMPONENT=$soa_index_component"
+echo "C0B_INDEX_MANIFEST=$index_manifest"
 echo "C0B_SETUP_STATUS=PASS"
--- /dev/null
+++ b/diagnostics/noahmp_standalone/soa_c10/soa_generator_options.py
@@ -0,0 +1,57 @@
+#!/usr/bin/env python3
+"""Shared command-line options for the staged Noah-MP SoA generators."""
+
+from __future__ import annotations
+
+import argparse
+from dataclasses import dataclass
+from pathlib import Path
+from typing import Sequence
+
+
+DEFAULT_SOA_INDEX_COMPONENT = "GridIndexI"
+SOA_INDEX_COMPONENTS = ("GridIndexI", "ColumnIndex")
+
+
+@dataclass(frozen=True)
+class StageOptions:
+    source_tree: Path
+    output_tree: Path
+    soa_index_component: str
+
+
+def parse_stage_options(
+    description: str | None,
+    default_source: Path,
+    default_output: Path,
+    argv: Sequence[str] | None = None,
+) -> StageOptions:
+    """Parse safe path overrides and the generated SoA subscript component."""
+    parser = argparse.ArgumentParser(description=description)
+    parser.add_argument(
+        "--source-tree",
+        type=Path,
+        default=default_source,
+        help=f"input stage tree (default: {default_source})",
+    )
+    parser.add_argument(
+        "--output-tree",
+        type=Path,
+        default=default_output,
+        help=f"output stage tree (default: {default_output})",
+    )
+    parser.add_argument(
+        "--soa-index-component",
+        choices=SOA_INDEX_COMPONENTS,
+        default=DEFAULT_SOA_INDEX_COMPONENT,
+        help=(
+            "ConfigVarType domain component used for generated SoA subscripts; "
+            "the default preserves the accepted standalone GridIndexI form"
+        ),
+    )
+    args = parser.parse_args(argv)
+    return StageOptions(
+        source_tree=args.source_tree.resolve(),
+        output_tree=args.output_tree.resolve(),
+        soa_index_component=args.soa_index_component,
+    )
--- /dev/null
+++ b/diagnostics/noahmp_standalone/soa_c10/configure_c0b_index.py
@@ -0,0 +1,261 @@
+#!/usr/bin/env python3
+"""Apply the parameterized packed-column index overlay to a fresh C0B copy."""
+
+from __future__ import annotations
+
+import argparse
+import hashlib
+import json
+import sys
+from dataclasses import dataclass
+from pathlib import Path
+
+from soa_generator_options import DEFAULT_SOA_INDEX_COMPONENT, SOA_INDEX_COMPONENTS
+
+
+class OverlayError(RuntimeError):
+    """The requested overlay is unsafe or an exact source anchor drifted."""
+
+
+@dataclass(frozen=True)
+class Edit:
+    relative_path: str
+    old: str
+    new: str
+    edit_class: str
+    project_file: bool = False
+
+
+TREE_EDITS = (
+    Edit(
+        "phys/noahmp/src/ConfigVarType.F90",
+        "    integer                :: GridIndexI                  ! model grid index in x-direction\n",
+        "    integer                :: GridIndexI                  ! model grid index in x-direction\n"
+        "    integer                :: ColumnIndex                 ! packed Structure-of-Arrays column index\n",
+        "config_domain_field",
+    ),
+    Edit(
+        "phys/noahmp/src/ConfigSoaVarType.F90",
+        "    logical, allocatable :: FlagSoilProcess(:)  ! flag to determine if calculating soil processes\n",
+        "    logical, allocatable :: FlagSoilProcess(:)  ! flag to determine if calculating soil processes\n"
+        "    integer, allocatable :: ColumnIndex(:)  ! packed Structure-of-Arrays column index\n",
+        "config_soa_field",
+    ),
+    Edit(
+        "phys/noahmp/src/SoaAllocMod.F90",
+        "    allocate(config_soa%domain%FlagSoilProcess(ncol))\n",
+        "    allocate(config_soa%domain%FlagSoilProcess(ncol))\n"
+        "    allocate(config_soa%domain%ColumnIndex(ncol))\n",
+        "config_soa_field",
+    ),
+    Edit(
+        "phys/noahmp/src/SoaAllocMod.F90",
+        "    if (allocated(config_soa%domain%FlagSoilProcess)) then\n"
+        "      deallocate(config_soa%domain%FlagSoilProcess)\n"
+        "    end if\n",
+        "    if (allocated(config_soa%domain%FlagSoilProcess)) then\n"
+        "      deallocate(config_soa%domain%FlagSoilProcess)\n"
+        "    end if\n"
+        "    if (allocated(config_soa%domain%ColumnIndex)) then\n"
+        "      deallocate(config_soa%domain%ColumnIndex)\n"
+        "    end if\n",
+        "config_soa_field",
+    ),
+    Edit(
+        "phys/noahmp/drivers/hrldas/ConfigVarInTransferMod.F90",
+        "  subroutine ConfigVarInTransfer(noahmp, NoahmpIO, GridIndexI, GridIndexJ, IndicatorIceSfc, status, parameters)\n",
+        "  subroutine ConfigVarInTransfer(noahmp, NoahmpIO, ColumnIndex, GridIndexI, GridIndexJ, &\n"
+        "                                 IndicatorIceSfc, status, parameters)\n",
+        "transfer_column_dummy",
+    ),
+    Edit(
+        "phys/noahmp/drivers/hrldas/ConfigVarInTransferMod.F90",
+        "    integer,              intent(in)    :: GridIndexI, GridIndexJ, IndicatorIceSfc\n",
+        "    integer,              intent(in)    :: ColumnIndex, GridIndexI, GridIndexJ, IndicatorIceSfc\n",
+        "transfer_column_dummy",
+    ),
+    Edit(
+        "phys/noahmp/drivers/hrldas/ConfigVarInTransferMod.F90",
+        "    noahmp%config%domain%GridIndexI                  = GridIndexI\n",
+        "    noahmp%config%domain%ColumnIndex                 = ColumnIndex\n"
+        "    noahmp%config%domain%GridIndexI                  = GridIndexI\n",
+        "transfer_column_dummy",
+    ),
+    Edit(
+        "phys/noahmp/drivers/hrldas/NoahmpDriverMainMod.F90",
+        "    call ConfigVarInitDefault(noahmp)\n"
+        "    call ConfigVarInTransfer(noahmp, io, grid_i, grid_j, 0, status, parameters)\n",
+        "    noahmp%config%domain%ColumnIndex = grid_i\n"
+        "    call ConfigVarInitDefault(noahmp)\n"
+        "    call ConfigVarInTransfer(noahmp, io, grid_i, grid_i, grid_j, 0, status, parameters)\n",
+        "legacy_driver_column_init",
+    ),
+)
+
+
+PROJECT_C6_INIT_OLD = (
+    "    call NoahmpStatusClear(status)\n"
+    "    call ConfigVarInitDefault(noahmp)\n"
+    "    call ConfigVarInTransfer(noahmp, io, grid_i, grid_j, 0, status, parameters)\n"
+)
+PROJECT_GUARD_OLD = (
+    "    call NoahmpStatusClear(column_status)\n"
+    "    call ConfigVarInitDefault(noahmp)\n"
+    "    call ConfigVarInTransfer(noahmp, host_io, grid_i, grid_j, 0, column_status, payload)\n"
+)
+
+
+def project_edits(component: str) -> tuple[Edit, ...]:
+    """Build project edits from the pristine source copied by setup_c0b.sh."""
+    if component == "GridIndexI":
+        c6_call = (
+            "    call ConfigVarInTransfer(noahmp, io, grid_i, grid_j, 0, status, parameters)\n"
+        )
+        guard_call = (
+            "    call ConfigVarInTransfer(noahmp, host_io, grid_i, grid_j, 0, column_status, payload)\n"
+        )
+        selected_assignment = "    noahmp%config%domain%GridIndexI = grid_i\n"
+        c5_edits: tuple[Edit, ...] = ()
+    else:
+        c6_call = (
+            "    call ConfigVarInTransfer(noahmp, io, grid_i, grid_i, grid_j, 0, status, parameters)\n"
+        )
+        guard_call = (
+            "    call ConfigVarInTransfer(noahmp, host_io, grid_i, grid_i, grid_j, 0, column_status, payload)\n"
+        )
+        selected_assignment = "    noahmp%config%domain%ColumnIndex = grid_i\n"
+        c5_edits = (
+            Edit(
+                "src/noahmp_c5_gpu.F90",
+                PROJECT_GUARD_OLD,
+                "    call NoahmpStatusClear(column_status)\n"
+                "    noahmp%config%domain%ColumnIndex = grid_i\n"
+                "    noahmp%config%domain%GridIndexI = grid_i\n"
+                "    noahmp%config%domain%GridIndexJ = grid_j\n"
+                "    call ConfigVarInitDefault(noahmp)\n"
+                + guard_call,
+                "c5_pack_column_index",
+                True,
+            ),
+        )
+    return (
+        Edit(
+            "src/StandaloneC6DriverMod.F90",
+            PROJECT_C6_INIT_OLD,
+            "    call NoahmpStatusClear(status)\n\n"
+            "    ! Establish the selected SoA index before any converted routine runs.\n"
+            + selected_assignment
+            + "    noahmp%config%domain%GridIndexI = grid_i\n"
+            + "    noahmp%config%domain%GridIndexJ = grid_j\n\n"
+            + "    call ConfigVarInitDefault(noahmp)\n"
+            + c6_call,
+            "c6_initialize_column_index",
+            True,
+        ),
+        Edit(
+            "src/noahmp_c6_gpu.F90",
+            PROJECT_GUARD_OLD,
+            "    call NoahmpStatusClear(column_status)\n"
+            "    ! The tail guard is another entry point into converted routines.\n"
+            + selected_assignment
+            + "    noahmp%config%domain%GridIndexI = grid_i\n"
+            + "    noahmp%config%domain%GridIndexJ = grid_j\n"
+            + "    call ConfigVarInitDefault(noahmp)\n"
+            + guard_call,
+            "guard_column_index",
+            True,
+        ),
+    ) + c5_edits
+
+
+def sha256(data: bytes) -> str:
+    return hashlib.sha256(data).hexdigest()
+
+
+def apply_edits(root: Path, edits: tuple[Edit, ...]) -> list[dict[str, object]]:
+    records: dict[str, dict[str, object]] = {}
+    for edit in edits:
+        path = root / edit.relative_path
+        if not path.is_file() or path.is_symlink():
+            raise OverlayError(f"missing or unsafe overlay target: {path}")
+        before = path.read_bytes()
+        text = before.decode("utf-8")
+        count = text.count(edit.old)
+        if count != 1:
+            raise OverlayError(
+                f"{edit.relative_path}: anchor count for {edit.edit_class} is {count}, expected 1"
+            )
+        text = text.replace(edit.old, edit.new, 1)
+        after = text.encode("utf-8")
+        path.write_bytes(after)
+        record = records.setdefault(
+            edit.relative_path,
+            {
+                "path": edit.relative_path,
+                "input_sha256": sha256(before),
+                "output_sha256": "",
+                "edit_classes": [],
+            },
+        )
+        record["output_sha256"] = sha256(after)
+        classes = record["edit_classes"]
+        assert isinstance(classes, list)
+        classes.append(edit.edit_class)
+    return [records[key] for key in sorted(records)]
+
+
+def parse_arguments() -> argparse.Namespace:
+    parser = argparse.ArgumentParser(description=__doc__)
+    parser.add_argument("--tree", required=True, type=Path)
+    parser.add_argument("--project", type=Path)
+    parser.add_argument("--manifest", required=True, type=Path)
+    parser.add_argument(
+        "--soa-index-component",
+        choices=SOA_INDEX_COMPONENTS,
+        default=DEFAULT_SOA_INDEX_COMPONENT,
+    )
+    return parser.parse_args()
+
+
+def main() -> int:
+    args = parse_arguments()
+    tree = args.tree.resolve()
+    project = args.project.resolve() if args.project else None
+    manifest = args.manifest.resolve()
+    try:
+        if args.soa_index_component == DEFAULT_SOA_INDEX_COMPONENT:
+            tree_records: list[dict[str, object]] = []
+            project_records: list[dict[str, object]] = []
+        else:
+            tree_records = apply_edits(tree, TREE_EDITS)
+            if project is None:
+                raise OverlayError("ColumnIndex mode requires --project")
+            project_records = apply_edits(project, project_edits(args.soa_index_component))
+        document = {
+            "schema_version": 1,
+            "conversion": "c0b_soa_index_overlay",
+            "soa_index_component": args.soa_index_component,
+            "tree": tree.name,
+            "project": str(project) if project is not None else None,
+            "files": tree_records,
+            "project_files": project_records,
+        }
+        manifest.parent.mkdir(parents=True, exist_ok=True)
+        manifest.write_text(
+            json.dumps(document, indent=2, sort_keys=True) + "\n",
+            encoding="utf-8",
+        )
+    except (OSError, UnicodeError, OverlayError) as exc:
+        print(f"C0B_INDEX_OVERLAY_ERROR={exc}")
+        print("C0B_INDEX_OVERLAY_STATUS=FAIL")
+        return 1
+    print(f"C0B_INDEX_OVERLAY_COMPONENT={args.soa_index_component}")
+    print(f"C0B_INDEX_OVERLAY_TREE_FILES={len(tree_records)}")
+    print(f"C0B_INDEX_OVERLAY_PROJECT_FILES={len(project_records)}")
+    print(f"C0B_INDEX_OVERLAY_MANIFEST={manifest}")
+    print("C0B_INDEX_OVERLAY_STATUS=PASS")
+    return 0
+
+
+if __name__ == "__main__":
+    sys.exit(main())
```

</details>

The C0B overlay/setup literal was:

```text
C0B_INDEX_OVERLAY_COMPONENT=ColumnIndex
C0B_INDEX_OVERLAY_TREE_FILES=5
C0B_INDEX_OVERLAY_PROJECT_FILES=3
C0B_INDEX_OVERLAY_MANIFEST=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/c0bwrf_manifest.json
C0B_INDEX_OVERLAY_STATUS=PASS
C0B_PROJECT=/glade/derecho/scratch/fzhao/tmp/w2a-wrf-project-sHGk0O/c0bwrf_project
C0B_TREE=/glade/u/home/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/c0bwrf_tree
C0B_SOA_INDEX_COMPONENT=ColumnIndex
C0B_INDEX_MANIFEST=/glade/u/home/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/c0bwrf_manifest.json
C0B_SETUP_STATUS=PASS
C0B_RERUN_VS_S1_INPUT_MISMATCHES=0
```

The nine-stage WRF-indexed generation literal was:

```text
S1_GENERATE_SOURCE=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/c0bwrf_tree
S1_GENERATE_OUTPUT=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/s1wrf_tree
S1_GENERATE_SOA_INDEX_COMPONENT=ColumnIndex
S1_GENERATE_FILES=183
S1_GENERATE_REWRITES=132
S1_GENERATE_ASSOCIATE=73
S1_GENERATE_DIRECT=59
S1_GENERATE_FILES_MODIFIED=30
S1_GENERATE_MANIFEST=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/s1wrf_tree/s1_manifest.json
S1_GENERATE_STATUS=PASS
S2_GENERATE_SOURCE=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/s1wrf_tree
S2_GENERATE_OUTPUT=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/s2wrf_tree
S2_GENERATE_SOA_INDEX_COMPONENT=ColumnIndex
S2_GENERATE_FILES=184
S2_GENERATE_SCALAR_FIELDS=117
S2_GENERATE_ARRAY_FIELDS=12
S2_GENERATE_REWRITES=377
S2_GENERATE_ASSOCIATE=211
S2_GENERATE_DIRECT=166
S2_GENERATE_ARRAY_REFERENCES=24
S2_GENERATE_FILES_MODIFIED=14
S2_GENERATE_MANIFEST=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/s2wrf_tree/s2_manifest.json
S2_GENERATE_STATUS=PASS
S3V2_GENERATE_SOURCE=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/s2wrf_tree
S3V2_GENERATE_OUTPUT=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/s3v2wrf_tree
S3V2_GENERATE_SOA_INDEX_COMPONENT=ColumnIndex
S3V2_GENERATE_FILES=185
S3V2_GENERATE_SCALAR_FIELDS=79
S3V2_GENERATE_CONVERTIBLE_SCALAR_FIELDS=76
S3V2_GENERATE_ARRAY_FIELDS=5
S3V2_GENERATE_REWRITES=453
S3V2_GENERATE_ASSOCIATE=313
S3V2_GENERATE_DIRECT=140
S3V2_GENERATE_ARRAY_REFERENCES=81
S3V2_GENERATE_SOURCE_GRIDINDEX_REFERENCES=553
S3V2_GENERATE_FILES_MODIFIED=95
S3V2_GENERATE_PROCEDURES_MODIFIED=98
S3V2_GENERATE_LOCAL_CAPTURES=98
S3V2_GENERATE_MANIFEST=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/s3v2wrf_tree/s3v2_manifest.json
S3V2_GENERATE_STATUS=PASS
S4_GENERATE_SOURCE=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/s3v2wrf_tree
S4_GENERATE_OUTPUT=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/s4wrf_tree
S4_GENERATE_SOA_INDEX_COMPONENT=ColumnIndex
S4_GENERATE_FILES=186
S4_GENERATE_SCALAR_FIELDS=190
S4_GENERATE_ARRAY_FIELDS=59
S4_GENERATE_REWRITES=808
S4_GENERATE_ASSOCIATE=481
S4_GENERATE_DIRECT=327
S4_GENERATE_ARRAY_REFERENCES=381
S4_GENERATE_FILES_MODIFIED=93
S4_GENERATE_PROCEDURES_MODIFIED=96
S4_GENERATE_LOCAL_CAPTURES_ADDED=22
S4_GENERATE_LOCAL_CAPTURES_REUSED=74
S4_GENERATE_USES_ADDED=93
S4_GENERATE_MANIFEST=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/s4wrf_tree/s4_manifest.json
S4_GENERATE_STATUS=PASS
S5_GENERATE_SOURCE=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/s4wrf_tree
S5_GENERATE_OUTPUT=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/s5wrf_tree
S5_GENERATE_SOA_INDEX_COMPONENT=ColumnIndex
S5_GENERATE_FILES=187
S5_GENERATE_SCALAR_FIELDS=213
S5_GENERATE_ARRAY_FIELDS=84
S5_GENERATE_REWRITES=919
S5_GENERATE_ASSOCIATE=582
S5_GENERATE_DIRECT=337
S5_GENERATE_ARRAY_REFERENCES=321
S5_GENERATE_FILES_MODIFIED=57
S5_GENERATE_PROCEDURES_MODIFIED=57
S5_GENERATE_LOCAL_CAPTURES_ADDED=8
S5_GENERATE_LOCAL_CAPTURES_REUSED=49
S5_GENERATE_USES_ADDED=57
S5_GENERATE_MANIFEST=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/s5wrf_tree/s5_manifest.json
S5_GENERATE_STATUS=PASS
S6_GENERATE_SOURCE=./s5wrf_tree
S6_GENERATE_OUTPUT=./s6wrf_tree
S6_GENERATE_SOA_INDEX_COMPONENT=ColumnIndex
S6_GENERATE_FILES=188
S6_GENERATE_SCALAR_FIELDS=117
S6_GENERATE_ARRAY_FIELDS=12
S6_GENERATE_REWRITES=24
S6_GENERATE_ASSOCIATE=12
S6_GENERATE_DIRECT=12
S6_GENERATE_BODY_REWRITES=18
S6_GENERATE_FILES_MODIFIED=2
S6_GENERATE_PROCEDURES_MODIFIED=2
S6_GENERATE_LOCAL_CAPTURES_ADDED=0
S6_GENERATE_LOCAL_CAPTURES_REUSED=2
S6_GENERATE_USES_ADDED=0
S6_GENERATE_MANIFEST=./s6wrf_tree/s6_manifest.json
S6_GENERATE_STATUS=PASS
S7_GENERATE_SOURCE=./s6wrf_tree
S7_GENERATE_OUTPUT=./s7wrf_tree
S7_GENERATE_SOA_INDEX_COMPONENT=ColumnIndex
S7_GENERATE_FILES=189
S7_GENERATE_SCALAR_FIELDS=79
S7_GENERATE_ARRAY_FIELDS=5
S7_GENERATE_REWRITES=81
S7_GENERATE_ASSOCIATE=67
S7_GENERATE_DIRECT=14
S7_GENERATE_BODY_REWRITES=342
S7_GENERATE_FILES_MODIFIED=53
S7_GENERATE_PROCEDURES_MODIFIED=54
S7_GENERATE_LOCAL_CAPTURES_ADDED=0
S7_GENERATE_LOCAL_CAPTURES_REUSED=54
S7_GENERATE_USES_ADDED=2
S7_GENERATE_MANIFEST=./s7wrf_tree/s7_manifest.json
S7_GENERATE_STATUS=PASS
S8_GENERATE_SOURCE=./s7wrf_tree
S8_GENERATE_OUTPUT=./s8wrf_tree
S8_GENERATE_SOA_INDEX_COMPONENT=ColumnIndex
S8_GENERATE_FILES=190
S8_GENERATE_SCALAR_FIELDS=213
S8_GENERATE_ARRAY_FIELDS=84
S8_GENERATE_REWRITES=321
S8_GENERATE_ASSOCIATE=208
S8_GENERATE_DIRECT=113
S8_GENERATE_BODY_REWRITES=541
S8_GENERATE_FILES_MODIFIED=47
S8_GENERATE_PROCEDURES_MODIFIED=47
S8_GENERATE_LOCAL_CAPTURES_ADDED=1
S8_GENERATE_LOCAL_CAPTURES_REUSED=46
S8_GENERATE_USES_ADDED=21
S8_GENERATE_MANIFEST=./s8wrf_tree/s8_manifest.json
S8_GENERATE_STATUS=PASS
S9_GENERATE_SOURCE=./s8wrf_tree
S9_GENERATE_OUTPUT=./s9wrf_tree
S9_GENERATE_SOA_INDEX_COMPONENT=ColumnIndex
S9_GENERATE_FILES=191
S9_GENERATE_SCALAR_FIELDS=190
S9_GENERATE_ARRAY_FIELDS=59
S9_GENERATE_REWRITES=381
S9_GENERATE_ASSOCIATE=291
S9_GENERATE_DIRECT=90
S9_GENERATE_BODY_REWRITES=1339
S9_GENERATE_FILES_MODIFIED=58
S9_GENERATE_PROCEDURES_MODIFIED=60
S9_GENERATE_LOCAL_CAPTURES_ADDED=4
S9_GENERATE_LOCAL_CAPTURES_REUSED=56
S9_GENERATE_USES_ADDED=8
S9_GENERATE_MANIFEST=./s9wrf_tree/s9_manifest.json
S9_GENERATE_STATUS=PASS
WRF_INDEX_CHAIN_EXIT=0
```

### Defect-2 ordering hazard

The documented defect was that `ConfigVarInitDefault` reset the live index after it had been
established. W2A avoids repeating that defect by setting
`noahmp%config%domain%ColumnIndex = grid_i` before the first converted routine,
`ConfigVarInitDefault`, at every relevant standalone entry point. Since
`ConfigVarInitDefault` does not reset the newly introduced `ColumnIndex`, each converted
routine captures the packed index as its first executable statement. `GridIndexI/J` are still
established and are then assigned through the distinct transfer dummies, preserving two-dimensional
grid addressing. The C0B manifest records the three project-file edits, and
`audit_reindex.py` independently checks their hashes and ordering.

### Default reproduction proof

The setup default makes zero index-overlay edits and reproduces accepted C0B byte-for-byte. The
post-edit generator replay with the parameter omitted reproduces every non-stage-manifest byte of
the accepted final tree:

```text
C0B_INDEX_OVERLAY_COMPONENT=GridIndexI
C0B_INDEX_OVERLAY_TREE_FILES=0
C0B_INDEX_OVERLAY_PROJECT_FILES=0
C0B_INDEX_OVERLAY_MANIFEST=/glade/derecho/scratch/fzhao/tmp/w2a-default-setup-Mr9HdH/c0b_index_manifest.json
C0B_INDEX_OVERLAY_STATUS=PASS
C0B_PROJECT=/glade/derecho/scratch/fzhao/tmp/w2a-default-setup-Mr9HdH/c0b_project
C0B_TREE=/glade/derecho/scratch/fzhao/tmp/w2a-default-setup-Mr9HdH/c0b_tree
C0B_SOA_INDEX_COMPONENT=GridIndexI
C0B_INDEX_MANIFEST=/glade/derecho/scratch/fzhao/tmp/w2a-default-setup-Mr9HdH/c0b_index_manifest.json
C0B_SETUP_STATUS=PASS
DEFAULT_SETUP_DIR=/glade/derecho/scratch/fzhao/tmp/w2a-default-setup-Mr9HdH
DEFAULT_SETUP_SOA_INDEX_COMPONENT=GridIndexI
DEFAULT_SETUP_C0B_DIFF_EXIT=0
DEFAULT_REPLAY_DIR=/glade/derecho/scratch/fzhao/tmp/w2a-default-after-YLsFB2
DEFAULT_SOA_INDEX_COMPONENT=GridIndexI
NON_MANIFEST_INVENTORY_ENTRIES=183
NON_MANIFEST_DIFFERENCES=0
NON_MANIFEST_HASH_LIST_CMP_EXIT=0
CHAIN_EXIT=0
```

## Step 3 — fail-closed differential proof

Command:

```text
python3 diagnostics/noahmp_port/audit_reindex.py --accepted diagnostics/noahmp_standalone/soa_c10/s9_tree --reindexed diagnostics/noahmp_standalone/soa_c10/s9wrf_tree --stage-dir diagnostics/noahmp_standalone/soa_c10 --c0b-manifest diagnostics/noahmp_standalone/soa_c10/c0bwrf_manifest.json
```

Exit: `0`.

The following is the complete per-class and per-file terminal literal:

```text
REINDEX_EDIT_CLASS=config_domain_field OLD_LINES=0 NEW_LINES=1 TOTAL_LINES=1
REINDEX_EDIT_CLASS=config_soa_field OLD_LINES=0 NEW_LINES=5 TOTAL_LINES=5
REINDEX_EDIT_CLASS=inline_associate_subscript_rewrite OLD_LINES=284 NEW_LINES=284 TOTAL_LINES=568
REINDEX_EDIT_CLASS=inline_direct_subscript_rewrite OLD_LINES=222 NEW_LINES=222 TOTAL_LINES=444
REINDEX_EDIT_CLASS=legacy_driver_column_init OLD_LINES=1 NEW_LINES=2 TOTAL_LINES=3
REINDEX_EDIT_CLASS=soa_capture_rewrite OLD_LINES=133 NEW_LINES=133 TOTAL_LINES=266
REINDEX_EDIT_CLASS=stage_manifest_provenance OLD_LINES=1940 NEW_LINES=1940 TOTAL_LINES=3880
REINDEX_EDIT_CLASS=transfer_column_dummy OLD_LINES=2 NEW_LINES=4 TOTAL_LINES=6
REINDEX_EDIT_CLASS=c6_initializer_assignment SITES=1
REINDEX_FILE=phys/noahmp/drivers/hrldas/BiochemVarInTransferMod.F90 OLD_LINES=37 NEW_LINES=37 TOTAL_LINES=74
REINDEX_FILE=phys/noahmp/drivers/hrldas/BiochemVarOutTransferMod.F90 OLD_LINES=13 NEW_LINES=13 TOTAL_LINES=26
REINDEX_FILE=phys/noahmp/drivers/hrldas/ConfigVarInTransferMod.F90 OLD_LINES=3 NEW_LINES=5 TOTAL_LINES=8
REINDEX_FILE=phys/noahmp/drivers/hrldas/ConfigVarOutTransferMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/drivers/hrldas/EnergyVarInTransferMod.F90 OLD_LINES=3 NEW_LINES=3 TOTAL_LINES=6
REINDEX_FILE=phys/noahmp/drivers/hrldas/EnergyVarOutTransferMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/drivers/hrldas/ForcingVarInTransferMod.F90 OLD_LINES=21 NEW_LINES=21 TOTAL_LINES=42
REINDEX_FILE=phys/noahmp/drivers/hrldas/ForcingVarOutTransferMod.F90 OLD_LINES=7 NEW_LINES=7 TOTAL_LINES=14
REINDEX_FILE=phys/noahmp/drivers/hrldas/NoahmpDriverMainMod.F90 OLD_LINES=1 NEW_LINES=2 TOTAL_LINES=3
REINDEX_FILE=phys/noahmp/drivers/hrldas/PedoTransferSR2006Mod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/drivers/hrldas/WaterVarInTransferMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/drivers/hrldas/WaterVarOutTransferMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/AtmosForcingMod.F90 OLD_LINES=15 NEW_LINES=15 TOTAL_LINES=30
REINDEX_FILE=phys/noahmp/src/BalanceErrorCheckGlacierMod.F90 OLD_LINES=4 NEW_LINES=4 TOTAL_LINES=8
REINDEX_FILE=phys/noahmp/src/BalanceErrorCheckMod.F90 OLD_LINES=4 NEW_LINES=4 TOTAL_LINES=8
REINDEX_FILE=phys/noahmp/src/BiochemCropMainMod.F90 OLD_LINES=15 NEW_LINES=15 TOTAL_LINES=30
REINDEX_FILE=phys/noahmp/src/BiochemNatureVegMainMod.F90 OLD_LINES=16 NEW_LINES=16 TOTAL_LINES=32
REINDEX_FILE=phys/noahmp/src/BiochemVarInitMod.F90 OLD_LINES=118 NEW_LINES=118 TOTAL_LINES=236
REINDEX_FILE=phys/noahmp/src/CanopyHydrologyMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/CanopyRadiationTwoStreamMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/CanopyWaterInterceptMod.F90 OLD_LINES=3 NEW_LINES=3 TOTAL_LINES=6
REINDEX_FILE=phys/noahmp/src/CarbonFluxCropMod.F90 OLD_LINES=65 NEW_LINES=65 TOTAL_LINES=130
REINDEX_FILE=phys/noahmp/src/CarbonFluxNatureVegMod.F90 OLD_LINES=77 NEW_LINES=77 TOTAL_LINES=154
REINDEX_FILE=phys/noahmp/src/ConfigSoaVarType.F90 OLD_LINES=0 NEW_LINES=1 TOTAL_LINES=1
REINDEX_FILE=phys/noahmp/src/ConfigVarInitMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/ConfigVarType.F90 OLD_LINES=0 NEW_LINES=1 TOTAL_LINES=1
REINDEX_FILE=phys/noahmp/src/CropGrowDegreeDayMod.F90 OLD_LINES=14 NEW_LINES=14 TOTAL_LINES=28
REINDEX_FILE=phys/noahmp/src/CropPhotosynthesisMod.F90 OLD_LINES=11 NEW_LINES=11 TOTAL_LINES=22
REINDEX_FILE=phys/noahmp/src/EnergyMainGlacierMod.F90 OLD_LINES=3 NEW_LINES=3 TOTAL_LINES=6
REINDEX_FILE=phys/noahmp/src/EnergyMainMod.F90 OLD_LINES=7 NEW_LINES=7 TOTAL_LINES=14
REINDEX_FILE=phys/noahmp/src/EnergyVarInitMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/ForcingVarInitMod.F90 OLD_LINES=26 NEW_LINES=26 TOTAL_LINES=52
REINDEX_FILE=phys/noahmp/src/GeneralInitGlacierMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/GeneralInitMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/GlacierIceThermalPropertyMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/GlacierPhaseChangeMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/GlacierTemperatureMainMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/GlacierTemperatureSolverMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/GlacierThermalDiffusionMod.F90 OLD_LINES=2 NEW_LINES=2 TOTAL_LINES=4
REINDEX_FILE=phys/noahmp/src/GroundAlbedoGlacierMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/GroundAlbedoMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/GroundRoughnessPropertyGlacierMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/GroundRoughnessPropertyMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/GroundThermalPropertyGlacierMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/GroundThermalPropertyMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/GroundWaterTopModelMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/IrrigationFloodMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/IrrigationInfilPhilipMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/IrrigationMicroMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/IrrigationPrepareMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/IrrigationSprinklerMod.F90 OLD_LINES=4 NEW_LINES=4 TOTAL_LINES=8
REINDEX_FILE=phys/noahmp/src/IrrigationTriggerMod.F90 OLD_LINES=3 NEW_LINES=3 TOTAL_LINES=6
REINDEX_FILE=phys/noahmp/src/NoahmpMainMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/PhenologyMainMod.F90 OLD_LINES=4 NEW_LINES=4 TOTAL_LINES=8
REINDEX_FILE=phys/noahmp/src/PrecipitationHeatAdvectGlacierMod.F90 OLD_LINES=2 NEW_LINES=2 TOTAL_LINES=4
REINDEX_FILE=phys/noahmp/src/PrecipitationHeatAdvectMod.F90 OLD_LINES=2 NEW_LINES=2 TOTAL_LINES=4
REINDEX_FILE=phys/noahmp/src/PsychrometricVariableGlacierMod.F90 OLD_LINES=2 NEW_LINES=2 TOTAL_LINES=4
REINDEX_FILE=phys/noahmp/src/PsychrometricVariableMod.F90 OLD_LINES=2 NEW_LINES=2 TOTAL_LINES=4
REINDEX_FILE=phys/noahmp/src/ResistanceAboveCanopyChen97Mod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/ResistanceAboveCanopyMostMod.F90 OLD_LINES=3 NEW_LINES=3 TOTAL_LINES=6
REINDEX_FILE=phys/noahmp/src/ResistanceBareGroundChen97Mod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/ResistanceBareGroundMostMod.F90 OLD_LINES=3 NEW_LINES=3 TOTAL_LINES=6
REINDEX_FILE=phys/noahmp/src/ResistanceCanopyStomataBallBerryMod.F90 OLD_LINES=13 NEW_LINES=13 TOTAL_LINES=26
REINDEX_FILE=phys/noahmp/src/ResistanceCanopyStomataJarvisMod.F90 OLD_LINES=4 NEW_LINES=4 TOTAL_LINES=8
REINDEX_FILE=phys/noahmp/src/ResistanceGroundEvaporationGlacierMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/ResistanceGroundEvaporationMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/ResistanceLeafToGroundMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/RunoffSubSurfaceDrainageMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/RunoffSubSurfaceEquiWaterTableMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/RunoffSubSurfaceGroundWaterMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/RunoffSubSurfaceShallowMmfMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/RunoffSurfaceBatsMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/RunoffSurfaceDynamicVicMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/RunoffSurfaceExcessDynamicVicMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/RunoffSurfaceFreeDrainMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/RunoffSurfaceTopModelEquiMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/RunoffSurfaceTopModelGrdMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/RunoffSurfaceTopModelMmfMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/RunoffSurfaceVicMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/RunoffSurfaceWetlandMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/RunoffSurfaceXinAnJiangMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/ShallowWaterTableMmfMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SnowAerosolSnicarMod.F90 OLD_LINES=10 NEW_LINES=10 TOTAL_LINES=20
REINDEX_FILE=phys/noahmp/src/SnowAgingBatsMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SnowAgingSnicarMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SnowAlbedoBatsMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SnowAlbedoClassMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SnowAlbedoSnicarMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SnowCoverGlacierMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SnowCoverGroundAR25Mod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SnowCoverGroundNiu07Mod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SnowFreshRadiusMod.F90 OLD_LINES=2 NEW_LINES=2 TOTAL_LINES=4
REINDEX_FILE=phys/noahmp/src/SnowLayerCombineMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SnowLayerDivideMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SnowRadiationSnicarMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SnowThermalPropertyMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SnowWaterMainGlacierMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SnowWaterMainMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SnowfallBelowCanopyMod.F90 OLD_LINES=2 NEW_LINES=2 TOTAL_LINES=4
REINDEX_FILE=phys/noahmp/src/SnowpackCompactionAR24Mod.F90 OLD_LINES=3 NEW_LINES=3 TOTAL_LINES=6
REINDEX_FILE=phys/noahmp/src/SnowpackCompactionMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SnowpackHydrologyGlacierMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SnowpackHydrologyMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SoaAllocMod.F90 OLD_LINES=0 NEW_LINES=4 TOTAL_LINES=4
REINDEX_FILE=phys/noahmp/src/SoilHydraulicPropertyMod.F90 OLD_LINES=2 NEW_LINES=2 TOTAL_LINES=4
REINDEX_FILE=phys/noahmp/src/SoilMoistureSolverMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SoilSnowTemperatureMainMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SoilSnowTemperatureSolverMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SoilSnowThermalDiffusionMod.F90 OLD_LINES=2 NEW_LINES=2 TOTAL_LINES=4
REINDEX_FILE=phys/noahmp/src/SoilSnowWaterPhaseChangeMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SoilThermalPropertyMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SoilWaterDiffusionRichardsMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SoilWaterInfilGreenAmptMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SoilWaterInfilPhilipMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SoilWaterInfilSmithParlangeMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SoilWaterMainMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SoilWaterSupercoolKoren99Mod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SoilWaterSupercoolNiu06Mod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SoilWaterTranspirationMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SurfaceAlbedoGlacierMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SurfaceAlbedoMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SurfaceEmissivityGlacierMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SurfaceEmissivityMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SurfaceEnergyFluxBareGroundMod.F90 OLD_LINES=7 NEW_LINES=7 TOTAL_LINES=14
REINDEX_FILE=phys/noahmp/src/SurfaceEnergyFluxGlacierMod.F90 OLD_LINES=7 NEW_LINES=7 TOTAL_LINES=14
REINDEX_FILE=phys/noahmp/src/SurfaceEnergyFluxVegetatedMod.F90 OLD_LINES=8 NEW_LINES=8 TOTAL_LINES=16
REINDEX_FILE=phys/noahmp/src/SurfaceRadiationGlacierMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/SurfaceRadiationMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/TileDrainageHooghoudtMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/TileDrainageSimpleMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/WaterMainGlacierMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/WaterMainMod.F90 OLD_LINES=2 NEW_LINES=2 TOTAL_LINES=4
REINDEX_FILE=phys/noahmp/src/WaterTableDepthSearchMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/WaterTableEquilibriumMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/WaterVarInitMod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=phys/noahmp/src/WetlandWaterZhang22Mod.F90 OLD_LINES=1 NEW_LINES=1 TOTAL_LINES=2
REINDEX_FILE=s1_manifest.json OLD_LINES=44 NEW_LINES=44 TOTAL_LINES=88
REINDEX_FILE=s2_manifest.json OLD_LINES=84 NEW_LINES=84 TOTAL_LINES=168
REINDEX_FILE=s3v2_manifest.json OLD_LINES=168 NEW_LINES=168 TOTAL_LINES=336
REINDEX_FILE=s4_manifest.json OLD_LINES=250 NEW_LINES=250 TOTAL_LINES=500
REINDEX_FILE=s5_manifest.json OLD_LINES=271 NEW_LINES=271 TOTAL_LINES=542
REINDEX_FILE=s6_manifest.json OLD_LINES=276 NEW_LINES=276 TOTAL_LINES=552
REINDEX_FILE=s7_manifest.json OLD_LINES=279 NEW_LINES=279 TOTAL_LINES=558
REINDEX_FILE=s8_manifest.json OLD_LINES=281 NEW_LINES=281 TOTAL_LINES=562
REINDEX_FILE=s9_manifest.json OLD_LINES=287 NEW_LINES=287 TOTAL_LINES=574
REINDEX_CHANGED_FILES=145
REINDEX_UNCLASSIFIED_LINES=0
SOA_ICOL_DECLARATIONS=133
SOA_ICOL_COLUMNINDEX_CAPTURES=133
INLINE_COLUMNINDEX_SOA_SUBSCRIPTS=509
TRANSFER_IO_SUBSCRIPT_SITES_ACCEPTED=285
TRANSFER_IO_SUBSCRIPT_SITES_SURVIVING=285
TRANSFER_IO_ADDRESSING_UNCHANGED=PASS
C6_INITIALIZER_COLUMNINDEX_BEFORE_CONVERTED=PASS
C0B_WRF_PROJECT=/glade/derecho/scratch/fzhao/tmp/w2a-wrf-project-sHGk0O/c0bwrf_project
REINDEX_AUDIT_STATUS=PASS
```

The key silent-wrong-cell assertion is therefore:

```text
TRANSFER_IO_SUBSCRIPT_SITES_ACCEPTED=285
TRANSFER_IO_SUBSCRIPT_SITES_SURVIVING=285
TRANSFER_IO_ADDRESSING_UNCHANGED=PASS
```

All changed physical lines belong to a named class and
`REINDEX_UNCLASSIFIED_LINES=0`; an unclassified changed line is a hard error in the audit.

## Step 4 — standalone parser audits

All existing staged parser audits were run against their corresponding WRF-indexed intermediate
trees ending in `s9wrf_tree`, with `ColumnIndex` selected and mutation disabled for the
positive run.

### `audit_s1_forcing.py`

Command:

```text
python3 diagnostics/noahmp_standalone/soa_c10/audit_s1_forcing.py --source-tree diagnostics/noahmp_standalone/soa_c10/c0bwrf_tree --output-tree diagnostics/noahmp_standalone/soa_c10/s1wrf_tree --soa-index-component ColumnIndex --audit-only
```

Exit: `0`

```text
S1 forcing audit summary
  soa_index_component=ColumnIndex
  rewrites=132 associate=73 direct=59 files_modified=30
  direct_distribution=EnergyVarInTransferMod.F90=2, ForcingVarInTransferMod.F90=24, ForcingVarInitMod.F90=26, ForcingVarOutTransferMod.F90=7
  collateral_counts=config(c0b=578,s1_normalized=578,s1_raw=710); energy(c0b=1257,s1=1257); water(c0b=1226,s1=1226); biochem(c0b=401,s1=401)
S1_AUDIT_REWRITES=132  S1_AUDIT_ASSOCIATE=73  S1_AUDIT_DIRECT=59
S1_AUDIT_FILES_MODIFIED=30  S1_AUDIT_NO_COLLATERAL=PASS
S1_AUDIT_STATUS=PASS
```

### `audit_s2_biochem.py`

Command:

```text
python3 diagnostics/noahmp_standalone/soa_c10/audit_s2_biochem.py --source-tree diagnostics/noahmp_standalone/soa_c10/s1wrf_tree --output-tree diagnostics/noahmp_standalone/soa_c10/s2wrf_tree --soa-index-component ColumnIndex --audit-only
```

Exit: `0`

```text
S2 biochem scalar audit summary
  soa_index_component=ColumnIndex
  fields: scalar=117 array=12
  source rewrites=377 associate=211 direct=166 files_modified=14
  output rewrites=377 associate=211 direct=166
  direct_distribution=BiochemVarInTransferMod.F90=36, BiochemVarInitMod.F90=117, BiochemVarOutTransferMod.F90=13
  array_references: s1=24 s2=24; per_file=phys/noahmp/src/BiochemVarInitMod.F90=12, phys/noahmp/src/CarbonFluxCropMod.F90=12
  collateral_counts=config(s1=710,s2=1087,delta=377); energy(s1=1257,s2=1257); water(s1=1226,s2=1226); forcing_soa(s1=210,s2=210)
S2_AUDIT_REWRITES=377  S2_AUDIT_ASSOCIATE=211  S2_AUDIT_DIRECT=166
S2_AUDIT_FILES_MODIFIED=14
S2_AUDIT_ARRAYS_UNTOUCHED=PASS
S2_AUDIT_NO_COLLATERAL=PASS
S2_AUDIT_STATUS=PASS
```

### `audit_s3v2_config.py`

Command:

```text
python3 diagnostics/noahmp_standalone/soa_c10/audit_s3v2_config.py --source-tree diagnostics/noahmp_standalone/soa_c10/s2wrf_tree --output-tree diagnostics/noahmp_standalone/soa_c10/s3v2wrf_tree --soa-index-component ColumnIndex --audit-only
```

Exit: `0`

```text
S3V2 config scalar audit summary
  fields: scalar=79 convertible=76 array=5
  source rewrites=453 associate=313 direct=140 files_modified=95
  output rewrites=453 associate=313 direct=140
  local_captures=98 across_files=95
  direct_distribution=ConfigVarInTransferMod.F90=56, ConfigVarInitMod.F90=76, ConfigVarOutTransferMod.F90=2, EnergyVarInitMod.F90=2, EnergyVarOutTransferMod.F90=1, WaterVarInitMod.F90=3
  GridIndexI/J: s2=42 s3v2=42
  prior_soa_counts=forcing_soa(s2=210,s3v2=210); biochem_soa_raw(s2=764,s3v2=764); prior_subscripts(s2=509,s3v2=509)
  noahmp_config_delta=-356
S3V2_AUDIT_REWRITES=453  S3V2_AUDIT_ASSOCIATE=313  S3V2_AUDIT_DIRECT=140
S3V2_AUDIT_FILES_MODIFIED=95
S3V2_AUDIT_PROCEDURES_MODIFIED=98
S3V2_AUDIT_LOCAL_CAPTURE=PASS
S3V2_AUDIT_PRIOR_SOA_INTACT=PASS
S3V2_AUDIT_ARRAYS_UNTOUCHED=PASS
S3V2_AUDIT_NO_COLLATERAL=PASS
S3V2_AUDIT_STATUS=PASS
```

### `audit_s4_water.py`

Command:

```text
python3 diagnostics/noahmp_standalone/soa_c10/audit_s4_water.py --source-tree diagnostics/noahmp_standalone/soa_c10/s3v2wrf_tree --output-tree diagnostics/noahmp_standalone/soa_c10/s4wrf_tree --soa-index-component ColumnIndex --audit-only
```

Exit: `0`

```text
S4 water scalar audit summary
  fields: scalar=190 array=59
  source rewrites=808 associate=481 direct=327 files_modified=93
  output rewrites=808 associate=481 direct=327
  local_capture_counts=procedures=96 declarations=96 captures=96 added=22 reused=74
  array_references=s3v2=381/58_files s4=381/58_files
  direct_distribution=WaterVarInTransferMod.F90=65, WaterVarInitMod.F90=190, WaterVarOutTransferMod.F90=72
  prior_soa_counts=forcing(s3v2=210,s4=210); biochem(s3v2=764,s4=764); config(s3v2=699,s4=699); old_subscripts(s3v2=509,s4=509)
  noahmp_energy=s3v2=1240 s4=1240
S4_AUDIT_REWRITES=808  S4_AUDIT_ASSOCIATE=481  S4_AUDIT_DIRECT=327
S4_AUDIT_FILES_MODIFIED=93
S4_AUDIT_PROCEDURES_MODIFIED=96
S4_AUDIT_LOCAL_CAPTURE=PASS
S4_AUDIT_ARRAYS_UNTOUCHED=PASS
S4_AUDIT_PRIOR_SOA_INTACT=PASS
S4_AUDIT_NO_COLLATERAL=PASS
S4_AUDIT_STATUS=PASS
```

### `audit_s5_energy.py`

Command:

```text
python3 diagnostics/noahmp_standalone/soa_c10/audit_s5_energy.py --source-tree diagnostics/noahmp_standalone/soa_c10/s4wrf_tree --output-tree diagnostics/noahmp_standalone/soa_c10/s5wrf_tree --soa-index-component ColumnIndex --audit-only
```

Exit: `0`

```text
S5 energy scalar audit summary
  fields: scalar=213 array=84
  source rewrites=919 associate=582 direct=337 files_modified=57
  output rewrites=919 associate=582 direct=337
  local_capture_counts=procedures=57 declarations=57 captures=57 added=8 reused=49
  tree_local_capture_counts=declarations=128 captures=128
  array_references=s4=321/47_files s5=321/47_files
  direct_distribution=EnergyVarInTransferMod.F90=46, EnergyVarInitMod.F90=213, EnergyVarOutTransferMod.F90=78
  prior_soa_counts=forcing(s4=210,s5=210); biochem(s4=764,s5=764); config(s4=699,s5=699); water(s4=1555,s5=1555); old_subscripts(s4=509,s5=509)
  noahmp_water=s4=381 s5=381
S5_AUDIT_REWRITES=919  S5_AUDIT_ASSOCIATE=582  S5_AUDIT_DIRECT=337
S5_AUDIT_FILES_MODIFIED=57
S5_AUDIT_PROCEDURES_MODIFIED=57
S5_AUDIT_LOCAL_CAPTURE=PASS
S5_AUDIT_ARRAYS_UNTOUCHED=PASS
S5_AUDIT_PRIOR_SOA_INTACT=PASS
S5_AUDIT_NO_COLLATERAL=PASS
S5_AUDIT_STATUS=PASS
```

### `audit_s6_biochem.py`

Command:

```text
python3 diagnostics/noahmp_standalone/soa_c10/audit_s6_biochem.py --source-tree diagnostics/noahmp_standalone/soa_c10/s5wrf_tree --output-tree diagnostics/noahmp_standalone/soa_c10/s6wrf_tree --soa-index-component ColumnIndex --audit-only
```

Exit: `0`

```text
S6 biochem array audit summary
  fields: scalar=117 array=12 ranks={1: 12}
  source rewrites=24 associate=12 direct=12 files_modified=2
  body_rewrites=18
  local_capture_counts=procedures=2 declarations=2 captures=2 added=0 reused=2
  direct_distribution=BiochemVarInitMod.F90=12
  prior_soa_counts=forcing_soa(source=210,output=210); biochem_soa(source=764,output=788); config_soa(source=699,output=699); water_soa(source=1555,output=1555); energy_soa(source=1810,output=1810)
  prior_biochem_scalar_references=source=728,output=728
  old_subscripts=source=509,output=509
S6_AUDIT_REWRITES=24
S6_AUDIT_ASSOCIATE=12
S6_AUDIT_DIRECT=12
S6_AUDIT_BODY_REWRITES=18
S6_AUDIT_FILES_MODIFIED=2
S6_AUDIT_PROCEDURES_MODIFIED=2
S6_AUDIT_BOUNDS_PRESERVED=PASS
S6_AUDIT_BODY_COMPLETE=PASS
S6_AUDIT_LOCAL_CAPTURE=PASS
S6_AUDIT_PRIOR_SOA_INTACT=PASS
S6_AUDIT_NO_COLLATERAL=PASS
S6_AUDIT_STATUS=PASS
```

### `audit_s7_config.py`

Command:

```text
python3 diagnostics/noahmp_standalone/soa_c10/audit_s7_config.py --source-tree diagnostics/noahmp_standalone/soa_c10/s6wrf_tree --output-tree diagnostics/noahmp_standalone/soa_c10/s7wrf_tree --soa-index-component ColumnIndex --audit-only
```

Exit: `0`

```text
S7 config array audit summary
  fields: scalar=79 array=5 ranks={1: 5}
  source rewrites=81 associate=67 direct=14 files_modified=53
  body_rewrites=342
  local_capture_counts=procedures=54 declarations=54 captures=54 added=0 reused=54
  direct_distribution=ConfigVarInTransferMod.F90=10, ConfigVarOutTransferMod.F90=1, EnergyVarOutTransferMod.F90=3
  prior_soa_counts=forcing_soa(source=210,output=210); biochem_soa(source=788,output=788); config_soa(source=699,output=780); water_soa(source=1555,output=1555); energy_soa(source=1810,output=1810)
  prior_config_scalar_references=source=684,output=684
  old_subscripts=source=509,output=509
S7_AUDIT_REWRITES=81
S7_AUDIT_ASSOCIATE=67
S7_AUDIT_DIRECT=14
S7_AUDIT_BODY_REWRITES=342
S7_AUDIT_FILES_MODIFIED=53
S7_AUDIT_PROCEDURES_MODIFIED=54
S7_AUDIT_BOUNDS_PRESERVED=PASS
S7_AUDIT_BODY_COMPLETE=PASS
S7_AUDIT_LOCAL_CAPTURE=PASS
S7_AUDIT_PRIOR_SOA_INTACT=PASS
S7_AUDIT_NO_COLLATERAL=PASS
S7_AUDIT_HARNESS_MIRRORED=PASS
S7_AUDIT_STATUS=PASS
```

### `audit_s8_energy.py`

Command:

```text
python3 diagnostics/noahmp_standalone/soa_c10/audit_s8_energy.py --source-tree diagnostics/noahmp_standalone/soa_c10/s7wrf_tree --output-tree diagnostics/noahmp_standalone/soa_c10/s8wrf_tree --soa-index-component ColumnIndex --audit-only
```

Exit: `0`

```text
S8 energy array audit summary
  fields: scalar=213 array=84 ranks={1: 76, 2: 8}
  source rewrites=321 associate=208 direct=113 files_modified=47
  body_rewrites=541
  local_capture_counts=procedures=47 declarations=47 captures=47 added=1 reused=46
  direct_distribution=EnergyVarInTransferMod.F90=16, EnergyVarInitMod.F90=84, EnergyVarOutTransferMod.F90=12, PedoTransferSR2006Mod.F90=1
  prior_soa_counts=forcing_soa(source=210,output=210); biochem_soa(source=788,output=788); config_soa(source=780,output=780); water_soa(source=1555,output=1555); energy_soa(source=1810,output=2131)
  prior_energy_scalar_references=source=1558,output=1558
  old_subscripts=source=509,output=509
S8_AUDIT_REWRITES=321
S8_AUDIT_ASSOCIATE=208
S8_AUDIT_DIRECT=113
S8_AUDIT_BODY_REWRITES=541
S8_AUDIT_FILES_MODIFIED=47
S8_AUDIT_PROCEDURES_MODIFIED=47
S8_AUDIT_BOUNDS_PRESERVED=PASS
S8_AUDIT_BODY_COMPLETE=PASS
S8_AUDIT_LOCAL_CAPTURE=PASS
S8_AUDIT_PRIOR_SOA_INTACT=PASS
S8_AUDIT_NO_COLLATERAL=PASS
S8_AUDIT_STATUS=PASS
```

### `audit_s9_water.py`

Command:

```text
python3 diagnostics/noahmp_standalone/soa_c10/audit_s9_water.py --source-tree diagnostics/noahmp_standalone/soa_c10/s8wrf_tree --output-tree diagnostics/noahmp_standalone/soa_c10/s9wrf_tree --soa-index-component ColumnIndex --audit-only
```

Exit: `0`

```text
S9 water array audit summary
  fields: scalar=190 array=59 ranks={1: 56, 3: 3}
  source rewrites=381 associate=291 direct=90 files_modified=58
  body_rewrites=1339
  local_capture_counts=procedures=60 declarations=60 captures=60 added=4 reused=56
  direct_distribution=PedoTransferSR2006Mod.F90=8, WaterVarInTransferMod.F90=18, WaterVarInitMod.F90=59, WaterVarOutTransferMod.F90=5
  prior_soa_counts=forcing_soa(source=210,output=210); biochem_soa(source=788,output=788); config_soa(source=780,output=780); water_soa(source=1555,output=1936); energy_soa(source=2131,output=2131)
  prior_water_scalar_references=source=1378,output=1378
  old_subscripts=source=509,output=509
S9_AUDIT_REWRITES=381
S9_AUDIT_ASSOCIATE=291
S9_AUDIT_DIRECT=90
S9_AUDIT_BODY_REWRITES=1339
S9_AUDIT_FILES_MODIFIED=58
S9_AUDIT_PROCEDURES_MODIFIED=60
S9_AUDIT_BOUNDS_PRESERVED=PASS
S9_AUDIT_BODY_COMPLETE=PASS
S9_AUDIT_LOCAL_CAPTURE=PASS
S9_AUDIT_PRIOR_SOA_INTACT=PASS
S9_AUDIT_NO_COLLATERAL=PASS
S9_AUDIT_STATUS=PASS
```

### `audit_c10b_soa.py`

Exit: `0`.

```text
C10b completed-tree parser audit summary
C10B_AUDIT_TREE=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/s9wrf_tree
C10B_AUDIT_FILES_CHECKED=167
C10B_AUDIT_SCALAR_FIELDS=190
C10B_AUDIT_RESIDUAL_CONVERTIBLE_AOS=0
C10B_AUDIT_SECTION_ASSOCIATE_TARGETS=0
C10B_AUDIT_SOA_ICOL_DECLARATIONS=133
C10B_AUDIT_SOA_ICOL_CAPTURES=133
C10B_AUDIT_INVALID_CAPTURES=0
C10B_AUDIT_STATUS=PASS
```

### `audit_c10_water_soa.py`

Exit: `0`.

```text
ORIGINAL_SUBTYPE   SOA_SUBTYPE        FIELDS ARRAYS STATUS
flux_type          soa_flux_type          65      9 PASS
state_type         soa_state_type         88     39 PASS
parameter_type     soa_param_type         96     11 PASS
C10_AUDIT_FIELDS=249
C10_AUDIT_ARRAY_FIELDS=59
C10_AUDIT_RANK_HISTOGRAM=orig0:190,orig1:56,orig3:3
C10_AUDIT_STATUS=PASS
```

The final aggregate parser result is therefore exactly 0 residual convertible AoS references,
0 section `associate` targets, and 133 `soa_icol_` declarations equal to 133 captures.

### Required negative control

A disposable copy at
`/glade/derecho/scratch/fzhao/tmp/w2a-negative-eOQemx/s9wrf_tree` had exactly one generated
capture reverted in `phys/noahmp/src/SurfaceEmissivityMod.F90`:
`ColumnIndex` -> `GridIndexI`. The complete literal is stored in
[`W2A_NEGATIVE_CONTROL.log`](W2A_NEGATIVE_CONTROL.log). Its decisive terminal literal was:

```text
REINDEX_EDIT_CLASS=soa_capture_rewrite OLD_LINES=132 NEW_LINES=132 TOTAL_LINES=264
REINDEX_CHANGED_FILES=144
REINDEX_UNCLASSIFIED_LINES=0
SOA_ICOL_DECLARATIONS=133
SOA_ICOL_COLUMNINDEX_CAPTURES=133
REINDEX_AUDIT_PROBLEM=phys/noahmp/src/SurfaceEmissivityMod.F90:33: residual generated GridIndexI capture:     soa_icol_ = noahmp%config%domain%GridIndexI
REINDEX_AUDIT_STATUS=FAIL
NEGATIVE_CONTROL_EXIT=1
```

The failure names the file and line, and the exit is nonzero as required.

## Step 5 — W1 provenance residual closure

The new S1 manifest was checked as parsed JSON against the actual C0B WRF input and S1 output
bytes:

```text
W2_S1_HASH_FILE=phys/noahmp/src/SoaAllocMod.F90
W2_S1_INPUT_SHA256=c91c82d456443c19cd9eebc29f9e91957baf9c2fc839e90a8997f6e83fcdc074
W2_S1_OUTPUT_SHA256=c91c82d456443c19cd9eebc29f9e91957baf9c2fc839e90a8997f6e83fcdc074
W2_S1_MANIFEST_INPUT_MATCH=PASS
W2_S1_MANIFEST_OUTPUT_MATCH=PASS
W2_S1_HASH_FILE=phys/noahmp/src/WaterSoaAllocMod.F90
W2_S1_INPUT_SHA256=19043e55ca896fdf0a89e5a51b88e14fb2a0bb5133f875e5155c3ba17eacf8ab
W2_S1_OUTPUT_SHA256=19043e55ca896fdf0a89e5a51b88e14fb2a0bb5133f875e5155c3ba17eacf8ab
W2_S1_MANIFEST_INPUT_MATCH=PASS
W2_S1_MANIFEST_OUTPUT_MATCH=PASS
W2_S1_STALE_HASH_CLOSURE=PASS
```

`SoaAllocMod.F90` has a new W2A output hash because it also gains
`ColumnIndex` allocation/deallocation. Its recorded overlay input remains the corrected W1
source hash `6bebee75…`; `WaterSoaAllocMod.F90` remains `19043e55…`.

The new-tree provenance command was:

```text
python3 diagnostics/noahmp_port/audit_transplant.py --wrf-indexed-chain --ledger diagnostics/noahmp_port/noahmp_transplant_ledger_w2a.tsv
```

Exit: `0`.

```text
SIDE BRANCH FINDING: C10b side-branch input mismatch: src/WaterSoaAllocMod.F90
upstream HEAD: 5da0b241e48ecfd9a2a1bd667ed554765856d589 (verified pin)
upstream .F90 files: 224
chain root HEAD: 5da0b241e48ecfd9a2a1bd667ed554765856d589
chain root Git tree: 2265f8f40c04a40622850154cec8456357398c1c (upstream=2265f8f40c04a40622850154cec8456357398c1c, match)
chain root source-tree comparison (all non-.git files): root=248 upstream=248 differences=0
chain root .F90 files: 224
standalone .F90 files: 167
standalone tree: /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/s9wrf_tree
SoA chain variant: wrf-indexed
generator chain: 17 directed edges checked
chain side branches inspected: c10_soa_tree (165-file manifest), s3_tree; findings=1
profiler carrier: 4 entries verified; 4 live/upstream .F90 differences; 1 ledger overlap
upstream CRLF carrier paths: drivers/wrf/NoahmpDriverMainMod.F90
class histogram (actual/expected):
  verbatim: 128/128
  new: 8/8
  use_rebase: 11/11
  reauthor: 1/1
  unchanged: 19/19
match histogram: yes=158 no=9
changed-file provenance gate: total=148 proven=148 chain_unproven=0 root_existing=140 root_upstream_matches=140 expected_new=8
verbatim upstream gate: total=128 failures=0
ledger: diagnostics/noahmp_port/noahmp_transplant_ledger_w2a.tsv
AUDIT PASS: changed-file provenance proven (148/148; chain_unproven=0)
```

The main-chain result is `148/148` changed files proven and `chain_unproven=0`.
The emitted ledger is [`noahmp_transplant_ledger_w2a.tsv`](noahmp_transplant_ledger_w2a.tsv).

The terminal still reports the already documented, non-gating historical C10b side-branch input
drift for `WaterSoaAllocMod.F90`. That accepted side branch is not an edge into S1 and was not
modified; the regenerated WRF-indexed main chain has fresh hashes and passes.

## Not verified without compiling

The following claims were not made and remain for the byte-identity gate:

- Fortran preprocessing, compilation, module-interface checking, and linking.
- The frozen 4,096-column x 30-step mixed-fixture runtime and required MD5
  `d6d92ffb318070873bbe224f5bc9fe5c` / 74,641,117-byte result.
- Any PBS submission, GPU execution, OpenACC runtime behavior, or device-data validation.
- End-to-end execution inside WRF.

No compile, PBS job, or GPU run was performed in W2A SOURCE.
