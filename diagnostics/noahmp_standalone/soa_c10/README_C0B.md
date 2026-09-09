# C0B null-transform control

C0B builds the accepted, unconverted Noah-MP physics tree while also compiling,
allocating, and making the new SoA containers device-resident. The containers are
otherwise unused. A byte-identical output therefore shows that the measurement
harness and inactive SoA storage do not perturb the accepted computation.

From this directory, prepare and build the control on the login node:

```bash
./setup_c0b.sh
./build_c0b.sh
```

Then submit the GPU comparison job from this directory (do not run the executable
on a login node):

```bash
qsub run_c0b.pbs
```

The job compares its CSV byte-for-byte against
`$PROJ/results/c9_maxregcount_gpu_5765421.casper-pbs/exactness_none.csv`.
The exact accepted reference MD5 is `d6d92ffb318070873bbe224f5bc9fe5c`.
