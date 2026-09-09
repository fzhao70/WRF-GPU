# WSM5 corrected consumer capacity

Calibration and fresh acceptance each execute 44 WRF runs on one four-V100
Casper node. Both warm and cold fixtures are short-lead (360 s and 120 s),
with one initial RRTMG LW4/SW4 call per run (`radt=1000`). The prior WSM5
matrix and the four added same-build strict source-attribution runs fit well
inside the eight-hour PBS ceiling; the expected practical range is about
2--4 hours per stage.

Each run retains two history records with explicit `RE_CLOUD`, `RE_ICE`, and
`RE_SNOW`, so a conservative 220 MiB per output gives a 9.5 GiB upper bound
for 44 outputs, plus comparison/activity reports. Allow 12 GiB durable space
per calibration or acceptance result.

The separated performance phase executes eight production-normal cold runs
(H/G/G/H repeated twice), plus focused host and accelerator profiles. Strict
arithmetic is retained in correctness calibration/acceptance and is not timed
as a production estimand. Its 3.5-hour PBS ceiling and 5 GiB durable-space
allowance are conservative.

These estimates must be rechecked against the completed calibration timings
before fresh acceptance and performance are submitted; coverage must not be
reduced to meet a walltime estimate.
