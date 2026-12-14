import Foundation
import PackagePlugin

/// Turns the files a binary dependency carries in its archive's `runtime/` folder (the Vulkan loader, the layers and
/// their manifests; on macOS also the MoltenVK driver) into resources of the target, so they reach its
/// `Bundle.module` and every app that embeds it. SwiftPM flattens resources, so the manifests name their libraries
/// by file name. Archives without a `runtime/` folder add no command. The package's own `VulkanRuntimeCopy` tool
/// copies the files, so the plugin needs no system copy command on any platform.
@main
struct VulkanRuntimeFiles: BuildToolPlugin {
    func createBuildCommands(context: PluginContext, target: Target) throws -> [Command] {
        let copy = try context.tool(named: "VulkanRuntimeCopy").url
        var commands: [Command] = []
        for case .target(let dependency) in target.dependencies {
            guard let binary = dependency as? BinaryArtifactTarget else { continue }
            let runtime = binary.artifactURL.appending(path: "runtime")
            guard FileManager.default.fileExists(atPath: try nativePath(runtime)) else { continue }
            for file in try FileManager.default.contentsOfDirectory(at: runtime, includingPropertiesForKeys: nil) {
                let output = context.pluginWorkDirectoryURL.appending(path: file.lastPathComponent)
                commands.append(.buildCommand(
                    displayName: "Copying Vulkan runtime file \(file.lastPathComponent)",
                    executable: copy,
                    arguments: [try nativePath(file), try nativePath(output)],
                    inputFiles: [file],
                    outputFiles: [output]
                ))
            }
        }
        return commands
    }

    /// The path as the operating system writes it (`C:\...` on Windows, where `URL.path()` gives `/C:/...`).
    private func nativePath(_ url: URL) throws -> String {
        let path = url.withUnsafeFileSystemRepresentation { pointer in pointer.map { String(cString: $0) } }
        guard let path else { throw NoFileSystemPath(url: url.absoluteString) }
        return path
    }
}

/// A URL without a file system path, which the copy tool cannot be given.
struct NoFileSystemPath: Error, CustomStringConvertible {
    let url: String
    var description: String { "\(url) has no file system path" }
}
