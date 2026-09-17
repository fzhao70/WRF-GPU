# RRTMG ztdn pooling experiment

The candidate changes storage ownership for the shortwave vertical quadrature. It passes the host, GPU, and whole-model bit comparisons. On four V100s, median radiation-timestep time fell 12.0%, the warmed timestep window fell 6.2%, and the complete 40-step launch fell 5.7%.

`ztdn` is the temporary downward-transmission profile used by `vrtqdr_sw`. The solver initializes its top value to one and propagates transmission downward; it then uses that profile to construct up/down fluxes. It is scratch, not a persistent model state variable.

## Scope and implementation

- Reference commit: `0f8242fccb2fc5027041496b797b3dfc0ff9ca26`.
- Exact post-YSU executable SHA-256: `9d65e0b40d9028e5a3525c11f9d2803ac983d66b0d8d6b15e6f6cb9254cdb250`.
- Source: [candidate/module_ra_rrtmg_sw.F](candidate/module_ra_rrtmg_sw.F). Reviewable patch: [module_ra_rrtmg_sw.F.patch](candidate/module_ra_rrtmg_sw.F.patch).
- One persistent `sp_ztdn(nlayers+1,nslot)` array follows the existing SW pool lifecycle. Each column gets `sp_ztdn(:,islot)` and reuses it sequentially for all 112 spectral points and both clear/total-sky quadratures.
- Storage scales as `4*(nlayers+1)*nslot` bytes in this real4 binary; there is no spectral dimension.
- The final dummy argument is `real(kind=rb), contiguous, intent(inout) :: ztdn(:)`. Every executable quadrature statement is unchanged. The `.f90` is regenerated through WRF preprocessing.
- All work is isolated here. The live physics source and concurrent A100 experiments are untouched.

## Exact linked executable audit

| Executable | SW device malloc sites | SW device free sites | SW main registers | SW frame bytes |
|---|---:|---:|---:|---:|
| B | 2 | 2 | 255 | 848 |
| C | 0 | 0 | 255 | 888 |

The audit traverses final linked sm70 cubin CALL relocations and checks unresolved calls. The original post-YSU executable has the same two SW malloc/free sites; the inspected LW and YSU paths have none. These are static sites, not a measured dynamic allocation count. Pooling leaves the one-thread-per-column launch unchanged.

## Radiation attribution

Case: 250×250×60 ocean domain, four V100s, four compute ranks plus a quilt rank, dt=40 s, radt=5 min. WRF rounds STEPRA to 8. Each trace covers 40 timesteps: startup radiation at step 1 and warmed calls at 9, 17, 25, 33. The tables below average the 16 warmed rank/call observations; durations are per rank, not summed across four GPUs.

The exact executable and the separately labelled NVTX probe were traced on a shared host with four assigned GPUs. The probe only adds host range markers and matches all 301 output variables and both records bit for bit. These traces provide attribution, not the unprofiled speed estimate.

| Phase | Exact executable GPU kernel time (s/call/rank) | NVTX probe host range time (s/call/rank) |
|---|---:|---:|
| LW/solver | 1.1096 | 1.2407 |
| SW/solver | 3.6466 | 3.8474 |
| LW/McICA | 0.0228 | 0.1172 |
| SW/McICA | 0.0158 | 0.1018 |
| LW/preparation postprocessing | 0.0262 | 0.0662 |
| SW/preparation postprocessing | 0.0231 | 0.0664 |
| Common driver preparation | — | 0.0811 |

Total radiation host range: **5.5208 s**. GPU copy busy time: **0.0709 s**. Host synchronization API time: **5.0117 s**, of which **4.9362 s** overlaps traced GPU work. Do not add synchronization time to kernel time. Transfers can also overlap kernels.

Range boundary: entry to `pre_radiation_driver` through return from `radiation_driver`, including restoration and flux accumulation. Generic `phy_prep`, shared by other physics schemes every timestep, is outside the radiation-specific range.

SW solver work dominates this case. McICA kernel work is small; the full McICA host ranges also include RNG preparation, transfers, and launch/wait overhead. Detailed per-rank/per-call times, all kernel names, launch geometry, API durations, and transfer kinds are retained in [profile_exact_shared.json](provenance/profile_exact_shared.json) and [profile_probe_shared.json](provenance/profile_probe_shared.json).

Candidate trace (attribution only):

