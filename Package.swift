// swift-tools-version: 6.2
import PackageDescription

// BEGIN BINARIES (written by the shared-actions manifest writer; empty on main, filled at release tags)
#if os(macOS)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370005/CGlslang_Apple.artifactbundle.zip", checksum: "c76c3a91c293436c24224060c24849454b8509df6bd1b286d418f12acc6d482e"),
    .binaryTarget(name: "CMoltenVK_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370005/CMoltenVK_Apple.artifactbundle.zip", checksum: "98b068a035462c59a8f3432af1b83a9e2bb966b9b2cee1de6509d8ca92581218"),
    .binaryTarget(name: "CSPIRVReflect_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370005/CSPIRVReflect_Apple.artifactbundle.zip", checksum: "69ff485c3d1e4ccf0376f1dbde3d8503158a2036ad629e9ae53022d98c36eb68"),
    .binaryTarget(name: "CVolk_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370005/CVolk_Apple.artifactbundle.zip", checksum: "156e2e642a1f60631e4e504c570ec85586d601831c9c9abe07ce43d2623fcfcb"),
]
#elseif os(Linux)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370005/CGlslang_Linux.artifactbundle.zip", checksum: "393ac7e37849ec34ffcea7d42c538da3daa716ea704792891c2b7f31ddd3f76d"),
    .binaryTarget(name: "CSPIRVReflect_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370005/CSPIRVReflect_Linux.artifactbundle.zip", checksum: "426521840acf6ee06f506838ad618cdeeb53d01eb419ab5e643049320e4c793d"),
    .binaryTarget(name: "CVolk_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370005/CVolk_Linux.artifactbundle.zip", checksum: "046bdafbe6de13c81e6d1d16a0b977c0e16cfdd1e719f4f036022274f163f5c7"),
]
#elseif os(Windows)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370005/CGlslang_Windows.artifactbundle.zip", checksum: "33f9ea2c2b4828cdee948aa68cbb8ef075900bd51bdc15c5852453dbc5d066f6"),
    .binaryTarget(name: "CSPIRVReflect_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370005/CSPIRVReflect_Windows.artifactbundle.zip", checksum: "3a08b2acacf0777812fcba838782c766d34338e672d07aef8093846e66b4855a"),
    .binaryTarget(name: "CVolk_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370005/CVolk_Windows.artifactbundle.zip", checksum: "24b4ca9cb6a766778dc1b89884708ab97d9a41e08671a3db4b61795e6d7ac385"),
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
        .testTarget(name: "VulkanTests", dependencies: ["Vulkan"], swiftSettings: loaderDefines),
        .testTarget(name: "GlslangTests", dependencies: ["Glslang"]),
        .testTarget(name: "SPIRVReflectTests", dependencies: ["SPIRVReflect"])
    ]
)
