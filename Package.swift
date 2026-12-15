// swift-tools-version: 6.2
import PackageDescription

// BEGIN BINARIES (written by the shared-actions manifest writer; empty on main, filled at release tags)
#if os(macOS)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363102/CGlslang_Apple.artifactbundle.zip", checksum: "2a8184818770d83e8541f0e8f836dad2bbb9aac859923a0cb01e6e53f46ef6fc"),
    .binaryTarget(name: "CMoltenVK_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363102/CMoltenVK_Apple.artifactbundle.zip", checksum: "01a4daef7fe3492a9bdfa501f3c5db48b4adf9c3a82bf17a41b3f7dca2c17fbe"),
    .binaryTarget(name: "CSPIRVReflect_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363102/CSPIRVReflect_Apple.artifactbundle.zip", checksum: "cbe4cc0e6d201e83852d1766d3a11fc7f787f5f6bab01e197687a2776e1d258f"),
    .binaryTarget(name: "CVolk_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363102/CVolk_Apple.artifactbundle.zip", checksum: "430ec6e09350af00ec0e5ba9bbcbefb5530bfed5c7a9c10932cff3641f0542a4"),
]
#elseif os(Linux)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363102/CGlslang_Linux.artifactbundle.zip", checksum: "de94a8f0b75b84ca101f5b3588f0f30d586ede1ebe1a53ff92c736bd6193db09"),
    .binaryTarget(name: "CSPIRVReflect_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363102/CSPIRVReflect_Linux.artifactbundle.zip", checksum: "844d5a4d7889bfb43b4bea053ad4a4c600410a11d726dea846b7c5981f53b23e"),
    .binaryTarget(name: "CVolk_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363102/CVolk_Linux.artifactbundle.zip", checksum: "ffbafb5554dabcfcb6e20b1c8d4742a25e96c6ed6a2fe76aeebf4d0a697cda8a"),
]
#elseif os(Windows)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363102/CGlslang_Windows.artifactbundle.zip", checksum: "002a35ba90ee59e5d0c50228bd82018e06e7023c461d9a8f1b8e5b24730627ab"),
    .binaryTarget(name: "CSPIRVReflect_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363102/CSPIRVReflect_Windows.artifactbundle.zip", checksum: "dad8671259ec436b1effe5409b1cd4644eb924c26465275b8e042614283af3f9"),
    .binaryTarget(name: "CVolk_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363102/CVolk_Windows.artifactbundle.zip", checksum: "cdcf82224732faf6f96b7cfed5f85e4f74430acd69277b1720eec719d716c05f"),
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

// The static MoltenVK driver (iOS, tvOS) needs Apple's graphics frameworks and libc++.
let moltenVKLinkage: [LinkerSetting] = [
    .linkedFramework("CoreGraphics", .when(platforms: [.iOS, .tvOS])),
    .linkedFramework("Foundation", .when(platforms: [.iOS, .tvOS])),
    .linkedFramework("IOKit", .when(platforms: [.iOS])),
    .linkedFramework("IOSurface", .when(platforms: [.iOS, .tvOS])),
    .linkedFramework("Metal", .when(platforms: [.iOS, .tvOS])),
    .linkedFramework("QuartzCore", .when(platforms: [.iOS, .tvOS])),
    .linkedFramework("UIKit", .when(platforms: [.iOS, .tvOS])),
    .linkedLibrary("c++", .when(platforms: [.iOS, .tvOS]))
]

let package = Package(
    name: "swift-vulkan",
    platforms: platforms.isEmpty ? nil : platforms, // SwiftPM rejects an empty list
    products: [
        .library(name: "Vulkan", targets: ["Vulkan"]),
        .library(name: "Glslang", targets: ["Glslang"]),
        .library(name: "SPIRVReflect", targets: ["SPIRVReflect"])
    ],
    targets: binaries + [
        // Copies one file; the VulkanRuntimeFiles plugin runs it, so no platform copy command is needed.
        .executableTarget(name: "VulkanRuntimeCopy"),
        .plugin(name: "VulkanRuntimeFiles", capability: .buildTool(), dependencies: ["VulkanRuntimeCopy"]),
        .target(
            name: "Vulkan",
            dependencies: artifacts("CVolk", nil) + artifacts("CMoltenVK", .when(platforms: [.iOS, .tvOS])),
            cSettings: vulkanDefines,
            linkerSettings: moltenVKLinkage,
            plugins: ["VulkanRuntimeFiles"]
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
        .testTarget(name: "VulkanTests", dependencies: ["Vulkan"], cSettings: vulkanDefines),
        .testTarget(name: "GlslangTests", dependencies: ["Glslang"]),
        .testTarget(name: "SPIRVReflectTests", dependencies: ["SPIRVReflect"])
    ]
)
