#!/usr/bin/env bash
# Create the parameter-tuning report of the website: the segmentation of the coala
# image with 3456 combinations of parameters.
#
# usage: parameter-tuning.sh <page> [results]
#
#   page      folder of the report in the website repository:
#             content/papers/graph-flow/reports/parameter-tuning
#   results   folder for all the results, default: output/<version>
#
# Environment:
#   JOBS      segmentations to compute at the same time
#
# The parameters are in lab/experiments/seg/coala of graph-flow. Build the version first:
#
#   dev/docker/build.sh v0.2.10
#
# The full grid takes several hours. It continues where it stopped if the script runs
# again. Use another results folder for another version.

set -e

SCRIPT_PATH="$( cd "$(dirname "${BASH_SOURCE[0]}")" && pwd )"
PROJECT_PATH="$( cd "${SCRIPT_PATH}/../.." && pwd )"

VERSION="v0.2.10"
PROGRAM="${PROJECT_PATH}/install/docker/${VERSION}/bin/gf-segmentation"
EXPERIMENT="${PROJECT_PATH}/ext-projects/source/docker/${VERSION}/graph-flow/lab/experiments/seg/coala"
PAGE="$(realpath "${1:?usage: parameter-tuning.sh <page> [results]}")"
RESULTS="$(realpath -m "${2:-${SCRIPT_PATH}/output/${VERSION}}")"
JOBS="${JOBS:-$(( ($(nproc) + 1) / 2 ))}"

mkdir -p "${RESULTS}"
python3 "${SCRIPT_PATH}/run-grid.py" "${PROGRAM}" "${EXPERIMENT}" "${RESULTS}" "${JOBS}" > "${RESULTS}/log.txt"
python3 "${SCRIPT_PATH}/build-website-report.py" "${RESULTS}" "${PAGE}"
