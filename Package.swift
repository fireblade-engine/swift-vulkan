// swift-tools-version: 6.2
import PackageDescription

// BEGIN BINARIES (written by the shared-actions manifest writer; empty on main, filled at release tags)
#if os(macOS)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370000/CGlslang_Apple.artifactbundle.zip", checksum: "16eadbab23643c1ed4a0527b8d4231b652014d2475268768a9e8f0c5dd232ffb"),
    .binaryTarget(name: "CMoltenVK_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370000/CMoltenVK_Apple.artifactbundle.zip", checksum: "4fee13b19a2f05805d14cb7a23c073045992a3705e2b847f13412c7d7313b369"),
    .binaryTarget(name: "CSPIRVReflect_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370000/CSPIRVReflect_Apple.artifactbundle.zip", checksum: "d8cf7d9d33b3aef05f9fc7f9b045e52a698c8309ae2b62a3047996545f04f8c5"),
    .binaryTarget(name: "CVolk_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370000/CVolk_Apple.artifactbundle.zip", checksum: "2239216e508c44fb5f997fc93f3c63636bf11177387751855fa9e2eec79dbc44"),
]
#elseif os(Linux)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370000/CGlslang_Linux.artifactbundle.zip", checksum: "e185916c0a0a4bd9a25071820a7ebb47f98dacbc40c82c5c9fe75547a8ac6237"),
    .binaryTarget(name: "CSPIRVReflect_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370000/CSPIRVReflect_Linux.artifactbundle.zip", checksum: "56ee316221dc7a27468c92388f09feb346737e0bccd8f8d62a1c6eda9f08b95c"),
    .binaryTarget(name: "CVolk_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370000/CVolk_Linux.artifactbundle.zip", checksum: "ea385a2c40df0988bdbd80966af9cceb13511d447b723f0b03cabbd57da4ae00"),
]
#elseif os(Windows)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370000/CGlslang_Windows.artifactbundle.zip", checksum: "07b087bc85d5eb522a54ce800646ff4df26a995367e4b2b12f628eafc4030cdf"),
    .binaryTarget(name: "CSPIRVReflect_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370000/CSPIRVReflect_Windows.artifactbundle.zip", checksum: "025892db359df33c6ccddc9fbd4982a4198beb454f4e263bc9b23324c8cbeebf"),
    .binaryTarget(name: "CVolk_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370000/CVolk_Windows.artifactbundle.zip", checksum: "c924413bbe38aaebca968f51141b5c3e187d070f8bc5e544cd1cfdb74c859c7f"),
]
#else
let binaries: [Target] = []
#endif
// END BINARIES

// BEGIN PLATFORMS (written by the shared-actions manifest writer from its platforms.json; empty on main)
let platforms: [SupportedPlatform] = [.macOS("15.0"), .iOS("18.0"), .tvOS("26.0"), .visionOS("26.0")]
// END PLATFORMS

/// The binary targets of one module (`CVolk_Apple`, `CVolk_Linux`, ...) the host's binaries block declares.
@MainActor
func artifacts(_ module: String, _ condition: TargetDependencyCondition?) -> [Target.Dependency] {
    binaries.filter { $0.name.hasPrefix("\(module)_") }.map { .target(name: $0.name, condition: condition) }
}

let vulkanDefines: [CSetting] = [
    .define("VK_NO_PROTOTYPES"),
    .define("VK_USE_PLATFORM_METAL_EXT", .when(platforms: [.macOS, .iOS, .tvOS])),
    .define("VK_USE_PLATFORM_MACOS_MVK", .when(platforms: [.macOS])),
    .define("VK_USE_PLATFORM_IOS_MVK", .when(platforms: [.iOS, .tvOS])),
    .define("VK_USE_PLATFORM_WIN32_KHR", .when(platforms: [.windows]))
]

// The static MoltenVK driver needs Apple's graphics frameworks and libc++. On macOS it is only linked in when the code
// calls it (VulkanLoader off); a manifest condition cannot say "trait off", so its frameworks are declared always.
let moltenVKLinkage: [LinkerSetting] = [
    .linkedFramework("CoreGraphics", .when(platforms: [.macOS, .iOS, .tvOS])),
    .linkedFramework("Foundation", .when(platforms: [.macOS, .iOS, .tvOS])),
    .linkedFramework("IOKit", .when(platforms: [.macOS, .iOS])),
    .linkedFramework("IOSurface", .when(platforms: [.macOS, .iOS, .tvOS])),
    .linkedFramework("Metal", .when(platforms: [.macOS, .iOS, .tvOS])),
    .linkedFramework("QuartzCore", .when(platforms: [.macOS, .iOS, .tvOS])),
    .linkedFramework("AppKit", .when(platforms: [.macOS])),
    .linkedFramework("UIKit", .when(platforms: [.iOS, .tvOS])),
    .linkedLibrary("c++", .when(platforms: [.macOS, .iOS, .tvOS]))
]

/// Compiled into the targets that depend on the VulkanLoader trait.
let loaderDefines: [SwiftSetting] = [.define("VULKAN_LOADER", .when(traits: ["VulkanLoader"]))]

let package = Package(
    name: "swift-vulkan",
    platforms: platforms.isEmpty ? nil : platforms, // SwiftPM rejects an empty list
    products: [
        .library(name: "Vulkan", targets: ["Vulkan"]),
        .library(name: "Glslang", targets: ["Glslang"]),
        .library(name: "SPIRVReflect", targets: ["SPIRVReflect"])
    ],
    traits: [
        // On: the Khronos loader and the validation layers ship as resources, MoltenVK is the loader's driver on macOS.
        // Off: macOS, iOS and tvOS link MoltenVK statically and no loader or layer ships; elsewhere the system loader.
        .trait(name: "VulkanLoader", description: "Reach Vulkan through the bundled loader, with validation layers."),
        .default(enabledTraits: ["VulkanLoader"])
    ],
    targets: binaries + [
        // Copies one file; the VulkanRuntimeFiles plugin runs it, so no platform copy command is needed.
        .executableTarget(name: "VulkanRuntimeCopy"),
        .plugin(name: "VulkanRuntimeFiles", capability: .buildTool(), dependencies: ["VulkanRuntimeCopy"]),
        // Holds the loader, layers and (macOS) driver as resources; Vulkan depends on it only with the VulkanLoader trait.
        .target(
            name: "VulkanLoaderRuntime",
            dependencies: artifacts("CVolk", nil),
            plugins: ["VulkanRuntimeFiles"]
        ),
        .target(
            name: "Vulkan",
            dependencies: artifacts("CVolk", nil)
                + artifacts("CMoltenVK", .when(platforms: [.macOS, .iOS, .tvOS]))
                + [.target(name: "VulkanLoaderRuntime", condition: .when(traits: ["VulkanLoader"]))],
            cSettings: vulkanDefines,
            swiftSettings: loaderDefines,
            linkerSettings: moltenVKLinkage
        ),
        .target(
            name: "Glslang",
            dependencies: artifacts("CGlslang", nil),
            linkerSettings: [
                .linkedLibrary("c++", .when(platforms: [.macOS])),
                .linkedLibrary("stdc++", .when(platforms: [.linux]))
            ]
        ),
        .target(name: "SPIRVReflect", dependencies: artifacts("CSPIRVReflect", nil)),
        .testTarget(name: "VulkanTests", dependencies: ["Vulkan"], cSettings: vulkanDefines, swiftSettings: loaderDefines),
        .testTarget(name: "GlslangTests", dependencies: ["Glslang"]),
        .testTarget(name: "SPIRVReflectTests", dependencies: ["SPIRVReflect"])
    ]
)
