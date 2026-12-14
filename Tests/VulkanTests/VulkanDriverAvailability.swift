import Vulkan

/// Whether tests that set up the loader and create a Vulkan instance can run here. macOS always can: the package
/// carries its loader and the MoltenVK driver. Windows and Linux use the system loader, which must exist and implement
/// the headers' API major and minor version (setup refuses older loaders); CI runners have none or an older one.
enum VulkanDriverAvailability {
    static let isAvailable: Bool = {
        #if os(macOS)
        true
        #elseif os(Windows) || os(Linux)
        guard volkInitialize() == VK_SUCCESS, let version = vulkanApiVersionString() else { return false }
        let expected = VulkanExpectedVersions.current.vulkanApiVersion
        return version.split(separator: ".").prefix(2) == expected.split(separator: ".").prefix(2)
        #else
        false
        #endif
    }()
}
