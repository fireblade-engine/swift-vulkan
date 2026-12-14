import Foundation

// Copies one Vulkan runtime file into the plugin's output folder: VulkanRuntimeCopy <source> <destination>.
// The VulkanRuntimeFiles plugin runs it on every platform; build tools get no system copy command they can rely on
// (plugins see a reduced environment, without SystemRoot on Windows).
let arguments = CommandLine.arguments
guard arguments.count == 3 else {
    FileHandle.standardError.write(Data("usage: VulkanRuntimeCopy <source> <destination>\n".utf8))
    exit(2)
}
let source = URL(fileURLWithPath: arguments[1])
let destination = URL(fileURLWithPath: arguments[2])
do {
    if FileManager.default.fileExists(atPath: destination.path) {
        try FileManager.default.removeItem(at: destination)
    }
    try FileManager.default.copyItem(at: source, to: destination)
} catch {
    FileHandle.standardError.write(Data("VulkanRuntimeCopy: \(error)\n".utf8))
    exit(1)
}
