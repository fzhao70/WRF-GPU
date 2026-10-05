#!/bin/bash
r=${PALS_LOCAL_RANKID:-0}
export CUDA_VISIBLE_DEVICES=$(nvidia-smi --query-gpu=uuid --format=csv,noheader | sed -n "$((r % 4 + 1))p")
exec "$@"
