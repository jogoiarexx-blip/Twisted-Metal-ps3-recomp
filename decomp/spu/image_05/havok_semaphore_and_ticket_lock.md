# SPU image 5 (EA 0x00DBA880) -- Havok sync primitives and queue fetch

Binary: EBOOT.elf sha256 269642a5...b8564e. Lifted source: `src/spu_gen/spu_0004_at_00DAA880/spu_recomp.c`
(not published). Addresses below are local-store (LS) addresses inside the SPU image.
Evidence: SPU_ATOMTRACE / SPU_ATOM_AUTO_IMG traces (MFC cmd 0xD0 = GETLLAR, 0xB4 = PUTLLC), 2026-11-28.

## prov_hkSemaphore_release  (LS 0x4AE0 entry, loop 0x4B50, tail 0x4B98..0x4C44)  confidence: high (structure), medium (names)
Args: r3 = EA of the semaphore word (aligned into its 128-byte line), r4 = n (units to add).
```
do {
    getllar(line(ea));                       // MFC cmd 0xD0 into LS buffer 0x20580
    w = *(u32*)(buf + (ea & 0x7C));
    if ((w & 0xFFFF) > 1000) stop(1);        // count overflow assert
    waiters = (w >> 16) & 0x7F;
    woken   = min(waiters, n);
    nw      = w + n - (woken << 16);         // count += n; waiters -= woken
    *(u32*)(buf + off) = nw;
} while (putllc(line) != 0);                 // MFC cmd 0xB4; RdAtomicStat != 0 -> retry
if (woken > 1) stop(0);                      // unsupported path (assert)
if (woken == 1 && !(w & 0x00800000))         // bit 23 = "do not signal"
    send_event(port = w >> 24, data = 0);    // helper 0x1F080 -> WrOutMbox/WrOutIntrMbox
```
Semaphore word layout (shared with the PPU acquire loop at EA 0x00A2D820): `port(8) | flag23 | waiters(7) | count(16)`.
The PPU main thread was observed blocked with word = 0x12010000 (port 0x12 = 18, waiters 1, count 0).

## prov_hkCriticalSection_lock / unlock  (LS 0xD048 -> 0xD0EC -> 0xD174, unlock 0xD1E8 -> 0xD294)  confidence: high
Ticket lock on halfwords of one 128-byte line (observed at line offset +0x60 of the Havok queue object):
`lock`: GETLLAR/PUTLLC loop takes `ticket = next++`; then spins (GETLLAR at 0xD174) until `serving == ticket`.
`unlock`: GETLLAR/PUTLLC loop increments `serving`.
Observed: values advance normally (e.g. 0x007A007F = serving 122, next 127), so the lock itself works.

## Observed worker behaviour (run 2026-11-28, ql1)
5 concurrent image-5 tasks; 1638 GETLLAR at pc 0xD174 (spin), 128 lock takes, 72 unlocks; the job-list header
words at line offset 0x00..0x1F (`40184600 40186AA0 00000000 00000A98 | 40186020 40186A90 ...`) are identical in
all 1946 observations: **no job is ever published to this queue**, workers lock, find it empty, unlock, exit (rc=0).
