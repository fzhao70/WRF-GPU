#!/usr/bin/env python3
"""RAD13: the S6 hunk of RAD_density/rad2_edit.py only -- name the 4-byte reduction scalar of the
step-1 McICA seed kernels explicitly (copy(seed_ierr)), removing the only new implicit clause of
the step-1 build. No step-2 (fused SW solver / rsw_kg_col) change."""
import sys, pathlib
TR = pathlib.Path(__file__).resolve().parent
old_r = "!$acc   private(iadv, rnum_adv) reduction(max:seed_ierr)\n"
new_r = "!$acc   private(iadv, rnum_adv) copy(seed_ierr) reduction(max:seed_ierr)\n"
for m in ("module_ra_rrtmg_lw.F", "module_ra_rrtmg_sw.F"):
    p = TR / "tree/WRFV4.8.0/phys" / m; s = p.read_text()
    if s.count(old_r) != 1: sys.exit(f"{m}: pattern count {s.count(old_r)}")
    p.write_text(s.replace(old_r, new_r))
print("rad13_s6: OK")
