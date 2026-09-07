#!/usr/bin/env python3
"""Audit the namelist projection of the two WRF GPU capability predicates.

Standard library only; no WRF tree, executable, or environment is read at runtime.
TRUE means every evaluated namelist condition passes. External conditions are
reported and counted separately, never converted to PASS. See provenance for
the source/build/runtime obligations needed to turn this into a runtime claim.
All ordinary invocations, including input errors, exit zero by contract.
"""

import re
import sys
from collections import Counter
from pathlib import Path

R = "phys/module_radiation_driver.F"
N = "phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90"
REG = "Registry/Registry.EM_COMMON"
IDEAL = "dyn_em/module_initialize_ideal.F"

# Snapshot read from Registry.EM_COMMON: qualified key, default, source line.
# solar_diagnostics belongs to registry.solar_fields, not EM_COMMON; the fixture
# sets it explicitly. Its actual default source is retained for arbitrary inputs.
DEFAULT_TEXT = """
domains.max_dom 1 2283
domains.grid_id 1 2333
domains.tile_sz_x 0 2347
domains.tile_sz_y 0 2348
domains.numtiles_x 0 2351
domains.numtiles_y 0 2352
physics.mp_physics -1 2424
physics.ra_lw_physics -1 2469
physics.ra_sw_physics -1 2470
physics.ra_sw_eclipse 0 2471
physics.sf_surface_physics -1 2488
physics.sf_urban_physics 0 2515
physics.cu_physics -1 2517
physics.icloud 1 2527
physics.ideal_xland 1 2531
physics.num_soil_layers 5 2534
physics.num_snow_layers 3 2539
physics.num_snso_layers 7 2540
physics.num_radn_layers 2 2541
physics.aer_opt 0 2611
physics.swint_opt 0 2612
physics.cu_rad_feedback .false. 2622
physics.aercu_opt 0 2627
physics.slope_rad 0 2661
physics.topo_shading 0 2662
noah_mp.dveg 4 2713
noah_mp.opt_crs 1 2714
noah_mp.opt_btr 1 2715
noah_mp.opt_runsrf 3 2716
noah_mp.opt_runsub 3 2717
noah_mp.opt_compact 2 2718
noah_mp.opt_tksno 1 2719
noah_mp.opt_scf 1 2720
noah_mp.opt_wetland 0 2721
noah_mp.opt_sfc 1 2722
noah_mp.opt_frz 1 2723
noah_mp.opt_inf 1 2724
noah_mp.opt_rad 3 2725
noah_mp.opt_alb 2 2726
noah_mp.opt_snf 1 2727
noah_mp.opt_tbot 2 2728
noah_mp.opt_stc 1 2729
noah_mp.opt_gla 1 2730
noah_mp.opt_rsf 1 2731
noah_mp.opt_soil 1 2732
noah_mp.opt_pedo 1 2733
noah_mp.opt_crop 0 2734
noah_mp.opt_irr 0 2735
noah_mp.opt_irrm 0 2736
noah_mp.opt_infdv 0 2737
noah_mp.opt_tdrn 0 2738
noah_mp.soiltstep 0. 2739
noah_mp.noahmp_acc_dt 0. 2741
noah_mp.noahmp_output 1 2742
noah_mp.snicar_bandnumber_opt 1 2744
noah_mp.snicar_solarspec_opt 1 2745
noah_mp.snicar_snowoptics_opt 3 2746
noah_mp.snicar_dustoptics_opt 1 2747
noah_mp.snicar_rtsolver_opt 2 2748
noah_mp.snicar_snowshape_opt 3 2749
noah_mp.snicar_use_aerosol .true. 2750
noah_mp.snicar_snowbc_intmix .true. 2751
noah_mp.snicar_snowdust_intmix .false. 2752
noah_mp.snicar_use_oc .false. 2753
noah_mp.snicar_aerosol_readtable .true. 2754
ideal.ideal_case 0 3060
"""


