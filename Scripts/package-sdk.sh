#!/usr/bin/env bash
# Packages the official LunarG SDK pieces of one platform family into build/ (see Scripts/compile.sh). The SDK
# version is the pinned tag's; Scripts/fetch-vulkan-sdk.py downloads and checks it against LunarG's index.
#   usage: package-sdk.sh apple|linux|windows
set -euo pipefail
family="${1:?usage: package-sdk.sh apple|linux|windows}"
tag=$(jq -r .tag upstream.json); version="${tag#vulkan-sdk-}"
python=$(command -v python3 || command -v python)
case "$family" in
  apple) Family=Apple; sdk=$("$python" Scripts/fetch-vulkan-sdk.py mac "$version"); root="$sdk/macOS"; lib="$root/lib"; inc="$root/include" ;;
  linux) Family=Linux; sdk=$("$python" Scripts/fetch-vulkan-sdk.py linux "$version"); lib="$sdk/x86_64/lib"; inc="$sdk/x86_64/include" ;;
  windows) Family=Windows; sdk=$("$python" Scripts/fetch-vulkan-sdk.py windows "$version"); lib="$sdk/Lib"; inc="$sdk/Include" ;;
  *) echo "unknown family '$family'" >&2; exit 1 ;;
esac

# --- CGlslang: glslang with its HLSL front end and the SPIRV-Tools optimizer, merged into one archive ---
glslang_libs=(glslang MachineIndependent OSDependent GenericCodeGen SPIRV glslang-default-resource-limits SPIRV-Tools-opt SPIRV-Tools)
out="build/CGlslang_$Family"; mkdir -p "$out/include"
cp -R csrc/CGlslang/include/. "$out/include/"
cp -R "$inc/glslang" "$out/include/glslang"
# Public/ wins where both folders have a header (ResourceLimits.h), as in the engine's earlier glslang bundle.
cp "$inc/glslang/Include/"*.h "$out/include/"
cp "$inc/glslang/Public/"*.h "$out/include/"
# The flattened Public header reaches the Include headers through "../Include/", which only resolves on a
# case-insensitive file system; both sit in the same folder here.
sed -i.bak 's|#include "\.\./Include/|#include "|' "$out/include/resource_limits_c.h" && rm "$out/include/resource_limits_c.h.bak"
case "$family" in
  apple)
    mkdir -p "$out/arm64-apple-macosx" "$out/.thin"
    thin=(); for l in "${glslang_libs[@]}"; do xcrun lipo "$lib/lib$l.a" -thin arm64 -output "$out/.thin/lib$l.a"; thin+=("$out/.thin/lib$l.a"); done
    xcrun libtool -static -no_warning_for_no_symbols -o "$out/arm64-apple-macosx/libCGlslang.a" "${thin[@]}"
    rm -rf "$out/.thin" ;;
  linux)
    mkdir -p "$out/x86_64-unknown-linux-gnu"
    { echo "create $out/x86_64-unknown-linux-gnu/libCGlslang.a"; for l in "${glslang_libs[@]}"; do echo "addlib $lib/lib$l.a"; done; echo save; echo end; } | ar -M ;;
  windows)
    mkdir -p "$out/x86_64-unknown-windows-msvc"
    libs=(); for l in "${glslang_libs[@]}"; do libs+=("$lib/$l.lib"); done
    llvm-lib "/out:$out/x86_64-unknown-windows-msvc/CGlslang.lib" "${libs[@]}" ;;
esac

# --- vulkan_sdk_version.h: the SDK version the wrapper checks the headers and the driver against ---
api="${version%.*}"
printf '#define FRB_VULKAN_SDK_VERSION "%s"\n#define FRB_VULKAN_API_VERSION "%s"\n' "$version" "$api" \
  > "build/CVolk_$Family/include/vulkan_sdk_version.h"

[ "$family" = apple ] || exit 0

# --- CMoltenVK_Apple: the static MoltenVK driver for iOS and tvOS (macOS loads the dynamic one through the loader) ---
out=build/CMoltenVK_Apple; mkdir -p "$out/include"
cp -R csrc/CMoltenVK/include/. "$out/include/"
cp -R "$inc/MoltenVK" "$out/include/MoltenVK"
xc="$lib/MoltenVK.xcframework"
while read -r slice triple; do
  mkdir -p "$out/$triple"
  xcrun lipo "$xc/$slice/libMoltenVK.a" -thin arm64 -output "$out/$triple/libCMoltenVK.a" 2>/dev/null \
    || cp "$xc/$slice/libMoltenVK.a" "$out/$triple/libCMoltenVK.a"
done <<'SLICES'
macos-arm64_x86_64 arm64-apple-macosx
ios-arm64 arm64-apple-ios
ios-arm64_x86_64-simulator arm64-apple-ios-simulator
tvos-arm64_arm64e arm64-apple-tvos
tvos-arm64_x86_64-simulator arm64-apple-tvos-simulator
SLICES

# --- macOS runtime: loader, MoltenVK driver, validation layers and their manifests, flat (they become resources) ---
rt="build/CVolk_Apple/runtime"; mkdir -p "$rt"
xcrun lipo "$(realpath "$lib/libvulkan.1.dylib")" -thin arm64 -output "$rt/libvulkan.1.dylib"
xcrun lipo "$lib/libMoltenVK.dylib" -thin arm64 -output "$rt/libMoltenVK.dylib"
flat_manifest() { sed -E 's|("library_path": *")[^"]*/([^"/]+")|\1./\2|' "$1" > "$rt/$(basename "$1")"; }
flat_manifest "$root/share/vulkan/icd.d/MoltenVK_icd.json"
for layer in khronos_validation api_dump screenshot khronos_profiles khronos_shader_object khronos_synchronization2; do
  xcrun lipo "$lib/libVkLayer_$layer.dylib" -thin arm64 -output "$rt/libVkLayer_$layer.dylib"
  flat_manifest "$root/share/vulkan/explicit_layer.d/VkLayer_$layer.json"
done
grep -h '"library_path"' "$rt"/*.json | grep -qv '"\./' && { echo "error: a runtime manifest still points outside runtime/" >&2; exit 1; }
echo "packaged the SDK $version pieces for $family"
