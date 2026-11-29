/* Guest stores whose lifted bodies are a handful of instructions.
 * Kept identical to func_*_lifted so r3/r4/XER and the written address match.
 * Checked against the lifted text in src/recomp (2026-11-29). */
#include "ppu_recomp.h"

extern "C" void tm_guest_0064C410(ppu_context* ctx)
{
    ctx->gpr[3] = (int64_t)(int32_t)((uint32_t)0x191 << 16);
    ctx->gpr[4] = (int64_t)(int32_t)(1);
    vm_write8(ctx->gpr[3] + -0x377, ctx->gpr[4]);
}

extern "C" void tm_guest_00692918(ppu_context* ctx)
{
    ctx->gpr[4] = (int64_t)(int32_t)((uint32_t)0x19F << 16);
    vm_write32(ctx->gpr[4] + -0x4130, ctx->gpr[3]);
}

extern "C" void tm_guest_00692924(ppu_context* ctx)
{
    ctx->gpr[4] = (int64_t)(int32_t)((uint32_t)0x19F << 16);
    {
        uint64_t _a = ctx->gpr[4];
        uint64_t _r = _a + (uint64_t)(int64_t)(-16688);
        ctx->gpr[4] = _r;
        ctx->xer = (ctx->xer & ~(1u << 29)) | ((_r < _a) ? (1u << 29) : 0u);
    }
    vm_write8(ctx->gpr[4] + 0x3, ctx->gpr[3]);
}
