# A3 versus A2 static RRTMG resources

A3 was inspected from `build/A3/WRFV4.8.0/phys` with CUDA 12.9
`cuobjdump --dump-resource-usage`; A2 is the matching prior dump. The complete
non-`__red` RRTMG function comparison is in `A2_A3_rrtmg_compare.csv`.

The main SW symbol changes from
`rrtmg_sw_rad_rrtmg_sw_10725_gpu` (A2) to
`rrtmg_sw_rad_rrtmg_sw_10741_gpu` (A3), reflecting the L39 transpose. Both use
255 registers, zero stack, zero local, and zero shared bytes. A3’s constant
footprint is 888 bytes versus A2’s 880 bytes, with constant[2] 32 versus 40.

The main LW symbol remains `rrtmg_lw_rad_rrtmg_lw_12690_gpu`: 255 registers,
136 bytes shared, zero stack, and zero local bytes in both arms. All other
RRTMG device routines present in the two radiation objects also report zero
stack and zero local allocation; no transitive routine spill is visible in this
static dump. This does not establish runtime occupancy or register stalls.
