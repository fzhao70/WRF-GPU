#!/usr/bin/env python3
"""Turn the all-water 5 km real case (real_case_5km_derecho_4a100) into an all-land test case.

Reads the source wrfinput_d01 / wrflowinp_d01 (never modified) and writes land copies into
./inputs.  Atmosphere, terrain height and the lateral boundaries are unchanged.  Land cover is a
block pattern of 12 USGS vegetated categories (no urban, water, ice, lake) and soil texture a
block pattern of USGS soil types 1..12, so every block exercises a different parameter set.
MMF groundwater inputs (EQZWT, RIVERBED, RECHCLIM, FDEPTH) are given smooth, spatially varying
values so opt_runsub=5 initialisation and lateral flow have something to act on.
"""
import shutil, sys
import numpy as np
import netCDF4 as nc

SRC = '/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_5km_derecho_4a100/inputs'
OUT = sys.argv[1] if len(sys.argv) > 1 else 'inputs'
WET = '--wet' in sys.argv   # snow patches that melt -> surface water input for every runoff scheme

VEG = np.array([2, 3, 5, 6, 7, 8, 10, 11, 13, 14, 15, 19])   # USGS categories, all vegetated/barren land
SOIL = np.arange(1, 13)                                        # USGS soil 1..12 (no organic/water/bedrock/ice)
BLOCK = 25                                                     # cells per pattern block

for f in ('wrfinput_d01', 'wrflowinp_d01'):
    shutil.copyfile(f'{SRC}/{f}', f'{OUT}/{f}')

d = nc.Dataset(f'{OUT}/wrfinput_d01', 'r+')
ny, nx = d['XLAND'].shape[1:]
jj, ii = np.meshgrid(np.arange(ny), np.arange(nx), indexing='ij')
bj, bi = jj // BLOCK, ii // BLOCK
veg = VEG[(bi + 3 * bj) % VEG.size].astype(np.int32)
soil = SOIL[(2 * bi + bj) % SOIL.size].astype(np.int32)
x, y = ii / (nx - 1), jj / (ny - 1)
smooth = 0.5 + 0.25 * np.sin(2 * np.pi * x) + 0.25 * np.cos(2 * np.pi * y)   # 0..1

nlu = d.dimensions['land_cat_stag'].size
nsc = d.dimensions['soil_cat_stag'].size
nsl = d['SMOIS'].shape[1]
tsk = d['TSK'][0]

def put(name, value):
    d[name][0] = np.broadcast_to(value, d[name].shape[1:])

put('XLAND', 1.0); put('LANDMASK', 1.0); put('LAKEMASK', 0.0); put('SEAICE', 0.0)
put('IVGTYP', veg); put('LU_INDEX', veg.astype(np.float32)); put('ISLTYP', soil)
put('LANDUSEF', (np.arange(1, nlu + 1)[:, None, None] == veg[None]).astype(np.float32))
onehot = (np.arange(1, nsc + 1)[:, None, None] == soil[None]).astype(np.float32)
put('SOILCTOP', onehot); put('SOILCBOT', onehot)
vegfra = 30.0 + 50.0 * smooth                                    # percent
put('VEGFRA', vegfra); put('SHDMAX', vegfra + 10.0); put('SHDMIN', vegfra - 20.0)
put('SHDAVG', vegfra)
put('LAI', 1.0 + 3.0 * smooth); put('ALBBCK', 0.18); put('SNOALB', 0.60)
put('SNOW', 0.0); put('SNOWH', 0.0); put('SNOWC', 0.0); put('CANWAT', 0.0)
sm = 0.20 + 0.08 * smooth                                       # below porosity of every soil 1..12
put('SMOIS', np.stack([sm + 0.01 * k for k in range(nsl)]))
put('SH2O', np.stack([sm + 0.01 * k for k in range(nsl)]))
put('TSLB', np.stack([tsk - 0.5 * k for k in range(nsl)]))
put('TMN', tsk - 2.0)
if WET:
    snowy = ((bi + bj) % 2 == 0)
    put('SNOW', np.where(snowy, 40.0, 0.0)); put('SNOWH', np.where(snowy, 0.15, 0.0))
    put('SNOWC', np.where(snowy, 1.0, 0.0))
    # near-saturated top soil in a third of the blocks (saturation-excess paths)
    wetb = ((bi + 2 * bj) % 3 == 0)
    put('SMOIS', np.where(wetb[None], np.stack([sm + 0.01 * k for k in range(nsl)]) + 0.05, d['SMOIS'][0]))
    put('SH2O', d['SMOIS'][0])
put('LAKE_DEPTH', 10.0)
# MMF groundwater: equilibrium water table 2..8 m deep, riverbed below it, 50..250 mm/yr recharge
eqzwt = -(2.0 + 6.0 * smooth)
put('EQZWT', eqzwt); put('RIVERBED', d['HGT'][0] + eqzwt - 1.0)
put('RECHCLIM', 50.0 + 200.0 * smooth); put('FDEPTH', 20.0 + 80.0 * smooth)
put('ZWT', eqzwt); put('WA', 4900.0); put('WT', 4900.0)
d.setncattr('TITLE_LAND', 'phase20 all-land conversion of real_case_5km_derecho_4a100')
d.close()

d = nc.Dataset(f'{OUT}/wrflowinp_d01', 'r+')
nt = d['VEGFRA'].shape[0]
for t in range(nt):
    d['SEAICE'][t] = 0.0
    d['VEGFRA'][t] = vegfra
    d['LAI'][t] = 1.0 + 3.0 * smooth
    d['ALBBCK'][t] = 0.18
d.close()
print(f'wrote {OUT}: {nx}x{ny}, veg {sorted(set(veg.ravel()))}, soil {sorted(set(soil.ravel()))}')
