#ifndef C_MOLTENVK_H
#define C_MOLTENVK_H

// CVolk owns the Vulkan headers and their configuration (CVolkConfig.h); MoltenVK's headers build on the CVolk
// module, so both see one definition of the Vulkan types.
#include "CVolk.h"

#include "MoltenVK/mvk_vulkan.h"
#include "MoltenVK/mvk_private_api.h"

#endif // C_MOLTENVK_H