def scalar(raw):
    """Convert a scalar, preserving quoted character data and Fortran booleans."""
    if raw.lower() in (".true.", ".false."):
        return raw.lower() == ".true."
    if raw.startswith(("'", '"')):
        return raw[1:-1].replace(raw[0] * 2, raw[0])
    if re.fullmatch(r"[+-]?\d+", raw):
        return int(raw)
    if re.fullmatch(r"[+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[edED][+-]?\d+)?", raw):
        return float(re.sub("[dD]", "e", raw))
    raise ValueError("unsupported namelist scalar: " + raw)


DEFAULTS = {
    key: (scalar(raw), raw, f"{REG}:{line}")
    for key, raw, line in (row.split() for row in DEFAULT_TEXT.splitlines() if row)
}
DEFAULTS["diags.solar_diagnostics"] = (0, "0", "Registry/registry.solar_fields:5")

# Quotes are tokenized before punctuation/comments, so !, /, commas, and equals
# inside a character value do not alter group/assignment boundaries.
TOKEN = re.compile(r'''\s+|![^\n]*|'(?:[^']|'')*'|"(?:[^"]|"")*"|[&/=,*()]|[^\s&/=,*()!'\"]+''')
KEY = re.compile(r"[a-zA-Z][a-zA-Z0-9_]*\Z")


def parse_namelist(text):
    """Return qualified key -> (first value, original scalar spelling).

    Accept multiple assignments per line, trailing commas, multiline lists,
    comments, case-insensitive groups/keys, &end, and Fortran N*value repeats.
    Domain lists intentionally use only their first element. Indexed assignments
    and null first elements are rejected instead of being silently misread.
    """
    tokens = []
    end = 0
    for match in TOKEN.finditer(text):
        if match.start() != end:
            raise ValueError("invalid or unterminated token near: " + text[end:end + 30])
        end = match.end()
        token = match.group()
        if not token.isspace() and not token.startswith("!"):
            tokens.append(token)
    if end != len(text):
        raise ValueError("invalid or unterminated final token")
    result, i = {}, 0
    while i < len(tokens):
        if tokens[i] != "&" or i + 1 >= len(tokens) or not KEY.fullmatch(tokens[i + 1]):
            raise ValueError("expected &group")
        group = tokens[i + 1].lower()
        i += 2
        while i < len(tokens) and tokens[i] not in ("/", "&"):
            if tokens[i] == ",":
                i += 1
                continue
            if i + 1 >= len(tokens) or not KEY.fullmatch(tokens[i]) or tokens[i + 1] != "=":
                raise ValueError("expected key = value in &" + group)
            key = group + "." + tokens[i].lower()
            i += 2
            values = []
            while i < len(tokens) and tokens[i] not in ("/", "&"):
                if i + 1 < len(tokens) and KEY.fullmatch(tokens[i]) and tokens[i + 1] == "=":
                    break
                values.append(tokens[i])
                i += 1
            if not values or values[0] == ",":
                raise ValueError("missing first value for " + key)
            first = values[0]
            if len(values) > 1 and values[1] == "*":
                if not first.isdigit() or int(first) < 1 or len(values) < 3:
                    raise ValueError("invalid repeat for " + key)
                first = values[2]
            result[key] = (scalar(first), first)
        if i >= len(tokens):
            raise ValueError("unterminated &" + group)
        if tokens[i] == "&":
            if i + 1 >= len(tokens) or tokens[i + 1].lower() != "end":
                raise ValueError("expected / or &end for &" + group)
            i += 2
        else:
            i += 1
    if not result:
        raise ValueError("no namelist assignments found")
    return result


