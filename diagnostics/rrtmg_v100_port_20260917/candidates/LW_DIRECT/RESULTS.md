# LW column port on V100: the SW recipe does not transfer

Date 2026-09-18. Parent commit `6e5f84369` (the committed SW column port).
Working dir `candidates/LW_DIRECT/`. Jobs: builds `5974103`, `5974123`;
timing `5974113` (casper30), `5974136` (casper24); identity `5974114`, `5974137`.

**Headline.** Of the three SW changes, only ONE transfers to LW. The `routine vector` ->
`routine seq` conversion, with the solver mapping LEFT ALONE, is worth **-16.03% on the
radiation call** (2.2866 -> 1.9201 s) and -6.02% wall. The column->lane mapping is a
**regression on top of it**, the batch increase does not rescue it, and the pool transpose
recovers only part of the loss. The shipping `RRTMG_LW_COLMAX = 1024` survives.

## 1. Measured

Two independent jobs, 3 reps each, `em_real` 250x250x60 dx=5 km, 4 compute + 1 quilt rank,
dt=40 s, radt=5, 60 steps = 8 radiation calls, history DISABLED, `gpu_type=v100_8way`,
`place=excl`. "radiation cost/call" is the campaign's own metric, rad_mean - other_mean,
with the first step of each class dropped.

### Stage 1 — casper30, job 5974113

| arm | mapping | COLMAX | radiation cost/call | vs base |
|---|---|---|---|---|
| `lwbase` (committed) | `vector_length(1)` | 1024 | 2.2561 | — |
| **`lwseq`** | `vector_length(1)` | 1024 | **1.8926** | **-16.11%** |
| `lwmap` | `gang vector` | 1024 | 2.1213 | -5.97% |
| `lwmap8192` | `gang vector` | 8192 | 2.1396 | -5.16% |
| `lwmap16384` | `gang vector` | 16384 | 2.3179 | +2.74% |

### Stage 2 — casper24, job 5974136 (adds the 14-pool transpose)

| arm | radiation cost/call | spread | vs base | wall | vs base |
|---|---|---|---|---|---|
| `lwbase` | 2.2866 | 0.0057 | — | 50.842 | — |
| **`lwseq`** | **1.9201** | 0.0029 | **-16.03%** | **47.779** | **-6.02%** |
| `lw14` | 1.9997 | 0.0079 | -12.55% | 48.371 | -4.86% |
| `lw14_8192` | 2.0229 | 0.0029 | -11.53% | 48.608 | -4.40% |
| `lw14_16384` | 2.3098 | 0.0104 | +1.01% | 51.251 | +0.80% |

`lwbase` = 2.2866 s reproduces the committed SW result's 2.286 s, so both campaigns sit on
the same baseline. `lwseq` reproduces across two nodes: -16.11% and -16.03%.
Rep spreads are 0.003-0.010 s against effects of 0.28-0.37 s.

## 2. Why the mapping loses, and what the transpose actually bought

The transpose is NOT worthless: it moved the mapping arm from -5.97% to -12.55%, a real
6.6 pp. But it does not reach `lwseq`, and the reason is which arrays it covers.

