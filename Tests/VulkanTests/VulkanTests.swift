//
// VulkanTests.swift
// Fireblade Engine
//
// Copyright © 2018-2025 Fireblade Team. All rights reserved.
// Licensed under the MIT License. See LICENSE file for details.

#if VULKAN_LOADER

import Foundation
import Testing
@testable import Vulkan

@Test(.enabled(if: VulkanDriverAvailability.isAvailable, "no Vulkan loader or driver on this machine"))
func testVulkanInstanceAndPipeline() throws {
    try VulkanEnvironmentManager.setupLoaderEnvironment(layout: .host)

    var enabledExtensions: [String] = [
        VK_KHR_GET_PHYSICAL_DEVICE_PROPERTIES_2_EXTENSION_NAME
    ]
    #if os(macOS)
    enabledExtensions.append(VK_KHR_PORTABILITY_ENUMERATION_EXTENSION_NAME)
    #endif

    var instance: VkInstance?
    let result = enabledExtensions.withUnsafeCStringBufferPointer { extBuffer in
        var createInfo = VkInstanceCreateInfo()
        createInfo.sType = VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO
        createInfo.pNext = nil
        #if os(macOS)
        createInfo.flags = UInt32(VK_INSTANCE_CREATE_ENUMERATE_PORTABILITY_BIT_KHR.rawValue)
        #endif
        createInfo.pApplicationInfo = nil
        createInfo.enabledLayerCount = 0
        createInfo.ppEnabledLayerNames = nil
        createInfo.enabledExtensionCount = UInt32(extBuffer.count)
        createInfo.ppEnabledExtensionNames = UnsafePointer(extBuffer.baseAddress)

        var inst: VkInstance?
        let res = vkCreateInstance(&createInfo, nil, &inst)
        instance = inst
        return res
    }

    #expect(result == VK_SUCCESS, "Failed to create instance: \(result)")
    let actualInstance = try #require(instance)

    volkLoadInstance(actualInstance)

    // Verify physical device enumeration
    var deviceCount: UInt32 = 0
    let enumResult = vkEnumeratePhysicalDevices(actualInstance, &deviceCount, nil)
    #expect(enumResult == VK_SUCCESS)
    #expect(deviceCount > 0, "No physical devices found")

    var devices = [VkPhysicalDevice?](repeating: nil, count: Int(deviceCount))
    _ = vkEnumeratePhysicalDevices(actualInstance, &deviceCount, &devices)

    let physicalDevice = try #require(devices.first ?? nil)

    var props = VkPhysicalDeviceProperties()
    vkGetPhysicalDeviceProperties(physicalDevice, &props)

    // Verify queue family selection
    var queueFamilyCount: UInt32 = 0
    vkGetPhysicalDeviceQueueFamilyProperties(physicalDevice, &queueFamilyCount, nil)
    #expect(queueFamilyCount > 0)

    var queueFamilies = [VkQueueFamilyProperties](repeating: VkQueueFamilyProperties(), count: Int(queueFamilyCount))
    vkGetPhysicalDeviceQueueFamilyProperties(physicalDevice, &queueFamilyCount, &queueFamilies)

    var graphicsQueueFamilyIndex: UInt32?
    for (i, queueFamily) in queueFamilies.enumerated() where (queueFamily.queueFlags & VkQueueFlags(VK_QUEUE_GRAPHICS_BIT.rawValue)) != 0 {
        graphicsQueueFamilyIndex = UInt32(i)
        break
    }
    let queueFamilyIndex = try #require(graphicsQueueFamilyIndex)

    // Verify logical device creation & VolkDeviceTable loading
    var queuePriority: Float = 1.0
    var queueCreateInfo = VkDeviceQueueCreateInfo()
    queueCreateInfo.sType = VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO
    queueCreateInfo.queueFamilyIndex = queueFamilyIndex
    queueCreateInfo.queueCount = 1
    withUnsafePointer(to: &queuePriority) { queueCreateInfo.pQueuePriorities = $0 }

    var deviceExtensions = [String]()
    #if os(macOS)
    deviceExtensions.append("VK_KHR_portability_subset")
    #endif

    var deviceCreateInfo = VkDeviceCreateInfo()
    deviceCreateInfo.sType = VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO
    withUnsafePointer(to: &queueCreateInfo) { deviceCreateInfo.pQueueCreateInfos = $0 }
    deviceCreateInfo.queueCreateInfoCount = 1

    var logicalDevice: VkDevice?
    let deviceResult = deviceExtensions.withUnsafeCStringBufferPointer { buffer in
        deviceCreateInfo.enabledExtensionCount = UInt32(buffer.count)
        deviceCreateInfo.ppEnabledExtensionNames = UnsafePointer(buffer.baseAddress)
        return vkCreateDevice(physicalDevice, &deviceCreateInfo, nil, &logicalDevice)
    }

    #expect(deviceResult == VK_SUCCESS)
    let dev = try #require(logicalDevice)

    var dispatchTable = VolkDeviceTable()
    volkLoadDeviceTable(&dispatchTable, dev)

    vkDestroyDevice(dev, nil)
    vkDestroyInstance(actualInstance, nil)
}

#endif // VULKAN_LOADER
