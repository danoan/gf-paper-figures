#!/usr/bin/env bash
# Called by build.sh, in the container.
#   /source   graph-flow and magLac
#   /figures  this repository
#   /gf       output

set -e

# DGtal 1.1.0 draws the triangle of the paper wrongly. Use a corrected header.
PATCH=/tmp/patch
HEADER=DGtal/shapes/parametric/NGon2D.ih
mkdir -p "${PATCH}/$(dirname ${HEADER})"
cp "${DEPS_DIR}/include/${HEADER}" "${PATCH}/${HEADER}"
patch -s "${PATCH}/${HEADER}" /figures/dev/docker/NGon2D.patch

function run()
{
  "$@" > /gf/build.log 2>&1 || { grep -E "error|\*\*\*" /gf/build.log || tail -n 20 /gf/build.log; exit 1; }
}

# The build writes in the source folder
cp -r /source/graph-flow /tmp/graph-flow
mkdir -p /tmp/build && cd /tmp/build
run cmake /tmp/graph-flow \
  -DCMAKE_BUILD_TYPE=release \
  -DCMAKE_INSTALL_PREFIX=/gf \
  -DCMAKE_PREFIX_PATH="${DEPS_DIR}" \
  -DCMAKE_CXX_FLAGS="-I${PATCH}" \
  -DBOOST_INCLUDE_DIRS="${DEPS_DIR}/include/boost" \
  -DBOOST_LIBS_DIR="${DEPS_DIR}/lib" \
  -DUSE_REMOTE_REPOSITORIES=OFF \
  -DMAGLAC_INCLUDE_DIRS=/source/magLac/modules/core/include
run make -j4 install

rm -rf /gf/apps && mv /gf/bin /gf/apps

UTIL_APPS=/figures/figures/coco-experiment/util-apps
for SOURCE in exp-seg-mask/export-seg-mask correction-report/correction-report
do
  run g++ -std=c++17 -O2 -w "${UTIL_APPS}/${SOURCE}.cpp" -o "/gf/apps/$(basename ${SOURCE})" \
    -I/gf/include -I/source/magLac/modules/core/include -isystem "${DEPS_DIR}/include" -isystem "${DEPS_DIR}/include/boost" \
    -L/gf/lib -L"${DEPS_DIR}/lib" \
    -lgraph-flow-contour-correction -lgraph-flow-shape-evolution -lgraph-flow-io -lgraph-flow-core -lgraph-flow-utils \
    -lDGtal -lopencv_highgui -lopencv_imgcodecs -lopencv_imgproc -lopencv_core -lemon \
    -lboost_filesystem -lboost_system -lpthread
done
