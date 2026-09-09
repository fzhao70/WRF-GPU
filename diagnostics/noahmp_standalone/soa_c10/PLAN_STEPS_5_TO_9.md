# Noah-MP AoS -> SoA conversion: plan for step 5 (finish) and steps 6-9 (arrays)

Written 2026-08-30. Audience: codex, implementing under Claude's verification.

## 0. HARD CONSTRAINT - USE THE EXISTING HARNESS, BUILD NO NEW ONE

Everything needed to build, run and gate a converted tree ALREADY EXISTS in
`/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10`.

For every step below you create exactly FOUR files, each a near-copy of the step-5 equivalent:

    generate_s<N>_<obj>.py     modelled on generate_s5_energy.py
    audit_s<N>_<obj>.py        modelled on audit_s5_energy.py
    build_s<N>.sh              COPY of build_s5.sh, changing ONLY the tree path and build dir
    run_s<N>.pbs               COPY of run_s5.pbs, changing ONLY the executable path,
                               the result dir, and the S<N>_ output-key prefix

You must NOT:
  - create a new CMake project, a new copy of `c0b_project/`, or a new `setup_*.sh`;
  - modify `c0b_project/` (it is already patched and gate-proven) unless a step below
    explicitly says so (only step 7 does);
  - invent a new baseline, a new comparison method, or a new PBS template;
  - change the run parameters. They are fixed for every gate:
        --columns 4096 --steps 30 --warmup-steps 3 --scenario mixed --stage 4
  - submit any PBS job. Claude submits and verifies every gate.

Baseline that every step must reproduce byte-for-byte:
    .../results/c9_maxregcount_gpu_5765421.casper-pbs/exactness_none.csv
    md5 d6d92ffb318070873bbe224f5bc9fe5c   size 74641117 bytes

Acceptance for codex on every step is the three login-node commands:
    python3 generate_s<N>_<obj>.py   -> exit 0
    python3 audit_s<N>_<obj>.py      -> exit 0, S<N>_AUDIT_STATUS=PASS
    ./build_s<N>.sh                  -> exit 0, builds ./.build_s<N>/noahmp_c6_gpu
Build with a SINGLE compile process - these run on a login node, never use parallel make.

---

## 1. State as of this plan

Converted and GPU-gated byte-identical: forcing (26 fields), biochem scalars (117),
config scalars (76), water scalars (190). Step 5 (energy scalars, 213) has passed its
generator/audit/build and awaits only its GPU gate.

Scalars done: 622 of 624 fields, ~2,689 edits. `GridIndexI`/`GridIndexJ` are permanently
excluded - they are the column index itself.

Remaining: the 160 ARRAY fields, ~46% of the column struct by bytes. Until they land,
`column_state` does not shrink meaningfully and no coalescing benefit has been tested.

### The two rules that came out of steps 1-5 - both are mandatory going forward

**Rule A - `soa_icol_` local capture.** Never subscript with
`noahmp%config%domain%GridIndexI` read live at the use site. In every procedure with >=1
converted reference:
```fortran
integer :: soa_icol_                                   ! with the other locals
soa_icol_ = noahmp%config%domain%GridIndexI            ! FIRST executable statement,
                                                       ! before any associate( block
```
and subscript with `(soa_icol_)`. REUSE it where an earlier step already declared it in the
same procedure - a second declaration breaks compilation, a second assignment fails the audit.
This exists because step 3 failed its gate three times (wrong column, undefined value, then a
segfault): `ConfigVarInitMod.F90:78` wipes `GridIndexI` mid-routine while 28 later lines kept
using it as a subscript.

**Rule B - the harness lives outside the tree.** `c0b_project/src/` is NOT part of the
generated tree, so the generator never sees it. Any object the harness touches needs a manual
fix there. This cost four gate runs on step 3. Current known harness references:
```
  StandaloneC6DriverMod.F90 : 12 config-array references
  noahmp_c6_gpu.F90         :  3 config-array references
```
biochem, water and energy have ZERO harness references. Config does - see step 7.

---

## 2. Step 5 - energy scalars (codex work COMPLETE)

Already generated, audited and built: 919 rewrites = 582 associate + 337 direct, 57 files,
57 procedures, `S5_AUDIT_STATUS=PASS`, `S5_BUILD_STATUS=PASS`.
Nothing further for codex. Claude verifies `s5_tree` independently and submits `run_s5.pbs`.

---

## 3. Steps 6-9 - the ARRAY fields

### 3.1 The trap that makes arrays different from scalars

A Fortran array SECTION resets the lower bound to 1. Verified on nvfortran 25.9:

| construct | lbound |
|---|---:|
| `associate(X => soa(icol,-2:0))` | **1** |
| `associate(Y => soa(icol,:))`    | **1** |
| original AoS `associate(Z => orig)` where `orig(-2:0)` | **-2** |

Noah-MP's snow arrays are `dimension(-2:0)` and are indexed with NEGATIVE subscripts. Rewriting
an array field the way scalars were rewritten would silently read the wrong element - no compile
error, no runtime error, wrong physics. This is the single most dangerous part of the whole
conversion.

### 3.2 The correct array transform - verified

