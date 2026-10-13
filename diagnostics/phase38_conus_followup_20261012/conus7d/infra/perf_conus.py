#!/usr/bin/env python3
"""CONUS 6 km 7-day CPU vs GPU timing with case_comparision/compare_performance.py parse/summarize.
Window 2030-08-01_00 -> 2030-08-08_00. CPU = CPU_WRF/ecearth3_2030_6km_30d (4 nodes); GPU runs given as job ids
(2 nodes each). Per node = speedup x 4/2.
usage: perf_conus.py JOB [JOB ...]"""
import sys
from datetime import datetime
sys.path.insert(0, "/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/case_comparision")
import compare_performance as cp
cp.START = datetime(2030, 8, 1)
END = datetime(2030, 8, 8)
CPU = "/glade/derecho/scratch/fzhao/WRF-GPU/CPU_WRF/ecearth3_2030_6km_30d/rsl.out.0000"
GPU = "/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_ecearth3_2030_6km_30d_derecho_8a100/runs/%s/rsl.out.0000"
c = cp.summarize(cp.parse(CPU), END)
print("| run | steps | mean step s | main-loop s | total s | speedup | per node |")
print("|---|---:|---:|---:|---:|---:|---:|")
print("| CPU 4 nodes | %d | %.4f | %.1f | %.1f | 1 | - |" % (c["steps"], c["mean_step_s"], c["main_s"], c["total_s"]))
for j in sys.argv[1:]:
    e = cp.parse(GPU % j)
    last = max(x[0] for x in e if x[1] == "main")
    g = cp.summarize(e, END)
    sp = c["total_s"] / g["total_s"]
    print("| GPU %s (reached %s) | %d | %.4f | %.1f | %.1f | %.2f | %.2f |" % (
        j, last.strftime("%m-%d_%H:%M"), g["steps"], g["mean_step_s"], g["main_s"], g["total_s"], sp, sp * 4 / 2))
