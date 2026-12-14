//
// VulkanEnvironmentDiagnostics.swift
// Fireblade Engine
//
// Copyright © 2018-2026 Fireblade Team. All rights reserved.
// Licensed under GNU General Public License v3.0. See LICENSE file for details.
//

import Foundation

/// Structured telemetry and runtime diagnostics capturing the resolved Vulkan environment configuration.
///
/// Contains paths to the active ICD manifests, driver binaries, validation layers, dynamic loader state,
/// and recorded environment variables used during Vulkan loader bootstrap.
public struct VulkanEnvironmentDiagnostics: Sendable, CustomStringConvertible {
    /// The base directory path of the embedded Vulkan SDK resources.
    public let sdkBasePath: String
    /// The absolute filesystem path to the MoltenVK/driver ICD JSON manifest file.
    public let icdJsonPath: String
    /// The absolute filesystem path to the driver shared library (`libMoltenVK.dylib`).
    public let libraryPath: String
    /// The absolute filesystem path to the explicit validation layers directory.
    public let explicitLayerPath: String
    /// The dynamically resolved filesystem path to the currently active loaded Vulkan driver dylib.
    public let activeLoadedDylibPath: String
    /// Flag indicating whether system library contamination (e.g., Homebrew or /usr/local) was detected.
    public let isSystemLibraryContamination: Bool
    /// The runtime Vulkan API version string reported by Volk (e.g., "1.4.304").
    public let vulkanVersion: String?
    /// The compile-time Volk header version string.
    public let volkVersion: String
    /// The bundle identifier or path of the SPM module bundle supplying the SDK.
    public let resolvedBundleIdentifier: String
    /// Key-value dictionary of environment variables set during loader environment configuration.
    public let environmentVariablesSet: [String: String]

    /// Initializes a new diagnostics snapshot of the Vulkan runtime environment.
    /// - Parameters:
    ///   - sdkBasePath: Base resource directory path.
    ///   - icdJsonPath: Path to the active ICD JSON manifest.
    ///   - libraryPath: Path to the driver dynamic library.
    ///   - explicitLayerPath: Path to explicit layers directory.
    ///   - activeLoadedDylibPath: Path to currently loaded driver dylib.
    ///   - isSystemLibraryContamination: Flag indicating system library contamination.
    ///   - vulkanVersion: Probed Vulkan API version string.
    ///   - volkVersion: Volk header version string.
    ///   - resolvedBundleIdentifier: Identifier of the resource bundle.
    ///   - environmentVariablesSet: Environment variables configured for the loader.
    public init(
        sdkBasePath: String,
        icdJsonPath: String,
        libraryPath: String,
        explicitLayerPath: String,
        activeLoadedDylibPath: String,
        isSystemLibraryContamination: Bool = false,
        vulkanVersion: String? = vulkanApiVersionString(),
        volkVersion: String = volkHeaderVersionString(),
        resolvedBundleIdentifier: String = "Bundle.module",
        environmentVariablesSet: [String: String]
    ) {
        self.sdkBasePath = sdkBasePath
        self.icdJsonPath = icdJsonPath
        self.libraryPath = libraryPath
        self.explicitLayerPath = explicitLayerPath
        self.activeLoadedDylibPath = activeLoadedDylibPath
        self.isSystemLibraryContamination = isSystemLibraryContamination
        self.vulkanVersion = vulkanVersion
        self.volkVersion = volkVersion
        self.resolvedBundleIdentifier = resolvedBundleIdentifier
        self.environmentVariablesSet = environmentVariablesSet
    }

    /// A formatted multi-line human-readable summary of the environment diagnostics.
    public var description: String {
        let contaminationStr = isSystemLibraryContamination ? " ❌ FATAL: System Vulkan library contamination detected!" : ""
        let vulkanVerStr = if let vulkanVersion {
            vulkanVersion
        } else {
            "Uninitialized"
        }
        return """
        Vulkan Environment Diagnostics:
          Resolved Bundle: \(resolvedBundleIdentifier)
          Vulkan API Version: \(vulkanVerStr)
          VOLK Header Version: \(volkVersion)
          SDK Base Path: \(sdkBasePath)
          ICD JSON Path: \(icdJsonPath)
          Driver Library Path: \(libraryPath)
          Active Loaded Dylib Path: \(activeLoadedDylibPath)\(contaminationStr)
          Explicit Layer Path: \(explicitLayerPath)
          Environment Variables Set: \(environmentVariablesSet)
        """
    }
}
