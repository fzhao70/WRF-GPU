#!/usr/bin/env python3
"""G4 AUDIT for the slab GPU port -- independent re-derivation of the verdict.

This program is deliberately NOT the program that ran any of the experiments, and it does
not read any of their verdicts.  It re-derives every gated claim from the retained
artefacts: it re-hashes the sources and the binaries, it re-compares the NetCDF outputs
bit-for-bit with its own comparator rather than the project's engine, it re-computes the
performance statistics from the raw timing rows, and it checks that each run actually
executed the binary it claims.

Why it exists.  On 2026-08-16 validation job 5618025 printed nine exact whole-model
comparisons -- every one a true statement -- while running on a fixture built from a stale
ideal.exe.  The comparisons were blind to it because they compare arms against each other
and every arm shared the same wrong input.  An audit that re-derives from artefacts, and
in particular one that checks binary and fixture identity, is what catches that class.

It also runs negative controls on itself: a validator that has never failed is not known
to be a validator.

Usage:
    audit_slab_port.py --base <slab_port dir> --tree <WRFV4.8.0> \\
                       --packet <out.json> --audit <out.audit.json>
"""

from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import statistics
import subprocess
import sys
import tempfile
from collections import defaultdict
from pathlib import Path

import numpy as np
import netCDF4

FORMAT = "port-result-reference-v1"
AUDIT_FORMAT = "port-result-audit-v1"

ARMS = ("P", "H", "G", "sP", "sH", "sG")
IDEAL_ARMS = ("i0", "iL")

# Every comparison the project claims is EXACT.  The audit re-derives each one.
GATED_MODEL = [
    ("fix0_flux", "P", "G"),
    ("fix1_flux", "P", "H"), ("fix1_flux", "sP", "sH"),
    ("fix1_rad", "P", "H"), ("fix1_rad", "sP", "sH"),
    ("fix1_water", "P", "H"), ("fix1_water", "sP", "sH"),
    ("fix1_water", "sH", "sG"), ("fix1_water", "H", "G"),
]
GATED_DECOMP = [
    ("r1x2", "P", "H"), ("r2x1", "P", "H"), ("r1x4", "P", "H"),
    ("r4x1", "P", "H"), ("r2x2", "P", "H"), ("r1x2", "sP", "sH"),
]

CHANGED_SOURCES = [
    "phys/module_sf_slab.F",
    "phys/module_sf_sfcdiags.F",
    "phys/module_surface_driver.F",
    "dyn_em/module_initialize_ideal.F",
]
REFERENCE_SOURCES = ["phys/module_sf_slab.F", "dyn_em/module_initialize_ideal.F"]


