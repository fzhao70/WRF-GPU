DEFBIN=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase22_land_performance_20261003/05_noahmp_fundamental/track/bin/instr/wrf.exe
BINS="nm=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase22_land_performance_20261003/05_noahmp_fundamental/track_nm/bin/nm/wrf.exe"
MIN=6
GRIDS="coast_5km:0 coast_2.5km:1"
CONFIGS="base:NMP_NOUPDOUT=1 nm:BIN=nm,NMP_NOUPDOUT=1 base2:NMP_NOUPDOUT=1 nm2:BIN=nm,NMP_NOUPDOUT=1 nms2:BIN=nm,NMP_NOUPDOUT=1,NMP_SPLIT=2 nmsort1:BIN=nm,NMP_NOUPDOUT=1,NMP_SORT=1 nmsweep:BIN=nm,NMP_NOUPDOUT=1,NMP_SWEEP_STEP=5"
