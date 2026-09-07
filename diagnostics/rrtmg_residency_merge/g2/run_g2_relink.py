#!/usr/bin/env python3
"""Perform the R3/G2 common-archive relink; retain every run in fresh scratch.

Only this evidence directory and the mkdtemp directory are written. The existing
system strace audits link descendants; ptrace must be allowed by the executor.
No make, compiler recorder, source compilation, or archive extraction is used.
"""

import ast
from collections import Counter
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import stat
import subprocess
import sys
import tempfile
import traceback

# Import the project's reader without creating __pycache__ in its directory.
sys.dont_write_bytecode = True
AUTHORIZED = Path(__file__).resolve().parents[1]
EVIDENCE = AUTHORIZED / "g2"
READER = AUTHORIZED.parent / "noahmp_port/w7_gates/binary_evidence.py"
sys.path.insert(0, str(READER.parent))
from binary_evidence import members, text_section, digest  # noqa: E402

SCRATCH_PARENT = Path("/glade/derecho/scratch/fzhao/tmp")
ARM_H = SCRATCH_PARENT / "rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree"
ARM_G = SCRATCH_PARENT / "rrtmg-arm-build.G.5846346.casper-pbs.8UAP0z/tree"
EXPECTED_MEMBERS = (
    "module_ra_rrtmg_lw.o",
    "module_ra_rrtmg_sw.o",
    "module_radiation_driver.o",
)
ORIGINAL_SHA256 = {
    "H": "1bf08dc2b4cbad8ec2f7d77177cf4cd72942701b2891a150034525b782e22b2d",
    "G": "eaa921035c65a84ef7834e950140dfe5b9f5b8d7f1cb4da261b317fb891a30f8",
}
NETCDF_ROOT = "/glade/u/apps/casper/25.10/spack/opt/spack/netcdf/4.9.3/nvhpc/25.9/ajfv"

# Transcribed from the USER'S command, not constructed from compile.log.
BASE_ARGV = [
    "mpif90", "-o", "wrf.exe", "-O2", "-tp=skylake", "-acc=gpu",
    "-gpu=cuda12.9,cc70,lineinfo,mem:managed", "-Minfo=accel", "-Mfree",
    "-byteswapio", "wrf.o", "../main/module_wrf_top.o", "libwrflib.a",
    f"{ARM_H}/external/fftpack/fftpack5/libfftpack.a",
    f"{ARM_H}/external/io_grib1/libio_grib1.a",
    f"{ARM_H}/external/io_grib_share/libio_grib_share.a",
    f"{ARM_H}/external/io_int/libwrfio_int.a",
    f"-L{ARM_H}/external/esmf_time_f90", "-lesmf_time",
    f"{ARM_H}/external/RSL_LITE/librsl_lite.a",
    f"{ARM_H}/frame/module_internal_header_util.o",
    f"{ARM_H}/frame/pack_utils.o",
    f"-L{ARM_H}/external/io_netcdf", "-lwrfio_nf",
    f"-L{NETCDF_ROOT}/lib", f"-L{NETCDF_ROOT}/lib64", "-lnetcdff", "-lnetcdf",
]

CHECK_NAMES = (
    "base_link_matches_log", "full_build_reference_hashes_verified",
    "H_archive_byte_identical", "archive_member_count_745",
    "G_membership_and_order_unchanged", "G_text_diff_exactly_three",
    "G_raw_member_diff_exactly_three", "G_replaced_text_matches_objects",
    "G_replaced_bytes_match_objects", "preparation_ar_count_one",
    "preparation_ranlib_count_one", "link_commands_identical_except_output",
    "link_commands_match_supplied_base", "H_link_succeeded", "G_link_succeeded",
    "link_exec_traces_valid", "no_compiles_in_link_logs",
    "no_source_compile_execs", "no_o_or_mod_changes",
    "no_ar_during_links", "no_ranlib_during_links",
    "binaries_regular_nonempty", "binaries_sha256_differ",
    "link_archives_unchanged", "common_archive_read_only_and_unchanged",
    "source_inputs_unchanged",
)


def sha256(path):
    return digest(Path(path).read_bytes())


