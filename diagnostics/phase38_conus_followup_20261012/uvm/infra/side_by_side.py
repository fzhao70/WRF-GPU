#!/usr/bin/env python3
"""Markdown side-by-side of faults_by_line.csv (CONUS vs ocean) per step type. usage: side_by_side.py RUN_DIR N"""
import csv, sys
d, N = sys.argv[1], int(sys.argv[2])
def load(c):
    return {(r['type'], r['key'].replace('build/WRFV4.8.0/', '')): r for r in csv.DictReader(open(f'{d}/{c}/uvm/faults_by_line.csv'))}
co, oc = load('conus'), load('ocean')
for t in ('ordinary', 'radiation', 'long'):
    rows = sorted([k for k in co if k[0] == t], key=lambda k: -float(co[k]['faults_per_step_mean']))[:N]
    print(f'\n### {t} steps\n\n| # | routine / location | CONUS faults/step | CONUS idle ms/step (no-MPI gaps) | ocean faults/step | ocean idle ms/step |\n|---|---|---:|---:|---:|---:|')
    for n, k in enumerate(rows, 1):
        o = oc.get(k)
        f = lambda r, c: f"{float(r[c]):.2f}" if r else '0'
        print(f"| {n} | `{k[1].replace(' | ', ' @ ')}` | {f(co[k],'faults_per_step_mean')} | {f(co[k],'idle_ms_per_step_nompi')} | {f(o,'faults_per_step_mean')} | {f(o,'idle_ms_per_step_nompi')} |")
