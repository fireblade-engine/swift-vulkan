//
// Vulkan.swift
// Fireblade Engine
//
// Copyright © 2018-2026 Fireblade Team. All rights reserved.
// Licensed under the MIT License. See LICENSE file for details.
//

import Foundation
@_exported import CVolk

// On macOS the static MoltenVK is only linked, not imported: its Vulkan headers differ from the SDK's in CVolk.
#if canImport(CMoltenVK) && !os(macOS)
@_exported import CMoltenVK
#endif

#if VULKAN_LOADER && (canImport(Darwin) || os(Windows) || os(Linux))
import VulkanLoaderRuntime

/// Namespace providing access to the Vulkan runtime files of the package (trait `VulkanLoader` only).
public enum VulkanResourceBundle {
    /// The package's resource bundle: it holds the Vulkan loader, the layers and their manifests (on macOS also the
    /// MoltenVK driver), which the `VulkanRuntimeFiles` plugin copies from the CVolk archive.
    public static var bundle: Bundle { VulkanLoaderRuntime.bundle }
}
#endif

/// The Vulkan SDK version the package was built from, and the header and API versions it implies.
public struct VulkanExpectedVersions: Sendable, Equatable {
    /// The LunarG SDK version (e.g. "1.4.363.0"), recorded in the CVolk archive when it was built.
    public let sdkVersion: String
    /// The Vulkan header patch version (`VK_HEADER_VERSION`, e.g. "363"); volk must be generated for the same one.
    public let vulkanHeaderVersion: String
    /// The Vulkan API version of the headers (e.g. "1.4.363"); a driver must report the same major and minor version.
    public let vulkanApiVersion: String

    /// The versions of this build.
    public static let current = Self(
        sdkVersion: FRB_VULKAN_SDK_VERSION,
        vulkanHeaderVersion: String(VK_HEADER_VERSION),
        vulkanApiVersion: FRB_VULKAN_API_VERSION
    )
}

/// Represents an error returned by a Vulkan C API invocation.
public struct VkError: Swift.Error {
    /// The underlying raw `VkResult` status code.
    public let result: VkResult

    /// Initializes a `VkError` wrapping the specified `VkResult`.
    /// - Parameter result: The Vulkan result status code.
    public init(result: VkResult) {
        self.result = result
    }
}

/// Queries the maximum Vulkan API version supported by the loaded Vulkan instance implementation.
/// - Returns: An integer encoded using Vulkan version bit layout.
/// - Throws: `VkError` if `vkEnumerateInstanceVersion` returns a non-success status code.
public func vulkanVersion() throws -> UInt32 {
    var apiVersion: UInt32 = 0
    let result = vkEnumerateInstanceVersion(&apiVersion)
    guard result == VK_SUCCESS else {
        throw VkError(result: result)
    }
    return apiVersion
}

/// Queries the active Vulkan instance API version via volk meta-loader and formats it as a `Major.Minor.Patch` string.
/// - Returns: A formatted version string (e.g., "1.4.304"), or `nil` if volk is uninitialized.
public func vulkanApiVersionString() -> String? {
    let ver = volkGetInstanceVersion()
    guard ver != 0 else { return nil }
    let major = VK_API_VERSION_MAJOR(ver)
    let minor = VK_API_VERSION_MINOR(ver)
    let patch = VK_API_VERSION_PATCH(ver)
    return "\(major).\(minor).\(patch)"
}

/// Returns the compile-time Volk header patch version as a string.
/// - Returns: A string representing `VOLK_HEADER_VERSION`.
public func volkHeaderVersionString() -> String {
    String(VOLK_HEADER_VERSION)
}

/// Constructs a packed 32-bit Vulkan version number from major, minor, and patch components.
/// - Parameters:
///   - major: The major version component.
///   - minor: The minor version component.
///   - patch: The patch version component.
/// - Returns: The packed 32-bit version integer.
public func VK_MAKE_VERSION(_ major: UInt32, _ minor: UInt32, _ patch: UInt32) -> UInt32 {
    (major << 22) | (minor << 12) | patch
}

