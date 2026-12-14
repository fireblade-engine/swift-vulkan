#!/usr/bin/env bash
# Prints the package's upstream MAJOR.MINOR.PATCH for the pinned vulkan-sdk-A.B.C.D tag: the SDK's fourth part is
# folded into the patch as C × 10 + D, so 1.4.363.0 gives 1.4.3630 and the release pipeline's × 100 + revision gives
# 1.4.363000 (a re-spin 1.4.363.1 releases as 1.4.363100).
set -euo pipefail
tag=$(jq -r .tag upstream.json)
[[ "$tag" =~ ^vulkan-sdk-([0-9]+)\.([0-9]+)\.([0-9]+)\.([0-9])$ ]] || { echo "error: tag '$tag' is not vulkan-sdk-A.B.C.D with D < 10" >&2; exit 1; }
echo "${BASH_REMATCH[1]}.${BASH_REMATCH[2]}.$((BASH_REMATCH[3] * 10 + BASH_REMATCH[4]))"
