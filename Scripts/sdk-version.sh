#!/usr/bin/env bash
# Prints the SDK version A.B.C.D of the package: the tag of the LunarG SDK entry in upstream.json.
set -euo pipefail
jq -r '.upstreams[] | select(.repository == "https://vulkan.lunarg.com/sdk") | .tag' "$(dirname "$0")/../upstream.json" | tr -d '\r'
