// swift-tools-version: 6.2
import PackageDescription

// BEGIN BINARIES (written by the shared-actions manifest writer; empty on main, filled at release tags)
#if os(macOS)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370003/CGlslang_Apple.artifactbundle.zip", checksum: "a4005d711f7cfea2b29f7fafe78dbfda6209ff44ec19577cd0d8b34646f978c2"),
    .binaryTarget(name: "CMoltenVK_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370003/CMoltenVK_Apple.artifactbundle.zip", checksum: "c4dfdce5758412f504ea4c27efdbd35cd80c0027a5b78b630607b0dda5bb7931"),
    .binaryTarget(name: "CSPIRVReflect_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370003/CSPIRVReflect_Apple.artifactbundle.zip", checksum: "b27e5c4a34214b34a5dd7f7efd9f646da054c5c0032fc425bb4debcdcdeaf0f9"),
    .binaryTarget(name: "CVolk_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370003/CVolk_Apple.artifactbundle.zip", checksum: "f9336ace8ad75bdffe6cefec1acd9f831d0d68f3bec0f0dbbbaf98201556d799"),
]
#elseif os(Linux)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370003/CGlslang_Linux.artifactbundle.zip", checksum: "21d0a5b3c4140f26761c4cdfef68b36d55473f16277908c397ce541da94fc441"),
    .binaryTarget(name: "CSPIRVReflect_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370003/CSPIRVReflect_Linux.artifactbundle.zip", checksum: "39383ac462955e2129390265821c09506c8979adb15ec7ac4e25338ca2eb81fe"),
    .binaryTarget(name: "CVolk_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370003/CVolk_Linux.artifactbundle.zip", checksum: "28342461901b1fb393e334f13f27b4c415ec5b4e4fcd6eb01e3e300b6aa8d3fd"),
]
#elseif os(Windows)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370003/CGlslang_Windows.artifactbundle.zip", checksum: "3626d6fd952b79c81d02be333a9d6d374a14b4e3a9b8d6d1592c26b947039953"),
    .binaryTarget(name: "CSPIRVReflect_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370003/CSPIRVReflect_Windows.artifactbundle.zip", checksum: "4efcc8b31258ffed0fb5fe9ebcc5fb4dc567229d7dc250968bb0a75eb5f978f3"),
    .binaryTarget(name: "CVolk_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370003/CVolk_Windows.artifactbundle.zip", checksum: "b57069f45b2a4cf64cd1ad72167583d745ff667f365827a67ecb3cc2b75ce5cb"),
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
