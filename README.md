# swift-vulkan

The [Vulkan SDK](https://vulkan.lunarg.com) pieces and the [MoltenVK](https://github.com/KhronosGroup/MoltenVK) driver the [Fireblade](https://github.com/fireblade-engine) engine uses, as a Swift package with prebuilt static libraries:

- **Vulkan:** the Vulkan headers and [volk](https://github.com/zeux/volk), plus the loader setup. On macOS, Windows and Linux the package carries the Khronos loader and the same six layers (validation, API dump, screenshot, profiles, shader object, synchronization2) as resources, unchanged from LunarG's builds with their debug information, so no system-wide Vulkan SDK takes part and every platform validates the same way. macOS also gets the MoltenVK driver, taken from MoltenVK's own GitHub release rather than the SDK's copy; Windows and Linux use the GPU driver the system installs. On iOS and tvOS that MoltenVK is linked statically.
- **Glslang:** [glslang](https://github.com/KhronosGroup/glslang) with the SPIRV-Tools optimizer, from the official LunarG SDK (macOS, Linux, Windows).
- **SPIRVReflect:** [SPIRV-Reflect](https://github.com/KhronosGroup/SPIRV-Reflect), compiled from source.

```swift
.package(url: "https://github.com/fireblade-engine/swift-vulkan.git", exact: "<version>")
```

Depend on a release: `main` cannot be built as a package, because its prebuilt archives are attached to releases only. `upstream.json` lists every upstream repo whose code ends up in the package: ten repos tagged `vulkan-sdk-A.B.C.D` that update together in one pull request, and MoltenVK with its own release tag and its own pull request. The SDK version is the highest `vulkan-sdk` tag in the list; `Scripts/check-pins.sh` checks the other pins against LunarG's manifest of that SDK, so a partial update stays red until the last repo is tagged. A MoltenVK-only bump is the next revision of the same SDK version. Versions are `A.B.(C × 1000 + D × 100 + revision)`, so SDK 1.4.363.0 releases as 1.4.363000 and a re-spin 1.4.363.1 as 1.4.363100. Each release names every pinned upstream tag.

Built to the fireblade-engine dependency repo blueprint; how to update, release and build it locally: [shared-actions/docs/dependency-repos.md](https://github.com/fireblade-engine/shared-actions/blob/main/docs/dependency-repos.md).
