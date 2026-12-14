#ifndef C_MOLTENVK_H
#define C_MOLTENVK_H

// volk declares the Vulkan commands as function pointers; the MoltenVK headers must not declare them as prototypes.
#ifndef VK_NO_PROTOTYPES
#define VK_NO_PROTOTYPES
#endif

#include "MoltenVK/mvk_vulkan.h"
#include "MoltenVK/mvk_private_api.h"

#endif // C_MOLTENVK_H
