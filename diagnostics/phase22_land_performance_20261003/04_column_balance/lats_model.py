# Predicted coastal step for the stock lats_to_mic north-row override (WRF frame/module_dm.F + RSL_LITE task_for_point.c),
# under two synchronisation models. Ocean step and cells/rank from the even split; land penalty 22 ms + 1.22 us x land (phase-22 fit).
import numpy as np
from netCDF4 import Dataset
from landsplit import ranks, ROOT
A, B = 0.022, 1.22e-6
for grid, px, py, T0, Ks in [("1km", 4, 2, 0.21849, [0, 480, 460, 440, 420, 410, 400, 380]),
                             ("1km", 2, 2, 0.38686, [0, 460, 420, 400]),
                             ("5km", 2, 2, 0.07259, [0, 120, 115, 110, 105, 100])]:
    land = (Dataset(f"{ROOT}/{grid}/wrfinput_d01")["XLAND"][0] < 1.5).astype(int)
    c0, _ = ranks(land, px, py); C0 = max(c0)
    print(f"{grid} {px}x{py}: K  maxcells maxland  sum-of-max  max-of-sum")
    for K in Ks:
        c, l = ranks(land, px, py, miny=K)
        syn = T0*max(c)/C0 + A + B*max(l)
        nos = max(T0*ci/C0 + (A if li else 0) + B*li for ci, li in zip(c, l))
        print(f"   {K:3d} {max(c):8d} {max(l):7d}  {syn:.4f}  {nos:.4f}   land/rank={l}")
