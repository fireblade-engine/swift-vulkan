//
// VulkanMoltenVK.swift
// Fireblade Engine
//
// Copyright © 2018-2026 Fireblade Team. All rights reserved.
// Licensed under the MIT License. See LICENSE file for details.
//

// The statically linked MoltenVK is called directly where no loader sits in between: iOS and tvOS always, macOS
// without the `VulkanLoader` trait (with it, the loader reaches MoltenVK as a dynamic driver).
#if (os(macOS) && !VULKAN_LOADER) || os(iOS) || os(tvOS)
import CVolk

/// MoltenVK's own entry point (`vk_icdGetInstanceProcAddr`). Not `vkGetInstanceProcAddr`: volk defines that symbol
/// as its function pointer variable, so the name cannot also name MoltenVK's function.
@_silgen_name("vk_icdGetInstanceProcAddr")
private func mvkIcdGetInstanceProcAddr(_ instance: VkInstance?, _ name: UnsafePointer<CChar>?) -> PFN_vkVoidFunction?

/// The `vkGetInstanceProcAddr` of the statically linked MoltenVK, for `volkInitializeCustom` or a windowing library.
/// - Returns: MoltenVK's entry point; calls through it reach MoltenVK without a Vulkan loader.
public func moltenVKGetInstanceProcAddr() -> PFN_vkGetInstanceProcAddr {
    { instance, name in mvkIcdGetInstanceProcAddr(instance, name) }
}

/// Starts volk from the statically linked MoltenVK: no loader is opened, no layer is enumerated.
public func volkInitializeMoltenVK() {
    volkInitializeCustom(moltenVKGetInstanceProcAddr())
}
#endif
