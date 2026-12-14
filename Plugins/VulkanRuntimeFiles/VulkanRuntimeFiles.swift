import Foundation
import PackagePlugin

/// Turns the files a binary dependency carries in its archive's `runtime/` folder (on macOS: the Vulkan loader, the
/// MoltenVK driver, the validation layers and their manifests) into resources of the target, so they reach its
/// `Bundle.module` and every app that embeds it. SwiftPM flattens resources, so the manifests name their libraries
/// by file name. Archives without a `runtime/` folder (Linux, Windows) add no command.
@main
struct VulkanRuntimeFiles: BuildToolPlugin {
    func createBuildCommands(context: PluginContext, target: Target) throws -> [Command] {
        var commands: [Command] = []
        for case .target(let dependency) in target.dependencies {
            guard let binary = dependency as? BinaryArtifactTarget else { continue }
            let runtime = binary.artifactURL.appending(path: "runtime")
            guard FileManager.default.fileExists(atPath: runtime.path()) else { continue }
            for file in try FileManager.default.contentsOfDirectory(at: runtime, includingPropertiesForKeys: nil) {
                let output = context.pluginWorkDirectoryURL.appending(path: file.lastPathComponent)
                commands.append(.buildCommand(
                    displayName: "Copying Vulkan runtime file \(file.lastPathComponent)",
                    executable: URL(filePath: "/bin/cp"),
                    arguments: [file.path(), output.path()],
                    inputFiles: [file],
                    outputFiles: [output]
                ))
            }
        }
        return commands
    }
}
