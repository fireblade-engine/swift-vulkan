# swift-vulkan

[![license](https://img.shields.io/badge/license-MIT-brightgreen.svg)](LICENSE)
[![release](https://img.shields.io/github/v/release/fireblade-engine/swift-vulkan)](https://github.com/fireblade-engine/swift-vulkan/releases/latest)
[![build](https://github.com/fireblade-engine/swift-vulkan/actions/workflows/dependency.yml/badge.svg?branch=main)](https://github.com/fireblade-engine/swift-vulkan/actions/workflows/dependency.yml)

The [Vulkan SDK](https://vulkan.lunarg.com) pieces and the [MoltenVK](https://github.com/KhronosGroup/MoltenVK) driver as a Swift package with prebuilt static libraries. Developed and maintained as part of the [Fireblade Game Engine project](https://github.com/fireblade-engine).

---

## Installation

swift-vulkan requires Swift 6.2 or later and Swift Package Manager (SPM). It has three products, and their platforms differ:

- **Vulkan:** the Vulkan headers and [volk](https://github.com/zeux/volk), plus the loader setup. On macOS, Windows and Linux the package carries the Khronos loader and six layers (validation, API dump, screenshot, profiles, shader object, synchronization2) as resources, unchanged from LunarG's builds with their debug information, so no system-wide Vulkan SDK takes part and every platform validates the same way. macOS also gets the MoltenVK driver, taken from MoltenVK's own GitHub release rather than the SDK's copy; Windows and Linux use the GPU driver the system installs. On iOS and tvOS that MoltenVK is linked statically. Supported: macOS, iOS, and tvOS (arm64), Linux (x86_64), and Windows (x86_64). On visionOS the package builds, but it has no Vulkan driver, because MoltenVK is not linked there.
- **Glslang:** [glslang](https://github.com/KhronosGroup/glslang) with the SPIRV-Tools optimizer, from the official LunarG SDK. Supported: macOS (arm64), Linux (x86_64), and Windows (x86_64); the SDK has no Glslang for iOS, tvOS, or visionOS.
- **SPIRVReflect:** [SPIRV-Reflect](https://github.com/KhronosGroup/SPIRV-Reflect), compiled from source. Supported: macOS, iOS, tvOS, and visionOS (arm64), Linux (x86_64), and Windows (x86_64).

Add it to your `Package.swift`, with the products you need in place of `Vulkan`:

```swift
// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "MyGame",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(url: "https://github.com/fireblade-engine/swift-vulkan.git", from: "1.4.0")
    ],
    targets: [
        .executableTarget(
            name: "MyGame",
            dependencies: [.product(name: "Vulkan", package: "swift-vulkan")])
    ]
)
```

> [!IMPORTANT]
> Depend on a release, not on `main`: the prebuilt libraries are attached to releases only.

> [!NOTE]
> The Apple binaries are arm64 only (Apple silicon Macs, arm64 simulators, and devices); there is no x86_64 slice. With `xcodebuild` or Xcode, build arm64 only: set `ARCHS=arm64`, or `EXCLUDED_ARCHS=x86_64` for the simulator and macOS, or pick an arm64 destination. Otherwise dependency scanning fails with `Unable to resolve module dependency: 'CVolk'`. `swift build` on Apple silicon is unaffected.

### Traits

The package has one trait, `VulkanLoader`, on by default.

- **On:** the loader and the layers ship as resources (on macOS with MoltenVK as the loader's driver), and `VulkanEnvironmentManager` sets them up, as described above.
- **Off:** no loader and no layer ship. macOS, iOS, and tvOS link MoltenVK statically and call it directly: `volkInitializeMoltenVK()` starts volk from MoltenVK's own entry point (`moltenVKGetInstanceProcAddr()`), so no loader is opened and no layer is enumerated. Windows and Linux use the system's loader through `volkInitialize()`, without the packaged layers. `VulkanEnvironmentManager`, `VulkanSDKLayout`, `VulkanSDKPaths`, and `VulkanResourceBundle` exist only with the trait.

```swift
.package(url: "https://github.com/fireblade-engine/swift-vulkan.git", from: "1.4.0", traits: [])  // trait off
```

---

## Quickstart

The `Vulkan` module exposes the Vulkan C API through volk (`vk*` functions, `VK_*` constants) and a Swift `VulkanEnvironmentManager` that sets up the loader and the layers. `Glslang` and `SPIRVReflect` expose the C APIs of glslang and SPIRV-Reflect unchanged. Set up the loader once before the first Vulkan call:

```swift
import Vulkan

func prepareVulkan() throws -> Bool {
    try VulkanEnvironmentManager.setupLoaderEnvironment(layout: .host)
    return VulkanEnvironmentManager.isConfigured
}
```

The Vulkan API is documented in the [Vulkan specification](https://registry.khronos.org/vulkan/specs/latest/html/vkspec.html).

---

## Versioning

Versions follow the Vulkan SDK: A.B.(C × 1000 + D × 100 + revision) for SDK A.B.C.D, so SDK 1.4.363.0 releases as 1.4.363000 and a re-spin 1.4.363.1 as 1.4.363100. Each release names every pinned upstream tag.

`upstream.json` pins what the package is built from: the LunarG SDK version (one entry, `https://vulkan.lunarg.com/sdk`) and MoltenVK with its own release tag. The build reads the tag of every SDK repo (Vulkan-Headers, volk, SPIRV-Reflect, Vulkan-Loader and the rest) from LunarG's manifest of that SDK version for the platform it builds, `https://vulkan.lunarg.com/sdk/config/<version>/<mac|linux|windows>/config.json`, so a re-spin's own tags apply and the repos cannot drift apart. Renovate watches LunarG's list of SDK versions, which names a version only once the SDK has shipped, and proposes the SDK version as one pull request. A MoltenVK-only bump is the next revision of the same SDK version.

---

## Contributing

This project is maintained by [Christian Treffs](https://github.com/ctreffs). Report problems with a library itself in its upstream repository (listed in `upstream.json`), and problems with this package [here](https://github.com/fireblade-engine/swift-vulkan/issues).

How to build, test, update, and release it: [dependency repo guide](https://github.com/fireblade-engine/shared-actions/blob/main/docs/dependency-repos.md).

---

## License

The code in this repository is licensed under the MIT License. See [LICENSE](LICENSE) for details.

The packaged libraries keep their own licenses, which your product must also follow:

- MoltenVK, Apache License 2.0, [LICENSES/MoltenVK.txt](LICENSES/MoltenVK.txt)
- SPIRV-Reflect, Apache License 2.0, [LICENSES/SPIRV-Reflect.txt](LICENSES/SPIRV-Reflect.txt)
- SPIRV-Tools, Apache License 2.0, [LICENSES/SPIRV-Tools.txt](LICENSES/SPIRV-Tools.txt)
- Vulkan-ExtensionLayer, Apache License 2.0, [LICENSES/Vulkan-ExtensionLayer.txt](LICENSES/Vulkan-ExtensionLayer.txt)
- Vulkan-Headers, Apache-2.0 OR MIT, [LICENSES/Vulkan-Headers.md](LICENSES/Vulkan-Headers.md)
- Vulkan-Loader, Apache License 2.0 (a few files carry more permissive licenses), [LICENSES/Vulkan-Loader.txt](LICENSES/Vulkan-Loader.txt)
- Vulkan-Profiles, Apache-2.0 for scripts and CC-BY-4.0 for markdown, dot, and CMakeLists files, [LICENSES/Vulkan-Profiles.txt](LICENSES/Vulkan-Profiles.txt)
- Vulkan-ValidationLayers, Apache License 2.0 (a few files carry more permissive licenses), [LICENSES/Vulkan-ValidationLayers.txt](LICENSES/Vulkan-ValidationLayers.txt)
- VulkanTools, Apache License 2.0 (a few files carry other licenses), [LICENSES/VulkanTools.txt](LICENSES/VulkanTools.txt)
- glslang, 3-Clause BSD, 2-Clause BSD, MIT, and Apache 2.0 for different parts, plus a GPL 3 with Bison exception text, [LICENSES/glslang.txt](LICENSES/glslang.txt)
- volk, MIT License, [LICENSES/volk.md](LICENSES/volk.md)
