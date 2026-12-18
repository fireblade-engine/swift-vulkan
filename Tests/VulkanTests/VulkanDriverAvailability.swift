#if VULKAN_LOADER

import Vulkan

/// Whether tests that create a Vulkan instance can run here: the packaged loader must find a GPU driver. macOS always
/// can (the package carries MoltenVK); Windows and Linux need the system's GPU driver, which CI runners lack.
enum VulkanDriverAvailability {
    static let isAvailable: Bool = {
        #if os(macOS)
        true
        #elseif os(Windows) || os(Linux)
        do {
            try VulkanEnvironmentManager.setupLoaderEnvironment(layout: .host)
        } catch {
            return false
        }
        var createInfo = VkInstanceCreateInfo()
        createInfo.sType = VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO
        var instance: VkInstance?
        guard vkCreateInstance(&createInfo, nil, &instance) == VK_SUCCESS, let instance else { return false }
        volkLoadInstance(instance)
        var count: UInt32 = 0
        let result = vkEnumeratePhysicalDevices(instance, &count, nil)
        vkDestroyInstance(instance, nil)
        return result == VK_SUCCESS && count > 0
        #else
        false
        #endif
    }()
}

#endif // VULKAN_LOADER
