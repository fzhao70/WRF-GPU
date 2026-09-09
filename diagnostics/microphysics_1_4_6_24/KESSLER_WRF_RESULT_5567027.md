# Kessler full-WRF correction, acceptance, and performance result

Status: **PASS for the controlled candidate**.  This result closes the
calibration -> fail-closed bounds freeze -> fresh acceptance -> separated
performance chain for candidate source SHA-256
`cb4a7543fc0a0c1ec38d21d754f100c1f8e90d72f3a190e818bfabaa4f5e1dca`.
It uses the controlled binaries from build job `5565778.casper-pbs` and the
accepted direct proof from job `5565742.casper-pbs`.

The candidate has deliberately **not** been copied into the live source tree.
At report time, `phys/module_mp_kessler.F` remains the baseline source with
SHA-256
`dc0cd498352394a41773d520e4b257c9bc5f92c7ff670e57122c0ae6cfefe067`.

## Supersession and fixture diagnosis

Calibration job `5566126` is retained as a valid failed gate, not reused as
evidence.  Its natural warm fixture never reached split sedimentation, so
baseline and fixed `RAINNCV` were exactly equal.  That was a fixture failure,
not a source failure.

The replacement chain keeps that natural warm case as the real five-minute
physics and host/GPU gate.  It adds a separate, explicitly artificial
three-second source-isolation case only to activate the correction.  The
stress input transfers float32 `QVAPOR` to `QRAIN` in 25 bottom-level cells,
changes no other input variable, conserves domain `QVAPOR+QRAIN` bit-for-bit,
and is labelled not a forecast or equilibrium fixture.  Its input SHA-256 is
`232e5e916bbb9819361c8cb7e7a4bc929396d54a7a53c745ad288df1d118d2b0`.
The independently recomputed Courant range is `1.12850821` to `1.12888825`,
so all 25 target columns have predicted `nfall=2`, with minimum margin
`0.37850821` above the split threshold.

## Calibration and correction scope

Calibration job `5567027.casper-pbs` closed with scheduler state `F`, exit
status `0`, and walltime `00:24:23`.  Its frozen submitted-script SHA-256 is
`e10c44f0ff85bb55497993741c65c449e8566606198775acb884a545836b16f4`.
The retained result hashes are:

- manifest: `9c909814c85ac04db47ea6d19014c5328b16bc63aa764af4fc0749cd665c1bb9`;
- retained checksum table: `51f58616ebe27767d8ec52036b384175a0d197acb152e7fe8728096607f3dadc`;
- final job log: `b6b874e23472b7f890e5ae47653701c38d4810cafa8e6743eadfc4aaaede1106`;
- PBS output: `c8b0b628833a63ad906098262d56dd3a916479c39c31c9675a416cd9540cbfca`.

All `348/348` retained checksums replayed, all 15 activity reports passed, and
all 14 comparison summaries passed.  The important relationships are:

- natural warm baseline-GPU/fixed-GPU: all 324 field records and all
  29,350,038 numeric values exact, plus literal NetCDF file identity
  (`6b54e579...`);
- correction stress baseline-GPU/fixed-GPU: exactly 25 values changed, all in
  final-record `RAINNCV`; every change was a strict fixed-over-baseline
  increase, from `0.059006208553910255` to `0.0590192973613739`;
- every other stress variable and record, including `RAINNC`, was bit-exact;
- strict four-rank host and GPU repeats were literal/all-variable exact;
- the dry strict host/GPU case was literal/all-variable exact;
- the narrow cross-rank comparator allowed only the three prescribed task
  geometry attributes.  Both host and GPU were exact between 1 and 4 ranks;
  their 1-versus-2-rank numerical context was captured, not treated as an
  H/G acceptance tolerance.

The complete wet H/G drift was measured rather than hidden.  Each row below
covers 324 field records and 29,350,038 numeric values; maxima are the actual
observations subsequently frozen with no added margin.

| Stratum | Changed field records | Changed values | Max abs | Max symmetric rel | Max ULP |
|---|---:|---:|---:|---:|---:|
| normal H/G, 4 ranks | 22 | 8,116,688 | 0.328125 | 2.0 | 1,959,302,469 |
| strict H/G, 1 rank | 22 | 8,098,355 | 0.328125 | 2.0 | 1,951,454,843 |
| strict H/G, 2 ranks | 22 | 8,095,916 | 0.3125 | 2.0 | 1,952,253,426 |
| strict H/G, 4 ranks | 22 | 8,098,355 | 0.328125 | 2.0 | 1,951,454,843 |

Large relative/ULP maxima come from sign crossings near zero and are reported
honestly; they are not silently tolerated.  Fresh acceptance had to reproduce
or improve every per-field/per-record changed-count, absolute, relative, and
ULP maximum.

## Independent bounds freeze and fresh acceptance

The fail-closed freezer SHA-256 is
`dab83381350e095bcf2055d1aa5fae4ad7ca816669760d27b6b70f1739dbb2a4`.
It was first run into a unique audit directory and then independently rerun
into the official directory.  All 41 non-checksum files were byte-identical
between the two productions.  The official `41/41` checksum bundle replayed:

