Submission 1 (`5904205.casper-pbs`) completed the candidate's exact SHA256
identity gate, with no KTS assertion and 120 NoahmpGpuRun launches on each
of four ranks. It then compiled the omitted-P8W(KTS+1) mutant, but stopped
before running it: an archive guard found differences in both wrapper and
IO-type objects relative to the candidate.

`mutant_IO_object_difference.json` identifies all IO-object section differences:
`.strtab`, debug sections/relocations, and compiler `.IPDINFO`. The `.text`
sections and every other section are equal. Recorded debug strings name the
different candidate and mutant build directories; a temporary symbol also differs.
This was an overstrict object-reproducibility assumption, not a failed model gate.
No timing run occurred in submission 1.

Submission 2 uses `relink_mutant.py` to copy the exact candidate IO object and
the already compiled mutant wrapper object into a fresh directory, replace
those two members in a fresh copy of the retained W8 archive, and relink.
It requires exactly one archive-member difference relative to the candidate:
`NoahmpWRFmainMod.o`. Member order and all other payload bytes must match.
The candidate binary and completed identity gate are reused with explicit
binary and history hash checks. No source change or weaker archive check is used.

Both versions of the mutant executable are explicitly labeled and retained
without execute permission after use. No existing binary is overwritten,
deleted, renamed, or moved.
