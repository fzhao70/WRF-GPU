# Probe results — both device paths observed, and the null control explained

2026-09-07.  Closes the gap `../R1_VERIFICATION.md` §3 recorded: the static checker only
*predicts* capability; the plan requires the predicates be **printed, not inferred**.

Probe binary (throwaway, arm G + two `wrf_message` calls, never a gated arm):
`wrf.exe` sha256 `523ca732e6453710d6d451d7d2424ab2e78ae43fb10e7260709d54aeaf9e412b`
built by job 5846017 from `/glade/derecho/scratch/fzhao/tmp/rrtmg-probe-build.5846017.casper-pbs.Ujgkmh`.

## 1. Results

All from the SAME binary.  Counts are lines across all ranks and both rsl streams;
16 = 4 ranks x 2 timesteps x 2 streams.

| fixture | radiation | job | RRTMG residency | Noah-MP | WRF |
|---|---|---|---|---|---|
| `combo_2x2` | on, residency valid | 5846348 | **SUPPORTED x16** | **CAPABLE x16** | COMPLETE |
| `null_rad_2x2` | off (lw=sw=0) | 5846348 | **ABSENT** | CAPABLE x16 | COMPLETE |
| `radon_icloud2` | on, `icloud=2` | 5846413 | UNSUPPORTED x16 | CAPABLE | COMPLETE |
| `radon_slope` | on, `slope_rad=1` | 5846413 | UNSUPPORTED x16 | CAPABLE | COMPLETE |
| `lw4_sw0` / `lw0_sw4` | one scheme off | 5846500 | UNSUPPORTED x8 | CAPABLE | **FAILED, expected** |

**The phase's central result is row 1.**  Noah-MP and ABC23 RRTMG residency are engaged
**simultaneously in one binary**, observed rather than predicted.  That configuration had
never been built or run before this phase.  In the log the RRTMG line immediately precedes
the Noah-MP line, matching the driver order in `dyn_em/module_first_rk_step_part1.F`
(radiation at :273, surface at :604).

Rows 3-4 are what make row 1 trustworthy: they prove the instrument reports **both**
outcomes.  A probe that can only ever print SUPPORTED would prove nothing.

Rows 5 abort in WRF's own namelist validation -- "You have selected a longwave radiation
option, but not a shortwave option" -- so mixed lw/sw is simply an invalid WRF
configuration.  They are throwaway diagnostics, not gate fixtures, and they still printed
before aborting, which is all they were for.

## 2. Why `null_rad` is ABSENT, and why that is the STRONGER null control

`phys/module_radiation_driver.F:1069`:

```fortran
   if (lw_physics .eq. 0 .and. sw_physics .eq. 0)         return
```

This sits AFTER `CALL wrf_debug (1, 'Top of Radiation Driver')` (:1066) and BEFORE the
residency guard (:1191).  With both schemes off the routine is entered, logs, and returns
without reaching any ABC23 code.

Verified, not assumed:
- with `debug_level=1`, `null_rad` prints `Top of Radiation Driver` **20 times** -- the
  routine IS entered every step -- while printing zero probe lines;
- the return needs **both** schemes zero.  `lw4_sw0` and `lw0_sw4` do NOT take it and DO
  reach the guard (UNSUPPORTED x8).  That was a stated prediction before the run;
- the line is byte-present exactly once in **both** arms (`3cad70d` and `a7e95a5`), so it
  cannot itself be an arm difference;
- independently, `null_rad`'s ACC trace contains **zero** lines from
  `module_radiation_driver` against **320** for `combo_2x2`.

**Consequence for G3.**  ABSENT does not mean "the guard evaluated false".  It means every
line ABC23 adds to the driver is **unreachable** in `null_rad`.  That is a stronger null
control than the plan asked for: the arms cannot differ there for want of executed code,
not merely for want of an enabled flag.

## 3. Correction to this session's own earlier claim

An earlier note in this packet's history predicted `null_rad` would print UNSUPPORTED, on
the stated ground that "radiation_driver is called with no radiation-off guard".  **That
was wrong.**  The early return at :1069 exists.  Four searches missed it because the source
spells it lowercase `return` while the search patterns were case-sensitive, and because a
single-statement `IF ... return` carries no `THEN` and so is invisible to an IF/ENDIF depth
parser.  Recorded here because the corrected mechanism, not the guess, is what licenses the
G3 null-control claim in §2.

## 4. Status

- R1 proof obligation: **MET** for `combo_2x2` and `null_rad_2x2`.
- Deferred per plan §7 and to be recorded as open in the R8 packet: `combo_1x2`, `night`.
- The probe binary and tree are retained but are NOT a gated arm and must never be
  substituted for one.  See `../R1_VERIFICATION.md` §3.
