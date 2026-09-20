# A4 versus A3 static LW resources

`A4_resource_usage.txt` is direct CUDA 12.9 `cuobjdump --dump-resource-usage`
output for `build/A4/WRFV4.8.0/phys/module_ra_rrtmg_sw.o` and
`module_ra_rrtmg_lw.o`. `A3_A4_lw_compare.csv` contains every non-`__red`
RRTMG LW device function from both arms.

The main LW solver symbol remains `rrtmg_lw_rad_rrtmg_lw_12690_gpu` and stays at
255 registers, zero stack, and zero local bytes. A4 removes the 136 bytes of
static shared allocation reported for A3 and changes constant[2] from 24 to 8
bytes. The other LW device routines retain their register, stack, shared, and
local allocations; the only additional static difference is constant[2] on
`rrtmg_lw_rad_rrtmg_lw_12547_gpu` (16 bytes in A4 versus none reported in A3).

No non-`__red` LW routine in either arm reports nonzero stack or local
allocation. These are static object properties only; zero static local/stack
does not prove zero runtime memory traffic, spills, or improved occupancy.
