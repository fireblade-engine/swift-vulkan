import Foundation

/// The resources of the Vulkan loader runtime: the loader, the layers and their manifests (on macOS also the MoltenVK
/// driver), which the `VulkanRuntimeFiles` plugin copies from the CVolk archive. Only the `Vulkan` module uses it,
/// and only with the `VulkanLoader` trait.
public enum VulkanLoaderRuntime {
    /// The package's resource bundle.
    public static var bundle: Bundle { Bundle.module }
}
