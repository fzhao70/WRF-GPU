#!/glade/u/apps/opt/conda/envs/npl/bin/python
"""Write a deterministic, small WRF comparison fixture (existing files are kept)."""

import argparse
from datetime import datetime, timedelta
import os
from pathlib import Path

os.environ.setdefault("MPI4PY_RC_INITIALIZE", "false")
os.environ.setdefault("MPI4PY_RC_FINALIZE", "false")

import numpy as np
from netCDF4 import Dataset


SHAPE = (40, 50)
START = datetime(2020, 7, 15)
SURFACE_FIELDS = {
    "T2": (299.0, 2.0, "K"),
    "Q2": (0.014, 0.001, "kg kg-1"),
    "PSFC": (101200.0, 70.0, "Pa"),
    "TSK": (301.0, 3.0, "K"),
    "HFX": (60.0, 20.0, "W m-2"),
    "LH": (120.0, 25.0, "W m-2"),
    "GRDFLX": (8.0, 2.0, "W m-2"),
    "UST": (0.3, 0.04, "m s-1"),
    "PBLH": (900.0, 100.0, "m"),
    "U10": (5.0, 1.0, "m s-1"),
    "V10": (-1.0, 1.0, "m s-1"),
    "SWDOWN": (400.0, 30.0, "W m-2"),
    "GLW": (350.0, 12.0, "W m-2"),
    "OLR": (250.0, 15.0, "W m-2"),
}


def make_frame(lead, gpu=False):
    rng = np.random.default_rng(20200715 + lead)
    fields = {
        name: np.asarray(mean + std * rng.standard_normal(SHAPE), dtype=np.float32)
        for name, (mean, std, _) in SURFACE_FIELDS.items()
    }
    fields["T2"] += np.float32(0.15 * lead)
    fields["RAINNC"] = np.asarray(lead * (0.75 + 0.02 * rng.random(SHAPE)), dtype=np.float32)
    fields["RAINC"] = np.asarray(lead * (0.15 + 0.01 * rng.random(SHAPE)), dtype=np.float32)
    layer = np.arange(4, dtype=np.float32)[:, None, None]
    fields["SMOIS"] = np.asarray(0.22 + 0.02 * layer + 0.015 * rng.standard_normal((4,) + SHAPE), dtype=np.float32)
    fields["TSLB"] = np.asarray(295.0 - layer + rng.standard_normal((4,) + SHAPE), dtype=np.float32)
    fields["SH2O"] = np.asarray(0.9 * fields["SMOIS"], dtype=np.float32)
    fields["CLDFRA"] = np.asarray(rng.random((5,) + SHAPE), dtype=np.float32)
    fields["XLAND"] = np.full(SHAPE, 2.0, dtype=np.float32)
    fields["XLAND"][:, :25] = 1.0
    fields["LU_INDEX"] = np.full(SHAPE, 16, dtype=np.int32)
    fields["LU_INDEX"][:20, :25] = 2
    fields["LU_INDEX"][20:, :25] = 14
    if gpu:
        if lead >= 1:
            fields["T2"][:, :25] += np.float32(0.5)
        fields["HFX"] *= np.float32(1.0)
    return fields


def write_file(path, leads, gpu):
    with Dataset(path, "w", format="NETCDF4", clobber=False) as dataset:
        for name, size in (("Time", None), ("DateStrLen", 19), ("south_north", 40),
                           ("west_east", 50), ("bottom_top", 5), ("soil_layers_stag", 4)):
            dataset.createDimension(name, size)
        times = dataset.createVariable("Times", "S1", ("Time", "DateStrLen"))
        surface_dims = ("Time", "south_north", "west_east")
        for name, (_, _, unit) in SURFACE_FIELDS.items():
            dataset.createVariable(name, "f4", surface_dims).units = unit
        for name in ("RAINNC", "RAINC"):
            dataset.createVariable(name, "f4", surface_dims).units = "mm"
        for name in ("SMOIS", "TSLB", "SH2O"):
            dims = ("Time", "soil_layers_stag", "south_north", "west_east")
            dataset.createVariable(name, "f4", dims).units = "K" if name == "TSLB" else "m3 m-3"
        dataset.createVariable("CLDFRA", "f4", ("Time", "bottom_top", "south_north", "west_east")).units = "1"
        dataset.createVariable("XLAND", "f4", surface_dims)
        dataset.createVariable("LU_INDEX", "i4", surface_dims)
        dataset.TITLE = "Deterministic synthetic WRF CPU/GPU comparison"
        for index, lead in enumerate(leads):
            timestamp = (START + timedelta(hours=lead)).strftime("%Y-%m-%d_%H:%M:%S")
            times[index, :] = np.asarray(list(timestamp), dtype="S1")
            for name, values in make_frame(lead, gpu=gpu).items():
                dataset.variables[name][index] = values


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("outdir", type=Path)
    args = parser.parse_args()
    root = args.outdir.resolve()
    jobs = []
    for role in ("ref", "gpu"):
        for start, leads in ((0, [0, 1, 2]), (3, [3, 4, 5] if role == "gpu" else [3, 4])):
            timestamp = (START + timedelta(hours=start)).strftime("%Y-%m-%d_%H:%M:%S")
            jobs.append((root / role / f"wrfverify_d01_{timestamp}", leads, role == "gpu"))
    for path, _, _ in jobs:
        if path.exists():
            parser.error(f"Refusing to overwrite existing file: {path}")
    for path, leads, gpu in jobs:
        path.parent.mkdir(parents=True, exist_ok=True)
        write_file(path, leads, gpu)
    print(f"Synthetic input: {root} (5 REF frames, 6 GPU frames)")


if __name__ == "__main__":
    main()
