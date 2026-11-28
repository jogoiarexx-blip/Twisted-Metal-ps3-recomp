# HYBRID_DECOMP_PROGRESS (branch hybrid/decomp-p0)

Last updated 2026-11-28. Evidence levels: CONFIRMADO / PARCIAL / PENDENTE / NÃO TESTADO.
Binary: EBOOT.elf BCUS98106 v1.00, sha256 269642a56f3c70be74df41049876887d07aedd4171ce18a481a05067b1b8564e.

## Functions analysed
| Function | Where | Status | Doc |
|---|---|---|---|
| prov_hkSemaphore_release | SPU image 5 (EA 0xDBA880) LS 0x4AE0/0x4B50/0x4B98/0x4C10 | PARCIAL (high confidence on structure) | decomp/spu/image_05/havok_semaphore_and_ticket_lock.md |
| prov_hkCriticalSection lock/unlock | image 5 LS 0xD048..0xD294 | PARCIAL | same |
| PPU consumer/getNextJob-with-wait | func_00A27F38 (ppu_recomp_004) | PARCIAL | to document |
| PPU helper thread loop | func_00A1B850 | PARCIAL | to document |

## Structures
Semaphore word `port(8)|flag23|waiters(7)|count(16)`; ticket lock = two halfwords (serving,next) at queue object +0x60.

## Hypotheses
* CONFIRMADO: image-5 workers lock/unlock correctly, observe an empty job list (header identical in 1946 observations) and exit rc=0.
* CONFIRMADO: PPU main thread blocks as consumer on a semaphore (word 0x12010000, waiting for a release that never arrives).
* DESCARTADO: lock/ticket corruption, atomic reservation failure (PUTLLC retries behave).
* PENDENTE: who publishes jobs (PPU producer / helper thread callbacks / image-3 events port 16) and the first divergence.
* PENDENTE: SPU lifter microtests vs interpreter.
* Artificial semaphore release (EVT_SEM_FORCE) is diagnostic only, never a fix; disabled by default.

## Fixes this branch
None to runtime yet (analysis/docs only). Earlier branch diag/uiattract-status: diagnostics + launcher cleanup (no forced transitions).

## Checkpoints
CP-DECOMP-01 PARCIAL (documented routines; exit condition = empty job list). CP-02..12 NÃO ATINGIDOS.

## Scores (0-10)
Boot/menu 7, SPU sync understanding 5, Havok jobs 1, Sweet Tooth/vehicle 3D 0, arena/gameplay 0, RSX fidelity 4, video 2.

## Next blockers
Find the job producer; Sweet Tooth 3D (may be 1.06-only); video stops ~74 frames; state-aware pad navigation.
