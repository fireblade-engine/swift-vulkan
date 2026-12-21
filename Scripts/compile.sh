#!/usr/bin/env bash
# Builds every archive of one platform family into build/ (shared-actions compile-script contract):
#   CVolk_<Family>          volk + Vulkan headers, compiled; runtime/ carries the loader and the layers the Vulkan
#                           wrapper loads at run time (on Apple also the macOS MoltenVK driver)
#   CSPIRVReflect_<Family>  compiled from source
#   CGlslang_<Family>       the official LunarG SDK libraries (Apple: macOS only; the SDK has no iOS or tvOS Glslang)
#   CMoltenVK_Apple         the static MoltenVK for iOS and tvOS, from the pinned MoltenVK release (not the SDK)
#   usage: compile.sh apple|linux|windows
set -euo pipefail
family="${1:?usage: compile.sh apple|linux|windows}"
rm -rf build
bash Scripts/fetch-upstream.sh "$family"
BUILD_ENV=Scripts/volk.env bash Scripts/compile-sources.sh "$family"
BUILD_ENV=Scripts/spirv-reflect.env bash Scripts/compile-sources.sh "$family"
bash Scripts/package-sdk.sh "$family"
