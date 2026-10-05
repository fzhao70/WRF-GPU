DEFBIN=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase22_land_performance_20261003/05_noahmp_fundamental/track/bin/instr/wrf.exe
BINS="r128=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase22_land_performance_20261003/05_noahmp_fundamental/track_r128/bin/wrf.exe r64=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase22_land_performance_20261003/05_noahmp_fundamental/track_r64/bin/wrf.exe"
MIN=6
GRIDS="coast_5km:0 coast_2.5km:1"
CONFIGS="base:NMP_NOUPDOUT=1 r128:BIN=r128,NMP_NOUPDOUT=1 r64:BIN=r64,NMP_NOUPDOUT=1 r128s2:BIN=r128,NMP_NOUPDOUT=1,NMP_SPLIT=2 r64s2:BIN=r64,NMP_NOUPDOUT=1,NMP_SPLIT=2 base2:NMP_NOUPDOUT=1 r128b:BIN=r128,NMP_NOUPDOUT=1 r128sweep:BIN=r128,NMP_NOUPDOUT=1,NMP_SWEEP_STEP=5 r64sweep:BIN=r64,NMP_NOUPDOUT=1,NMP_SWEEP_STEP=5"
