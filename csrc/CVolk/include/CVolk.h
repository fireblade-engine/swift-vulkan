#ifndef C_VOLK_H
#define C_VOLK_H

#include "CVolkConfig.h"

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
