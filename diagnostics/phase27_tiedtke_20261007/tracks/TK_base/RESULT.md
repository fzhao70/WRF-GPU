# TK_base result (2026-10-07)

Details: `BASE_GATES.md` (Task A), `HARNESS.md` (Task B).

## Task A: base gates (base/bin b51ea44d, RUNSEC=600, HIST=40, 15 steps)

* Script: `gate_tk.pbs` = infra/gate.pbs + IOFIELDS
  (`RAINCV/PRATEC/RTHCUTEN/RQVCUTEN/RQCCUTEN/RQICUTEN/RUCUTEN/RVCUTEN`; R*CUTEN and RAINCV are not in the default history).
  The port must use the same script and IOFIELDS.
* Jobs: 7755435 (tk_ocean_base, _rep, nocu_ocean_base); 7755436 (tk_coast_base, _rep);
  7755437 (tk_moist_{ocean,coast}_base, tk_wet_{ocean,coast}_base). Outputs: `gates/<job>/<label>/`.
* Repeat identity: ocean and coast both have byte-identical files (GATE PASS).
* Tiedtke vs cu_physics=0 on dry ocean: output differs (QVAPOR 29786145 points in file 1). RQVCUTEN is non-zero in all 62001
  columns every frame, with no rain and no RTH/RU/RV tendency. Cause: the q/(1+q) round trip in tiecnv, so the dry gates exercise every column.
* Firing (RAINCV>0 columns per frame, frames 1-15): dry 0; moist ocean 0 (but RTHCUTEN in 6187-11018 columns from frame 2);
  moist coast 0 at frame 1, then 61-906; wet ocean 0 at frame 1, then 2807-21003; wet coast 2416 at frame 1, then 26051-42889.
  Max RAINCV: wet coast 1.714 mm (frame 2).
* Moist/wet cross-job check: the instrumented build (3b5ea787, job 7755683) is byte identical to 7755437 on all 4 cases.

## Task B: row-coupling harness (wet/moist x ocean/coast, steps 1 2 3 5 10 15 = 24 case-steps)

* Fidelity: the harness row call with the production object reproduces the WRF-dumped outputs bitwise (0 of 62001 columns differ) in
  all 24 case-steps.
* Row (lq=ite-its+1) vs per-column (lq=1): 0 columns differ at step 1 and in both moist cases at all steps. On wet inputs: wet_coast
  79 (s2), 0 (s3, s5, s10), 10 (s15); wet_ocean 210 (s2), 762 (s3), 61 (s5), 77 (s10), 115 (s15). The differences are convection
  on/off, so ULP is 0.5e9-1.7e9 (e.g. wet_coast s2: RAINCV 62 pts, max 1029550900 ULP).
* Attribution: 100% line 959. Every differing column had no convection after its own first ascent, sat in a row with icum>0, and
  started mid-level convection (ktype 3) in the second ascent. Removing the 959 coupling inside the row call (`d959`) gives 0 differing
  columns. Removing the cuflx row-min (`dflx`) changes nothing (0 columns), and so does removing all is/isum early exits (`noexit`).
* For the port: split K1 / row any(ldcum after 1st cuasc) / K2. The min(kctop) split is not needed.