def stamp(path):
    """Record content and mutation-sensitive metadata, excluding read-only atime."""
    path = Path(path)
    s = path.lstat()
    result = {"mode": oct(stat.S_IMODE(s.st_mode)), "size": s.st_size,
              "mtime_ns": s.st_mtime_ns, "ctime_ns": s.st_ctime_ns,
              "is_symlink": path.is_symlink()}
    if path.is_file():
        result["sha256"] = sha256(path)
    if path.is_symlink():
        result["symlink_target"] = os.readlink(path)
    return result


def snapshot(directory):
    return {str(p.relative_to(directory)): stamp(p)
            for p in sorted(directory.rglob("*"))}


def object_entries(entries):
    return {name: value for name, value in entries.items()
            if Path(name).suffix.lower() in (".o", ".mod")}


def check(data, name, value):
    data["checks"][name] = bool(value)
    data["checks_completed"].append(name)


def require_checks(data):
    failed = [name for name in data["checks_completed"]
              if not data["checks"][name]]
    if failed:
        raise AssertionError("checks failed: " + ", ".join(failed))


def normalize_output(command):
    argv = shlex.split(command)
    assert argv.count("-o") == 1, "expected exactly one output option"
    argv[argv.index("-o") + 1] = "<OUTPUT>"
    return shlex.join(argv)


def verify_base_command(data):
    log = ARM_H.parent / "logs/compile.log"
    with log.open() as stream:
        line = next(line for number, line in enumerate(stream, 1) if number == 16482)
    tokens = shlex.split(line)
    prefix_ok = (tokens[0] == "time" and tokens[2] == "--compiler"
                 and Path(tokens[1]).name == "compiler_probe.py"
                 and Path(tokens[3]).name == "mpif90")
    normalized = ["mpif90", *tokens[4:]] if prefix_ok else tokens
    data["base_link"] = {
        "source": "user-supplied command; compile.log used only for verification",
        "command": shlex.join(BASE_ARGV), "argv": BASE_ARGV,
        "compile_log": str(log), "line_number": 16482,
        "raw_log_line": line.rstrip("\n"),
        "recorder_prefix": tokens[:3], "logged_real_mpif90": tokens[3],
        "normalization": "remove time/recorder/--compiler; mpif90 basename; shell whitespace",
        "normalized_log_command": shlex.join(normalized),
        "discrepancy": None if prefix_ok and normalized == BASE_ARGV else {
            "expected": BASE_ARGV, "actual": normalized},
    }
    check(data, "base_link_matches_log", prefix_ok and normalized == BASE_ARGV)
    require_checks(data)


def load_environment(run, data):
    env_path = run / "environment.json"
    env_log = run / "logs/environment.log"
    export_code = "import json,os,sys;open(sys.argv[1],'x').write(json.dumps(dict(os.environ)))"
    script = "\n".join([
        "set -euo pipefail", "module purge",
        "module load ncarenv/25.10 nvhpc/25.9 openmpi/5.0.8 netcdf/4.9.3",
        "export NETCDF_classic=1",
        'export LD_LIBRARY_PATH="$NETCDF/lib:$NETCDF/lib64:${LD_LIBRARY_PATH:-}"',
        "ulimit -s unlimited", "module list",
        shlex.join([sys.executable, "-c", export_code, str(env_path)]),
    ])
    env = dict(os.environ, TMPDIR=str(run / "tmp"),
               PYTHONDONTWRITEBYTECODE="1", XDG_CACHE_HOME=str(run / "cache"),
               CUDA_CACHE_PATH=str(run / "cuda_cache"))
    with env_log.open("xb") as log:
        result = subprocess.run(["bash", "-lc", script], cwd=run, env=env,
                                stdout=log, stderr=subprocess.STDOUT)
    data["environment"] = {"setup_command": script, "log": str(env_log),
                           "returncode": result.returncode}
    if result.returncode:
        raise RuntimeError("environment setup failed:\n" + env_log.read_text(errors="replace"))
    env = json.loads(env_path.read_text())
    compiler = shutil.which("mpif90", path=env["PATH"])
    data["environment"].update({key: env.get(key) for key in (
        "NETCDF", "NETCDF_classic", "LD_LIBRARY_PATH", "TMPDIR", "PATH")})
    data["environment"]["resolved_mpif90"] = compiler
    assert compiler == data["base_link"]["logged_real_mpif90"], "mpif90 differs from base build"
    assert env["NETCDF_classic"] == "1"
    assert env["NETCDF"] == NETCDF_ROOT
    assert env["LD_LIBRARY_PATH"].split(":")[:2] == [NETCDF_ROOT + "/lib", NETCDF_ROOT + "/lib64"]
    return env