# line, qualified namelist key, required relation, required value.
# These are the negations of every namelist-based early return, including
# redundant positive fallback controls. Keep one row per source return.
NOAH_CONDITIONS = """
64 noah_mp.opt_alb != 3
65 noah_mp.opt_crop != 1
66 noah_mp.dveg != 2
67 noah_mp.opt_runsrf != 5
68 noah_mp.opt_runsrf != 6
69 noah_mp.opt_runsrf != 7
70 noah_mp.opt_runsrf != 8
71 noah_mp.opt_runsub != 1
72 noah_mp.opt_runsub != 2
73 noah_mp.opt_runsub != 5
74 noah_mp.opt_wetland != 1
75 noah_mp.opt_tdrn != 1
76 noah_mp.opt_irr != 1
77 noah_mp.opt_alb != 1
78 noah_mp.opt_scf != 2
79 noah_mp.opt_compact != 1
80 noah_mp.opt_sfc != 2
81 noah_mp.opt_crs != 2
82 noah_mp.opt_frz != 2
83 physics.sf_urban_physics != 1
89 physics.num_soil_layers != 5
90 physics.sf_surface_physics != 2
95 physics.sf_surface_physics == 4
96 physics.num_soil_layers == 4
97 physics.num_snow_layers == 3
99 physics.num_radn_layers == 2
100 physics.sf_urban_physics == 0
106 noah_mp.dveg == 4
107 noah_mp.opt_crs == 1
108 noah_mp.opt_btr == 1
109 noah_mp.opt_runsrf == 3
110 noah_mp.opt_runsub == 3
111 noah_mp.opt_compact == 2
112 noah_mp.opt_tksno == 1
113 noah_mp.opt_scf == 1
114 noah_mp.opt_wetland == 0
115 noah_mp.opt_sfc == 1
116 noah_mp.opt_frz == 1
117 noah_mp.opt_inf == 1
118 noah_mp.opt_rad == 3
119 noah_mp.opt_alb == 2
120 noah_mp.opt_snf == 1
121 noah_mp.opt_tbot == 2
122 noah_mp.opt_stc == 1
123 noah_mp.opt_gla == 1
124 noah_mp.opt_rsf == 1
125 noah_mp.opt_soil == 1
126 noah_mp.opt_pedo == 1
127 noah_mp.opt_crop == 0
128 noah_mp.opt_irr == 0
129 noah_mp.opt_irrm == 0
130 noah_mp.opt_infdv == 0
131 noah_mp.opt_tdrn == 0
132 noah_mp.soiltstep == 0.0
133 noah_mp.noahmp_acc_dt == 0.0
134 noah_mp.noahmp_output == 1
135 noah_mp.snicar_bandnumber_opt == 1
136 noah_mp.snicar_solarspec_opt == 1
137 noah_mp.snicar_snowoptics_opt == 3
138 noah_mp.snicar_dustoptics_opt == 1
139 noah_mp.snicar_rtsolver_opt == 2
140 noah_mp.snicar_snowshape_opt == 3
141 noah_mp.snicar_use_aerosol == .true.
142 noah_mp.snicar_snowbc_intmix == .true.
143 noah_mp.snicar_snowdust_intmix == .false.
144 noah_mp.snicar_use_oc == .false.
145 noah_mp.snicar_aerosol_readtable == .true.
"""

RADIATION_CONDITIONS = """
1193 physics.ra_lw_physics == 4
1194 physics.ra_sw_physics == 4
1194 physics.mp_physics == 6
1195 physics.icloud == 1
1195 physics.swint_opt == 0
1195 diags.solar_diagnostics == 0
1196 physics.ra_sw_eclipse == 0
1196 physics.aercu_opt == 0
1197 physics.aer_opt == 0
1199 physics.slope_rad == 0
1202 physics.topo_shading == 0
"""

EXTERNAL = "NOT_NAMELIST_DERIVED"


