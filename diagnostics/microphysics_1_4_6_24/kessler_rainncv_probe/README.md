# Kessler `RAINNCV` contract probe

`RAINNCV` is registered and documented as the non-convective precipitation for
one complete WRF timestep.  Kessler time-splits sedimentation when the fall
Courant number is large.  The current routine adds every split's precipitation
to `RAINNC` but overwrites `RAINNCV`, leaving only the final split.

The driver deliberately forces multiple sedimentation splits, then checks the
scheme-local invariant

```
RAINNCV == RAINNC_after - RAINNC_before
```

for six different columns.  `run_host_probe.sh` is a negative reproduction: it
passes only when the frozen pre-fix source violates the invariant.  After the
fix, a separate positive runner must invert that expectation and require exact
zero residual for both host and GPU builds.

The second driver supplies a legal non-unit `kts=3` lower bound and compiles
with bounds checking.  The current routine nevertheless indexes its private
vertical arrays at literal level 1.  This does not affect the standard EM
configuration (`kts=1`), but it violates the routine's declared bounds contract;
the negative runner records that failure separately from the production-path
`RAINNCV` defect.
