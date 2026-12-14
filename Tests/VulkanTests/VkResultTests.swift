import Foundation
import Testing
@testable import Vulkan

@Suite("Vulkan Result Name & Description Tests")
struct VkResultTests {
    @Test("Verify VkResult names map to exact Khronos string identifiers")
    func testVkResultNames() {
        #expect(vkResultName(VK_SUCCESS) == "VK_SUCCESS")
        #expect(vkResultName(VK_ERROR_EXTENSION_NOT_PRESENT) == "VK_ERROR_EXTENSION_NOT_PRESENT")
        #expect(vkResultName(VK_ERROR_INITIALIZATION_FAILED) == "VK_ERROR_INITIALIZATION_FAILED")
        #expect(vkResultName(VK_ERROR_DEVICE_LOST) == "VK_ERROR_DEVICE_LOST")
        #expect(vkResultName(VK_ERROR_LAYER_NOT_PRESENT) == "VK_ERROR_LAYER_NOT_PRESENT")
        #expect(vkResultName(VK_ERROR_OUT_OF_DATE_KHR) == "VK_ERROR_OUT_OF_DATE_KHR")
        #expect(vkResultName(VK_SUBOPTIMAL_KHR) == "VK_SUBOPTIMAL_KHR")
    }

    @Test("Verify VkResult description includes both name and numeric code")
    func testVkResultDescription() {
        let notPresent = VK_ERROR_EXTENSION_NOT_PRESENT
        #expect(vkResultDescription(notPresent) == "VK_ERROR_EXTENSION_NOT_PRESENT (code: -7)")

        let success = VK_SUCCESS
        #expect(vkResultDescription(success) == "VK_SUCCESS (code: 0)")
    }

    @Test("Verify VkError localized description formats correctly")
    func testVkErrorDescription() {
        let error = VkError(result: VK_ERROR_EXTENSION_NOT_PRESENT)
        #expect(error.errorDescription == "Vulkan Error: VK_ERROR_EXTENSION_NOT_PRESENT (code: -7)")
    }
}
