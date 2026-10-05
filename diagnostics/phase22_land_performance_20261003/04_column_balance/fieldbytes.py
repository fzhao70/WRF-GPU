# Per-column payload of the GPU Noah-MP kernel: NoahmpIO fields read by the Gpu*VarInTransfer modules (+ the
# per-step dynamic config refresh in NoahmpGpuDriverMod) and written by the Gpu*VarOutTransfer modules.
# Words per column from the NoahmpIO declaration rank and the slab the transfers touch (NSOIL=4, NSNOW=3, 2 bands).
import re, glob, os, sys
D = sys.argv[1]
decl = {}
for line in open(f"{D}/NoahmpIOVarType.F90"):
    m = re.match(r"\s*(real|integer)[^:]*allocatable,\s*dimension\(([^)]*)\)\s*::\s*(\w+)", line, re.I)
    if m: decl[m.group(3).lower()] = (m.group(1).lower(), m.group(2).count(":"))
EXT = {"smois":4,"sh2o":4,"tslb":4,"smoiseq":4,"acc_etranixy":4,"tsnoxy":3,"snicexy":3,"snliqxy":3,"zsnsoxy":7,
       "albsoildirxy":2,"albsoildifxy":2,"albsnowdirxy":2,"albsnowdifxy":2,"albsfcdirxy":2,"albsfcdifxy":2,"p8w":2}
def words(f):
    t, r = decl.get(f, (None, 0))
    if r == 0: return 0                      # scalar (namelist/time): not per column
    if r == 2: return 1
    return EXT.get(f, 1)                     # 3-D atmospheric forcing: lowest level only
def fields(pattern, writes):
    s = set()
    for fn in glob.glob(f"{D}/{pattern}"):
        for line in open(fn):
            if writes:
                m = re.match(r"\s*(?:NoahmpIO|io)%(\w+)\s*\(", line, re.I)
                if m: s.add(m.group(1).lower())
            else:
                for m in re.finditer(r"(?:NoahmpIO|io)%(\w+)", line, re.I): s.add(m.group(1).lower())
    return s
rd = fields("Gpu*VarInTransferMod.F90", False) | {"isnowxy","dz8w","coszen","zsnsoxy"}
wr = fields("Gpu*VarOutTransferMod.F90", True)
STATIC = {"xlat","ivgtyp","isltyp","cropcat","gvfmax","vegfra","smoiseq","tmn","td_fraction","xice","fifract","mifract",
          "sifract","irfract"}   # change at most monthly (vegfra/gvfmax via sst/lowinp update) or never
FORC = {"t_phy","qv_curr","u_phy","v_phy","p8w","dz8w","glw","swdown","coszen","rainbl","sr","mp_rainc","mp_rainnc",
        "mp_shcv","mp_snow","mp_graup","mp_hail"}
def tot(s): return sum(words(f) for f in s)
pc = lambda s: sorted(f for f in s if words(f))
print("read  (per column):", tot(rd), "words =", 4*tot(rd), "B ;", len(pc(rd)), "fields")
print("   forcing          :", tot(rd & FORC), pc(rd & FORC))
print("   static/config    :", tot(rd & STATIC), pc(rd & STATIC))
print("   prognostic state :", tot(rd - FORC - STATIC), pc(rd - FORC - STATIC))
print("write (per column):", tot(wr), "words =", 4*tot(wr), "B ;", len(pc(wr)), "fields")
print("   read-and-written :", tot(wr & rd), pc(wr & rd))
print("   write-only       :", tot(wr - rd), pc(wr - rd))
ship = (rd | wr)
print("SHIP-ALL per column per step: in", 4*tot(rd), "B + out", 4*tot(wr), "B =", 4*(tot(rd)+tot(wr)), "B")
print("RESIDENT-STATE per column per step: in", 4*tot(rd & FORC), "B (forcing)")