/// Extracts the major version component from a packed 32-bit Vulkan version integer.
/// - Parameter version: The packed Vulkan version integer.
/// - Returns: The major version number.
public func VK_API_VERSION_MAJOR(_ version: UInt32) -> UInt32 {
    version >> 22
}

/// Extracts the minor version component from a packed 32-bit Vulkan version integer.
/// - Parameter version: The packed Vulkan version integer.
/// - Returns: The minor version number.
public func VK_API_VERSION_MINOR(_ version: UInt32) -> UInt32 {
    (version >> 12) & 0x3FF
}

/// Extracts the patch version component from a packed 32-bit Vulkan version integer.
/// - Parameter version: The packed Vulkan version integer.
/// - Returns: The patch version number.
public func VK_API_VERSION_PATCH(_ version: UInt32) -> UInt32 {
    version & 0xFFF
}

/// Constructs a packed 32-bit Vulkan API version number including variant, major, minor, and patch components.
/// - Parameters:
///   - variant: The API variant identifier.
///   - major: The major version component.
///   - minor: The minor version component.
///   - patch: The patch version component.
/// - Returns: The packed 32-bit API version integer.
public func VK_MAKE_API_VERSION(_ variant: UInt32, _ major: UInt32, _ minor: UInt32, _ patch: UInt32) -> UInt32 {
    (variant << 29) | (major << 22) | (minor << 12) | patch
}

/// Vulkan 1.0 packed API version constant.
public let VK_API_VERSION_1_0 = VK_MAKE_API_VERSION(0, 1, 0, 0)
/// Vulkan 1.1 packed API version constant.
public let VK_API_VERSION_1_1 = VK_MAKE_API_VERSION(0, 1, 1, 0)
/// Vulkan 1.2 packed API version constant.
public let VK_API_VERSION_1_2 = VK_MAKE_API_VERSION(0, 1, 2, 0)
/// Vulkan 1.3 packed API version constant.
public let VK_API_VERSION_1_3 = VK_MAKE_API_VERSION(0, 1, 3, 0)

/// Enumerates and dumps available Vulkan instance layers to stdout for debugging.
public func dumpInstanceLayerProperties() {
    var propertyCount: UInt32 = 0
    var result = vkEnumerateInstanceLayerProperties(&propertyCount, nil)
    guard result == VK_SUCCESS else { return }
    let availableLayers = [VkLayerProperties](unsafeUninitializedCapacity: Int(propertyCount)) { buffer, written in
        result = vkEnumerateInstanceLayerProperties(&propertyCount, buffer.baseAddress)
        if result == VK_SUCCESS {
            written = Int(propertyCount)
        } else {
            written = 0
        }
    }
    let layers = availableLayers.compactMap { String(cTuple: $0.layerName) }.sorted()
    dump(layers)
}

/// Enumerates and dumps available Vulkan instance extensions to stdout for debugging.
public func dumpInstanceExtensionProperties() {
    var extensionCount: UInt32 = 0
    var result = vkEnumerateInstanceExtensionProperties(nil, &extensionCount, nil)
    guard result == VK_SUCCESS else { return }

    let availableExtensions = [VkExtensionProperties](unsafeUninitializedCapacity: Int(extensionCount)) { buffer, written in
        result = vkEnumerateInstanceExtensionProperties(nil, &extensionCount, buffer.baseAddress)
        if result == VK_SUCCESS {
            written = Int(extensionCount)
        } else {
            written = 0
        }
    }

    let exts = availableExtensions.compactMap { String(cTuple: $0.extensionName) }.sorted()
    dump(exts)
}

