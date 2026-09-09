# WSM5/WSM7 host activation pilot — job 5565413

Status: **PASS**. PBS job `5565413.casper-pbs` completed with exit status 0 on
2026-08-13. This is fixture-discovery evidence from the pinned historical binary
`phase0/wrf.exe.lw16`; it does **not** validate either new GPU port.

The job ran four ranks through `gpu_bind_pbs.sh` on four V100-SXM2-32GB GPUs. It
generated one scheme-specific `wrfinput_d01` per case, pinned it before WRF, and
verified that it remained unchanged. The checker examined every numeric output
variable for finite values and the expected physical bounds, as well as the
scheme-specific hydrometeors and surface accumulators.

| Case | Duration | Required activation observed |
|---|---:|---|
| WSM5 warm (`mp_physics=4`) | 360 s | QCLOUD, QRAIN, RAINNC |
| WSM5 cold (`mp_physics=4`) | 120 s | QCLOUD, QRAIN, QICE, QSNOW, RAINNC, SNOWNC |
| WSM7 warm (`mp_physics=24`) | 360 s | QCLOUD, QRAIN, RAINNC |
| WSM7 cold (`mp_physics=24`) | 720 s | QCLOUD, QRAIN, QICE, QSNOW, QGRAUP, QHAIL, RAINNC, SNOWNC, GRAUPELNC, HAILNC |

The WSM7 cold case formed hail naturally from an initially hydrometeor-free
input: `max(QHAIL)=7.285696920e-4` and `max(HAILNC)=1.181691051`. Therefore no
seeded hail-stress fixture is needed for the standard port validation.

Pinned input hashes:

- WSM5 warm: `eb9494fcad398bccfc0c79cffa09ccaa4387e92c88dd70436b2d129cfb84193a`
- WSM5 cold: `65e7ccaf18bd304812cfd6736deffcdd76a31b703feaa72b5ee24dd4d5d8a18f`
- WSM7 warm: `0d931d151c3be4a0f1d84210cdce51e6287cf16a4dd32477e685ebbab5d4de7a`
- WSM7 cold: `31af833f4a917d92bf5a202159c2e671c90f79263112258f9d47f1db6054f7bd`

Evidence root:
`diagnostics/microphysics_1_4_6_24/results_5565413.casper-pbs/`

Key retained hashes:

- final combined job/PBS log: `fe64c3523fd770f7988054c6cdccdc48c58fc10c9675693bbad685854424ff0b`
- `SUMMARY.txt`: `2ff3a0f55f310d70d025e2f08c864f21315fa8fd228f17aca7ddcc3edb713b27`
- `provenance.txt`: `896d7fb601f94b8a3726557a1884b26a461a96b3ad73e30d33b2ebb81a128276`

All four per-case `final_manifest.sha256` files and the top-level manifest were
rechecked successfully after PBS completion.
