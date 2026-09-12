#!/usr/bin/env python3
"""Apply exactly one requested mutation, only to a copy below oracle/tmp."""
from pathlib import Path
import re
import sys

source, destination = map(Path, sys.argv[1:3])
mutant = sys.argv[3]
tmp = Path(__file__).resolve().parent / "tmp"
assert tmp in destination.resolve().parents
text = source.read_text()
name = "tridin_ysu_col" if mutant == "M3" else "bl_ysu_col"
match = re.search(r"(?mis)^ *subroutine " + name + r"\(.*?^ *end subroutine " + name + r"\b", text)
body = match.group()
if mutant == "M1":
    # All quantities at kts are already initialized. Skip its BEP forcing,
    # so detection does not depend on uninitialized stack contents.
    old = "do k = kts,kte\n       ad(k) = ad(k) - a_u2d(k)*dt2"
    new = old.replace("kts,kte", "kts+1,kte", 1)
    assert body.count(old) == 1
elif mutant == "M2":
    old = "hgamt = min(gamfac*hfx/cp,gamcrt)"
    new = "hgamt = min(-gamfac*hfx/cp,gamcrt)"
    assert body.count(old) == 2
elif mutant == "M3":
    # The terminal solution starts back-substitution. Swap its two adjacent
    # statements so f2(n) uses the preceding level's fk instead of the new fk.
    old = "       fk = 1./(cm(n)-cl(n)*aul(n-1))\n       f2(n) = fk*(r2(n)-cl(n)*f2(n-1))"
    new = "\n".join(reversed(old.splitlines()))
    assert body.count(old) == 1
else:
    raise ValueError(mutant)
changed = body.replace(old, new, 1)
destination.write_text(text[:match.start()] + changed + text[match.end():])
