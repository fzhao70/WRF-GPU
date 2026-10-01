# Lesson 12 (oversized per-thread arrays) static audit, B10 (6286c4bc)

Method: `cuobjdump -res-usage` on B10 wrf.exe (private TMPDIR; 2121 lines, 1054 kernel functions), joined by name
to rank0 5 km nsys kernel time (phase-19 build, 6471.8 ms total kernel time, 495 distinct kernels).
LW kernel line numbers match B10 exactly (they refer to the preprocessed .f90); other routines matched by routine name.
Spill bytes are not in -res-usage; STACK is the local-memory-per-thread figure.

## Whole binary
Only 10 of 1054 kernels have STACK > 0; 17 have REG >= 250.

| kernel (B10) | REG | STACK B | GPU-time % (5 km trace) |
|---|---|---|---|
| module_sf_noahdrv_lsm_859 (Noah LSM) | 254 | 2872 | 0 (not run, Noah-MP used) |
| noahmpgpudrivermod_noahmpgpurun_1942 | 255 | 1864 | 0 (absent from trace) |
| sfclayrev_187 | 133 | 656 | 0.30 |
| rrtmg_lw_13163 (rlw_ka_col: cldprmc+setcoef) | 255 | 256 | 0.44 |
| rrtmg_lw_13184 (rlw_kc_col: taumol + taut) | 255 | 192 | 2.05 |
| noahmpgpuinitializecolumnconfig_1975 | 102 | 88 | 0 |
| slab_218 | 82 | 64 | 0 |
| rrtmg_sw_11381 | 202 | 32 | ~0 |
| advance_w_1561 | 40 | 32 | ~0.0 |
| ysu_staged_2327 | 118 | 8 | small |

Top time kernels (SW solvers 10.2/9.9/5.8%, YSU 5.6%, SW stochastic clouds 5.5%, pack 2.5%, ...) all have STACK 0.
Noah-MP noahmpwrfmain 543/568 (1.83%): REG 254, STACK 0 (register-bound, not local-memory).
No kernel with STACK >= 1 KB has non-zero GPU time in the trace.

## Findings
- STACK >= 1 KB: only the Noah LSM (2872 B) and noahmpgpurun (1864 B) kernels; neither appears in the 5 km trace (0%).
- LW 13163/13184 (REG 255, 256/192 B): 2.49% of kernel time together. The stack is a few hundred bytes: the
  `routine seq` callees (cldprmc, setcoef, taumol) take ~40 array-section arguments `s_xxx(:,iplon)` (module.F:12769-12803), so the
  stack holds section descriptors/spill, not a fixed-max-level column array. The big LW per-column arrays are already slot-pooled
  (rtrnmc_alloc_pool, rtrnmc_gpt_alloc, cldprmc_alloc_pool). No oversize found.
- sfclayrev (656 B, 0.30%): locals are dimensioned its:ite / its:ite,kts:kte (module_sf_sfclayrev.F:125-142), sized by the tile, not a max.
- No per-thread array dimensioned by a fixed max (100/200 levels) found in the flagged kernels.

## Gate
Flagged kernels with real oversize: none. Upper bound on the flagged-kernel share: 2.79% of kernel time (LW 2.49 + sfclayrev 0.30),
but the arrays are not oversized, so realistic ceiling < 1%. STOP: no track built, no GPU run.
