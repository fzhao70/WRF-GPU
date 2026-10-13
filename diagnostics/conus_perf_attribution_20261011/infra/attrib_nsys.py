#!/usr/bin/env python3
"""Attribute WRF GPU time in independent, immutable Nsight Systems rank DBs.

Steps are zero-based, half-open intervals between marker START timestamps.
GPU launch/copy/set counts and bytes belong to the event's starting step;
their duration sums are clipped at that step's end. GPU unions also include
events that started before a step. Runtime API calls belong to their starting
step and retain their full host duration. MPI call durations are split at step
boundaries; only the UNION of MPI calls contributes to idle attribution.

MB means decimal MB. Gap records are real gaps between successive busy-union
components, split at step boundaries, with a strict >20 us threshold on each
piece. No artificial trace-edge operations are invented. The previous name
identifies the operation ending the earlier component; the next name identifies
the operation starting the later component. MPI flags use a strict >50% overlap.

Kernels are streamed once in start order, alongside copies and memsets. MPI
intervals are streamed separately and merged on demand. Python keeps step and
name aggregates, not event lists. SQLite's sorting workspace stays in memory
(no temporary files); input databases are never changed. Only the requested
output files are written, and no files are deleted.
"""

import argparse
import collections
import csv
import json
import os
import re
import sqlite3
import statistics


# First regex match wins. Use scoped case folding only for the NoahMP family.
# Trace 7708773's archived module_radiation_driver.f90 identifies lines 3077
# and 3113 as every-step flux accumulation, and 3144 as a cloud diagnostic.
# Keep these EXACT three names in physics_glue: treating them as radiation
# solver work marks every step as radiation. Other driver kernels retain the
# supplied radiation classification. These line-number exceptions are specific
# to this build and deliberately do not exclude the entire driver family.
CATEGORY_PATTERNS = [
    # Radiation solver/driver kernels. A step is a radiation step iff one of these runs in it.
    ("radiation", r"^(rrtmg_|mcica_|module_ra_)"),
    ("microphysics", r"^(mp_wsm6|module_mp_|mp_thompson|module_mp_thompson|mp_gt_driver|thompson|module_microphysics_driver_|module_microphysics_zero_out)|effectrad"),
    ("pbl", r"^(bl_ysu|module_bl_|module_pbl_driver_)"),
    ("surface_layer", r"^(module_sf_sfclay|sfclayrev|module_sf_sfclayrev)"),
    ("lsm", r"^((?i:noahmp|module_sf_noahmp|noahmpgpu|noahmpdriver)|module_sf_noahlsm|module_sf_sstskin|module_sf_lake|module_sf_ocean|module_sf_slab)"),
    ("surface_driver", r"^module_surface_driver_"),
    ("cumulus", r"^(module_cu_|module_cumulus_driver_)"),
    ("fdda", r"^(module_fdda|module_fddagd)"),
    ("dyn_acoustic", r"^(module_small_step_em_|module_ieva_em_|module_big_step_utilities_em_calc_coef_w)"),
    ("dyn_advection", r"^(module_advect_em_|module_em_rk_update_scalar|module_em_rk_scalar_tend)"),
    ("dyn_diffusion", r"^(module_diffusion_em_|module_big_step_utilities_em_calculate_km_kh)"),
    ("dyn_boundary", r"^(module_bc_|module_bc_em_)"),
    ("halo_pack", r"(pack|unpack|^rsl_|halo)"),
    ("physics_glue", r"^(module_big_step_utilities_em_phy_prep|module_big_step_utilities_em_moist_physics_|module_em_calculate_phy_tend|module_physics_addtendc_|module_diagnostics_driver_|module_big_step_utilities_em_conv_t_tendf|module_physics_|module_em_phys_|module_first_rk_step_part)"),
    # module_radiation_driver_* kernels: they also run on every non-radiation step (flux/cloud diagnostics),
    # so they must not mark a radiation step; kept as their own category.
    ("rad_driver_every_step", r"^module_radiation_driver_"),
    ("dyn_other", r"^(module_big_step_utilities_em_|module_em_|module_first_rk_step|module_solve_em|solve_em|module_adapt_timestep|adapt_timestep)"),
    ("other", r".*"),
]

DEFAULT_MARKER = "module_small_step_em_small_step_prep_144_gpu"
COPY_KINDS = (1, 2, 8, 10, 11, 12, 13)
COPY_LABELS = {1: "HtoD", 2: "DtoH", 8: "DtoD", 10: "PtoP",
               11: "UVM HtoD", 12: "UVM DtoH", 13: "UVM DtoD"}
API_GROUPS = ("cuLaunchKernel", "cuStreamSynchronize", "cuCtxSynchronize",
              "cuStreamWaitEvent", "cuEventSynchronize", "cuMemcpy", "other")
MPI_GROUPS = ("MPI_Wait", "MPI_Waitall", "MPI_Allreduce", "MPI_Isend", "MPI_Irecv")
MPI_TABLES = ("MPI_P2P_EVENTS", "MPI_START_WAIT_EVENTS",
              "MPI_COLLECTIVES_EVENTS", "MPI_OTHER_EVENTS")
COMPILED_CATEGORIES = [(name, re.compile(pattern)) for name, pattern in CATEGORY_PATTERNS]
ADVECT_SCALAR_RE = re.compile(r"^module_advect_em_advect_scalar_\d+_gpu")


