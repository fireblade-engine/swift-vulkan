#ifndef C_VOLK_H
#define C_VOLK_H

#if defined(__APPLE__)
    #ifndef VK_USE_PLATFORM_METAL_EXT
        #define VK_USE_PLATFORM_METAL_EXT
    #endif
    #ifndef VK_USE_PLATFORM_MACOS_MVK
        #define VK_USE_PLATFORM_MACOS_MVK
    #endif
#elif defined(_WIN32)
    #ifndef VK_USE_PLATFORM_WIN32_KHR
        #define VK_USE_PLATFORM_WIN32_KHR
    #endif
#endif

#ifndef VK_NO_PROTOTYPES
    #define VK_NO_PROTOTYPES
#endif

#if defined(__clang__)
    #define VOLK_SWIFT_UNSAFE __attribute__((swift_attr("nonisolated(unsafe)")))
#else
    #define VOLK_SWIFT_UNSAFE
#endif

#include "vulkan_sdk_version.h"

#define extern VOLK_SWIFT_UNSAFE extern
#include "volk.h"
#undef extern

#endif // C_VOLK_H
