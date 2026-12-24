#!/usr/bin/env bash
# Create the parameter-tuning report of the website: the segmentation of the coala
# image with 3456 combinations of parameters.
#
# usage: parameter-tuning.sh [output-folder]    (default: output/parameter-tuning)
#
# The parameters are in lab/experiments/seg/coala of graph-flow. The version below is
# the code of June 2023, when the report was made. Later versions give other
# segmentations. Build it first:
#
#   dev/docker/build.sh e1d0d69

set -e

SCRIPT_PATH="$( cd "$(dirname "${BASH_SOURCE[0]}")" && pwd )"
PROJECT_PATH="$( cd "${SCRIPT_PATH}/../.." && pwd )"

VERSION="e1d0d69"
APPS="${PROJECT_PATH}/install/docker/${VERSION}/bin"
EXPERIMENT="${PROJECT_PATH}/ext-projects/source/docker/${VERSION}/graph-flow/lab/experiments/seg/coala"
OUTPUT_FOLDER="$(realpath -m "${1:-${SCRIPT_PATH}/output/parameter-tuning}")"

mkdir -p "${OUTPUT_FOLDER}"
python3 "${EXPERIMENT}/instance-generator/generator.py" \
  "${APPS}/gf-segmentation" "${APPS}/summary-flow" "${EXPERIMENT}" "${OUTPUT_FOLDER}"

mv "${EXPERIMENT}/seeds.png" "${EXPERIMENT}/gc-seg.png" "${OUTPUT_FOLDER}"
mv "${OUTPUT_FOLDER}/report.html" "${OUTPUT_FOLDER}/index.html"