class Audit:
    def __init__(self, nml, source):
        self.nml, self.source = nml, source
        self.rows = []

    def get(self, key):
        if key in self.nml:
            value, raw = self.nml[key]
            return value, key + "=" + raw
        value, raw, source = DEFAULTS[key]
        return value, f"{key}=DEFAULT={raw} ({source})"

    def values(self, *keys):
        pairs = [self.get(key) for key in keys]
        return [v for v, _ in pairs], "; ".join(s for _, s in pairs)

    def add(self, line, condition, passed, evidence):
        status = EXTERNAL if passed is None else "PASS" if passed else "FAIL"
        self.rows.append((int(line), status, condition, evidence))

    def comparisons(self, specification):
        for row in specification.splitlines():
            if not row:
                continue
            line, key, op, raw = row.split()
            expected = scalar(raw)
            actual, evidence = self.get(key)
            same_type = isinstance(actual, bool) == isinstance(expected, bool)
            equal = same_type and actual == expected
            valid_type = same_type and isinstance(actual, (int, float, bool))
            self.add(line, f"{key} {op} {raw}", valid_type and (equal if op == "==" else not equal), evidence)

    def emit(self):
        for line, status, condition, evidence in sorted(self.rows, key=lambda row: row[0]):
            print(f"{status} {condition} | {evidence} | {Path(self.source).name}:{line}")
        return Counter(row[1] for row in self.rows)


def radiation(nml):
    audit = Audit(nml, R)
    audit.comparisons(RADIATION_CONDITIONS)
    audit.add(1192, "EM_CORE == 1 and WRF_CHEM == 0 and WRF_CMAQ == 0", None,
              "build preprocessor definitions; cannot be set by namelist")
    (cu, feedback), evidence = audit.values("physics.cu_physics", "physics.cu_rad_feedback")
    cloud = 2 if cu == 11 or (feedback and cu == 1) else 1 if feedback and cu in (3, 5, 93) else 0
    audit.add(1196, "icloud_cu == 0", cloud == 0,
              evidence + f"; DERIVED={cloud} (phys/module_physics_init.F:1194-1206)")
    (domain, count), evidence = audit.values("domains.grid_id", "domains.max_dom")
    audit.add(1197, "id == 1 (single-domain fixture)", domain == 1 and count == 1, evidence)
    (nx, ny, sx, sy), evidence = audit.values("domains.numtiles_x", "domains.numtiles_y",
                                             "domains.tile_sz_x", "domains.tile_sz_y")
    explicit = all(type(v) is int for v in (nx, ny, sx, sy)) and nx >= 1 and ny >= 1 and (sx < 1 or sy < 1)
    audit.add(1197, "num_tiles == 1", nx * ny == 1 if explicit else None,
              evidence + (f"; DERIVED={nx * ny} (frame/module_tiles.F:363-365)" if explicit
                          else "; tile sizes, OpenMP and WRF_NUM_TILES* may determine live tiling; frame/module_tiles.F:269-388"))
    audit.add(1197, "kts == 1", None,
              "EM passes k_start=kps; dyn_em/solve_em.F:306 and module_first_rk_step_part1.F:373; requires bottom-starting vertical patch")
    audit.add(1204, "present(F_QV,F_QC,F_QI,F_QS)", None,
              "EM caller supplies all four optional arguments; dyn_em/module_first_rk_step_part1.F:419-425; missing arguments reject at line 1207")
    _, evidence = audit.values("physics.mp_physics")
    audit.add(1205, "F_QV and F_QC and F_QI and F_QS", audit.get("physics.mp_physics")[0] == 6,
              evidence + "; WSM6 enables qv,qc,qi,qs (Registry/Registry.EM_COMMON:3077); assumes generated scalar indices match source")
    audit.add(1209, "present(QI_BL)", None,
              "EM caller supplies grid%qi_bl even with bl_pbl_physics=0; dyn_em/module_first_rk_step_part1.F:412")
    return audit


