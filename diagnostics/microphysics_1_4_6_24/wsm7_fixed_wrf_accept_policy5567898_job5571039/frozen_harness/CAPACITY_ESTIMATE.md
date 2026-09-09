# Corrected WSM7 validation capacity estimate

The calibration and fresh acceptance jobs each execute 40 WRF runs on one
Casper node with four V100 GPUs: 20 normal and 20 strict executions spanning
warm/cold ranks 1/2/4, four-rank repeats, and forced strict layouts.  The PBS
ceiling is eight hours.  Based on the previous WSM7 matrix, retained history,
rank logs, notification data, comparisons, and fixtures should remain below
roughly 90 GiB per job.

The performance job executes eight timed 720-step cold/hail runs plus two
profile runs on the same four-GPU node.  It uses a 3.5-hour PBS ceiling and is
expected to retain below roughly 30 GiB.  These are planning bounds, not
correctness or performance acceptance criteria.
