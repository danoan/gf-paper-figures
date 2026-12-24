#!/usr/bin/env bash
# Build a version of graph-flow in Docker, with the tools of the COCO experiment.
#
# usage: build.sh [version]    tag or commit of graph-flow (default: v0.2.10)
#
# The programs are in install/docker/<version>/bin. They run in Docker, but take
# the paths of this computer, for files inside the parent folder of this
# repository (or inside $GF_MOUNT).

set -e

SCRIPT_PATH="$( cd "$(dirname "${BASH_SOURCE[0]}")" && pwd )"
PROJECT_PATH="$( cd "${SCRIPT_PATH}/../.." && pwd )"

VERSION="${1:-v0.2.10}"
IMAGE="danoan/graphflow@sha256:78e72c06fe9ed408257b282adf5f5e96c88061cf27b1492444b80269d9127dba" # v0.2.8.1

SOURCE="${PROJECT_PATH}/ext-projects/source/docker/${VERSION}"
INSTALL="${PROJECT_PATH}/install/docker/${VERSION}"

function get_source()
{
  if [ ! -d "${SOURCE}/graph-flow" ]
  then
    git clone -q https://github.com/danoan/graph-flow.git "${SOURCE}/graph-flow"
  fi
  git -C "${SOURCE}/graph-flow" checkout -q --detach "$(git -C "${SOURCE}/graph-flow" rev-parse -q --verify "refs/tags/${VERSION}^{commit}" || echo "${VERSION}")"

  # Used by the versions before v0.2.9
  if [ ! -d "${SOURCE}/magLac" ]
  then
    git -c advice.detachedHead=false clone -q -b v0.3 https://github.com/danoan/magLac.git "${SOURCE}/magLac"
  fi
}

function create_wrappers()
{
  mkdir -p "${INSTALL}/bin"
  for APP in $(ls "${INSTALL}/apps")
  do
    cat > "${INSTALL}/bin/${APP}" <<EOF
#!/usr/bin/env bash
MOUNT="\${GF_MOUNT:-$(dirname "${PROJECT_PATH}")}"
exec docker run --rm --network none --user "\$(id -u):\$(id -g)" \\
  -v "\${MOUNT}:\${MOUNT}" -v "${INSTALL}:/gf:ro" \\
  -e LD_LIBRARY_PATH=/gf/lib:/graph-flow/deps/lib \\
  --entrypoint "/gf/apps/${APP}" ${IMAGE} "\$@"
EOF
    chmod +x "${INSTALL}/bin/${APP}"
  done
}

get_source
mkdir -p "${INSTALL}"
docker run --rm --network none --user "$(id -u):$(id -g)" \
  -v "${SOURCE}:/source:ro" -v "${INSTALL}:/gf" -v "${PROJECT_PATH}:/figures:ro" \
  --entrypoint bash "${IMAGE}" /figures/dev/docker/build-in-container.sh
create_wrappers
echo "graph-flow ${VERSION} is in ${INSTALL}/bin"
