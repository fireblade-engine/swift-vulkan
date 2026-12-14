//
// VulkanVersionTests.swift
// Fireblade Engine
//
// Copyright © 2018-2026 Fireblade Team. All rights reserved.
// Licensed under GNU General Public License v3.0. See LICENSE file for details.

import Foundation
import Testing
@testable import Vulkan

@Suite("Vulkan & MoltenVK SDK Version Integrity Tests")
struct VulkanVersionTests {

    @Test("The SDK version the archives were built from is recorded")
    func testExpectedVersions() {
        let expected = VulkanExpectedVersions.current
        #expect(expected.sdkVersion.hasPrefix(expected.vulkanApiVersion + "."))
        #expect(expected.vulkanApiVersion.hasSuffix("." + expected.vulkanHeaderVersion))
    }

    @Test("volk was generated for the Vulkan headers of the SDK")
    func testVolkHeaderVersion() {
        #expect(volkHeaderVersionString() == VulkanExpectedVersions.current.vulkanHeaderVersion)
    }

    @Test(
        "The loader in use is the package's and its API version matches the headers",
        .enabled(if: VulkanDriverAvailability.isAvailable, "no Vulkan loader or driver on this machine")
    )
    func testVulkanRuntimeAPIVersion() throws {
        VulkanEnvironmentManager.reset()
        let diagnostics = try VulkanEnvironmentManager.setupLoaderEnvironment(layout: .host)
        #expect(!diagnostics.isSystemLibraryContamination)
        let activePath = diagnostics.activeLoadedDylibPath
        #if os(macOS)
        #expect(activePath.hasPrefix(VulkanResourceBundle.bundle.bundlePath), "\(activePath)")
        #elseif os(Windows) || os(Linux)
        let paths = try VulkanSDKPaths(layout: .host, bundle: VulkanResourceBundle.bundle, fileManager: .default)
        #expect(URL(fileURLWithPath: activePath).standardizedFileURL == paths.loaderLibraryURL.standardizedFileURL, "\(activePath)")
        #endif
        let activeVersion = try #require(vulkanApiVersionString())
        let activeMajorMinor = activeVersion.split(separator: ".").prefix(2).joined(separator: ".")
        let expected = VulkanExpectedVersions.current.vulkanApiVersion
        let expectedMajorMinor = expected.split(separator: ".").prefix(2).joined(separator: ".")
        #expect(activeMajorMinor == expectedMajorMinor, "Driver API version \(activeVersion) does not match expected \(expected)")
    }

    #if os(macOS) || os(Windows) || os(Linux) // the packaged Vulkan runtime files
    @Test("Every layer manifest, and the packaged driver on macOS, is for the SDK's API version")
    func testRuntimeManifestAPIVersions() throws {
        let paths = try VulkanSDKPaths(layout: .host, bundle: VulkanResourceBundle.bundle, fileManager: .default)
        #expect(!paths.explicitLayerManifestURLs.isEmpty, "No layer manifests found")
        let expected = VulkanExpectedVersions.current.vulkanApiVersion
        for manifest in paths.explicitLayerManifestURLs {
            let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: manifest)) as? [String: Any])
            let layer = try #require(json["layer"] as? [String: Any], "\(manifest.lastPathComponent)")
            #expect(layer["api_version"] as? String == expected, "\(manifest.lastPathComponent)")
        }
        guard let driver = paths.packagedDriver else { return } // Windows, Linux: the system's GPU driver
        // MoltenVK states only the API major and minor version it implements (1.4.0).
        let icd = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: driver.icdJsonURL)) as? [String: Any])
        let driverVersion = try #require((icd["ICD"] as? [String: Any])?["api_version"] as? String)
        #expect(driverVersion.split(separator: ".").prefix(2) == expected.split(separator: ".").prefix(2), "\(driverVersion)")
    }
    #endif

    @Test("Verify [String].withUnsafeCStringBufferPointer passes valid, readable C-string pointers")
    func testWithUnsafeCStringBufferPointer() {
        let input = ["VK_KHR_surface", "VK_EXT_metal_surface", "VK_KHR_portability_enumeration"]
        input.withUnsafeCStringBufferPointer { buffer in
            #expect(buffer.count == 3)
            let parsed = buffer.compactMap { $0.map { String(cString: $0) } }
            #expect(parsed == input)
        }

        let empty = [String]()
        empty.withUnsafeCStringBufferPointer { buffer in
            #expect(buffer.count == 0)
        }
    }
}
