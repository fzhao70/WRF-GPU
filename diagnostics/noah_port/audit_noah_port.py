#!/usr/bin/env python3
"""G4 AUDIT for the unified Noah GPU port -- independent re-derivation of the verdict.

This program is deliberately NOT the program that ran any of the experiments, and it does not
read any of their verdicts.  It re-derives every gated claim from the retained artefacts: it
re-hashes the sources and the binaries, it re-compares the NetCDF outputs bit-for-bit with its
OWN comparator rather than the project's engine, it re-computes the performance statistics
from the raw timing rows, and it checks that each run actually executed the binary and
consumed the fixture it claims.

Why it exists.  On 2026-08-16 a validation job printed nine exact whole-model comparisons --
every one a true statement -- while running on a fixture built from a stale ideal.exe.  The
comparisons were blind to it because they compare arms against each other and every arm shared
the same wrong input.  An audit that re-derives from artefacts, and in particular one that
checks binary and fixture identity, is what catches that class of error.

It also runs negative controls on itself: a validator that has never failed is not known to be
a validator.

Usage:
    audit_noah_port.py --base <noah_port dir> --tree <WRFV4.8.0> \\
                       --reference-commit <sha> \\
                       --packet <out.json> --audit <out.audit.json>
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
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
NOAH_FIXTURES = ("fix2_land", "fix2_rad", "fix2_mix", "fix2_water", "fix2_snow")

# The wrfinput_d01 SHA-256 that ~40 gates in this project pin for sf_surface_physics = 0.
PINNED_FIX0 = "7387dbbdcf1eea572ba83c469d02781e16c35dd08bb7c2b0ea2ddc109efffee5"

# Every whole-model comparison the port claims is EXACT.  Each is re-derived below.
GATED_MODEL = (
    [("fix0_flux", "P", "G"), ("fix1_flux", "P", "G")]
    + [(fx, "P", "H") for fx in NOAH_FIXTURES]
    + [(fx, "sP", "sH") for fx in NOAH_FIXTURES]
    + [("fix2_water", "sH", "sG"), ("fix2_water", "H", "G")]
    # Stage 6 coverage extensions, added 2026-08-17.  fix2_glacier is the FALL-BACK positive
    # control: an all-land-ice domain must route to the upstream loop, and the ported binary
    # must then reproduce upstream EXACTLY because it is running upstream's own code.  The
    # other three are P-vs-H transcription proofs on ground the gate never covered: an
    # ICE == 1 column, a 1x2 decomposition, and 600 steps instead of 20.
    + [("fix2_glacier", "P", "G"), ("fix2_seaice", "P", "H"),
       ("fix2_land12", "P", "H"), ("fix2_long", "P", "H")]
)
# Reported, not gated: Noah on the device on one side.
REPORTED_MODEL = [
    (fx, l, r)
    for fx in ("fix2_land", "fix2_rad", "fix2_mix", "fix2_snow")
    for (l, r) in (("sH", "sG"), ("H", "G"), ("sP", "sG"))
]

CHANGED_SOURCES = [
    "phys/module_sf_noahlsm.F",
    "phys/module_sf_noahdrv.F",
    "phys/module_surface_driver.F",
    "dyn_em/module_initialize_ideal.F",
]
# The REBUILD CLOSURE of module_sf_noahlsm -- every object make rebuilds when the core moves,
# taken from main/depend.common's transitive dependents.  The port changes the core's public
# interface, so nvfortran's module-consistency symbol `_<module>_<n>_` makes a stale consumer a
# LINK failure; but the symbol scan gives only five consumers while make rebuilds eight, and it
# is make's set that determines what actually differs between arms.
ARM_OBJECTS = ["module_sf_noahlsm", "module_sf_noahlsm_glacial_only", "module_sf_clm",
               "module_sf_noah_seaice", "module_sf_noah_seaice_drv",
               "module_sf_noahdrv", "module_surface_driver", "module_physics_init"]
# The six whose SOURCE no arm stages: identical code in every arm, so within one codegen
# family only the consistency symbol may differ.
ARM_UNCHANGED_SOURCE = ["module_sf_noahlsm_glacial_only", "module_sf_clm",
                        "module_sf_noah_seaice", "module_sf_noah_seaice_drv",
                        "module_surface_driver", "module_physics_init"]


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
# raw values, no masking, no tolerance, byte equality.  Every GATED Noah claim is
# exactness, so nothing more is needed -- and a second, simpler implementation agreeing
# with the project's engine is the point of the exercise.
#
# Global attributes are IGNORED.  The project's comparator refuses at NTASKS_X before
# reaching a single field, which is what made the slab port's cross-geometry diagnostic
# carry no information about the physics.
# ----------------------------------------------------------------------------------
def compare_exact(left: Path, right: Path) -> dict:
    out = {"variables": 0, "records": 0, "differing_variables": [],
           "max_abs": {}, "max_ulp": {}, "nonfinite": [], "error": None}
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
                if np.issubdtype(xa.dtype, np.floating):
                    if not (np.isfinite(xa).all() and np.isfinite(xb).all()):
                        out["nonfinite"].append(name)
                if xa.tobytes() == xb.tobytes():
                    continue
                out["differing_variables"].append(name)
                if np.issubdtype(xa.dtype, np.floating):
                    d = np.abs(xa.astype(np.float64) - xb.astype(np.float64))
                    out["max_abs"][name] = float(np.nanmax(d))
                    if xa.dtype == np.float32:
                        ia = xa.view(np.int32).astype(np.int64)
                        ib = xb.view(np.int32).astype(np.int64)
                        ia = np.where(ia < 0, np.int64(-2**31) - ia, ia)
                        ib = np.where(ib < 0, np.int64(-2**31) - ib, ib)
                        out["max_ulp"][name] = int(np.max(np.abs(ia - ib)))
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


def git_show(tree: Path, commit: str, path: str) -> bytes | None:
    try:
        return subprocess.run(["git", "-C", str(tree), "show", f"{commit}:{path}"],
                              check=True, capture_output=True).stdout
    except subprocess.CalledProcessError:
        return None


def count_re(path: Path, pattern: str) -> int:
    try:
        return len(re.findall(pattern, path.read_text(errors="replace")))
    except OSError:
        return -1



def record(packet: dict, key: str, log: Path, literal: str, A: "Audit") -> None:
    """Write one packet record, but only claim a terminal literal that is actually there.

    UNIVERSAL_PORT_GATE section 3 requires every `terminal_literal` in a packet to appear
    verbatim in the named log.  Recording it unconditionally and checking it separately would
    let a FAILED run still emit a packet that CLAIMS the literal -- self-inconsistent evidence,
    which is worse than no evidence.  So the presence check happens first and the record
    carries what was found.
    """
    present = literal_in(log, literal)
    packet["records"][key] = {
        "job": log.name.split(".o")[-1],
        "log_sha256": sha256(log),
        "terminal_literal": literal if present else None,
    }
    A.check(f"{key} job log contains its terminal literal '{literal}'", present, log.name)


# ==================================================================================
def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--base", required=True, type=Path)
    ap.add_argument("--tree", required=True, type=Path)
    ap.add_argument("--reference-commit", default="afe3c7cc4f76c54fdbeff8ba371a1a00243155d1")
    ap.add_argument("--packet", required=True, type=Path)
    ap.add_argument("--audit", required=True, type=Path)
    args = ap.parse_args()

    base, tree = args.base, args.tree
    build, val, perf, oracle = base / "build", base / "validate", base / "perf", base / "oracle"
    A = Audit()
    packet: dict = {
        "format": FORMAT, "status": "PASS", "scheme": "noah_lsm_sf_surface_physics_2",
        "reference_commit": args.reference_commit,
        "sources": {}, "references": {}, "binaries": {}, "records": {}, "derived": {},
    }

    # ================================================================== A. SOURCES
    print("\n=== A. sources ===")
    head = subprocess.run(["git", "-C", str(tree), "rev-parse", "HEAD"],
                          capture_output=True, text=True).stdout.strip()
    packet["head_commit"] = head
    packet["port_is_committed"] = False   # decided below

    pins_file = build / "source_pins.sha256"
    A.check("build recorded its source pins", pins_file.is_file(), str(pins_file))
    pins = {}
    if pins_file.is_file():
        for line in pins_file.read_text().splitlines():
            h, p = line.split()
            pins[Path(p).name] = h

    live = {}
    for rel in CHANGED_SOURCES:
        p = tree / rel
        if not A.check(f"live source present: {rel}", p.is_file()):
            continue
        live[rel] = sha256(p)
        packet["sources"][rel] = live[rel]

    # every arm was built from exactly the live source, or the comparison is not about it
    name_map = {
        "phys/module_sf_noahlsm.F": "module_sf_noahlsm.ported.F",
        "phys/module_sf_noahdrv.F": "module_sf_noahdrv.ported.F",
        "phys/module_surface_driver.F": "module_surface_driver.ported.F",
        "dyn_em/module_initialize_ideal.F": "module_initialize_ideal.L0B.F",
    }
    for rel, pinname in name_map.items():
        A.check(f"live {rel} is the source the arms were built from",
                pins.get(pinname) == live.get(rel),
                f"live={live.get(rel)} pinned={pins.get(pinname)}")

    # the reference must come from the PINNED COMMIT, never from HEAD
    ref_map = {
        "phys/module_sf_noahlsm.F": "module_sf_noahlsm.pre.F",
        "phys/module_sf_noahdrv.F": "module_sf_noahdrv.pre.F",
        "phys/module_surface_driver.F": "module_surface_driver.pre.F",
        "dyn_em/module_initialize_ideal.F": "module_initialize_ideal.pre.F",
    }
    for rel, prename in ref_map.items():
        blob = git_show(tree, args.reference_commit, rel)
        ok = blob is not None
        if ok:
            h = hashlib.sha256(blob).hexdigest()
            packet["references"][rel] = h
            A.check(f"reference {rel} recovered from {args.reference_commit[:8]}",
                    pins.get(prename) == h, f"commit={h} pinned={pins.get(prename)}")
            # and the port must actually have changed it
            A.check(f"the port changed {rel}", h != live.get(rel), "")
            if h == live.get(rel):
                packet["port_is_committed"] = True
        else:
            A.check(f"reference {rel} recovered from {args.reference_commit[:8]}", False, "git show failed")

    # ---- properties of the ported source that the port CLAIMS -------------------
    core = tree / "phys/module_sf_noahlsm.F"
    drv = tree / "phys/module_sf_noahdrv.F"
    RE_SEQ = r"(?m)^!\$acc routine seq$"
    RE_DECL = r"(?m)^!\$acc declare create"
    RE_PAR = r"(?m)^\s*!\$acc parallel"
    if core.is_file():
        # exactly the SFLX call tree carries `acc routine seq` -- 29 routines
        n_seq = count_re(core, RE_SEQ)
        A.check("core carries 29 `acc routine seq` directives -- SFLX plus its 28 callees",
                n_seq == 29, "found %d" % n_seq)
        # no FATAL_ERROR reachable from the compute path any more (only the #defines)
        uses = [l for l in core.read_text().splitlines()
                if "FATAL_ERROR(" in l and not l.lstrip().startswith(("!", "#"))]
        A.check("no FATAL_ERROR call remains in the core compute path", not uses,
                "; ".join(uses[:3]))
        # the module-level iloc/jloc race is gone
        A.check("the module-level iloc/jloc scalars are gone",
                not re.search(r"(?mi)^\s*integer\s*,\s*private\s*::\s*iloc", core.read_text()), "")
        # NSOLD exists and no run-time-sized local array survives
        A.check("NSOLD compile-time soil bound is declared",
                "INTEGER, PARAMETER :: NSOLD" in core.read_text(), "")
        rt = [l for l in core.read_text().splitlines()
              if re.search(r"DIMENSION\s*\(\s*1:\s*NSOIL\s*\)", l, re.I)
              and "INTENT" not in l.upper() and not l.lstrip().startswith("!")]
        A.check("no run-time-sized local array survives in the core", not rt, "; ".join(rt[:3]))
        # the tables have a device image
        n_decl = count_re(core, RE_DECL)
        A.check("the parameter tables carry `declare create`", n_decl >= 10,
                "%d directives" % n_decl)
        A.check("NOAHLSM_TABLES_TO_DEVICE exists",
                "SUBROUTINE NOAHLSM_TABLES_TO_DEVICE" in core.read_text(), "")
    if drv.is_file():
        t = drv.read_text()
        A.check("NOAH_COL is an `acc routine seq`",
                "SUBROUTINE NOAH_COL" in t and "!$acc routine seq" in t, "")
        A.check("the driver drives one collapse(2) kernel",
                "collapse(2)" in t, "")
        A.check("the driver reduces NOAH_IERR across the tile",
                "reduction(ior:NOAH_IERR_TILE)" in t, "")
        A.check("the driver reports which path ran",
                all(s in t for s in ("NOAH_PATH=DEVICE", "NOAH_PATH=HOST_KERNEL",
                                     "NOAH_PATH=UPSTREAM_FALLBACK")), "")
        A.check("the host capability test excludes urban/fasdas/irr/hydro/glacial",
                all(s in t for s in ("SF_URBAN_PHYSICS .NE. 0", "fasdas .NE. 0",
                                     "PRESENT(IRR_CHAN)", "WRF_HYDRO",
                                     ".EQ. ISICE")), "")
        A.check("the tables are uploaded from SOIL_VEG_GEN_PARM",
                "CALL NOAHLSM_TABLES_TO_DEVICE" in t, "")
    sd = tree / "phys/module_surface_driver.F"
    if sd.is_file():
        n_par = count_re(sd, r"(?m)^\s*!\$acc parallel")
        A.check("surface_driver carries 13 acc regions (9 pre-existing + 4 new)",
                n_par == 13, "found %d" % n_par)

    # ---- the oracle sources are the tracked sources and nothing else ------------
    # Not a heuristic diff: RE-GENERATE all six from the two tracked sources with the
    # committed generator and require byte equality with what the oracle actually compiled.
    # That proves the compiled sources are the tracked sources with the named edits and no
    # others, which a committed blob could not prove on its own.
    gen = oracle / "make_oracle_sources.py"
    if A.check("the oracle source generator is present", gen.is_file(), str(gen)):
        with tempfile.TemporaryDirectory() as td:
            r = subprocess.run(
                [sys.executable, str(gen),
                 "--ported", str(tree / "phys/module_sf_noahlsm.F"),
                 "--reference", str(build / "work" / "module_sf_noahlsm.pre.F"),
                 "--outdir", td],
                capture_output=True, text=True)
            if A.check("the generator re-runs cleanly", r.returncode == 0, r.stderr[-300:]):
                for name in ("noah_ref.F90", "noah_new.F90", "noah_mut1.F90",
                             "noah_mut2.F90", "noah_mut3.F90", "noah_mut4.F90"):
                    got, want = Path(td) / name, oracle / name
                    if not want.is_file():
                        A.check(f"oracle source {name} present", False, "")
                        continue
                    A.check(f"oracle {name} regenerates byte-identically from the tracked sources",
                            sha256(got) == sha256(want),
                            f"regen={sha256(got)[:16]} used={sha256(want)[:16]}")
        # and the mutants must actually differ from the ported copy, or they are not mutants
        base_sha = sha256(oracle / "noah_new.F90") if (oracle / "noah_new.F90").is_file() else None
        for m in ("noah_mut1.F90", "noah_mut2.F90", "noah_mut3.F90", "noah_mut4.F90"):
            if (oracle / m).is_file():
                A.check(f"{m} differs from the unmutated ported copy",
                        sha256(oracle / m) != base_sha, "")
    # the generated table include must carry the SHA-256 of the real .TBL files it parsed
    tinc = oracle / "noah_tables.inc"
    if A.check("the oracle table include is present", tinc.is_file(), str(tinc)):
        txt = tinc.read_text(errors="replace")
        for t in ("VEGPARM.TBL", "SOILPARM.TBL", "GENPARM.TBL"):
            live = tree / "run" / t
            A.check(f"the oracle parsed the tracked {t}",
                    live.is_file() and sha256(live) in txt,
                    f"live={sha256(live)[:16] if live.is_file() else 'absent'}")

    # ================================================================== B. BUILD
    print("\n=== B. build ===")
    inv = build / "arm_hashes.tsv"
    A.check("arm inventory present", inv.is_file(), str(inv))
    rows = {}
    if inv.is_file():
        for line in inv.read_text().splitlines()[1:]:
            f = line.split("\t")
            rows[f[0]] = f
    for arm in ARMS:
        p = build / "bin" / f"wrf.exe.{arm}"
        if not A.check(f"binary present: wrf.exe.{arm}", p.is_file()):
            continue
        h = sha256(p)
        packet["binaries"][f"wrf.exe.{arm}"] = h
        A.check(f"wrf.exe.{arm} hashes to the inventory", rows.get(arm, [None]*5)[4] == h,
                f"file={h[:16]} inv={rows.get(arm,[None]*5)[4]}")
    for arm in IDEAL_ARMS:
        p = build / "bin" / f"ideal.exe.{arm}"
        if p.is_file():
            packet["binaries"][f"ideal.exe.{arm}"] = sha256(p)
    armh = [packet["binaries"].get(f"wrf.exe.{a}") for a in ARMS]
    A.check("the six wrf arms are six distinct binaries",
            all(h is not None for h in armh) and len(set(armh)) == 6,
            f"{sum(h is None for h in armh)} missing")
    i0h, iLh = packet["binaries"].get("ideal.exe.i0"), packet["binaries"].get("ideal.exe.iL")
    A.check("the two ideal arms are distinct binaries",
            i0h is not None and iLh is not None and i0h != iLh, f"i0={i0h} iL={iLh}")
    # H/G and sH/sG share the core source and flags, so glacial_only.o -- which no arm stages --
    # must be byte-identical between them.
    # NO object-hash equality check between arms.  nvfortran objects are not reproducible
    # byte-for-byte -- each embeds a compilation timestamp, a randomised module-consistency
    # suffix and a temporary LLVM IR filename -- so identical source with identical flags
    # still yields different objects.  UNIVERSAL_PORT_GATE section 2 states the rule: compare
    # .text.  That comparison is below, and it is what this audit re-derives.
    # The core must contain different CODE between the pre-port and ported arms; the object
    # hashes cannot show that, so this is re-derived from .text further down as well.
    A.check("every arm recorded a core and driver object hash",
            all(rows.get(a, [None]*5)[1] and rows.get(a, [None]*5)[3] for a in ARMS),
            str({a: bool(rows.get(a)) for a in ARMS}))

    blog = build / "logs" / "clean_build.log"
    if A.check("clean build log retained", blog.is_file(), str(blog)):
        A.check("clean build has no NVVM failure and no ignored make error",
                count_re(blog, r"NVVM|nvvmCompileProgram|Error 2 \(ignored\)") == 0, "")
        A.check("the Noah collapse(2) kernel was generated",
                re.search(r"(?s)^lsm:.{0,4000}?loop gang, vector\(128\) collapse\(2\)",
                          blog.read_text(errors="replace"), re.M) is not None, "")
        A.check("the NOAH_IERR gang reduction was generated",
                "Generating reduction(ior:noah_ierr_tile)" in blog.read_text(errors="replace"), "")
        A.check("noah_col was compiled as an acc routine seq",
                re.search(r"(?s)^noah_col:.{0,400}?Generating acc routine seq",
                          blog.read_text(errors="replace"), re.M) is not None, "")
        A.check("sflx was compiled as an acc routine seq",
                re.search(r"(?s)^sflx:.{0,400}?Generating acc routine seq",
                          blog.read_text(errors="replace"), re.M) is not None, "")
    # ---- REFUSED LOOPS.  ADDED 2026-08-17.  PHASE_LSM_PLAN.md section 5 rule 3 requires
    # "-Minfo=accel must show the expected generated-loop count with ZERO REFUSED LOOPS", and
    # until now nothing implemented the second half: the build counted what was generated and
    # never looked for what was refused.  nvfortran reports a refusal as `Accelerator
    # restriction:` / `not parallelizable` / `Loop not parallelized`, and a loop that falls
    # back to serial still compiles, still links, still runs, and still produces the right
    # answer -- slowly and silently.  The per-arm compile logs cover exactly the port's own
    # rebuild closure, so they are the right place to demand zero.
    REFUSAL_RE = r"Accelerator restriction|not parallelizable|Loop not (vectorized|parallelized)"
    for arm in ARMS:
        clog = build / "logs" / f"{arm}_compile.log"
        if clog.is_file():
            n = count_re(clog, REFUSAL_RE)
            hits = [l.strip() for l in clog.read_text(errors="replace").splitlines()
                    if re.search(REFUSAL_RE, l)][:3]
            A.check(f"arm {arm}: no refused accelerator loop in the port's closure",
                    n == 0, f"{n} refusals: " + " | ".join(hits))
    # The whole-tree clean build is NOT held to zero -- it compiles RRTMG, whose refusals
    # predate this port and are out of its scope -- but the count is pinned so that a NEW
    # refusal appearing anywhere in the tree is visible instead of being lost in the noise.
    if blog.is_file():
        txt = blog.read_text(errors="replace")
        refusals = [l.strip() for l in txt.splitlines() if re.search(REFUSAL_RE, l)]
        by_routine = {}
        cur = None
        for l in txt.splitlines():
            m = re.match(r"^([a-z_0-9]+):\s*$", l)
            if m:
                cur = m.group(1)
            elif re.search(REFUSAL_RE, l):
                by_routine[cur] = by_routine.get(cur, 0) + 1
        packet.setdefault("derived", {})["clean_build_accel_refusals"] = by_routine
        A.check("no accelerator loop was refused in any Noah source of the clean build",
                not any(r in by_routine for r in
                        ("lsm", "noah_col", "sflx", "surface_driver", "sfcdif_off", "redprm")),
                str(by_routine))
        print(f"     clean-build refusals by routine (reported, out of scope): {by_routine}")

    # ---- DEVICE CODE IS IN THE ARM THAT CLAIMS IT.  ADDED 2026-08-17.
    # G3 proves at RUN time which path was taken (NOAH_PATH).  Nothing proved at BUILD time
    # that the device path is even present in the binary -- and the defect that cost this port
    # two gate runs was precisely a device path that was compiled and then never entered.  The
    # object tells us directly: `__pgi_uacc_*` are the OpenACC runtime launch/data entry
    # points, and an embedded `sm_70.cubin` is the device image.  The expected matrix, measured
    # from the arms this audit is reading:
    #     P/sP  driver 0 uacc, NO device image      core 0 uacc, NO device image
    #     H/sH  driver 0 uacc, device image         core 4 uacc, device image
    #     G/sG  driver 11 uacc, device image        core 4 uacc, device image
    # The driver's 0-vs-11 is the isolation build's whole claim: -DNOAH_HOST_ONLY must remove
    # the LAUNCHES, not merely steer past them at run time.  The core keeps its 4 in both
    # because the parameter tables' `declare create` / `update device` is not conditioned on
    # NOAH_ON_HOST -- the tables are uploaded either way.
    def _devsig(stem, arm):
        o = build / "objects" / f"{stem}.{arm}.o"
        if not o.is_file():
            return None
        try:
            u = len([l for l in subprocess.run(["nm", str(o)], capture_output=True, text=True
                                               ).stdout.splitlines() if "__pgi_uacc" in l])
            e = len([l for l in subprocess.run(["cuobjdump", "-lelf", str(o)], capture_output=True,
                                               text=True).stdout.splitlines() if "ELF file" in l])
        except FileNotFoundError:
            return None
        return {"uacc": u, "device_images": e}
    devsig = {}
    for arm in ARMS:
        for stem in ("module_sf_noahdrv", "module_sf_noahlsm"):
            sig = _devsig(stem, arm)
            if sig is None:
                continue
            devsig[f"{stem}.{arm}"] = sig
    packet.setdefault("derived", {})["device_code_signature"] = devsig
    if devsig:
        for arm in ("P", "sP"):
            for stem in ("module_sf_noahdrv", "module_sf_noahlsm"):
                k = f"{stem}.{arm}"
                if k in devsig:
                    A.check(f"pre-port arm {arm}: {stem} carries NO device code",
                            devsig[k]["uacc"] == 0 and devsig[k]["device_images"] == 0, str(devsig[k]))
        for arm in ("G", "sG"):
            k = f"module_sf_noahdrv.{arm}"
            if k in devsig:
                A.check(f"device arm {arm}: the driver carries OpenACC launches and a device image",
                        devsig[k]["uacc"] > 0 and devsig[k]["device_images"] > 0, str(devsig[k]))
        for arm in ("H", "sH"):
            k = f"module_sf_noahdrv.{arm}"
            if k in devsig:
                A.check(f"isolation arm {arm}: the driver carries NO OpenACC launch at all",
                        devsig[k]["uacc"] == 0, str(devsig[k]))
        for a_g, a_h in (("G", "H"), ("sG", "sH")):
            kg, kh = f"module_sf_noahdrv.{a_g}", f"module_sf_noahdrv.{a_h}"
            if kg in devsig and kh in devsig:
                A.check(f"arm {a_g} launches where arm {a_h} does not ({a_g} vs {a_h} driver)",
                        devsig[kg]["uacc"] > devsig[kh]["uacc"],
                        f"{a_g}={devsig[kg]['uacc']} {a_h}={devsig[kh]['uacc']}")

    # the -w-hidden warning class: NVFORTRAN-W-1054 means the device reads garbage while the
    # build log stays clean, so the no-w recompiles must be clean and must EXIST.
    for stem in ("module_sf_noahlsm", "module_sf_noahdrv", "module_surface_driver"):
        wlog = build / "logs" / f"{stem}_nowarn.log"
        if A.check(f"no-w recompile log retained for {stem}", wlog.is_file(), str(wlog)):
            n = count_re(wlog, r"NVFORTRAN-[WSF]-")
            A.check(f"{stem} emits zero NVFORTRAN diagnostics without -w", n == 0, f"{n} found")
    for arm in ARMS:
        clog = build / "logs" / f"{arm}_compile.log"
        if clog.is_file():
            n = count_re(clog, r"(?m)^time mpif90 .*-c ")
            A.check(f"arm {arm} compiled exactly the {len(ARM_OBJECTS)} closure objects",
                    n == len(ARM_OBJECTS), f"{n} compiles")
            built = set(re.findall(r"[^ /]+\.f90", clog.read_text(errors="replace")))
            outside = sorted({b[:-4] for b in built if
                              re.search(r"(?m)^time mpif90 .*-c .*" + re.escape(b), clog.read_text(errors="replace"))}
                             - set(ARM_OBJECTS))
            A.check(f"arm {arm} compiled nothing outside the closure", not outside, ",".join(outside[:4]))
            llog = build / "logs" / f"{arm}_link.log"
            if llog.is_file():
                A.check(f"arm {arm} link compiled nothing",
                        count_re(llog, r"(^|\s)-c(\s|$)") == 0, "")
                A.check(f"arm {arm} link invoked ar zero times",
                        count_re(llog, r"(?m)^ar\s") == 0, "")

    # The three unchanged-source closure members must carry identical CODE within a codegen
    # family; only the module-consistency symbol and its relocations may differ.  Re-derived
    # here with objcopy rather than trusted from the build job's word.
    objdir = build / "objects"
    if objdir.is_dir():
        for o in ARM_UNCHANGED_SOURCE:
            for fam in (("P", "H", "G"), ("sP", "sH", "sG")):
                texts = {}
                for a in fam:
                    src = objdir / f"{o}.{a}.o"
                    if not src.is_file():
                        texts[a] = None
                        continue
                    with tempfile.TemporaryDirectory() as td:
                        out = Path(td) / "t.bin"
                        r = subprocess.run(["objcopy", "-O", "binary", "--only-section=.text",
                                            str(src), str(out)], capture_output=True)
                        texts[a] = sha256(out) if (r.returncode == 0 and out.is_file()
                                                   and out.stat().st_size > 0) else None
                vals = list(texts.values())
                A.check(f"{o} .text identical across arms {'/'.join(fam)}",
                        all(v is not None for v in vals) and len(set(vals)) == 1,
                        str({k: (v[:12] if v else None) for k, v in texts.items()}))
            # and the preprocessed source really is the same in every arm
            f90s = {a: sha256(objdir / f"{o}.{a}.f90")
                    for a in ARMS if (objdir / f"{o}.{a}.f90").is_file()}
            A.check(f"{o} preprocessed source identical in every arm",
                    len(f90s) == len(ARMS) and len(set(f90s.values())) == 1,
                    f"{len(f90s)} of {len(ARMS)} present, {len(set(f90s.values()))} distinct")

    # the per-arm object manifest: every arm must have replaced the whole closure
    aobj = build / "arm_objects.tsv"
    if A.check("per-arm object manifest retained", aobj.is_file(), str(aobj)):
        per = defaultdict(set)
        for line in aobj.read_text().splitlines()[1:]:
            f = line.split("\t")
            if len(f) == 3:
                per[f[0]].add(f[1])
        for arm in ARMS:
            A.check(f"arm {arm} replaced the whole module-consistency closure",
                    per.get(arm, set()) == set(ARM_OBJECTS),
                    str(sorted(set(ARM_OBJECTS) - per.get(arm, set()))))

    # The port must actually have changed the compiled code, re-derived from .text rather
    # than from an object hash (which always differs, see above).
    def text_sha(o: Path):
        if not o.is_file():
            return None
        with tempfile.TemporaryDirectory() as td:
            out = Path(td) / "t.bin"
            r = subprocess.run(["objcopy", "-O", "binary", "--only-section=.text",
                                str(o), str(out)], capture_output=True)
            if r.returncode != 0 or not out.is_file() or out.stat().st_size == 0:
                return None
            return sha256(out)
    if objdir.is_dir():
        pt = text_sha(objdir / "module_sf_noahlsm.P.o")
        gt = text_sha(objdir / "module_sf_noahlsm.G.o")
        A.check("the core .text differs between P and G -- the port took",
                pt is not None and gt is not None and pt != gt,
                f"P={str(pt)[:12]} G={str(gt)[:12]}")
        dpt = text_sha(objdir / "module_sf_noahdrv.P.o")
        dgt = text_sha(objdir / "module_sf_noahdrv.G.o")
        A.check("the driver .text differs between P and G -- the port took",
                dpt is not None and dgt is not None and dpt != dgt,
                f"P={str(dpt)[:12]} G={str(dgt)[:12]}")

    blogj = find_job_log(base, "noah_build")
    if A.check("build job log retained", blogj is not None, str(blogj)):
        record(packet, "build", blogj, "NOAH_ARM_BUILD: PASS", A)

    # ================================================================== C. ORACLE
    print("\n=== C. oracle (G1) ===")
    olog = find_job_log(oracle, "noah_oracle")
    if A.check("oracle job log retained", olog is not None, str(olog)):
        record(packet, "oracle", olog, "NOAH_DEVICE_ORACLE: PASS", A)
    # re-derive each arm's verdict from its own run log, not from the job's summary
    def arm_total(tag: str):
        f = oracle / f"run_{tag}.log"
        if not f.is_file():
            return None
        m = re.search(r"(?m)^TOTAL_DIFFERING (\d+)", f.read_text(errors="replace"))
        return int(m.group(1)) if m else None

    for tag in ("host_normal", "host_strict"):
        t = arm_total(tag)
        A.check(f"oracle {tag} is EXACT (the transcription proof)", t == 0, f"total_differing={t}")
    dev = {}
    for tag in ("gpu_normal", "gpu_strict"):
        t = arm_total(tag)
        dev[tag] = t
        A.check(f"oracle {tag} ran on the device (is not bit-identical to the host)",
                t is not None and t > 0, f"total_differing={t}")
    packet["derived"]["oracle_device_differing"] = dev
    for m in ("mut1", "mut2", "mut3", "mut4"):
        t = arm_total(m)
        A.check(f"oracle mutant {m} was caught", t is not None and t > 0, f"total_differing={t}")
    for tag in ("host_normal", "host_strict", "gpu_normal", "gpu_strict",
                "mut1", "mut2", "mut3", "mut4"):
        f = oracle / f"run_{tag}.log"
        A.check(f"oracle {tag} reached every branch the case matrix claims",
                f.is_file() and literal_in(f, "COVERAGE: PASS"), "")
    # the device table copy: both directions
    hc = arm_total("host_corrupt")
    A.check("table control: corrupting the host tables DOES change the host answer",
            hc is not None and hc > 0, f"total_differing={hc}")
    gn, gc = oracle / "run_gpu_normal.log", oracle / "run_gpu_corrupt.log"
    if gn.is_file() and gc.is_file():
        def envelope(p: Path) -> list[str]:
            txt = p.read_text(errors="replace").splitlines()
            try:
                i = next(k for k, l in enumerate(txt) if l.startswith("ENVELOPE"))
                j = next(k for k, l in enumerate(txt) if l.startswith("TOTAL_DIFFERING"))
            except StopIteration:
                return []
            return txt[i:j + 1]
        e1, e2 = envelope(gn), envelope(gc)
        A.check("table control: the DEVICE answer does not move when the host copy is corrupted",
                bool(e1) and e1 == e2,
                f"{sum(1 for a,b in zip(e1,e2) if a!=b)} envelope lines differ")
    # the attribution probe's controls must be exact in BOTH codegens, or the residual is
    # not the library and no envelope may be attributed to it
    for tag in ("normal", "strict"):
        pf = oracle / f"probe_{tag}.txt"
        if A.check(f"attribution probe retained for codegen {tag}", pf.is_file(), ""):
            bad = []
            for line in pf.read_text(errors="replace").splitlines():
                if "CONTROL" in line:
                    parts = line.split()
                    try:
                        frac = float(parts[-3])
                    except (ValueError, IndexError):
                        bad.append(line)
                        continue
                    if frac != 0.0:
                        bad.append(line.strip())
            A.check(f"probe {tag}: every CONTROL operation is exact host-vs-device",
                    not bad, "; ".join(bad[:2]))
    pn, ps = oracle / "probe_normal.txt", oracle / "probe_strict.txt"
    if pn.is_file() and ps.is_file():
        A.check("probe: per-operation host/device differences are identical with and without "
                "-Mnofma (so the mechanism is the library, not contraction)",
                pn.read_text() == ps.read_text(), "")

    # ================================================================== D. MODEL
    print("\n=== D. model (G3) ===")
    vlog = find_job_log(base, "noah_validate")
    if A.check("validation job log retained", vlog is not None, str(vlog)):
        record(packet, "model", vlog, "NOAH_VALIDATION: PASS", A)

    # ---- THE INTERLOCK.  Ordering is not identity: check that every gated run executed the
    #      binary it claims and consumed the audited fixture.
    fixture_sha = {}
    for fx in ("fix0_ctl", "fix0_flux", "fix1_flux") + NOAH_FIXTURES:
        for arm in IDEAL_ARMS:
            p = val / "fixtures" / f"{fx}_{arm}" / "wrfinput_d01"
            if p.is_file():
                fixture_sha[(fx, arm)] = sha256(p)
    # L0-B identity proof 1: sf_surface_physics = 0 must still be the pinned value
    for fx in ("fix0_ctl", "fix0_flux"):
        for arm in IDEAL_ARMS:
            got = fixture_sha.get((fx, arm))
            A.check(f"L0-B identity {fx}/{arm}: wrfinput_d01 is the pinned value",
                    got == PINNED_FIX0, f"got={got}")
    # L0-B identity proof 2: sf_surface_physics = 1 (slab) must be byte-identical across L0-B
    A.check("L0-B did not move the sf_surface_physics=1 (slab) fixture",
            fixture_sha.get(("fix1_flux", "i0")) is not None
            and fixture_sha.get(("fix1_flux", "i0")) == fixture_sha.get(("fix1_flux", "iL")),
            f"i0={fixture_sha.get(('fix1_flux','i0'))} iL={fixture_sha.get(('fix1_flux','iL'))}")
    # and L0-B DID fire on the Noah path
    A.check("the five Noah fixtures are five distinct fixtures",
            len({fixture_sha.get((fx, 'iL')) for fx in NOAH_FIXTURES}) == 5, "")
    for fx in NOAH_FIXTURES:
        A.check(f"{fx} differs from the sf_surface_physics=0 fixture (L0-B fired)",
                fixture_sha.get((fx, "iL")) != fixture_sha.get(("fix0_ctl", "iL")), "")
    packet["derived"]["fixture_sha256"] = {f"{k[0]}_{k[1]}": v for k, v in fixture_sha.items()}

    run_ok = 0
    for fx, l, r in GATED_MODEL + REPORTED_MODEL:
        for arm in (l, r):
            d = val / "runs" / f"{fx}_{arm}"
            exe = d / "wrf.exe"
            if exe.is_file():
                A.check(f"{fx}/{arm} ran the binary it claims",
                        sha256(exe) == packet["binaries"].get(f"wrf.exe.{arm}"), "")
                run_ok += 1
            wi = d / "wrfinput_d01"
            if wi.is_file():
                A.check(f"{fx}/{arm} consumed the audited fixture",
                        sha256(wi) == fixture_sha.get((fx, "iL")), "")
    packet["derived"]["interlock_runs_verified"] = run_ok

    # ---- PATH PROOF.  Without this, a capability test that wrongly returned .FALSE. would
    #      route arm G through the upstream host loop and every comparison would pass with
    #      both sides running the same code.
    def path_of(fx: str, arm: str) -> str:
        d = val / "runs" / f"{fx}_{arm}"
        vals = set()
        for f in d.glob("rsl.out.*"):
            vals |= set(re.findall(r"NOAH_PATH=([A-Z_]+)", f.read_text(errors="replace")))
        return ",".join(sorted(vals))
    for fx in NOAH_FIXTURES:
        for arm, want in (("G", "DEVICE"), ("sG", "DEVICE"),
                          ("H", "HOST_KERNEL"), ("sH", "HOST_KERNEL")):
            A.check(f"{fx}/{arm} ran Noah on the claimed path",
                    path_of(fx, arm) == want, f"reported '{path_of(fx, arm)}'")
        A.check(f"{fx}/P cannot report a path (it is the pre-port arm)",
                path_of(fx, "P") == "", f"reported '{path_of(fx,'P')}'")

    # ---- Stage 6: the OTHER direction of the capability test.  Everything above asserts the
    #      kernel RAN.  This asserts that an excluded configuration is actually excluded --
    #      the gap that let an inverted IRR_CHAN clause pass a source-text check for weeks.
    if (val / "runs" / "fix2_glacier_G").is_dir():
        A.check("fix2_glacier/G took the UPSTREAM FALL-BACK, not the kernel",
                path_of("fix2_glacier", "G") == "UPSTREAM_FALLBACK",
                f"reported '{path_of('fix2_glacier', 'G')}'")
    for fx in ("fix2_seaice", "fix2_land12", "fix2_long"):
        if (val / "runs" / f"{fx}_G").is_dir():
            A.check(f"{fx}/G ran Noah on the device",
                    path_of(fx, "G") == "DEVICE", f"reported '{path_of(fx, 'G')}'")
            A.check(f"{fx}/H ran the host kernel",
                    path_of(fx, "H") == "HOST_KERNEL", f"reported '{path_of(fx, 'H')}'")

    # ---- the perturbed fixtures must really be perturbed, or the controls above are empty
    def _fixvar(fx: str, v: str):
        f = val / "fixtures" / f"{fx}_iL" / "wrfinput_d01"
        if not f.is_file():
            return None
        with netCDF4.Dataset(f) as ds:
            ds.set_auto_mask(False)
            return np.asarray(ds.variables[v][0]), np.asarray(ds.variables["XLAND"][0])
    gl = _fixvar("fix2_glacier", "IVGTYP")
    if gl is not None:
        ivg, xland = gl
        land = xland < 1.5
        A.check("fix2_glacier really is land-ice: every land column has IVGTYP == ISICE (24)",
                bool(land.any()) and bool((ivg[land] == 24).all()),
                f"land={int(land.sum())} isice={int((ivg[land] == 24).sum())}")
    si = _fixvar("fix2_seaice", "SEAICE")
    if si is not None:
        xice, _ = si
        A.check("fix2_seaice really is sea ice: SEAICE exceeds the 0.5 threshold everywhere",
                bool((xice >= 0.5).all()), f"min={float(xice.min())}")
    # ---- and the 1x2 fixture must actually have been decomposed 1x2
    nl = val / "runs" / "fix2_land12_G" / "namelist.input"
    if nl.is_file():
        t = nl.read_text(errors="replace")
        A.check("fix2_land12 pinned a 1x2 decomposition in its namelist",
                re.search(r"nproc_x\s*=\s*1", t) is not None
                and re.search(r"nproc_y\s*=\s*2", t) is not None, "")
        nrsl = len(list((val / "runs" / "fix2_land12_G").glob("rsl.out.*")))
        A.check("fix2_land12 ran on exactly 2 ranks", nrsl == 2, f"{nrsl} rsl.out files")

    # ---- re-derive every gated comparison with the AUDIT'S OWN comparator
    def wrfout(fx: str, arm: str) -> Path | None:
        c = sorted((val / "runs" / f"{fx}_{arm}").glob("wrfout_d01_*"))
        return c[0] if c else None
    gated_results = {}
    for fx, l, r in GATED_MODEL:
        a, b = wrfout(fx, l), wrfout(fx, r)
        if not (a and b):
            A.check(f"gated {fx} {l} vs {r}: both outputs present", False, "")
            continue
        res = compare_exact(a, b)
        gated_results[f"{fx}_{l}_vs_{r}"] = {
            "variables": res["variables"], "records": res["records"],
            "differing": res["differing_variables"][:20], "error": res["error"],
        }
        A.check(f"gated {fx} {l} vs {r} is EXACT (re-derived)",
                res["error"] is None and not res["differing_variables"],
                f"{len(res['differing_variables'])} differing of {res['variables']}"
                + (f" err={res['error']}" if res["error"] else ""))
        A.check(f"gated {fx} {l} vs {r} has no non-finite value",
                not res["nonfinite"], ",".join(res["nonfinite"][:5]))
    packet["derived"]["gated_model"] = gated_results

    reported = {}
    for fx, l, r in REPORTED_MODEL:
        a, b = wrfout(fx, l), wrfout(fx, r)
        if not (a and b):
            continue
        res = compare_exact(a, b)
        reported[f"{fx}_{l}_vs_{r}"] = {
            "variables": res["variables"],
            "differing_variables": len(res["differing_variables"]),
            "max_abs": dict(sorted(res["max_abs"].items(), key=lambda kv: -kv[1])[:8]),
            "max_ulp": dict(sorted(res["max_ulp"].items(), key=lambda kv: -kv[1])[:8]),
        }
        # not gated on exactness, but a non-finite value is a defect in any mode
        A.check(f"reported {fx} {l} vs {r} has no non-finite value",
                not res["nonfinite"], ",".join(res["nonfinite"][:5]))
    packet["derived"]["reported_device_vs_host"] = reported

    # ---- EXERCISE and MASKED-OFF proofs, recomputed from the outputs themselves
    # AMENDED 2026-08-17.  The criterion used to be a fixed list -- TSK and TSLB(1) and
    # SMOIS(1) must all have moved -- and it FAILED fix2_rad and fix2_snow.  Arm P, which is
    # UPSTREAM code, produces exactly the same zeros: SMOIS starts at 0.300 everywhere and
    # ulp(0.3) in float32 is 3.0e-08, so with no precipitation the tendency is below the
    # output's resolution, and under a 10 cm snowpack the same is true of layer-1 soil
    # temperature (ulp(283 K) = 3.1e-05 K).  The expectation was false about the MODEL.
    #
    # The replacement is STRICTER, not weaker.  It keeps a positive requirement -- the scheme
    # must show its temperature and ground-flux signature, and the soil-water pathway must
    # show SOMETHING (store moved, or surface/underground runoff), all of which a Noah that
    # never ran leaves at zero -- and it adds a requirement the old check did not have: arm
    # G's zero/non-zero pattern must MATCH ARM P's, field by field.  So the port cannot
    # silently lose a pathway upstream exercises, and no expectation this auditor holds can
    # be contradicted by upstream without being caught here rather than blamed on the port.
    def _exrow(fx, arm):
        w = wrfout(fx, arm)
        if not w:
            return None
        with netCDF4.Dataset(w) as ds:
            ds.set_auto_mask(False)
            g = lambda v: np.asarray(ds.variables[v][:])
            xland = np.asarray(ds.variables["XLAND"][0])
            land, water = xland < 1.5, xland >= 1.5
            tsk, tslb, smois = g("TSK"), g("TSLB"), g("SMOIS")
            hfx, lh, grdflx, t2 = g("HFX"), g("LH"), g("GRDFLX"), g("T2")
            sfroff, udroff = g("SFROFF"), g("UDROFF")
            return {
                "n_records": int(tsk.shape[0]),
                "land_points": int(land.sum()), "water_points": int(water.sum()),
                "tsk_delta_land": float(np.abs(tsk[-1] - tsk[0])[land].max()) if land.any() else 0.0,
                "tsk_delta_water": float(np.abs(tsk[-1] - tsk[0])[water].max()) if water.any() else 0.0,
                "tslb1_delta_land": float(np.abs(tslb[-1, 0] - tslb[0, 0])[land].max()) if land.any() else 0.0,
                "smois1_delta_land": float(np.abs(smois[-1, 0] - smois[0, 0])[land].max()) if land.any() else 0.0,
                "sfroff_end_max": float(sfroff[-1][land].max()) if land.any() else 0.0,
                "udroff_end_max": float(udroff[-1][land].max()) if land.any() else 0.0,
                "hfx_end_min": float(hfx[-1][land].min()) if land.any() else 0.0,
                "hfx_end_max": float(hfx[-1][land].max()) if land.any() else 0.0,
                "lh_end_absmax": float(np.abs(lh[-1][land]).max()) if land.any() else 0.0,
                "grdflx_end_absmax": float(np.abs(grdflx[-1][land]).max()) if land.any() else 0.0,
                "t2_spread": float(t2[-1].max() - t2[-1].min()),
                "wat_tslb_delta": float(np.abs(tslb[-1][:, water] - tslb[0][:, water]).max()) if water.any() else 0.0,
                "wat_smois_delta": float(np.abs(smois[-1][:, water] - smois[0][:, water]).max()) if water.any() else 0.0,
            }

    _SIGNATURE = ("tsk_delta_land", "tslb1_delta_land", "smois1_delta_land",
                  "sfroff_end_max", "udroff_end_max", "lh_end_absmax", "grdflx_end_absmax")
    ex = {}
    for fx in NOAH_FIXTURES:
        row = _exrow(fx, "G")
        if row is None:
            continue
        ex[fx] = row
        rowP = _exrow(fx, "P")
        if row["land_points"] > 0:
            water_pathway = (row["smois1_delta_land"] > 0 or row["sfroff_end_max"] > 0
                             or row["udroff_end_max"] > 0)
            A.check(f"{fx}: the scheme did real work on land",
                    row["tsk_delta_land"] > 0 and row["grdflx_end_absmax"] > 0
                    and row["lh_end_absmax"] > 0 and water_pathway, str(row))
            A.check(f"{fx}: the work is spatially varying, not uniform",
                    row["hfx_end_max"] > row["hfx_end_min"], "")
            # The anchor: whatever upstream does or does not move, the port must agree.
            if A.check(f"{fx}: the upstream arm P is available to anchor the exercise check",
                       rowP is not None, ""):
                mism = [k for k in _SIGNATURE if (row[k] > 0) != (rowP[k] > 0)]
                A.check(f"{fx}: arm G exercises exactly the pathways arm P does",
                        not mism,
                        "; ".join(f"{k}: G={row[k]!r} P={rowP[k]!r}" for k in mism))
        if row["water_points"] > 0:
            # Noah writes NOTHING on an open-water column -- not TSK, not TSLB, not SMOIS.
            A.check(f"{fx}: Noah left every water column untouched",
                    row["tsk_delta_water"] == 0.0 and row["wat_tslb_delta"] == 0.0
                    and row["wat_smois_delta"] == 0.0,
                    f"tsk={row['tsk_delta_water']} tslb={row['wat_tslb_delta']} smois={row['wat_smois_delta']}")
    packet["derived"]["exercise"] = ex
    A.check("the mixed fixture really is mixed",
            ex.get("fix2_mix", {}).get("land_points", 0) > 0
            and ex.get("fix2_mix", {}).get("water_points", 0) > 0, str(ex.get("fix2_mix")))
    A.check("the water fixture really is all water",
            ex.get("fix2_water", {}).get("land_points", -1) == 0, str(ex.get("fix2_water")))

    # ================================================================== E. PERFORMANCE
    print("\n=== E. performance ===")
    tsv = perf / "timings.tsv"
    if A.check("raw timing rows retained", tsv.is_file(), str(tsv)):
        import csv
        rowsp = list(csv.DictReader(tsv.open(), delimiter="\t"))
        scored = [r for r in rowsp if r["scored"] == "1"]
        by_run = defaultdict(list)
        for r in scored:
            by_run[(r["arm"], r["run"])].append(float(r["elapsed_s"]))
        med = defaultdict(list)
        for (arm, run), v in by_run.items():
            med[arm].append(statistics.median(v))
        if "H" in med and "G" in med:
            h, gg = statistics.median(med["H"]), statistics.median(med["G"])
            span = max(max(med["H"]) - min(med["H"]), max(med["G"]) - min(med["G"]))
            delta, ratio = gg - h, gg / h
            packet["derived"]["performance"] = {
                "estimand": "port: candidate-host H vs candidate-GPU G, 400^3 LES step",
                "H_run_median_s": h, "G_run_median_s": gg,
                "H_floor_max_s": [min(med["H"]), max(med["H"])],
                "G_floor_max_s": [min(med["G"]), max(med["G"])],
                "delta_s": delta, "ratio_G_over_H": ratio,
                "percent_change": 100.0 * (ratio - 1.0),
                "larger_repeat_span_s": span,
                "effect_over_span": abs(delta) / span if span else None,
                "resolved": bool(span and abs(delta) > span),
                "runs": len(by_run), "scored_rows": len(scored),
            }
            print("     " + json.dumps(packet["derived"]["performance"], indent=None))
            A.check("performance: 8 runs were scored", len(by_run) == 8, f"{len(by_run)} runs")
            A.check("performance: the effect is resolved against the repeat span",
                    bool(span and abs(delta) > span),
                    f"|delta|={abs(delta):.5f} span={span:.5f}")
            # and it must agree with the number the job printed
            summ = perf / "summary.txt"
            if summ.is_file():
                m = re.search(r"change = ([+-][\d.]+)%", summ.read_text(errors="replace"))
                if m:
                    A.check("performance: the audit re-derives the job's own percentage",
                            abs(float(m.group(1)) - 100.0 * (ratio - 1.0)) < 1e-4,
                            f"job={m.group(1)} audit={100.0*(ratio-1.0):.6f}")
        # the timed binaries must be the ones the model gate passed, and each run must say
        # which path it took
        tb = perf / "timed_binaries.sha256"
        if tb.is_file():
            for line in tb.read_text().splitlines()[1:]:
                arm, h = line.split("\t")
                if arm in ("H", "G"):
                    A.check(f"performance timed the model-gate arm {arm}",
                            h == packet["binaries"].get(f"wrf.exe.{arm}"), "")
        for d in sorted((perf / "runs").glob("b*_p*")):
            arm = d.name.split("_")[-1]
            pf = d / "noah_path.txt"
            xf = d / "wrf.exe.sha256"
            if xf.is_file():
                A.check(f"perf {d.name} executed arm {arm}",
                        xf.read_text().strip() == packet["binaries"].get(f"wrf.exe.{arm}"), "")
            if pf.is_file():
                want = "NOAH_PATH=DEVICE" if arm == "G" else "NOAH_PATH=HOST_KERNEL"
                A.check(f"perf {d.name} took the {arm} path", want in pf.read_text(), pf.read_text().strip())
        # co-tenancy: count DISTINCT job ids, not entries
        pn = perf / "pbsnodes_before.txt"
        if pn.is_file():
            ids = set()
            for m in re.finditer(r"jobs = (.*)", pn.read_text(errors="replace")):
                for tok in m.group(1).split(","):
                    ids.add(tok.strip().split("/")[0])
            ids.discard("")
            packet["derived"]["perf_distinct_jobs_on_node"] = sorted(ids)
            A.check("performance node was private (one distinct PBS job id)",
                    len(ids) == 1, f"{len(ids)} distinct job ids: {sorted(ids)}")
    plog = find_job_log(base, "noah_perf")
    if A.check("performance job log retained", plog is not None, str(plog)):
        record(packet, "performance", plog, "NOAH_PERFORMANCE: DONE", A)

    # ============================================== F. NEGATIVE CONTROLS ON THE AUDIT
    print("\n=== F. negative controls on this auditor ===")
    # (1) the comparator must catch a 1-ULP mutation
    a = wrfout("fix2_land", "P")
    if a and a.is_file():
        with tempfile.TemporaryDirectory() as td:
            tam = Path(td) / "tampered.nc"
            shutil.copy2(a, tam)
            with netCDF4.Dataset(tam, "a") as ds:
                v = ds.variables["TSK"]
                arr = np.asarray(v[:])
                flat = arr.reshape(-1).view(np.int32).copy()
                flat[0] += 1                      # exactly one ULP, on one value
                arr = flat.view(np.float32).reshape(arr.shape)
                v[:] = arr
            res = compare_exact(a, tam)
            A.check("comparator catches a 1-ULP mutation of one value",
                    "TSK" in res["differing_variables"], str(res["differing_variables"][:4]))
            A.check("comparator reports that mutation as 1 ULP",
                    res["max_ulp"].get("TSK") == 1, str(res["max_ulp"].get("TSK")))
    # (2) a 1-bit tamper of a binary must change its hash
    gexe = build / "bin" / "wrf.exe.G"
    if gexe.is_file():
        with tempfile.TemporaryDirectory() as td:
            t = Path(td) / "g"
            shutil.copy2(gexe, t)
            data = bytearray(t.read_bytes())
            data[len(data) // 2] ^= 0x01
            t.write_bytes(bytes(data))
            A.check("a 1-bit tamper of a binary changes its sha256", sha256(t) != sha256(gexe), "")
    # (3) a truncated log must fail its literal check
    if vlog:
        with tempfile.TemporaryDirectory() as td:
            t = Path(td) / "trunc.log"
            t.write_text(vlog.read_text(errors="replace")[: max(1, vlog.stat().st_size // 2)])
            A.check("a truncated log fails its terminal-literal check",
                    not literal_in(t, "NOAH_VALIDATION: PASS"), "")

    # ============================================== G. TRACKED SNAPSHOT
    print("\n=== G. tracked snapshot ===")
    snap = tree / "diagnostics" / "noah_port"
    if snap.is_dir():
        mismatch = []
        for f in sorted(snap.rglob("*")):
            if not f.is_file() or f.name.endswith((".json",)):
                continue
            live_f = base / f.relative_to(snap)
            if not live_f.is_file():
                mismatch.append(f"{f.relative_to(snap)}: absent from the working copy")
            elif sha256(f) != sha256(live_f):
                mismatch.append(f"{f.relative_to(snap)}: differs from the working copy")
        A.check("the tracked harness snapshot is byte-identical to the working copy that ran",
                not mismatch, "; ".join(mismatch[:4]))
    else:
        A.check("tracked harness snapshot present", False, str(snap))

    # ============================================== packet
    packet["status"] = "PASS" if A.failed == 0 else "FAIL"
    args.packet.write_text(json.dumps(packet, indent=2, sort_keys=True) + "\n")
    audit_doc = {
        "format": AUDIT_FORMAT,
        "status": "PASS" if A.failed == 0 else "FAIL",
        "checks_run": len(A.checks), "checks_failed": A.failed,
        "packet": str(args.packet), "packet_sha256": sha256(args.packet),
        "items": A.checks,
    }
    args.audit.write_text(json.dumps(audit_doc, indent=2) + "\n")

    print(f"\nNOAH_PORT_AUDIT: {'PASS' if A.failed == 0 else 'FAIL'}  "
          f"({len(A.checks)} checks, {A.failed} failed)")
    return 0 if A.failed == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
