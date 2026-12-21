#!/usr/bin/env bash
# Packages the official LunarG SDK pieces of one platform family into build/ (see Scripts/compile.sh). The SDK
# version is Scripts/sdk-version.sh's; Scripts/fetch-vulkan-sdk.py downloads and checks it against LunarG's index.
# On Apple the MoltenVK driver (static libraries, headers, dylib, ICD manifest) is not the SDK's: it comes from
# MoltenVK-all.tar of the MoltenVK release pinned in upstream.json.
#   usage: package-sdk.sh apple|linux|windows
set -euo pipefail
family="${1:?usage: package-sdk.sh apple|linux|windows}"
version=$(bash "$(dirname "$0")/sdk-version.sh")
# The first candidate that runs as Python 3: on Windows `python3` is usually the Microsoft Store's installer alias,
# which exists on the PATH but only prints a hint.
python=
for candidate in python3 python; do
  "$candidate" -c 'import sys; sys.exit(sys.version_info[0] != 3)' >/dev/null 2>&1 && { python=$candidate; break; }
done
[ -n "$python" ] || { echo "error: no working Python 3 (tried python3, python)" >&2; exit 1; }
case "$family" in
  apple) Family=Apple; sdk=$("$python" Scripts/fetch-vulkan-sdk.py mac "$version"); root="$sdk/macOS"; lib="$root/lib"; inc="$root/include" ;;
  linux) Family=Linux; sdk=$("$python" Scripts/fetch-vulkan-sdk.py linux "$version"); lib="$sdk/x86_64/lib"; inc="$sdk/x86_64/include" ;;
  windows) Family=Windows
    # LunarG publishes the loader's runtime zip only for SDKs in which the loader changed: ask for the Vulkan-Loader pin's version.
    loader=$(jq -r '.upstreams[] | select(.repository == "https://github.com/KhronosGroup/Vulkan-Loader") | .tag' upstream.json | tr -d '\r')
    [ -n "$loader" ] || { echo "error: Vulkan-Loader has no tag in upstream.json" >&2; exit 1; }
    sdk=$("$python" Scripts/fetch-vulkan-sdk.py windows "$version" "${loader#vulkan-sdk-}"); lib="$sdk/Lib"; inc="$sdk/Include" ;;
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

# --- Runtime files: the loader and the layers with their manifests go flat into CVolk_<Family>/runtime/; the
# VulkanRuntimeFiles plugin turns them into resources, so every manifest names its library by file name. Every
# family carries the same layers. Files are shipped as LunarG builds them, debug information included.
layers=(khronos_validation api_dump screenshot khronos_profiles khronos_shader_object khronos_synchronization2)
rt="build/CVolk_$Family/runtime"; mkdir -p "$rt"
# Copies a manifest with its library_path reduced to the file name (./<name>); bare names would make the loader search
# the system's library path instead of the manifest's folder.
flat_manifest() { sed -E 's|("library_path": *")([^"]*/)?([^"/]+")|\1./\3|' "$1" > "$rt/$(basename "$1")"; }
case "$family" in
  linux)
    cp "$(realpath "$lib/VulkanLoader/lib/libvulkan.so.1")" "$rt/libvulkan.so.1"
    for layer in "${layers[@]}"; do
      cp "$lib/libVkLayer_$layer.so" "$rt/"
      flat_manifest "$sdk/x86_64/share/vulkan/explicit_layer.d/VkLayer_$layer.json"
    done
    local_prefix='"\./' ;;
  windows)
    # The loader comes from LunarG's runtime zip of the loader's version; the SDK installer has none.
    cp "$sdk/Runtime/vulkan-1.dll" "$sdk/Runtime/vulkan-1.pdb" "$rt/"
    for layer in "${layers[@]}"; do
      cp "$sdk/Bin/VkLayer_$layer.dll" "$sdk/Bin/VkLayer_$layer.pdb" "$sdk/Bin/VkLayer_$layer.json" "$rt/"
    done
    # The SDK's manifests already name their DLL next to them (".\\VkLayer_<name>.dll").
    local_prefix='"\.\\\\' ;;