def prepare_archives(run, env, data):
    common = run / "main"
    common.mkdir()
    for name in ("wrf.o", "module_wrf_top.o", "libwrflib.a"):
        shutil.copy2(ARM_H / "main" / name, common / name)
    immutable = run / "immutable_libwrflib.a"
    shutil.copy2(common / "libwrflib.a", immutable)
    immutable.chmod(0o444)
    data["immutable_archive"] = {"path": str(immutable), "before": stamp(immutable)}
    for arm in ("H", "G"):
        directory = run / arm
        directory.mkdir()
        shutil.copy2(common / "wrf.o", directory / "wrf.o")
        shutil.copyfile(immutable, directory / "libwrflib.a")

    for tool, args in (
        ("ar", ["r", str(run / "G/libwrflib.a"),
                *(str(ARM_G / "phys" / name) for name in EXPECTED_MEMBERS)]),
        ("ranlib", [str(run / "G/libwrflib.a")]),
    ):
        executable = shutil.which(tool, path=env["PATH"])
        if not executable:
            raise RuntimeError(f"required existing tool unavailable: {tool}")
        argv = [executable, *args]
        log_path = run / "logs" / f"prepare_{tool}.log"
        data["counts"]["archive_preparation"][tool] += 1
        record = {"tool": tool, "argv": argv, "command": shlex.join(argv), "log": str(log_path)}
        data["archive_preparation_commands"].append(record)
        with log_path.open("xb") as log:
            result = subprocess.run(argv, cwd=run, env=env, stdout=log, stderr=subprocess.STDOUT)
        record["returncode"] = result.returncode
        if result.returncode:
            raise RuntimeError(f"{tool} failed:\n" + log_path.read_text(errors="replace"))
    check(data, "preparation_ar_count_one", data["counts"]["archive_preparation"]["ar"] == 1)
    check(data, "preparation_ranlib_count_one", data["counts"]["archive_preparation"]["ranlib"] == 1)

    base_bytes = immutable.read_bytes()
    h_bytes = (run / "H/libwrflib.a").read_bytes()
    g_bytes = (run / "G/libwrflib.a").read_bytes()
    data["archive_sha256_before_link"] = {
        "immutable": digest(base_bytes), "H": digest(h_bytes), "G": digest(g_bytes)}
    check(data, "H_archive_byte_identical", h_bytes == base_bytes)
    del h_bytes
    base_members, g_members = members(base_bytes), members(g_bytes)
    base_names = [name for name, _ in base_members]
    g_names = [name for name, _ in g_members]
    comparison = data["member_comparison"] = {
        "reader": str(READER), "reader_sha256": sha256(READER),
        "immutable_count": len(base_members), "H_count": len(base_members),
        "G_count": len(g_members), "immutable_member_names": base_names,
        "G_member_names": g_names, "expected_different_members": list(EXPECTED_MEMBERS),
        "members": [], "replacements": {},
    }
    check(data, "archive_member_count_745", len(base_members) == len(g_members) == 745)
    check(data, "G_membership_and_order_unchanged", base_names == g_names)
    comparison["baseline_duplicate_member_counts"] = {
        name: count for name, count in Counter(base_names).items() if count > 1}
    assert all(base_names.count(name) == 1 for name in EXPECTED_MEMBERS), "replacement member missing or ambiguous"
    require_checks(data)
    text_diffs, byte_diffs = [], []
    for index, ((name, base), (_, changed)) in enumerate(zip(base_members, g_members)):
        base_text, changed_text = text_section(base), text_section(changed)
        if base_text != changed_text:
            text_diffs.append(name)
        if base != changed:
            byte_diffs.append(name)
        comparison["members"].append({
            "index": index, "name": name,
            "immutable_sha256": digest(base), "H_sha256": digest(base), "G_sha256": digest(changed),
            "immutable_text_sha256": digest(base_text), "H_text_sha256": digest(base_text),
            "G_text_sha256": digest(changed_text),
            "text_equal": base_text == changed_text, "bytes_equal": base == changed,
        })
        if name in EXPECTED_MEMBERS:
            source = ARM_G / "phys" / name
            source_bytes = source.read_bytes()
            comparison["replacements"][name] = {
                "source": str(source), "source_sha256": digest(source_bytes),
                "source_text_sha256": digest(text_section(source_bytes)),
                "archive_sha256": digest(changed), "archive_text_sha256": digest(changed_text),
                "immutable_text_sha256": digest(base_text),
                "text_matches_source": changed_text == text_section(source_bytes),
                "bytes_match_source": changed == source_bytes,
            }
    comparison["text_different_members"] = text_diffs
    comparison["raw_different_members"] = byte_diffs
    check(data, "G_text_diff_exactly_three", sorted(text_diffs) == sorted(EXPECTED_MEMBERS))
    check(data, "G_raw_member_diff_exactly_three", sorted(byte_diffs) == sorted(EXPECTED_MEMBERS))
    replacements = comparison["replacements"]
    check(data, "G_replaced_text_matches_objects", set(replacements) == set(EXPECTED_MEMBERS)
          and all(r["text_matches_source"] for r in replacements.values()))
    check(data, "G_replaced_bytes_match_objects", set(replacements) == set(EXPECTED_MEMBERS)
          and all(r["bytes_match_source"] for r in replacements.values()))
    require_checks(data)


