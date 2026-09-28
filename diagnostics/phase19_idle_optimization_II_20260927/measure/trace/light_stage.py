#!/usr/bin/env python3
"""Run the unchanged phase-18 stager with this authorized workspace as HERE."""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
AUTHORIZED = Path(__file__).resolve().parent
# AUTHORIZED is diagnostics/phase19/measure/trace; diagnostics is parents[2].
PHASE18 = AUTHORIZED.parents[2] / 'phase18_full_optimization_20260923' / 'measure' / 'nsys'
sys.path.insert(0, str(PHASE18))
import stage_run  # noqa: E402 -- read-only import, with bytecode writes disabled

if __name__ == '__main__':
    stage_run.HERE = AUTHORIZED
    stage_run.main()
