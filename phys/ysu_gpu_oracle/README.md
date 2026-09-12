# YSU column refactor oracle

From the WRF root:

```bash
bash phys/ysu_gpu_oracle/run_oracle.sh
bash phys/ysu_gpu_oracle/run_mutants.sh
```

Both scripts load `nvhpc/25.9`. Every compilation and link uses
`nvfortran -O0 -Mnofma -Kieee`. The kind-types copy also needs `-Mfree`
because its `.F` extension otherwise selects fixed source form. Builds and
compiler temporary files stay inside `ysu_gpu_oracle/tmp/`. Nothing is cleaned
up or deleted. The scripts reuse their build directories on later runs.

`bl_ysu_ref.F90` differs from the immutable backup only in the module and entry
point identifiers (including their documentation identifiers). The original
success message is retained. Private helper procedures need no renaming because
their module-qualified symbols differ. `ccpp_kind_types.F` is a byte-for-byte
copy of the production file; the default test uses its single-precision kind.

Backup SHA-256:
`15d76892fc6ffa5c9f8f7ebecfeb6eaa5c23d71b44e8c53a8832f49ff711ea7e`

Unmodified `phys/module_bl_ysu.F` SHA-256:
`46ad9d21ecc88461ec3fc06086f9cb25fdccf9fc0f9b8f122a0cc2ff7c92a662`

## Test data and comparisons

The driver uses 64 columns, 60 levels, 61 interfaces, and three tracers.
Its integer generator starts at `24681357` and uses
`seed = modulo(48271_int64*seed,2147483647_int64)`, with no compiler RNG.
Temperature decreases with height, interface pressure decreases exponentially,
and land/water columns each include stable and convective surface conditions.
Cloud liquid, cloud ice, radiative cooling, surface currents, topographic
corrections, and nonzero BEP forcing are included.

Each of the four cloud/topdown flag combinations runs 26 presence profiles:

1. All 23 optionals present, BEP disabled.
2. All optionals present, BEP enabled.
3. All optionals absent, BEP enabled (exercises its fallback).
4. Profiles 4 through 26 omit one optional at a time, with BEP enabled.

The omission order is `dusfc`, `dvsfc`, `dtsfc`, `dqsfc`, `uox`, `vox`, `ctopo`,
`ctopo2`, `a_u`, `a_v`, `a_t`, `a_q`, `a_e`, `b_u`, `b_v`, `b_t`, `b_q`, `b_e`,
`sfk`, `vlk`, `dlu`, `dlg`, `frcurb`. Unassociated pointer actual arguments
represent absent nonpointer optional dummies. Reference and new calls receive
separate, identical copies of all inputs and initial output storage.

Every output is checked, including tracer tendencies, optional surface flux
accumulations, error status, and every character in the success message.
Real values are transferred to integers of the same storage size before
comparison. Signed zeros differ; matching NaNs or infinities also fail.
Inactive cloud tendencies and absent output optionals retain finite sentinel
storage, which is compared as well. As in the surface-layer template, the column
cloud-tendency dummies have `intent(inout)` to preserve their untouched storage
through noncontiguous column temporaries when clouds are disabled. The public
row interface retains its original intents.

`nelem` and `ndiff` accumulate over all 26 profiles. `first_bad_index` is one-based
in that concatenation, with Fortran ordering (`i`, then `k`, then tracer), or zero
when there is no difference. The first mismatch also reports its profile and
local flat index on stderr. For example, a regular 64-by-60 output has 99,840
comparisons per section. The four `ORACLE: PASS` lines prove exact agreement for
this deterministic suite; they are not an exhaustive proof for every atmosphere.

## Negative controls

Mutations are applied only to copies under `tmp/M1`, `tmp/M2`, and `tmp/M3`:

- M1 changes the lower bound of the momentum BEP forcing loop from `kts` to
  `kts+1`. Its inputs are already initialized, so detection is deterministic.
- M2 negates `gamfac*hfx/cp` in the first `hgamt` computation.
- M3 swaps the adjacent `fk = ...` and `f2(n) = ...` statements that initialize
  back-substitution at the terminal level of `tridin_ysu_col`. The subsequent
  downward loop has only one assignment; its terminal initialization supplies
  the dependent pair. The mutant uses the previous level's reciprocal pivot.

Each build must run to an ordinary oracle failure (exit 1), with four
`ORACLE: FAIL` lines and no `ORACLE: PASS`. Compilation failures, crashes, and
surviving mutants do not count as successful controls. Full mutant output is
retained in each directory's `stdout.txt` and `stderr.txt`. The production
scheme's checksum must be unchanged after the controls.

## Structural audit and retained files

`locals_audit.md` lists all 56 converted horizontal-by-level locals: `zq` uses
`kms:kme`; the other 55 use `kts:kte`. Horizontal rank-one locals are scalars.
The tracer dimension remains in `qmix/qmixtnp`, since it is not horizontal.
The column solvers specialize the original calls' constant `nt=1` and retain
the shifted `cl(kts+1:kte+1)` dummy bounds. Their original row siblings are
unchanged. The only `get_pblh` change exits its first search before incrementing
`k` beyond `kte`.

`refactor_ysu.py` records the mechanical extraction and can reproduce the edited
scheme, reference copy, and local-variable table from the immutable backup.
It never writes the backup. No whole-row physics setup was needed. No OpenACC
directives were added, and `module_bl_ysu.F` was not edited.

The saved `oracle.stdout.txt` and `mutants.stdout.txt` contain the required runs;
their stderr files retain compiler/module diagnostics. `bounds.stdout.txt` and
`bounds.stderr.txt` record the additional passing run with `-Mbounds`, enabled
by `YSU_ORACLE_BOUNDS=1`. The final normal run restores the baseline build to
the required flags. All generated build artifacts and temporary mutant copies
are deliberately retained under `tmp/` in accordance with the no-deletion rule.
