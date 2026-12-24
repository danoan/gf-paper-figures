#!/usr/bin/env bash
# Create the shape flow and the no-neighborhood flow figures of the paper.
#
# usage: shapes.sh <output-folder>
#
#   GF_APPS   folder with the programs of dev/docker/build.sh
#   JOBS      flows to compute at the same time (default: 2, with 4 threads each)

set -eo pipefail

SCRIPT_PATH="$( cd "$(dirname "${BASH_SOURCE[0]}")" && pwd )"
PROJECT_PATH="$( cd "${SCRIPT_PATH}/../.." && pwd )"

export APPS="${GF_APPS:-${PROJECT_PATH}/install/docker/v0.2.10/bin}"
export FLOWS="$(realpath -m "${1:?usage: shapes.sh <output-folder>}")/flows"
FIGURES="$(dirname "${FLOWS}")"

function flow()
{
  SHAPE="${1}"
  OUTPUT="${FLOWS}/${2}"
  RADIUS="${3}"
  ALPHA="${4}"
  NEIGH_SIZE="${5}"
  SUMMARY_OPTIONS="${@:6}"

  [ -f "${OUTPUT}/summary.eps" ] && return
  echo "Shape flow: ${2}"
  mkdir -p "${OUTPUT}"
  "${APPS}/gf-shape-evolution" -S"${SHAPE}" -i500 -r"${RADIUS}" -h0.125 -a"${ALPHA}" -b1 -O2 -n4 -N"${NEIGH_SIZE}" -B30 -v5 -s "${OUTPUT}" > "${OUTPUT}/log.txt"
  "${APPS}/summary-flow" "${OUTPUT}" "${OUTPUT}/summary.eps" -j10 ${SUMMARY_OPTIONS} -e.png >> "${OUTPUT}/log.txt"
}
export -f flow

# The last options draw the circle of minimum elastica, of radius 1/sqrt(alpha)
for SHAPE in triangle square flower bean
do
  PARAMS="opt_band_2/neigh_size_2"
  echo "${SHAPE} ${SHAPE}/radius_16/${PARAMS}/len_pen_0.01562/gs_0.12500 16 0.015625 2 -c classic -r8 -h0.125"
  echo "${SHAPE} ${SHAPE}/radius_16/${PARAMS}/len_pen_0.00098/gs_0.12500 16 0.000977 2 -c classic -r32 -h0.125"
  echo "${SHAPE} ${SHAPE}/radius_5/${PARAMS}/len_pen_0.00098/gs_0.12500 5 0.000977 2 -c classic -r32 -h0.125"
  echo "${SHAPE} no-neighborhood-flow/${SHAPE} 16 0.015625 0"
done | xargs -P "${JOBS:-2}" -L1 bash -c 'set -eo pipefail; flow "$@"' _

# The plot scripts write next to themselves
mkdir -p "${FIGURES}/scripts/figures/shape-flow"
cp -r "${PROJECT_PATH}/plot-scripts" "${FIGURES}/scripts"
cp "${PROJECT_PATH}/figures/utils.sh" "${FIGURES}/scripts/figures"
cp "${PROJECT_PATH}"/figures/shape-flow/*.sh "${FIGURES}/scripts/figures/shape-flow"
for SCRIPT in select-summaries-r8 select-summaries-r32 build-plot-elastica build-plot-bars
do
  bash "${FIGURES}/scripts/figures/shape-flow/${SCRIPT}.sh" "${FLOWS}"
done
cp -r "${FIGURES}/scripts/figures/shape-flow/output/shape-flow" "${FIGURES}"

source "${PROJECT_PATH}/figures/utils.sh"
mkdir -p "${FIGURES}/no-neighborhood-flow"
for SHAPE in triangle square flower bean
do
  convert_to_png "${FLOWS}/no-neighborhood-flow/${SHAPE}/summary.eps" "${FIGURES}/no-neighborhood-flow/${SHAPE}.png"
done
