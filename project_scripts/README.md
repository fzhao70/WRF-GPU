# project_scripts — ad-hoc analysis and diagnostic scripts

Named `project_scripts/` and not `tools/` because `tools/` is an upstream WRF directory (it
holds the registry program).

| file | purpose |
| --- | --- |
| `ysu_build_tc_check.py` | YSU build tree-consistency checker |
| `ysu_runtime_diagnose.py` | YSU runtime diagnosis |
| `ysu_runtime_limits.c` | probe for runtime stack/heap limits |

Experiment-specific scripts live under `diagnostics/<experiment>/scripts/`.
