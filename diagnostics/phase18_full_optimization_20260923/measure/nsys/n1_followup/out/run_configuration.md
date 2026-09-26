| Source | Line | Value |
| --- | --- | --- |
| namelist.output | 11025 | E_WE =         1000, |
| namelist.output | 11047 | E_SN =         1000, |
| namelist.output | 11069 | E_VERT =           60, |
| namelist.output | 11283 | NPROC_X =            2, |
| namelist.output | 11284 | NPROC_Y =            2, |
| namelist.output | 25515 | DIFF_OPT =            2, |
| namelist.output | 25537 | KM_OPT =            4, |
| namelist.output | 25785 | H_SCA_ADV_ORDER =            5, |
| namelist.output | 25796 | V_SCA_ADV_ORDER =            3, |
| namelist.output | 25818 | MOIST_ADV_OPT =            1, |
| namelist.output | 25862 | SCALAR_ADV_OPT =            1, |
| namelist.output | 26205 | SFS_OPT =            0, |
| namelist.output | 26216 | M_OPT =            0, |
| namelist.output | 26356 | POLAR =  F, |
| /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/configure.wrf | 172 | GPU_TARGET    =       -gpu=cuda12.9,cc80,lineinfo,mem:managed |
| /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/configure.wrf | 176 | GPU_TARGET    =       -gpu=cuda12.9,cc70,lineinfo,mem:managed |
| /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/configure.wrf | 180 | GPU_TARGET    =       -gpu=cuda12.9,cc70,cc80,lineinfo,mem:managed |
| /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/configure.wrf | 191 | FCOPTIM         =       -O2 $(GPU_TP) -acc=gpu $(GPU_TARGET) -Minfo=accel # arch selected by WRF_GPU_ARCH above # -Mfprelaxed |
