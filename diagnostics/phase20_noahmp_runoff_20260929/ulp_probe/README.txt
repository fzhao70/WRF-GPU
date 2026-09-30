Host (nvfortran x86) vs A100 (CUDA) fp32 intrinsic probes, phase 20 (2026-09-29).
probe.log: each row compares the SAME expression on host and device (e.g. "exp_dbl" = device double exp
vs host double exp). It does NOT show that device double-then-round reproduces the host single-precision
intrinsic - that reading was wrong (see arg2.log).
arg2.log: host single intrinsic f(arg) vs device single f(arg) ("single-arg") and vs device double-then-round
("dble-arg"), for argument forms (a+b)/c, a*b, a-b, a; host with and without FMA. Neither device variant
matches the host (0.2-56% of inputs differ).
div.log: fp32 division and the SingleScatAlb expression (log done in double on both sides): 0 differences.