def trace_evidence(path):
    """Read execve argv from strace; fail closed on unparsed syscall entries."""
    result = {"path": str(path), "executions": [], "unparsed": [],
              "ar": 0, "ranlib": 0, "source_compile_invocations": []}
    if not path.is_file():
        result["valid"] = False
        return result
    result["sha256"] = sha256(path)
    for line in path.read_text(errors="replace").splitlines():
        if not re.search(r"\bexecve(?:at)?\(", line):
            continue
        match = re.search(r'\bexecve(?:at)?\((?:\d+, )?("(?:[^"\\]|\\.)*"), (\[.*\])', line)
        try:
            if not match:
                raise ValueError("unrecognized execve entry")
            executable, argv = ast.literal_eval(match[1]), ast.literal_eval(match[2])
            if not isinstance(argv, list) or not all(isinstance(arg, str) for arg in argv):
                raise ValueError("incomplete argv")
        except (SyntaxError, ValueError):
            result["unparsed"].append(line)
            continue
        entry = {"executable": executable, "argv": argv,
                 "success": bool(re.search(r"= 0$", line))}
        result["executions"].append(entry)
        name = Path(executable).name
        for tool in ("ar", "ranlib"):
            if re.fullmatch(r"(?:[\w.+-]+-)?" + tool + r"(?:-\d[\d.]*)?", name):
                result[tool] += 1  # Count attempts too; zero is stricter than successful execs.
        compiler = re.search(r"(?:mpif\w*|nvfortran|pgfortran|gfortran|ifort|ifx|flang|gcc|g\+\+|clang(?:\+\+)?|cc|c\+\+)(?:-\d[\d.]*)?$", name)
        if compiler and ("-c" in argv or any(re.search(r"\.(?:f90|f|for|f95|c|cc|cpp)$", arg, re.I) for arg in argv[1:])):
            result["source_compile_invocations"].append(entry)
    result["valid"] = bool(result["executions"]) and not result["unparsed"]
    return result


