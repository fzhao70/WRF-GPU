"""Phase 38 decomposition A/B: per-arm step statistics from rsl.error.0000 'Timing for main' and wrfout comparison.

usage: python -I analyze.py RUN_DIR   (RUN_DIR = runs/<jobid> holding A1_4x2 B1_2x4 B2_2x4 A2_4x2)
Window 'steady' = steps whose end time t satisfies 04:00:00 < t <= 08:00:00; 'whole' = every step.
Radiation step = elapsed >= 3 x ordinary median (median over all steps of that window).
"""
import re
import sys
from datetime import datetime
from pathlib import Path

import numpy as np

PAT = re.compile(r"Timing for main \(dt=\s*([0-9.]+)\): time (\S+) on domain\s+1:\s+([0-9.]+) elapsed")
T0 = datetime(2030, 8, 1, 0, 0, 0)
ARMS = ["A1_4x2", "B1_2x4", "B2_2x4", "A2_4x2"]


def steps(arm_dir):
    out = []
    for line in (arm_dir / "rsl.error.0000").read_text().splitlines():
        m = PAT.search(line)
        if m:
            t = datetime.strptime(m.group(2).replace(":", "_"), "%Y-%m-%d_%H_%M_%S")
            out.append(((t - T0).total_seconds() / 3600.0, float(m.group(1)), float(m.group(3))))
    return np.array(out)


def stats(a):
    e = a[:, 2]
    med = np.median(e)
    rad = e >= 3 * med
    ordi = e[~rad]
    return dict(n=len(e), sum=e.sum(), mean=e.mean(), ord_median=np.median(ordi), ord_mean=ordi.mean(),
                n_rad=int(rad.sum()), rad_mean=e[rad].mean() if rad.any() else float("nan"))


def main():
    run = Path(sys.argv[1])
    res = {}
    for arm in ARMS:
        a = steps(run / arm)
        res[arm] = {"whole": stats(a), "steady": stats(a[(a[:, 0] > 4.0) & (a[:, 0] <= 8.0 + 1e-9)]),
                    "dts": a[:, 1], "times": a[:, 0]}
    hdr = "{:8s} {:7s} {:5s} {:9s} {:9s} {:10s} {:9s} {:5s} {:9s}".format(
        "arm", "window", "n", "sum_s", "mean_ms", "ordmed_ms", "ordmean", "n_rad", "rad_ms")
    print(hdr)
    for w in ("steady", "whole"):
        for arm in ARMS:
            s = res[arm][w]
            print("{:8s} {:7s} {:5d} {:9.2f} {:9.2f} {:10.2f} {:9.2f} {:5d} {:9.1f}".format(
                arm, w, s["n"], s["sum"], 1e3 * s["mean"], 1e3 * s["ord_median"], 1e3 * s["ord_mean"],
                s["n_rad"], 1e3 * s["rad_mean"]))
    same_dt = {arm: (len(res[arm]["dts"]) == len(res["A1_4x2"]["dts"]) and
                     np.array_equal(res[arm]["dts"], res["A1_4x2"]["dts"])) for arm in ARMS}
    print("dt sequence identical to A1:", same_dt)
    for w in ("steady", "whole"):
        for key in ("sum", "mean", "ord_median", "rad_mean"):
            a = np.array([res["A1_4x2"][w][key], res["A2_4x2"][w][key]])
            b = np.array([res["B1_2x4"][w][key], res["B2_2x4"][w][key]])
            print("{:7s} {:10s} 4x2 {:.5f} (repeat spread {:+.2f}%)  2x4 {:.5f} (repeat spread {:+.2f}%)  "
                  "2x4 vs 4x2 {:+.2f}%".format(w, key, a.mean(), 100 * (a[1] - a[0]) / a.mean(), b.mean(),
                                                100 * (b[1] - b[0]) / b.mean(), 100 * (b.mean() / a.mean() - 1)))


if __name__ == "__main__":
    main()
