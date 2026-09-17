# jobs — PBS batch scripts and their output

| folder | holds |
| --- | --- |
| here | submittable `.pbs` scripts (`phase12_*.pbs`, `ysu_build_tc.pbs`) |
| `logs/` | `.pbs.log` and monitor/submission logs |
| `pbs_output/` | 109 archived `*.o<jobid>` files from 2026-08/09 runs |
| `ids/` | `*.id` files holding submitted job identifiers |

Everything under `logs/`, `pbs_output/` and `ids/` is git-ignored by existing patterns.
Newer experiments keep their own scripts under `diagnostics/<experiment>/scripts/`.
