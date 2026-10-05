import numpy as np
from netCDF4 import Dataset
def split(n,p): b=[n*k//p for k in range(p+1)]; return [(b[k],b[k+1]) for k in range(p)]
for grid,cfgs in [("5km",[(2,2),(4,1),(1,4)]),("2.5km",[(2,2),(4,1),(1,4)]),("1km",[(2,2),(4,1),(1,4),(4,2),(8,1),(2,4),(1,8)])]:
    lm=Dataset(f"real_case_coast_inputs/{grid}/wrfinput_d01")["LANDMASK"][0].astype(int); ny,nx=lm.shape
    for px,py in cfgs:
        l=[int(lm[j0:j1,i0:i1].sum()) for (j0,j1) in split(ny,py) for (i0,i1) in split(nx,px)]
        print(f"{grid:6s} {px}x{py}  max {max(l):7d}  mean {sum(l)//len(l):7d}  max/mean {max(l)/(sum(l)/len(l)):.2f}  pred penalty {22.2+1.2208e-3*max(l):6.1f} ms")
