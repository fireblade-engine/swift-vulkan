#if VULKAN_LOADER

import Foundation
import Testing
@testable import Vulkan

@Test(
    "An instance with the packaged validation layer enabled is created",
    .enabled(if: VulkanDriverAvailability.isAvailable, "no Vulkan GPU driver on this machine"),
    .enabled(if: !ProcessElevation.isElevated, "the Windows loader ignores VK_ADD_LAYER_PATH in an elevated process")
)
func testInstanceWithValidationLayer() throws {
    try VulkanEnvironmentManager.setupLoaderEnvironment(layout: .host)
    var extensions: [String] = []
    #if os(macOS)
    extensions.append(VK_KHR_PORTABILITY_ENUMERATION_EXTENSION_NAME)
    #endif
    var instance: VkInstance?
    let result = ["VK_LAYER_KHRONOS_validation"].withUnsafeCStringBufferPointer { layers in
        extensions.withUnsafeCStringBufferPointer { extensionNames in
            var createInfo = VkInstanceCreateInfo()
            createInfo.sType = VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO
            #if os(macOS)
            createInfo.flags = UInt32(VK_INSTANCE_CREATE_ENUMERATE_PORTABILITY_BIT_KHR.rawValue)
            #endif
            createInfo.enabledLayerCount = UInt32(layers.count)
            createInfo.ppEnabledLayerNames = UnsafePointer(layers.baseAddress)
            createInfo.enabledExtensionCount = UInt32(extensionNames.count)
            createInfo.ppEnabledExtensionNames = UnsafePointer(extensionNames.baseAddress)
            return vkCreateInstance(&createInfo, nil, &instance)
        }
    }
    #expect(result == VK_SUCCESS, "vkCreateInstance with VK_LAYER_KHRONOS_validation: \(result)")
    let created = try #require(instance)
    volkLoadInstance(created)
    vkDestroyInstance(created, nil)
}

#endif // VULKAN_LOADER