def category_for(name):
    return next(category for category, regex in COMPILED_CATEGORIES if regex.search(name))


def bisect_right(values, value):
    """Standard upper-bound search, keeping imports to the requested modules."""
    lo, hi = 0, len(values)
    while lo < hi:
        mid = (lo + hi) // 2
        if value < values[mid]:
            hi = mid
        else:
            lo = mid + 1
    return lo


def pieces(markers, start, end):
    """Yield (step index, clipped start, clipped end) for an interval."""
    idx = max(0, bisect_right(markers, start) - 1)
    while idx < len(markers) - 1 and markers[idx] < end:
        left, right = max(start, markers[idx]), min(end, markers[idx + 1])
        if right > left:
            yield idx, left, right
        idx += 1


def add_span(steps, markers, start, end, key):
    for idx, left, right in pieces(markers, start, end):
        steps[idx][key] += right - left


def add_pair(mapping, key, duration, count=1):
    pair = mapping.get(key)
    if pair is None:
        mapping[key] = [duration, count]
    else:
        pair[0] += duration
        pair[1] += count


def mpi_column(name):
    return "mpi_" + (name[4:] if name.startswith("MPI_") else name)


def mpi_intervals(con, strings, steps, markers, notes):
    """Stream a union of MPI intervals, also accumulating call-time sums."""
    queries = []
    for table in MPI_TABLES:
        try:
            con.execute("SELECT start, end, textId FROM " + table + " LIMIT 0")
            name_expr = "textId"
        except sqlite3.OperationalError as error:
            if "no such table" in str(error):
                notes.append(table + " missing; no intervals available from this table")
                continue
            if "no such column" not in str(error) or "textId" not in str(error):
                raise
            con.execute("SELECT start, end FROM " + table + " LIMIT 0")
            name_expr = "NULL"
            notes.append(table + " has no textId; calls named MPI (included in mpi_other)")
        queries.append("SELECT start, end, " + name_expr + " AS textId FROM " + table
                       + " WHERE start < :finish AND end > :begin")
    if not queries:
        return
    sql = " UNION ALL ".join(queries) + " ORDER BY start, end"
    cursor = con.execute(sql, {"begin": markers[0], "finish": markers[-1]})
    union_start = union_end = None
    for start, end, text_id in cursor:
        if end < start:
            raise ValueError("MPI interval ends before it starts")
        name = strings.get(text_id, "MPI")
        group = name if name in MPI_GROUPS else "other"
        start, end = max(start, markers[0]), min(end, markers[-1])
        add_span(steps, markers, start, end, mpi_column(group) + "_ns")
        if union_start is None:
            union_start, union_end = start, end
        elif start <= union_end:
            union_end = max(union_end, end)
        else:
            yield union_start, union_end
            union_start, union_end = start, end
    if union_start is not None:
        yield union_start, union_end


class OverlapSweep:
    """Intersect ascending, disjoint queries with a streamed interval union."""

    def __init__(self, intervals):
        self.intervals = iter(intervals)
        self.current = next(self.intervals, None)

    def overlap(self, start, end):
        total = 0
        while self.current is not None and self.current[1] <= start:
            self.current = next(self.intervals, None)
        while self.current is not None and self.current[0] < end:
            left, right = self.current
            total += max(0, min(end, right) - max(start, left))
            if right > end:
                break
            self.current = next(self.intervals, None)
        return total

    def finish(self):
        # Account for MPI calls during GPU-busy time and after the final gap.
        for _ in self.intervals:
            pass
        self.current = None


def read_runtime(con, tables, strings, markers, steps, notes):
    table = "CUPTI_ACTIVITY_KIND_RUNTIME"
    if table not in tables:
        notes.append(table + " missing; runtime API counters are zero")
        return
    rows = con.execute("SELECT start, end, nameId FROM " + table
                       + " WHERE start >= ? AND start < ?", (markers[0], markers[-1]))
    for start, end, name_id in rows:
        if end is None or end < start:
            raise ValueError("Invalid runtime API interval")
        name = strings.get(name_id, "")
        if name.startswith("cuLaunchKernel"):
            group = "cuLaunchKernel"
        elif name.startswith("cuMemcpy"):
            group = "cuMemcpy"
        else:
            # Nsight can append ABI/version suffixes such as _v2 or _ptsz.
            group = next((g for g in API_GROUPS[1:5]
                          if name == g or name.startswith(g + "_")), "other")
        row = steps[bisect_right(markers, start) - 1]
        row["api_" + group + "_n"] += 1
        row["api_" + group + "_ns"] += end - start


def marker_times(con, strings, marker):
    ids = [key for key, name in strings.items() if name == marker]
    times = []
    if ids:
        sql = "SELECT start FROM CUPTI_ACTIVITY_KIND_KERNEL WHERE shortName IN ("
        sql += ",".join("?" for _ in ids) + ") ORDER BY start"
        times = [row[0] for row in con.execute(sql, ids)]
    if not times:
        candidates = con.execute(
            "SELECT s.value, count(*) AS n FROM CUPTI_ACTIVITY_KIND_KERNEL k "
            "JOIN StringIds s ON s.id = k.shortName GROUP BY s.value "
            "HAVING count(*) >= 10 ORDER BY n ASC, s.value LIMIT 20")
        listing = "\n".join("  {:8d}  {}".format(count, name) for name, count in candidates)
        raise ValueError("Marker {!r} has no launches. Choose --marker from the kernel names.\n"
                         "20 smallest launch counts >= 10 (count, short name):\n{}"
                         .format(marker, listing or "  (none)"))
    if len(times) < 2:
        raise ValueError("Marker {!r} has only one launch; at least two are required".format(marker))
    if any(b <= a for a, b in zip(times, times[1:])):
        raise ValueError("Marker starts are not strictly increasing; choose a once-per-step marker")
    return times


