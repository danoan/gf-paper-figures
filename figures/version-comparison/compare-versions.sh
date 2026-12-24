#!/usr/bin/env bash
# Compare the figures of the paper made with three versions of graph-flow and the
# published ones (2021). The page is output/index.html.
#
# usage: compare-versions.sh <coco-folder>    (see coco-experiment.sh)
#
# It needs the gf-paper repository next to this one. All the computations take
# several hours. They continue where they stopped if the script runs again.

set -eo pipefail

SCRIPT_PATH="$( cd "$(dirname "${BASH_SOURCE[0]}")" && pwd )"
PROJECT_PATH="$( cd "${SCRIPT_PATH}/../.." && pwd )"

COCO_DATA_DIR="$(realpath "${1:?usage: compare-versions.sh <coco-folder>}")"
OUTPUT_FOLDER="${SCRIPT_PATH}/output"
PAPER="${PROJECT_PATH}/../gf-paper"
PUBLISHED_COMMIT="b2ea77c" # last commit of gf-paper with the figures of 2021

# e1d0d69 is the last commit before the changes of v0.2.9
for VERSION in e1d0d69 v0.2.9 v0.2.10
do
  APPS="${PROJECT_PATH}/install/docker/${VERSION}/bin"
  [ -d "${APPS}" ] || "${PROJECT_PATH}/dev/docker/build.sh" "${VERSION}"
  GF_APPS="${APPS}" "${PROJECT_PATH}/figures/coco-experiment/coco-experiment.sh" \
    "${COCO_DATA_DIR}" val2017 "${OUTPUT_FOLDER}/${VERSION}/report"
done

GF_APPS="${PROJECT_PATH}/install/docker/v0.2.10/bin" "${SCRIPT_PATH}/shapes.sh" "${OUTPUT_FOLDER}/v0.2.10/shapes"

mkdir -p "${OUTPUT_FOLDER}/published"
git -C "${PAPER}" archive "${PUBLISHED_COMMIT}" figures | tar -x -C "${OUTPUT_FOLDER}/published" --strip-components=1

python3 "${SCRIPT_PATH}/comparison-page.py" "${OUTPUT_FOLDER}" "${SCRIPT_PATH}/published"
