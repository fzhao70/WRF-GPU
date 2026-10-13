"""Phase 36 FDDA-on comparisons (run with the npl python, -I).

  fdda_compare.py tend  GPU_DIR CPU_DIR          first-call nudging tendencies, GPU vs CPU, every frame of the s3 runs
  fdda_compare.py signal GPU_ON GPU_OFF CPU_ON CPU_OFF   6 h nudging signal (on - off), GPU vs CPU, hourly

Each DIR holds wrfout_d01_2030-08-01_00_00_00 (all frames in one file).
"""
import sys
import numpy as np
from netCDF4 import Dataset

FILE = "wrfout_d01_2030-08-01_00_00_00"


def read(d, v, t):
    with Dataset(f"{d}/{FILE}") as nc:
        return np.asarray(nc.variables[v][t], dtype=np.float64)


def ntimes(d):
    with Dataset(f"{d}/{FILE}") as nc:
        return [b"".join(x).decode() for x in nc.variables["Times"][:]]


def rms(x):
    return float(np.sqrt(np.mean(x * x)))


def tend(g, c):
    tg, tc = ntimes(g), ntimes(c)
    assert tg == tc, (tg, tc)
    print(f"times: {tg}")
    for t in range(1, len(tg)):
        print(f"--- frame {t} ({tg[t]})")
        for v in ("RUNDGDTEN", "RVNDGDTEN", "RTHNDGDTEN", "RQVNDGDTEN", "U", "V", "T", "QVAPOR", "PBLH"):
            a, b = read(g, v, t), read(c, v, t)
            d = a - b
            i = np.unravel_index(np.argmax(np.abs(d)), d.shape)
            nz = int(np.count_nonzero(d))
            print(f"{v:11s} rms(cpu) {rms(b):.4e}  max|cpu| {np.abs(b).max():.4e}  rms(gpu-cpu) {rms(d):.4e}  "
                  f"rel {rms(d) / max(rms(b), 1e-300):.3e}  max|gpu-cpu| {np.abs(d).max():.4e} at {tuple(int(x) for x in i)}  "
                  f"differing {nz}/{d.size}")


def signal(gon, goff, con, coff):
    tt = ntimes(gon)
    for d in (goff, con, coff):
        assert ntimes(d) == tt
    print("hour var  rms(sig_gpu) rms(sig_cpu) rms(sig_gpu-sig_cpu) corr  | rms(gpu_on-cpu_on) rms(gpu_off-cpu_off)")
    for t in range(1, len(tt)):
        for v in ("U", "V", "T", "QVAPOR"):
            a1, a0, b1, b0 = (read(x, v, t) for x in (gon, goff, con, coff))
            sg, sc = a1 - a0, b1 - b0
            r = float(np.corrcoef(sg.ravel(), sc.ravel())[0, 1])
            print(f"{tt[t][11:13]}   {v:3s} {rms(sg):.4e}   {rms(sc):.4e}   {rms(sg - sc):.4e}          {r:.5f} | "
                  f"{rms(a1 - b1):.4e}         {rms(a0 - b0):.4e}")


if __name__ == "__main__":
    {"tend": tend, "signal": signal}[sys.argv[1]](*sys.argv[2:])
