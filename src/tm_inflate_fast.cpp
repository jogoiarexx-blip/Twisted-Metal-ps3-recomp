/* The quick way through tm_inflate (tm_inflate.cpp): the same result, by tables instead of bit by bit, about four times faster. The menus' archive alone is
 * 183 MB at every start.
 *
 * int tm_inflate_fast(out, out_cap, src, src_len): bytes written, or -1. It never reads beyond src + src_len and never writes beyond out + out_cap. What it does not
 * like (a damaged stream, an odd code) is -1: tm_inflate then does it its own way, so every result that is not the plain good case still comes from there. */
#include <stdint.h>
#include <string.h>

namespace {

/* What the next bits mean. op: 0..13 = a length or distance, base + that many more bits; LIT = the byte in base; END = end of the block;
 * SUB | n = look again with the next n bits, from entry base; BAD = no such code. bits = length of the whole code. */
struct Ent { uint16_t base; uint8_t bits, op; };
enum : uint8_t { LIT = 0x40, END = 0x80, SUB = 0x20, BAD = 0xFF };
enum { LB = 11, DB = 9, LSIZE = (1 << LB) + 1024, DSIZE = (1 << DB) + 1024 };      /* first level bits; room for the second levels (checked) */

const uint16_t LEN_BASE[29] = { 3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258 };
const uint8_t LEN_EXTRA[29] = { 0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0 };
const uint16_t DIST_BASE[30] = { 1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577 };
const uint8_t DIST_EXTRA[30] = { 0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13 };

inline uint32_t rev(uint32_t c, int n) { uint32_t r = 0; while (n--) { r = r << 1 | (c & 1); c >>= 1; } return r; }

/* kind 0: literals and lengths, 1: distances, 2: the code lengths' own code */
bool build(Ent* t, int first, int size, const uint8_t* len, int n, int kind)
{
    uint16_t count[16] = {0}; for (int i = 0; i < n; i++) count[len[i]]++;
    count[0] = 0; uint32_t next[16], code = 0; int left = 1;
    for (int l = 1; l <= 15; l++) { left = left * 2 - count[l]; if (left < 0) return false; code = (code + count[l - 1]) << 1; next[l] = code; }
    for (int i = 0; i < 1 << first; i++) t[i] = Ent{0, 0, BAD};
    int used = 1 << first;
    uint8_t deep[1 << LB]; bool any = false; for (int l = first + 1; l <= 15; l++) any |= count[l] != 0;
    if (any) { memset(deep, 0, (size_t)1 << first); uint32_t nx[16]; memcpy(nx, next, sizeof nx);                 /* the longest code behind each first part */
        for (int i = 0; i < n; i++) if (const int l = len[i]) { const uint32_t r = rev(nx[l]++, l); if (l > first) { uint8_t& d = deep[r & ((1u << first) - 1)]; if (l - first > d) d = (uint8_t)(l - first); } } }
    for (int i = 0; i < n; i++) { const int l = len[i]; if (!l) continue;
        const uint32_t r = rev(next[l]++, l); Ent e{0, (uint8_t)l, BAD};
        if (kind == 2) { e.base = (uint16_t)i; e.op = LIT; }
        else if (kind == 1) { if (i < 30) { e.base = DIST_BASE[i]; e.op = DIST_EXTRA[i]; } }
        else if (i < 256) { e.base = (uint16_t)i; e.op = LIT; } else if (i == 256) e.op = END; else if (i < 286) { e.base = LEN_BASE[i - 257]; e.op = LEN_EXTRA[i - 257]; }
        if (l <= first) { for (uint32_t k = r; k < 1u << first; k += 1u << l) t[k] = e; }
        else { const uint32_t lo = r & ((1u << first) - 1); const int d = deep[lo];
            if (t[lo].op == BAD) { if (used + (1 << d) > size) return false; for (int k = 0; k < 1 << d; k++) t[used + k] = Ent{0, 0, BAD}; t[lo] = Ent{(uint16_t)used, 0, (uint8_t)(SUB | d)}; used += 1 << d; }
            for (uint32_t k = r >> first; k < 1u << d; k += 1u << (l - first)) t[t[lo].base + k] = e; }
    }
    return true;
}

struct In { const uint8_t *p, *end; uint64_t b; int n;        /* n valid bits in b, the next one lowest */
    inline void fill() { if (end - p >= 8) { uint64_t v; memcpy(&v, p, 8); b |= v << n; p += (63 - n) >> 3; n |= 56; } else while (n <= 56 && p < end) { b |= (uint64_t)*p++ << n; n += 8; } }
    inline void drop(int k) { b >>= k; n -= k; }
};

}  // namespace

