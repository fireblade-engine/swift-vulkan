//
// VulkanLoaderEnvironmentError.swift
// Fireblade Engine
//
// Copyright © 2018-2026 Fireblade Team. All rights reserved.
// Licensed under GNU General Public License v3.0. See LICENSE file for details.
//

import Foundation

/// Typed errors emitted during Vulkan SDK environment configuration, resource validation, or library loading.
public enum VulkanLoaderEnvironmentError: Swift.Error, Sendable, Equatable {
    /// A required embedded resource (such as an ICD JSON manifest or layer dylib) was not found at the specified path.
    case resourceNotFound(path: String)
    /// A required resource exists but could not be read.
    case resourceUnreadable(path: String)
    /// Dynamic library loading via `dlopen` or symbol lookup via `dlsym` failed for the specified library.
    case libraryLoadFailed(path: String, reason: String)
    /// Setting a required process environment variable (e.g. `VK_DRIVER_FILES`) failed.
    case environmentVariableFailed(key: String, expectedValue: String)
    /// The Volk header patch version does not match the Vulkan header version the package was built for.
    case headerVersionMismatch(expected: String, actual: String)
    /// The runtime Vulkan driver version does not match the expected API specification version.
    case driverVersionMismatch(expected: String, actual: String, libraryPath: String)
    /// An unhermetic system Vulkan library was detected instead of the hermetic bundled SDK library.
    case systemLibraryContaminationDetected(path: String)
}
