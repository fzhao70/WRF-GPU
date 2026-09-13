#!/usr/bin/env python3
"""Make auditable tracer probes and negative controls; never edit production."""
from pathlib import Path
import re
import sys


def replace_once(source, old, new):
    assert source.count(old) == 1, (old, source.count(old))
    return source.replace(old, new, 1)


def reference(source):
    for old, new, count in (("module_bl_ysu", "module_bl_ysu_ref", 2),
                            ("ysu", "ysu_ref", 3)):
        pattern = r"\b" + old + r"\b"
        replacement = new
        if old == "ysu":
            pattern = r"(?im)^(\s*(?:end\s+)?subroutine\s+|\s*public\s*::\s*)" + old + r"\b"
            replacement = r"\g<1>" + new
        source, actual = re.subn(pattern, replacement, source)
        assert actual == count, (old, actual)
    source = replace_once(source, " use bl_ysu\n", " use bl_ysu_ref\n")
    return replace_once(source, "      call bl_ysu_run(", "      call bl_ysu_run_ref(")


def tracer_probe(source, is_reference):
    """Expose ONLY the otherwise inaccessible local tracer input/output storage.

    Both probes use the same edits. All gathers, calls, arithmetic, flags,
    scatters, and uninitialized scratch remain exactly as in their source.
    The separate native calls in the driver still execute the unedited wrappers.
    """
    original = source
    changes = []
    module = "module_bl_ysu_ref" if is_reference else "module_bl_ysu"
    routine = "ysu_ref" if is_reference else "ysu"
    for old, new, count in ((module, module + "_tracers", 2),
                            (routine, routine + "_tracers", 3)):
        pattern = r"\b" + old + r"\b"
        replacement = new
        if old == routine:
            pattern = r"(?im)^(\s*(?:end\s+)?subroutine\s+|\s*public\s*::\s*)" + old + r"\b"
            replacement = r"\g<1>" + new
        source, actual = re.subn(pattern, replacement, source)
        assert actual == count, (old, actual)
        changes.append((new, old))
    edits = [
        ("                  errmsg,errflg                                                &",
         "                  errmsg,errflg,qmix,rqmixblten                              &"),
        ("   integer,  parameter :: nmix = 0", "   integer,  parameter :: nmix = 3"),
        ("dimension(ims:ime,kms:kme,jms:jme,nmix)::       qmix",
         "dimension(ims:ime,kms:kme,jms:jme,nmix), intent(in) :: qmix"),
        ("dimension(ims:ime,kms:kme,jms:jme,nmix):: rqmixblten",
         "dimension(ims:ime,kms:kme,jms:jme,nmix), intent(inout) :: rqmixblten"),
    ]
    for old, new in edits:
        source = replace_once(source, old, new)
    # Reversibility checks make any accidental extra edit a build failure.
    restored = source
    for old, new in reversed(edits):
        restored = replace_once(restored, new, old)
    for new, old in reversed(changes):
        restored = re.sub(r"\b" + new + r"\b", old, restored)
    assert restored == original, "tracer probe changed wrapper computations"
    return source


def mutate(source, mutant):
    start = source.index("   ! GPU path:")
    end = source.index("   ! Host fallback:", start)
    branch = source[start:end]
    edits = {
        "W1": ("u3d_col(k) = u3d(i,k,j)", "u3d_col(k) = u3d(i,k,j+1)"),
        "W2": ("exch_h(i,k,j) = exch_h_col(k)", "exch_h(i,k,j) = exch_m_col(k)"),
        "W3": ("do k = kts, kte+1\n            p3di_col(k) = p3di(i,k,j)",
               "do k = kts, kte\n            p3di_col(k) = p3di(i,k,j)"),
        "W4": ("            rqiblten_col(k) = 0.\n", ""),
    }
    old, new = edits[mutant]
    return source[:start] + replace_once(branch, old, new) + source[end:]


if __name__ == "__main__":
    oracle = Path(__file__).resolve().parent
    phys = oracle.parent
    mode, source_name, destination_name = sys.argv[1:]
    source_path = Path(source_name).resolve()
    destination = Path(destination_name).resolve()
    assert destination.is_relative_to(oracle / "tmp_wrap"), destination
    destination.mkdir(parents=True, exist_ok=True)
    source = source_path.read_text()
    ref = (oracle / "module_bl_ysu_ref.F").read_text()
    assert ref == reference((phys / "module_bl_ysu.F.pre-gpu").read_text()), \
        "reference wrapper differs by more than its four required identifiers"
    if mode == "probes":
        (destination / "module_bl_ysu_tracers.F").write_text(tracer_probe(source, False))
        (destination / "module_bl_ysu_ref_tracers.F").write_text(tracer_probe(ref, True))
    else:
        assert mode in ("W1", "W2", "W3", "W4"), mode
        assert source_path == phys / "module_bl_ysu.F", source_path
        (destination / "module_bl_ysu.F").write_text(mutate(source, mode))
