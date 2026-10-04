#!/glade/u/apps/opt/conda/envs/npl/bin/python
"""Compare paired WRF frames without loading a time series into memory.

All field reads select one time index. Cloud fraction is reduced one vertical
level at a time; map storage consists only of two sums and a count per cell.
Statistics use jointly finite REF/GPU values and population standard deviations.
"""

import argparse
import csv
from dataclasses import dataclass
from datetime import datetime
import math
import os
from pathlib import Path
import sys

# The NPL netCDF4 build imports mpi4py. These tools only use serial netCDF I/O.
os.environ.setdefault("MPI4PY_RC_INITIALIZE", "false")
os.environ.setdefault("MPI4PY_RC_FINALIZE", "false")

import numpy as np
from netCDF4 import Dataset


@dataclass(frozen=True)
class Variable:
    name: str
    sources: tuple
    unit: str
    scale: float = 1.0
    layer: int | None = None
    land_only: bool = False


VARIABLES = (
    Variable("T2", ("T2",), "K"),
    Variable("Q2", ("Q2",), "g/kg", scale=1000.0),
    Variable("PSFC", ("PSFC",), "hPa", scale=0.01),
    Variable("TSK", ("TSK",), "K"),
    Variable("HFX", ("HFX",), "W m-2"),
    Variable("LH", ("LH",), "W m-2"),
    Variable("GRDFLX", ("GRDFLX",), "W m-2"),
    Variable("UST", ("UST",), "m s-1"),
    Variable("PBLH", ("PBLH",), "m"),
    Variable("U10", ("U10",), "m s-1"),
    Variable("V10", ("V10",), "m s-1"),
    Variable("SWDOWN", ("SWDOWN",), "W m-2"),
    Variable("GLW", ("GLW",), "W m-2"),
    Variable("OLR", ("OLR",), "W m-2"),
    Variable("RAIN", ("RAINNC", "RAINC"), "mm"),
    Variable("SMOIS1", ("SMOIS",), "m3 m-3", layer=0, land_only=True),
    Variable("SMOIS2", ("SMOIS",), "m3 m-3", layer=1, land_only=True),
    Variable("TSLB1", ("TSLB",), "K", layer=0, land_only=True),
    Variable("SH2O1", ("SH2O",), "m3 m-3", layer=0, land_only=True),
    Variable("CLDFRA", ("CLDFRA",), "1"),
)
UNITS = {variable.name: variable.unit for variable in VARIABLES}
MASK_NAMES = ("all", "land", "water")
MAP_VARIABLES = ("T2", "TSK", "HFX", "LH", "RAIN", "SMOIS1")
LEAD_VARIABLES = ("T2", "Q2", "PSFC", "TSK", "HFX", "LH", "SMOIS1", "CLDFRA")
CLASS_VARIABLES = ("T2", "TSK", "HFX", "LH", "SMOIS1")
STAT_COLUMNS = (
    "var", "mask", "ref_mean", "gpu_mean", "bias", "rmse", "ref_std",
    "rmse_over_ref_std", "corr", "n",
)
CLASS_COLUMNS = ("var", "class", "ncells", "ref_mean", "gpu_mean", "bias", "rmse")


@dataclass(frozen=True)
class Frame:
    path: Path
    index: int


def index_frames(directory):
    """Only Times is read in full; all meteorological data stay on disk."""
    files = sorted(path for path in directory.glob("wrfverify_d01_*") if path.is_file())
    if not files:
        raise ValueError(f"No wrfverify_d01_* files in {directory}")
    frames = {}
    for path in files:
        with Dataset(path) as dataset:
            if "Times" not in dataset.variables:
                raise ValueError(f"Missing Times in {path}")
            times = np.ma.filled(dataset.variables["Times"][:], b" ")
            if times.ndim != 2 or times.shape[1] != 19:
                raise ValueError(f"Expected Times(Time, DateStrLen=19) in {path}")
            for index, row in enumerate(times):
                timestamp = row.tobytes().decode("ascii").strip("\x00 ")
                datetime.strptime(timestamp, "%Y-%m-%d_%H:%M:%S")
                if timestamp in frames:
                    previous = frames[timestamp]
                    raise ValueError(
                        f"Duplicate time {timestamp}: {previous.path}[{previous.index}] "
                        f"and {path}[{index}]"
                    )
                frames[timestamp] = Frame(path, index)
    return frames, len(files)