def link_arms(run, env, data):
    tracer = shutil.which("strace", path=env["PATH"])
    if not tracer:
        raise RuntimeError("existing system strace required for descendant ar/ranlib evidence")
    for arm in ("H", "G"):
        argv = list(BASE_ARGV)
        argv[2] = str(run / arm / "wrf.exe")
        data["links"][arm] = {"cwd": str(run / arm), "argv": argv,
                              "command": shlex.join(argv), "output": argv[2]}
    h_command, g_command = (data["links"][arm]["command"] for arm in ("H", "G"))
    normalized = [normalize_output(command) for command in (h_command, g_command)]
    check(data, "link_commands_identical_except_output", normalized[0].encode() == normalized[1].encode())
    check(data, "link_commands_match_supplied_base", all(command == normalize_output(shlex.join(BASE_ARGV)) for command in normalized))
    data["normalized_link_command"] = normalized[0]
    # Also assert literal string identity after replacing only the output path.
    assert h_command.replace(data["links"]["H"]["output"], "<OUTPUT>", 1).encode() == g_command.replace(data["links"]["G"]["output"], "<OUTPUT>", 1).encode()
    require_checks(data)
    data["common_main_before_link"] = snapshot(run / "main")
    for arm in ("H", "G"):
        record = data["links"][arm]
        directory = run / arm
        log_path, trace_path = (run / "logs" / f"{arm}.{suffix}" for suffix in ("link.log", "execve.log"))
        record["log"] = str(log_path)
        record["before"] = snapshot(directory)
        record["trace_argv"] = [tracer, "-f", "-s", "1048576", "-e", "trace=execve,execveat", "-o", str(trace_path), *record["argv"]]
        print(f"LINK {arm}: starting; log={log_path}", flush=True)
        with log_path.open("xb") as log:
            result = subprocess.run(record["trace_argv"], cwd=directory, env=env,
                                    stdout=log, stderr=subprocess.STDOUT)
        record["returncode"] = result.returncode
        record["after"] = snapshot(directory)
        record["o_mod_unchanged"] = object_entries(record["before"]) == object_entries(record["after"])
        log_text = log_path.read_text(errors="replace")
        record["log_sha256"] = sha256(log_path)
        # Literal searches requested by the gate, plus lowercase Fortran variants.
        record["compile_log_markers"] = [
            {"line_number": number, "line": line}
            for number, line in enumerate(log_text.splitlines(), 1)
            if ".f90" in line.lower() or ".F" in line or "-c " in line
        ]
        record["trace"] = trace_evidence(trace_path)
        data["counts"]["links"][arm] = {tool: record["trace"][tool] for tool in ("ar", "ranlib")}
        output = directory / "wrf.exe"
        record["regular_nonempty"] = output.is_file() and not output.is_symlink() and output.stat().st_size > 0
        record["sha256"] = sha256(output) if record["regular_nonempty"] else None
        record["original_full_build_sha256"] = ORIGINAL_SHA256[arm]
        record["matches_original_full_build"] = record["sha256"] == ORIGINAL_SHA256[arm]
        check(data, f"{arm}_link_succeeded", result.returncode == 0)
        if result.returncode:
            data["errors"].append(f"arm {arm} link exited {result.returncode}:\n{log_text}")
        print(f"LINK {arm}: exit={result.returncode}", flush=True)
    data["common_main_after_link"] = snapshot(run / "main")
    links = list(data["links"].values())
    check(data, "link_exec_traces_valid", all(r["trace"]["valid"] and any(
        e["executable"] == data["environment"]["resolved_mpif90"] and e["success"]
        for e in r["trace"]["executions"]) for r in links))
    check(data, "no_compiles_in_link_logs", all(not r["compile_log_markers"] for r in links))
    check(data, "no_source_compile_execs", all(not r["trace"]["source_compile_invocations"] for r in links))
    check(data, "no_o_or_mod_changes", all(r["o_mod_unchanged"] for r in links)
          and object_entries(data["common_main_before_link"]) == object_entries(data["common_main_after_link"]))
    for tool in ("ar", "ranlib"):
        check(data, f"no_{tool}_during_links", all(r["trace"][tool] == 0 and r["trace"]["valid"] for r in links))
    check(data, "binaries_regular_nonempty", all(r["regular_nonempty"] for r in links))
    check(data, "binaries_sha256_differ", all(r["sha256"] for r in links) and links[0]["sha256"] != links[1]["sha256"])
    data["archive_sha256_after_link"] = {arm: sha256(run / arm / "libwrflib.a") for arm in ("H", "G")}
    check(data, "link_archives_unchanged", all(
        data["archive_sha256_after_link"][arm] == data["archive_sha256_before_link"][arm] for arm in ("H", "G")))


