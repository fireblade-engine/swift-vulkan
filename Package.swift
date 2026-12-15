// swift-tools-version: 6.2
import PackageDescription

// BEGIN BINARIES (written by the shared-actions manifest writer; empty on main, filled at release tags)
#if os(macOS)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363101/CGlslang_Apple.artifactbundle.zip", checksum: "126bc8993f0c1e69e2519bab21aa7f7480d552bfdbf9f3b07f8ceda348caa36a"),
    .binaryTarget(name: "CMoltenVK_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363101/CMoltenVK_Apple.artifactbundle.zip", checksum: "8f36ba36acf56bf29ec31d116b7deac5d09c7290498fe671e1c1a5c4834d7640"),
    .binaryTarget(name: "CSPIRVReflect_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363101/CSPIRVReflect_Apple.artifactbundle.zip", checksum: "d534e39d3077009be879690d0efd86ccc654a23ff454de0c37e094161199e79c"),
    .binaryTarget(name: "CVolk_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363101/CVolk_Apple.artifactbundle.zip", checksum: "4986b1eb82b48bdfd258901c3703fa62a5eb62e22fad858171bf020f8dec20fe"),
]
#elseif os(Linux)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363101/CGlslang_Linux.artifactbundle.zip", checksum: "56c7670290f741e43a79db0e4120bc5b5df34a6b0265c884688268f486235ad4"),
    .binaryTarget(name: "CSPIRVReflect_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363101/CSPIRVReflect_Linux.artifactbundle.zip", checksum: "810a19097f41546e522334c0fbfb47baa42ef2246f66e977415e673fb3b4a89d"),
    .binaryTarget(name: "CVolk_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363101/CVolk_Linux.artifactbundle.zip", checksum: "332c18bc7c8b31d95911dd42dff4b2ba42304f6c2b06a36cf48135f88e63f7eb"),
]
#elseif os(Windows)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363101/CGlslang_Windows.artifactbundle.zip", checksum: "1c2081ee3c5e4f6695810fb3dd06c0032fc5ac3936e300d68f435cab58c5688f"),
    .binaryTarget(name: "CSPIRVReflect_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363101/CSPIRVReflect_Windows.artifactbundle.zip", checksum: "fb29086552ffd1092668adc4c7484eaeb9ec7b67d52b3fca75c21b6a57b3cdbf"),
    .binaryTarget(name: "CVolk_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363101/CVolk_Windows.artifactbundle.zip", checksum: "00bdfe1903b3f47b6867b7eb4c8ad2bd3a20cd226be5f18f03c4946daf295509"),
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
