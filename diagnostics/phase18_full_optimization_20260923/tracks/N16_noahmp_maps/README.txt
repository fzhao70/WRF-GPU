N16_noahmp_maps = tracks/HEAD_combined/tree (HEAD 88b8122d3)
 + diagnostics/noahmp_a2_state_map_20260914/A2_rejected.patch (phase-12 A2: Noah-MP input-map state fields on the device; NoahmpWRFmainMod/NoahmpDriverMainMod/NoahmpGpuDriverMod)
 + src/NM.patch (phase-17 NM: output map on the device)
 + patches/phase17_candidates/src/A/phys/module_surface_driver.F (phase-17 A: six surface_driver host loops incl. the 3608 accumulation and the Q2 limiter)
Why: N15 (plan 12.7) showed the output fields round-trip NoahmpIO -> WRF -> NoahmpIO; each half alone lost (A2 +1.570%, NM +0.902%). Diff: N16.diff.