def public_step(raw, idx, markers, n_small_names):
    row = {"idx": idx, "start_ns": markers[idx] - markers[0],
           "wall_ms": (markers[idx + 1] - markers[idx]) / 1e6}
    for name in ("n_kernels", "n_rad_kernels", "n_advect_scalar_pd",
                 "n_advect_scalar", "n_rk_update_scalar"):
        row[name] = raw[name]
    for name in ("kernel_sum", "busy_union", "kernel_union", "copy_only", "idle",
                 "mpi_wait", "host_idle", "kernel_overlap", "kernel_carry_in"):
        row[name + "_ms"] = raw[name + "_ns"] / 1e6
    row["is_rad"] = row["n_rad_kernels"] > 0
    row["n_advance_w_launches"] = raw["n_advance_w_launches"]
    row["n_smallstep"] = raw["n_advance_w_launches"] / n_small_names if n_small_names else None
    for kind in COPY_KINDS:
        prefix = "cpy" + str(kind)
        row[prefix + "_n"] = raw[prefix + "_n"]
        row[prefix + "_mb"] = raw[prefix + "_bytes"] / 1e6
        row[prefix + "_ms"] = raw[prefix + "_ns"] / 1e6
    row["memset_n"] = raw["memset_n"]
    row["memset_ms"] = raw["memset_ns"] / 1e6
    for group in API_GROUPS:
        prefix = "api_" + group
        row[prefix + "_n"] = raw[prefix + "_n"]
        row[prefix + "_ms"] = raw[prefix + "_ns"] / 1e6
    for group in MPI_GROUPS + ("other",):
        prefix = mpi_column(group)
        row[prefix + "_ms"] = raw[prefix + "_ns"] / 1e6
    return row


def select_steps(rows, expected_substeps):
    non_rad = [row for row in rows if not row["is_rad"]]
    median = statistics.median(row["wall_ms"] for row in non_rad) if non_rad else None
    counts = dict.fromkeys(("total_steps", "radiation_steps", "edge_steps_excluded",
                           "radiation_steps_excluded", "outlier_steps_excluded",
                           "substep_mismatch_steps_excluded", "ordinary_steps"), 0)
    counts["total_steps"] = len(rows)
    counts["radiation_steps"] = len(rows) - len(non_rad)
    histogram = collections.Counter()
    for row in non_rad:
        n = row["n_smallstep"]
        histogram[format(n, ".12g") if n is not None else "unavailable"] += 1
    for idx, row in enumerate(rows):
        row["is_edge"] = idx == 0 or idx == len(rows) - 1
        row["is_outlier"] = not row["is_rad"] and median is not None and row["wall_ms"] >= 2 * median
        row["substep_mismatch"] = expected_substeps is not None and row["n_smallstep"] != expected_substeps
        if row["is_edge"]:
            reason, key = "edge", "edge_steps_excluded"
        elif row["is_rad"]:
            reason, key = "radiation", "radiation_steps_excluded"
        elif row["is_outlier"]:
            reason, key = "outlier", "outlier_steps_excluded"
        elif row["substep_mismatch"]:
            reason, key = "substep_mismatch", "substep_mismatch_steps_excluded"
        else:
            reason, key = "", "ordinary_steps"
        counts[key] += 1
        row["is_ordinary"] = not reason
        row["exclusion_reason"] = reason
    return counts, dict(sorted(histogram.items())), median