class FrameReader:
    """Keep at most one file open for each stream."""

    def __init__(self):
        self.path = None
        self.dataset = None

    def __enter__(self):
        return self

    def open(self, path):
        if path != self.path:
            if self.dataset is not None:
                self.dataset.close()
                self.dataset = None
            self.dataset = Dataset(path)
            self.path = path
        return self.dataset

    def __exit__(self, *_):
        if self.dataset is not None:
            self.dataset.close()


def read_plane(dataset, name, frame_index, vertical=None):
    variable = dataset.variables[name]
    indices = []
    remaining = []
    for dimension in variable.dimensions:
        if dimension == "Time":
            indices.append(frame_index)
        elif vertical is not None and dimension == vertical[0]:
            indices.append(vertical[1])
        else:
            indices.append(slice(None))
            remaining.append(dimension)
    if remaining != ["south_north", "west_east"]:
        raise ValueError(f"Unexpected dimensions for {name}: {variable.dimensions}")
    # Convert before filling so integer variables can also represent missing data.
    values = np.ma.asarray(variable[tuple(indices)], dtype=np.float64)
    return np.asarray(values.filled(np.nan), dtype=np.float64)


def unavailable_reason(dataset, variable):
    missing = [name for name in variable.sources if name not in dataset.variables]
    if missing:
        return "missing " + ", ".join(missing)
    if variable.layer is not None:
        source = dataset.variables[variable.sources[0]]
        if "soil_layers_stag" not in source.dimensions:
            return f"{variable.sources[0]} has no soil_layers_stag dimension"
        depth = source.shape[source.dimensions.index("soil_layers_stag")]
        if depth <= variable.layer:
            return f"{variable.sources[0]} has no layer {variable.layer}"
    if variable.name == "CLDFRA":
        source = dataset.variables["CLDFRA"]
        if "bottom_top" not in source.dimensions:
            return "CLDFRA has no bottom_top dimension"
        if source.shape[source.dimensions.index("bottom_top")] == 0:
            return "CLDFRA has no vertical levels"
    return None


def read_derived(dataset, variable, frame_index):
    if variable.name == "CLDFRA":
        source = dataset.variables["CLDFRA"]
        levels = source.shape[source.dimensions.index("bottom_top")]
        values = read_plane(dataset, "CLDFRA", frame_index, ("bottom_top", 0))
        for level in range(1, levels):
            plane = read_plane(dataset, "CLDFRA", frame_index, ("bottom_top", level))
            np.maximum(values, plane, out=values)
        return values
    vertical = None if variable.layer is None else ("soil_layers_stag", variable.layer)
    values = read_plane(dataset, variable.sources[0], frame_index, vertical)
    if variable.name == "RAIN":
        values += read_plane(dataset, "RAINC", frame_index)
    if variable.scale != 1.0:
        values *= variable.scale
    return values


@dataclass
class Moments:
    n: int = 0
    sum_x: float = 0.0
    sum_y: float = 0.0
    sum_x2: float = 0.0
    sum_y2: float = 0.0
    sum_xy: float = 0.0
    sum_diff2: float = 0.0
    sum_diff: float = 0.0

    def add(self, ref, gpu, valid):
        """Accumulate float64 sums; return this frame's bias and RMSE."""
        x, y = ref[valid], gpu[valid]
        count = x.size
        if not count:
            return math.nan, math.nan
        difference = y - x
        sum_diff = float(np.sum(difference, dtype=np.float64))
        sum_diff2 = float(np.sum(difference * difference, dtype=np.float64))
        self.n += count
        self.sum_x += float(np.sum(x, dtype=np.float64))
        self.sum_y += float(np.sum(y, dtype=np.float64))
        self.sum_x2 += float(np.sum(x * x, dtype=np.float64))
        self.sum_y2 += float(np.sum(y * y, dtype=np.float64))
        self.sum_xy += float(np.sum(x * y, dtype=np.float64))
        self.sum_diff += sum_diff
        self.sum_diff2 += sum_diff2
        return sum_diff / count, math.sqrt(sum_diff2 / count)

    def statistics(self):
        names = STAT_COLUMNS[2:-1]
        if not self.n:
            return {**dict.fromkeys(names, math.nan), "n": 0}
        mean_x, mean_y = self.sum_x / self.n, self.sum_y / self.n
        variance_x = max(0.0, self.sum_x2 / self.n - mean_x * mean_x)
        variance_y = max(0.0, self.sum_y2 / self.n - mean_y * mean_y)
        std_x, std_y = math.sqrt(variance_x), math.sqrt(variance_y)
        rmse = math.sqrt(self.sum_diff2 / self.n)
        correlation = math.nan
        if std_x > 0 and std_y > 0:
            covariance = self.sum_xy / self.n - mean_x * mean_y
            correlation = float(np.clip(covariance / (std_x * std_y), -1.0, 1.0))
        return {
            "ref_mean": mean_x, "gpu_mean": mean_y, "bias": self.sum_diff / self.n,
            "rmse": rmse, "ref_std": std_x,
            "rmse_over_ref_std": rmse / std_x if std_x > 0 else math.nan,
            "corr": correlation, "n": self.n,
        }


