import Vulkan

/// Whether tests that create a Vulkan instance can run here. macOS always can: the package carries its loader and
/// the MoltenVK driver. Windows and Linux need the system loader, which CI runners without a GPU driver lack.
enum VulkanDriverAvailability {
    static let isAvailable: Bool = {
        #if os(macOS)
        true
        #elseif os(Windows) || os(Linux)
        volkInitialize() == VK_SUCCESS
        #else
        false
        #endif
    }()
}