Associating to the WHOLE rank-2 component PRESERVES bounds (measured: dim1 `1:ncol`,
dim2 `-2:0`). So:

  - associate header:  `X => noahmp%water%state%SnowIce`
                    -> `X => water_soa%state%SnowIce`          (whole component, NOT a section)
  - every BODY use of the alias gains the column index as its FIRST subscript:
        `X(LoopInd)`      -> `X(soa_icol_, LoopInd)`
        `X(-2:0)`         -> `X(soa_icol_, -2:0)`
        bare `X`          -> `X(soa_icol_, :)`        (whole-array use, e.g. `X = 0.0`)
        rank-3 `X(i,j,k)` -> `X(soa_icol_, i,j,k)`
  - direct (non-associate) references gain it the same way:
        `noahmp%water%state%SnowIce(k)` -> `water_soa%state%SnowIce(soa_icol_, k)`

Container ranks are already built and GPU-verified: SoA rank = original rank + 1, column index
first. water has 3 rank-3 fields (-> rank 4); energy has 8 rank-2 fields (-> rank 3); everything
else is rank 1 -> rank 2.

**This is why arrays need body rewrites and scalars did not.** Budget: 2,257 body uses.

### 3.3 Order and size - ascending risk

| step | object | array fields | ranks | assoc refs | direct refs | files | BODY uses |
|---:|---|---:|---|---:|---:|---:|---:|
| 6 | biochem | 12 | r1:12 | 12 | 12 | 2 | **18** |
| 7 | config | 5 | r1:5 | 67 | 14 | 53 | **343** |
| 8 | energy | 84 | r1:76, **r2:8** | 208 | 113 | 47 | **548** |
| 9 | water | 59 | r1:56, **r3:3** | 291 | 90 | 58 | **1348** |
|   | TOTAL | 160 | | 578 | 229 | | 2257 |

Counts measured against `s5_tree`. Re-measure against YOUR input tree before each step and
report any discrepancy rather than forcing these numbers.

Input/output chain: step 6 reads `s5_tree` -> `s6_tree`; step 7 reads `s6_tree` -> `s7_tree`;
step 8 `s7_tree` -> `s8_tree`; step 9 `s8_tree` -> `s9_tree`.

Step 6 is deliberately first: 12 fields, 2 files, 18 body uses. It is small enough to inspect by
hand and it validates the whole array machinery before the expensive steps.

### 3.4 Step 7 (config) has an extra, mandatory harness fix

`c0b_project/src/StandaloneC6DriverMod.F90` writes two config ARRAYS every timestep:
```fortran
noahmp%config%domain%ThicknessSnowSoilLayer(:) = undefined_real
noahmp%config%domain%DepthSnowSoilLayer(-2:4)  = io%ZSNSOXY(grid_i,-2:4,grid_j)
```
and `noahmp_c6_gpu.F90` has 3 more config-array references. After step 7 converts config arrays,
these harness writes would land in the now-unread AoS struct - exactly the failure that produced
`NOAHMP_STATUS code=401` in step 3.

In step 7 ONLY, also update those 15 harness references, MIRRORING rather than replacing, i.e.
keep the AoS assignment and add the SoA one beside it, as the existing config-scalar fix already
does in that file:
```fortran
noahmp%config%domain%DepthSnowSoilLayer(-2:4)          = io%ZSNSOXY(grid_i,-2:4,grid_j)
config_soa%domain%DepthSnowSoilLayer(grid_i,-2:4)      = io%ZSNSOXY(grid_i,-2:4,grid_j)
```
Mirroring keeps steps 1-6 buildable and reproducible from the same shared `c0b_project`.
This is the ONLY sanctioned modification to `c0b_project` in this plan.

### 3.5 Audit requirements - every array step

Beyond the checks the step-5 audit already performs, each array audit MUST verify:

  A. rewrite totals and the per-file direct distribution match the measured table;
  B. ZERO `noahmp%<obj>%<SUB>%<FIELD>` references to an ARRAY field remain;
  C. **bounds preservation**: every converted associate target is a WHOLE component
     (`=> <obj>_soa%SUB%FIELD`), never a section (`(soa_icol_, ...)` must NOT appear on the
     right-hand side of a `=>`). A section there is the silent-corruption bug;
  D. **body-rewrite completeness**: for every alias bound to a converted array field, every
     body use carries `soa_icol_` as its FIRST subscript. Count them and compare against the
     measured body-use total. Report any bare alias use you could not classify - DO NOT guess;
  E. Rule A holds: declarations == captures, capture is first executable statement;
  F. all PRIOR steps intact: `forcing_soa%`, `biochem_soa%`, `config_soa%`, `water_soa%`,
     `energy_soa%` counts unchanged from the input tree, and the 509 step-1/2 old-style
     `(noahmp%config%domain%GridIndexI)` subscripts still present;
  G. every unmodified file BYTE-IDENTICAL to its input-tree counterpart;
  H. the object's `*VarType.F90` and `NoahmpVarType.F90` byte-identical to the input tree;
  I. NEGATIVE CONTROL: revert exactly one rewrite, confirm the audit exits nonzero and names
     the file, restore byte-identically (verify SHA-256), and report what it printed while
     broken.

Check D is the one that matters most. A missed body rewrite compiles fine and reads the wrong
element; only the byte-identity gate or this check will catch it.

### 3.6 What "done" looks like

After step 9 passes its gate, all 784 fields are SoA, `column_state` holds only
`GridIndexI`/`GridIndexJ`, and the inter-thread stride drops from 9,208 bytes to a few bytes.
THAT is the first point at which a performance measurement is meaningful. Do not measure
throughput before then - the intermediate steps leave most of the struct AoS and will show
nothing.

Final measurement (Claude runs it, not codex): the accepted C8 protocol - strict stage 4, mixed
fixture, 3 repeats, at 8,192 and 131,072 columns, compared against the recorded baselines
(kernel 547,615 / 830,935 col-steps/s; end-to-end 504,891 / 767,700).