extern "C" int tm_inflate_fast(uint8_t* const out, uint32_t out_cap, const uint8_t* src, uint32_t src_len)
{
    if (!out || !src || src_len < 1) return -1;
    In in{src, src + src_len, 0, 0};
    if (src_len >= 2 && (src[0] & 0x0F) == 8 && ((src[0] << 8) | src[1]) % 31 == 0) in.p += 2;
    uint8_t *o = out, *const oe = out + out_cap; Ent lt[LSIZE], dt[DSIZE];
    for (;;) {
        in.fill(); if (in.n < 3) return -1;
        const int final = in.b & 1, type = in.b >> 1 & 3; in.drop(3);
        if (type == 0) {
            in.drop(in.n & 7); in.p -= in.n >> 3; in.b = 0; in.n = 0;                                    /* back to the byte after the header */
            if (in.end - in.p < 4) return -1;
            const uint32_t n = in.p[0] | in.p[1] << 8; in.p += 4;
            if ((uint32_t)(in.end - in.p) < n || (uint32_t)(oe - o) < n) return -1;
            memcpy(o, in.p, n); o += n; in.p += n;
        } else if (type == 3) return -1;
        else {
            uint8_t len[288 + 32] = {0};
            if (type == 1) {
                memset(len, 8, 144); memset(len + 144, 9, 112); memset(len + 256, 7, 24); memset(len + 280, 8, 8); uint8_t d[30]; memset(d, 5, 30);
                if (!build(lt, LB, LSIZE, len, 288, 0) || !build(dt, DB, DSIZE, d, 30, 1)) return -1;
            } else {
                static const uint8_t ORDER[19] = { 16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15 };
                if (in.n < 14) return -1;
                const int hl = (int)(in.b & 31) + 257, hd = (int)(in.b >> 5 & 31) + 1, hc = (int)(in.b >> 10 & 15) + 4; in.drop(14);
                if (hl > 286 || hd > 30) return -1;
                uint8_t cl[19] = {0}; for (int i = 0; i < hc; i++) { if (in.n < 3) { in.fill(); if (in.n < 3) return -1; } cl[ORDER[i]] = in.b & 7; in.drop(3); }
                Ent ct[1 << 7]; if (!build(ct, 7, 1 << 7, cl, 19, 2)) return -1;
                int i = 0;
                while (i < hl + hd) {
                    in.fill(); const Ent e = ct[in.b & 127]; if (e.op == BAD || (e.bits + 7 > in.n && e.bits + (e.base < 16 ? 0 : e.base == 16 ? 2 : e.base == 17 ? 3 : 7) > in.n)) return -1;
                    in.drop(e.bits); if (e.base < 16) { len[i++] = (uint8_t)e.base; continue; }
                    int r; uint8_t v = 0;
                    if (e.base == 16) { if (!i) return -1; v = len[i - 1]; r = 3 + (int)(in.b & 3); in.drop(2); }
                    else if (e.base == 17) { r = 3 + (int)(in.b & 7); in.drop(3); } else { r = 11 + (int)(in.b & 127); in.drop(7); }
                    for (; r && i < hl + hd; r--) len[i++] = v;
                }
                if (!build(lt, LB, LSIZE, len, hl, 0) || !build(dt, DB, DSIZE, len + hl, hd, 1)) return -1;
            }
            for (;;) {
                in.fill();                                                                                /* 56 bits or all there are: enough for a length and its distance (48) */
                Ent e = lt[in.b & ((1 << LB) - 1)];
                if (e.op == LIT && in.n >= 48 && oe - o >= 3) {                                           /* up to three bytes from one filling: 45 bits at most */
                    *o++ = (uint8_t)e.base; in.drop(e.bits); e = lt[in.b & ((1 << LB) - 1)];
                    if (e.op == LIT) { *o++ = (uint8_t)e.base; in.drop(e.bits); e = lt[in.b & ((1 << LB) - 1)];
                        if (e.op == LIT) { *o++ = (uint8_t)e.base; in.drop(e.bits); continue; } }
                    in.fill();
                }
                if ((e.op & 0xE0) == SUB) e = lt[e.base + (in.b >> LB & ((1u << (e.op & 15)) - 1))];
                if (e.op == BAD || e.bits > in.n) return -1;
                in.drop(e.bits);
                if (e.op == LIT) { if (o >= oe) return -1; *o++ = (uint8_t)e.base; continue; }
                if (e.op == END) break;
                if (e.op > in.n) return -1;
                uint32_t n = e.base + (uint32_t)(in.b & ((1u << e.op) - 1)); in.drop(e.op);
                Ent d = dt[in.b & ((1 << DB) - 1)];
                if ((d.op & 0xE0) == SUB) d = dt[d.base + (in.b >> DB & ((1u << (d.op & 15)) - 1))];
                if (d.op == BAD || d.bits + d.op > in.n) return -1;
                in.drop(d.bits); const uint32_t back = d.base + (uint32_t)(in.b & ((1u << d.op) - 1)); in.drop(d.op);
                if (back > (uint32_t)(o - out) || n > (uint32_t)(oe - o)) return -1;
                const uint8_t* s = o - back;
                if (back >= 16 && (uint32_t)(oe - o) >= n + 16) { uint8_t* q = o; o += n; do { memcpy(q, s, 16); q += 16; s += 16; } while (q < o); }
                else if (back >= 8 && (uint32_t)(oe - o) >= n + 8) { uint8_t* q = o; o += n; do { memcpy(q, s, 8); q += 8; s += 8; } while (q < o); }
                else if (back == 1) { memset(o, *s, n); o += n; }
                else while (n--) *o++ = *s++;
            }
        }
        if (final) return (int)(o - out);
    }
}
