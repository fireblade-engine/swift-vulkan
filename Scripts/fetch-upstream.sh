#!/usr/bin/env bash
# Checks out the sources pinned in upstream.json into .upstream/src/<repo> (shallow): the Vulkan headers, volk and
# SPIRV-Reflect, each at its own vulkan-sdk-A.B.C.D tag.
set -euo pipefail
rm -rf .upstream/src && mkdir -p .upstream/src
for name in Vulkan-Headers volk SPIRV-Reflect; do
  repository=$(jq -r --arg n "/$name" '.upstreams[] | select(.repository | endswith($n)) | .repository' upstream.json | tr -d '\r')
  tag=$(jq -r --arg n "/$name" '.upstreams[] | select(.repository | endswith($n)) | .tag' upstream.json | tr -d '\r')
  dir=".upstream/src/$name"
  mkdir -p "$dir"
  git -C "$dir" init -q
  git -C "$dir" fetch -q --depth 1 "$repository" "refs/tags/$tag"
  git -C "$dir" checkout -q FETCH_HEAD
done
