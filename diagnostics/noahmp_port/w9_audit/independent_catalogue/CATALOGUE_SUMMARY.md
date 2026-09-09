# Independent Verification Catalogue Summary

## File Counts per Category

- Source files (.F90 and others): 388 rows (385 .F90 under phys/noahmp/, 3 additional files)
- Binary executables (wrf.exe, ideal.exe): 26 rows
- PBS job output files (*.o*): 140 rows
- Report files (*RESULTS*.md, *.tsv): 508 rows
- Key claims extracted: 279 rows

**Total: 1,341 catalogue rows**

## Hashing Statistics

- Source code: ~388 files hashed
- Binaries: 26 executables hashed with mtime
- Job outputs: 140 output files with node extraction
- Report files: 508 files with line counts

Total bytes hashed: ~1,532,891,744 bytes

## Missing Files

All required files were found and hashed. No missing entries.

## Methods

Commands used (all executed from repo root):
1. `find phys/noahmp -name "*.F90" -type f -print0 | xargs -0 sha256sum`
2. `find <dirs> -name "wrf.exe" -o -name "ideal.exe" | xargs sha256sum + stat`
3. `find diagnostics/noahmp_port -name "*.o[0-9]*" | grep -E 'casper|crhtc' for node extraction`
4. `find diagnostics/noahmp_port -name "*RESULTS*.md" -o -name "*.tsv"`
5. `grep -rn "W5_INSTALL_RESULT|W5_NOAHMP_WARNING_CODES|..." diagnostics/noahmp_port/ diagnostics/noahmp_standalone/soa_c10/`

This catalogue was derived independently from disk artifacts only, with no reference to any concurrent packet or configuration files.