def analyze_connection(con, rank, marker, expected_substeps=None):
    """Read one rank; return small output aggregates and per-step rows."""
    con.execute("PRAGMA query_only = ON")
    con.execute("PRAGMA temp_store = MEMORY")
    con.execute("PRAGMA cache_size = -32768")
    tables = {row[0] for row in con.execute("SELECT name FROM sqlite_master WHERE type='table'")}
    strings = dict(con.execute("SELECT id, value FROM StringIds"))
    markers = marker_times(con, strings, marker)
    steps = [collections.defaultdict(int) for _ in markers[:-1]]
    kernel_steps = [{} for _ in steps]
    gap_steps = [{} for _ in steps]
    notes, small_names, unknown_kinds = [], set(), set()
    radiation_outside = {"before_first_marker": 0, "at_or_after_last_marker": 0}
    driver_glue_names = set()
    mpi = OverlapSweep(mpi_intervals(con, strings, steps, markers, notes))
    queries = ["SELECT start, end, 0 AS event_type, shortName AS name_key, 0 AS nbytes "
               "FROM CUPTI_ACTIVITY_KIND_KERNEL"]
    for table, query in (
        ("CUPTI_ACTIVITY_KIND_MEMCPY", "SELECT start, end, 1, copyKind, bytes FROM CUPTI_ACTIVITY_KIND_MEMCPY"),
        ("CUPTI_ACTIVITY_KIND_MEMSET", "SELECT start, end, 2, 0, bytes FROM CUPTI_ACTIVITY_KIND_MEMSET"),
    ):
        if table in tables:
            queries.append(query)
        else:
            notes.append(table + " missing; corresponding GPU counters are zero")
    events = con.execute(" UNION ALL ".join(queries) + " ORDER BY start, end, event_type, name_key")
    metadata = {}
    busy_end = kernel_end = markers[0]
    previous_name = None
    coverage_closed = False

    def idle_gap(start, end, previous, following):
        for idx, left, right in pieces(markers, start, end):
            duration = right - left
            mpi_ns = mpi.overlap(left, right)
            steps[idx]["mpi_wait_ns"] += mpi_ns
            if previous is not None and following is not None and duration > 20000:
                add_pair(gap_steps[idx], (previous, following, mpi_ns * 2 > duration), duration)

    for start, end, event_type, name_key, nbytes in events:
        if end is None or end < start:
            raise ValueError("Invalid GPU interval at timestamp {}".format(start))
        if event_type == 0:
            info = metadata.get(name_key)
            if info is None:
                name = strings.get(name_key, "<StringIds:{}>".format(name_key))
                info = (name, category_for(name), name.startswith("module_small_step_em_advance_w"),
                        name.startswith("module_advect_em_advect_scalar_pd"),
                        bool(ADVECT_SCALAR_RE.match(name)), name.startswith("module_em_rk_update_scalar"))
                metadata[name_key] = info
                if info[2]:
                    small_names.add(name)
                if info[1] == "physics_glue" and name.startswith("module_radiation_driver_"):
                    driver_glue_names.add(name)
            name = info[0]
        elif event_type == 1:
            name = "memcpy" + str(name_key)
            if name_key not in COPY_KINDS:
                unknown_kinds.add(name_key)
        else:
            name = "memset"
        idx = bisect_right(markers, start) - 1
        if event_type == 0 and info[1] == "radiation":
            if idx < 0:
                radiation_outside["before_first_marker"] += 1
            elif idx >= len(steps):
                radiation_outside["at_or_after_last_marker"] += 1
        if 0 <= idx < len(steps):
            row = steps[idx]
            duration = min(end, markers[idx + 1]) - start
            if event_type == 0:
                row["n_kernels"] += 1
                row["kernel_sum_ns"] += duration
                row["n_rad_kernels"] += info[1] == "radiation"
                row["n_advance_w_launches"] += info[2]
                row["n_advect_scalar_pd"] += info[3]
                row["n_advect_scalar"] += info[4]
                row["n_rk_update_scalar"] += info[5]
                add_pair(kernel_steps[idx], name, duration)
            else:
                prefix = "cpy" + str(name_key) if event_type == 1 else "memset"
                row[prefix + "_n"] += 1
                row[prefix + "_ns"] += duration
                row[prefix + "_bytes"] += nbytes or 0
        if coverage_closed:
            continue
        if start >= markers[-1]:
            idle_gap(busy_end, markers[-1], previous_name, name)
            coverage_closed = True
            continue
        left, right = max(start, markers[0]), min(end, markers[-1])
        if right <= left:
            continue
        if event_type == 0:
            # Uncovered suffixes of intervals in start order form the union.
            add_span(steps, markers, max(left, kernel_end), right, "kernel_union_ns")
            kernel_end = max(kernel_end, right)
            # Diagnose carry-in, since the requested kernel_sum uses starts only.
            carry_start = markers[idx + 1] if idx >= 0 else markers[0]
            if end > carry_start:
                add_span(steps, markers, carry_start, end, "kernel_carry_in_ns")
        if left > busy_end:
            idle_gap(busy_end, left, previous_name, name)
        if right > busy_end:
            add_span(steps, markers, max(left, busy_end), right, "busy_union_ns")
            busy_end, previous_name = right, name
    if not coverage_closed:
        idle_gap(busy_end, markers[-1], previous_name, None)
    mpi.finish()
    read_runtime(con, tables, strings, markers, steps, notes)
    if not small_names:
        notes.append("No advance_w kernels launched; n_smallstep is unavailable")
    if unknown_kinds:
        notes.append("Memcpy kinds {} contribute to busy/copy-only unions but have no requested kind columns"
                     .format(sorted(unknown_kinds)))
    if driver_glue_names:
        notes.append("Every-step flux/cloud diagnostic kernels classified as physics_glue: "
                     + ", ".join(sorted(driver_glue_names)))
    if any(radiation_outside.values()):
        notes.append("Radiation launches outside bounded steps: before first marker={before_first_marker}, "
                     "at/after last marker={at_or_after_last_marker}".format(**radiation_outside))

    max_error_ns, max_relative_error = 0, 0.0
    bounds_ok = True
    for idx, row in enumerate(steps):
        wall = markers[idx + 1] - markers[idx]
        row["copy_only_ns"] = row["busy_union_ns"] - row["kernel_union_ns"]
        row["idle_ns"] = wall - row["busy_union_ns"]
        row["host_idle_ns"] = row["idle_ns"] - row["mpi_wait_ns"]
        row["kernel_overlap_ns"] = row["kernel_sum_ns"] - row["kernel_union_ns"]
        error = abs(row["kernel_union_ns"] + row["copy_only_ns"]
                    + row["mpi_wait_ns"] + row["host_idle_ns"] - wall)
        max_error_ns = max(max_error_ns, error)
        max_relative_error = max(max_relative_error, error / wall)
        bounds_ok = bounds_ok and (0 <= row["kernel_union_ns"] <= row["busy_union_ns"] <= wall
                                  and 0 <= row["mpi_wait_ns"] <= row["idle_ns"])
        if sum(pair[0] for pair in kernel_steps[idx].values()) != row["kernel_sum_ns"]:
            raise ValueError("Kernel duration accounting mismatch")
    identity = {"formula": "kernel_union + copy_only + mpi_wait + host_idle == wall",
                "max_abs_error_ns": max_error_ns, "max_relative_error": max_relative_error,
                "partition_bounds_ok": bounds_ok,
                "passed": bounds_ok and max_relative_error < 0.001}
    if not identity["passed"]:
        raise ValueError("Rank {} failed the timing identity/bounds check: {}".format(rank, identity))
    rows = [public_step(raw, idx, markers, len(small_names)) for idx, raw in enumerate(steps)]
    counts, histogram, non_rad_median = select_steps(rows, expected_substeps)
    ordinary = [idx for idx, row in enumerate(rows) if row["is_ordinary"]]
    kernel_totals, gap_totals = {}, {}
    for idx in ordinary:
        for name, (duration, count) in kernel_steps[idx].items():
            add_pair(kernel_totals, name, duration, count)
        for key, (duration, count) in gap_steps[idx].items():
            add_pair(gap_totals, key, duration, count)
    means = {}
    if ordinary:
        omitted = {"idx", "start_ns", "is_rad", "is_edge", "is_outlier", "substep_mismatch",
                   "is_ordinary", "exclusion_reason"}
        for key in rows[0]:
            if key not in omitted:
                values = [rows[idx][key] for idx in ordinary]
                means[key] = statistics.mean(values) if all(v is not None for v in values) else None
    categories = rank_categories(kernel_totals, means, len(ordinary)) if ordinary else {}
    wall_intervals = [row["wall_ms"] for row in rows]
    ordinary_hist = collections.Counter(format(rows[idx]["n_smallstep"], ".12g")
                                         if rows[idx]["n_smallstep"] is not None else "unavailable"
                                         for idx in ordinary)
    summary = {"rank": rank, "marker_launches": len(markers), "first_marker_start_ns": markers[0],
               "marker_interval_ms": {"median": statistics.median(wall_intervals),
                                      "min": min(wall_intervals), "max": max(wall_intervals)},
               "step_counts": counts, "non_radiation_wall_median_ms": non_rad_median,
               "ordinary_step_indices": ordinary, "advance_w_distinct_names": sorted(small_names),
               "advance_w_distinct_count": len(small_names), "smallstep_histogram": histogram,
               "ordinary_smallstep_histogram": dict(sorted(ordinary_hist.items())),
               "ordinary_step_means": means, "categories": categories,
               "radiation_launches_outside_steps": radiation_outside,
               "radiation_driver_glue_exceptions": sorted(driver_glue_names),
               "gpu_idle_fraction": means["idle_ms"] / means["wall_ms"] if means else None,
               "identity_check": identity, "notes": notes}
    if means and means["kernel_carry_in_ms"] > 0:
        notes.append("kernel_overlap is the requested kernel_sum - kernel_union; boundary carry-in "
                     "can lower it. See kernel_carry_in_ms for durations of earlier-starting kernels.")
    return {"summary": summary, "rows": rows, "kernels": kernel_totals, "gaps": gap_totals}