class MapSums:
    def __init__(self, shape):
        self.ref_sum = np.zeros(shape, dtype=np.float64)
        self.gpu_sum = np.zeros(shape, dtype=np.float64)
        self.count = np.zeros(shape, dtype=np.int64)

    def add(self, ref, gpu, valid):
        np.add(self.ref_sum, ref, out=self.ref_sum, where=valid)
        np.add(self.gpu_sum, gpu, out=self.gpu_sum, where=valid)
        self.count += valid

    def means(self):
        ref = np.full(self.count.shape, np.nan)
        gpu = np.full(self.count.shape, np.nan)
        np.divide(self.ref_sum, self.count, out=ref, where=self.count > 0)
        np.divide(self.gpu_sum, self.count, out=gpu, where=self.count > 0)
        return ref, gpu


def write_csv(path, columns, rows):
    with path.open("w", newline="", encoding="utf-8") as stream:
        writer = csv.DictWriter(stream, fieldnames=columns, extrasaction="ignore")
        writer.writeheader()
        writer.writerows(rows)


def rain_statistics(final_rain, masks):
    if final_rain is None:
        return []
    ref, gpu = final_rain
    finite = np.isfinite(ref) & np.isfinite(gpu)
    rows = []
    for name, mask in masks.items():
        valid = finite & mask
        ref_mean = float(np.mean(ref[valid])) if np.any(valid) else math.nan
        gpu_mean = float(np.mean(gpu[valid])) if np.any(valid) else math.nan
        relative = (gpu_mean - ref_mean) / ref_mean if ref_mean != 0 else math.nan
        rows.append({"mask": name, "ref_mean": ref_mean, "gpu_mean": gpu_mean,
                     "relative_difference": relative})
    return rows


def markdown_table(columns, rows):
    def format_value(value):
        if isinstance(value, (float, np.floating)):
            return f"{value:.8g}" if math.isfinite(value) else "NaN"
        return str(value).replace("|", "\\|").replace("\n", " ")

    lines = ["| " + " | ".join(columns) + " |", "| " + " | ".join("---" for _ in columns) + " |"]
    lines.extend("| " + " | ".join(format_value(row[column]) for column in columns) + " |" for row in rows)
    return "\n".join(lines)


