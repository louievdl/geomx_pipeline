#!/usr/bin/env bash

set -euo pipefail

usage() {
  cat >&2 <<'USAGE'
Usage:
  geomx_dcc_ppln.sh CONFIG_FILE

Run this launcher from the GeoMx project directory. CONFIG_FILE may be absolute
or relative to that directory. The launcher submits geomx_dcc_dge.sh to Slurm
and prints the returned job ID.
USAGE
}

if (( $# != 1 )); then
  usage
  exit 64
fi

PROJECT_DIR=$(pwd -P)
PIPELINE_SCRIPT_DIR=$(
  realpath "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
)
PIPELINE_PARENT_DIR=$(realpath "${PIPELINE_SCRIPT_DIR}/../..")
IMAGE_PATH="${PIPELINE_PARENT_DIR}/images/louievdl_rstudio_450l.sif"
R_LIBPATHS="${PIPELINE_PARENT_DIR}/R4.5s"
RUN_SCRIPT="${PIPELINE_SCRIPT_DIR}/geomx_dcc_dge.sh"
CONFIG_ARGUMENT=$1

if [[ "$CONFIG_ARGUMENT" = /* ]]; then
  CONFIG_FULL_PATH=$CONFIG_ARGUMENT
else
  CONFIG_FULL_PATH="${PROJECT_DIR}/${CONFIG_ARGUMENT}"
fi

# Resolve existing paths to remove symbolic links and relative components while
# retaining the original project-directory calling convention.
if [[ ! -f "$CONFIG_FULL_PATH" ]]; then
  printf 'Configuration file does not exist: %s\n' "$CONFIG_FULL_PATH" >&2
  exit 66
fi
CONFIG_FULL_PATH=$(realpath "$CONFIG_FULL_PATH")

for required_path in \
  "$PIPELINE_SCRIPT_DIR" \
  "$PIPELINE_PARENT_DIR" \
  "$IMAGE_PATH" \
  "$R_LIBPATHS" \
  "$RUN_SCRIPT"
do
  if [[ ! -e "$required_path" ]]; then
    printf 'Required pipeline resource does not exist: %s\n' "$required_path" >&2
    exit 66
  fi
done

if ! command -v sbatch >/dev/null 2>&1; then
  printf 'The Slurm sbatch command is unavailable in the current environment.\n' >&2
  exit 69
fi

printf 'Project directory: %s\n' "$PROJECT_DIR"
printf 'Configuration: %s\n' "$CONFIG_FULL_PATH"
printf 'Pipeline scripts: %s\n' "$PIPELINE_SCRIPT_DIR"
printf 'Container image: %s\n' "$IMAGE_PATH"
printf 'Additional R library: %s\n' "$R_LIBPATHS"
printf 'Submitting GeoMx DCC analysis...\n'

DCC_JOB_ID=$(
  sbatch \
    --parsable \
    "$RUN_SCRIPT" \
    "$CONFIG_FULL_PATH" \
    "$PROJECT_DIR" \
    "$PIPELINE_SCRIPT_DIR" \
    "$IMAGE_PATH" \
    "$R_LIBPATHS"
)

# Some Slurm installations return jobid;cluster when --parsable is used. Retain
# the complete submission token for auditability and expose the numeric job ID
# separately in the completion message.
if [[ -z "$DCC_JOB_ID" ]]; then
  printf 'Slurm accepted no job identifier for the GeoMx submission.\n' >&2
  exit 74
fi
DCC_JOB_NUMBER=${DCC_JOB_ID%%;*}
if [[ ! "$DCC_JOB_NUMBER" =~ ^[0-9]+$ ]]; then
  printf 'Unexpected response from sbatch --parsable: %s\n' "$DCC_JOB_ID" >&2
  exit 74
fi

printf 'GeoMx DCC analysis submitted successfully as Slurm job %s.\n' "$DCC_JOB_NUMBER"
