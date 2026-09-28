#!/usr/bin/env python3
"""Replace the rad3 spcvmc_sw_gpt in a tree's module_ra_rrtmg_sw.F with candidate H2 (h2_body.py).
usage: h2_apply.py <path to module_ra_rrtmg_sw.F>"""
import sys, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from h2_body import build_h2
P = pathlib.Path(sys.argv[1]); s = P.read_text()
orig = (pathlib.Path(__file__).resolve().parent.parent / "RAD_density/orig/module_ra_rrtmg_sw.F").read_text()
h = "      subroutine spcvmc_sw_gpt(klev, icpr, iw, jb, ibm, palbd, palbp, &\n"; t = "      end subroutine spcvmc_sw_gpt\n"
def cut(x):
    a = x.index(h); b = x.index(t, a) + len(t); return a, b
a, b = cut(s); rad3 = s[a:b]
if "(H2)" in rad3: sys.exit("already H2")
oa, ob = cut(orig)
new = build_h2(orig[oa:ob], rad3)
P.write_text(s[:a] + new + s[b:])
print("h2_apply: OK", P)
