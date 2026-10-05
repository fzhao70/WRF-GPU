#!/usr/bin/env python3
"""Land-use (USGS, 28 classes) maps of the coastal cases, read from what the model sees.

Reads <res>/wrfinput_d01 (falls back to <res>/geo_em.d01.nc) for 5km, 2.5km and 1km and writes
  landuse_<res>.png       one map per grid
  landuse_all.png         the three grids side by side
  landuse_fractions.csv   cell share of every class on every grid
"""
import os
import sys
import numpy as np
import netCDF4 as nc
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.colors import ListedColormap, BoundaryNorm
import cartopy.crs as ccrs
import cartopy.feature as cfeature

B = os.path.dirname(os.path.abspath(__file__))
RES = ["5km", "2.5km", "1km"]

USGS = {
    1: ("Urban and built-up", "#d7191c"),
    2: ("Dryland cropland/pasture", "#f5e08a"),
    3: ("Irrigated cropland/pasture", "#e8c547"),
    4: ("Mixed dry/irrigated cropland", "#d9b44a"),
    5: ("Cropland/grassland mosaic", "#c9d77a"),
    6: ("Cropland/woodland mosaic", "#9dbb61"),
    7: ("Grassland", "#b8e186"),
    8: ("Shrubland", "#c2a66b"),
    9: ("Mixed shrub/grassland", "#d2bf8c"),
    10: ("Savanna", "#e6ab02"),
    11: ("Deciduous broadleaf forest", "#4daf4a"),
    12: ("Deciduous needleleaf forest", "#7fbf7b"),
    13: ("Evergreen broadleaf forest", "#1b7837"),
    14: ("Evergreen needleleaf forest", "#00441b"),
    15: ("Mixed forest", "#5a9e3c"),
    16: ("Water (ocean)", "#c6dbef"),
    17: ("Herbaceous wetland", "#66c2a4"),
    18: ("Wooded wetland", "#238b45"),
    19: ("Barren/sparse", "#bdbdbd"),
    20: ("Herbaceous tundra", "#d9d9d9"),
    21: ("Wooded tundra", "#a6a6a6"),
    22: ("Mixed tundra", "#969696"),
    23: ("Bare ground tundra", "#737373"),
    24: ("Snow or ice", "#ffffff"),
    25: ("Playa", "#fdd0a2"),
    26: ("Lava", "#252525"),
    27: ("White sand", "#fff5eb"),
    28: ("Inland water (lakes)", "#2171b5"),
}


def load(res):
    f = os.path.join(B, res, "wrfinput_d01")
    if os.path.exists(f):
        d = nc.Dataset(f)
        lu = d["LU_INDEX"][0].astype(int)
        lm = d["LANDMASK"][0]
        lat, lon = d["XLAT"][0], d["XLONG"][0]
        src = "wrfinput_d01"
    else:
        f = os.path.join(B, res, "geo_em.d01.nc")
        d = nc.Dataset(f)
        lu = d["LU_INDEX"][0].astype(int)
        lm = d["LANDMASK"][0]
        lat, lon = d["XLAT_M"][0], d["XLONG_M"][0]
        src = "geo_em.d01.nc"
    dx = d.getncattr("DX")
    return dict(lu=np.asarray(lu), lm=np.asarray(lm), lat=np.asarray(lat), lon=np.asarray(lon),
                src=src, dx=dx, n=lu.shape)


def draw(ax, g, cmap, norm, title):
    ax.set_extent([g["lon"].min(), g["lon"].max(), g["lat"].min(), g["lat"].max()],
                  crs=ccrs.PlateCarree())
    ax.pcolormesh(g["lon"], g["lat"], g["lu"], cmap=cmap, norm=norm, shading="nearest",
                  transform=ccrs.PlateCarree(), rasterized=True)
    ax.contour(g["lon"], g["lat"], g["lm"], levels=[0.5], colors="k", linewidths=0.4,
               transform=ccrs.PlateCarree())
    try:
        ax.add_feature(cfeature.STATES.with_scale("50m"), linewidth=0.3, edgecolor="0.3")
    except Exception:
        pass
    gl = ax.gridlines(draw_labels=True, linewidth=0.2, color="0.5")
    gl.top_labels = gl.right_labels = False
    gl.xlabel_style = gl.ylabel_style = {"size": 7}
    ax.set_title(title, fontsize=9)


