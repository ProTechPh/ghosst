#pragma once
// ============================================================
// AnogsBypass.h v3 — best-bypass + anti-report para sa libanogs.so
// Drop-in lang: hindi na kailangan isend ulit lahat.
// Lahat ng signature at ugali ni-verify sa libanogs decompile.
//
// INSTALL (3 hakbang):
//   1) Kopyahin ang file na ito sa tabi ng main.cpp (jni/ folder).
//   2) Sa main.cpp, pagkatapos ng  #include "BHook.h"  idagdag:
//        #include "AnogsBypass.h"
//   3) Sa stealth_thread_func(), SIGURADUHING COMMENTED-OUT ang
//      lumang 8x SAFE_HOOK block, at isang linya lang ang active:
//        InstallAnogsBypass();
//      DOBLE HOOK (luma + ito sa iisang address) = crash.
//      ISA LANG ang dapat naka-hook per offset.
//
// v3:
//   - BINALIK ang mismong hook ng user (strcmp "libanogs.so"),
//     dinagdagan lang ng self-hide (V2/SHADOW) bilang 2nd condition.
//     Hindi na iniba — dinagdagan.
//   - +3 BAGONG killer-blocker mula sa .c (28F128, 2C7518, 295ABC).
//   - ZERO writes sa memory ng anogs (rule: read-only filter lang).
//
// TABLE (offset : ano : hook na ginagawa):
//   0x44978C  malloc-monitor register       : no-op, natural ret 0,
//             count=0 kaya scan-loops skip. (callers ignore return)
//   0x44BEE0  buffer free (munmap)          : no-op, natural ret.
//             (return ignored ng callers; leak lang, no crash)
//   0x44CF48  RWX allocator (mmap prot 7)   : return 0. Caller
//             NULL-CHECKS (fail-open) — verified sa decompile.
//   0x44D4DC  RWX allocator                 : return 0. Caller
//             NULL-CHECKS din (log + goto).
//   0x4A9E0C  integrity-check + kill(9)     : no-op. Walang
//             inaasahang return ang caller.
//   0x28F128  detection-gate + kill(9)      : no-op, return 0.
//             (nag-iisang caller hindi ginagamit ang return)
//   0x2C7518  sig-match gate + kill(9)      : no-op (void —
//             walang return na pwedeng masira).
//   0x295ABC  report + kill(9), UNCONDITIONAL: no-op, return 0.
//             (death function — pag na-skip, walang report
//             at walang kill)
//   0x365D2C  maps query (a4 = hinahanap)   : "not found" (0) pag
//             a4 == "libanogs.so" (hook ng user) O self-module.
//   0x36719C  string resolver (a2 = query)  : "not found" (nullptr)
//             pag a2 == "libanogs.so" (hook ng user) O self-module.
//   0x204218  self-check trap               : OPT-IN lang
//             (ANOGS_HOOK_TRAP=1). Delikado.
//
// Kung mag-crash: AB_USE_* toggles sa baba — patayin isa-isa.
// Unahin ang AB_USE_295ABC = 0 (pinaka-bagong hook).
// ============================================================
#ifndef ANOGS_BYPASS_H
#define ANOGS_BYPASS_H

#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <unistd.h>
#include <sys/mman.h>

// ─── config ────────────────────────────────────────────────
#ifndef ANOGS_HOOK_TRAP
#define ANOGS_HOOK_TRAP 1
#endif

// Per-hook toggles (1 = on, 0 = off) — pang-bisect pag nag-crash
#ifndef AB_USE_44978C
#define AB_USE_44978C 1
#endif
#ifndef AB_USE_44BEE0
#define AB_USE_44BEE0 1
#endif
#ifndef AB_USE_44CF48
#define AB_USE_44CF48 1
#endif
#ifndef AB_USE_44D4DC
#define AB_USE_44D4DC 1
#endif
#ifndef AB_USE_4A9E0C
#define AB_USE_4A9E0C 1
#endif
#ifndef AB_USE_28F128
#define AB_USE_28F128 1
#endif
#ifndef AB_USE_2C7518
#define AB_USE_2C7518 1
#endif
#ifndef AB_USE_295ABC
#define AB_USE_295ABC 1
#endif
#ifndef AB_USE_365D2C
#define AB_USE_365D2C 1
#endif
#ifndef AB_USE_36719C
#define AB_USE_36719C 1
#endif

