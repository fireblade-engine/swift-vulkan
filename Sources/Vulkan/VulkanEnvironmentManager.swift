//
// VulkanEnvironmentManager.swift
// Fireblade Engine
//
// Copyright © 2018-2026 Fireblade Team. All rights reserved.
// Licensed under GNU General Public License v3.0. See LICENSE file for details.
//

import Foundation

/// Central controller responsible for configuring the process environment, loading the Vulkan loader framework,
/// binding Volk function pointers, and verifying runtime driver integrity.
///
/// Ensures hermetic execution by setting required Vulkan loader environment variables (`VK_DRIVER_FILES`,
/// `VK_ADD_LAYER_PATH`, `DYLD_LIBRARY_PATH`), dynamically opening the bundled loader library, and detecting
/// system library contamination.
public enum VulkanEnvironmentManager {
    /// Indicates whether the Vulkan loader environment has been successfully configured.
    nonisolated(unsafe) public private(set) static var isConfigured: Bool = false
    /// The active diagnostics snapshot captured during environment setup, or `nil` if not configured.
    nonisolated(unsafe) public private(set) static var activeDiagnostics: VulkanEnvironmentDiagnostics?

    /// Asserts that the Vulkan environment has been configured prior to invoking dependent operations.
    /// - Parameters:
    ///   - file: The file originating the assertion.
    ///   - line: The line originating the assertion.
    public static func requireConfigured(file: StaticString = #fileID, line: UInt = #line) {
        assert(
            isConfigured,
            """
            Vulkan environment is uninitialized! \
            VulkanEnvironmentManager.setupLoaderEnvironment() MUST be called during GFX backend \
            pre-launch before invoking PAL windowing or Vulkan RHI operations. \
            Triggered at \(file):\(line)
            """
        )
    }

    /// Asserts and validates that the Vulkan environment has been configured, passing the resolved loaded driver dylib path
    /// (guaranteed non-optional `String`) to the given closure.
    ///
    /// - Parameters:
    ///   - file: The file originating the assertion.
    ///   - line: The line originating the assertion.
    ///   - perform: A closure receiving the verified non-optional loaded dynamic library path (`String`) to perform provider-specific bindings.
    /// - Returns: The result returned by `perform`.
    /// - Throws: `VulkanLoaderEnvironmentError.libraryLoadFailed` if unconfigured, or any error thrown by `perform`.
    @discardableResult
    public static func requireConfigured<R>(
        file: StaticString = #fileID,
        line: UInt = #line,
        _ perform: (String) throws -> R
    ) throws -> R {
        assert(
            isConfigured,
            """
            Vulkan environment is uninitialized! \
            VulkanEnvironmentManager.setupLoaderEnvironment() MUST be called during GFX backend \
            pre-launch before invoking PAL windowing or Vulkan RHI operations. \
            Triggered at \(file):\(line)
            """
        )
        guard let diagnostics = activeDiagnostics else {
            throw VulkanLoaderEnvironmentError.libraryLoadFailed(
                path: file.description,
                reason: "Vulkan environment is uninitialized. setupLoaderEnvironment() must be called before requireConfigured."
            )
        }
        return try perform(diagnostics.activeLoadedDylibPath)
    }

    /// Resets the Vulkan environment configuration and diagnostics state.
    public static func reset() {
        activeDiagnostics = nil
        isConfigured = false
    }

