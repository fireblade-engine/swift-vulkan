// swift-tools-version: 6.2
import PackageDescription

// BEGIN BINARIES (written by the shared-actions manifest writer; empty on main, filled at release tags)
#if os(macOS)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363002/CGlslang_Apple.artifactbundle.zip", checksum: "5cf1a9a68ad0aac37088eff59797b08bce9d07523bd7c8f11da504a68e05d737"),
    .binaryTarget(name: "CMoltenVK_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363002/CMoltenVK_Apple.artifactbundle.zip", checksum: "711cb16784fa3ef2b50676476dedea783a87f651a7b36bfdf410f0e9f150308b"),
    .binaryTarget(name: "CSPIRVReflect_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363002/CSPIRVReflect_Apple.artifactbundle.zip", checksum: "6124d170bd62b9503f94e425f83eb023751da922d01a20db0239a8b97e843cd5"),
    .binaryTarget(name: "CVolk_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363002/CVolk_Apple.artifactbundle.zip", checksum: "ada4d906238039a2246e7a7eedef3612d90a44016365dd3806a518d49ed84f37"),
]
#elseif os(Linux)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363002/CGlslang_Linux.artifactbundle.zip", checksum: "f2ee1c1cb7a358c5484c0bf7960cee37fe91e3fd3ab60f5b9904f35a381e22f5"),
    .binaryTarget(name: "CSPIRVReflect_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363002/CSPIRVReflect_Linux.artifactbundle.zip", checksum: "e1bbcc0c136b165b5b391e2b1fe90cca088a00e9b11f43bb99288220b9895980"),
    .binaryTarget(name: "CVolk_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363002/CVolk_Linux.artifactbundle.zip", checksum: "b4df27cd86d6249b2b11f057fdff5204c1c8e0cfef11d6258ec2e6d2a4858d7e"),
]
#elseif os(Windows)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363002/CGlslang_Windows.artifactbundle.zip", checksum: "99233ba88ac8b9aa40787008eea9ab0ce211eae989c37e3b4f8be98a30d2a7b8"),
    .binaryTarget(name: "CSPIRVReflect_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363002/CSPIRVReflect_Windows.artifactbundle.zip", checksum: "63b20dde0bbe2be6663f42313955e82e438b2cc9aa801f63f9ad6ea6a5408cf8"),
    .binaryTarget(name: "CVolk_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363002/CVolk_Windows.artifactbundle.zip", checksum: "dadd921ab2a342349470547197f21ed6802ae63e093dbe65de36f55a1888bfed"),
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
