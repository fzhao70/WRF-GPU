import sys, numpy as np
from netCDF4 import Dataset
def split(n, p):
    # WRF-like even split of n mass points into p chunks
    b=[n*k//p for k in range(p+1)]; return [(b[k],b[k+1]) for k in range(p)]
for grid,px,py in [("5km",2,2),("2.5km",2,2),("1km",2,2),("1km",4,2)]:
    f=Dataset(f"real_case_coast_inputs/{grid}/wrfinput_d01")
    lm=f["LANDMASK"][0].astype(int); iv=f["IVGTYP"][0]; xi=f["XLAND"][0]
    ny,nx=lm.shape
    out=[]
    for j,(j0,j1) in enumerate(split(ny,py)):
        for i,(i0,i1) in enumerate(split(nx,px)):
            r=j*px+i; t=lm[j0:j1,i0:i1]
            out.append((r,t.size,int(t.sum())))
    tot=lm.sum()
    print(grid,f"{px}x{py}",nx,ny,"land",tot, "max/rank",max(o[2] for o in out), "mean/rank", tot//(px*py), [ (r,l) for r,s,l in out])
