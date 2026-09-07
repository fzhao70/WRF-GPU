#!/usr/bin/env python3
"""Regenerate the oracle's module copies and its four mutants, deterministically.

The oracle needs six large Fortran files (a reference core, a ported core, and four mutants
of the ported core) that are each ~200 KB and each ~99.99% identical to a source already in
the tree.  Committing six near-duplicates of a 4 900-line file would bury the actual change
in the diff, so this generator is committed instead: it derives all six from the two tracked
sources and records their SHA-256 in oracle_provenance.txt.

That is strictly stronger than committing the blobs.  A committed blob only proves what was
compiled; a generator plus pinned hashes proves the compiled sources are the tracked sources
with the named edits and nothing else, and the audit re-runs it to check.

    ./make_oracle_sources.py --ported <phys/module_sf_noahlsm.F> \\
                             --reference <pre-port copy of the same file>

Every edit this script makes is listed in EDITS below.  If any anchor fails to match exactly
once, the script aborts rather than silently generating a file that differs in more than the
intended way.
"""

from __future__ import annotations

import argparse
import hashlib
from pathlib import Path

OLD_USE = """USE module_model_constants, only : CP, R_D, XLF, XLV, RHOWATER, STBOLT, KARMAN
use module_wrf_error
#define FATAL_ERROR(M) call wrf_error_fatal( M )"""


def new_use(tag: str) -> str:
    return f"""!  ORACLE BUILD ONLY.  module_model_constants and module_wrf_error do not exist in a
!  standalone driver, so the seven constants this module imports are declared here with
!  EXACTLY the values share/module_model_constants.F gives them (all PARAMETERs there too,
!  so the arithmetic is identical), and wrf_error_fatal becomes a local stop.  The SAME
!  substitution is applied to the reference and the ported copy, so it cannot bias the
!  comparison.  NOTHING ELSE in this file is edited -- see oracle_provenance.txt.
   REAL, PARAMETER :: R_D      = 287.
   REAL, PARAMETER :: CP       = 7.*R_D/2.
   REAL, PARAMETER :: XLV      = 2.5E6
   REAL, PARAMETER :: XLF      = 3.50E5
   REAL, PARAMETER :: RHOWATER = 1000.
   REAL, PARAMETER :: STBOLT   = 5.67051E-8
   REAL, PARAMETER :: KARMAN   = 0.4
#define FATAL_ERROR(M) call noah_{tag}_fatal( M )"""


STUB = """
!  ORACLE BUILD ONLY: the wrf_error_fatal stand-in.
      SUBROUTINE noah_{t}_fatal ( MSG )
      IMPLICIT NONE
      CHARACTER(LEN=*), INTENT(IN) :: MSG
      WRITE(*,'(A)') 'NOAH_{T}_FATAL: '//TRIM(MSG)
      STOP 9
      END SUBROUTINE noah_{t}_fatal
"""

# ---------------------------------------------------------------------------------------
# The four negative controls.  Each changes a DIFFERENT KIND of thing, because a mutant set
# that only ever perturbs constants does not test whether the harness would notice a moved
# branch or a mis-set loop bound.
# ---------------------------------------------------------------------------------------
MUTANTS = {
    "1": (
        "constant: virtual-temperature factor 0.61 -> 0.62 in SFLX",
        "         T2V = SFCTMP * (1.0+ 0.61 * Q2 )",
        "         T2V = SFCTMP * (1.0+ 0.62 * Q2 )",
    ),
    "2": (
        "branch: SHDFAC >= SHDMAX becomes SHDFAC > SHDMAX in SFLX",
        "         IF ( SHDFAC >= SHDMAX ) THEN",
        "         IF ( SHDFAC > SHDMAX ) THEN",
    ),
    "3": (
        "loop bound: SSTEP's soil-water update starts at layer 2, so layer 1 is never written",
        """      DDZ = - ZSOIL (1)
      DO K = 1,NSOIL
         IF (K /= 1) DDZ = ZSOIL (K - 1) - ZSOIL (K)
         SH2OOUT (K) = SH2OIN (K) + CI (K) + WPLUS / DDZ""",
        """      DDZ = - ZSOIL (1)
      DO K = 2,NSOIL
         IF (K /= 1) DDZ = ZSOIL (K - 1) - ZSOIL (K)
         SH2OOUT (K) = SH2OIN (K) + CI (K) + WPLUS / DDZ""",
    ),
    "4": (
        "the port's own bound: NSOLD 20 -> 3, so the NOAH_IERR overflow path must fire",
        "        INTEGER, PARAMETER :: NSOLD = 20",
        "        INTEGER, PARAMETER :: NSOLD = 3",
    ),
}


