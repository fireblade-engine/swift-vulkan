# swift-vulkan

The [Vulkan SDK](https://vulkan.lunarg.com) pieces the [Fireblade](https://github.com/fireblade-engine) engine uses, as a Swift package with prebuilt static libraries:

- **Vulkan:** the Vulkan headers and [volk](https://github.com/zeux/volk), plus the loader setup. On macOS the package also carries the Vulkan loader, the MoltenVK driver and the validation layers as resources, so no system-wide Vulkan installation takes part; on iOS and tvOS MoltenVK is linked statically. Windows and Linux use the loader the GPU driver or the distribution installs.
- **Glslang:** [glslang](https://github.com/KhronosGroup/glslang) with the SPIRV-Tools optimizer, from the official LunarG SDK (macOS, Linux, Windows).
- **SPIRVReflect:** [SPIRV-Reflect](https://github.com/KhronosGroup/SPIRV-Reflect), compiled from source.

```swift
.package(url: "https://github.com/fireblade-engine/swift-vulkan.git", exact: "<version>")
```

Depend on a release: `main` cannot be built as a package, because its prebuilt archives are attached to releases only. The upstream pin is the SDK tag `vulkan-sdk-A.B.C.D`; versions are `A.B.(C × 1000 + D × 100 + revision)`, so SDK 1.4.363.0 releases as 1.4.363000 and a re-spin 1.4.363.1 as 1.4.363100. Each release names the exact SDK tag.

Built to the fireblade-engine dependency repo blueprint; how to update, release and build it locally: [shared-actions/docs/dependency-repos.md](https://github.com/fireblade-engine/shared-actions/blob/main/docs/dependency-repos.md).
