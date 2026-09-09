# WSM6 `physics_mmm` provenance boundary

The parent WRF repository records `phys/physics_mmm` as gitlink mode `160000`
at commit `550b5b494758ad2756394e93cb08b5709b8feb83`.  The working directory does
not contain an inner `.git`, and the parent object database does not contain
that commit.  Consequently, this harness can prove exact source-copy identity,
but it cannot turn this worktree into a complete nested-repository checkout.

An independent retained clone of the upstream repository at exact commit
`550b…` contains 16 top-level files. `MMM_UPSTREAM_550B_TREE.tsv` compares that
entire tree to the live directory: 14 files are byte-identical and exactly two
are intentionally modified GPU ports, `mp_wsm6.F90` and `sf_sfclayrev.F90`.
Thus a future vendor operation must not copy the pristine upstream tree over
the live directory.

The durable input set keeps these distinct provenance layers:

- `mp_wsm6.upstream_550b.F90` is the pristine source previously captured from
  upstream commit `550b…` (SHA-256 `83012eed…`).
- `mp_wsm6.base.F90` is the existing pre-fix GPU core (SHA-256 `1c32aece…`).
- the candidate wrapper/core/effectRad triplet is pinned separately
  (`619d2002…`, `31caf5e5…`, `118befbd…`).
- the parent `.gitmodules`, phase-7 patch, and phase-7 plan are retained beside
  the sources.
- `sf_sfclayrev.live.F90` is the hidden inner surface-layer GPU port
  (`1fdbdef2…`), paired with tracked parent wrapper
  `module_sf_sfclayrev.live.F` (`f781f1c0…`) and exact reversible patch
  `sfclayrev_gpu_physics_mmm.patch` (`7717e98e…`).

Both hidden inner patches reverse-dry-run cleanly against the current live
files: WSM6 patch `5f8171b2…` and sfclayrev patch `7717e98e…`. The sfclayrev
parent wrapper is tracked in parent commit `4226966`; its retained copy binds
the wrapper/inner coupling. A future full vendoring commit must include only
the 16 upstream source/license/readme names plus the two intentional inner
ports and their coupled parent wrappers; generated `.o`, `.tmp`, `.mod`, and
`.pre-gpu` artifacts are explicitly outside the provenance set.

The private builder requires the parent gitlink value, parent repository state,
and every frozen checksum. It publishes those sources again inside its
never-reused job result before creating or cleaning a temporary tree. All arm
builds consume only that job-local durable copy.

This is an isolated integration proof. A future repository integration still
needs an explicit fork/vendor/submodule-provenance decision for `physics_mmm`;
the builder must not be cited as repairing that repository-level issue.