def noahmp(nml):
    audit = Audit(nml, N)
    audit.comparisons(NOAH_CONDITIONS)
    for line, field, allocation_line in ((23, "XLAND", 49), (40, "XICE", 50),
                                          (41, "SEAICE", 70), (42, "IVGTYP", 45)):
        audit.add(line, f"allocated(NoahmpIO%{field})", None,
                  f"runtime allocation in phys/noahmp/drivers/wrf/NoahmpIOVarInitMod.F90:{allocation_line}")
    audit.add(29, "domain_id != 0", None,
              "live XLAND allocation identity; lines 25-28; caller uses NoahmpIOdom(inest), phys/module_surface_driver.F:3325")
    audit.add(34, "omp_get_num_threads() <= 1", None,
              "OpenMP team at call time; use OMP_NUM_THREADS=1 for each MPI rank; numtiles does not set thread count")
    (soil, snow, total), evidence = audit.values("physics.num_soil_layers", "physics.num_snow_layers", "physics.num_snso_layers")
    valid = all(type(v) is int for v in (soil, snow, total))
    audit.add(98, "NSOIL + NSNOW == 7; num_snso_layers consistent", valid and soil + snow == total == 7, evidence)
    _, inputs = audit.values("ideal.ideal_case", "physics.ideal_xland", "physics.sf_surface_physics")
    # These are expectations from the ideal initializer, not observations of IO.
    # Keep both the positive fallback and complete-envelope returns visible.
    for lines, name, note in (
        ((84, 103), "has_urban", "live IVGTYP vs ISURBAN_TABLE/URBTYPE_beg (lines 58-59); ideal_case=9, ideal_xland=1, sf_surface_physics=4 initialize category 18, not urban"),
        ((85, 104), "has_glacier", "live land IVGTYP vs ISICE_TABLE (line 57); ideal_case=9, ideal_xland=1, sf_surface_physics=4 initialize category 18, not ice category 24"),
        ((86, 105), "has_seaice", "live XICE>=threshold or SEAICE>0 (lines 48-54); ideal_xland=1 makes both mask helpers false and XICE=0; selectors 6/7 add sea ice"),
    ):
        for line in lines:
            audit.add(line, name + " == .false.", None,
                      inputs + "; " + note + f"; {IDEAL}:1827-1849,1994-2024")
    for line in (87, 102):
        audit.add(line, "compiled_wrf_hydro == .false.", None,
                  "WRF_HYDRO must be undefined at build time; NoahmpGpuDriverMod.F90:35-39")
    for line, condition in ((88, "LLANDUSE != 'MODIFIED_IGBP_MODIS_NOAH'"), (101, "LLANDUSE == 'USGS'")):
        audit.add(line, condition, None,
                  inputs + f"; initializer sets MMINLU='USGS' at {IDEAL}:667-672; NoahmpWRFinitMod.F90:200 transfers metadata; num_land_cat is not LLANDUSE")
    return audit


def main(argv):
    try:
        if len(argv) != 2:
            raise ValueError("usage: python3 check_predicates.py namelist.input")
        nml = parse_namelist(Path(argv[1]).read_text())
        print(f"SOURCES (relative to WRFROOT): {R}; {N}")
        print("SCOPE: TRUE means all evaluated namelist conditions pass; NOT_NAMELIST_DERIVED conditions are excluded, counted separately, and remain required for runtime capability.")
        counts = [radiation(nml).emit(), noahmp(nml).emit()]
        for name, count in zip(("residency", "noahmp"), counts):
            print(f"COUNTS {name}: PASS={count['PASS']} FAIL={count['FAIL']} {EXTERNAL}={count[EXTERNAL]} (excluded from PASS and summaries)")
        results = [count["FAIL"] == 0 and count["PASS"] > 0 for count in counts]
    except (OSError, UnicodeError, ValueError, TypeError) as exc:
        print(f"FAIL input: {exc}")
        results = [False, False]
    print("RESIDENCY_SUPPORTED: " + ("TRUE" if results[0] else "FALSE"))
    print("NOAHMP_GPU_CAPABLE: " + ("TRUE" if results[1] else "FALSE"))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
