# Perturbation-growth CONTROL

Tests whether CPU-vs-GPU divergence at t=600s is chaotic amplification of
float32 round-off (harmless) or a real GPU defect. Perturb `T` in a COPY of
the CPU input by ~1 float32 ULP (relative ~1e-7), run the SAME CPU binary
600s, compare CPU-original vs CPU-perturbed with the SAME comparator/policy
used for CPU-vs-GPU. Decision: CPU-vs-CPU' ~= CPU-vs-GPU below -> chaos
fully explains it (no power to catch a port bug). CPU-vs-CPU' << CPU-vs-GPU
-> chaos does NOT explain the GPU differences.

Reference, CPU-vs-GPU @ t=600s: SWDOWN max_abs 1.260e+02 rmse 1.042e+01;
TSK max_abs 3.386e+00 rmse 1.682e-01; CLDFRA max_abs 1.000e+00 rmse 3.077e-03;
RTHRATEN max_abs 6.857e-04 rmse 4.789e-06; 61 failing variables.
Commands (PY=/glade/u/apps/opt/conda/envs/wrf_validate/bin/python3.10):
    $PY perturb_input.py --input ../results/input_job5695456/wrfinput_d01.integrated \
      --output ./wrfinput_d01.perturbed --seed 20260828 --report ./perturb_report.json
    qsub run_perturbed_cpu.pbs   # -> ./results_<PBSJOBID>/
    $PY ../compare_outputs.py --cpu-dir ../results/cpu_job5744803/run \
      --gpu-dir ./results_<PBSJOBID>/run --policy ../numerical_policy.pathA.json \
      --report ./compare_cpu_vs_cpuprime.json   # read variables[].max_abs/rmse
