# project_docs — GPU port documentation

Named `project_docs/` and not `docs/` because upstream WRF already ships a `doc/` directory.
Everything here is project-added; nothing upstream was moved.

| folder | holds |
| --- | --- |
| `plans/` | phase and porting plans written before the work (`PHASE_*_PLAN.md`, `PLAN_*.md`, `*_IMPLEMENTATION_PLAN.md`, `GPU_PERFORMANCE_CORRECTNESS_TEST_PLAN.md`) |
| `results/` | measured outcomes (`*_PORT_RESULTS.md`, `PHASE10_TRACK_*_RESULTS.md`, `ysu_build_tc_report.md`) |
| `reviews/` | audits, gates and diagnoses (`UNIVERSAL_PORT_GATE.md`, `GPU_OPTIMIZATION_REVIEW_*.md`, `RRTMG_GPU_DIAGNOSIS.md`, `PROFILING_AND_PIPELINE.md`) |
| here | `PROJECT_LOG.md`, `gpu_implement.md`, `BENCHMARKS.md` |

Per-experiment records live under `diagnostics/<experiment>/RESULTS.md`, not here.
`README.md` and `README.GPU.md` stay at the repository root as entry points.
