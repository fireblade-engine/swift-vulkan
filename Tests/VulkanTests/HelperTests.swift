import Testing
@testable import Vulkan

@Suite("HelperTests")
struct HelperTests {
    @Test("withUnsafeCStringBufferPointer with empty array")
    func testEmptyArray() {
        let empty = [String]()
        empty.withUnsafeCStringBufferPointer { buffer in
            #expect(buffer.count == 0)
            #expect(buffer.baseAddress == nil)
        }
    }

    @Test("withUnsafeCStringBufferPointer with single string")
    func testSingleString() throws {
        let input = ["VK_KHR_surface"]
        try input.withUnsafeCStringBufferPointer { buffer in
            #expect(buffer.count == 1)
            let pointer = try #require(buffer[0])
            #expect(String(cString: pointer) == "VK_KHR_surface")
        }
    }

    @Test("withUnsafeCStringBufferPointer with multiple strings")
    func testMultipleStrings() {
        let input = ["VK_KHR_surface", "VK_EXT_metal_surface", "VK_KHR_portability_enumeration"]
        input.withUnsafeCStringBufferPointer { buffer in
            #expect(buffer.count == 3)
            let parsed = buffer.compactMap { $0.map { String(cString: $0) } }
            #expect(parsed == input)
        }
    }

    @Test("withUnsafeCStringBufferPointer with empty strings and unicode")
    func testEdgeCaseStrings() throws {
        let input = ["", "VK_EXT_debug_utils", "🚀_unicode_string"]
        try input.withUnsafeCStringBufferPointer { buffer in
            #expect(buffer.count == 3)
            let first = try #require(buffer[0])
            let second = try #require(buffer[1])
            let third = try #require(buffer[2])
            #expect(String(cString: first) == "")
            #expect(String(cString: second) == "VK_EXT_debug_utils")
            #expect(String(cString: third) == "🚀_unicode_string")
        }
    }

    @Test("withUnsafeCStringBufferPointer error propagation")
    func testErrorPropagation() {
        struct TestError: Error, Equatable {}
        let input = ["VK_KHR_surface"]
        #expect(throws: TestError.self) {
            try input.withUnsafeCStringBufferPointer { _ in
                throw TestError()
            }
        }
    }

    @Test("withUnsafeCStringBufferPointer large scale dataset")
    func testLargeScaleDataset() throws {
        var input = [String]()
        for i in 0..<1000 {
            input.append("VK_EXTENSION_\(i)")
        }
        try input.withUnsafeCStringBufferPointer { buffer in
            #expect(buffer.count == 1000)
            for (index, ptr) in buffer.enumerated() {
                let pointer = try #require(ptr)
                #expect(String(cString: pointer) == input[index])
            }
        }
    }
}
