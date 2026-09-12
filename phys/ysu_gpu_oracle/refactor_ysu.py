#!/usr/bin/env python3
"""Reproduce the mechanical column extraction from the immutable backup."""
from pathlib import Path
import re

HERE = Path(__file__).resolve().parent
SOURCE = HERE.parent / "physics_mmm/bl_ysu.F90"
original = SOURCE.with_suffix(".F90.pre-gpu").read_text()


def routine(source, name):
    return re.search(r"(?mi)^ *subroutine " + name + r"\(.*?^ *end subroutine "
                     + name + r"\b[^\n]*\n", source, re.S).group()


def statements(source):
    """Join declaration continuations, retaining each statement's original text."""
    raw = []
    for line in source.splitlines(keepends=True):
        raw.append(line)
        code = line.split("!", 1)[0].strip()
        if code.endswith("&"):
            continue
        text = "".join(raw)
        flat = re.sub(r"!.*", "", text).replace("&", " ").strip()
        yield text, flat
        raw = []
    assert not raw


def without_loops(source, variables):
    """Remove only the named DO loops and their matching END DO statements."""
    result, stack = [], []
    for line in source.splitlines(keepends=True):
        code = line.split("!", 1)[0].strip().lower()
        start = re.match(r"do\s+(\w+)\s*=", code)
        if start:
            remove = start[1] in variables
            stack.append(remove)
            if remove:
                continue
        elif re.match(r"end\s*do\b", code):
            if stack.pop():
                continue
        result.append(line)
    assert not stack
    return "".join(result)


def column_subscripts(source):
    source = re.sub(r"\(\s*i\s*,", "(", source, flags=re.I)
    return re.sub(r"\(\s*i\s*\)", "", source, flags=re.I)


def wrapped(prefix, values, indent="                         "):
    lines, line = [], prefix
    for value in values:
        if len(line) + len(value) > 105:
            lines.append(line + " &\n")
            line = indent
        line += value + ","
    lines.append(line[:-1] + ")\n")
    return "".join(lines)


run = routine(original, "bl_ysu_run")
signature_end = run.index("!-------------------------------------------------------------------------------")
signature = run[:signature_end]
args = re.sub(r"\s|&", "", signature[signature.index("(")+1:signature.rindex(")")]).split(",")
body_start = run.index("   klpbl = kte")
decl_text = run[signature_end:body_start]
declarations = []
metadata = {}
locals_2d = []
for raw, flat in statements(decl_text):
    if "::" not in flat:
        continue
    lhs, rhs = flat.split("::", 1)
    if "parameter" in lhs:
        continue
    names = [name.strip() for name in rhs.split(",")]
    dim = re.search(r"dimension\s*\(([^)]*)\)", lhs, re.I)
    dims = re.sub(r"\s", "", dim[1]).split(",") if dim else []
    for name in names:
        metadata[name] = dict(dims=dims, optional="optional" in lhs,
                              output=bool(re.search(r"intent\s*\(\s*(out|inout)\s*\)", lhs)))
        if name not in args and len(dims) == 2 and dims[0] == "its:ite":
            locals_2d.append(name)
    if any(name in args for name in names):
        assert all(name in args for name in names)
        declarations.append(raw)

assert len(locals_2d) == 56, locals_2d
optionals = [name for name in args if metadata[name]["optional"]]
assert len(optionals) == 23
colargs = [name for name in args if name not in ("its", "ite", "errmsg", "errflg")]
colargs += ["has_" + name for name in optionals]

wrapper = signature + """!-------------------------------------------------------------------------------
! Host entry point: one call per independent column, following sf_sfclayrev_run.
! Optional arguments use explicit presence flags and per-column scratch values.
! All physics and vertical recursions are in bl_ysu_col; no row work is needed.
   implicit none
   integer, parameter :: kts=1, kms=1
""" + "".join(declarations)
wrapper += "   integer :: i\n"
for name in optionals:
    wrapper += f"   logical :: has_{name}\n"
    dims = ", dimension(kts:kte)" if len(metadata[name]["dims"]) == 2 else ""
    wrapper += f"   real(kind=kind_phys){dims} :: s_{name}\n"
wrapper += "\n"
for name in optionals:
    wrapper += f"   has_{name} = present({name})\n"
wrapper += "\n   do i = its,ite\n"
for name in optionals:
    if not metadata[name]["output"]:
        subscript = "i,kts:kte" if len(metadata[name]["dims"]) == 2 else "i"
        wrapper += f"      s_{name} = 0.\n      if(has_{name}) s_{name} = {name}({subscript})\n"

actuals = []
for name in colargs:
    if name.startswith("has_"):
        actuals.append(name)
    elif name in optionals:
        actuals.append("s_" + name)
    else:
        dims = metadata[name]["dims"]
        if len(dims) == 3:
            actuals.append(name + "(i,kts:kte,:)")
        elif len(dims) == 2:
            levels = "kms:kme" if name == "p2di" else "kts:kte"
            actuals.append(name + "(i," + levels + ")")
        elif len(dims) == 1:
            actuals.append(name + "(i)")
        else:
            actuals.append(name)
wrapper += "\n" + wrapped("      call bl_ysu_col(", actuals)
for name in optionals:
    if metadata[name]["output"]:
        wrapper += f"      if(has_{name}) {name}(i) = s_{name}\n"