    /// Prepares the Vulkan loader once per process and binds volk to it.
    ///
    /// On macOS it points the loader at the package's own MoltenVK driver and validation layers (environment
    /// variables), opens the package's loader by path and initializes volk with it, so no system-wide Vulkan
    /// installation takes part. On Windows and Linux volk loads the loader the GPU driver or the distribution installs.
    ///
    /// - Parameter layout: The runtime file names of the platform (`.host`).
    /// - Returns: Diagnostics reporting the files, versions and environment variables in use.
    /// - Throws: `VulkanLoaderEnvironmentError` if a runtime file is missing, the loader cannot be opened, or the
    ///   headers or the driver do not match the SDK version the package was built from.
    @discardableResult
    public static func setupLoaderEnvironment(layout: VulkanSDKLayout) throws -> VulkanEnvironmentDiagnostics {
        if let existing = activeDiagnostics {
            return existing
        }

        #if canImport(Darwin)
        let bundle = VulkanResourceBundle.bundle
        let sdkPaths = try VulkanSDKPaths(layout: layout, bundle: bundle, fileManager: .default)
        let layerManifests = sdkPaths.explicitLayerManifestURLs.map(\.path).joined(separator: ":")

        let setVars = try configureEnvironmentVariables(
            explicitLayerPath: layerManifests,
            moltenVKIcdJsonPath: sdkPaths.icdJsonURL.path,
            dyldLibPath: sdkPaths.resourceURL.path
        )

        let loaderPath = sdkPaths.loaderLibraryURL.path
        guard let loaderHandle = dlopen(loaderPath, RTLD_NOW | RTLD_LOCAL) else {
            throw VulkanLoaderEnvironmentError.libraryLoadFailed(path: loaderPath, reason: lastLoaderError("dlopen failed"))
        }
        guard let procAddr = dlsym(loaderHandle, "vkGetInstanceProcAddr") else {
            throw VulkanLoaderEnvironmentError.libraryLoadFailed(
                path: loaderPath,
                reason: lastLoaderError("vkGetInstanceProcAddr not found")
            )
        }
        volkInitializeCustom(unsafeBitCast(procAddr, to: PFN_vkGetInstanceProcAddr.self))

        // A loader linked into the process (Homebrew, the LunarG installer) would shadow the package's own.
        try probeActiveLoadedDylib()

        var info = Dl_info()
        guard dladdr(procAddr, &info) != 0, let fname = info.dli_fname else {
            throw VulkanLoaderEnvironmentError.libraryLoadFailed(path: loaderPath, reason: "dladdr failed to resolve the loader image")
        }
        let bundleIdentifier = if let identifier = bundle.bundleIdentifier {
            identifier
        } else {
            bundle.bundlePath
        }
        let diagnostics = VulkanEnvironmentDiagnostics(
            sdkBasePath: sdkPaths.resourceURL.path,
            icdJsonPath: sdkPaths.icdJsonURL.path,
            libraryPath: sdkPaths.driverLibraryURL.path,
            explicitLayerPath: layerManifests,
            activeLoadedDylibPath: String(cString: fname),
            isSystemLibraryContamination: false,
            vulkanVersion: vulkanApiVersionString(),
            volkVersion: volkHeaderVersionString(),
            resolvedBundleIdentifier: bundleIdentifier,
            environmentVariablesSet: setVars
        )
        #else
        // Windows and Linux: the Khronos loader comes with the GPU driver or the distribution, and volk loads it;
        // there is no packaged runtime, ICD manifest or environment to configure.
        let initResult = volkInitialize()
        guard initResult == VK_SUCCESS else {
            throw VulkanLoaderEnvironmentError.libraryLoadFailed(
                path: layout.loaderLibraryPath,
                reason: "volkInitialize failed (\(initResult)); is a Vulkan driver installed?"
            )
        }
        let diagnostics = VulkanEnvironmentDiagnostics(
            sdkBasePath: "",
            icdJsonPath: "",
            libraryPath: "",
            explicitLayerPath: "",
            activeLoadedDylibPath: layout.loaderLibraryPath,
            isSystemLibraryContamination: false,
            vulkanVersion: vulkanApiVersionString(),
            volkVersion: volkHeaderVersionString(),
            resolvedBundleIdentifier: "",
            environmentVariablesSet: [:]
        )
        #endif

        try verifyImplementationIntegrity(diagnostics: diagnostics)
        self.activeDiagnostics = diagnostics
        self.isConfigured = true
        return diagnostics
    }