def write_summary(args, pairing, times, stats, t0, nonfinite, rain, byclass, notes, plots):
    sections = [
        f"# WRF GPU–CPU comparison: {args.label}",
        f"REF: `{args.ref}`  \nGPU: `{args.gpu}`  \n"
        f"Paired interval: `{times[0]}` to `{times[-1]}`.",
        "## Frame pairing",
        markdown_table(("item", "count"), [{"item": key, "count": value} for key, value in pairing.items()]),
        "## Conventions",
        "Bias is GPU minus REF. Statistics use jointly finite cells and float64 pooled sums; "
        "`n` counts cell/frame pairs, and `ref_std` is the population standard deviation. "
        "Undefined statistics (including zero-denominator ratios and constant-field correlations) are NaN. "
        "Masked netCDF fill values are treated as NaN. Missing variables are skipped for the affected file pair.",
        "XLAND and LU_INDEX come from the first paired REF frame. All soil statistics and soil maps "
        "use land only: soil `all` and `land` rows both use land cells, and soil `water` rows are omitted. "
        "Land-use classes require at least 50 land cells in that first frame.",
        f"First paired frame excluded from pooled, lead, class and time-mean statistics: **{args.skip_first}**. "
        "Lead hours are measured from the first paired time, even when it is excluded. "
        "The t0 check and non-finite counts include that frame; the rain totals/maps always use the final paired frame. "
        "The t0 maximum uses all jointly finite points, including water for soil variables. "
        "Non-finite counts cover the full derived 2-D fields in all paired frames, including soil water cells. "
        "Unpaired times do not enter any diagnostics. Time-mean maps use jointly finite samples per cell.",
        "## Pooled statistics",
    ]
    for mask in MASK_NAMES:
        rows = [{**row, "unit": UNITS[row["var"]]} for row in stats if row["mask"] == mask]
        columns = ("var", "unit") + STAT_COLUMNS[2:]
        sections.extend((f"### {mask.capitalize()}", markdown_table(columns, rows)))
    sections.extend((
        f"## First-frame identity: {times[0]}",
        markdown_table(("var", "max_abs_diff"), t0),
        "## Non-finite counts (all paired frames)",
        markdown_table(("var", "frames", "ref_nan", "ref_inf", "ref_nonfinite",
                        "gpu_nan", "gpu_inf", "gpu_nonfinite"), nonfinite),
        f"## Final accumulated rain: {times[-1]}",
        "Domain means are in mm. Relative difference is `(GPU - REF) / REF` (a fraction).",
        markdown_table(("mask", "ref_mean", "gpu_mean", "relative_difference"), rain)
        if rain else "RAIN is unavailable in the final paired frame.",
        "## By land-use class (land only)",
        markdown_table(CLASS_COLUMNS, byclass),
    ))
    if notes:
        sections.extend(("## Skipped variables", "\n".join(f"- {note}" for note in notes)))
    sections.extend(("## Plots", "\n".join(f"- [{name}]({name})" for name in plots)))
    (args.out / "summary.md").write_text("\n\n".join(sections) + "\n", encoding="utf-8")


def make_plots(args, leads, map_sums, final_rain, xland, final_time):
    # Keep matplotlib's font cache with this run's outputs, including in the sandbox.
    os.environ["MPLCONFIGDIR"] = str(args.out / ".mplconfig")
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    plots = []
    colors = {"land": "tab:green", "water": "tab:blue", "all": "tab:orange"}
    styles = {"land": "-", "water": "--", "all": ":"}
    figure, axes = plt.subplots(4, 2, figsize=(12, 13), constrained_layout=True)
    for ax, name in zip(axes.flat, LEAD_VARIABLES):
        plotted = False
        for mask in ("land", "water", "all"):
            rows = [row for row in leads if row["var"] == name and row["mask"] == mask]
            if rows:
                ax.plot([row["lead_hours"] for row in rows], [row["rmse"] for row in rows],
                        label=mask, color=colors[mask], linestyle=styles[mask], marker=".")
                plotted = True
        ax.set(title=name, xlabel="Lead hours", ylabel=f"RMSE ({UNITS[name]})")
        ax.grid(alpha=0.25)
        if plotted:
            ax.legend(fontsize="small")
        else:
            ax.text(0.5, 0.5, "No available data", ha="center", transform=ax.transAxes)
    figure.suptitle(args.label)
    figure.savefig(args.out / "lead_rmse.png", dpi=140)
    plt.close(figure)
    plots.append("lead_rmse.png")

    finite_land = xland[np.isfinite(xland)]
    coastline = (min(xland.shape) >= 2 and finite_land.size > 0
                 and finite_land.min() < 1.5 < finite_land.max())
    for name in MAP_VARIABLES:
        if name == "RAIN":
            if final_rain is None:
                continue
            finite = np.isfinite(final_rain[0]) & np.isfinite(final_rain[1])
            ref, gpu = (np.where(finite, field, np.nan) for field in final_rain)
            description = f"Final paired frame {final_time}"
        elif name in map_sums:
            ref, gpu = map_sums[name].means()
            description = "Time mean of included paired frames"
        else:
            continue
        difference = gpu - ref
        finite_ref, finite_gpu = ref[np.isfinite(ref)], gpu[np.isfinite(gpu)]
        if finite_ref.size and finite_gpu.size:
            lower, upper = min(finite_ref.min(), finite_gpu.min()), max(finite_ref.max(), finite_gpu.max())
        else:
            lower, upper = 0.0, 1.0
        if lower == upper:
            padding = max(abs(lower) * 0.001, 1e-6)
            lower, upper = lower - padding, upper + padding
        finite_difference = difference[np.isfinite(difference)]
        limit = float(np.max(np.abs(finite_difference))) if finite_difference.size else 1.0
        if limit == 0:
            limit = 1.0
        figure, axes = plt.subplots(1, 3, figsize=(15, 4.8), constrained_layout=True)
        for ax, field, title in zip(axes, (ref, gpu, difference), ("REF", "GPU", "GPU - REF")):
            diff_panel = title == "GPU - REF"
            artist = ax.imshow(field, origin="lower", interpolation="nearest",
                               cmap="RdBu_r" if diff_panel else "viridis",
                               vmin=-limit if diff_panel else lower,
                               vmax=limit if diff_panel else upper)
            if coastline:
                ax.contour(xland, levels=[1.5], colors="black", linewidths=0.6)
            ax.set(title=title, xlabel="west_east index", ylabel="south_north index")
            figure.colorbar(artist, ax=ax, shrink=0.8, label=UNITS[name])
        figure.suptitle(f"{args.label}: {name} — {description}")
        filename = f"maps_{name}.png"
        figure.savefig(args.out / filename, dpi=140)
        plt.close(figure)
        plots.append(filename)
    return plots


