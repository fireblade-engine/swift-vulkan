#!/usr/bin/env bash
# Checks out the sources of the pinned SDK into .upstream/src/<repo> (shallow): the Vulkan headers, volk and
# SPIRV-Reflect, each at the tag LunarG's manifest names for it (Scripts/sdk-manifest.sh).
#   usage: fetch-upstream.sh apple|linux|windows
set -euo pipefail
family="${1:?usage: fetch-upstream.sh apple|linux|windows}"
source "$(dirname "$0")/sdk-manifest.sh"
sdk_manifest_load "$family"
rm -rf .upstream/src && mkdir -p .upstream/src
for repository in https://github.com/KhronosGroup/Vulkan-Headers https://github.com/zeux/volk https://github.com/KhronosGroup/SPIRV-Reflect; do
  tag=$(sdk_repo_tag "$repository")
  dir=".upstream/src/$(basename "$repository")"
  mkdir -p "$dir"
  git -C "$dir" init -q
  # git has no retry of its own: try up to 3 times against transient network errors.
  for attempt in 1 2 3; do
    git -C "$dir" fetch -q --depth 1 "$repository" "refs/tags/$tag" && break
    [ "$attempt" -lt 3 ] || exit 1
    sleep $((attempt * 5))
  done
  git -C "$dir" checkout -q FETCH_HEAD
done
