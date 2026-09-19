#!/usr/bin/env python3
"""Transpose the 14 rtrnmc transport pools to (column, level).

Usage: python3 apply_lw14.py <input.F> <output.F>
Only allocation dimensions and rtrnmc element subscripts change. Regions use
unique source-text anchors, and every substitution has a fixed expected count.
"""
import re
import sys
from collections import Counter
from pathlib import Path


POOL_BOUNDS = {
    "r_atot": "nlayers",
    "r_atrans": "nlayers",
    "r_bbugas": "nlayers",
    "r_bbutot": "nlayers",
    "r_clrurad": "0:nlayers",
    "r_clrdrad": "0:nlayers",
    "r_uflux": "0:nlayers",
    "r_dflux": "0:nlayers",
    "r_urad": "0:nlayers",
    "r_drad": "0:nlayers",
    "r_uclfl": "0:nlayers",
    "r_dclfl": "0:nlayers",
    "r_secdiff": "nbndlw",
    "r_icldlyr": "nlayers",
}
FIRST_SUBSCRIPTS = {
    "lev": 66, "lev-1": 12, "0": 8, "lay": 6,
    "ibnd": 6, "ngb(igc)": 4, "iband": 1,
}
POOL_START = re.compile(r"\b(?:" + "|".join(POOL_BOUNDS) + r")\(")


def subscripts(body, start):
    """Return two verbatim subscripts and the offset after their balanced ')'."""
    depth, comma = 1, None
    for pos in range(start, len(body)):
        char = body[pos]
        if char == "(":
            depth += 1
        elif char == ")":
            depth -= 1
            if depth == 0:
                if comma is None:
                    raise ValueError("pool reference does not have two subscripts")
                return body[start:comma], body[comma + 1:pos], pos + 1
        elif char == "," and depth == 1:
            if comma is not None:
                raise ValueError("pool reference has more than two subscripts")
            comma = pos
    raise ValueError("unbalanced pool reference")


def transform(text):
    report, failures = [], []

    def check(label, expected, actual):
        report.append((label, expected, actual))
        # Explicit checks remain active even under python3 -O.
        if actual != expected:
            failures.append(f"{label}: expected {expected}, actual {actual}")

    def span(start_anchor, end_anchor):
        """Locate a region by two unique anchors, never by line numbers."""
        for anchor in (start_anchor, end_anchor):
            count = text.count(anchor)
            if count != 1:
                raise ValueError(f"anchor {anchor!r}: expected 1, actual {count}")
        lo = text.index(start_anchor)
        end = text.index(end_anchor)
        if end <= lo:
            raise ValueError("source anchors are out of order")
        return lo, end + len(end_anchor)

    def R_alloc():
        return span("      subroutine rtrnmc_alloc_pool(nlayers, nslot)",
                    "      end subroutine rtrnmc_alloc_pool\n")

    def R_rtrnmc():
        return span("      subroutine rtrnmc(nlayers, istart, iend, iout, pz, semiss, ncbands, &",
                    "      end subroutine rtrnmc\n")

    def edit(region, pattern, repl, expected, label):
        nonlocal text
        lo, hi = region
        new, actual = re.subn(pattern, repl, text[lo:hi], flags=re.M)
        check(label, expected, actual)
        if actual == expected:
            text = text[:lo] + new + text[hi:]
        return actual

    try:
        # A. Re-derive the allocation region before each counted substitution.
        n_alloc = 0
        for name, bound in POOL_BOUNDS.items():
            n_alloc += edit(
                R_alloc(),
                rf'(\ballocate\({name}\()({re.escape(bound)}),(nslot)(\)\))',
                r'\g<1>\g<3>,\g<2>\g<4>', 1, f"allocate {name}",
            )
        check("allocate", 14, n_alloc)

        # B. Scan balanced parentheses so ngb(igc) remains one subscript.
        lo, hi = R_rtrnmc()
        body = text[lo:hi]
        pieces, counts = [], Counter()
        cursor, n_seen = 0, 0
        for match in POOL_START.finditer(body):
            first, second, end = subscripts(body, match.end())
            n_seen += 1
            if second != "islot":
                continue
            pieces.append(body[cursor:match.end()])
            pieces.append(second + "," + first + ")")
            cursor = end
            counts[first] += 1
        pieces.append(body[cursor:])
        check("refs found", 103, n_seen)
        for first, expected in FIRST_SUBSCRIPTS.items():
            check(f"refs {first}", expected, counts[first])
        check("refs", 103, sum(counts.values()))
        if not failures:
            text = text[:lo] + "".join(pieces) + text[hi:]
    except ValueError as error:
        failures.append(str(error))
    return text, report, failures


def main():
    if len(sys.argv) != 3:
        print(__doc__.splitlines()[2], file=sys.stderr)
        return 2
    src, dst = map(Path, sys.argv[1:])
    try:
        if src.resolve() == dst.resolve() or (dst.exists() and src.samefile(dst)):
            raise ValueError("input and output must be different files")
        # Latin-1 is a byte-for-byte mapping; no newline or encoding changes.
        text, report, failures = transform(src.read_bytes().decode("latin-1"))
        print(f"{'label':<26} {'expected':>8} {'actual':>8}")
        for label, expected, actual in report:
            print(f"{label:<26} {expected:8d} {actual:8d}")
        if failures:
            print("\nFAILURES:")
            print("\n".join("  " + failure for failure in failures))
            return 1
        # No output is created or overwritten until every count has passed.
        dst.write_bytes(text.encode("latin-1"))
        print("\nLW14 APPLIED")
        return 0
    except (OSError, ValueError) as error:
        print(f"ERROR: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
