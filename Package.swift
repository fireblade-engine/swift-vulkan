// swift-tools-version: 6.2
import PackageDescription

// BEGIN BINARIES (written by the shared-actions manifest writer; empty on main, filled at release tags)
#if os(macOS)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363104/CGlslang_Apple.artifactbundle.zip", checksum: "7fd40bba0bce5cd1910aaa64117d6f0e9955d5aaead9b6f04c681f885817f8e9"),
    .binaryTarget(name: "CMoltenVK_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363104/CMoltenVK_Apple.artifactbundle.zip", checksum: "01c73dd1ba6910d27147d68a8e9f97c38333923dadfa1da11ceb9d2674d623d1"),
    .binaryTarget(name: "CSPIRVReflect_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363104/CSPIRVReflect_Apple.artifactbundle.zip", checksum: "5df230a1d69f6cfd65c9fed37335b4fa4a00b23651428e5763418c7d645bd546"),
    .binaryTarget(name: "CVolk_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363104/CVolk_Apple.artifactbundle.zip", checksum: "03cd6b2621bcd8f8e5683ec33b824dbfc21f733ae922328dbd26033d4ebcf9a8"),
]
#elseif os(Linux)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363104/CGlslang_Linux.artifactbundle.zip", checksum: "3c1e5b15f2ad13815953007a22fd153c6332188672682c80dd65ae1f1995ed90"),
    .binaryTarget(name: "CSPIRVReflect_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363104/CSPIRVReflect_Linux.artifactbundle.zip", checksum: "85ce3fbc7d3b0258e0d4c10fba5ca0e3d504fa0935640f05832c63d18fabef29"),
    .binaryTarget(name: "CVolk_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363104/CVolk_Linux.artifactbundle.zip", checksum: "844f870d7273b363d3463ab42f9b9f0360db1061a60a322a170922ac812405a5"),
]
#elseif os(Windows)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363104/CGlslang_Windows.artifactbundle.zip", checksum: "7462989b6faca540e7dec4ed4242ac435d3c528679197e054c3cdcde25082b2f"),
    .binaryTarget(name: "CSPIRVReflect_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363104/CSPIRVReflect_Windows.artifactbundle.zip", checksum: "aaed40ba97e0177d6d3448d5de10ad21f1de61d07f689224e4e8b91d83e941c4"),
    .binaryTarget(name: "CVolk_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363104/CVolk_Windows.artifactbundle.zip", checksum: "06ecf5f91ae03ee4e13c8f5536e2e3fb24db9a17f59f56ebd224ac14cbcf6ec6"),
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
