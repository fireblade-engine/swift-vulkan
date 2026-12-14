// swift-tools-version: 6.2
import PackageDescription

// BEGIN BINARIES (written by the shared-actions manifest writer; empty on main, filled at release tags)
#if os(macOS)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363000/CGlslang_Apple.artifactbundle.zip", checksum: "afd2b67f4600b97aa23f2d6cf715a2ca5182d879ec9314f2b5e5d421499cf23e"),
    .binaryTarget(name: "CMoltenVK_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363000/CMoltenVK_Apple.artifactbundle.zip", checksum: "a53bf51a5d1d0ee3f6b446c1f0ae214919aeca6112c7fdf779e54ec7919d1d36"),
    .binaryTarget(name: "CSPIRVReflect_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363000/CSPIRVReflect_Apple.artifactbundle.zip", checksum: "30cea1ebcead0b18cfc250ef65a0eb6dba7d22bbdb3d4749f1bf9e34aa9841de"),
    .binaryTarget(name: "CVolk_Apple", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363000/CVolk_Apple.artifactbundle.zip", checksum: "340300345e45b6cef62beef0fcbd6e42bd21a9371b262e170623bac59d9b2ffb"),
]
#elseif os(Linux)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363000/CGlslang_Linux.artifactbundle.zip", checksum: "cf0f34a5b9036ce53300f8e137ed29658b8f99665cdf959b7005e78cf871bef3"),
    .binaryTarget(name: "CSPIRVReflect_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363000/CSPIRVReflect_Linux.artifactbundle.zip", checksum: "a07f12f57018e667612ff6a8fa1b68994895919cedd136d64d25f1864a6c21c6"),
    .binaryTarget(name: "CVolk_Linux", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363000/CVolk_Linux.artifactbundle.zip", checksum: "af6462a40a114ea91ec98ed7c18e2961be47cd52f2eb2f7f0cf858541e3ca7f4"),
]
#elseif os(Windows)
let binaries: [Target] = [
    .binaryTarget(name: "CGlslang_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363000/CGlslang_Windows.artifactbundle.zip", checksum: "431750e40768c4fdd45d2a0528210ec10a8ecd6b7ecdb770355a3d7057248e5d"),
    .binaryTarget(name: "CSPIRVReflect_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363000/CSPIRVReflect_Windows.artifactbundle.zip", checksum: "9b5a3f8d8ecfbbe15fe08295a600304dd7f5c8c6531d225489d9c1f671a2ec8e"),
    .binaryTarget(name: "CVolk_Windows", url: "https://github.com/fireblade-engine/swift-vulkan/releases/download/1.4.363000/CVolk_Windows.artifactbundle.zip", checksum: "f1180da9aece65677e9d0d0cdce49c9d1b7e5e8fe605ab42c30d84eaf13f84d9"),
]
#else
let binaries: [Target] = []
#endif
// END BINARIES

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
    platforms: [.macOS(.v15), .iOS(.v18), .tvOS(.v26), .visionOS(.v26)],
    products: [
        .library(name: "Vulkan", targets: ["Vulkan"]),
        .library(name: "Glslang", targets: ["Glslang"]),
        .library(name: "SPIRVReflect", targets: ["SPIRVReflect"])
    ],
    targets: binaries + [
        .plugin(name: "VulkanRuntimeFiles", capability: .buildTool()),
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