def write_reports(data, run):
    data["checks"]["overall"] = all(data["checks"].get(name, False) for name in CHECK_NAMES) and not data["errors"]
    data["finished_utc"] = datetime.now(timezone.utc).isoformat()
    serialized = json.dumps(data, indent=2) + "\n"
    # Retain the complete report for every attempt; never rename/delete old runs.
    (run / "G2_RESULTS.json").write_text(serialized)
    (EVIDENCE / "G2_RESULTS.json").write_text(serialized)
    lines = ["# G2 controlled relink", "", f"Overall: **{'PASS' if data['checks']['overall'] else 'FAILED'}**.", "",
             f"Scratch directory: `{run}`. H = `3cad70d`; G objects = `a7e95a5`.", "",
             "The base command is transcribed from the supplied command and checked against H compile.log line 16482. "
             "Only the output pathname differs between link commands. Full member hashes, ordered membership, "
             "directory snapshots and process argv are in G2_RESULTS.json. Original-build binary matches are informational.", "",
             "| Check | Passed |", "|---|---|"]
    lines += [f"| {name} | {str(value).lower()} |" for name, value in data["checks"].items()]
    lines += ["", "| Phase | ar invocations | ranlib invocations |", "|---|---:|---:|"]
    phases = {"Archive preparation": data["counts"]["archive_preparation"], **data["counts"]["links"]}
    lines += [f"| {phase} | {counts['ar']} | {counts['ranlib']} |" for phase, counts in phases.items()]
    lines += ["", "Link counts include all matching execve attempts in the link process trees; unparsed entries fail the audit.", "",
              "| Archive before link | SHA256 |", "|---|---|"]
    lines += [f"| {name} | `{value}` |" for name, value in data.get("archive_sha256_before_link", {}).items()]
    comparison = data.get("member_comparison", {})
    lines += ["", "| Member comparison | Result |", "|---|---|",
              f"| Immutable / H / G member counts | {comparison.get('immutable_count')} / {comparison.get('H_count')} / {comparison.get('G_count')} |",
              f"| Preserved baseline duplicate names | {comparison.get('baseline_duplicate_member_counts')} |",
              f"| Changed .text members | {', '.join(comparison.get('text_different_members', []))} |",
              f"| Changed raw members | {', '.join(comparison.get('raw_different_members', []))} |", "",
              "| Replaced member | Immutable .text SHA256 | G archive .text SHA256 | G object .text SHA256 | Matches object |", "|---|---|---|---|---|"]
    for name, r in comparison.get("replacements", {}).items():
        lines.append(f"| {name} | `{r['immutable_text_sha256']}` | `{r['archive_text_sha256']}` | `{r['source_text_sha256']}` | {r['text_matches_source']} |")
    lines += ["", "| Arm | Relinked binary SHA256 | Original full-build SHA256 | Matches original |", "|---|---|---|---|"]
    for arm, r in data["links"].items():
        lines.append(f"| {arm} | `{r.get('sha256')}` | `{ORIGINAL_SHA256[arm]}` | {r.get('matches_original_full_build')} |")
    lines += ["", "| Arm | Link command | Full stdout + stderr | Process trace |", "|---|---|---|---|"]
    for arm, r in data["links"].items():
        lines.append(f"| {arm} | `{r['command']}` | `{r.get('log')}` | `{r.get('trace', {}).get('path')}` |")
    lines += ["", "| Read-only input | SHA256 before | SHA256 after |", "|---|---|---|"]
    for path, r in data.get("source_inputs_before", {}).items():
        after = data.get("source_inputs_after", {}).get(path, {})
        lines.append(f"| `{path}` | `{r.get('sha256')}` | `{after.get('sha256')}` |")
    if data["errors"]:
        lines += ["", "Errors:", "", "```text", *data["errors"], "```"]
    markdown = "\n".join(lines) + "\n"
    (run / "G2_RESULTS.md").write_text(markdown)
    (EVIDENCE / "G2_RESULTS.md").write_text(markdown)


