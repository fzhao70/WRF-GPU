#!/usr/bin/env python3
"""Same-binary stack sweep, then YSU memcheck if the sweep does not fix WRF."""
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

import ysu_build_tc_check as check


def diagnose(art):
    check.require(bool(os.environ.get("PBS_JOBID")), "GPU diagnostics require PBS")
    binaries = {name: hashlib.sha256((check.ROOT / "main" / name).read_bytes()).hexdigest()
                for name in ("wrf.exe", "ideal.exe")}
    (art / "binary.sha256.json").write_text(json.dumps(binaries, indent=2) + "\n")
    env = dict(os.environ, NVCOMPILER_ACC_NOTIFY="1", PYTHONDONTWRITEBYTECODE="1")
    for name in ("NVCOMPILER_ACC_CUDA_STACKSIZE", "PGI_ACC_CUDA_STACKSIZE",
                 "NVCOMPILER_ACC_CUDA_HEAPSIZE", "PGI_ACC_CUDA_HEAPSIZE"):
        env.pop(name, None)
    # This small diagnostic links the OpenACC runtime normally, including its
    # compiler-generated registration symbols; loading the .so alone cannot.
    probe_exe = art / "runtime_limits"
    subprocess.run(["nvc", "-acc", "-gpu=cuda12.9,cc70", "-o", str(probe_exe),
                    str(check.ROOT / "ysu_runtime_limits.c"), "-ldl"],
                   cwd=art, env=env, check=True)
    results = []
    seed = art / "diagnostic_initialization"
    check.setup_run(seed)
    with (seed / "ideal.log").open("w") as log:
        status = subprocess.call(["./ideal.exe"], cwd=seed, env=env,
                                 stdout=log, stderr=subprocess.STDOUT)
    check.require(status == 0 and (seed / "wrfinput_d01").stat().st_size > 0,
                  f"ideal.exe failed; see {seed / 'ideal.log'}")

    def trial(label, stack=None, sanitize=False, heap=None, debugger=False, all_kernels=False):
        run = art / label
        check.setup_run(run)
        namelist = (run / "namelist.input").read_text()
        for key in ("run_minutes", "end_minute", "history_interval"):
            namelist, count = re.subn(r"(?mi)^(\s*" + key + r"\s*=\s*)[^,\n]+",
                                     r"\g<1>1", namelist)
            check.require(count == 1, f"Missing {key}")
        (run / "namelist.input").write_text(namelist)
        (run / "namelist.changes.txt").write_text(
            "Diagnostic override: one 60-second step; full shipped 201x201x21 grid; physics unchanged.\n")
        (run / "wrfinput_d01").symlink_to(seed / "wrfinput_d01")
        trial_env = env.copy()
        if stack is not None:
            trial_env["NVCOMPILER_ACC_CUDA_STACKSIZE"] = str(stack)
        if heap is not None:
            trial_env["NVCOMPILER_ACC_CUDA_HEAPSIZE"] = str(heap)
        print(f"TRIAL {label}: stack={stack if stack is not None else 'unset'} "
              f"heap={heap if heap is not None else 'unset'} "
              "one step, full domain, unchanged binary", flush=True)
        with (run / "limits.log").open("w") as log:
            probe = subprocess.call([str(probe_exe)],
                                    env=trial_env, stdout=log, stderr=subprocess.STDOUT)
        print(f"Runtime limit probe exit={probe}: {(run / 'limits.log').read_text()}", flush=True)
        check.require(probe == 0, "Runtime limit query failed")
        cmd = ["mpiexec", "-n", "1"]
        if sanitize or debugger:
            # Avoid UCX's CUDA context probing during MPI_Init, which floods
            # memcheck before WRF starts, and MPI's CUDA address probes.
            # WRF's OpenACC GPU kernels are unchanged.
            cmd += ["--mca", "pml", "ob1", "--mca", "btl", "self,tcp",
                    "--mca", "accelerator", "null"]
        if sanitize:
            sanitizer = shutil.which("compute-sanitizer")
            check.require(sanitizer is not None, "compute-sanitizer is unavailable")
            cmd += [sanitizer, "--tool", "memcheck", "--print-limit", "0", "--error-exitcode", "99",
                    "--log-file", str(run / "compute-sanitizer.log")]
            if not all_kernels:
                cmd += ["--kernel-name", "kns=ysu", "--launch-count", "1"]
        if debugger:
            cmd += ["cuda-gdb", "-nx", "-batch", "-ex", "set pagination off",
                    "-ex", "run", "-ex", "bt", "-ex", "x/8i $pc-16", "--args"]
        cmd += ["./wrf.exe"]
        (run / "command.json").write_text(json.dumps(cmd) + "\n")
        with (run / "wrf.log").open("w") as log:
            proc = subprocess.Popen(cmd, cwd=run, env=trial_env,
                                    stdout=log, stderr=subprocess.STDOUT, start_new_session=True)
            try:
                status = proc.wait(timeout=1200 if sanitize else 300)
            except subprocess.TimeoutExpired:
                import signal
                os.killpg(proc.pid, signal.SIGTERM)
                try:
                    proc.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    os.killpg(proc.pid, signal.SIGKILL)
                    proc.wait()
                status = 124
        output = "\n".join((run / name).read_text(errors="replace")
                           for name in ("wrf.log", "rsl.out.0000", "rsl.error.0000")
                           if (run / name).is_file())
        launched = any("launch CUDA kernel" in line and "module_bl_ysu.f90" in line
                       for line in output.splitlines())
        passed = (status == 0 and "SUCCESS COMPLETE WRF" in output and launched
                  and any(path.stat().st_size > 0 for path in run.glob("wrfout_*")))
        record = dict(label=label, stack=stack, heap=heap, status=status,
                      passed=passed, ysu_launched=launched)
        results.append(record)
        (art / "diagnostic_results.json").write_text(json.dumps(results, indent=2) + "\n")
        print(json.dumps(record), flush=True)
        for line in output.splitlines():
            if re.search(r"SUCCESS COMPLETE WRF|Accelerator Fatal|CUDA_ERROR|Failing in Thread|"
                         r"DEVICE FORTRAN AUTO|File:.*ysu|Function: ysu|Line: 454|"
                         r"launch CUDA kernel.*module_bl_ysu", line):
                print(line, flush=True)
        if sanitize and (run / "compute-sanitizer.log").exists():
            print((run / "compute-sanitizer.log").read_text(), flush=True)
        return passed

    if os.environ.get("YSU_DIAGNOSTIC_PHASE") == "forensic":
        trial("memcheck_default_heap", 131072, sanitize=True)
        if not trial("memcheck_heap_256m_stack_128k", 131072, heap=268435456, sanitize=True):
            if trial("memcheck_all_heap_512m_stack_128k", 131072, heap=536870912,
                     sanitize=True, all_kernels=True):
                trial("memcheck_all_heap_256m", heap=268435456,
                      sanitize=True, all_kernels=True)
        trial("cuda_gdb_default_heap", 131072, debugger=True)
    elif os.environ.get("YSU_DIAGNOSTIC_PHASE") == "memcheck":
        trial("memcheck_stack_131072", 131072, sanitize=True)
        trial("memcheck_heap_268435456", heap=268435456, sanitize=True)
    elif os.environ.get("YSU_DIAGNOSTIC_PHASE") == "heap":
        trial("memcheck_stack_131072", 131072, sanitize=True)
        working_heap = None
        for heap in (67108864, 134217728, 268435456, 536870912):
            if trial(f"heap_{heap}", heap=heap):
                working_heap = heap
                break
        if working_heap is not None:
            trial(f"memcheck_heap_{working_heap}", heap=working_heap, sanitize=True)
    else:
        trial("stack_default")
        working = []
        for stack in (16384, 32768, 131072):
            if trial(f"stack_{stack}", stack):
                working.append(stack)
        if working:
            for stack in (1024, 2048, 4096, 8192):
                if trial(f"stack_{stack}", stack):
                    working.append(stack)
                    break
            print(f"Smallest tested working stack: {min(working)} bytes", flush=True)
        else:
            trial("memcheck_stack_131072", 131072, sanitize=True)
    for name, digest in binaries.items():
        check.require(hashlib.sha256((check.ROOT / "main" / name).read_bytes()).hexdigest() == digest,
                      f"{name} changed during the same-binary sweep")
    print("PASS: binaries unchanged throughout diagnostics", flush=True)


if __name__ == "__main__":
    diagnose(Path(sys.argv[1]).resolve())