esac
check_manifests() {
  grep -h '"library_path"' "$rt"/*.json | grep -qv "$local_prefix" && { echo "error: a runtime manifest still points outside runtime/" >&2; exit 1; }
  echo "packaged the SDK $version pieces for $family"
}
[ "$family" = apple ] || { check_manifests; exit 0; }

# --- MoltenVK's own release: the SDK's MoltenVK builds differ from it ---
mvk_tag=$(jq -r '.upstreams[] | select(.repository | endswith("/MoltenVK")) | .tag' upstream.json | tr -d '\r')
mvk=".upstream/MoltenVK-$mvk_tag"
if [ ! -d "$mvk" ]; then
  rm -rf "$mvk" && mkdir -p "$mvk"
  curl -fsSL --retry 3 --retry-all-errors -o ".upstream/MoltenVK-all-$mvk_tag.tar" "https://github.com/KhronosGroup/MoltenVK/releases/download/$mvk_tag/MoltenVK-all.tar"
  tar -xf ".upstream/MoltenVK-all-$mvk_tag.tar" -C "$mvk" --strip-components=2 MoltenVK/MoltenVK/static MoltenVK/MoltenVK/include/MoltenVK MoltenVK/MoltenVK/dynamic/dylib/macOS
fi

# --- CMoltenVK_Apple: the static MoltenVK driver for iOS and tvOS (macOS loads the dynamic one through the loader) ---
out=build/CMoltenVK_Apple; mkdir -p "$out/include"
cp -R csrc/CMoltenVK/include/. "$out/include/"
cp -R "$mvk/include/MoltenVK" "$out/include/MoltenVK"
xc="$mvk/static/MoltenVK.xcframework"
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

# volk defines the vk* function pointers under the very names of MoltenVK's Vulkan commands, so both cannot be linked
# into one program. Make MoltenVK's vk[A-Z]* commands local; its vk_icd* entry points (the code reaches the driver
# through those) and mvk* functions stay global.
keep=$(mktemp)
for mvklib in "$out"/*/libCMoltenVK.a; do
  tmp=$(mktemp -d)
  abs=$(cd "$(dirname "$mvklib")" && pwd)/libCMoltenVK.a
  (cd "$tmp" && ar x "$abs" && for o in *.o; do
    nm -gU "$o" | awk '{print $3}' | grep -v '^_vk[A-Z]' > "$keep"
    nmedit -s "$keep" "$o" -o "$o.new" && mv "$o.new" "$o"
  done && rm "$abs" && ar rcs "$abs" ./*.o)
  rm -rf "$tmp"
done
rm -f "$keep"

# --- macOS runtime: the loader, the MoltenVK driver with its manifest and the layers, thinned to arm64 ---
xcrun lipo "$(realpath "$lib/libvulkan.1.dylib")" -thin arm64 -output "$rt/libvulkan.1.dylib"
xcrun lipo "$mvk/dynamic/dylib/macOS/libMoltenVK.dylib" -thin arm64 -output "$rt/libMoltenVK.dylib"
flat_manifest "$mvk/dynamic/dylib/macOS/MoltenVK_icd.json"
for layer in "${layers[@]}"; do
  xcrun lipo "$lib/libVkLayer_$layer.dylib" -thin arm64 -output "$rt/libVkLayer_$layer.dylib"
  flat_manifest "$root/share/vulkan/explicit_layer.d/VkLayer_$layer.json"
done
# Ad-hoc, linker-signed: LunarG's real signature makes SwiftBuild's resource copy warn "not stripping binary because it
# is signed" on every release build (and a consumer treating warnings as errors fails it), while a linker-signed file is
# stripped and re-signed. arm64 needs a signature to load at all, so the files are signed, not left bare; apps sign them again.
for dylib in "$rt"/*.dylib; do xcrun codesign --force --sign - -o linker-signed "$dylib"; done
local_prefix='"\./'
check_manifests
