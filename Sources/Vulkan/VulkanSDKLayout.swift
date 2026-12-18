//
// VulkanSDKLayout.swift
// Fireblade Engine
//
// Copyright © 2018-2026 Fireblade Team. All rights reserved.
// Licensed under the MIT License. See LICENSE file for details.
//

#if VULKAN_LOADER

import Foundation

/// Names the Vulkan runtime files the package carries on each platform, flat in its resource folder
/// (`VulkanResourceBundle`): the Khronos loader and the layers (every `VkLayer_*.json`) on every desktop platform, and
/// on macOS also the MoltenVK driver, which no system installs there.
public struct VulkanSDKLayout: Sendable, Equatable {
    /// A driver the package carries itself, given to the loader instead of the system's drivers.
    public struct PackagedDriver: Sendable, Equatable {
        /// The driver's ICD manifest, relative to the resource folder (macOS: `MoltenVK_icd.json`).
        public let icdJsonRelativePath: String
        /// The driver library, relative to the resource folder (macOS: `libMoltenVK.dylib`).
        public let libraryRelativePath: String

        /// Initializes a packaged driver.
        /// - Parameters:
        ///   - icdJsonRelativePath: The driver's ICD manifest, relative to the resource folder.
        ///   - libraryRelativePath: The driver library, relative to the resource folder.
        public init(icdJsonRelativePath: String, libraryRelativePath: String) {
            self.icdJsonRelativePath = icdJsonRelativePath
            self.libraryRelativePath = libraryRelativePath
        }
    }

    /// The Vulkan loader library, relative to the resource folder.
    public let loaderLibraryPath: String
    /// The packaged driver, or `nil` where the loader finds the GPU driver the system installs (Windows, Linux).
    public let packagedDriver: PackagedDriver?

    /// Initializes a custom layout.
    /// - Parameters:
    ///   - loaderLibraryPath: The Vulkan loader library, relative to the resource folder.
    ///   - packagedDriver: The packaged driver, or `nil` to use the system's drivers.
    public init(loaderLibraryPath: String, packagedDriver: PackagedDriver?) {
        self.loaderLibraryPath = loaderLibraryPath
        self.packagedDriver = packagedDriver
    }
}

extension VulkanSDKLayout {
    #if os(macOS)
    /// The runtime files the package carries on macOS: the loader, the layers and the MoltenVK driver.
    public static let macOS = Self(
        loaderLibraryPath: "libvulkan.1.dylib",
        packagedDriver: PackagedDriver(icdJsonRelativePath: "MoltenVK_icd.json", libraryRelativePath: "libMoltenVK.dylib")
    )
    #elseif os(Windows)
    /// The runtime files the package carries on Windows: LunarG's loader and the layers; the GPU driver is the system's.
    public static let windows = Self(loaderLibraryPath: "vulkan-1.dll", packagedDriver: nil)
    #elseif os(Linux)
    /// The runtime files the package carries on Linux: LunarG's loader and the layers; the GPU driver is the system's.
    public static let linux = Self(loaderLibraryPath: "libvulkan.so.1", packagedDriver: nil)
    #endif

    #if os(macOS) || os(Windows) || os(Linux)
    /// The layout of the platform the code runs on.
    public static var host: Self {
        #if os(macOS)
        macOS
        #elseif os(Windows)
        windows
        #else
        linux
        #endif
    }
    #endif
}

#endif // VULKAN_LOADER
