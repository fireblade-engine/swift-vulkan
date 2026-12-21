// swift-tools-version: 6.2
import PackageDescription

// BEGIN BINARIES (written by the shared-actions manifest writer; empty on main, filled at release tags)
#if os(macOS)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370002/CGlslang_Apple.artifactbundle.zip", checksum: "04b7e6309f9bd71ae9adf122bbc96cc843d1160e5b1c390f06f724cf64dbcf03"),
    .binaryTarget(name: "CMoltenVK_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370002/CMoltenVK_Apple.artifactbundle.zip", checksum: "434a453745e36f2b73efc6f362c7db3f9b88a60e12b408486d3f689fc7999a36"),
    .binaryTarget(name: "CSPIRVReflect_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370002/CSPIRVReflect_Apple.artifactbundle.zip", checksum: "b48e7dab3ae68cd5fc63e7d0b934370785d5b3919c83e02607e32671f52a9259"),
    .binaryTarget(name: "CVolk_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370002/CVolk_Apple.artifactbundle.zip", checksum: "33ac151c7d270c9447ac798a4fe87ced728dc50fee065d0caaf5a52a10bdca89"),
]
#elseif os(Linux)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370002/CGlslang_Linux.artifactbundle.zip", checksum: "f32dbb80d6b11f0e48ea599dc95501ecdad4881160cb99170f8b6916b60267f8"),
    .binaryTarget(name: "CSPIRVReflect_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370002/CSPIRVReflect_Linux.artifactbundle.zip", checksum: "80889a6a22b8ce2c1b5c55c7a1927e53ce3e6bab013ab94c016a95c923ef6ab9"),
    .binaryTarget(name: "CVolk_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370002/CVolk_Linux.artifactbundle.zip", checksum: "751bad60a11eaf1f90836494b7b27970febfba50314418fc07463d2cfda6776b"),
]
#elseif os(Windows)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370002/CGlslang_Windows.artifactbundle.zip", checksum: "e46007345c1827b2a922826de6a2742e83423eb4ce99e7207e0b8188ee78d6a8"),
    .binaryTarget(name: "CSPIRVReflect_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370002/CSPIRVReflect_Windows.artifactbundle.zip", checksum: "179e265713176584eb4d2261e35242044b371f9a3296150bab5973018420f099"),
    .binaryTarget(name: "CVolk_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.370002/CVolk_Windows.artifactbundle.zip", checksum: "faba1c9e4c83354a0f59f64c9b8e47c4d42f6ee90d1e5bd157167b5d01f7eaa5"),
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