wrapper += """   enddo

   errmsg = 'bl_ysu_run OK'
   errflg = 0
   end subroutine bl_ysu_run

!=================================================================================================================
! One YSU column. Horizontal work arrays become scalars or vertical arrays.
! The tracer dimension in qmix/qmixtnp is retained. Solver calls have nt=1
! in the original; their column siblings therefore take one vertical RHS.
"""

coldecl = decl_text
coldecl = re.sub(r",\s*optional\b", "", coldecl)
coldecl = re.sub(r"\boptional\s*,", "", coldecl)
coldecl = re.sub(r"(?m)^[ \t]*&[ \t]*\n", "", coldecl)
coldecl = re.sub(r"dimension\(\s*its:ite\s*,\s*", "dimension( ", coldecl)
coldecl = re.sub(r",\s*dimension\(\s*its:(?:ite)?\s*\)", "", coldecl)
coldecl = re.sub(r"dimension\(\s*its:\s*,\s*:\s*,\s*:\s*\)",
                 "dimension( kts:kte,nmix )", coldecl)
# p2di alone spans interfaces (kms:kme); other rank-two inputs span levels.
coldecl = re.sub(r"dimension\(\s*its:\s*,\s*:\s*\)([^:]*::\s*p2di\b)",
                 r"dimension( kms:kme )\1", coldecl, flags=re.S)
coldecl = re.sub(r"dimension\(\s*its:\s*,\s*:\s*\)", "dimension( kts:kte )", coldecl)
coldecl = re.sub(r"qvtnp,\s*&\s*qctnp,\s*&\s*qitnp", "qvtnp\n"
                 "! Cloud tendencies are assigned only when enabled; preserve untouched storage.\n"
                 "   real(kind=kind_phys), dimension(kts:kte), intent(inout) :: qctnp,qitnp", coldecl)
coldecl = re.sub(r"\bits,ite,kte,kme\b", "kte,kme", coldecl)
coldecl = re.sub(r"(?m)^.*::\s*(errmsg|errflg)\s*\n", "", coldecl)
coldecl = coldecl.replace("integer ::  n,i,k,l,ic,is,kk", "integer ::  n,k,l,ic,is,kk")
for name in optionals:
    coldecl += f"   logical, intent(in) :: has_{name}\n"

body = run[body_start:run.index("   errmsg = 'bl_ysu_run OK'")]
body = column_subscripts(without_loops(body, {"i"}))
body = re.sub(r"present\((\w+)\)", r"has_\1", body, flags=re.I)
body = body.replace("call tridin_ysu(", "call tridin_ysu_col(")
body = body.replace("call tridi2n(", "call tridi2n_col(")
body = body.replace(",its,ite,kts,kte,1)", ",kts,kte)")
assert not re.search(r"\b(i|its|ite|present|optional)\b", re.sub(r"!.*", "", body), re.I)
col = wrapped("   subroutine bl_ysu_col(", colargs) + coldecl + "\n" + body
col += "   end subroutine bl_ysu_col\n"


def solver(name):
    text = routine(original, name)
    text = text.replace(name, name + "_col")
    text = text.replace("its,ite,kts,kte,nt", "kts,kte")
    text = text.replace("its,ite, kts,kte, nt", "kts,kte")
    text = re.sub(r"dimension\(\s*its:ite\s*,\s*", "dimension( ", text)
    text = re.sub(r",nt\s*\)", " )", text)
    text = text.replace("integer :: i,k,l,n,it", "integer :: k,n")
    text = text.replace("   l = ite\n", "")
    text = column_subscripts(without_loops(text, {"i", "it"}))
    text = re.sub(r",it\)", ")", text)
    return text


solvers = "\n!=================================================================================================================\n"
solvers += "! Column solvers specialized to the original nt=1 call sites.\n"
solvers += "! cl retains its shifted lower bound: caller al(k) is callee cl(k+1).\n"
solvers += solver("tridi2n") + "\n" + solver("tridin_ysu")
solvers += "\n! Original row solvers retained unchanged for reference.\n"

result = original.replace(run, wrapper + col + solvers)
result = result.replace("public:: bl_ysu_run,     &", "public:: bl_ysu_run,     &\n          bl_ysu_col,     &")
# Exit before incrementing beyond kte; no dependence on short-circuit evaluation.
old = "         k = k+1\n      enddo\n      !tkeeps"
new = "         if (k .ge. kte) exit ! upper bound for the lowest-500-m search\n" + old
assert result.count(old) == 1
result = result.replace(old, new)
SOURCE.write_text(result)

ref = re.sub(r"\bbl_ysu_run\b", "bl_ysu_run_ref", original)
ref = re.sub(r"\bbl_ysu\b", "bl_ysu_ref", ref)
ref = ref.replace("'bl_ysu_run_ref OK'", "'bl_ysu_run OK'")
(HERE / "bl_ysu_ref.F90").write_text(ref)

audit = ["| Local | Original bounds | Column bounds | Converted |", "|---|---|---|---|"]
for name in locals_2d:
    dims = metadata[name]["dims"]
    audit.append(f"| `{name}` | `({','.join(dims)})` | `({dims[1]})` | ✓ |")
(HERE / "locals_audit.md").write_text("\n".join(audit) + "\n")
print(f"Converted {len(locals_2d)} horizontal-by-level locals and {len(optionals)} optional arguments.")
