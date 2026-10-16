#!/bin/bash
# make_nml.sh MODE FDDA TARGET OUT
#   MODE  s3 = 3 steps, history every step (first-call nudging tendencies); h6 = 6 h, hourly history;
#         p30 = 30 steps (1080 s), history only at 0 h (profiling)
#   FDDA  0 = off; 1 = analysis (grid) nudging, guv = gt = gq = 3e-4 (WRF user-guide value); 2 = spectral nudging with the &fdda block of the source namelist
#         (/glade/derecho/scratch/leihuang/conus/ec-earth3/F/real/2030/namelist.input)
#   TARGET gpu (4x2, quilt line kept for wrf_quilt_setup) | cpu (nproc -1, no quilt)
# Base: the EC-Earth3 6 km GPU case namelist. Fixed dt 36 s (adaptive off), no restart, nudging tendencies added to history.
set -euo pipefail
MODE=$1 FDDA=$2 TARGET=$3 OUT=$4
BASE=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_ecearth3_2030_6km_30d_derecho_8a100/namelist.input
case $MODE in
  s3) RUN='s/^ run_hours .*/ run_hours                           = 0,/; s/^ run_seconds .*/ run_seconds                         = 108,/'
      HIST='s/^ history_interval .*/ history_interval_s                  = 36,/; s/^ frames_per_outfile .*/ frames_per_outfile                  = 10,/' ;;
  h6) RUN='s/^ run_hours .*/ run_hours                           = 6,/'
      HIST='s/^ history_interval .*/ history_interval                    = 60,/; s/^ frames_per_outfile .*/ frames_per_outfile                  = 7,/' ;;
  p30) RUN='s/^ run_hours .*/ run_hours                           = 0,/; s/^ run_seconds .*/ run_seconds                         = 1080,/'
      HIST='s/^ history_interval .*/ history_interval                    = 600,/; s/^ frames_per_outfile .*/ frames_per_outfile                  = 1,/' ;;
  *) echo "bad MODE $MODE" >&2; exit 1 ;;
esac
sed -e 's/^ run_days .*/ run_days                            = 0,/' -e "$RUN" -e "$HIST" \
    -e 's/^ end_day .*/ end_day                             = 01,/' -e 's/^ end_hour .*/ end_hour                            = 06,/' \
    -e 's/^ use_adaptive_time_step .*/ use_adaptive_time_step              = .false./' \
    -e 's/^ time_step  .*/ time_step                           = 36,/' \
    -e "s/^ \&time_control/ \&time_control\n iofields_filename                   = 'fdda_iofields.txt',/" \
    "$BASE" > "$OUT"
if [[ $FDDA == 1 ]]; then
  python3 -I - "$OUT" <<'PY1'
import sys
p=sys.argv[1]; s=open(p).read()
old=" &fdda\n grid_fdda                           = 0\n /"
new=""" &fdda
 grid_fdda                           = 1
 gfdda_inname                        = "wrffdda_d<domain>"
 gfdda_interval_m                    = 360,
 gfdda_end_h                         = 4800000,
 io_form_gfdda                       = 2
 fgdt                                = 0,
 if_no_pbl_nudging_uv                = 1
 if_no_pbl_nudging_t                 = 1
 if_no_pbl_nudging_q                 = 1
 if_zfac_uv                          = 0
 if_zfac_t                           = 0
 if_zfac_q                           = 0
 guv                                 = 0.0003
 gt                                  = 0.0003
 gq                                  = 0.0003
 if_ramping                          = 0
 /"""
assert s.count(old)==1, 'fdda block not found'
open(p,'w').write(s.replace(old,new))
PY1
fi
if [[ $FDDA == 2 ]]; then
  python3 -I - "$OUT" <<'PY'
import sys
p=sys.argv[1]; s=open(p).read()
old=" &fdda\n grid_fdda                           = 0\n /"
new=""" &fdda
 grid_fdda                           = 2
 gfdda_inname                        = "wrffdda_d<domain>"
 gfdda_interval_m                    = 360,
 gfdda_end_h                         = 4800000,
 io_form_gfdda                       = 2
 fgdt                                = 0,
 if_no_pbl_nudging_uv                = 1
 if_no_pbl_nudging_t                 = 1
 if_no_pbl_nudging_q                 = 1
 if_no_pbl_nudging_ph                = 1
 if_zfac_uv                          = 0
 if_zfac_t                           = 0
 if_zfac_q                           = 0
 guv                                 = 0.00003
 gt                                  = 0.00003
 gq                                  = 0.0
 gph                                 = 0.0
 xwavenum                            = 4
 ywavenum                            = 3
 /"""
assert s.count(old)==1, 'fdda block not found'
open(p,'w').write(s.replace(old,new))
PY
fi
if [[ $TARGET == cpu ]]; then
  sed -i -e 's/^\( nproc_x *= \).*/\1-1,/' -e 's/^\( nproc_y *= \).*/\1-1,/' -e 's/^ nio_tasks_per_group = .*/ nio_tasks_per_group = 0,/' "$OUT"
fi
echo '+:h:0:RUNDGDTEN,RVNDGDTEN,RTHNDGDTEN,RQVNDGDTEN' > "$(dirname "$OUT")/fdda_iofields.txt"
