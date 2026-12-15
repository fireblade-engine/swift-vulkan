#!/usr/bin/env bash
# Checks out the sources pinned in upstream.json into .upstream/src/<repo> (shallow): the Vulkan headers, volk and
# SPIRV-Reflect, each at its own vulkan-sdk-A.B.C.D tag.
set -euo pipefail
rm -rf .upstream/src && mkdir -p .upstream/src
# Full URLs, not "/<name>": Git Bash rewrites jq arguments that start with "/" into Windows paths.
for repository in https://github.com/KhronosGroup/Vulkan-Headers https://github.com/zeux/volk https://github.com/KhronosGroup/SPIRV-Reflect; do
  tag=$(jq -r --arg r "$repository" '.upstreams[] | select(.repository == $r) | .tag' upstream.json | tr -d '\r')
  [ -n "$tag" ] || { echo "error: $repository has no tag in upstream.json" >&2; exit 1; }
  dir=".upstream/src/$(basename "$repository")"
  mkdir -p "$dir"
  git -C "$dir" init -q
  git -C "$dir" fetch -q --depth 1 "$repository" "refs/tags/$tag"
  git -C "$dir" checkout -q FETCH_HEAD
done