def compare(args):
    ref_frames, ref_file_count = index_frames(args.ref)
    gpu_frames, gpu_file_count = index_frames(args.gpu)
    times = sorted(ref_frames.keys() & gpu_frames.keys())
    ref_only = len(ref_frames.keys() - gpu_frames.keys())
    gpu_only = len(gpu_frames.keys() - ref_frames.keys())
    print(f"Paired times: {len(times)}\nREF-only times: {ref_only}\nGPU-only times: {gpu_only}", flush=True)
    if not times:
        raise ValueError("No paired times found")
    pairing = {
        "REF files": ref_file_count, "GPU files": gpu_file_count,
        "REF times": len(ref_frames), "GPU times": len(gpu_frames),
        "Paired times": len(times), "REF-only times": ref_only, "GPU-only times": gpu_only,
        "Frames included in statistics": len(times) - int(args.skip_first),
    }
    first = ref_frames[times[0]]
    with Dataset(first.path) as dataset:
        for name in ("XLAND", "LU_INDEX"):
            if name not in dataset.variables:
                raise ValueError(f"Missing required {name} in first paired REF file {first.path}")
        xland = read_plane(dataset, "XLAND", first.index)
        land_use = read_plane(dataset, "LU_INDEX", first.index)
    if xland.shape != land_use.shape:
        raise ValueError("XLAND and LU_INDEX grids differ")
    land = xland < 1.5
    masks = {"all": np.ones(xland.shape, dtype=bool), "land": land, "water": xland >= 1.5}
    finite_classes = land & np.isfinite(land_use)
    if np.any(land_use[finite_classes] != np.rint(land_use[finite_classes])):
        raise ValueError("LU_INDEX contains non-integer land-use classes")
    class_masks = {}
    for class_id in np.unique(land_use[finite_classes]):
        mask = land & (land_use == class_id)
        ncells = int(np.count_nonzero(mask))
        if ncells >= 50:
            class_masks[int(class_id)] = (mask, ncells)

    args.out.mkdir(parents=True, exist_ok=True)
    moments, class_moments, map_sums, nonfinite = {}, {}, {}, {}
    t0, leads, notes = [], [], []
    noted = set()
    final_rain = None
    start = datetime.strptime(times[0], "%Y-%m-%d_%H:%M:%S")
    with FrameReader() as ref_reader, FrameReader() as gpu_reader:
        for position, timestamp in enumerate(times):
            ref_frame, gpu_frame = ref_frames[timestamp], gpu_frames[timestamp]
            ref_dataset, gpu_dataset = ref_reader.open(ref_frame.path), gpu_reader.open(gpu_frame.path)
            lead_hours = (datetime.strptime(timestamp, "%Y-%m-%d_%H:%M:%S") - start).total_seconds() / 3600.0
            include = position > 0 or not args.skip_first
            print(f"Processing paired frame {position + 1}/{len(times)}: {timestamp}", flush=True)
            for variable in VARIABLES:
                available = True
                for role, dataset, frame in (("REF", ref_dataset, ref_frame), ("GPU", gpu_dataset, gpu_frame)):
                    reason = unavailable_reason(dataset, variable)
                    if reason is not None:
                        note = f"Skipping {variable.name} for {role} file {frame.path}: {reason}"
                        if note not in noted:
                            print(note, flush=True)
                            notes.append(note)
                            noted.add(note)
                        available = False
                if not available:
                    continue
                ref = read_derived(ref_dataset, variable, ref_frame.index)
                gpu = read_derived(gpu_dataset, variable, gpu_frame.index)
                if ref.shape != xland.shape or gpu.shape != xland.shape:
                    raise ValueError(f"Grid shape mismatch for {variable.name} at {timestamp}: "
                                     f"REF {ref.shape}, GPU {gpu.shape}, XLAND {xland.shape}")
                finite = np.isfinite(ref) & np.isfinite(gpu)
                counts = nonfinite.setdefault(variable.name, dict.fromkeys(
                    ("frames", "ref_nan", "ref_inf", "gpu_nan", "gpu_inf"), 0))
                counts["frames"] += 1
                for role, field in (("ref", ref), ("gpu", gpu)):
                    counts[f"{role}_nan"] += int(np.count_nonzero(np.isnan(field)))
                    counts[f"{role}_inf"] += int(np.count_nonzero(np.isinf(field)))
                if position == 0:
                    maximum = float(np.max(np.abs(gpu[finite] - ref[finite]))) if np.any(finite) else math.nan
                    t0.append({"var": variable.name, "max_abs_diff": maximum})
                if variable.name == "RAIN" and position == len(times) - 1:
                    final_rain = (ref, gpu)
                if not include:
                    continue
                if variable.land_only:
                    finite &= land
                for mask_name, mask in masks.items():
                    if variable.land_only and mask_name == "water":
                        continue
                    accumulator = moments.setdefault((variable.name, mask_name), Moments())
                    bias, rmse = accumulator.add(ref, gpu, finite & mask)
                    leads.append({"time": timestamp, "lead_hours": lead_hours, "var": variable.name,
                                  "mask": mask_name, "bias": bias, "rmse": rmse})
                if variable.name in CLASS_VARIABLES:
                    for class_id, (mask, _) in class_masks.items():
                        accumulator = class_moments.setdefault((variable.name, class_id), Moments())
                        accumulator.add(ref, gpu, finite & mask)
                if variable.name in MAP_VARIABLES and variable.name != "RAIN":
                    if variable.name not in map_sums:
                        map_sums[variable.name] = MapSums(xland.shape)
                    map_sums[variable.name].add(ref, gpu, finite)

    stats = []
    for mask_name in MASK_NAMES:
        for variable in VARIABLES:
            key = (variable.name, mask_name)
            if key in moments:
                stats.append({"var": variable.name, "mask": mask_name, **moments[key].statistics()})
    byclass = []
    for (name, class_id), accumulator in class_moments.items():
        byclass.append({"var": name, "class": class_id, "ncells": class_masks[class_id][1],
                        **accumulator.statistics()})
    nonfinite_rows = []
    for name, counts in nonfinite.items():
        nonfinite_rows.append({"var": name, **counts,
                               "ref_nonfinite": counts["ref_nan"] + counts["ref_inf"],
                               "gpu_nonfinite": counts["gpu_nan"] + counts["gpu_inf"]})
    rain = rain_statistics(final_rain, masks)
    write_csv(args.out / "stats.csv", STAT_COLUMNS, stats)
    write_csv(args.out / "t0_identity.csv", ("var", "max_abs_diff"), t0)
    write_csv(args.out / "lead.csv", ("time", "lead_hours", "var", "mask", "bias", "rmse"), leads)
    write_csv(args.out / "byclass.csv", CLASS_COLUMNS, byclass)
    plots = make_plots(args, leads, map_sums, final_rain, xland, times[-1])
    write_summary(args, pairing, times, stats, t0, nonfinite_rows, rain, byclass, notes, plots)
    print(args.out / "summary.md", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ref", required=True, type=Path, help="CPU reference directory")
    parser.add_argument("--gpu", required=True, type=Path, help="GPU directory")
    parser.add_argument("--label", required=True, help="Run label for the report and figures")
    parser.add_argument("--out", required=True, type=Path, help="Output directory")
    parser.add_argument("--skip-first", action="store_true", help="Exclude t0 from statistics and time means")
    args = parser.parse_args()
    args.ref, args.gpu, args.out = args.ref.resolve(), args.gpu.resolve(), args.out.resolve()
    try:
        compare(args)
    except (ValueError, OSError) as error:
        print(f"ERROR: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
