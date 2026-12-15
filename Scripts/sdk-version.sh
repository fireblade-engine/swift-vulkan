#!/usr/bin/env bash
# Prints the SDK version A.B.C.D of the package: the numerically highest vulkan-sdk-A.B.C.D tag in upstream.json
# (the repos tag the SDK one by one, so the others may still be behind; Scripts/check-pins.sh reports that).
set -euo pipefail
jq -r '[.upstreams[].tag | select(startswith("vulkan-sdk-")) | ltrimstr("vulkan-sdk-") | split(".") | map(tonumber)] | max | map(tostring) | join(".")' upstream.json | tr -d '\r'
