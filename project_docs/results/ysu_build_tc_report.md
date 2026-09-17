1. Files created or modified

Complete absolute-path inventory: /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/ysu_build_tc_files.txt

Submission/removal history: /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/ysu_build_tc_removals.txt

Authored build script: /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/ysu_build_tc.pbs
Authored checks: /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/ysu_build_tc_check.py

4224 files created or modified, including generated build outputs and retained logs.
All protected sources, configure.wrf, test/, run/, oracle files and .pre-gpu backups remain unchanged.

Object files removed on attempts 2 and 4:
/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_bl_ysu.o
/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/physics_mmm/bl_ysu.o

Other explicitly authorized outputs removed on attempts 2 and 4:
/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_bl_ysu.f90
/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/physics_mmm/bl_ysu.tmp.f90
/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/main/wrf.exe
/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/main/ideal.exe

2. Run-directory namelist changes

Both /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/run_ysu_tc/namelist.input and /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/run_ysu_tc/attempt_5899644/namelist.input use:

```text
run_days = 0
run_minutes = 20
end_day = 1
end_minute = 20
history_interval = 20
```

All physics options and time_step=60 are unchanged. The requested integration was 20 steps / 1200 seconds.

3. Step 2 directive-liveness output (verbatim)

```text
PASS compile flags: module_bl_ysu.o
time mpif90 -o module_bl_ysu.o -c -O2 -tp=skylake -acc=gpu -gpu=cuda12.9,cc70,lineinfo,mem:managed -Minfo=accel  -w -Mfree -byteswapio    -I../dyn_em -module /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/main -I/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/external/esmf_time_f90  -I/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/main -I/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/external/io_netcdf -I/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/external/io_int -I/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/frame -I/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/share -I/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys -I/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/wrftladj -I/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/chem -I/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/inc -I/glade/u/apps/casper/25.10/spack/opt/spack/netcdf/4.9.3/nvhpc/25.9/ajfv/include  -r4 -i4  module_bl_ysu.f90
PASS compile flags: physics_mmm/bl_ysu.o
time mpif90 -o physics_mmm/bl_ysu.o -c -O2 -tp=skylake -acc=gpu -gpu=cuda12.9,cc70,lineinfo,mem:managed -Minfo=accel  -w -Mfree -byteswapio    -I../dyn_em -module /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/main -I/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/external/esmf_time_f90  -I/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/main -I/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/external/io_netcdf -I/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/external/io_int -I/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/frame -I/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/share -I/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys -I/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/wrftladj -I/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/chem -I/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/inc -I/glade/u/apps/casper/25.10/spack/opt/spack/netcdf/4.9.3/nvhpc/25.9/ajfv/include  -r4 -i4  physics_mmm/bl_ysu.tmp.f90
PASS sequential accelerator routine: bl_ysu_col
bl_ysu_col:
    313, Generating acc routine seq
PASS sequential accelerator routine: tridi2n_col
tridi2n_col:
   1540, Generating acc routine seq
PASS sequential accelerator routine: tridin_ysu_col
tridin_ysu_col:
   1606, Generating acc routine seq
PASS sequential accelerator routine: get_pblh
get_pblh:
   1824, Generating acc routine seq
PASS module_bl_ysu column kernel: collapse(2)
         Generating NVIDIA GPU code
        370, !$acc loop gang, vector(128) collapse(2) ! blockidx%x threadidx%x
        371,   ! blockidx%x threadidx%x collapsed
PASS no Accelerator restriction: module_bl_ysu.o
PASS no Accelerator restriction: physics_mmm/bl_ysu.o
ALL STEP 2 DIRECTIVE-LIVENESS ASSERTIONS PASSED
```

4. Step 4 device-launch evidence (verbatim)

```text
launch CUDA kernel  file=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_bl_ysu.f90 function=ysu line=364 device=0 threadid=1 num_gangs=313 num_workers=1 vector_length=128 grid=313 block=128
PASS YSU device launch notifications: 1
```

FAIL: The YSU kernel launched once, then failed at synchronization; no model step completed.
The exact runtime error was:

```text
Failing in Thread:1
Accelerator Fatal Error: call to cuStreamSynchronize returned error 719 (CUDA_ERROR_LAUNCH_FAILED): Launch failed (often invalid pointer dereference)
 File: /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_bl_ysu.f90
 Function: ysu:16
 Line: 454

```

The diagnostic reports the synchronization at the wrapper return (preprocessed line 454); it does not identify the faulting device instruction or establish its cause.
Only an initial-time wrfout file was written: /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/run_ysu_tc/attempt_5899644/wrfout_d01_2007-09-01_00:00:00.
There is no SUCCESS COMPLETE WRF message or final-step history.

5. Run node and GPU

hostname=casper36
0, Tesla V100-SXM2-32GB, GPU-ff46f738-51a2-cfd7-2163-45524f96ac82

The final job ran on casper36, not the degraded casper25.

6. Submissions

4 submissions used; no fifth submission.

1. 5899345.casper-pbs: exited 1 before compilation because the script compared casper25 with PBS's casper25.hpc.ucar.edu. Fixed by normalizing hostnames.
2. 5899389.casper-pbs: PBS exit -29, walltime 00:31:22. I had shortened the allocation to 30 minutes for scheduling; dependency regeneration required a broader rebuild. PBS refused to extend the running job. No severe compiler errors; completed objects were retained.
3. 5899462.casper-pbs: exited 1 after a successful build and Step 2, because ideal.exe could not load libnetcdf.so.22. Added the verified $NETCDF/lib64 directory alongside $NETCDF/lib; all ELF dependencies then resolved.
4. 5899644.casper-pbs: exited 1, walltime 00:03:51. Build, Step 2, and ideal.exe succeeded; wrf.exe failed on the first YSU launch with CUDA error 719.

7. Files left in place

1341 normal build intermediates were retained instead of allowing make to remove them; every absolute path is in /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/ysu_build_tc_retained_intermediates.txt.
All earlier attempt logs, generated sources, and run outputs were retained. No additional source file was selected for deletion.
