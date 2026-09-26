# RRTMG host rename map

Source: `git show v4.8.0:phys/module_ra_rrtmg_lw.F` and
`git show v4.8.0:phys/module_ra_rrtmg_sw.F` from the supplied WRF repository.
All mapped identifiers gain `_host`; original spelling and case are preserved at
every occurrence. Whole-word substitutions include matching names in comments
and strings. No other bytes change. Fortran identifiers are case-insensitive.

## LW modules (34)

| Old | New |
| --- | --- |
| `parkind` | `parkind_host` |
| `parrrtm` | `parrrtm_host` |
| `rrlw_cld` | `rrlw_cld_host` |
| `rrlw_con` | `rrlw_con_host` |
| `rrlw_kg01` | `rrlw_kg01_host` |
| `rrlw_kg02` | `rrlw_kg02_host` |
| `rrlw_kg03` | `rrlw_kg03_host` |
| `rrlw_kg04` | `rrlw_kg04_host` |
| `rrlw_kg05` | `rrlw_kg05_host` |
| `rrlw_kg06` | `rrlw_kg06_host` |
| `rrlw_kg07` | `rrlw_kg07_host` |
| `rrlw_kg08` | `rrlw_kg08_host` |
| `rrlw_kg09` | `rrlw_kg09_host` |
| `rrlw_kg10` | `rrlw_kg10_host` |
| `rrlw_kg11` | `rrlw_kg11_host` |
| `rrlw_kg12` | `rrlw_kg12_host` |
| `rrlw_kg13` | `rrlw_kg13_host` |
| `rrlw_kg14` | `rrlw_kg14_host` |
| `rrlw_kg15` | `rrlw_kg15_host` |
| `rrlw_kg16` | `rrlw_kg16_host` |
| `rrlw_ref` | `rrlw_ref_host` |
| `rrlw_tbl` | `rrlw_tbl_host` |
| `rrlw_vsn` | `rrlw_vsn_host` |
| `rrlw_wvn` | `rrlw_wvn_host` |
| `MersenneTwister` | `MersenneTwister_host` |
| `mcica_random_numbers` | `mcica_random_numbers_host` |
| `mcica_subcol_gen_lw` | `mcica_subcol_gen_lw_host` |
| `rrtmg_lw_cldprmc` | `rrtmg_lw_cldprmc_host` |
| `rrtmg_lw_rtrnmc` | `rrtmg_lw_rtrnmc_host` |
| `rrtmg_lw_setcoef` | `rrtmg_lw_setcoef_host` |
| `rrtmg_lw_taumol` | `rrtmg_lw_taumol_host` |
| `rrtmg_lw_init` | `rrtmg_lw_init_host` |
| `rrtmg_lw_rad` | `rrtmg_lw_rad_host` |
| `module_ra_rrtmg_lw` | `module_ra_rrtmg_lw_host` |

## SW modules (32)

| Old | New |
| --- | --- |
| `parrrsw` | `parrrsw_host` |
| `rrsw_aer` | `rrsw_aer_host` |
| `rrsw_cld` | `rrsw_cld_host` |
| `rrsw_con` | `rrsw_con_host` |
| `rrsw_kg16` | `rrsw_kg16_host` |
| `rrsw_kg17` | `rrsw_kg17_host` |
| `rrsw_kg18` | `rrsw_kg18_host` |
| `rrsw_kg19` | `rrsw_kg19_host` |
| `rrsw_kg20` | `rrsw_kg20_host` |
| `rrsw_kg21` | `rrsw_kg21_host` |
| `rrsw_kg22` | `rrsw_kg22_host` |
| `rrsw_kg23` | `rrsw_kg23_host` |
| `rrsw_kg24` | `rrsw_kg24_host` |
| `rrsw_kg25` | `rrsw_kg25_host` |
| `rrsw_kg26` | `rrsw_kg26_host` |
| `rrsw_kg27` | `rrsw_kg27_host` |
| `rrsw_kg28` | `rrsw_kg28_host` |
| `rrsw_kg29` | `rrsw_kg29_host` |
| `rrsw_ref` | `rrsw_ref_host` |
| `rrsw_tbl` | `rrsw_tbl_host` |
| `rrsw_vsn` | `rrsw_vsn_host` |
| `rrsw_wvn` | `rrsw_wvn_host` |
| `mcica_subcol_gen_sw` | `mcica_subcol_gen_sw_host` |
| `rrtmg_sw_cldprmc` | `rrtmg_sw_cldprmc_host` |
| `rrtmg_sw_reftra` | `rrtmg_sw_reftra_host` |
| `rrtmg_sw_setcoef` | `rrtmg_sw_setcoef_host` |
| `rrtmg_sw_taumol` | `rrtmg_sw_taumol_host` |
| `rrtmg_sw_init` | `rrtmg_sw_init_host` |
| `rrtmg_sw_vrtqdr` | `rrtmg_sw_vrtqdr_host` |
| `rrtmg_sw_spcvmc` | `rrtmg_sw_spcvmc_host` |
| `rrtmg_sw_rad` | `rrtmg_sw_rad_host` |
| `module_ra_rrtmg_sw` | `module_ra_rrtmg_sw_host` |

## Other global symbols

None renamed. Both complete upstream files contain all Fortran program units
inside the modules listed above. Neither defines an external procedure outside a
module, a COMMON block, BLOCK DATA, or a BIND(C) linker name. Public procedures,
variables, generic interfaces, and derived types are isolated by the module rename.
`MODULE PROCEDURE` declarations are not additional module definitions.
External procedure references such as `wrf_dm_on_monitor` and the WRF broadcast
routines are imports, not definitions, and retain their original names.

## SW dependencies defined in LW

| Upstream USE | Host USE |
| --- | --- |
| `parkind` | `parkind_host` |
| `MersenneTwister` | `MersenneTwister_host` |
| `mcica_random_numbers` | `mcica_random_numbers_host` |
| `module_ra_rrtmg_lw` | `module_ra_rrtmg_lw_host` |

## External modules used and not renamed

| Module | LW | SW | Object providing the module |
| --- | --- | --- | --- |
| `module_model_constants` | yes | yes | `../share/module_model_constants.o` |
| `module_wrf_error` | yes | yes | `../frame/module_wrf_error.o` |
| `module_state_description` | yes | yes | `../frame/module_state_description.o` |
| `module_ra_clWRF_support` | yes | yes | `module_ra_clWRF_support.o` |
| `module_ra_rrtmg_sw_cmaq` | no | yes | `module_ra_rrtmg_aero_optical_util_cmaq.o` |

The SW CMAQ USE is unconditional in upstream. Commented-out USE statements
(for example `module_dm`) are not dependencies.

## Build rule

The two objects use the existing `configure.wrf` `.F.o` recipe, including
`sed -> cpp -> standard.exe -> cpp`. Only their Fortran flags are overridden:
`-O3 -fast -Mvect=noaltcode -Mprefetch=distance:8 -tp=zen3`, followed by normal
`FCBASEOPTS` with accelerator flags removed. `private` prevents inheritance by
prerequisite objects; `override` also protects against command-line `FCFLAGS`.
The normal `WRF_OPENACC` preprocessor definition is retained to match production.
These pristine upstream sources contain no OpenACC directives.
Explicit dependencies order LW before SW and retain the external providers.

## Verification

Run `./check_host.sh`. It reads this table for reversible whole-word name checks,
compiles into `compile_check/`, compares global definitions against the supplied
`main/libwrflib.a`, checks for accelerator runtime symbols, and dry-runs the
extracted Makefile additions with the supplied actual `configure.wrf`.
All intermediate files and logs are retained under `compile_check/`.
