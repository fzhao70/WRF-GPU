W6c decision record, written before any perturbation control is executed.

Use the frozen W6 fixtures (128 columns, warm/mixed/snowy/patchy), forcing,
60-second timestep, and independent runs of 1, 2, 5, 10, 30, 100, 300 steps.
Reuse build_v1/nofma host port/common/reference archives and OracleOutputMod
object. Compile only a new observation/perturbation driver, with the same
-O3 -Mpreprocess -Mextend -Kieee -Mnofma host flags and no -acc. Run the same
executable separately for the baseline and each perturbed trajectory.

Inject NEAREST(value,+1) once after fixture initialization and before step 1.
Each fixture/run changes exactly one value, with no repeated injection:

* tv_s1: tvxy at source column 1, J=1 (warm thermal class).
* tv_s3: tvxy at source column 3, J=1 (shallow-snow thermal class in mixed).
* soil_s2: tslb at source column 2, soil layer 1, J=1 (frozen, snow-free class).
* soil_s4: tslb at source column 4, soil layer 1, J=1 (deep-snow class).

Source columns refer to the fixture's existing source_index. In patchy they
map to physical columns 1,65,33,97 respectively. All other fixtures use the
source column directly. These four choices cover the four thermal classes,
two state paths, and distinct spatial sites. No choice is selected by running
candidate perturbations. tvxy supplies vegetation temperature to canopy
energy; tslb supplies soil temperature to soil energy. The fully snowy fixture
can suppress the canopy path: retain any exact control results honestly.

Record each control separately and a pooled control envelope (maximum over
the four separate single-value choices and four fixtures, never a combined
multi-value perturbation). Reuse compare_w6b_steps.metrics/merge/classify:
endpoint E(n), cumulative C(n), independent absolute/relative maxima, bit
difference counts, full and late-half slopes, disjoint 100-step block peaks.
Classifications use the full 300 steps, not cumulative monotonicity.

Compare the W6b independent device envelope with each control and the pooled
control at every requested step count. Primary 300-step magnitude ratios are
C_device(300)/C_control(300), supplemented by endpoint and relative ratios.
Nonzero/zero is infinity; 0/0 is undefined (both exact), never silently 1.

Decision: ratios <=1 mean within the measured control magnitude; ratios >1
through 5 mean comparable in magnitude; ratios >5 mean materially larger.
Also flag every device-growing/control-bounded field, independent of ratio.
These labels are the requested diagnostic decision rule, not acceptance
tolerances. Report disagreements between magnitude and trend explicitly.
Conclude materially larger if the named worst fields exceed 5, or if device
growth is absent in the controls. Do not change fixtures, physics, flags or
the classification to alter the outcome.

Limits declared in advance: this uncoupled column experiment cannot infer
the spatial chaos of a coupled LES. A single impulse and device arithmetic
differences distributed across columns and repeated operations are different
injection supports. Failure to reproduce the device envelope is evidence
against the proposed single-ULP explanation for these controls; it does not
alone identify a source-code defect. Inspect and report existing arithmetic
mechanisms and all remaining causal uncertainty.

Verification: all seven independently executed runs must be binary prefixes
of their own 300-step run; baseline must match the retained W6b host outputs
and mapped input streams; step-1 input comparison must find exactly one
adjacent binary32 word and nothing else; all 21 forcing/time inputs must
match at all steps; all dispatches must complete and outputs must be finite.
Retain all old evidence, with byte hashes and verbatim carry-forward text.
