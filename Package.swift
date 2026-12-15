// swift-tools-version: 6.2
import PackageDescription

// BEGIN BINARIES (written by the shared-actions manifest writer; empty on main, filled at release tags)
#if os(macOS)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363100/CGlslang_Apple.artifactbundle.zip", checksum: "d556f21df1362b5e422c70a9a907b5f561bca3e49bff50db7355db66590fe556"),
    .binaryTarget(name: "CMoltenVK_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363100/CMoltenVK_Apple.artifactbundle.zip", checksum: "b1ee78d188338cf18b64b72a4753242670f4b3211d7e264856bdc910149c18d4"),
    .binaryTarget(name: "CSPIRVReflect_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363100/CSPIRVReflect_Apple.artifactbundle.zip", checksum: "21646ea486f6f23162cc4f8a7b2a782cc9bfe7fd5eea9e53c79df072a7434295"),
    .binaryTarget(name: "CVolk_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363100/CVolk_Apple.artifactbundle.zip", checksum: "d79896f9499a303dffb25d59540470b25e195e25c7fcc750441489e0c2669f49"),
]
#elseif os(Linux)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363100/CGlslang_Linux.artifactbundle.zip", checksum: "ead64f97006c6a0cfe7d79846d08abce73dceeccf19ca96cb5e51a73f71bf6a8"),
    .binaryTarget(name: "CSPIRVReflect_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363100/CSPIRVReflect_Linux.artifactbundle.zip", checksum: "f18e2ba94c99606517bef1e7d1546d312efdf33c469f20a79d590cf9f679f45e"),
    .binaryTarget(name: "CVolk_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363100/CVolk_Linux.artifactbundle.zip", checksum: "d6679e4a696bc1ea4cea59c67eb7758da2c93a8aba1b9734035c999c7808d200"),
]
#elseif os(Windows)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363100/CGlslang_Windows.artifactbundle.zip", checksum: "6e4ca7e94ffb84efc67889554d1fe4a80a8322926e694620edee4de56bb91a22"),
    .binaryTarget(name: "CSPIRVReflect_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363100/CSPIRVReflect_Windows.artifactbundle.zip", checksum: "29c9ec447a0e769dbefc6961a11afc0374cfdb91229f3ef9dfbaddcbf44bcd08"),
    .binaryTarget(name: "CVolk_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363100/CVolk_Windows.artifactbundle.zip", checksum: "4e0f3d8c4a32a110dc268764d76d517e55c5d7ca35e71cf1cf00593bb51929a1"),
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
    platforms: platforms,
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
