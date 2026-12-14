//
// VkResult+Description.swift
// Fireblade Engine
//
// Copyright © 2018-2026 Fireblade Team. All rights reserved.
// Licensed under GNU General Public License v3.0. See LICENSE file for details.
//

import CVolk
import Foundation

/// Returns the standard Khronos symbolic identifier string for a given Vulkan result code.
///
/// Converts a raw `VkResult` enum value into its official C preprocessor symbol name (e.g. `VK_SUCCESS`,
/// `VK_ERROR_OUT_OF_DEVICE_MEMORY`), aiding in human-readable debugging and error diagnostics.
///
/// - Parameter result: The `VkResult` code to map.
/// - Returns: The exact Khronos symbolic representation of the result code.
public func vkResultName(_ result: VkResult) -> String {
    switch result {
    case VK_SUCCESS:
        "VK_SUCCESS"
    case VK_NOT_READY:
        "VK_NOT_READY"
    case VK_TIMEOUT:
        "VK_TIMEOUT"
    case VK_EVENT_SET:
        "VK_EVENT_SET"
    case VK_EVENT_RESET:
        "VK_EVENT_RESET"
    case VK_INCOMPLETE:
        "VK_INCOMPLETE"
    case VK_ERROR_OUT_OF_HOST_MEMORY:
        "VK_ERROR_OUT_OF_HOST_MEMORY"
    case VK_ERROR_OUT_OF_DEVICE_MEMORY:
        "VK_ERROR_OUT_OF_DEVICE_MEMORY"
    case VK_ERROR_INITIALIZATION_FAILED:
        "VK_ERROR_INITIALIZATION_FAILED"
    case VK_ERROR_DEVICE_LOST:
        "VK_ERROR_DEVICE_LOST"
    case VK_ERROR_MEMORY_MAP_FAILED:
        "VK_ERROR_MEMORY_MAP_FAILED"
    case VK_ERROR_LAYER_NOT_PRESENT:
        "VK_ERROR_LAYER_NOT_PRESENT"
    case VK_ERROR_EXTENSION_NOT_PRESENT:
        "VK_ERROR_EXTENSION_NOT_PRESENT"
    case VK_ERROR_FEATURE_NOT_PRESENT:
        "VK_ERROR_FEATURE_NOT_PRESENT"
    case VK_ERROR_INCOMPATIBLE_DRIVER:
        "VK_ERROR_INCOMPATIBLE_DRIVER"
    case VK_ERROR_TOO_MANY_OBJECTS:
        "VK_ERROR_TOO_MANY_OBJECTS"
    case VK_ERROR_FORMAT_NOT_SUPPORTED:
        "VK_ERROR_FORMAT_NOT_SUPPORTED"
    case VK_ERROR_FRAGMENTED_POOL:
        "VK_ERROR_FRAGMENTED_POOL"
    case VK_ERROR_UNKNOWN:
        "VK_ERROR_UNKNOWN"
    case VK_ERROR_OUT_OF_POOL_MEMORY:
        "VK_ERROR_OUT_OF_POOL_MEMORY"
    case VK_ERROR_INVALID_EXTERNAL_HANDLE:
        "VK_ERROR_INVALID_EXTERNAL_HANDLE"
    case VK_ERROR_FRAGMENTATION:
        "VK_ERROR_FRAGMENTATION"
    case VK_ERROR_INVALID_OPAQUE_CAPTURE_ADDRESS:
        "VK_ERROR_INVALID_OPAQUE_CAPTURE_ADDRESS"
    case VK_PIPELINE_COMPILE_REQUIRED:
        "VK_PIPELINE_COMPILE_REQUIRED"
    case VK_ERROR_SURFACE_LOST_KHR:
        "VK_ERROR_SURFACE_LOST_KHR"
    case VK_ERROR_NATIVE_WINDOW_IN_USE_KHR:
        "VK_ERROR_NATIVE_WINDOW_IN_USE_KHR"
    case VK_SUBOPTIMAL_KHR:
        "VK_SUBOPTIMAL_KHR"
    case VK_ERROR_OUT_OF_DATE_KHR:
        "VK_ERROR_OUT_OF_DATE_KHR"
    case VK_ERROR_INCOMPATIBLE_DISPLAY_KHR:
        "VK_ERROR_INCOMPATIBLE_DISPLAY_KHR"
    case VK_ERROR_VALIDATION_FAILED_EXT:
        "VK_ERROR_VALIDATION_FAILED_EXT"
    case VK_ERROR_INVALID_SHADER_NV:
        "VK_ERROR_INVALID_SHADER_NV"
    case VK_ERROR_IMAGE_USAGE_NOT_SUPPORTED_KHR:
        "VK_ERROR_IMAGE_USAGE_NOT_SUPPORTED_KHR"
    case VK_ERROR_VIDEO_PICTURE_LAYOUT_NOT_SUPPORTED_KHR:
        "VK_ERROR_VIDEO_PICTURE_LAYOUT_NOT_SUPPORTED_KHR"
    case VK_ERROR_VIDEO_PROFILE_OPERATION_NOT_SUPPORTED_KHR:
        "VK_ERROR_VIDEO_PROFILE_OPERATION_NOT_SUPPORTED_KHR"
    case VK_ERROR_VIDEO_PROFILE_FORMAT_NOT_SUPPORTED_KHR:
        "VK_ERROR_VIDEO_PROFILE_FORMAT_NOT_SUPPORTED_KHR"
    case VK_ERROR_VIDEO_PROFILE_CODEC_NOT_SUPPORTED_KHR:
        "VK_ERROR_VIDEO_PROFILE_CODEC_NOT_SUPPORTED_KHR"
    case VK_ERROR_VIDEO_STD_VERSION_NOT_SUPPORTED_KHR:
        "VK_ERROR_VIDEO_STD_VERSION_NOT_SUPPORTED_KHR"
    case VK_ERROR_INVALID_DRM_FORMAT_MODIFIER_PLANE_LAYOUT_EXT:
        "VK_ERROR_INVALID_DRM_FORMAT_MODIFIER_PLANE_LAYOUT_EXT"
    case VK_ERROR_NOT_PERMITTED_KHR:
        "VK_ERROR_NOT_PERMITTED_KHR"
    case VK_ERROR_FULL_SCREEN_EXCLUSIVE_MODE_LOST_EXT:
        "VK_ERROR_FULL_SCREEN_EXCLUSIVE_MODE_LOST_EXT"
    case VK_THREAD_IDLE_KHR:
        "VK_THREAD_IDLE_KHR"
    case VK_THREAD_DONE_KHR:
        "VK_THREAD_DONE_KHR"
    case VK_OPERATION_DEFERRED_KHR:
        "VK_OPERATION_DEFERRED_KHR"
    case VK_OPERATION_NOT_DEFERRED_KHR:
        "VK_OPERATION_NOT_DEFERRED_KHR"
    case VK_ERROR_COMPRESSION_EXHAUSTED_EXT:
        "VK_ERROR_COMPRESSION_EXHAUSTED_EXT"
    case VK_ERROR_INCOMPATIBLE_SHADER_BINARY_EXT:
        "VK_ERROR_INCOMPATIBLE_SHADER_BINARY_EXT"
    default:
        "VK_UNKNOWN_RESULT_\(result.rawValue)"
    }
}

/// Returns a formatted description including both symbolic name and integer value for a `VkResult`.
///
/// - Parameter result: The `VkResult` code to format.
/// - Returns: A string formatted as `<SYMBOLIC_NAME> (code: <RAW_VALUE>)`.
public func vkResultDescription(_ result: VkResult) -> String {
    "\(vkResultName(result)) (code: \(result.rawValue))"
}

extension VkResult: @retroactive CustomStringConvertible, @retroactive CustomDebugStringConvertible {
    /// The standard Khronos symbolic identifier name for this result code.
    public var name: String {
        vkResultName(self)
    }

    /// A human-readable description string including the symbolic name and numeric code.
    public var description: String {
        vkResultDescription(self)
    }

    /// A debug description matching `description`.
    public var debugDescription: String {
        description
    }
}

extension VkError: LocalizedError, CustomStringConvertible {
    /// A localized description of the Vulkan error suitable for user-facing and diagnostic logs.
    public var errorDescription: String? {
        "Vulkan Error: \(vkResultDescription(result))"
    }

    /// A string representation of the Vulkan error.
    public var description: String {
        "Vulkan Error: \(vkResultDescription(result))"
    }
}