def main():
    run = Path(tempfile.mkdtemp(prefix="rrtmg-g2-relink.", dir=SCRATCH_PARENT))
    shutil.copy2(__file__, run / "run_g2_relink.py")
    for name in ("logs", "tmp", "cache", "cuda_cache"):
        (run / name).mkdir()
    data = {"schema_version": 1, "started_utc": datetime.now(timezone.utc).isoformat(),
            "scratch_directory": str(run), "script": str(Path(__file__).resolve()),
            "script_sha256": sha256(__file__), "arm_H_tree": str(ARM_H), "arm_G_tree": str(ARM_G),
            "checks": dict.fromkeys(CHECK_NAMES, False), "checks_completed": [],
            "counts": {"archive_preparation": {"ar": 0, "ranlib": 0}, "links": {}},
            "archive_preparation_commands": [], "links": {}, "errors": []}
    print(f"SCRATCH={run}", flush=True)
    try:
        verify_base_command(data)
        print("BASE_LINK_LOG_MATCH=true", flush=True)
        sources = [ARM_H / "main" / name for name in ("wrf.o", "module_wrf_top.o", "libwrflib.a", "wrf.exe")]
        sources += [ARM_G / "main/wrf.exe", *(ARM_G / "phys" / name for name in EXPECTED_MEMBERS)]
        sources += [Path(arg) for arg in BASE_ARGV if arg.startswith(str(ARM_H) + "/")]
        sources += [ARM_H / "external/esmf_time_f90/libesmf_time.a", ARM_H / "external/io_netcdf/libwrfio_nf.a"]
        data["source_inputs_before"] = {str(path): stamp(path) for path in sources}
        check(data, "full_build_reference_hashes_verified", all(
            data["source_inputs_before"][str(tree / "main/wrf.exe")]["sha256"] == ORIGINAL_SHA256[arm]
            for arm, tree in (("H", ARM_H), ("G", ARM_G))))
        require_checks(data)
        env = load_environment(run, data)
        prepare_archives(run, env, data)
        print("ARCHIVE_MEMBERS=745; TEXT_DIFFERENCES=" + ",".join(data["member_comparison"]["text_different_members"]), flush=True)
        print("ARCHIVE_PREPARATION: ar=1 ranlib=1", flush=True)
        link_arms(run, env, data)
    except Exception as error:
        data["errors"].append(f"{type(error).__name__}: {error}\n{traceback.format_exc()}")
    finally:
        try:
            if "immutable_archive" in data:
                immutable = data["immutable_archive"]
                immutable["after"] = stamp(immutable["path"])
                check(data, "common_archive_read_only_and_unchanged", immutable["before"] == immutable["after"]
                      and immutable["after"]["mode"] == "0o444")
            if "source_inputs_before" in data:
                data["source_inputs_after"] = {path: stamp(path) for path in data["source_inputs_before"]}
                check(data, "source_inputs_unchanged", data["source_inputs_before"] == data["source_inputs_after"])
        except Exception:
            data["errors"].append(traceback.format_exc())
        write_reports(data, run)
    if not data["checks"]["overall"]:
        failed = [name for name, value in data["checks"].items() if not value and name != "overall"]
        print("FAILED: " + ", ".join(failed))
        for error in data["errors"]:
            print(error)
        return 1
    for arm, record in data["links"].items():
        print(f"RELINK_{arm}_SHA256={record['sha256']}")
        print(f"RELINK_{arm}_MATCHES_FULL_BUILD={str(record['matches_original_full_build']).lower()}")
    print("LINK_COUNTS: H ar=0 ranlib=0; G ar=0 ranlib=0")
    print("LINK_COMMANDS_IDENTICAL_EXCEPT_OUTPUT=true")
    print("RESULTS=g2/G2_RESULTS.json g2/G2_RESULTS.md")
    print("PASS: all G2 controlled-relink checks passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
