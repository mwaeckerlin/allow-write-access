#!/usr/bin/env bash
# Runs a check script against an image built for this checkout alone.
#
# The checks of the image (image contract, configuration validation) inspect and
# run the image they get. The product tag, such as mwaeckerlin/allow-write-access, is shared by
# every checkout and every build on this machine, so another build could replace
# it between the build and the check. This script builds the Dockerfile of the
# checkout under a private tag, hands that tag to the check script as its
# argument, and removes the tag afterwards. The production build for the
# publication (`npm run build`) is not touched.
#
# Usage: tests/with-image.sh <image> <check script>

set -uo pipefail
cd "$(dirname "$0")/.."

IMAGE="${1:?usage: tests/with-image.sh <image> <check script>}"
SCRIPT="${2:?usage: tests/with-image.sh <image> <check script>}"

# the lock of the e2e runner of this checkout, held from the build until the
# tag is removed, so no e2e run and no other check of this checkout overlaps
source tests/stack.sh
stack_use allow-write-access-e2e
TAG="${IMAGE}:check-${E2E_OWNER}"

docker build --tag "${TAG}" . || exit 1
bash "${SCRIPT}" "${TAG}"
STATUS=$?
if ! docker image rm "${TAG}" > /dev/null; then
    echo "FAIL  the image ${TAG} could not be removed" >&2
    [[ ${STATUS} -ne 0 ]] || STATUS=1
fi
exit "${STATUS}"
