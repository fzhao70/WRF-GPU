# Optimisation-fix rules for phases 46-49 (2026-10-20)

All of `PORT_RULES.md` (same folder) applies, with these changes:
- Edit ONLY `diagnostics/phase4X_*/tracks/OPT/tree/WRFV4.8.0/` (a copy of the tested PORT tree) and only your
  assigned files. The PORT tree (`tracks/PORT/tree`) is now the reference: read it, diff against it, never write it.
- Notes: `tracks/OPT/notes/<AGENT>.md`; patch `tracks/OPT/notes/<AGENT>.patch` = `diff -u` vs the PORT tree copy.
  Compile-check dir: `tracks/OPT/cc_<AGENT>/`.
- Target: the profile's ranked candidate(s) you are assigned (`tracks/PORT/profile/PROFILE.md` of your phase).
  Default acceptance = wrfout (and hydro outputs) BYTE IDENTICAL to the PORT binary on the same case and
  decomposition, and for production files also byte identical to production configs. If a candidate cannot be byte
  identical, implement it behind nothing else, document exactly which expressions change, and say so.
- No builds, no qsub (several agents share each OPT tree); the lead builds and runs the A/B tests. Tell the lead in
  your notes exactly which namelist/case/arms exercise your change and what to compare.
