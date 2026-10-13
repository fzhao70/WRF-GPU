#!/usr/bin/env python3
"""Side-by-side ordinary-step attribution: ocean 1 km WSM6 / ocean 1 km Thompson (dry) / CONUS 6 km (steady, 7 small steps).

Inputs: attrib_nsys.py outputs (summary.json per_rank categories + ordinary_step_means, kernels_top.csv).
All values are the mean over traced ranks of the per-rank mean over ordinary steps (ms per step); with equal wall
per rank, categories + copy_only + mpi_wait + host_idle = wall exactly.
Two kernels are split out of their category because they are the ones that change between arms by >10 ms
(see RESULTS.md): module_em_init_zero_tendency_2125_gpu (scalar_tendf zeroing, from dyn_other) and
module_em_rk_update_scalar_1740_gpu (scalar_1 = scalar_old update, from dyn_advection).
Writes ../compare_table.csv and ../compare_table.md.
"""
import csv, json, os, sys

W = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ARMS = [  # label, attrib dir, columns per GPU, levels
    ("ocean_wsm6", W + "/runs/7795008/ocean/attrib", 124750, 60),
    ("ocean_thompson_dry", W + "/runs/7795009/ocean_thompson/attrib", 124750, 60),
    ("conus", W + "/runs/7795008/conus/attrib_ss7", 113000, 51),
]
SPLIT = {"module_em_init_zero_tendency_2125_gpu": ("dyn_other", "scalar_tendf_zero_2125"),
         "module_em_rk_update_scalar_1740_gpu": ("dyn_advection", "rk_update_scalar_1740")}
ROWS = [("dyn_acoustic", "dynamics: acoustic small steps"),
        ("dyn_advection", "dynamics: advection (excl. 1740)"),
        ("rk_update_scalar_1740", "  rk_update_scalar_1740 (writes scalar_old)"),
        ("dyn_diffusion", "dynamics: diffusion"),
        ("dyn_other", "dynamics: other RK (excl. 2125)"),
        ("scalar_tendf_zero_2125", "  init_zero_tendency_2125 (scalar_tendf=0)"),
        ("dyn_boundary", "dynamics: lateral boundary"),
        ("halo_pack", "halo pack/unpack kernels"),
        ("microphysics", "microphysics"),
        ("pbl", "PBL (YSU)"),
        ("surface_layer", "surface layer"),
        ("lsm", "LSM (Noah-MP)"),
        ("glue", "surface driver + physics glue"),
        ("copy_only", "memcpy/memset (GPU busy, no kernel)"),
        ("mpi_wait", "GPU idle in MPI (halo wait + imbalance)"),
        ("host_idle", "GPU idle, host work/launch/sync"),
        ("wall", "TOTAL ordinary step")]


BUSIEST = len(sys.argv) > 1 and sys.argv[1] == "--busiest"
SUF = "_busiest" if BUSIEST else ""


def busiest_kernels(d, rank):
    """Per-kernel ms/step on one rank for the two split kernels, from that rank's sqlite over its ordinary steps."""
    import sqlite3
    s = json.load(open(d + "/summary.json"))
    pd = s["pass_dir"]
    rows = list(csv.DictReader(open(f"{d}/steps_rank{rank}.csv")))
    pr = s["per_rank"][rank]
    ordinary = set(pr["ordinary_step_indices"])
    first = pr["first_marker_start_ns"]
    iv = [(first + int(float(r["start_ns"])), first + int(float(r["start_ns"])) + int(float(r["wall_ms"]) * 1e6))
          for r in rows if int(r["idx"]) in ordinary]
    c = sqlite3.connect(f"file:{pd}/traces/rank{rank}.sqlite?immutable=1", uri=True)
    out = {}
    import bisect
    starts = [a for a, _ in iv]
    for kname in SPLIT:
        sid = [x[0] for x in c.execute("select id from StringIds where value=?", (kname,))]
        tot = 0
        for st_, en in (c.execute("select start, end from CUPTI_ACTIVITY_KIND_KERNEL where shortName=?", (sid[0],)) if sid else []):
            i = bisect.bisect_right(starts, st_) - 1
            if i >= 0 and st_ < iv[i][1]:
                tot += en - st_
        out[kname] = tot / len(iv) / 1e6
    return out


