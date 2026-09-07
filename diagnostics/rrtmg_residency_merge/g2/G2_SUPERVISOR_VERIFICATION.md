# G2 — supervisor verification, and which binaries R5 must use

2026-09-07.  Companion to `G2_RESULTS.md` (produced by the implementer).  Re-run
independently by the supervising session against the artifacts, not against the report.

## 1. Two comparisons, and why only the second is the gate

**(a) Two independent full builds** — jobs 5846345 (H, `3cad70d`) and 5846346 (G, `a7e95a5`):

| comparison | members differing |
|---|---:|
| raw object bytes | **745 of 745** |
| ELF `.text` | **3** |

The three are exactly `module_ra_rrtmg_lw.o`, `module_ra_rrtmg_sw.o`,
`module_radiation_driver.o`; membership and order are identical (745/745).

**This is the trap the plan names.**  nvfortran embeds a module-consistency hash derived
from every `USE`d module's interface, and Noah-MP's 161 new modules are in that graph now,
so every member's bytes move.  Compared as objects, G2 reads as a total failure.  Compared
as `.text`, exactly the three intended objects differ and the other 742 are provably
identical code.

But two full builds do **not** establish the gate's link discipline, and their binaries also
differ by embedded tree paths.  So (a) is a diagnostic, not the gate.

**(b) The controlled relink** — the gate.  Arm H's archive frozen at mode 0444 as the common
base; arm G's three objects swapped in with exactly one `ar r` and one `ranlib`; both arms
linked with a command asserted byte-identical apart from `-o`.  Independently re-verified
here:

| check | result |
|---|---|
| H's link archive byte-identical to the immutable archive | **True** |
| member count / names / order vs immutable | 745 / 745, **identical** |
| members differing by **raw bytes** | **3** |
| members differing by **`.text`** | **3** |
| the three are the expected set | **True** |
| swapped members' `.text` equals arm G's tree objects | **True** |
| `ar` / `ranlib` during preparation | 1 / 1 |
| `ar` / `ranlib` during the links themselves | **0 / 0** |
| compiles during link, `.o`/`.mod` changes | **none** |
| link commands identical except `-o` | **True** |
| relinked H vs G sha256 | **differ** (a match would mean the swap did nothing) |

Note the improvement over (a): in the relinked pair only **3** members differ by *raw bytes*,
not 745, because the other 742 are literally the same bytes carried from the frozen archive.
That is the strongest available form of "the arms differ in exactly three objects".

## 2. Relinked binaries do NOT match the full builds — expected, and recorded

| arm | full build | controlled relink | match |
|---|---|---|---|
| H | `1bf08dc2b4cbad8ec2f7d77177cf4cd72942701b2891a150034525b782e22b2d` | `92b401f5d6d42a432a7118f47fc55040c525ddf5e97f3ff336a250c2ab327373` | no |
| G | `eaa921035c65a84ef7834e950140dfe5b9f5b8d7f1cb4da261b317fb891a30f8` | `673cd431df64511db92e5065259c5949e00c3f1828f751e5062b6ee1ab0c8b17` | no |

This was deliberately reported and **not** asserted.  The relink runs in a different
directory from the original build, and absolute tree paths are embedded in the objects and
link line, so a byte-identical binary was never expected.  It is informative, not a failure.

## 3. Consequence for R5 — do not get this wrong

**R5 must run the RELINKED binaries, not the full-build ones:**

    H = <scratch>/rrtmg-g2-relink.oyk954qv/H/wrf.exe   92b401f5...
    G = <scratch>/rrtmg-g2-relink.oyk954qv/G/wrf.exe   673cd431...

Only that pair is known to differ in exactly three objects and nothing else.  The two
full-build binaries differ additionally by embedded tree paths, so any output difference
between them could not be attributed to ABC23.

**Both arms must also share ONE `ideal.exe`** — arm H's
(`c4d56a4a77b14f7c3c6b1919a6e2b636615622c5bd6e589210b6cad0b833ae41`).  `ideal.exe` writes
`wrfinput_d01`; using a per-arm `ideal.exe` would let the two arms start from different
initial conditions and would confound every field comparison.  ABC23 touches only radiation
code that `ideal.exe` does not execute, so a shared initial state is both safe and required.

## 4. Honest limitation

The implementer's first attempt aborted before linking on an over-strict member-uniqueness
assertion; it was corrected to preserve the baseline's duplicate `track_driver.o` entries,
matching the house harness `w7_gates/run_g2.py`, which documents the same duplicate.  The
passing run reported here made 1 `ar` + 1 `ranlib`; across both attempts 2 each, all in
archive preparation and none during any link.
