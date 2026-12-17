#if os(macOS) && !VULKAN_LOADER
import Testing
import Vulkan

/// Without the VulkanLoader trait macOS calls the statically linked MoltenVK; no loader is opened.
@Test
func testVolkStartsFromStaticMoltenVK() {
    volkInitializeMoltenVK()
    #expect(vkCreateInstance != nil)
    var version: UInt32 = 0
    #expect(vkEnumerateInstanceVersion(&version) == VK_SUCCESS)
    #expect(VK_API_VERSION_MAJOR(version) == 1)
}
#endif