def load(d):
    s = json.load(open(d + "/summary.json"))
    ranks = s["per_rank"]
    if BUSIEST:  # only the rank with the largest ordinary-step kernel time (the critical path)
        rb = max(ranks, key=lambda r: ranks[r]["ordinary_step_means"]["kernel_sum_ms"])
        ranks = {rb: ranks[rb]}
    cat = {}
    for r in ranks.values():
        for k, v in r["categories"].items():
            ms = v["value_per_step"] if isinstance(v, dict) else v
            cat.setdefault(k, []).append(ms)
    cat = {k: sum(v) / len(v) for k, v in cat.items()}
    m = {}
    for r in ranks.values():
        for k, v in r["ordinary_step_means"].items():
            m.setdefault(k, []).append(v)
    m = {k: sum(v) / len(v) for k, v in m.items()}
    kt = {r["kernel"]: float(r["ms_per_step"]) for r in csv.DictReader(open(d + "/kernels_top.csv"))}
    if BUSIEST:
        kt = busiest_kernels(d, list(ranks)[0])
    out = {k: cat.get(k, 0.0) for k in ("dyn_acoustic", "dyn_advection", "dyn_diffusion", "dyn_other", "dyn_boundary",
                                       "halo_pack", "microphysics", "pbl", "surface_layer", "lsm")}
    out["glue"] = cat.get("surface_driver", 0) + cat.get("physics_glue", 0) + cat.get("rad_driver_every_step", 0) + cat.get("other", 0)
    for kname, (parent, row) in SPLIT.items():
        v = kt.get(kname, 0.0)
        out[row] = v
        out[parent] -= v
    for k in ("copy_only", "mpi_wait", "host_idle"):
        out[k] = m[k + "_ms"]
    out["wall"] = m["wall_ms"]
    out["_check"] = sum(out[k] for k, _ in ROWS if k != "wall") - out["wall"]
    out["_m"] = m
    return out, sorted(ranks)


def main():
    data = {}
    for lab, d, ncol, nlev in ARMS:
        o, rk = load(d)
        data[lab] = (o, ncol * nlev, rk)
        print(f"{lab}: ranks {rk}; sum(rows) - wall = {o['_check']:.6f} ms; split kernels " + ", ".join(f"{k} {o[k]:.3f}" for k in ("scalar_tendf_zero_2125", "rk_update_scalar_1740")))
    oc, ncl_o, _ = data["ocean_wsm6"]
    th, _, _ = data["ocean_thompson_dry"]
    co, ncl_c, _ = data["conus"]
    ns = lambda v, n: v * 1e6 / n  # ms per step -> ns per column-level
    ex_tot = ns(co["wall"], ncl_c) - ns(oc["wall"], ncl_o)
    hdr = ["category", "ocean_wsm6_ms", "ocean_thompson_dry_ms", "conus_ms",
           "ocean_wsm6_ns_per_cl", "ocean_thompson_dry_ns_per_cl", "conus_ns_per_cl",
           "ratio_conus_over_ocean", "share_of_conus_excess_pct", "thompson_config_part_ns", "rest_part_ns"]
    rows = []
    for k, name in ROWS:
        a, b, c = oc[k], th[k], co[k]
        na, nb, nc = ns(a, ncl_o), ns(b, ncl_o), ns(c, ncl_c)
        rows.append([name, a, b, c, na, nb, nc, (nc / na) if na > 0 else float("nan"),
                     100 * (nc - na) / ex_tot, nb - na, nc - nb])
    with open(W + "/compare_table" + SUF + ".csv", "w", newline="") as f:
        w = csv.writer(f); w.writerow(hdr)
        for r in rows:
            w.writerow([r[0]] + [f"{x:.4f}" for x in r[1:]])
    with open(W + "/compare_table" + SUF + ".md", "w") as f:
        f.write("| category | ocean WSM6 ms | ocean Thompson dry ms | CONUS ms | ocean WSM6 ns/cl | ocean Thom. dry ns/cl | CONUS ns/cl | CONUS/ocean | share of excess | Thompson config ns/cl | moist+case ns/cl |\n")
        f.write("|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|\n")
        for r in rows:
            ratio = "-" if r[7] != r[7] else f"{r[7]:.2f}"
            f.write(f"| {r[0]} | {r[1]:.1f} | {r[2]:.1f} | {r[3]:.1f} | {r[4]:.2f} | {r[5]:.2f} | {r[6]:.2f} | {ratio} | {r[8]:.0f}% | {r[9]:+.2f} | {r[10]:+.2f} |\n")
    print(open(W + "/compare_table" + SUF + ".md").read())
    keys = ["n_kernels", "api_cuStreamSynchronize_n", "api_cuStreamSynchronize_ms", "api_cuEventSynchronize_n",
            "api_cuLaunchKernel_ms", "n_smallstep", "n_advect_scalar_pd", "n_advect_scalar", "n_rk_update_scalar",
            "cpy11_mb", "cpy12_mb", "cpy10_mb", "cpy1_mb", "idle_ms"]
    with open(W + "/compare_counts" + SUF + ".csv", "w", newline="") as f:
        w = csv.writer(f); w.writerow(["quantity"] + [a[0] for a in ARMS])
        for k in keys:
            w.writerow([k] + [f"{data[a[0]][0]['_m'].get(k, float('nan')):.2f}" for a in ARMS])
    print(open(W + "/compare_counts" + SUF + ".csv").read())


if __name__ == "__main__":
    main()