def rank_categories(kernels, means, count):
    categories = {name: {"value_per_step": 0.0, "launches_per_step": 0.0, "unit": "ms"}
                  for name, _ in CATEGORY_PATTERNS}
    for name, (duration, launches) in kernels.items():
        category = categories[category_for(name)]
        category["value_per_step"] += duration / count / 1e6
        category["launches_per_step"] += launches / count
    pseudos = [("kernel_sum_total", "kernel_sum_ms", "ms", "n_kernels"),
               ("kernel_union", "kernel_union_ms", "ms", None),
               ("copy_only", "copy_only_ms", "ms", None),
               ("mpi_wait", "mpi_wait_ms", "ms", None),
               ("host_idle", "host_idle_ms", "ms", None),
               ("kernel_overlap", "kernel_overlap_ms", "ms", None),
               ("wall", "wall_ms", "ms", None),
               ("n_kernels", "n_kernels", "launches", "n_kernels"),
               ("memset", "memset_ms", "ms", "memset_n")]
    for kind in COPY_KINDS:
        prefix = "cpy" + str(kind)
        pseudos.extend([(prefix + "_ms", prefix + "_ms", "ms", prefix + "_n"),
                        (prefix + "_mb", prefix + "_mb", "MB", prefix + "_n")])
    for category, key, unit, launches in pseudos:
        categories[category] = {"value_per_step": means[key], "unit": unit,
                                "launches_per_step": means[launches] if launches else None}
    for category, values in categories.items():
        values["share_of_kernel_sum"] = (
            values["value_per_step"] / means["kernel_sum_ms"] if means["kernel_sum_ms"]
            and (category in dict(CATEGORY_PATTERNS) or category == "kernel_sum_total") else None)
    return categories