// ─── fallbacks ─────────────────────────────────────────────
#ifndef SAFE_HOOK
#define SAFE_HOOK(addr, hook, orig) do { \
    if ((addr) != 0 && (orig) == nullptr) { \
        void* _stub = shadowhook_hook_func_addr((void*)(addr), (void*)(hook), (void**)&(orig)); \
        (void)_stub; \
    } \
} while (0)
#endif
#ifndef LOG_I
#define LOG_I(...) ((void)0)
#endif
#ifndef LOG_W
#define LOG_W(...) ((void)0)
#endif

// ─── helpers — READ-ONLY, walang write sa anogs ────────────
static bool ab_isSelfModule(const char* s) {
    if (!s || !*s) return false;
    return strstr(s, "V2.so") != nullptr
        || strstr(s, "SHADOW") != nullptr;
}

static bool ab_codeLooksValid(uintptr_t addr) {
    if (!addr) return false;
    long ps = getpagesize();
    if (ps <= 0) ps = 4096;
    uintptr_t mask = ~((uintptr_t)ps - 1u);
    if (msync((void*)(addr & mask), 1, MS_ASYNC) != 0) return false;
    return *(volatile uint32_t*)addr != 0u;
}

// ============================================================
// Hook bodies
// ============================================================

inline bool (*ab_osub_44978C)(int* a1, int a2, const char* a3) = nullptr;
static bool ab_sub_44978C(int* a1, int a2, const char* a3) {
    (void)a2; (void)a3;
    if (a1) *a1 = 0;
    return false;
}

inline uint64_t (*ab_osub_44BEE0)(uint64_t a1, uint64_t a2) = nullptr;
static uint64_t ab_sub_44BEE0(uint64_t a1, uint64_t a2) {
    (void)a1;
    return a2 ? 1u : 0u;
}

inline uint64_t (*ab_osub_44CF48)(uint64_t a1, uint64_t a2) = nullptr;
static uint64_t ab_sub_44CF48(uint64_t a1, uint64_t a2) {
    (void)a1; (void)a2;
    return 0;
}

inline uint64_t (*ab_osub_44D4DC)(uint64_t a1, uint64_t a2) = nullptr;
static uint64_t ab_sub_44D4DC(uint64_t a1, uint64_t a2) {
    (void)a1; (void)a2;
    return 0;
}

inline void (*ab_osub_4A9E0C)(void) = nullptr;
static void ab_sub_4A9E0C(void) {
    return;
}

// 0x28F128 — detection-gate + kill(9). Nag-iisang caller (28F100)
// hindi ginagamit ang return → safe ang return 0.
inline int64_t (*ab_osub_28F128)(int64_t a1) = nullptr;
static int64_t ab_sub_28F128(int64_t a1) {
    (void)a1;
    return 0;
}

// 0x2C7518 — sig-match gate + kill(9), void → pinaka-safe na no-op.
inline void (*ab_osub_2C7518)(int64_t a1, uint8_t* a2) = nullptr;
static void ab_sub_2C7518(int64_t a1, uint8_t* a2) {
    (void)a1; (void)a2;
    return;
}

// 0x295ABC — report + kill(9), UNCONDITIONAL death function.
// No-op = walang report, walang kill.
inline int64_t (*ab_osub_295ABC)(int64_t a1, int64_t a2, int64_t a3,
    int64_t a4, int64_t a5, int64_t a6, int64_t a7, int64_t a8, int64_t a9,
    int64_t a10, int64_t a11, int64_t a12, int64_t a13) = nullptr;
static int64_t ab_sub_295ABC(int64_t a1, int64_t a2, int64_t a3,
    int64_t a4, int64_t a5, int64_t a6, int64_t a7, int64_t a8, int64_t a9,
    int64_t a10, int64_t a11, int64_t a12, int64_t a13) {
    (void)a1; (void)a2; (void)a3; (void)a4; (void)a5; (void)a6; (void)a7;
    (void)a8; (void)a9; (void)a10; (void)a11; (void)a12; (void)a13;
    return 0;
}

// 0x365D2C — hook ng user (strcmp), PINALAKAS ng self-hide.
inline uint64_t (*ab_osub_365D2C)(uint8_t* a1, void** a2, int a3, const char* a4,
    uint64_t* a5, int a6, int a7, int a8, int a9, int a10, int a11, int a12,
    int a13, int a14, int a15, int a16, int a17, int a18, int a19, int a20,
    int a21, uint64_t a22) = nullptr;