| Solver | Baseline GPU s | Pooled GPU s |
|---|---:|---:|
| LW/solver | 1.1096 | 1.1412 |
| SW/solver | 3.6466 | 3.0415 |

The candidate trace is a separate run; its times are not substituted for interleaved unprofiled timing.

## Correctness and controlled build

- Normal and no-FMA host/device oracles: 288 cases, 23,646,480 output elements per control run. Layers: 1, 2, 60, 72, 251, 297; columns: 1, 7, 64, 500; three optical regimes; four successive uses. Both GPU controls prove 82,368 device calls. All outputs and scratch guards match.
- Three distinct deliberate errors are caught in every placement/codegen: changed top transmission, skipped last propagation layer, and substituted input.
- Controlled B/C links use the same link command and frozen archive. Only `module_ra_rrtmg_sw.o` changes. The baseline relink has a different executable hash from production; the explicit E/B model bridge verifies its fields exactly.
- Daytime: all 301 variables, two records, exact E/B and B/C. Radiation off: all 269 variables, two records, exact. Synthetic night: all 301 variables exact, SWDOWN zero. 1×2 decomposition: all 301 variables exact.
- Daytime SWDOWN and GLW are nonzero and spatially varying. Raw field bits, including integer/character variables and signed zero, are compared. Auxiliary output streams are disabled; the only output stream contains records at 0 and 20 minutes. The integration continues to 26 min 40 s.
- The initial explicit-shape scratch argument failed the normal host oracle by one ULP and was rejected. The retained candidate uses the contiguous assumed-shape interface and passes both compiler modes. No tolerance was introduced.
- Independent [audit.py](scripts/audit.py) re-derives archive membership, field comparisons, hashes, oracle outcomes, and timing summaries; a corrupted binary identity must be rejected.
- Independent audit: 29673 passed checks; performance status COMPLETE.

## Unprofiled performance

Job `5956945.casper-pbs` on `casper08`; private node verified before and after every run. Order: `B C C B B C C B`. First three timesteps are excluded; radiation steps are 9, 17, 25, 33. Ordinary-step medians exclude the history-output step 30. All timed output fields match the validated arm.

| Metric | Baseline median [min, max] s | Pooled median [min, max] s | Change | Effect / repeat span |
|---|---:|---:|---:|---:|
| radiation_median_s | 5.85230 [5.84366, 5.90926] | 5.14874 [5.13149, 5.15465] | -12.02% | 10.72× (faster) |
| ordinary_median_s | 0.57665 [0.57546, 0.57691] | 0.57600 [0.57456, 0.57712] | -0.11% | 0.25× (below repeat floor) |
| radiation_excess_s | 5.27624 [5.26703, 5.33236] | 4.57275 [4.55693, 4.57753] | -13.33% | 10.77× (faster) |
| steady_window_mean_s | 1.15202 [1.14949, 1.15742] | 1.08011 [1.07732, 1.08151] | -6.24% | 9.07× (faster) |
| steady_window_sum_s | 42.62473 [42.53106, 42.82452] | 39.96405 [39.86067, 40.01599] | -6.24% | 9.07× (faster) |
| launch_s | 59.85163 [59.66723, 60.02733] | 56.44391 [56.35243, 56.48557] | -5.69% | 9.46× (faster) |

Each arm has four independent runs. Repeat span is the larger within-arm max-minus-min span. The steady window is steps 4–40, including its four radiation calls and output activity. Full launch time includes initialization, MPI, I/O, and quilting completion.

The first private-job attempt (`5956861`) stopped before any model run because the scheduler query included all nodes. The replacement uses `pbsnodes -F json -v HOST` and checks the returned node name and distinct job IDs. The stopped attempt contributes no timing data.

## Reproduction and artifacts

- `scripts/environment.sh`: pinned compiler/MPI/NetCDF environment and noise controls.
- `provenance/reference.json`: immutable reference hashes; `provenance/*_location.json`: exact build/run locations.
- `scripts/build.pbs`, `model.pbs`, `profile_probe.pbs`, `profile_candidate.pbs`, `performance.pbs`: batch entry points.
- `scripts/analyze_trace.py`: direct Nsight SQLite analysis; `scripts/audit.py`: independent acceptance checks.
- [results.json](results.json): machine-readable summary. Raw binaries, logs, traces, NetCDF outputs, and rejected-build evidence remain in this subfolder.