def aggregate(results, label):
    rank_summaries = [result["summary"] for result in results]
    empty = [s["rank"] for s in rank_summaries if not s["step_counts"]["ordinary_steps"]]
    if empty:
        raise ValueError("No ordinary steps on rank(s) {}. Inspect steps_rank*.csv and the selection counts; "
                         "cannot form an equal-rank mean.".format(empty))
    nranks = len(results)
    rank0 = next((s for s in rank_summaries if s["rank"] == 0), None)
    kernel_sum_mean = statistics.mean(s["ordinary_step_means"]["kernel_sum_ms"] for s in rank_summaries)
    category_rows = []
    for category in rank_summaries[0]["categories"]:
        entries = [s["categories"][category] for s in rank_summaries]
        values = [v["value_per_step"] for v in entries]
        value = statistics.mean(values)
        category_rows.append({
            "label": label, "category": category, "ms_per_step_mean": value,
            "ms_min_rank": min(values), "ms_max_rank": max(values),
            "rank0_ms": rank0["categories"][category]["value_per_step"] if rank0 else None,
            "launches_per_step_mean": statistics.mean(v["launches_per_step"] for v in entries)
            if entries[0]["launches_per_step"] is not None else None,
            "share_of_kernel_sum": value / kernel_sum_mean if kernel_sum_mean
            and (category in dict(CATEGORY_PATTERNS) or category == "kernel_sum_total") else None,
            "unit": entries[0]["unit"],
        })
    kernels, gaps = {}, {}
    for result in results:
        summary = result["summary"]
        n = summary["step_counts"]["ordinary_steps"]
        for name, (duration, count) in result["kernels"].items():
            entry = kernels.setdefault(name, {"label": label, "kernel": name,
                "category": category_for(name), "ms_per_step": 0.0, "launches_per_step": 0.0,
                "rank0_ms_per_step": 0.0 if rank0 else None})
            entry["ms_per_step"] += duration / n / 1e6 / nranks
            entry["launches_per_step"] += count / n / nranks
            if summary["rank"] == 0:
                entry["rank0_ms_per_step"] = duration / n / 1e6
        for (previous, following, mpi), (duration, count) in result["gaps"].items():
            entry = gaps.setdefault((previous, following, mpi), {"label": label, "prev": previous,
                "next": following, "mpi": "yes" if mpi else "no", "ms_per_step": 0.0,
                "count_per_step": 0.0})
            entry["ms_per_step"] += duration / n / 1e6 / nranks
            entry["count_per_step"] += count / n / nranks
    for entry in kernels.values():
        entry["mean_us_per_launch"] = entry["ms_per_step"] * 1000 / entry["launches_per_step"]
    for entry in gaps.values():
        entry["mean_gap_us"] = entry["ms_per_step"] * 1000 / entry["count_per_step"]
    kernel_rows = sorted(kernels.values(), key=lambda r: (-r["ms_per_step"], r["kernel"]))
    gap_rows = sorted(gaps.values(), key=lambda r: (-r["ms_per_step"], r["prev"], r["next"], r["mpi"]))
    return category_rows, kernel_rows, gap_rows


