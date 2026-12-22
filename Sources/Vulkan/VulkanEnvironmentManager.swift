//
// VulkanEnvironmentManager.swift
// Fireblade Engine
//
// Copyright © 2018-2026 Fireblade Team. All rights reserved.
// Licensed under the MIT License. See LICENSE file for details.
//

#if VULKAN_LOADER

import Foundation
#if os(Windows)
import WinSDK
#endif

/// Central controller responsible for configuring the process environment, loading the Vulkan loader, binding Volk
/// function pointers, and verifying runtime driver integrity.
///
/// Points the loader at the packaged layers (`VK_ADD_LAYER_PATH`; on macOS also the packaged driver with
/// `VK_DRIVER_FILES` and `DYLD_LIBRARY_PATH`), opens the packaged loader library by path on every desktop platform,
/// and on macOS detects a system loader shadowing it.
///
/// Thread safety: every member may be called from any thread. One lock guards the state, so setup runs at most once
/// at a time and concurrent callers get the same diagnostics.
public enum VulkanEnvironmentManager {
    /// Guards ``current``. Code that holds it must read and write ``current`` directly, never through the
    /// public accessors, which take the lock too.
    private static let lock = NSLock()
    nonisolated(unsafe) private static var current: VulkanEnvironmentDiagnostics?

    /// Indicates whether the Vulkan loader environment has been successfully configured. Thread-safe.
    public static var isConfigured: Bool { lock.withLock { current != nil } }
    /// The active diagnostics snapshot captured during environment setup, or `nil` if not configured. Thread-safe.
    public static var activeDiagnostics: VulkanEnvironmentDiagnostics? { lock.withLock { current } }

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

    /// Resets the Vulkan environment configuration and diagnostics state. Thread-safe, but the loader stays open and
    /// the environment variables stay set; the next ``setupLoaderEnvironment(layout:)`` sets them up once more, so do
    /// not call this while other threads use Vulkan.
    public static func reset() {
        lock.withLock { current = nil }
    }

    /// Prepares the Vulkan loader once per process and binds volk to it. Thread-safe: concurrent callers wait for the
    /// first one and get the same diagnostics.
    ///
    /// The package carries the Khronos loader and the layers on every desktop platform, so no system-wide Vulkan SDK
    /// takes part and every platform validates with the same layer versions. The loader is pointed at the packaged
    /// layer manifests (`VK_ADD_LAYER_PATH`, which keeps the system's layers, such as a GPU vendor's, visible), opened
    /// by path, and volk is initialized with it. On macOS the loader is also given the package's MoltenVK driver;
    /// on Windows and Linux it finds the GPU driver the system installs.
    ///
    /// - Parameter layout: The runtime file names of the platform (`.host`).
    /// - Returns: Diagnostics reporting the files, versions and environment variables in use.
    /// - Throws: `VulkanLoaderEnvironmentError` if a runtime file is missing, the loader cannot be opened, or the
    ///   headers or the driver do not match the SDK version the package was built from.
    @discardableResult
    public static func setupLoaderEnvironment(layout: VulkanSDKLayout) throws -> VulkanEnvironmentDiagnostics {
        try lock.withLock { try setUpLocked(layout: layout) }
    }

    /// The body of ``setupLoaderEnvironment(layout:)``; the caller holds ``lock``.
    private static func setUpLocked(layout: VulkanSDKLayout) throws -> VulkanEnvironmentDiagnostics {
        if let existing = current {
            return existing
        }

        #if canImport(Darwin) || os(Windows) || os(Linux)
        let bundle = VulkanResourceBundle.bundle
        let sdkPaths = try VulkanSDKPaths(layout: layout, bundle: bundle, fileManager: .default)
        let layerManifests = try sdkPaths.explicitLayerManifestURLs.map(nativePath).joined(separator: pathListSeparator)
        let setVars = try configureEnvironmentVariables(try loaderEnvironment(paths: sdkPaths, layerManifests: layerManifests))

        let loaderPath = try nativePath(sdkPaths.loaderLibraryURL)
        let procAddr = try openLoader(at: loaderPath)
        volkInitializeCustom(procAddr)

        #if canImport(Darwin)
        // A loader linked into the process (Homebrew, the LunarG installer) would shadow the package's own.
        try probeActiveLoadedDylib()
        var info = Dl_info()
        guard dladdr(unsafeBitCast(procAddr, to: UnsafeRawPointer.self), &info) != 0, let fname = info.dli_fname else {
            throw VulkanLoaderEnvironmentError.libraryLoadFailed(path: loaderPath, reason: "dladdr failed to resolve the loader image")
        }
        let activeLoaderPath = String(cString: fname)
        #else
        let activeLoaderPath = loaderPath
        #endif

        let bundleIdentifier = if let identifier = bundle.bundleIdentifier {
            identifier
        } else {
            bundle.bundlePath
        }
        let driverFiles: (icdJsonPath: String, libraryPath: String) = if let driver = sdkPaths.packagedDriver {
            (try nativePath(driver.icdJsonURL), try nativePath(driver.libraryURL))
        } else {
            ("", "") // the system's GPU driver, found by the loader
        }
        let diagnostics = VulkanEnvironmentDiagnostics(
            sdkBasePath: try nativePath(sdkPaths.resourceURL),
            icdJsonPath: driverFiles.icdJsonPath,
            libraryPath: driverFiles.libraryPath,
            explicitLayerPath: layerManifests,
            activeLoadedDylibPath: activeLoaderPath,
            isSystemLibraryContamination: false,
            vulkanVersion: vulkanApiVersionString(),
            volkVersion: volkHeaderVersionString(),
            resolvedBundleIdentifier: bundleIdentifier,
            environmentVariablesSet: setVars
        )
        #else
        // Platforms without a packaged runtime (Android): volk loads the system's loader.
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
        current = diagnostics
        return diagnostics
    }