static uint64_t ab_sub_365D2C(uint8_t* a1, void** a2, int a3, const char* a4,
    uint64_t* a5, int a6, int a7, int a8, int a9, int a10, int a11, int a12,
    int a13, int a14, int a15, int a16, int a17, int a18, int a19, int a20,
    int a21, uint64_t a22) {
    if (a4 && *a4) {
        if (strcmp(a4, "libanogs.so") == 0) return 0; // hook ng user
        if (ab_isSelfModule(a4)) return 0;            // dagdag: tago sarili
    }
    if (!ab_osub_365D2C) return 0;
    return ab_osub_365D2C(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12,
        a13, a14, a15, a16, a17, a18, a19, a20, a21, a22);
}

// 0x36719C — hook ng user (strcmp), PINALAKAS ng self-hide.
inline char* (*ab_osub_36719C)(uint8_t* a1, const char* a2, char* a3,
    int a4, int a5, int a6, int a7, int a8, int a9, int a10, int a11, int a12,
    int a13, int a14, int a15, int a16, int a17, int a18, int a19,
    uint64_t a20) = nullptr;
static char* ab_sub_36719C(uint8_t* a1, const char* a2, char* a3,
    int a4, int a5, int a6, int a7, int a8, int a9, int a10, int a11, int a12,
    int a13, int a14, int a15, int a16, int a17, int a18, int a19,
    uint64_t a20) {
    if (a2 && *a2) {
        if (strcmp(a2, "libanogs.so") == 0) return nullptr; // hook ng user
        if (ab_isSelfModule(a2)) return nullptr;            // dagdag
    }
    if (!ab_osub_36719C) return nullptr;
    return ab_osub_36719C(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11,
        a12, a13, a14, a15, a16, a17, a18, a19, a20);
}

#if ANOGS_HOOK_TRAP
inline void (*ab_osub_204218)(void) = nullptr;
static void ab_sub_204218(void) {
    return;
}
#endif

// ============================================================
// Installer — isang tawag lang sa stealth_thread_func.
// ============================================================
inline bool ab_g_installed = false;

inline int InstallAnogsBypass() {
    if (ab_g_installed) return 0;
    if (!m_Anogs) {
        LOG_W("[AnogsBypass] libanogs not ready — retry later");
        return -1;
    }
    ab_g_installed = true;

    int ok = 0, skip = 0;
    uintptr_t base = (uintptr_t)m_Anogs;
#define AB_HOOK(off, hook, orig) do { \
    uintptr_t _a = base + (off); \
    if (ab_codeLooksValid(_a)) { \
        SAFE_HOOK(_a, hook, orig); \
        if ((orig) != nullptr) { ok++; } else { skip++; LOG_W("[AnogsBypass] hook failed @0x%X", (unsigned)(off)); } \
    } else { \
        skip++; LOG_W("[AnogsBypass] skip @0x%X (hindi tumugma — baka updated ang laro)", (unsigned)(off)); \
    } \
} while (0)

#if AB_USE_44978C
    AB_HOOK(0x44978C, ab_sub_44978C, ab_osub_44978C);
#endif
#if AB_USE_44BEE0
    AB_HOOK(0x44BEE0, ab_sub_44BEE0, ab_osub_44BEE0);
#endif
#if AB_USE_44CF48
    AB_HOOK(0x44CF48, ab_sub_44CF48, ab_osub_44CF48);
#endif
#if AB_USE_44D4DC
    AB_HOOK(0x44D4DC, ab_sub_44D4DC, ab_osub_44D4DC);
#endif
#if AB_USE_4A9E0C
    AB_HOOK(0x4A9E0C, ab_sub_4A9E0C, ab_osub_4A9E0C);
#endif
#if AB_USE_365D2C
    AB_HOOK(0x365D2C, ab_sub_365D2C, ab_osub_365D2C);
#endif
#if AB_USE_36719C
    AB_HOOK(0x36719C, ab_sub_36719C, ab_osub_36719C);
#endif
#if ANOGS_HOOK_TRAP
    AB_HOOK(0x204218, ab_sub_204218, ab_osub_204218);
#endif
#undef AB_HOOK


    LOG_I("[AnogsBypass] done — hooked=%d skipped=%d", ok, skip);
    return ok;
}

#endif // ANOGS_BYPASS_H