/// Enumerates all available Vulkan physical devices for the specified instance.
/// - Parameter instance: The initialized Vulkan instance.
/// - Returns: An array of `VkPhysicalDevice` handles.
public func vkEnumeratePhysicalDevices(_ instance: VkInstance) -> [VkPhysicalDevice] {
    var physicalDeviceCount: UInt32 = 0
    guard let fnEnumerate = vkEnumeratePhysicalDevices else { return [] }
    var result = fnEnumerate(instance, &physicalDeviceCount, nil)
    guard result == VK_SUCCESS else { return [] }

    return [VkPhysicalDevice?](unsafeUninitializedCapacity: Int(physicalDeviceCount)) { buffer, written in
        result = fnEnumerate(instance, &physicalDeviceCount, buffer.baseAddress)
        if result == VK_SUCCESS {
            written = Int(physicalDeviceCount)
        } else {
            written = 0
        }
    }.compactMap(\.self)
}

/// Creates a Vulkan debug utils messenger object using the `VK_EXT_debug_utils` extension.
/// - Parameters:
///   - instance: The Vulkan instance.
///   - messageType: Filter flags indicating which types of messages trigger the callback.
///   - messengerCallback: The user callback function invoked when diagnostic messages are generated.
/// - Returns: The created `VkDebugUtilsMessengerEXT` handle.
/// - Throws: `VkError` if the extension proc address cannot be loaded or creation fails.
public func makeDebugMessenger(
    instance: VkInstance,
    messageType: VkDebugUtilsMessageTypeFlagBitsEXT,
    messengerCallback: @escaping PFN_vkDebugUtilsMessengerCallbackEXT
) throws -> VkDebugUtilsMessengerEXT {
    var createInfo = VkDebugUtilsMessengerCreateInfoEXT()
    createInfo.sType = VK_STRUCTURE_TYPE_DEBUG_UTILS_MESSENGER_CREATE_INFO_EXT

    let messageSeverity =
        VkDebugUtilsMessageSeverityFlagBitsEXT(rawValue:
            VK_DEBUG_UTILS_MESSAGE_SEVERITY_VERBOSE_BIT_EXT.rawValue |
                VK_DEBUG_UTILS_MESSAGE_SEVERITY_INFO_BIT_EXT.rawValue |
                VK_DEBUG_UTILS_MESSAGE_SEVERITY_WARNING_BIT_EXT.rawValue |
                VK_DEBUG_UTILS_MESSAGE_SEVERITY_ERROR_BIT_EXT.rawValue)

    createInfo.messageSeverity = UInt32(messageSeverity.rawValue)
    createInfo.messageType = UInt32(messageType.rawValue)
    createInfo.pfnUserCallback = messengerCallback

    guard let dynFuncPtr = vkGetInstanceProcAddr(instance, "vkCreateDebugUtilsMessengerEXT") else {
        throw VkError(result: VK_ERROR_EXTENSION_NOT_PRESENT)
    }

    let fnCreateDebugUtilsMessenger = unsafeBitCast(dynFuncPtr, to: PFN_vkCreateDebugUtilsMessengerEXT.self)

    var _messenger: VkDebugUtilsMessengerEXT?
    let result = fnCreateDebugUtilsMessenger(instance, &createInfo, nil, &_messenger)

    guard result == VK_SUCCESS, let messenger = _messenger else {
        throw VkError(result: result)
    }

    return messenger
}

/// Destroys a Vulkan debug utils messenger handle using dynamic function lookup.
/// - Parameters:
///   - instance: The Vulkan instance owning the messenger.
///   - messenger: The debug utils messenger handle to destroy.
///   - pAllocator: Optional custom host memory allocation callbacks.
public func destroyDebugUtilsMessengerEXT(
    _ instance: VkInstance?,
    _ messenger: VkDebugUtilsMessengerEXT?,
    _ pAllocator: UnsafePointer<VkAllocationCallbacks>?
) {
    guard let instance, let messenger,
          let dynFuncPtr = vkGetInstanceProcAddr(instance, "vkDestroyDebugUtilsMessengerEXT") else {
        return
    }

    let fn = unsafeBitCast(dynFuncPtr, to: PFN_vkDestroyDebugUtilsMessengerEXT.self)
    fn(instance, messenger, pAllocator)
}