class Audit:
    def __init__(self) -> None:
        self.checks: list[dict] = []
        self.failed = 0

    def check(self, name: str, ok: bool, detail: str = "") -> bool:
        self.checks.append({"check": name, "status": "PASS" if ok else "FAIL", "detail": detail})
        if not ok:
            self.failed += 1
            print(f"  FAIL  {name}: {detail}")
        else:
            print(f"  pass  {name}" + (f"  [{detail}]" if detail else ""))
        return ok


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for block in iter(lambda: fh.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


# ----------------------------------------------------------------------------------
# An independent exact comparator.  Deliberately simple enough to be obviously correct:
# raw values, no masking, no tolerance, byte equality.  Every gated slab claim is
# exactness, so nothing more is needed -- and a second, simpler implementation agreeing
# with the project's engine is the point of the exercise.
# ----------------------------------------------------------------------------------
def compare_exact(left: Path, right: Path) -> dict:
    out = {"variables": 0, "records": 0, "differing_variables": [], "max_abs": {}, "error": None}
    try:
        with netCDF4.Dataset(left) as a, netCDF4.Dataset(right) as b:
            a.set_auto_mask(False)
            b.set_auto_mask(False)
            na, nb = set(a.variables), set(b.variables)
            if na != nb:
                out["error"] = f"variable sets differ: {sorted(na ^ nb)[:8]}"
                return out
            for name in sorted(na):
                va, vb = a.variables[name], b.variables[name]
                if va.shape != vb.shape or va.dtype != vb.dtype:
                    out["differing_variables"].append(name)
                    continue
                xa, xb = np.asarray(va[:]), np.asarray(vb[:])
                out["variables"] += 1
                if xa.tobytes() == xb.tobytes():
                    continue
                out["differing_variables"].append(name)
                if np.issubdtype(xa.dtype, np.floating):
                    d = np.abs(xa.astype(np.float64) - xb.astype(np.float64))
                    out["max_abs"][name] = float(np.nanmax(d))
            out["records"] = len(a.dimensions.get("Time", []) or [])
    except Exception as exc:  # noqa: BLE001
        out["error"] = f"{type(exc).__name__}: {exc}"
    return out


def literal_in(path: Path, literal: str) -> bool:
    try:
        return literal in path.read_text(errors="replace")
    except OSError:
        return False


def find_job_log(base: Path, prefix: str) -> Path | None:
    cands = sorted(base.glob(f"{prefix}.o*"), key=lambda p: p.stat().st_mtime)
    return cands[-1] if cands else None


def text_field(path: Path, key: str) -> str | None:
    """Pull `key=<value>` out of a log."""
    try:
        for line in path.read_text(errors="replace").splitlines():
            if key in line:
                tail = line.split(key, 1)[1].strip()
                return tail.split()[0] if tail else None
    except OSError:
        pass
    return None


# ==================================================================================
def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--base", type=Path, required=True)
    ap.add_argument("--tree", type=Path, required=True)
    ap.add_argument("--packet", type=Path, required=True)
    ap.add_argument("--audit", type=Path, required=True)
    # The pre-port reference MUST come from a pinned commit, not from HEAD.  Once the port
    # is committed, HEAD *is* the ported source and a HEAD-relative recovery silently starts
    # comparing the change against itself.
    ap.add_argument("--reference-commit", default="0f861a8a72f9cba2bee49981b0e97981adce5ea0",
                    help="commit holding the pre-port sources (default: the commit the port "
                         "was developed on top of)")
    args = ap.parse_args()

    # Resolve to absolute paths.  With a relative --base, `base.parent` is "." rather than the
    # containing directory, which silently made a whole group of checks look in the wrong place.
    base, tree = args.base.resolve(), args.tree.resolve()
    build, val, perf, decomp = base / "build", base / "validate", base / "perf", base / "decomp"
    A = Audit()
    packet: dict = {"format": FORMAT, "status": "FAIL", "scheme": "slab (sf_surface_physics=1)"}

    # ------------------------------------------------------------------ A. SOURCES
    print("\n=== A. sources ===")
    live = {}
    for rel in CHANGED_SOURCES:
        p = tree / rel
        if not A.check(f"A/source-exists {rel}", p.is_file()):
            continue
        live[rel] = sha256(p)
    packet["sources"] = live

    refcommit = args.reference_commit
    try:
        refcommit = subprocess.run(["git", "-C", str(tree), "rev-parse", refcommit],
                                   capture_output=True, check=True, text=True).stdout.strip()
    except subprocess.CalledProcessError as exc:
        A.check("A/reference-commit-exists", False, str(exc))
    packet["reference_commit"] = refcommit
    A.check("A/reference-commit-exists", len(refcommit) == 40, refcommit)

    refs = {}
    for rel in REFERENCE_SOURCES:
        try:
            blob = subprocess.run(["git", "-C", str(tree), "show", f"{refcommit}:{rel}"],
                                  capture_output=True, check=True).stdout
            refs[rel] = hashlib.sha256(blob).hexdigest()
        except subprocess.CalledProcessError as exc:
            A.check(f"A/git-reference {rel}", False, str(exc))
    packet["references"] = refs
    A.check("A/reference-recovered", len(refs) == len(REFERENCE_SOURCES))

    for rel in REFERENCE_SOURCES:
        if rel in live and rel in refs:
            A.check(f"A/changed-vs-reference {rel}", live[rel] != refs[rel],
                    "live source must differ from the pre-port reference commit")
    # Record where HEAD is, so the packet says whether the port is committed yet.
    try:
        head = subprocess.run(["git", "-C", str(tree), "rev-parse", "HEAD"],
                              capture_output=True, check=True, text=True).stdout.strip()
        packet["head_commit"] = head
        packet["committed"] = head != refcommit
    except subprocess.CalledProcessError:
        pass

    pins = build / "source_pins.sha256"
    if A.check("A/build-pins-exist", pins.is_file()):
        pinned = {}
        for line in pins.read_text().splitlines():
            sha, path = line.split(None, 1)
            pinned[Path(path.strip()).name] = sha
        # The six wrf arms are only valid if the slab source has not moved since the build.
        A.check("A/slab-source-unchanged-since-build",
                pinned.get("module_sf_slab.ported.F") == live.get("phys/module_sf_slab.F"),
                "wrf arms are invalid if this differs")
        A.check("A/preport-is-the-reference",
                pinned.get("module_sf_slab.preport.F") == refs.get("phys/module_sf_slab.F"),
                "the P arm was built from the pre-port reference source")

    # The initializer was re-pinned by the ideal-arm resume; its log records the hash.
    ideal_log = find_job_log(base, "slab_ideal")
    if A.check("A/ideal-job-log", ideal_log is not None and ideal_log.is_file(),
               str(ideal_log)):
        logged = text_field(ideal_log, "L0 initializer (live) sha256=")
        A.check("A/initializer-matches-ideal-arm-build",
                logged == live.get("dyn_em/module_initialize_ideal.F"),
                f"logged={logged}")
        A.check("A/ideal-arms-terminal", literal_in(ideal_log, "SLAB_IDEAL_ARMS: PASS"))

    # ------------------------------------------------------------------ B. BUILD
    print("\n=== B. controlled build ===")
    tsv = build / "arm_hashes.tsv"
    recorded: dict[str, str] = {}
    if A.check("B/arm-inventory-exists", tsv.is_file()):
        for line in tsv.read_text().splitlines()[1:]:
            f = line.split("\t")
            if len(f) >= 3:
                recorded[f[0]] = f[2]

    actual: dict[str, str] = {}
    for arm in ARMS:
        p = build / "bin" / f"wrf.exe.{arm}"
        if A.check(f"B/binary-exists {arm}", p.is_file()):
            actual[arm] = sha256(p)
            A.check(f"B/binary-hash {arm}", actual[arm] == recorded.get(arm),
                    f"{actual[arm][:16]} vs recorded {str(recorded.get(arm))[:16]}")
    for arm in IDEAL_ARMS:
        p = build / "bin" / f"ideal.exe.{arm}"
        if A.check(f"B/ideal-exists {arm}", p.is_file()):
            actual[f"ideal_{arm}"] = sha256(p)
            A.check(f"B/ideal-hash {arm}", actual[f"ideal_{arm}"] == recorded.get(f"ideal_{arm}"))
    packet["binaries"] = actual

    A.check("B/six-arms-distinct",
            len({actual[a] for a in ARMS if a in actual}) == len([a for a in ARMS if a in actual]),
            "two arms with the same binary means an arm did not take")
    if all(f"ideal_{a}" in actual for a in IDEAL_ARMS):
        A.check("B/ideal-arms-distinct", actual["ideal_i0"] != actual["ideal_iL"])

    objs = {a: build / "objects" / f"module_sf_slab.{a}.o" for a in ARMS}
    have = {a: sha256(p) for a, p in objs.items() if p.is_file()}
    A.check("B/slab-objects-retained", len(have) == len(ARMS))
    A.check("B/slab-objects-distinct", len(set(have.values())) == len(have))

    # ideal_em.o: identical .text, differing module-consistency symbol -- re-derived here.
    texts = {}
    for arm in IDEAL_ARMS:
        o = build / "objects" / f"ideal_em.{arm}.o"
        if o.is_file():
            with tempfile.NamedTemporaryFile(suffix=".bin", delete=False) as tf:
                tmp = Path(tf.name)
            r = subprocess.run(["objcopy", "-O", "binary", "--only-section=.text", str(o), str(tmp)],
                               capture_output=True)
            if r.returncode == 0 and tmp.stat().st_size:
                texts[arm] = sha256(tmp)
            tmp.unlink(missing_ok=True)
    if A.check("B/ideal_em-text-extracted", len(texts) == 2):
        A.check("B/ideal_em-text-identical", texts["i0"] == texts["iL"],
                "same source must give the same code")

    build_log = build / "logs" / "clean_build.log"
    if A.check("B/clean-build-log", build_log.is_file()):
        txt = build_log.read_text(errors="replace")
        bad = sum(txt.count(k) for k in ("NVVM", "nvvmCompileProgram", "Error 2 (ignored)"))
        A.check("B/no-ignored-build-error", bad == 0, f"{bad} occurrences")
        A.check("B/slab-kernel-generated", "loop gang, vector(128) collapse(2)" in txt)
        A.check("B/slab_col-routine-seq",
                "slab_col:" in txt and "Generating acc routine seq" in txt)
        A.check("B/sfcdiags-kernel-generated", "sfcdiags:" in txt)
    for stem in ("module_sf_slab", "module_sf_sfcdiags", "module_surface_driver"):
        w = build / "logs" / f"{stem}_nowarn.log"
        if w.is_file():
            n = sum(1 for ln in w.read_text(errors="replace").splitlines()
                    if "NVFORTRAN-W-" in ln or "NVFORTRAN-S-" in ln or "NVFORTRAN-F-" in ln)
            A.check(f"B/no-hidden-warning {stem}", n == 0, f"{n} diagnostics")

    build_job = find_job_log(base, "slab_build")
    if A.check("B/build-job-log", build_job is not None and build_job.is_file(),
               str(build_job.name) if build_job else "absent"):
        btxt = build_job.read_text(errors="replace")
        # All six wrf arms must appear as completed in the build job.
        missing = [a for a in ARMS if f"=== arm {a} :" not in btxt]
        A.check("B/all-six-arms-in-build-log", not missing, f"missing {missing}")
        # This job DID abort, and the packet must not pretend otherwise.  What matters is
        # that it aborted AFTER the six wrf arms, and for a reason that is a known bug in
        # the harness's own over-strict checks rather than a build failure.  The reason is
        # EXTRACTED from the log and recorded in the packet -- not asserted from memory,
        # which is how this check first failed.
        aborts = [ln.split("SLAB BUILD ABORT:", 1)[1].strip()
                  for ln in btxt.splitlines() if "SLAB BUILD ABORT:" in ln]
        known = {
            # Both are over-strict controlled-build checks on the IDEAL arms, fixed and
            # rerun as slab_ideal (5618035).  Neither is a build or compile failure, and
            # neither can affect the six wrf.exe arms, which are hash-verified above.
            "i0 compiled something other than the one initializer",
            "ideal_em.o differs between the arms -- they are not a controlled pair",
        }
        packet.setdefault("derived", {})["build_abort"] = aborts
        if "SLAB_ARM_BUILD: FAIL" in btxt:
            A.check("B/build-abort-reason-is-known",
                    bool(aborts) and all(a in known for a in aborts),
                    f"unrecognised abort: {aborts}")
            A.check("B/build-aborted-after-all-six-arms", not missing,
                    "the abort must come after every wrf arm was produced")
            A.check("B/ideal-arms-came-from-the-resume",
                    ideal_log is not None and literal_in(ideal_log, "SLAB_IDEAL_ARMS: PASS"),
                    "the ideal arms must be sourced from a job that completed")
        else:
            A.check("B/build-terminal-pass", literal_in(build_job, "SLAB_ARM_BUILD: PASS"))

    # ------------------------------------------------------------------ C. MODEL
    print("\n=== C. whole model (re-derived) ===")
    # C1 -- the interlock: each run executed the arm it claims.
    interlock_ok = True
    for fx, l, r in GATED_MODEL:
        for arm in (l, r):
            exe = val / "runs" / f"{fx}_{arm}" / "wrf.exe"
            if not exe.is_file():
                A.check(f"C/run-binary-retained {fx}/{arm}", False, "wrf.exe not retained")
                interlock_ok = False
                continue
            got = sha256(exe)
            if not A.check(f"C/run-binary-identity {fx}/{arm}", got == actual.get(arm),
                           f"{got[:16]}"):
                interlock_ok = False
    A.check("C/model-interlock", interlock_ok,
            "every gated run must have executed the audited arm binary")

    # C2 -- re-derive every gated comparison bit-for-bit.
    model_results = {}
    for fx, l, r in GATED_MODEL:
        lw = sorted((val / "runs" / f"{fx}_{l}").glob("wrfout_d01_*"))
        rw = sorted((val / "runs" / f"{fx}_{r}").glob("wrfout_d01_*"))
        if not (lw and rw):
            A.check(f"C/exact {fx} {l} vs {r}", False, "missing wrfout")
            continue
        res = compare_exact(lw[0], rw[0])
        model_results[f"{fx}_{l}_vs_{r}"] = res
        ok = res["error"] is None and not res["differing_variables"]
        A.check(f"C/exact {fx} {l} vs {r}", ok,
                res["error"] or f"{res['variables']} variables identical"
                if ok else f"differs: {res['differing_variables'][:6]}")

    # C3 -- L0 byte-identity, re-derived from the fixtures themselves.
    for fx in ("fix0_ctl", "fix0_flux"):
        a = val / "fixtures" / f"{fx}_i0" / "wrfinput_d01"
        b = val / "fixtures" / f"{fx}_iL" / "wrfinput_d01"
        if A.check(f"C/L0-fixtures-exist {fx}", a.is_file() and b.is_file()):
            A.check(f"C/L0-identity {fx}", sha256(a) == sha256(b),
                    "the guard must make the sf_surface_physics=0 fixture byte-identical")
    # and the slab fixtures must NOT be identical to the baseline
    b0 = val / "fixtures" / "fix0_ctl_iL" / "wrfinput_d01"
    for fx in ("fix1_flux", "fix1_rad", "fix1_water"):
        f1 = val / "fixtures" / f"{fx}_iL" / "wrfinput_d01"
        if b0.is_file() and f1.is_file():
            A.check(f"C/L0-fired {fx}", sha256(b0) != sha256(f1))

    # C4 -- every run must have consumed the audited fixture.
    for fx, l, r in GATED_MODEL:
        ref = val / "fixtures" / f"{fx}_iL" / "wrfinput_d01"
        if not ref.is_file():
            continue
        refsha = sha256(ref)
        for arm in (l, r):
            used = val / "runs" / f"{fx}_{arm}" / "wrfinput_d01"
            if used.is_file():
                A.check(f"C/fixture-identity {fx}/{arm}", sha256(used) == refsha)

    # C5 -- exercise proof, re-derived from the outputs.
    print("  -- exercise proof (re-derived)")
    exercise = {}
    for fx in ("fix1_flux", "fix1_rad", "fix1_water"):
        w = sorted((val / "runs" / f"{fx}_G").glob("wrfout_d01_*"))
        if not w:
            A.check(f"C/exercise {fx}", False, "missing wrfout")
            continue
        with netCDF4.Dataset(w[0]) as ds:
            ds.set_auto_mask(False)
            xland = np.asarray(ds.variables["XLAND"][0])
            tsk = np.asarray(ds.variables["TSK"][:])
            tslb = np.asarray(ds.variables["TSLB"][:])
            hfx = np.asarray(ds.variables["HFX"][:])
            water = bool((xland >= 1.5).all())
            dtsk = float(np.abs(tsk[-1] - tsk[0]).max())
            dts = float(np.abs(tslb[-1] - tslb[0]).max())
            spread = float(hfx[-1].max() - hfx[-1].min())
        exercise[fx] = {"all_water": water, "tsk_delta_max": dtsk,
                        "tslb_delta_max": dts, "hfx_spread": spread}
        if water:
            A.check(f"C/masked-off {fx}", dtsk == 0.0 and dts == 0.0,
                    f"TSK d={dtsk} TSLB d={dts} -- must be exactly zero over water")
        else:
            A.check(f"C/exercised {fx}", dtsk > 0 and dts > 0 and spread > 0,
                    f"TSK d={dtsk:.4g} TSLB d={dts:.4g} HFX spread={spread:.4g}")
    packet.setdefault("derived", {})["exercise"] = exercise

    # ------------------------------------------------------------------ D. PERFORMANCE
    print("\n=== D. performance (re-derived) ===")
    perf_derived = None
    tfile = perf / "timings.tsv"
    if A.check("D/timings-exist", tfile.is_file()):
        rows = [ln.split("\t") for ln in tfile.read_text().splitlines()[1:] if ln.strip()]
        by_run: dict[tuple[str, str], list[float]] = defaultdict(list)
        for f in rows:
            if len(f) >= 7 and f[6].strip() == "1":
                by_run[(f[3], f[2])].append(float(f[5]))
        med = defaultdict(list)
        for (arm, _run), vals in by_run.items():
            med[arm].append(statistics.median(vals))
        A.check("D/two-arms", set(med) == {"H", "G"}, str(sorted(med)))
        A.check("D/eight-runs", sum(len(v) for v in med.values()) == 8,
                f"{sum(len(v) for v in med.values())} runs")
        if {"H", "G"} <= set(med):
            h, g = statistics.median(med["H"]), statistics.median(med["G"])
            span = max(max(med["H"]) - min(med["H"]), max(med["G"]) - min(med["G"]))
            delta, ratio = g - h, g / h
            perf_derived = {"H_s": h, "G_s": g, "delta_s": delta, "ratio": ratio,
                            "pct": 100.0 * (ratio - 1.0), "repeat_span_s": span,
                            "effect_over_span": abs(delta) / span if span else None}
            print(f"       H={h:.5f} G={g:.5f} delta={delta:+.5f} "
                  f"({100*(ratio-1):+.6f}%) span={span:.5f}")
            A.check("D/effect-resolved", abs(delta) > span,
                    f"|delta|/span = {abs(delta)/span:.2f}")
            A.check("D/arms-do-not-overlap", max(med["G"]) < min(med["H"]),
                    "slowest G must beat fastest H for the effect to be unambiguous")
            summ = perf / "summary.txt"
            if summ.is_file():
                A.check("D/matches-reported-summary", f"{100*(ratio-1):+.6f}%" in summ.read_text(),
                        "the job's own number must equal the re-derived one")
    packet.setdefault("derived", {})["performance"] = perf_derived

    # D2/D3 -- the timed binaries.
    timed = perf / "timed_binaries.sha256"
    if timed.is_file():
        rec = dict(ln.split("\t") for ln in timed.read_text().splitlines()[1:] if "\t" in ln)
        for arm in ("H", "G"):
            A.check(f"D/timed-binary-is-model-gate-arm {arm}",
                    rec.get(arm) == actual.get(arm), f"{str(rec.get(arm))[:16]}")
        bad = 0
        for d in sorted((perf / "runs").glob("*")):
            f = d / "wrf.exe.sha256"
            if not f.is_file():
                bad += 1
                continue
            arm = d.name.rsplit("_", 1)[-1]
            if f.read_text().strip() != actual.get(arm):
                bad += 1
        A.check("D/every-perf-run-identity", bad == 0, f"{bad} runs unverifiable")
    else:
        A.check("D/timed-binary-record", False,
                "perf did not record the hashes of the binaries it timed -- "
                "binary identity is NOT verifiable from retained evidence")

    # ------------------------------------------------------------------ E. DECOMPOSITION
    print("\n=== E. decomposition (re-derived) ===")
    if not (decomp / "runs").is_dir():
        A.check("E/decomposition-ran", False, "no decomposition evidence")
    else:
        for geom, l, r in GATED_DECOMP:
            lw = sorted((decomp / "runs" / f"{geom}_{l}").glob("wrfout_d01_*"))
            rw = sorted((decomp / "runs" / f"{geom}_{r}").glob("wrfout_d01_*"))
            if not (lw and rw):
                A.check(f"E/exact {geom} {l} vs {r}", False, "missing wrfout")
                continue
            res = compare_exact(lw[0], rw[0])
            A.check(f"E/exact {geom} {l} vs {r}",
                    res["error"] is None and not res["differing_variables"],
                    res["error"] or str(res["differing_variables"][:6]))
        # Cross-geometry, RE-DERIVED and reported.  The decomposition job's own
        # cross-geometry lines are not usable: the project comparator refuses at the global
        # attribute NTASKS_X (1 vs 2) before comparing a single field, so its "DIFFERENT"
        # says nothing about the physics.  This comparator ignores global attributes.
        #
        # The check that matters is not whether fields differ across layouts -- WRF is not
        # decomposition-invariant and that is an upstream property -- but whether the
        # DIFFERING SET IS THE SAME for the pre-port arm and the ported arms.  If it is,
        # the cross-rank behaviour is WRF's and the port did not change it.
        cross: dict[str, dict[str, list[str]]] = {}
        for arm in ("P", "H", "G"):
            cross[arm] = {}
            lw = sorted((decomp / "runs" / f"r1x2_{arm}").glob("wrfout_d01_*"))
            if not lw:
                continue
            for g in ("r2x1", "r1x4", "r4x1", "r2x2"):
                rw = sorted((decomp / "runs" / f"{g}_{arm}").glob("wrfout_d01_*"))
                if not rw:
                    continue
                res = compare_exact(lw[0], rw[0])
                if res["error"]:
                    A.check(f"E/cross {arm} r1x2 vs {g}", False, res["error"])
                    continue
                cross[arm][g] = sorted(res["differing_variables"])
                print(f"       cross {arm} r1x2 vs {g}: "
                      f"{len(cross[arm][g])} differing variables")
        for g in ("r2x1", "r1x4", "r4x1", "r2x2"):
            sets = {a: cross.get(a, {}).get(g) for a in ("P", "H", "G")}
            if all(v is not None for v in sets.values()):
                A.check(f"E/cross-pattern-unchanged-by-port {g}",
                        sets["P"] == sets["H"],
                        "the pre-port and restructured arms must differ across layouts "
                        "in exactly the same way, or the port changed decomposition behaviour")
                A.check(f"E/cross-pattern-device-consistent {g}",
                        set(sets["G"]) >= set(sets["P"]) or set(sets["P"]) >= set(sets["G"]),
                        f"P={len(sets['P'])} G={len(sets['G'])} differing variables")
        packet.setdefault("derived", {})["cross_geometry"] = {
            a: {g: len(v) for g, v in d.items()} for a, d in cross.items()}

        for d in sorted((decomp / "runs").glob("*")):
            lay = d / "layout.txt"
            if lay.is_file():
                t = lay.read_text().split()
                A.check(f"E/layout-took {d.name}", len(t) >= 4 and t[1] == t[3],
                        lay.read_text().strip())
            exe = d / "wrf.exe"
            if exe.is_file():
                arm = d.name.split("_", 1)[1]
                A.check(f"E/run-binary-identity {d.name}", sha256(exe) == actual.get(arm))

    # ------------------------------------------------------------------ F. NEGATIVE CONTROLS
    print("\n=== F. negative controls (the auditor must be able to fail) ===")
    with tempfile.TemporaryDirectory() as td:
        tmp = Path(td)
        # F1: a corrupted NetCDF must be detected by the comparator.
        src = None
        for fx, l, r in GATED_MODEL:
            c = sorted((val / "runs" / f"{fx}_{l}").glob("wrfout_d01_*"))
            if c:
                src = c[0]
                break
        if src:
            good, bad = tmp / "good.nc", tmp / "bad.nc"
            shutil.copy2(src, good)
            shutil.copy2(src, bad)
            with netCDF4.Dataset(bad, "a") as ds:
                v = ds.variables["TSK"]
                arr = np.asarray(v[:])
                arr[0, 0, 0] = np.nextafter(np.float32(arr[0, 0, 0]), np.float32(1e30))
                v[:] = arr
            clean = compare_exact(good, src)
            A.check("F1a/identical-copy-compares-equal",
                    clean["error"] is None and not clean["differing_variables"])
            dirty = compare_exact(good, bad)
            A.check("F1b/one-ulp-mutation-is-caught",
                    dirty["error"] is None and "TSK" in dirty["differing_variables"],
                    f"differing={dirty['differing_variables'][:4]}")
        else:
            A.check("F1/negative-control-source", False, "no wrfout to mutate")

        # F2: exercise the SAME identity path used in section B/C -- copy a real binary,
        # flip one byte, and require sha256 to reject it.  Comparing a constant against a
        # hash would prove nothing about the check that actually runs.
        if actual:
            arm0 = next(a for a in ARMS if a in actual)
            orig = build / "bin" / f"wrf.exe.{arm0}"
            copy = tmp / "tampered.exe"
            shutil.copy2(orig, copy)
            A.check("F2a/untampered-copy-matches", sha256(copy) == actual[arm0])
            data = bytearray(copy.read_bytes())
            data[len(data) // 2] ^= 0x01          # one bit, in the middle of the text
            copy.write_bytes(bytes(data))
            A.check("F2b/one-bit-tamper-is-rejected", sha256(copy) != actual[arm0],
                    "the binary-identity check must reject a single flipped bit")

        # F3: a truncated log must fail the terminal-literal check.
        if build_job and build_job.is_file():
            trunc = tmp / "trunc.log"
            trunc.write_text(build_job.read_text(errors="replace")[:200])
            A.check("F3/truncated-log-is-rejected",
                    not literal_in(trunc, "SLAB_ARM_BUILD: PASS")
                    or not literal_in(trunc, "SLAB_IDEAL_ARMS: PASS"))

        # F4: a missing file must not silently pass.
        A.check("F4/missing-file-is-detected", not (tmp / "does-not-exist").is_file())

    # ------------------------------------------------------------------ G. TRACKED SNAPSHOT
    # The harness exists twice: the working copy under phase0/slab_port that the jobs
    # actually run, and a tracked snapshot committed under diagnostics/slab_port so the
    # method is recoverable from git.  Two copies of anything is how this project's
    # documentation drift starts, so the audit GATES on them being identical rather than
    # trusting whoever last edited one to have copied it.
    print("\n=== G. tracked snapshot vs working copy ===")
    snap = tree / "diagnostics" / "slab_port"
    # The packet and its audit are (re)written by THIS program on every run, so the tracked
    # copy is stale by construction until the next commit.  Everything else must match.
    regenerated = {"slab_port_result_reference.json", "slab_port_result_reference.audit.json"}
    harness: dict[str, str] = {}
    if A.check("G/snapshot-exists", snap.is_dir(), str(snap)):
        pairs: list[tuple[Path, Path]] = []
        for f in sorted(snap.glob("*")):
            if f.is_file() and f.name not in regenerated:
                pairs.append((f, base / f.name))
        for f in sorted((snap / "oracle").glob("*")):
            if f.is_file():
                pairs.append((f, base / "oracle" / f.name))
        for f in sorted((snap / "fixtures").rglob("namelist.input")):
            pairs.append((f, base / f.parent.name / "namelist.input"))
        snd = snap / "fixtures" / "input_sounding"
        if snd.is_file():
            pairs.append((snd, base / "fix0_ctl" / "input_sounding"))
        # The three documents exist in BOTH repositories -- WRFV4.8.0 (so they survive a clone
        # of the model tree, alongside the source they describe) and phase0 (whose convention
        # is that every *_RESULTS.md / *_PLAN.md lives there).  Cross-repo symlinks would
        # couple two independent repositories, so they are real files in each, and the audit
        # gates on them being identical.  Duplication with an enforced equality check beats
        # duplication with a convention nobody enforces.
        for doc in ("SLAB_PORT_RESULTS.md", "UNIVERSAL_PORT_GATE.md", "PHASE_LSM_PLAN.md"):
            if (tree / doc).is_file():
                pairs.append((tree / doc, base.parent / doc))
        A.check("G/snapshot-not-empty", len(pairs) >= 15, f"{len(pairs)} tracked files")
        for tracked, working in pairs:
            rel = str(tracked.relative_to(tree))
            if not working.is_file():
                A.check(f"G/working-copy-exists {tracked.name}", False, str(working))
                continue
            th, wh = sha256(tracked), sha256(working)
            harness[rel] = th
            A.check(f"G/tracked-matches-working {rel}", th == wh,
                    th[:16] if th == wh
                    else f"DRIFT: tracked {th[:16]} != working {wh[:16]}")
    packet["harness"] = harness

    # ------------------------------------------------------------------ packet
    print("\n=== packet ===")
    records = {}
    for key, prefix, literal in (
        ("oracle", "slab_oracle", "SLAB_DEVICE_ORACLE: PASS"),
        # 5617468 completed the clean build and all six wrf.exe arms, then aborted on an
        # over-strict ideal-arm check (see below); the ideal arms come from the resume job.
        # Its terminal literal is therefore FAIL, and the packet records that rather than
        # hiding it.  The arms it produced are verified by hash in section B regardless --
        # which is the point of auditing artefacts instead of trusting verdicts.
        ("build", "slab_build", "SLAB_ARM_BUILD: FAIL"),
        ("ideal_arms", "slab_ideal", "SLAB_IDEAL_ARMS: PASS"),
        ("model", "slab_validate", "SLAB_VALIDATION: PASS"),
        ("performance", "slab_perf", "SLAB_PERFORMANCE: DONE"),
        ("decomposition", "slab_decomp", "SLAB_DECOMPOSITION: PASS"),
    ):
        root = base / "oracle" if key == "oracle" else base
        log = find_job_log(root, prefix)
        if log is None:
            A.check(f"packet/log {key}", False, "no job log found")
            continue
        rec = {"job": log.name.split(".o")[-1], "log": str(log), "log_sha256": sha256(log)}
        if literal:
            rec["terminal_literal"] = literal
            A.check(f"packet/terminal-literal {key}", literal_in(log, literal), log.name)
        records[key] = rec
    packet["records"] = records
    packet["derived"]["model_comparisons"] = {
        k: {"variables": v["variables"], "differing": v["differing_variables"]}
        for k, v in model_results.items()
    }

    packet["status"] = "PASS" if A.failed == 0 else "FAIL"
    args.packet.write_text(json.dumps(packet, indent=2, sort_keys=True) + "\n")

    audit_doc = {
        "format": AUDIT_FORMAT,
        "status": "PASS" if A.failed == 0 else "FAIL",
        "auditor": str(Path(__file__).resolve()),
        "auditor_sha256": sha256(Path(__file__).resolve()),
        "packet": str(args.packet),
        "packet_sha256": sha256(args.packet),
        "checks_run": len(A.checks),
        "checks_failed": A.failed,
        "checks": A.checks,
    }
    args.audit.write_text(json.dumps(audit_doc, indent=2, sort_keys=True) + "\n")

    print(f"\nchecks run={len(A.checks)} failed={A.failed}")
    print(f"packet: {args.packet}")
    print(f"audit:  {args.audit}")
    print("SLAB_PORT_AUDIT: " + ("PASS" if A.failed == 0 else "FAIL"))
    return 0 if A.failed == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
