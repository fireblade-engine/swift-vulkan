#!/usr/bin/env bash
# Fails unless every vulkan-sdk pin in upstream.json is in LunarG's manifest of the SDK version (Scripts/sdk-version.sh)
# and not older than the manifest's tag. Not equality: the manifest's tags can lag a repo's re-spin tag, and differ per
# platform. A repo that is not tagged for this SDK yet shows up here, so a partial update stays red until the last tag.
#   usage: check-pins.sh mac|linux|windows
set -euo pipefail
platform="${1:?usage: check-pins.sh mac|linux|windows}"
version=$(bash "$(dirname "$0")/sdk-version.sh")
manifest=$(curl -fsSL --retry 3 --retry-all-errors "https://vulkan.lunarg.com/sdk/config/$version/$platform/config.json")
# A.B.C.D as one integer (each part < 1000), for comparing.
number() { local a b c d; IFS=. read -r a b c d <<<"$1"; echo $((((a * 1000 + b) * 1000 + c) * 1000 + d)); }
failed=0
# Entries are matched by url, never by key (LunarG-Tools is VulkanTools; Glslang and Glslang-shared share a url).
while IFS=' ' read -r repository tag; do
  want=$(jq -r --arg u "$repository.git" '[.repos[] | select(.url == $u) | .tag // empty] | max // empty' <<<"$manifest" | tr -d '\r')
  if [ -z "$want" ]; then echo "error: $repository is not in LunarG's $platform manifest for SDK $version" >&2; failed=1; continue; fi
  if [ "$(number "${tag#vulkan-sdk-}")" -lt "$(number "${want#vulkan-sdk-}")" ]; then
    echo "error: $repository is pinned at $tag, the SDK $version ($platform) uses $want" >&2; failed=1
  fi
done < <(jq -r '.upstreams[] | select(.tag | startswith("vulkan-sdk-")) | "\(.repository) \(.tag)"' upstream.json | tr -d '\r')
[ "$failed" = 0 ] && echo "pins match the SDK $version manifest for $platform"
exit "$failed"
