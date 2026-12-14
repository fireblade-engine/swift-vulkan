import Foundation
import Testing
@testable import Vulkan

#if os(macOS) // the packaged Vulkan runtime files
@Suite("Vulkan SDK Paths Resolution & Layout Tests")
struct VulkanSDKPathsTests {

    @Test("The package's resources hold the loader, the MoltenVK driver and the validation layers")
    func testDefaultInitialization() throws {
        let paths = try VulkanSDKPaths(layout: .macOS, bundle: VulkanResourceBundle.bundle, fileManager: .default)
        #expect(FileManager.default.fileExists(atPath: paths.icdJsonURL.path))
        #expect(FileManager.default.fileExists(atPath: paths.driverLibraryURL.path))
        #expect(FileManager.default.fileExists(atPath: paths.loaderLibraryURL.path))
        let layers = paths.explicitLayerManifestURLs.map(\.lastPathComponent)
        #expect(layers.contains("VkLayer_khronos_validation.json"))
    }

    @Test("A bundle without the runtime files throws resourceNotFound")
    func testMissingResourcesThrows() {
        let emptyBundle = Bundle(for: NSNull.self)
        #expect(throws: VulkanLoaderEnvironmentError.self) {
            try VulkanSDKPaths(layout: .macOS, bundle: emptyBundle, fileManager: .default)
        }
    }

    @Test("A layout naming a missing file throws resourceNotFound")
    func testCustomLayoutMissingFileThrows() {
        let missingLayout = VulkanSDKLayout(
            icdJsonRelativePath: "non_existent_icd.json",
            driverLibraryRelativePath: "libMoltenVK.dylib",
            loaderLibraryPath: "libvulkan.1.dylib"
        )
        #expect(throws: VulkanLoaderEnvironmentError.self) {
            try VulkanSDKPaths(layout: missingLayout, bundle: VulkanResourceBundle.bundle, fileManager: .default)
        }
    }

    @Test("Every runtime manifest names its library by file name, next to it")
    func testManifestsReferToFlatLibraries() throws {
        let paths = try VulkanSDKPaths(layout: .macOS, bundle: VulkanResourceBundle.bundle, fileManager: .default)
        for manifest in [paths.icdJsonURL] + paths.explicitLayerManifestURLs {
            let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: manifest)) as? [String: Any])
            let entry = try #require((json["ICD"] ?? json["layer"]) as? [String: Any], "\(manifest.lastPathComponent)")
            let library = try #require(entry["library_path"] as? String)
            #expect(library.hasPrefix("./"), "\(manifest.lastPathComponent): \(library)")
            let libraryURL = paths.resourceURL.appendingPathComponent(String(library.dropFirst(2)))
            #expect(FileManager.default.fileExists(atPath: libraryURL.path), "\(manifest.lastPathComponent): \(library)")
        }
    }
}
#endif
