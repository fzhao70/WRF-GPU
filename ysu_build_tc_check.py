#!/usr/bin/env python3
"""Local, dependency-free checks and file-preserving setup for ysu_build_tc.pbs."""
import hashlib
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import sys

ROOT = Path(__file__).resolve().parent
SKIP = {".git", ".agents", ".codex", "diagnostics"}
ALLOWED_REMOVALS = {
    "phys/module_bl_ysu.o", "phys/module_bl_ysu.f90",
    "phys/physics_mmm/bl_ysu.o", "phys/physics_mmm/bl_ysu.tmp.f90",
    "main/wrf.exe", "main/ideal.exe",
}


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def inventory():
    result = {}
    for here, dirs, files in os.walk(ROOT):
        dirs[:] = [d for d in dirs if d not in SKIP]
        for name in files + [d for d in dirs if (Path(here) / d).is_symlink()]:
            path = Path(here) / name
            rel = str(path.relative_to(ROOT))
            st = path.lstat()
            result[rel] = [st.st_mode, st.st_size, st.st_mtime_ns,
                           os.readlink(path) if path.is_symlink() else None]
    return result


def protected(rel):
    return (rel in {"configure.wrf", "phys/module_bl_ysu.F", "phys/physics_mmm/bl_ysu.F90"}
            or rel.startswith(("run/", "test/", "phys/ysu_gpu_oracle/"))
            or rel.endswith(".pre-gpu"))


def snapshot(folder):
    before = inventory()
    (folder / "files.before.json").write_text(json.dumps(before, indent=2) + "\n")
    hashes = {}
    for rel in before:
        if protected(rel) and not (ROOT / rel).is_symlink():
            hashes[rel] = hashlib.sha256((ROOT / rel).read_bytes()).hexdigest()
    (folder / "protected.sha256.json").write_text(json.dumps(hashes, indent=2) + "\n")


def finish(folder):
    before = json.loads((folder / "files.before.json").read_text())
    after = inventory()
    changes = [("CREATED" if rel not in before else "MODIFIED", rel)
               for rel in sorted(after) if before.get(rel) != after[rel]]
    missing = sorted(set(before) - set(after))
    report = folder / "files.changed.txt"
    report.write_text("".join(f"{kind} {ROOT / rel}\n" for kind, rel in changes)
                      + "".join(f"MISSING {ROOT / rel}\n" for rel in missing)
                      + f"CREATED {report}\n")
    violations = [rel for _, rel in changes if protected(rel)]
    violations += [rel for rel in missing if rel not in ALLOWED_REMOVALS]
    for rel, digest in json.loads((folder / "protected.sha256.json").read_text()).items():
        if not (ROOT / rel).is_file() or hashlib.sha256((ROOT / rel).read_bytes()).hexdigest() != digest:
            violations.append(rel)
    require(not violations, "Protected/deleted file check failed: " + ", ".join(sorted(set(violations))))
    print("Protected sources, test/, run/, oracle, and .pre-gpu files unchanged")
    print(f"File inventory: {report}")


def make_setup(folder):
    """Copy make recipes; skip case installation and preserve every intermediate."""
    source = (ROOT / "Makefile").read_text().splitlines(keepends=True)
    chunks = []
    pending = ""
    for line in source:
        pending += line
        if not line.rstrip().endswith("\\"):
            chunks.append(pending)
            pending = ""
    require(not pending, "Unexpected unfinished Makefile continuation")
    output = []
    skipped = []
    for chunk in chunks:
        if re.match(r"\t\s*\(\s*cd\s+(run\b|test/)", chunk):
            skipped.append(chunk)
            output.append('\t@echo "YSU build: preserved run/ and test/ installation files"\n')
        else:
            chunk = chunk.replace("/bin/rm -f", ":")
            # phys/submodules uses paths relative to the wrong directory and would
            # run git submodule update even when the tree is already populated.
            chunk = chunk.replace("$(MAKE) submodules", 'echo "YSU build: using populated physics submodules"')
            output.append(chunk)
    require(any("test/em_tropical_cyclone" in x for x in skipped), "Case installation was not intercepted")
    (folder / "Makefile.build-only").write_text("".join(output))
    (folder / "installation.skipped.txt").write_text("".join(skipped))
    bindir = folder / "bin"
    bindir.mkdir()
    real_make = shutil.which("make")
    require(real_make, "make is unavailable")
    wrapper = bindir / "make"
    wrapper.write_text("#!/bin/bash\nset -e\n"
                       + "if [ \"$PWD\" = " + shlex.quote(str(ROOT)) + " ]; then\n"
                       + "  exec " + shlex.quote(real_make) + " -f "
                       + shlex.quote(str(folder / "Makefile.build-only"))
                       + ' "$@" -j 1 RM=: MV=:\nfi\n'
                       + "exec " + shlex.quote(real_make) + ' "$@" -j 1 RM=: MV=:\n')
    wrapper.chmod(0o755)


