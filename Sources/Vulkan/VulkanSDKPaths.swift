//
// VulkanSDKPaths.swift
// Fireblade Engine
//
// Copyright © 2018-2026 Fireblade Team. All rights reserved.
// Licensed under the MIT License. See LICENSE file for details.
//

#if VULKAN_LOADER

import Foundation

#if canImport(Darwin) || os(Windows) || os(Linux)
/// The absolute locations of the Vulkan runtime files in a resource bundle, checked to exist.
public struct VulkanSDKPaths: Sendable, Equatable {
    /// The files of a driver the package carries itself.
    public struct PackagedDriverURLs: Sendable, Equatable {
        /// The driver's ICD manifest.
        public let icdJsonURL: URL
        /// The driver library (`libMoltenVK.dylib`).
        public let libraryURL: URL
    }

    /// The resource folder holding all runtime files.
    public let resourceURL: URL
    /// The Vulkan loader library.
    public let loaderLibraryURL: URL
    /// The packaged driver's files, or `nil` where the loader uses the system's drivers.
    public let packagedDriver: PackagedDriverURLs?
    /// The layer manifests (`VkLayer_*.json`), sorted by name. The loader is given these files rather than the folder,
    /// which also holds other manifests and files that are no layers.
    public let explicitLayerManifestURLs: [URL]

    /// Resolves the runtime files of a layout in a resource bundle.
    /// - Parameters:
    ///   - layout: The file names of the platform.
    ///   - bundle: The resource bundle; the package's own (`VulkanResourceBundle.bundle`) unless a test passes another.
    ///   - fileManager: The file manager that checks the files exist.
    /// - Throws: `VulkanLoaderEnvironmentError.resourceNotFound` if the bundle has no resources or a file is missing,
    ///   `resourceUnreadable` if the resource folder cannot be listed.
    public init(layout: VulkanSDKLayout, bundle: Bundle, fileManager: FileManager) throws {
        guard let resourceURL = bundle.resourceURL else {
            throw VulkanLoaderEnvironmentError.resourceNotFound(path: bundle.bundlePath)
        }
        self.resourceURL = resourceURL
        self.loaderLibraryURL = resourceURL.appendingPathComponent(layout.loaderLibraryPath)
        var required = [loaderLibraryURL]
        if let driver = layout.packagedDriver {
            let urls = PackagedDriverURLs(
                icdJsonURL: resourceURL.appendingPathComponent(driver.icdJsonRelativePath),
                libraryURL: resourceURL.appendingPathComponent(driver.libraryRelativePath)
            )
            required += [urls.icdJsonURL, urls.libraryURL]
            self.packagedDriver = urls
        } else {
            self.packagedDriver = nil
        }
        for url in required where !fileManager.fileExists(atPath: url.path) {
            throw VulkanLoaderEnvironmentError.resourceNotFound(path: url.path)
        }
        let contents: [String]
        do {
            contents = try fileManager.contentsOfDirectory(atPath: resourceURL.path)
        } catch {
            throw VulkanLoaderEnvironmentError.resourceUnreadable(path: resourceURL.path)
        }
        self.explicitLayerManifestURLs = contents
            .filter { $0.hasPrefix("VkLayer_") && $0.hasSuffix(".json") }
            .sorted()
            .map { resourceURL.appendingPathComponent($0) }
    }
}
#endif

#endif // VULKAN_LOADER
