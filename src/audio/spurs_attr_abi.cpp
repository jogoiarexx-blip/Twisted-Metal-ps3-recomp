// The imported NID is the SDK-private seven-argument variant. The generic
// ps3recomp handler accepts the five-argument public variant and reads the
// revision (r4) as nSpus. Keep the existing attribute builder, correcting only
// the argument mapping at this import boundary.
#include "ppu_recomp.h"
#include <cstdint>

extern "C" void ps3_hle_register_ctx(uint32_t nid, const char* name,
                                      void (*handler)(ppu_context*));
extern "C" int32_t cellSpursAttributeInitialize(void* attr, int32_t nspus,
                                                  int32_t spu_priority,
                                                  int32_t ppu_priority,
                                                  uint8_t exit_if_no_work);

static void tm_spurs_attribute_initialize(ppu_context* ctx) {
    void* attr = reinterpret_cast<void*>(static_cast<uintptr_t>(ctx->gpr[3]));
    const auto result = cellSpursAttributeInitialize(
        attr, static_cast<int32_t>(ctx->gpr[6]),
        static_cast<int32_t>(ctx->gpr[7]), static_cast<int32_t>(ctx->gpr[8]),
        static_cast<uint8_t>(ctx->gpr[9]));
    ctx->gpr[3] = static_cast<uint64_t>(static_cast<int64_t>(result));
}

extern "C" void tm_register_spurs_attribute_abi() {
    ps3_hle_register_ctx(0x95180230u, "_cellSpursAttributeInitialize",
                         tm_spurs_attribute_initialize);
}