def rename_module(text: str, tag: str) -> str:
    """Rename the module and install the standalone constants/fatal stub."""
    assert text.count(OLD_USE) == 1, f"USE block anchor matched {text.count(OLD_USE)} times"
    text = text.replace(OLD_USE, new_use(tag))
    assert text.count("END MODULE module_sf_noahlsm") == 1
    text = text.replace("END MODULE module_sf_noahlsm",
                        STUB.format(t=tag, T=tag.upper()) + f"\nEND MODULE module_sf_noahlsm_{tag}")
    assert text.count("MODULE module_sf_noahlsm\n") == 1
    return text.replace("MODULE module_sf_noahlsm\n", f"MODULE module_sf_noahlsm_{tag}\n")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--ported", required=True, type=Path)
    ap.add_argument("--reference", required=True, type=Path)
    ap.add_argument("--outdir", type=Path, default=Path("."))
    args = ap.parse_args()

    written = []

    ref = rename_module(args.reference.read_text(), "ref")
    (args.outdir / "noah_ref.F90").write_text(ref)
    written.append(("noah_ref.F90", args.reference, "the pre-port core, module renamed"))

    ported_raw = args.ported.read_text()
    new = rename_module(ported_raw, "new")
    (args.outdir / "noah_new.F90").write_text(new)
    written.append(("noah_new.F90", args.ported, "the ported core, module renamed"))

    for tag, (note, old, repl) in MUTANTS.items():
        assert ported_raw.count(old) == 1, \
            f"mutant {tag} anchor matched {ported_raw.count(old)} times, expected 1"
        mut = rename_module(ported_raw.replace(old, repl), "new")
        mut = mut.replace("MODULE module_sf_noahlsm_new\n",
                          f"MODULE module_sf_noahlsm_new\n!  MUTANT {tag}: {note}\n", 1)
        (args.outdir / f"noah_mut{tag}.F90").write_text(mut)
        written.append((f"noah_mut{tag}.F90", args.ported, note))

    def sha(p: Path) -> str:
        return hashlib.sha256(p.read_bytes()).hexdigest()

    lines = [
        "ORACLE SOURCE PROVENANCE",
        "",
        "Generated by make_oracle_sources.py.  Each file below is derived from a TRACKED source",
        "by the edits named against it and by nothing else; re-run the generator and compare the",
        "hashes to verify.  The reference copy must come from the PINNED PRE-PORT COMMIT, never",
        "from HEAD -- once the port is committed, HEAD is the ported source and the comparison",
        "would be the change against itself.",
        "",
        f"ported source     {args.ported}",
        f"                  sha256 {sha(args.ported)}",
        f"reference source  {args.reference}",
        f"                  sha256 {sha(args.reference)}",
        "",
        "Common to every derived file: the module is renamed, the",
        "module_model_constants/module_wrf_error USE block becomes seven PARAMETERs with the",
        "identical values plus a fatal stub, and one stub subroutine is appended.",
        "",
    ]
    for name, src, note in written:
        lines.append(f"{name}")
        lines.append(f"  sha256 {sha(args.outdir / name)}")
        lines.append(f"  edit   {note}")
    (args.outdir / "oracle_provenance.txt").write_text("\n".join(lines) + "\n")

    for name, _, note in written:
        print(f"{name:20s} {sha(args.outdir / name)}  {note}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
