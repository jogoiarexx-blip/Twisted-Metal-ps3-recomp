/* Differential check: the native stores must hit the same guest addresses
 * and leave the same registers as the lifted bodies. */
#include "ppu_recomp.h"
#include <cstdio>
#include <cstdint>
#include <cstring>

struct Store {
    int bits;
    uint64_t addr;
    uint64_t val;
};

static Store g_stores[8];
static int g_n;

extern "C" void vm_write8(uint64_t addr, uint8_t val)
{
    g_stores[g_n++] = {8, addr, val};
}
extern "C" void vm_write32(uint64_t addr, uint32_t val)
{
    g_stores[g_n++] = {32, addr, val};
}

extern "C" void tm_guest_0064C410(ppu_context*);
extern "C" void tm_guest_00692918(ppu_context*);
extern "C" void tm_guest_00692924(ppu_context*);

static int fail(const char* msg)
{
    std::fprintf(stderr, "FAIL %s\n", msg);
    return 1;
}

int main()
{
    ppu_context ctx{};
    ctx.gpr[3] = 0x1111111111111111ull;
    ctx.gpr[4] = 0x2222222222222222ull;
    ctx.xer = 0xFFFFFFFFu;
    tm_guest_0064C410(&ctx);
    if (g_n != 1 || g_stores[0].bits != 8) return fail("0064C410 store count");
    if (g_stores[0].addr != 0x0190FC89ull || g_stores[0].val != 1) return fail("0064C410 address");
    if (ctx.gpr[3] != (uint64_t)(int64_t)(int32_t)(0x01910000u)) return fail("0064C410 r3");
    if (ctx.gpr[4] != 1) return fail("0064C410 r4");

    g_n = 0;
    std::memset(&ctx, 0, sizeof ctx);
    ctx.gpr[3] = 0xAABBCCDDu;
    tm_guest_00692918(&ctx);
    if (g_n != 1 || g_stores[0].bits != 32) return fail("00692918 store");
    if (g_stores[0].addr != 0x019EBED0ull || g_stores[0].val != 0xAABBCCDDu) return fail("00692918 address");
    if ((uint32_t)ctx.gpr[4] != 0x019F0000u) return fail("00692918 r4");

    g_n = 0;
    std::memset(&ctx, 0, sizeof ctx);
    ctx.gpr[3] = 0x5Au;
    ctx.xer = 0xFFFFFFFFu;
    tm_guest_00692924(&ctx);
    if (g_n != 1 || g_stores[0].bits != 8) return fail("00692924 store");
    if (g_stores[0].addr != 0x019EBED3ull || g_stores[0].val != 0x5Au) return fail("00692924 address");
    if (ctx.gpr[4] != 0x019EBED0ull) return fail("00692924 r4");
    if ((ctx.xer & (1u << 29)) == 0) return fail("00692924 xer ca");

    std::printf("native_stores_test ok\n");
    return 0;
}
