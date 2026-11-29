#include "../../src/recomp/ppu_recomp.h"
#include <cassert>
#include <cstdint>

extern "C" void tm_register_spurs_attribute_abi();

static void (*registered_handler)(ppu_context*) = nullptr;
static uint32_t registered_nid = 0;
static uintptr_t seen_attr = 0;
static int32_t seen_nspus = -1;
static int32_t seen_spu_priority = -1;
static int32_t seen_ppu_priority = -1;
static uint8_t seen_exit = 0xff;

extern "C" void ps3_hle_register_ctx(uint32_t nid, const char*, void (*handler)(ppu_context*)) {
    registered_nid = nid;
    registered_handler = handler;
}

extern "C" int32_t cellSpursAttributeInitialize(void* attr, int32_t nspus,
                                                  int32_t spu_priority,
                                                  int32_t ppu_priority,
                                                  uint8_t exit_if_no_work) {
    seen_attr = reinterpret_cast<uintptr_t>(attr);
    seen_nspus = nspus;
    seen_spu_priority = spu_priority;
    seen_ppu_priority = ppu_priority;
    seen_exit = exit_if_no_work;
    return 0;
}

int main() {
    tm_register_spurs_attribute_abi();
    assert(registered_nid == 0x95180230u);
    assert(registered_handler);

    ppu_context ctx{};
    ctx.gpr[3] = 0x0FEFFA80u;  // attribute guest address
    ctx.gpr[4] = 2;            // revision, not nSpus
    ctx.gpr[5] = 0x00330000u;  // SDK version, not spuPriority
    ctx.gpr[6] = 6;
    ctx.gpr[7] = 50;
    ctx.gpr[8] = 42;
    ctx.gpr[9] = 1;
    registered_handler(&ctx);
    assert(seen_attr == 0x0FEFFA80u);
    assert(seen_nspus == 6);
    assert(seen_spu_priority == 50);
    assert(seen_ppu_priority == 42);
    assert(seen_exit == 1);
    assert(ctx.gpr[3] == 0);

    ctx.gpr[3] = 0x0FEFFA80u;
    ctx.gpr[4] = 1;
    ctx.gpr[5] = 0x00230000u;
    ctx.gpr[6] = 4;
    ctx.gpr[7] = 90;
    ctx.gpr[8] = 100;
    ctx.gpr[9] = 0;
    registered_handler(&ctx);
    assert(seen_nspus == 4);
    assert(seen_spu_priority == 90);
    assert(seen_ppu_priority == 100);
    assert(seen_exit == 0);
}