def directive_check(log):
    lines = log.read_text(errors="replace").splitlines()
    command = re.compile(r"(?:^|\s)(?:\S*/)?mpif90\s+-o\s+(\S+\.o)\s+-c(?:\s|$)")
    starts = [(i, command.search(line).group(1)) for i, line in enumerate(lines) if command.search(line)]
    sections = {}
    for number, (start, obj) in enumerate(starts):
        end = starts[number + 1][0] if number + 1 < len(starts) else len(lines)
        if obj in {"module_bl_ysu.o", "physics_mmm/bl_ysu.o"}:
            # Stop at the next make recipe, so another file's preprocessing or
            # diagnostics cannot satisfy a YSU assertion.
            for pos in range(start + 1, end):
                if re.match(r"^(?:sed |(?:/\S+/)?(?:rm|ar|ranlib) |: |make(?:\[| ))", lines[pos]):
                    end = pos
                    break
            require(obj not in sections, f"Ambiguous repeated compilation of {obj}")
            sections[obj] = lines[start:end]
    try:
        for obj in ("module_bl_ysu.o", "physics_mmm/bl_ysu.o"):
            require(obj in sections, f"Missing actual mpif90 -o {obj} -c command")
            tokens = shlex.split(sections[obj][0])
            require(any(t == "-acc" or t.startswith("-acc=") for t in tokens), f"{obj}: -acc missing")
            require(any(t.startswith("-gpu=") for t in tokens), f"{obj}: -gpu= missing")
            require("-Minfo=accel" in tokens, f"{obj}: -Minfo=accel missing")
            print(f"PASS compile flags: {obj}")
            print(sections[obj][0])
        routine_lines = sections["physics_mmm/bl_ysu.o"]
        banners = [(i, m.group(1).lower()) for i, line in enumerate(routine_lines)
                   if (m := re.fullmatch(r"([a-zA-Z_]\w*):", line))]
        for name in ("bl_ysu_col", "tridi2n_col", "tridin_ysu_col", "get_pblh"):
            matches = []
            for index, (start, routine) in enumerate(banners):
                if routine == name:
                    end = banners[index + 1][0] if index + 1 < len(banners) else len(routine_lines)
                    matches = [line for line in routine_lines[start:end]
                               if re.search(r"Generating acc routine seq\b", line)]
            require(matches, f"{name}: no accelerator sequential routine generated")
            print(f"PASS sequential accelerator routine: {name}")
            print(name + ":")
            print("\n".join(matches))
        wrapper = sections["module_bl_ysu.o"]
        collapse = [i for i, line in enumerate(wrapper)
                    if "!$acc loop" in line and "gang" in line and "vector" in line and "collapse(2)" in line]
        require(len(collapse) == 1, "module_bl_ysu: missing or ambiguous collapse(2) GPU loop")
        pos = collapse[0]
        gpu = [i for i in range(pos) if "Generating NVIDIA GPU code" in wrapper[i]]
        require(gpu, "module_bl_ysu: no NVIDIA GPU code generated before collapse(2)")
        preprocessed = (ROOT / "phys/module_bl_ysu.f90").read_text().splitlines()
        line_number = int(re.match(r"\s*(\d+),", wrapper[pos]).group(1))
        require(re.search(r"do\s+j\s*=\s*jts\s*,\s*jte", preprocessed[line_number - 1], re.I),
                "Generated collapse loop does not map to the YSU j-column loop")
        require(re.search(r"do\s+i\s*=\s*its\s*,\s*ite", preprocessed[line_number], re.I),
                "Generated collapse loop does not contain the YSU i-column loop")
        print("PASS module_bl_ysu column kernel: collapse(2)")
        print("\n".join(wrapper[gpu[-1]:pos + 2]))
        for obj in ("module_bl_ysu.o", "physics_mmm/bl_ysu.o"):
            restrictions = [line for line in sections[obj] if "Accelerator restriction" in line]
            restrictions += [line for line in lines if "Accelerator restriction" in line
                             and ("module_bl_ysu." in line if obj == "module_bl_ysu.o"
                                  else re.search(r"(?<!module_)\bbl_ysu\.", line))]
            require(not restrictions, f"{obj}: " + "\n".join(restrictions))
            print(f"PASS no Accelerator restriction: {obj}")
        print("ALL STEP 2 DIRECTIVE-LIVENESS ASSERTIONS PASSED")
    except Exception:
        print("FAIL: relevant YSU compilation sections follow")
        for obj, section in sections.items():
            print(f"--- {obj} ---")
            print("\n".join(section))
        if not sections:
            for i, line in enumerate(lines):
                if "ysu" in line.lower():
                    print("\n".join(lines[max(0, i - 2):i + 12]))
        raise


