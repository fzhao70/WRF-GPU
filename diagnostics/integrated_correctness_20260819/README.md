# Integrated correctness campaign (prepared, blocked)

This directory is a create-only campaign definition for the **completed,
integrated** GPU port.  It deliberately contains no result that can be
reported as a correctness pass.  Nothing here has been built or submitted.

## Fixed experiment

The CPU reference and final GPU run must use byte-identical runtime assets and
input on a 400 x 400 x 100 grid, four MPI ranks in a 2 x 2 decomposition,
`dt=1 s`, and 600 simulated seconds beginning in daylight.  The fixed physics
are WSM6 (`mp_physics=6`), RRTMG LW/SW (`4/4`, `radt=1 min`), revised MM5
surface layer (`sf_sfclay_physics=1`), unified Noah
(`sf_surface_physics=2`, four soil layers, `isfflx=1`), no PBL or cumulus,
`icloud=1`, `cldovrlp=2`, `rrtmg_irng=0`, `idcor=0`, `use_mp_re=1`, and
`do_radar_ref=1`.

The trusted CPU producer is proposed to be the same frozen final source as the
GPU build, with only OpenACC compilation disabled and `NOAH_HOST_ONLY`
enabled.  It is not an old pre-port executable and it is not an intermediate
fixture.  This definition, the final source overlay, GPU architecture, and the
numerical policy all require explicit acceptance before `freeze_source.sh`
will proceed.

## Fail-closed sequence

1. Review the exact experiment and the proposed numerical policy.  Do not use
   `campaign.env` to authorize a freeze/build; its v1 gate placeholders are
   definition-only.  v2 acceptance must be recorded in a new resolved v2 JSON,
   while the numerical policy must separately become reviewed and hash-pinned.
2. Use only the independently authored and reviewed `freeze_build_v2/` chain.
   It must prove a double stable inventory and reconstruct the controlled
   16-file `physics_mmm` tree before producing immutable snapshot/build
   manifests.
3. Build CPU and GPU in separate create-only workspaces from that one accepted
   v2 snapshot. The old `freeze_source.sh` and `build_cpu_gpu.pbs` are retained
   audit drafts that exit immediately and are marked INVALID/DO_NOT_USE.
   `accepted_overlay.tsv` is likewise an invalid retained draft.
4. `generate_input.pbs` runs that build's host-only `ideal.exe`, deterministically seeds
   all five WSM6 species, and validates a fresh 400 x 400 x 100, four-soil-layer
   integrated input.
5. `run_cpu_reference.pbs` and `run_final_gpu.pbs` stage the exact same
   manifest and input.  The GPU job additionally requires four unique assigned
   GPU tokens and `NOAH_PATH=DEVICE` on every rank.
6. `compare_correctness.pbs` validates both runs and compares every output
   variable under an accepted, hash-pinned policy.  It is the only script that
   may create `CORRECTNESS_PASS.json`.

Every output path is required not to exist.  Scripts use exclusive creation or
new job-specific directories and never delete, rename, or edit the live tree.
PBS variables are not implicit: an admitted submission must use explicit
`qsub -v NAME=value,...` pins for every `REQUIRED_*` variable named by the job
script, and the exact submitted script hash must be among those pins.

## Current blockers

- No accepted final integrated executable or frozen final-source snapshot
  exists.  `main/wrf.exe` is a `NOAHMP_PROFILE` diagnostic binary and is
  explicitly inadmissible.
- Existing 400-grid inputs do not contain the requested integrated physics;
  they are explicitly inadmissible.
- No corresponding CPU reference exists.
- `numerical_policy.proposed.json` is proposed, not accepted.
- The precise final-source overlay and target GPU architecture are unresolved.

Consequently the campaign status is **PREPARED / NO-GO**.
