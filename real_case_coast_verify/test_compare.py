#!/glade/u/apps/opt/conda/envs/npl/bin/python
"""End-to-end comparison self-test; preserve every run beneath ./_selftest/."""

import csv
import math
import os
from pathlib import Path
import subprocess
import sys
import tempfile


ROOT = Path(__file__).resolve().parent
EXPECTED_VARIABLES = {
    "T2", "Q2", "PSFC", "TSK", "HFX", "LH", "GRDFLX", "UST", "PBLH",
    "U10", "V10", "SWDOWN", "GLW", "OLR", "RAIN", "SMOIS1", "SMOIS2",
    "TSLB1", "SH2O1", "CLDFRA",
}
SOIL_VARIABLES = {"SMOIS1", "SMOIS2", "TSLB1", "SH2O1"}
PLOTS = ["lead_rmse.png"] + [f"maps_{name}.png" for name in ("T2", "TSK", "HFX", "LH", "RAIN", "SMOIS1")]


def rows(path):
    with path.open(newline="", encoding="utf-8") as stream:
        return list(csv.DictReader(stream))


def close(actual, expected, description):
    value = float(actual)
    assert math.isclose(value, expected, rel_tol=0.0, abs_tol=1e-5), f"{description}: {value} != {expected}"


def run(command, log_path, env):
    result = subprocess.run(command, cwd=ROOT, env=env, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, text=True, check=False)
    log_path.write_text(result.stdout, encoding="utf-8")
    print(result.stdout, end="", flush=True)
    if result.returncode:
        raise RuntimeError(f"Command failed (exit {result.returncode}): {' '.join(map(str, command))}\n{result.stdout}")
    return result.stdout


def validate(output, stdout, skip_first):
    count = 4 if skip_first else 5
    expected_bias = 0.5 if skip_first else 0.5 * 4 / 5
    stats_rows = rows(output / "stats.csv")
    stats = {(row["var"], row["mask"]): row for row in stats_rows}
    expected_keys = {(name, mask) for name in EXPECTED_VARIABLES for mask in ("all", "land", "water")
                     if name not in SOIL_VARIABLES or mask != "water"}
    assert set(stats) == expected_keys
    assert len(stats_rows) == len(expected_keys)
    close(stats["T2", "land"]["bias"], expected_bias, "T2 land bias")
    close(stats["T2", "land"]["rmse"], 0.5 * math.sqrt(4 / count), "T2 land RMSE")
    close(stats["T2", "all"]["bias"], expected_bias / 2, "T2 all bias")
    close(stats["T2", "water"]["bias"], 0, "T2 water bias")
    close(stats["T2", "water"]["rmse"], 0, "T2 water RMSE")
    for mask in ("all", "land", "water"):
        close(stats["HFX", mask]["rmse"], 0, f"HFX {mask} RMSE")
        close(stats["HFX", mask]["corr"], 1, f"HFX {mask} correlation")
        expected_n = count * (2000 if mask == "all" else 1000)
        assert int(stats["T2", mask]["n"]) == expected_n
    for name in SOIL_VARIABLES:
        assert int(stats[name, "all"]["n"]) == count * 1000
        assert int(stats[name, "land"]["n"]) == count * 1000
    for (name, mask), row in stats.items():
        if name != "T2":
            close(row["rmse"], 0, f"{name} {mask} identical RMSE")

    identity = {row["var"]: row for row in rows(output / "t0_identity.csv")}
    assert set(identity) == EXPECTED_VARIABLES
    for name, row in identity.items():
        close(row["max_abs_diff"], 0, f"{name} t0 identity")

    lead_rows = rows(output / "lead.csv")
    land_leads = {float(row["lead_hours"]): row for row in lead_rows if row["var"] == "T2" and row["mask"] == "land"}
    assert set(land_leads) == (set(range(1, 5)) if skip_first else set(range(5)))
    assert len(lead_rows) == count * len(expected_keys)
    if not skip_first:
        close(land_leads[0]["rmse"], 0, "T2 land lead 0 RMSE")
    close(land_leads[2]["rmse"], 0.5, "T2 land lead 2 RMSE")
    for lead, row in land_leads.items():
        assert row["time"] == f"2020-07-15_{int(lead):02d}:00:00"

    class_rows = rows(output / "byclass.csv")
    assert len(class_rows) == 10
    assert {int(row["class"]) for row in class_rows} == {2, 14}
    for row in class_rows:
        assert int(row["ncells"]) == 500
        close(row["bias"], expected_bias if row["var"] == "T2" else 0, f"Class {row['class']} {row['var']} bias")

    assert "Paired times: 5" in stdout
    assert "REF-only times: 0" in stdout
    assert "GPU-only times: 1" in stdout
    summary_path = output / "summary.md"
    assert summary_path.is_file()
    summary = summary_path.read_text(encoding="utf-8")
    assert "| Paired times | 5 |" in summary
    assert "| GPU-only times | 1 |" in summary
    assert "Final accumulated rain: 2020-07-15_04:00:00" in summary
    assert str(summary_path) == stdout.strip().splitlines()[-1]
    for filename in PLOTS:
        path = output / filename
        assert path.is_file() and path.stat().st_size > 1000, f"Missing or empty plot: {path}"
        with path.open("rb") as stream:
            assert stream.read(8) == b"\x89PNG\r\n\x1a\n", f"Invalid PNG: {path}"


def main():
    base = ROOT / "_selftest"
    base.mkdir(exist_ok=True)
    run_dir = Path(tempfile.mkdtemp(prefix="run_", dir=base))
    temp_dir = run_dir / "tmp"
    temp_dir.mkdir()
    env = os.environ.copy()
    env.update({"TMPDIR": str(temp_dir), "MPLCONFIGDIR": str(run_dir / ".mplconfig"),
                "PYTHONDONTWRITEBYTECODE": "1", "MPI4PY_RC_INITIALIZE": "false", "MPI4PY_RC_FINALIZE": "false"})
    inputs = run_dir / "input"
    run([sys.executable, str(ROOT / "make_synthetic.py"), str(inputs)], run_dir / "make_synthetic.log", env)
    for skip_first in (False, True):
        output = run_dir / ("skip_first" if skip_first else "all_frames")
        command = [sys.executable, str(ROOT / "compare_coast.py"), "--ref", str(inputs / "ref"),
                   "--gpu", str(inputs / "gpu"), "--label", "Synthetic coast comparison", "--out", str(output)]
        if skip_first:
            command.append("--skip-first")
        stdout = run(command, run_dir / f"{output.name}.log", env)
        validate(output, stdout, skip_first)
        print(f"Assertions passed: {output.name}", flush=True)
    print(f"Self-test artifacts retained: {run_dir}", flush=True)
    print("PASS", flush=True)


if __name__ == "__main__":
    main()