    #if canImport(Darwin) || os(Windows) || os(Linux)
    /// The separator of path lists in environment variables such as `VK_ADD_LAYER_PATH`.
    static var pathListSeparator: String {
        #if os(Windows)
        ";"
        #else
        ":"
        #endif
    }

    /// The path of a file URL as the operating system writes it (backslashes on Windows), for the loader and the
    /// library loading functions.
    private static func nativePath(_ url: URL) throws -> String {
        let path = url.withUnsafeFileSystemRepresentation { pointer in pointer.map { String(cString: $0) } }
        guard let path else {
            throw VulkanLoaderEnvironmentError.resourceNotFound(path: url.absoluteString)
        }
        return path
    }

    /// The environment variables that point the loader at the packaged files.
    private static func loaderEnvironment(paths: VulkanSDKPaths, layerManifests: String) throws -> [(String, String)] {
        var variables = [("VK_ADD_LAYER_PATH", layerManifests)]
        #if canImport(Darwin)
        variables.append(("VK_LAYER_PATH", layerManifests))
        #endif
        if let driver = paths.packagedDriver {
            let icdJsonPath = try nativePath(driver.icdJsonURL)
            variables += [("VK_DRIVER_FILES", icdJsonPath), ("VK_ICD_FILENAMES", icdJsonPath)]
        }
        #if canImport(Darwin)
        let resourcePath = try nativePath(paths.resourceURL)
        variables += [
            ("DYLD_LIBRARY_PATH", resourcePath),
            ("DYLD_FALLBACK_LIBRARY_PATH", resourcePath),
            ("MVK_CONFIG_LOG_LEVEL", "1")
        ]
        #endif
        return variables
    }

    private static func configureEnvironmentVariables(_ variables: [(String, String)]) throws -> [String: String] {
        var setVars = [String: String]()
        for (key, value) in variables {
            guard let current = setEnvironmentVariableExtendingValue(key, value) else {
                throw VulkanLoaderEnvironmentError.environmentVariableFailed(key: key, expectedValue: value)
            }
            setVars[key] = current
        }
        return setVars
    }

    /// Appends the entries of a path list that a path-list environment variable lacks, so repeated setups do not grow
    /// it; returns the new value, or `nil` if the variable could not be set. On Windows it sets the process environment
    /// block, which the loader reads (`GetEnvironmentVariable`).
    static func setEnvironmentVariableExtendingValue(_ key: String, _ value: String) -> String? {
        let newValue: String
        if let existing = environmentVariable(key), !existing.isEmpty {
            let separator = Character(pathListSeparator)
            let present = existing.split(separator: separator)
            let missing = value.split(separator: separator).filter { !present.contains($0) }
            guard !missing.isEmpty else { return existing }
            newValue = existing + pathListSeparator + missing.joined(separator: pathListSeparator)
        } else {
            newValue = value
        }
        #if os(Windows)
        let succeeded = key.withCString(encodedAs: UTF16.self) { name in
            newValue.withCString(encodedAs: UTF16.self) { SetEnvironmentVariableW(name, $0) }
        }
        guard succeeded else { return nil }
        #else
        guard setenv(key, newValue, 1) == 0 else { return nil }
        #endif
        return environmentVariable(key)
    }

    private static func environmentVariable(_ key: String) -> String? {
        #if os(Windows)
        key.withCString(encodedAs: UTF16.self) { name in
            let length = GetEnvironmentVariableW(name, nil, 0)
            guard length > 0 else { return nil }
            var buffer = [WCHAR](repeating: 0, count: Int(length))
            guard GetEnvironmentVariableW(name, &buffer, length) == length - 1 else { return nil }
            return String(decodingCString: buffer, as: UTF16.self)
        }
        #else
        if let value = getenv(key) {
            String(cString: value)
        } else {
            nil
        }
        #endif
    }

    /// Opens the loader library by path and returns its `vkGetInstanceProcAddr`.
    private static func openLoader(at path: String) throws -> PFN_vkGetInstanceProcAddr {
        #if os(Windows)
        guard let module = path.withCString(encodedAs: UTF16.self, { LoadLibraryW($0) }) else {
            throw VulkanLoaderEnvironmentError.libraryLoadFailed(path: path, reason: "LoadLibraryW failed (error \(GetLastError()))")
        }
        guard let procAddr = GetProcAddress(module, "vkGetInstanceProcAddr") else {
            throw VulkanLoaderEnvironmentError.libraryLoadFailed(
                path: path,
                reason: "vkGetInstanceProcAddr not found (error \(GetLastError()))"
            )
        }
        return unsafeBitCast(procAddr, to: PFN_vkGetInstanceProcAddr.self)
        #else
        guard let handle = dlopen(path, RTLD_NOW | RTLD_LOCAL) else {
            throw VulkanLoaderEnvironmentError.libraryLoadFailed(path: path, reason: lastLoaderError("dlopen failed"))
        }
        guard let procAddr = dlsym(handle, "vkGetInstanceProcAddr") else {
            throw VulkanLoaderEnvironmentError.libraryLoadFailed(path: path, reason: lastLoaderError("vkGetInstanceProcAddr not found"))
        }
        return unsafeBitCast(procAddr, to: PFN_vkGetInstanceProcAddr.self)
        #endif
    }

    #if !os(Windows)
    private static func lastLoaderError(_ fallback: String) -> String {
        if let error = dlerror() {
            String(cString: error)
        } else {
            fallback
        }
    }
    #endif
    #endif

    #if canImport(Darwin)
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

#endif // VULKAN_LOADER