    #if canImport(Darwin)
    private static func lastLoaderError(_ fallback: String) -> String {
        if let error = dlerror() {
            String(cString: error)
        } else {
            fallback
        }
    }

    private static func configureEnvironmentVariables(
        explicitLayerPath: String,
        moltenVKIcdJsonPath: String,
        dyldLibPath: String
    ) throws -> [String: String] {
        let envVars: [(String, String)] = [
            ("VK_ADD_LAYER_PATH", explicitLayerPath),
            ("VK_LAYER_PATH", explicitLayerPath),
            ("VK_DRIVER_FILES", moltenVKIcdJsonPath),
            ("VK_ICD_FILENAMES", moltenVKIcdJsonPath),
            ("DYLD_LIBRARY_PATH", dyldLibPath),
            ("DYLD_FALLBACK_LIBRARY_PATH", dyldLibPath),
            ("MVK_CONFIG_LOG_LEVEL", "1")
        ]

        var setVars = [String: String]()
        for (key, val) in envVars {
            guard setenvExtendingValue(key, val) else {
                throw VulkanLoaderEnvironmentError.environmentVariableFailed(key: key, expectedValue: val)
            }
            if let currentVal = getenv(key) {
                setVars[key] = String(cString: currentVal)
            }
        }
        return setVars
    }

    private static func probeActiveLoadedDylib() throws {
        if let handle = dlopen(nil, RTLD_LAZY) {
            if let symbolPtr = dlsym(handle, "vkGetInstanceProcAddr") {
                var info = Dl_info()
                if dladdr(symbolPtr, &info) != 0, let fname = info.dli_fname {
                    let resolvedPath = String(cString: fname)
                    if resolvedPath.contains("/usr/local/") || resolvedPath.contains("/usr/lib/") || resolvedPath.contains("/opt/homebrew/") || resolvedPath.contains("/Library/") {
                        dlclose(handle)
                        throw VulkanLoaderEnvironmentError.systemLibraryContaminationDetected(path: resolvedPath)
                    }
                }
            }
            dlclose(handle)
        }
    }

    @discardableResult
    private static func setenvExtendingValue(_ key: String, _ value: String, override: Bool = true) -> Bool {
        let envString: String
        if let cEnvString = getenv(key) {
            let existingString = String(cString: cEnvString)
            let components = existingString.split(separator: ":").map(String.init)
            if components.contains(value) {
                return true
            }
            if !existingString.isEmpty {
                envString = existingString + ":" + value
            } else {
                envString = value
            }
        } else {
            envString = value
        }
        let result = setenv(key, envString, override ? 1 : 0)
        return result == 0
    }
    #endif

    private static func verifyImplementationIntegrity(diagnostics: VulkanEnvironmentDiagnostics) throws {
        let expected = VulkanExpectedVersions.current

        // 1. Verify Volk Header Patch Version
        let headerPatchVer = diagnostics.volkVersion
        if headerPatchVer != expected.vulkanHeaderVersion {
            throw VulkanLoaderEnvironmentError.headerVersionMismatch(
                expected: expected.vulkanHeaderVersion,
                actual: headerPatchVer
            )
        }

        // 2. Verify Runtime Driver Major.Minor Version
        if let driverVer = diagnostics.vulkanVersion, !driverVer.isEmpty {
            let driverMajorMinor = driverVer.split(separator: ".").prefix(2).joined(separator: ".")
            let expectedMajorMinor = expected.vulkanApiVersion.split(separator: ".").prefix(2).joined(separator: ".")

            if !driverMajorMinor.isEmpty, !expectedMajorMinor.isEmpty, driverMajorMinor != expectedMajorMinor {
                throw VulkanLoaderEnvironmentError.driverVersionMismatch(
                    expected: expected.vulkanApiVersion,
                    actual: driverVer,
                    libraryPath: diagnostics.activeLoadedDylibPath
                )
            }
        }
    }
}
