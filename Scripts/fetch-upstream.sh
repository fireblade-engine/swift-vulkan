#!/usr/bin/env bash
# Checks out the sources of the SDK version pinned in upstream.json into .upstream/src/<repo> (shallow): the Vulkan
# headers, volk and SPIRV-Reflect, which all tag every SDK release as vulkan-sdk-A.B.C.D.
set -euo pipefail
tag=$(jq -r .tag upstream.json)
rm -rf .upstream/src && mkdir -p .upstream/src
for repository in "$(jq -r .repository upstream.json)" https://github.com/zeux/volk https://github.com/KhronosGroup/SPIRV-Reflect; do
  dir=".upstream/src/$(basename "$repository")"
  mkdir -p "$dir"
  git -C "$dir" init -q
  git -C "$dir" fetch -q --depth 1 "$repository" "refs/tags/$tag"
  git -C "$dir" checkout -q FETCH_HEAD
done
