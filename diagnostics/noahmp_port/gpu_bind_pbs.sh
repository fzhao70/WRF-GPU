#!/usr/bin/env bash
set -euo pipefail

# Select one device from the allocation already exposed by PBS.  Do not invent a
# physical GPU list: when CUDA_VISIBLE_DEVICES is absent, the scheduler/cgroup
# view is authoritative and the launched program should inherit it unchanged.
if [[ -z ${CUDA_VISIBLE_DEVICES:-} ]]; then
  exec "$@"
fi

IFS=',' read -r -a noahmp_visible_devices <<< "$CUDA_VISIBLE_DEVICES"
noahmp_local_rank=${OMPI_COMM_WORLD_LOCAL_RANK:-${PMI_LOCAL_RANK:-0}}

if (( ${#noahmp_visible_devices[@]} == 0 )); then
  echo "noahmp gpu bind: CUDA_VISIBLE_DEVICES contains no devices" >&2
  exit 1
fi
if [[ ! $noahmp_local_rank =~ ^[0-9]+$ ]]; then
  echo "noahmp gpu bind: invalid local rank: $noahmp_local_rank" >&2
  exit 1
fi

noahmp_device_index=$((noahmp_local_rank % ${#noahmp_visible_devices[@]}))
export CUDA_VISIBLE_DEVICES=${noahmp_visible_devices[$noahmp_device_index]}
exec "$@"
