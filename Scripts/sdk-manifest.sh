# Sourced by the scripts that need the tag of an SDK repo: LunarG's manifest of the pinned SDK version
# (Scripts/sdk-version.sh) names the tag of every repo in that SDK, one manifest per platform.
#   sdk_manifest_load apple|linux|windows   fetches the manifest once into SDK_MANIFEST (call it outside $(...))
#   sdk_repo_tag <repository URL>           prints the repo's tag, e.g. vulkan-sdk-1.4.370.0

sdk_manifest_load() {
  local platform="$1" version
  [ "$platform" = apple ] && platform=mac
  version=$(bash "$(dirname "${BASH_SOURCE[0]}")/sdk-version.sh")
  SDK_MANIFEST=$(curl -fsSL --retry 3 --retry-all-errors "https://vulkan.lunarg.com/sdk/config/$version/$platform/config.json") \
    || { echo "error: cannot read LunarG's $platform manifest for SDK $version" >&2; return 1; }
}

# Entries are matched by url, never by key (LunarG-Tools is VulkanTools; Glslang and Glslang-shared share a url).
sdk_repo_tag() {
  local tag
  tag=$(jq -r --arg u "$1.git" '[.repos[] | select(.url == $u) | .tag // empty] | max // empty' <<<"$SDK_MANIFEST" | tr -d '\r')
  [ -n "$tag" ] || { echo "error: $1 is not in LunarG's SDK manifest" >&2; return 1; }
  echo "$tag"
}