- policy SHA-256:
  `fb0776a994918fcb1766924e42dd54b20420be719daa2928e694d44f92cfebd9`;
- policy checksum-table SHA-256:
  `7146ecd471eda6604113e9d0c19fe5c5cc513734c8b2f763837eeeaaec2efae0`;
- policy: `exact_observed_maxima_no_margin`, format
  `kessler-wrf-bounds-v2`.

Before execution, the comprehensive synthetic helper/freezer replay passed
41/41 outcomes: 17 positive and 24 required fail-closed negatives, with
259/259 retained checksums.  Separate suites passed the correction oracle at
1 positive/8 negative, stress activation at 1 positive/2 negative, and the
narrow context comparator at 2 positive/7 negative.

Fresh acceptance job `5567451.casper-pbs` closed `F/exit 0` in `00:24:19`.
Its submitted script SHA-256 is
`7e95415e99becf48cc2747e26a2089949f30b7ea9d91b79934cf7e78fef23d19`.
It independently regenerated all inputs and reran all 15 executions.  All 15
activity reports and all 14 comparisons passed, including the same 25-value
one-sided stress correction and every frozen H/G ceiling.  Its retained
hashes are:

- manifest: `7a5ecf40b29eb1b92766ef14ba39cb0d97fa3c6abf0c9fded44e4fbf415b2122`;
- retained checksum table: `089cb34664b487d2f69c60c84b5452fdf005031fd298d4d9a1511322b0e6722d`;
- final job log: `b01968eeb27c3d6b922b88648b32eeb7a28cecdcfe7198c288d669063812e403`;
- PBS output: `364f80d847d689e8389206fd08259f0d71f7903a0533bc2339a3375153b980d6`.

All `345/345` retained acceptance checksums independently replayed.

## Separated performance measurements

Performance job `5567563.casper-pbs` closed `F/exit 0` in `00:18:26` on the
same four V100s.  Its submitted script SHA-256 is
`446292999c0a1e1d03ad22b6670c33ea2a49fa5bbbfbd861b4a4a9adc030a4fa`.
It retained 4,800 raw whole-step calls from 16 executions.  After discarding
three warm-up calls per execution, each arm contributed 1,188 scored calls
and four independent run medians per estimand (4,752 scored calls total).

| Estimand | Reference median | Candidate median | Candidate/reference | Time change | Reference/candidate |
|---|---:|---:|---:|---:|---:|
| correction only: baseline GPU B -> fixed GPU G | 0.127690 s | 0.127475 s | 0.998316 | -0.168% | 1.001687x |
| existing port: fixed host H -> fixed GPU G | 0.204465 s | 0.128125 s | 0.626635 | -37.336% | 1.595824x |

The correction point estimate is slightly faster, not an observed overhead.
It is much smaller than the baseline run-median range (`0.00374 s`), and one
baseline run was visibly slower, so this is correctly interpreted as **no
measurable whole-step correction cost at this resolution**, not as a claimed
speedup.  Its two block effects were `-0.0196%` and `-1.5968%`.

The port result is robust across both interleaved blocks: GPU time was lower
by `37.1609%` and `37.3927%`, respectively.  This supports the aggregate
`1.595824x` host-to-GPU speedup.

All 16 same-arm histories were literal exact.  Every B and G history was also
the same literal file (`6b54e579...`), and the representative H/G output stayed
within the frozen normal four-rank policy.

Separate `NV_ACC_TIME` profiles each contained exactly four rank sections,
two Kessler regions per rank, 300 launches per region, and 2,400 launches per
arm.  Reported device totals were `1,071,983 us` for B and `1,073,948 us` for
G, a single-profile G-minus-B difference of `1,965 us` (`+0.1833%`).  This
small profile difference is consistent with a near-zero correction cost, but
it is not substituted for the interleaved whole-step estimand.

The retained performance hashes are:

- manifest: `ef781955b6f0c0c11534409139e03128bcf2aeabdc23cfe7a6e8ee4799dc5eb6`;
- retained checksum table: `9deea29151bd8f67b80496a2236eeec1de8f9b3eda1ae070730d4f9883eb0141`;
- final job log: `9b2513188515f6a198c8f3b979b81d19e386974cd08bcc2dc9f2187219b6c625`;
- PBS output: `03a59b50c8df81dbabc53fd507d82d4a425b6132f8de077e8ff0ca4e02bd7c77`.

All `330/330` retained performance checksums replayed.  The inventory and
checksum target set are a 330-entry bijection, and no crash, fatal, NaN, GPU
launch, or memory failure signature was found.

## Operational status

Calibration, bounds creation, acceptance, and performance used only new,
never-reused result directories and contain no cleanup/deletion operation.
No live source was changed.  The scientific and performance evidence is now
complete for the controlled candidate; installing that candidate into the
live source remains a separate, explicit landing step.