def main():
    grids = {r: load(r) for r in RES if os.path.exists(os.path.join(B, r, "geo_em.d01.nc"))
             or os.path.exists(os.path.join(B, r, "wrfinput_d01"))}
    if not grids:
        sys.exit("no inputs found")
    present = sorted(set(np.unique(np.concatenate([g["lu"].ravel() for g in grids.values()]))))
    colors = [USGS[k][1] for k in present]
    cmap = ListedColormap(colors)
    bounds = np.arange(len(present) + 1) - 0.5
    norm = BoundaryNorm(bounds, cmap.N)
    remap = {k: i for i, k in enumerate(present)}

    rows = []
    for r, g in grids.items():
        g["idx"] = np.vectorize(remap.get)(g["lu"])
        tot = g["lu"].size
        for k in present:
            c = int((g["lu"] == k).sum())
            rows.append((r, k, USGS[k][0], c, 100.0 * c / tot))
        g["land_frac"] = 100.0 * float(g["lm"].mean())
        g["nclass_land"] = len([k for k in np.unique(g["lu"]) if k not in (16, 28)])

    with open(os.path.join(B, "landuse_fractions.csv"), "w") as fh:
        fh.write("grid,usgs_class,name,cells,percent\n")
        for r, k, name, c, p in rows:
            fh.write(f"{r},{k},{name},{c},{p:.3f}\n")

    proj = ccrs.Mercator(central_longitude=-91.5, latitude_true_scale=29.5)
    handles = [plt.Rectangle((0, 0), 1, 1, fc=USGS[k][1], ec="0.4", lw=0.3) for k in present]
    labels = [f"{k}: {USGS[k][0]}" for k in present]

    def title(r, g):
        ny, nx = g["n"]
        return (f"{r}  ({nx}x{ny}, dx={g['dx']/1000:g} km)\n"
                f"land {g['land_frac']:.1f}%, {g['nclass_land']} land classes  [{g['src']}]")

    for r, g in grids.items():
        g2 = dict(g, lu=g["idx"])
        fig = plt.figure(figsize=(9.0, 6.0))
        ax = fig.add_axes([0.05, 0.08, 0.58, 0.84], projection=proj)
        draw(ax, g2, cmap, norm, "USGS land use, coastal case " + title(r, g))
        fig.legend(handles, labels, loc="center left", bbox_to_anchor=(0.66, 0.5), fontsize=7,
                   frameon=False, title="LU_INDEX", title_fontsize=8)
        fig.savefig(os.path.join(B, f"landuse_{r}.png"), dpi=200)
        plt.close(fig)

    fig = plt.figure(figsize=(15.0, 5.6))
    w = 0.25
    for i, (r, g) in enumerate(grids.items()):
        ax = fig.add_axes([0.03 + i * (w + 0.035), 0.12, w, 0.76], projection=proj)
        draw(ax, dict(g, lu=g["idx"]), cmap, norm, title(r, g))
    fig.legend(handles, labels, loc="lower center", ncol=min(7, len(present)), fontsize=7,
               frameon=False, bbox_to_anchor=(0.45, -0.01))
    fig.suptitle("Coastal test case (centre 29.5N 91.5W, 2020-07-15): USGS land use (black line = LANDMASK coast)",
                 fontsize=10)
    fig.savefig(os.path.join(B, "landuse_all.png"), dpi=170, bbox_inches="tight")
    plt.close(fig)

    for r, g in grids.items():
        print(f"{r}: {g['src']} {g['n'][1]}x{g['n'][0]} land {g['land_frac']:.2f}% "
              f"land classes {g['nclass_land']}")


if __name__ == "__main__":
    main()