| pool group | n | elements/column | share |
|---|---|---|---|
| `s_cldfmc/ciwpmc/clwpmc/cswpmc/taucmc` `(ngptlw,nlayp,nslot)` | 5 | 42,700 | 55.8% |
| `s_fracs/taug/taut` `(nlayp,ngptlw,nslot)` | 3 | 25,620 | 33.5% |
| other `rrtmg_lw_alloc_scratch` | 61 | ~6,300 | 8.2% |
| **`rtrnmc_alloc_pool` (what L39's analogue transposes)** | 14 | **804** | **1.05%** |

**The doc's move-1 step 2 named the wrong arrays.** In SW the transport pools WERE the big
ones (`sp_taucmc(ngptsw,nlay+1,nslot)`). In LW the 89% lives in the outer
`rrtmg_lw_alloc_scratch`, not in `rtrnmc_alloc_pool`. Lane packing therefore still cannot
move a byte for the dominant arrays, exactly as SW section 3.2 predicts.

Footprint share understates the transpose's value because `r_atrans`/`r_atot`/`r_bbugas`
are touched inside the g-point x layer recurrence, so their ACCESS count far exceeds their
1% footprint. Do not use footprint alone to rank a transpose.

## 3. COLMAX: the prior holds, for a different reason than expected

`RRTMG_LW_COLMAX = 1024` stays. 8192 is flat-to-worse and 16384 is a clear regression on
every arm. This re-sweep was justified (the 2026-09-13 sweep was under `vector_length(1)`
on a different case: 400x400x100, niw=200, radt=1, casper29), and it CONFIRMS that result
on this case and under the new mapping.

Also measured: `other step` is flat at 0.3445-0.3518 s across every arm. LW's COLMAX has
**none** of the managed-heap side-effect SW's had, where COLMAX >= 4096 made non-radiation
steps 10% faster. About a third of SW's batch win simply does not exist in LW.

## 4. Correctness

Whole-model, 292 float `wrfout` fields, 40 simulated minutes, history on (jobs 5974114,
5974137). The chain is bit-identical everywhere EXCEPT across the `seq` conversion:

```
lwseq     vs lwmap        BIT-IDENTICAL      lwmap8192 vs lw14_8192    BIT-IDENTICAL
lwmap     vs lwmap8192    BIT-IDENTICAL      lw14      vs lw14_8192    BIT-IDENTICAL
lwmap8192 vs lwmap16384   BIT-IDENTICAL
```

So the mapping, the batch and the transpose are each EXACT. All arithmetic risk sits in
the one change that pays.

`lwbase vs lwseq`: **60 of 292 fields differ.** Largest absolute differences after 40 min:
T/THM 0.0864 K, PH 0.485, PBLH 45.7 m, HFX 0.085, U/V 0.0115 m/s, W 0.00203 m/s. The
`maxrel = 2` entries are near-zero tendency cells flipping sign, not a magnitude error.
This is chaotic divergence seeded by a 1-ULP difference, not a logic error.

**The gate, discharged exactly.** The `lwseq` source is
`md5 32a6226872e7d2e2bac2453496cf0c59`, which is BYTE-IDENTICAL to ORACLE `a009_lw_seq`'s
`cand_lw.original.F`; its reference is `a4c70dd85e4f6596653c30f091d80311`, byte-identical
to `lwbase`. So a009's verdict applies to this arm with no inference:
**DIFFERENT under normal flags, EXACT under `-Mnofma -Kieee` on host and GPU.**
`candidates/LW_MAP/diagnosis/a002/DIAGNOSIS.md` localises it to 11 flux cells at one
float32 ULP, max 3.05e-5 W/m2, from FMA contraction under changed codegen context.

That is the same bar committed RRTMG steps 16 (`a099ba8`) and 17 (`fa63eca`) passed.

## 5. What is adopted

`patches/lw_seq.patch` ONLY — 20 `!$acc routine vector` -> `!$acc routine seq` directives.
The solver loop KEEPS `gang num_gangs(ncol) vector_length(1)`; that is the cc70
independent-thread-scheduling race fix documented at `module_ra_rrtmg_lw.F:12925` and
verified by job 5497902, and it must not be removed.

NOT adopted, retained for the record:
`lw_map_from_seq.patch`, `lw_pool_transpose_14.patch` (+ `apply_lw14.py`, count-asserted
and independently verified), `lw_colmax_{4096,8192,16384}.patch`.

## 6. The one experiment that could still flip the mapping

Transpose the 8 three-dimensional staging pools (89% of per-column footprint) to
column-first. They are passed as `s_x(:,:,iplon)` sections into `cldprmc`/`taumol`/`rtrnmc`,
so this needs the whole-pool explicit-shape interface surgery L39 did for
`reftra_sw`/`vrtqdr_sw` — a materially bigger job than the 14-pool transpose. Unstarted.
Until it is done, "the LW mapping does not pay" is a statement about THIS layout, not about
lane mapping in principle.

---

# Addendum: the staging transpose is measured and the mapping path is CLOSED

Section 6 above proposed transposing the eight 3-D staging pools as the one experiment that
could still flip the LW mapping. It was done incrementally and it FAILS. Jobs: builds
`5974186`, `5974219`; timing `5974189` (casper30), `5974222` (casper24); identity `5974190`,
`5974223`.

## A1. Two increments, measured

Rather than the full 8-pool refactor (which needs `ldsp, islot` threaded through all 16
`taugb` routines), the hot set was transposed in two steps. All three arrays targeted are
the ones rtrnmc reads in its innermost g-point x layer loop.

**Increment 1, `s_taut` only** (22 lines; the single hottest array -- the only 3-D pool read
UNCONDITIONALLY at `rtrnmc:4155`, ~8,400 reads/column). casper30, 3 reps:

| arm | radiation cost/call | vs base |
|---|---|---|
| `lwbase` | 2.2570 | — |
| `lwseq` | 1.8889 | **-16.31%** |
| `lw14` | 1.9659 | -12.90% |
| `lw14_taut` | 1.9265 | -14.64% |

Transposing one array bought **+1.74 pp**. That looked like the full job was justified.

**Increment 2, add `s_cldfmc` + `s_taucmc`** (82 lines across `inatm`, `cldprmc`, `rtrnmc`;
the other two innermost-loop arrays). casper24, 3 reps:

| arm | radiation cost/call | vs base |
|---|---|---|
| `lwbase` | 2.2847 | — |
| `lwseq` | 1.9201 | **-15.96%** |
| `lw14_taut` | 1.9561 | -14.38% |
| `lw14_cloud` | 2.0659 | **-9.58%** |

**A 4.8 pp REGRESSION.** More transposing made it worse.

## A2. Why, and why SW does not transfer

A transpose trades **per-thread spatial locality** for **cross-lane coalescing**.

`cldfmc(igc,lev)` in the original `(ngptlw, nlayp, nslot)` layout has `igc` contiguous, so a
single thread walking the g-point loop streams consecutive addresses. Column-first makes
that stride `nslot*4` bytes and destroys it, while the coalescing it buys is spent inside
low-duty-cycle `if (cldfmc .eq. 1)` cloud branches. `s_taut` won because its access is
unconditional; the cloud arrays lose because theirs are branchy.

SW's transport pools had no comparable per-thread locality to give up, which is why L39 was
its largest single contributor and why the same move loses here. **"Transpose everything to
column-first" is not a portable rule. It is a trade, and its sign depends on whether the
per-thread access is contiguous and unconditional.**

## A3. Verdict

The best mapping variant ever measured, `lw14_taut` at -14.38%/-14.64%, still LOSES to
`lwseq` at -15.96%/-16.31%. Every mapping arm loses. The path is closed by measurement, not
by argument, and the remaining untried piece (`s_fracs`/`s_taug`, needing the 16-routine
`taugb` surgery) would have to overcome a 1.6 pp deficit while the increment before it went
4.8 pp the wrong way.

**`lw_seq` alone, already committed as `3e2b76c2c`, is the LW result: -16.0% (four
independent jobs: -16.11, -16.03, -16.31, -15.96).**

All transposes are exact: `lw14` vs `lw14_taut` and `lw14_taut` vs `lw14_cloud` are both
BIT-IDENTICAL on all 292 float fields. They are correct, just slower.

Retained: `patches/lw_taut_probe.patch`, `patches/lw_cloud_transpose.patch`.
Both carry a `#error` guard on the `WRF_CHEM==1` path, whose clean-sky `rtrnmc` call passes
`s_taug` in the `taut` position and would otherwise become a silent layout mismatch.
