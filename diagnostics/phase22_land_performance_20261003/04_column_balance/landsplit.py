# Land columns per rank for the WRF split, and for the stock lats_to_mic north-row override.
# Land column = Noah-MP column: XLAND < 1.5 and XICE < threshold (no sea ice in this case).
import sys, numpy as np
from netCDF4 import Dataset
ROOT="/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_coast_inputs"
def tfp(n, p):
    # RSL_LITE task_for_point: remainder spread at both ends
    q, rem = divmod(n, p); a = (rem//2)*(q+1); b = a + (p-rem)*q
    owner=[]
    for i in range(n):
        if i < a: P = i//(q+1)
        elif i < b: P = a//(q+1) + (i-a)//q
        else: P = a//(q+1) + (b-a)//q + (i-b)//(q+1)
        owner.append(P)
    return np.array(owner)
def ranks(land, px, py, miny=0):
    ny, nx = land.shape
    ox = tfp(nx, px)
    oy = tfp(ny, py) if miny == 0 else np.where(np.arange(ny) > ny-1-miny, 1, 0)
    cells=[];lands=[]
    for j in range(py):
        for i in range(px):
            m = np.outer(oy==j, ox==i)
            cells.append(int(m.sum())); lands.append(int(land[m].sum()))
    return cells, lands
if __name__ == "__main__":
    for grid, px, py in [("5km",2,2),("1km",2,2),("1km",4,2)]:
        f = Dataset(f"{ROOT}/{grid}/wrfinput_d01")
        land = (f["XLAND"][0] < 1.5).astype(int)
        ny, nx = land.shape
        c, l = ranks(land, px, py)
        print(f"{grid} {px}x{py} nx={nx} ny={ny} land={land.sum()} cells/rank={c} land/rank={l} max/mean={max(l)/np.mean(l):.2f}")
        row = land.sum(axis=1)
        print("  land fraction by south..north decile:", [round(float(row[k*ny//10:(k+1)*ny//10].sum())/(nx*(ny//10)),2) for k in range(10)])
