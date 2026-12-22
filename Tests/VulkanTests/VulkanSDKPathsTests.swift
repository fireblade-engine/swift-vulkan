#if VULKAN_LOADER

import Foundation
import Testing
@testable import Vulkan

#if os(macOS) || os(Windows) || os(Linux) // the packaged Vulkan runtime files
@Suite("Vulkan SDK Paths Resolution & Layout Tests")
struct VulkanSDKPathsTests {
    /// The layers every desktop platform carries.
    static let packagedLayers = [
        "VkLayer_api_dump.json",
        "VkLayer_khronos_profiles.json",
        "VkLayer_khronos_shader_object.json",
        "VkLayer_khronos_synchronization2.json",
        "VkLayer_khronos_validation.json",
        "VkLayer_screenshot.json"
    ]

    @Test("The package's resources hold the loader and the same layers on every platform")
    func testDefaultInitialization() throws {
        let paths = try VulkanSDKPaths(layout: .host, bundle: VulkanResourceBundle.bundle, fileManager: .default)
        #expect(FileManager.default.fileExists(atPath: paths.loaderLibraryURL.path))
        #expect(paths.explicitLayerManifestURLs.map(\.lastPathComponent) == Self.packagedLayers)
        #if os(macOS)
        let driver = try #require(paths.packagedDriver)
        #expect(FileManager.default.fileExists(atPath: driver.icdJsonURL.path))
        #expect(FileManager.default.fileExists(atPath: driver.libraryURL.path))
        #else
        #expect(paths.packagedDriver == nil)
        #endif
    }

    @Test("A bundle without the runtime files throws resourceNotFound")
    func testMissingResourcesThrows() {
        let emptyBundle = Bundle(for: NSNull.self)
        #expect(throws: VulkanLoaderEnvironmentError.self) {
            try VulkanSDKPaths(layout: .host, bundle: emptyBundle, fileManager: .default)
        }
    }

    @Test("A layout naming a missing file throws resourceNotFound")
    func testCustomLayoutMissingFileThrows() {
        let missingLayout = VulkanSDKLayout(loaderLibraryPath: "non_existent_loader", packagedDriver: nil)
        #expect(throws: VulkanLoaderEnvironmentError.self) {
            try VulkanSDKPaths(layout: missingLayout, bundle: VulkanResourceBundle.bundle, fileManager: .default)
        }
    }

    @Test("Every runtime manifest names its library by file name, next to it")
    func testManifestsReferToFlatLibraries() throws {
        let paths = try VulkanSDKPaths(layout: .host, bundle: VulkanResourceBundle.bundle, fileManager: .default)
        let driverManifests = if let driver = paths.packagedDriver { [driver.icdJsonURL] } else { [URL]() }
        for manifest in driverManifests + paths.explicitLayerManifestURLs {
            let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: manifest)) as? [String: Any])
            let entry = try #require((json["ICD"] ?? json["layer"]) as? [String: Any], "\(manifest.lastPathComponent)")
            let library = try #require(entry["library_path"] as? String)
            // "./name" everywhere; the Windows SDK's own manifests write ".\name".
            #expect(library.hasPrefix("./") || library.hasPrefix(".\\"), "\(manifest.lastPathComponent): \(library)")
            let libraryURL = paths.resourceURL.appendingPathComponent(String(library.dropFirst(2)))
            #expect(FileManager.default.fileExists(atPath: libraryURL.path), "\(manifest.lastPathComponent): \(library)")
        }
    }

    @Test("The packaged loader loads and passes the version check, without a GPU driver")
    func testPackagedLoaderLoads() throws {
        let diagnostics = try VulkanEnvironmentManager.setupLoaderEnvironment(layout: .host)
        let paths = try VulkanSDKPaths(layout: .host, bundle: VulkanResourceBundle.bundle, fileManager: .default)
        #expect(diagnostics.activeLoadedDylibPath.hasSuffix(paths.loaderLibraryURL.lastPathComponent))
    }

    @Test("Setting the same paths again keeps a path-list variable unchanged; only missing paths are appended")
    func testRepeatedSetupAddsPathsOnce() {
        let key = "FRB_TEST_PATH_LIST"
        let list = { (paths: [String]) in paths.joined(separator: VulkanEnvironmentManager.pathListSeparator) }
        let extend = VulkanEnvironmentManager.setEnvironmentVariableExtendingValue
        #expect(extend(key, list(["a", "b"])) == list(["a", "b"]))
        #expect(extend(key, list(["a", "b"])) == list(["a", "b"]))
        #expect(extend(key, list(["b", "c"])) == list(["a", "b", "c"]))
    }

    @Test("Concurrent setup calls all get the same loader")
    func testConcurrentSetupAgrees() {
        let lock = NSLock()
        nonisolated(unsafe) var results = [String]()
        DispatchQueue.concurrentPerform(iterations: 32) { _ in
            let path = try? VulkanEnvironmentManager.setupLoaderEnvironment(layout: .host).activeLoadedDylibPath
            lock.withLock { results.append(path ?? "") }
        }
        #expect(results.count == 32)
        #expect(Set(results).count == 1)
        #expect(results.first?.isEmpty == false)
    }

    @Test(
        "The packaged loader lists the packaged layers, without a GPU driver",
        .enabled(
            if: !ProcessElevation.isElevated,
            "the Windows loader ignores VK_ADD_LAYER_PATH in an elevated process (GitHub's Windows runners run elevated)"
        )
    )
    func testPackagedLoaderListsPackagedLayers() throws {
        try VulkanEnvironmentManager.setupLoaderEnvironment(layout: .host)
        var count: UInt32 = 0
        #expect(vkEnumerateInstanceLayerProperties(&count, nil) == VK_SUCCESS)
        var properties = [VkLayerProperties](repeating: VkLayerProperties(), count: Int(count))
        #expect(vkEnumerateInstanceLayerProperties(&count, &properties) == VK_SUCCESS)
        let names = properties.map { property in
            withUnsafePointer(to: property.layerName) { $0.withMemoryRebound(to: CChar.self, capacity: 256) { String(cString: $0) } }
        }
        #expect(names.contains("VK_LAYER_KHRONOS_validation"), "\(names)")
    }
}
#endif

#endif // VULKAN_LOADER
