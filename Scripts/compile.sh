#!/usr/bin/env bash
# Builds every archive of one platform family into build/ (shared-actions compile-script contract):
#   CVolk_<Family>          volk + Vulkan headers, compiled; runtime/ carries vulkan_versions.json and, on Apple, the
#                           macOS loader, MoltenVK driver and validation layers that the Vulkan wrapper loads at run time
#   CSPIRVReflect_<Family>  compiled from source
#   CGlslang_<Family>       the official LunarG SDK libraries (Apple: macOS only; the SDK has no iOS or tvOS Glslang)
#   CMoltenVK_Apple         the SDK's static MoltenVK for iOS and tvOS
#   usage: compile.sh apple|linux|windows
set -euo pipefail
family="${1:?usage: compile.sh apple|linux|windows}"
rm -rf build
bash Scripts/fetch-upstream.sh
BUILD_ENV=Scripts/volk.env bash Scripts/compile-sources.sh "$family"
BUILD_ENV=Scripts/spirv-reflect.env bash Scripts/compile-sources.sh "$family"
bash Scripts/package-sdk.sh "$family"
