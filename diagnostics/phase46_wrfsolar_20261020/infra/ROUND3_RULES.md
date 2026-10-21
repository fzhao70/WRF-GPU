# Round 3 rules (phase 46 tier-2 WRF-Solar, phase 47 remaining fire options), 2026-10-21

All of `PORT_RULES.md` (same folder) applies, with these changes:
- Trees: phase 47 -> `diagnostics/phase47_wrffire_20261020/tracks/OPT2/tree/WRFV4.8.0`;
  phase 46 -> `diagnostics/phase46_wrfsolar_20261020/tracks/T2/tree/WRFV4.8.0`. Both are copies of the accepted OPT
  trees (now the reference: `tracks/OPT/tree`). Edit only your assigned files; notes `tracks/<T>/notes/<AGENT>.md` +
  `<AGENT>.patch` (diff -u vs the OPT tree copy); compile-check dir `tracks/<T>/cc_<AGENT>/`.
- Gating (user decision 2026-10-21): GPU-vs-GPU gating is ACCEPTED for these schemes. Paths with the new option OFF
  must stay byte identical to OPT (statement-preserving, selectors only widen). With the option ON, the device path must
  be a statement-preserving copy of the host path; differences vs the host path may only come from device libm / FMA
  (document every transcendental and any reassociation you could not avoid).
- Upstream bugs: undefined behaviour (uninitialised reads, out-of-bounds) cannot be reproduced on the device. Fix it in
  BOTH host and device paths with the minimal intended-behaviour change, and list it in your notes as an upstream fix.
- No builds, no qsub (several agents share each tree) unless your brief says otherwise; give the lead the exact test
  (namelist settings, case, fields to compare).
