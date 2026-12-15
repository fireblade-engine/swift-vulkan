#!/usr/bin/env bash
# Prints the package's upstream MAJOR.MINOR.PATCH for the SDK version of Scripts/sdk-version.sh (the highest
# vulkan-sdk-A.B.C.D pin): the SDK's fourth part is folded into the patch as C × 10 + D, so 1.4.363.0 gives 1.4.3630
# and the release pipeline's × 100 + revision gives 1.4.363000 (a re-spin 1.4.363.1 releases as 1.4.363100). The
# MoltenVK pin does not enter: a MoltenVK-only bump is the next revision of the same SDK version.
set -euo pipefail
version=$(bash "$(dirname "$0")/sdk-version.sh")
[[ "$version" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)\.([0-9])$ ]] || { echo "error: SDK version '$version' is not A.B.C.D with D < 10" >&2; exit 1; }
echo "${BASH_REMATCH[1]}.${BASH_REMATCH[2]}.$((BASH_REMATCH[3] * 10 + BASH_REMATCH[4]))"
