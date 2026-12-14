#if os(Windows)
import WinSDK
#endif

/// Whether the test process runs elevated (as administrator) on Windows. The Vulkan loader then ignores its path
/// environment variables, `VK_ADD_LAYER_PATH` included, so it cannot see the packaged layers.
enum ProcessElevation {
    static let isElevated: Bool = {
        #if os(Windows)
        var token: HANDLE?
        guard OpenProcessToken(GetCurrentProcess(), DWORD(TOKEN_QUERY), &token), let token else { return false }
        defer { CloseHandle(token) }
        var elevation = TOKEN_ELEVATION()
        var size = DWORD(0)
        let read = GetTokenInformation(
            token,
            TokenElevation,
            &elevation,
            DWORD(MemoryLayout<TOKEN_ELEVATION>.size),
            &size
        )
        return read && elevation.TokenIsElevated != 0
        #else
        false
        #endif
    }()
}
