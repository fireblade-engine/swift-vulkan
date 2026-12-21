#ifndef C_VOLK_CONFIG_H
#define C_VOLK_CONFIG_H

// The one place that configures the Vulkan headers. Every module and every compiled source that sees them
// (CVolk, CMoltenVK, volk.c) takes this configuration, because Clang rejects a header that two modules
// parse with different macros.

#ifndef VK_NO_PROTOTYPES
    #define VK_NO_PROTOTYPES
#endif

#if defined(__APPLE__)
    // The same set MoltenVK's mvk_vulkan.h defines, keyed on the same macros.
    #include <Availability.h>
    #define VK_USE_PLATFORM_METAL_EXT 1
    #define VK_ENABLE_BETA_EXTENSIONS 1 // VK_KHR_portability_subset
    #ifdef __IPHONE_OS_VERSION_MAX_ALLOWED // iOS and tvOS
        #define VK_USE_PLATFORM_IOS_MVK 1
    #endif
    #ifdef __MAC_OS_X_VERSION_MAX_ALLOWED
        #define VK_USE_PLATFORM_MACOS_MVK 1
    #endif
#elif defined(_WIN32)
    #define VK_USE_PLATFORM_WIN32_KHR
#endif

#endif // C_VOLK_CONFIG_H
