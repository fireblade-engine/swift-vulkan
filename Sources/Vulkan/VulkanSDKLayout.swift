//
// VulkanSDKLayout.swift
// Fireblade Engine
//
// Copyright © 2018-2026 Fireblade Team. All rights reserved.
// Licensed under GNU General Public License v3.0. See LICENSE file for details.
//

import Foundation

/// Names the Vulkan runtime files the loader setup needs on each platform.
///
/// On macOS the files are resources of the package, flat in one folder (`VulkanResourceBundle`); elsewhere the
/// platform's own loader, which the GPU driver installs, is the only file.
public struct VulkanSDKLayout: Sendable, Equatable {
    /// The driver's ICD manifest, relative to the resource folder (macOS: `MoltenVK_icd.json`).
    public let icdJsonRelativePath: String
    /// The driver library, relative to the resource folder (macOS: `libMoltenVK.dylib`).
    public let driverLibraryRelativePath: String
    /// The Vulkan loader: relative to the resource folder on macOS, a library name the system resolves elsewhere.
    public let loaderLibraryPath: String

    /// Initializes a custom layout.
    /// - Parameters:
    ///   - icdJsonRelativePath: The driver's ICD manifest, relative to the resource folder.
    ///   - driverLibraryRelativePath: The driver library, relative to the resource folder.
    ///   - loaderLibraryPath: The Vulkan loader library.
    public init(icdJsonRelativePath: String, driverLibraryRelativePath: String, loaderLibraryPath: String) {
        self.icdJsonRelativePath = icdJsonRelativePath
        self.driverLibraryRelativePath = driverLibraryRelativePath
        self.loaderLibraryPath = loaderLibraryPath
    }
}

extension VulkanSDKLayout {
    #if os(macOS)
    /// The runtime files the package carries on macOS. Every `VkLayer_*.json` next to them is a validation layer.
    public static let macOS = Self(
        icdJsonRelativePath: "MoltenVK_icd.json",
        driverLibraryRelativePath: "libMoltenVK.dylib",
        loaderLibraryPath: "libvulkan.1.dylib"
    )
    #elseif os(Windows)
    /// Windows carries no Vulkan runtime: volk loads the Khronos loader that the GPU driver installs.
    public static let windows = Self(icdJsonRelativePath: "", driverLibraryRelativePath: "", loaderLibraryPath: "vulkan-1.dll")
    #elseif os(Linux)
    /// Linux carries no Vulkan runtime: volk loads the system's Khronos loader (the distribution's Vulkan package).
    public static let linux = Self(icdJsonRelativePath: "", driverLibraryRelativePath: "", loaderLibraryPath: "libvulkan.so.1")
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