def write_csv(path, rows, fieldnames=None):
    if fieldnames is None:
        fieldnames = list(rows[0])
    with open(path, "w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=fieldnames)
        writer.writeheader()
        writer.writerows(rows)


def print_rank(summary, kernels):
    rank, counts = summary["rank"], summary["step_counts"]
    interval = summary["marker_interval_ms"]
    print("\n=== Rank {} ===".format(rank), flush=True)
    print("Marker launches: {}; interval ms median={:.6f} min={:.6f} max={:.6f}".format(
        summary["marker_launches"], interval["median"], interval["min"], interval["max"]))
    print("advance_w distinct kernel names: {}".format(summary["advance_w_distinct_count"]))
    print("Steps: total={total_steps}, radiation={radiation_steps}, edges excluded={edge_steps_excluded}, "
          "radiation excluded after edges={radiation_steps_excluded}, outliers excluded={outlier_steps_excluded}, "
          "substep mismatches excluded={substep_mismatch_steps_excluded}, ordinary used={ordinary_steps}".format(**counts))
    print("n_smallstep histogram (all non-radiation steps): " + json.dumps(summary["smallstep_histogram"]))
    print("n_smallstep histogram (ordinary steps): " + json.dumps(summary["ordinary_smallstep_histogram"]))
    means = summary["ordinary_step_means"]
    if means:
        print("Ordinary means ms/step: wall={wall_ms:.6f}, kernel_sum={kernel_sum_ms:.6f}, "
              "kernel_union={kernel_union_ms:.6f}, copy_only={copy_only_ms:.6f}, "
              "mpi_wait={mpi_wait_ms:.6f}, host_idle={host_idle_ms:.6f}, "
              "kernel_overlap={kernel_overlap_ms:.6f}".format(**means))
        print("Ordinary launches/step: kernels={n_kernels:.3f}, n_smallstep={n_smallstep}, "
              "advect_scalar_pd={n_advect_scalar_pd:.3f}, advect_scalar={n_advect_scalar:.3f}, "
              "rk_update_scalar={n_rk_update_scalar:.3f}".format(**means))
        print("GPU idle fraction: {:.6%}".format(summary["gpu_idle_fraction"]))
        print("Kernel categories (ms/step, launches/step, share of kernel sum):")
        for category, _ in CATEGORY_PATTERNS:
            entry = summary["categories"][category]
            print("  {:18s} {:11.6f} {:10.3f} {:8.3%}".format(category, entry["value_per_step"],
                  entry["launches_per_step"], entry["share_of_kernel_sum"] or 0.0))
        print("Copies (kind, ms/step, MB/step, count/step):")
        for kind in COPY_KINDS:
            prefix = "cpy" + str(kind)
            print("  {:2d} {:8s} {:11.6f} {:12.6f} {:10.3f}".format(kind, COPY_LABELS[kind],
                  means[prefix + "_ms"], means[prefix + "_mb"], means[prefix + "_n"]))
        other = sorted(((name, pair[0] / counts["ordinary_steps"] / 1e6)
                        for name, pair in kernels.items() if category_for(name) == "other"),
                       key=lambda item: (-item[1], item[0]))
        print("Other kernels (ms/step):")
        for name, duration in other:
            print("  {:.9f}  {}".format(duration, name))
        if not other:
            print("  (none)")
        if (summary["categories"]["other"]["share_of_kernel_sum"] or 0.0) >= 0.03:
            print("REVIEW: 'other' is >=3% of kernel_sum; names listed above.")
    identity = summary["identity_check"]
    print("Identity kernel_union + copy_only + mpi_wait + host_idle == wall: {}; "
          "max error={} ns ({:.9%}); partition bounds={}".format(
              "PASS" if identity["passed"] else "FAIL", identity["max_abs_error_ns"],
              identity["max_relative_error"], "PASS" if identity["partition_bounds_ok"] else "FAIL"))
    for note in summary["notes"]:
        print("Note: " + note)
    print("=== End rank {} ===".format(rank), flush=True)


def parse_ranks(value):
    ranks = set()
    for part in value.split(","):
        match = re.fullmatch(r"\s*(\d+)(?:\s*-\s*(\d+))?\s*", part)
        if not match:
            raise argparse.ArgumentTypeError("ranks must be comma-separated numbers/ranges, e.g. 0-7 or 0,2-4")
        start = int(match.group(1))
        end = int(match.group(2)) if match.group(2) is not None else start
        if end < start:
            raise argparse.ArgumentTypeError("rank ranges must be ascending")
        ranks.update(range(start, end + 1))
    return sorted(ranks)


def positive_int(value):
    try:
        parsed = int(value)
    except ValueError as error:
        raise argparse.ArgumentTypeError("must be a positive integer") from error
    if parsed <= 0:
        raise argparse.ArgumentTypeError("must be a positive integer")
    return parsed


def run(args):
    pass_dir = os.path.abspath(os.path.expanduser(args.pass_dir))
    out_dir = os.path.abspath(os.path.expanduser(args.out)) if args.out else os.path.join(pass_dir, "attrib")
    paths = [(rank, os.path.join(pass_dir, "traces", "rank{}.sqlite".format(rank))) for rank in args.ranks]
    for _, path in paths:
        if not os.path.isfile(path):
            raise ValueError("Missing rank database: " + path)
    os.makedirs(out_dir, exist_ok=True)
    print("Label: {}; marker: {}; ranks: {}".format(args.label, args.marker, args.ranks), flush=True)
    print("Output: " + out_dir, flush=True)
    results = []
    for rank, path in paths:
        started = os.times().elapsed
        print("Reading rank {}: {}".format(rank, path), flush=True)
        # Escape URI metacharacters in filesystem paths; immutable opens read-only.
        p = path.replace("%", "%25").replace("?", "%3F").replace("#", "%23")
        con = sqlite3.connect(f"file:{p}?immutable=1", uri=True)
        try:
            result = analyze_connection(con, rank, args.marker, args.substeps)
        finally:
            con.close()
        result["summary"]["elapsed_seconds"] = os.times().elapsed - started
        write_csv(os.path.join(out_dir, "steps_rank{}.csv".format(rank)), result.pop("rows"))
        print_rank(result["summary"], result["kernels"])
        print("Rank {} elapsed: {:.2f} seconds".format(rank, result["summary"]["elapsed_seconds"]), flush=True)
        results.append(result)
    categories, kernels, gaps = aggregate(results, args.label)
    write_csv(os.path.join(out_dir, "categories.csv"), categories)
    write_csv(os.path.join(out_dir, "kernels_top.csv"), kernels,
              ["label", "kernel", "category", "ms_per_step", "launches_per_step",
               "mean_us_per_launch", "rank0_ms_per_step"])
    write_csv(os.path.join(out_dir, "gaps_top.csv"), gaps,
              ["label", "prev", "next", "mpi", "ms_per_step", "count_per_step", "mean_gap_us"])
    rank_summaries = [result["summary"] for result in results]
    mean_wall = statistics.mean(s["ordinary_step_means"]["wall_ms"] for s in rank_summaries)
    mean_idle = statistics.mean(s["ordinary_step_means"]["idle_ms"] for s in rank_summaries)
    histogram = collections.Counter()
    for summary in rank_summaries:
        histogram.update(summary["smallstep_histogram"])
    summary = {
        "label": args.label, "marker": args.marker, "pass_dir": pass_dir, "out_dir": out_dir,
        "ranks": args.ranks, "expected_substeps": args.substeps,
        "aggregation": "Equal mean of per-rank ordinary-step means; absent names contribute zero.",
        "definitions": {
            "step_index": "Zero-based; intervals [marker_i.start, marker_(i+1).start).",
            "ordinary": "Exclude first/last intervals, radiation, wall >= 2*non-radiation median, then substep mismatches.",
            "exclusion_counts": "Exclusive in that order; radiation_steps separately counts radiation in all intervals.",
            "gpu_counts_and_sums": "Starts in the step; duration sums clipped at its end; full bytes assigned by start; MB=1e6 bytes.",
            "gpu_unions": "All overlapping events, including those starting before the step.",
            "kernel_overlap": "kernel_sum - kernel_union; carry-in can lower this start-attributed quantity.",
            "runtime": "Calls whose starts are in the step, with full call durations; concurrent calls may overlap.",
            "mpi": "Call durations split across steps; mpi_wait is GPU-idle intersection with the union of ALL MPI calls.",
            "gaps": "Real busy-component gaps clipped to steps; clipped length >20 us; MPI union overlap >50%.",
            "category_csv_units": "Fixed ms column names are retained for requested MB/count rows; consult unit.",
            "share_of_kernel_sum": "Ratio of rank-mean category duration to rank-mean kernel_sum; blank for pseudo-categories.",
        },
        "category_patterns": CATEGORY_PATTERNS,
        "per_rank": {str(s["rank"]): s for s in rank_summaries},
        "ordinary_step_mean_wall_ms": mean_wall, "categories": categories,
        "smallstep_histogram": dict(sorted(histogram.items())),
        "ordinary_launch_means": {key: statistics.mean(s["ordinary_step_means"][key] for s in rank_summaries)
                                  for key in ("n_advect_scalar_pd", "n_advect_scalar", "n_rk_update_scalar")},
        "gpu_idle_fraction": mean_idle / mean_wall,
        "gpu_idle_fraction_mean_over_ranks": statistics.mean(s["gpu_idle_fraction"] for s in rank_summaries),
        "identity_check": {"passed": all(s["identity_check"]["passed"] for s in rank_summaries),
                           "max_abs_error_ns": max(s["identity_check"]["max_abs_error_ns"] for s in rank_summaries),
                           "max_relative_error": max(s["identity_check"]["max_relative_error"] for s in rank_summaries)},
        "other_kernels": [row for row in kernels if row["category"] == "other"],
    }
    with open(os.path.join(out_dir, "summary.json"), "w", encoding="utf-8") as handle:
        json.dump(summary, handle, indent=2, allow_nan=False)
        handle.write("\n")
    print("\nEqual-rank ordinary-step means: wall={:.6f} ms, GPU idle={:.6%}".format(
        mean_wall, summary["gpu_idle_fraction"]))
    print("Categories (value/step in indicated units, rank min/max, rank 0):")
    for row in categories:
        print("  {:18s} {:12.6f} {:7s} [{:.6f}, {:.6f}] rank0={}".format(
            row["category"], row["ms_per_step_mean"], row["unit"], row["ms_min_rank"], row["ms_max_rank"],
            "{:.6f}".format(row["rank0_ms"]) if row["rank0_ms"] is not None else "unavailable"))
    print("Top 25 GPU idle gaps (>20 us; ms/step, count/step, mean us, MPI):")
    for row in gaps[:25]:
        print("  {:.6f}  {:.3f}  {:.3f}  {}  {} -> {}".format(
            row["ms_per_step"], row["count_per_step"], row["mean_gap_us"], row["mpi"], row["prev"], row["next"]))
    print("Other kernels, equal-rank mean (ms/step; rank0 ms/step):")
    for row in summary["other_kernels"]:
        print("  {:.9f}; {}  {}".format(row["ms_per_step"],
              "{:.9f}".format(row["rank0_ms_per_step"]) if row["rank0_ms_per_step"] is not None else "unavailable",
              row["kernel"]))
    if not summary["other_kernels"]:
        print("  (none)")
    print("Identity: {} (maximum error {} ns). Output written to {}".format(
        "PASS" if summary["identity_check"]["passed"] else "FAIL",
        summary["identity_check"]["max_abs_error_ns"], out_dir), flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("pass_dir", metavar="PASS_DIR", help="directory containing traces/rank<R>.sqlite")
    parser.add_argument("--label", required=True, help="label written to the outputs")
    parser.add_argument("--marker", default=DEFAULT_MARKER, help="once-per-step kernel short name")
    parser.add_argument("--ranks", type=parse_ranks, default=parse_ranks("0-7"), help="e.g. 0-7 (default) or 0,2-4")
    parser.add_argument("--substeps", type=positive_int,
                        help="require this acoustic small-step count (e.g. 7 or 10, not the namelist ns)")
    parser.add_argument("--out", metavar="DIR", help="output directory (default: PASS_DIR/attrib)")
    args = parser.parse_args()
    try:
        run(args)
    except (OSError, sqlite3.Error, ValueError) as error:
        parser.exit(2, "attrib_nsys.py: error: {}\n".format(error))


if __name__ == "__main__":
    main()
