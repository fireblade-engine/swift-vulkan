//
// Helper.swift
// Fireblade Engine
//
// Copyright © 2018-2026 Fireblade Team. All rights reserved.
// Licensed under GNU General Public License v3.0. See LICENSE file for details.
//

import Foundation

extension String {
    /// Initializes an optional UTF-8 `String` from a fixed-size C tuple of character types (`CChar` or `UInt8`).
    ///
    /// Fixed-size C character arrays (such as `char deviceName[256]` or `char layerName[256]` in Vulkan structures)
    /// are imported into Swift as fixed-size C tuples. This failable initializer safely rebinds memory without
    /// heap allocations or runtime reflection (`Mirror`), locating the first null-terminator (`0`) and decoding
    /// the valid UTF-8 slice.
    ///
    /// - Parameter cTuple: A fixed-size C tuple holding character bytes.
    /// - Returns: A decoded `String`, or `nil` if the tuple has size zero or contains invalid UTF-8 byte sequences.
    public init?<T>(cTuple: T) {
        let size = MemoryLayout<T>.size
        guard size > 0 else {
            return nil
        }
        var tuple = cTuple
        guard let decoded = withUnsafeBytes(of: &tuple, { rawPtr -> String? in
            let buffer = rawPtr.bindMemory(to: UInt8.self)
            if let nullIndex = buffer.firstIndex(of: 0) {
                return String(bytes: buffer[..<nullIndex], encoding: .utf8)
            } else {
                return String(bytes: buffer, encoding: .utf8)
            }
        }) else {
            return nil
        }
        self = decoded
    }
}

extension [String] {
    /// Safely executes a closure with an `UnsafeBufferPointer` of null-terminated C-string pointers (`UnsafePointer<CChar>?`)
    /// corresponding to the elements of the string collection.
    ///
    /// Memory is allocated contiguously and safely scoped for C FFI interoperability (e.g., Vulkan extension and layer name arrays).
    /// - Parameter body: A closure taking the unsafe buffer pointer of C-string pointers and returning a result of type `R`.
    /// - Returns: The result produced by the `body` closure.
    /// - Throws: Any error thrown by the `body` closure.
    public func withUnsafeCStringBufferPointer<R>(_ body: (UnsafeBufferPointer<UnsafePointer<CChar>?>) throws -> R) rethrows -> R {
        guard !isEmpty else {
            return try body(UnsafeBufferPointer(start: nil, count: 0))
        }

        let totalBytes = reduce(0) { $0 + $1.utf8.count + 1 }

        let utf8Buffer = [UInt8](unsafeUninitializedCapacity: totalBytes) { buffer, initializedCount in
            var writeIndex = 0
            for string in self {
                for byte in string.utf8 {
                    buffer[writeIndex] = byte
                    writeIndex += 1
                }
                buffer[writeIndex] = 0
                writeIndex += 1
            }
            initializedCount = writeIndex
        }

        return try utf8Buffer.withUnsafeBufferPointer { utf8Ptr in
            guard let baseAddr = utf8Ptr.baseAddress else {
                return try body(UnsafeBufferPointer(start: nil, count: 0))
            }
            let rawPtr = UnsafeRawPointer(baseAddr).bindMemory(to: CChar.self, capacity: utf8Ptr.count)
            var currentPtr = rawPtr

            let cStrings = [UnsafePointer<CChar>?](unsafeUninitializedCapacity: count) { buffer, initializedCount in
                for (index, string) in enumerated() {
                    buffer[index] = UnsafePointer(currentPtr)
                    currentPtr += string.utf8.count + 1
                }
                initializedCount = count
            }

            return try cStrings.withUnsafeBufferPointer { cStringsPtr in
                try body(cStringsPtr)
            }
        }
    }
}
