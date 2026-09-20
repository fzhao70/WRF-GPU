# Static CUDA resource inspection (A0/A1/A2)

`SEED` is the published A0 object tree (`build/SEED/WRFV4.8.0/phys`); A1 and A2
are their corresponding trees. The raw files are direct output of CUDA 12.9
`cuobjdump --dump-resource-usage` and are static compile metadata, not runtime
occupancy or speed measurements.

The solver rows in `solver_resources.csv` exclude `__red` preparation variants.
The main SW solver is `rrtmg_sw_rad_rrtmg_sw_10727_gpu` in A0/A1 and the
renumbered `..._10725_gpu` in A2. Both use 255 registers, zero stack/local
memory, and no shared memory. The main LW solver is
`rrtmg_lw_rad_rrtmg_lw_12690_gpu` in all three arms: 255 registers, 136 bytes
shared, zero stack/local memory. Thus these static resources show no resource
change between the published arms for the main SW/LW solvers; runtime occupancy,
issue stalls, and traffic still require Nsight Compute on the A100.

Source transformation references (isolated build sources):

- A1 changes `RRTMG_SW_COLMAX` from 512 to 8192 at
  `build/A1/WRFV4.8.0/phys/module_ra_rrtmg_sw.F:12074`. The staging row calculation
  remains at lines 12375, so this changes batching capacity rather than solver
  arithmetic.
- A2 retains `COLMAX=8192` at
  `build/A2/WRFV4.8.0/phys/module_ra_rrtmg_sw.F:12073` and changes the SW column
  launch from `vector_length(1)` to vector lanes with per-column private state at
  lines 10971–10978. This explains the SW symbol renumbering; it does not imply
  a runtime result.
- A0 corresponds to the SEED source at
  `build/SEED/WRFV4.8.0/phys/module_ra_rrtmg_sw.F:12074` (`COLMAX=512`) and
  the sequential SW launch around lines 10968–10976.