def setup_run(run):
    require(not run.exists(), f"Refusing to overwrite an existing run directory: {run}")
    run.mkdir(parents=True)
    case = ROOT / "test/em_tropical_cyclone"
    for path in sorted(case.iterdir()):
        if path.name == "namelist.input":
            shutil.copyfile(path, run / path.name)
        else:
            (run / path.name).symlink_to(path)
    # Both the case CMakeLists.txt and the traditional Makefile specify these.
    for name in ("LANDUSE.TBL", "README.namelist"):
        require((ROOT / "run" / name).is_file(), f"Missing case runtime file: {name}")
        (run / name).symlink_to(ROOT / "run" / name)
    for name in ("ideal.exe", "wrf.exe"):
        (run / name).symlink_to(ROOT / "main" / name)
    original = (case / "namelist.input").read_text()
    namelist = original
    changes = {"run_days": "0", "run_minutes": "20", "end_day": "1",
               "end_minute": "20", "history_interval": "20"}
    for key, value in changes.items():
        namelist, count = re.subn(r"(?mi)^(\s*" + key + r"\s*=\s*)[^,\n]+", r"\g<1>" + value, namelist)
        require(count == 1, f"Expected exactly one {key} in shipped namelist")
    physics = r"(?is)&physics\b.*?\n\s*/"
    require(re.search(physics, original).group() == re.search(physics, namelist).group(), "Physics changed")
    require(re.search(r"(?m)^\s*time_step\s*=\s*60\s*,", namelist), "Unexpected shipped timestep")
    (run / "namelist.input").write_text(namelist)
    report = "\n".join(f"{key} = {value}" for key, value in changes.items()) + "\n"
    (run / "namelist.changes.txt").write_text(report)
    print(report, end="")
    print("20 model steps x shipped time_step=60 seconds = 1200 seconds; final history at 00:20:00")
    print("Physics namelist preserved byte for byte")


def run_check(run):
    out = (run / "rsl.out.0000").read_text(errors="replace")
    successes = [line for line in out.splitlines() if "SUCCESS COMPLETE WRF" in line]
    require(successes, "WRF did not report SUCCESS COMPLETE WRF")
    timing = [line for line in out.splitlines() if "Timing for main:" in line]
    require(len(timing) == 20, f"Expected 20 model steps; observed {len(timing)} Timing for main lines")
    require("2007-09-01_00:20:00" in timing[-1], "Final step was not 00:20:00")
    print("\n".join(successes))
    files = sorted(run.glob("wrfout_*"))
    require(files and all(path.stat().st_size > 0 for path in files), "No nonempty wrfout_* output")
    for path in files:
        print(f"{path} ({path.stat().st_size} bytes)")
    print(timing[-1])


def launch_check(run):
    evidence = []
    for name in ("wrf.log", "rsl.error.0000", "rsl.out.0000"):
        path = run / name
        if not path.is_file():
            continue
        for line in path.read_text(errors="replace").splitlines():
            if ("launch CUDA kernel" in line and re.search(r"file=\S*module_bl_ysu\.(?:F|f90)\b", line)
                    and re.search(r"\bdevice=\d+\b", line)):
                evidence.append(line)
    require(evidence, "FAIL: YSU KERNEL NEVER LAUNCHED ON THE DEVICE (no module_bl_ysu notification)")
    print("\n".join(evidence))
    print(f"PASS YSU device launch notifications: {len(evidence)}")


if __name__ == "__main__":
    actions = {"snapshot": snapshot, "finish": finish, "make-setup": make_setup,
               "directives": directive_check, "setup-run": setup_run,
               "run-check": run_check, "launch-check": launch_check}
    try:
        actions[sys.argv[1]](Path(sys.argv[2]).resolve())
    except Exception as error:
        print(f"FAIL: {error}", file=sys.stderr)
        sys.exit(1)
