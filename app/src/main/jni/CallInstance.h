#pragma once

// From shadow-2 (Skins/CallInstance.h) — VERBATIM, no logic changes.
// Batch memory scanner: fills the ConfigInstance vectors by scanning
// libunity memory for ctor function pointers + fingerprint filters,
// instead of per-config ctor hooks.
// This does NOT touch Skins.h and mem.h — it only declares how the call
// is made: InitializeAllConfigsViaCtor(), invoked by SkinScanThread in
// 0x.cpp when sBool["InitializeSkin"] == true (set by the menu button).

#include "SafeVector.h"

#include <cstdio>
#include <cstring>
#include <cstdint>
#include <vector>
#include <unordered_set>
#include <unordered_map>
#include <map>
#include <future>
#include <thread>
#include <algorithm>
#include <atomic>
#include <chrono>

#include <sys/uio.h>       // iovec
#include <sys/syscall.h>
#include <unistd.h>        // getpid, syscall

// Raw memory reader via process_vm_readv syscall
static inline bool rawRead(uintptr_t addr, void* buf, size_t size) {
    if (!addr || addr < 0x10000ULL || addr > 0x7FFFFFFFFFFFULL) return false;
    iovec local  = { buf, size };
    iovec remote = { (void*)addr, size };
#if defined(__aarch64__)
    return syscall(270, getpid(), &local, 1, &remote, 1, 0) == (ssize_t)size;
#elif defined(__arm__)
    return syscall(376, getpid(), &local, 1, &remote, 1, 0) == (ssize_t)size;
#else
    return syscall(310, getpid(), &local, 1, &remote, 1, 0) == (ssize_t)size;
#endif
}

std::atomic<bool> g_BatchScanActive(false);
std::atomic<float> g_BatchScanProgress(0.0f);
inline std::atomic<long long> g_LastScanMs{0}; // v8: tagal ng huling scan sa ms (pang-verify ng speedup)

// ==========================================
// SECTIONS — Memory Map Parser
// ==========================================

struct KMemSection { uintptr_t start, end; };
static std::vector<KMemSection> kSecs;

static void kRefreshSections() {
    kSecs.clear();
    FILE* fp = fopen("/proc/self/maps", "r");
    if (!fp) return;
    char line[512];
    while (fgets(line, sizeof(line), fp)) {
        uintptr_t s = 0, e = 0;
        char perms[8] = {0};
        if (sscanf(line, "%lx-%lx %7s", &s, &e, perms) != 3) continue;
        if (perms[0] != 'r' || perms[1] != 'w') continue; 
        if (strchr(line, '/')) continue;          
        if (strstr(line, "[stack]")) continue;    
        if (e - s < 4096) continue;
        kSecs.push_back({s, e});
    }
    fclose(fp);
}

static std::vector<KMemSection> splitJobs(size_t numThreads) {
    std::vector<KMemSection> jobs;
    const uintptr_t PIECE = 32 * 1024 * 1024;   // 32MB chunks

    unsigned long long total = 0;
    for (auto& s : kSecs) total += (s.end - s.start);
    uintptr_t piece = (total / (numThreads * 4)); // v8: mas maraming jobs = walang idle thread sa dulo
    if (piece < (1 * 1024 * 1024)) piece = 1 * 1024 * 1024;
    if (piece > PIECE) piece = PIECE;

    for (auto& s : kSecs) {
        for (uintptr_t p = s.start; p < s.end; p += piece)
            jobs.push_back({p, std::min(p + piece, s.end)});
    }
    return jobs;
}

// ==========================================
// THREAD-LOCAL BUFFERS
// ==========================================

static thread_local std::vector<uint8_t> t_buf;
static inline uint8_t* tBuf() {
    if (t_buf.size() < 0x100000) t_buf.resize(0x100000);   // v8: 1MB buffer = 4x fewer syscalls
    return t_buf.data();
}
static inline constexpr size_t kScanChunk() { return 0x100000; } // v8: 1MB rawRead chunk

// ==========================================
// FLEXIBLE FILTER & TASK STRUCTS
// ==========================================

// Enum para sa laki ng value sa memory
enum FilterType {
    TYPE_BYTE = 1,   // uint8_t (1 byte - e.g. ColorID, ClothType, bool)
    TYPE_SHORT = 2,  // uint16_t (2 bytes - e.g. SpriteName, Short IDs)
    TYPE_INT = 4     // uint32_t / int (4 bytes - Default IDs)
};

struct FilterRule {
    uintptr_t offset;
    uint32_t minVal;
    uint32_t maxVal;
    FilterType type = TYPE_INT; // Default sa 4 bytes (TYPE_INT)
};

// Task Struct na kayang tumanggap ng KAHIT ILANG Refine Filters
struct CtorBatchTask {
    const char* configName;
    uintptr_t ctorRVA;
    SafeVector<void*>& targetVector;
    uintptr_t targetOffset;               // Descriptor offset (Default: 0x18)
    std::vector<FilterRule> filters;     // Array ng dynamic refinement rules
};


// Flexible Fingerprint Checker na sumusuporta sa Byte, Short, at Int
static inline bool checkFingerprint(uintptr_t objAddr, const uint8_t* buf, size_t off,
                                    size_t rd, const CtorBatchTask& t) {
    size_t n = t.filters.size();
    if (n == 0) return true;

    for (size_t i = 0; i < n; ++i) {
        const FilterRule& rule = t.filters[i];
        if (rule.offset == 0 && rule.minVal == 0 && rule.maxVal == 0) continue;

        uint32_t val = 0;
        size_t readSize = static_cast<size_t>(rule.type);

        // Subukang basahin sa thread-local buffer muna
        if (__builtin_expect(off + rule.offset + readSize <= rd, 1)) {
            if (rule.type == TYPE_BYTE) {
                val = *reinterpret_cast<const uint8_t*>(&buf[off + rule.offset]);
            } else if (rule.type == TYPE_SHORT) {
                uint16_t tmp = 0;
                memcpy(&tmp, &buf[off + rule.offset], 2);
                val = tmp;
            } else {
                memcpy(&val, &buf[off + rule.offset], 4);
            }
        } 
        // Boundary fallback via direct syscall
        else {
            if (rule.type == TYPE_BYTE) {
                uint8_t tmp = 0;
                if (!rawRead(objAddr + rule.offset, &tmp, 1)) return false;
                val = tmp;
            } else if (rule.type == TYPE_SHORT) {
                uint16_t tmp = 0;
                if (!rawRead(objAddr + rule.offset, &tmp, 2)) return false;
                val = tmp;
            } else {
                if (!rawRead(objAddr + rule.offset, &val, 4)) return false;
            }
        }

        // Suriin ang min/max range
        if (val < rule.minVal || val > rule.maxVal) {
            return false;
        }
    }

    return true;
}

// ==========================================
// ★ MULTI-FILTER BATCH SCANNER
// ==========================================

static inline size_t findFuncGroup(const std::vector<std::pair<uintptr_t, std::vector<size_t>>>& g, uintptr_t v) {
    for (size_t k = 0; k < g.size(); ++k) if (g[k].first == v) return k;
    return (size_t)-1;
}

static void grabAllByCtorChainBatchFast(const std::vector<CtorBatchTask>& tasks, const char* targetLib = "libunity.so") {
    auto tStart = std::chrono::steady_clock::now();
    g_BatchScanActive.store(true, std::memory_order_relaxed);
    g_BatchScanProgress.store(0.0f, std::memory_order_relaxed);
    kRefreshSections();
    if (kSecs.empty()) { g_BatchScanProgress.store(1.0f, std::memory_order_relaxed); g_BatchScanActive.store(false, std::memory_order_relaxed); return; }

    uintptr_t base = Tools::GetBaseAddress((char*)targetLib);
    if (!base) { g_BatchScanProgress.store(1.0f, std::memory_order_relaxed); g_BatchScanActive.store(false, std::memory_order_relaxed); return; }

    for (auto& t : tasks) t.targetVector.clear();

    // v8: ~21 tasks lang kaya linear search sa maliit na vector (cache-friendly),
    // mas mabilis kaysa unordered_map::find sa bawat 8 bytes ng memory.
    std::vector<std::pair<uintptr_t, std::vector<size_t>>> funcGroups;
    funcGroups.reserve(tasks.size());
    for (size_t i = 0; i < tasks.size(); ++i) {
        if (tasks[i].ctorRVA == 0) continue;
        uintptr_t fa = base + tasks[i].ctorRVA;
        size_t g = findFuncGroup(funcGroups, fa);
        if (g == (size_t)-1) funcGroups.emplace_back(fa, std::vector<size_t>{i});
        else funcGroups[g].second.push_back(i);
    }
    if (funcGroups.empty()) { g_BatchScanProgress.store(1.0f, std::memory_order_relaxed); g_BatchScanActive.store(false, std::memory_order_relaxed); return; }

    unsigned numThreads = std::thread::hardware_concurrency();
    if (numThreads == 0) numThreads = 4;
    if (numThreads < 4) numThreads = 4; // v8: za malo
    if (numThreads > 6) numThreads = 6; // v8: nagse-serialize ang syscall, sobrang threads = contention lang

    auto jobs = splitJobs(numThreads);
    std::atomic<size_t> jobCursor(0);

    const uintptr_t MASK = 0x00FFFFFFFFFFFFFFULL;
    const size_t CHUNK = kScanChunk();   // v8: 1MB

    // ─────────────────────────────────────────
    // STEP 1: SearchPointer Level 1 Resolution
    // ─────────────────────────────────────────
    using TargetPointerHits = std::unordered_map<uintptr_t, std::vector<size_t>>;
    std::vector<std::future<TargetPointerHits>> step1Futs;

    for (unsigned t = 0; t < numThreads; ++t) {
        step1Futs.push_back(std::async(std::launch::async, [&]() {
            TargetPointerHits local;
            local.reserve(1024);
            uint8_t* buf = tBuf();

            while (true) {
                size_t ji = jobCursor.fetch_add(1);
                if (ji >= jobs.size()) break;
                auto& job = jobs[ji];

                for (uintptr_t pos = job.start; pos + 8 <= job.end; pos += CHUNK) {
                    size_t rd = std::min<size_t>(CHUNK, (size_t)(job.end - pos));
                    if (rd < 8) break;
                    if (!rawRead(pos, buf, rd)) continue;

                    for (size_t off = 0; off + 8 <= rd; off += 8) {
                        if ((off & 63) == 0) __builtin_prefetch(&buf[off + 512], 0, 0); // v8
                        uintptr_t val;
                        memcpy(&val, &buf[off], 8);
                        val &= MASK;

                        if (val < 0x10000000ULL || val > 0x7FFFFFFFFFFFULL) continue; // v8: murang check muna

                        size_t fgi = findFuncGroup(funcGroups, val);
                        if (fgi == (size_t)-1) continue;

                        uintptr_t matchAddr = pos + off;

                        for (size_t taskIdx : funcGroups[fgi].second) {
                            const auto& task = tasks[taskIdx];
                            uintptr_t currentOffset = (task.targetOffset != 0) ? task.targetOffset : 0x18;

                            uintptr_t instancePointerTarget = 0;
                            if (off + currentOffset + 8 <= rd) {
                                memcpy(&instancePointerTarget, &buf[off + currentOffset], 8);
                            } else {
                                rawRead(matchAddr + currentOffset, &instancePointerTarget, 8);
                            }
                            instancePointerTarget &= MASK;

                            if (instancePointerTarget >= 0x10000000ULL && instancePointerTarget <= 0x7FFFFFFFFFFFULL) {
                                local[instancePointerTarget].push_back(taskIdx);
                            }
                        }
                    }
                }
                g_BatchScanProgress.store((float)jobCursor.load(std::memory_order_relaxed) / jobs.size() * 0.30f,
                                          std::memory_order_relaxed);
            }
            return local;
        }));
    }

    std::unordered_map<uintptr_t, std::vector<size_t>> targetPointerToTask;
    targetPointerToTask.reserve(8192); // v8: iwas rehash sa libo-libong hits
    for (auto& f : step1Futs) {
        for (auto& [targetPtr, idxs] : f.get()) {
            targetPointerToTask[targetPtr].insert(targetPointerToTask[targetPtr].end(), idxs.begin(), idxs.end());
        }
    }

    if (targetPointerToTask.empty()) {
        g_LastScanMs.store((long long)std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now() - tStart).count(), std::memory_order_relaxed);
        g_BatchScanProgress.store(1.0f, std::memory_order_relaxed);
        g_BatchScanActive.store(false, std::memory_order_relaxed);
        return;
    }

    // ─────────────────────────────────────────
    // STEP 2: Level-2 Instance Search & Multi-Rule Refine
    // ─────────────────────────────────────────
    jobCursor.store(0);
    using ThreadRes = std::unordered_map<size_t, std::vector<void*>>;
    std::vector<std::future<ThreadRes>> futs;

    for (unsigned t = 0; t < numThreads; ++t) {
        futs.push_back(std::async(std::launch::async, [&]() {
            ThreadRes local;
            local.reserve(512);
            uint8_t* buf = tBuf();

            while (true) {
                size_t ji = jobCursor.fetch_add(1);
                if (ji >= jobs.size()) break;
                auto& job = jobs[ji];

                for (uintptr_t pos = job.start; pos + 8 <= job.end; pos += CHUNK) {
                    size_t rd = std::min<size_t>(CHUNK, (size_t)(job.end - pos));
                    if (rd < 8) break;
                    if (!rawRead(pos, buf, rd)) continue;

                    for (size_t off = 0; off + 8 <= rd; off += 8) {
                        if ((off & 63) == 0) __builtin_prefetch(&buf[off + 512], 0, 0); // v8
                        uintptr_t val;
                        memcpy(&val, &buf[off], 8);
                        val &= MASK;

                        if (val < 0x10000000ULL || val > 0x7FFFFFFFFFFFULL) continue; // v8: murang check muna
                        auto it = targetPointerToTask.find(val);
                        if (it == targetPointerToTask.end()) continue;

                        uintptr_t objInstanceAddr = pos + off;

                        if (objInstanceAddr < 0x10000000ULL || objInstanceAddr > 0x7FFFFFFFFFFFULL) continue;
                        if ((objInstanceAddr & 0x7) != 0) continue;

                        for (size_t ti : it->second) {
                            if (checkFingerprint(objInstanceAddr, buf, off, rd, tasks[ti])) {
                                local[ti].push_back((void*)objInstanceAddr);
                            }
                        }
                    }
                }
                g_BatchScanProgress.store(
                    0.30f + ((float)jobCursor.load() / jobs.size()) * 0.70f,
                    std::memory_order_relaxed);
            }
            return local;
        }));
    }

    // ─────────────────────────────────────────
    // STEP 3: Safe Merge & Deduplicate
    // ─────────────────────────────────────────
    std::unordered_map<size_t, std::vector<void*>> merged;
    merged.reserve(tasks.size() * 2);
    for (auto& f : futs) {
        for (auto& [ti, objs] : f.get()) {
            auto& dst = merged[ti];
            dst.insert(dst.end(), objs.begin(), objs.end());
        }
    }

    for (auto& [ti, objs] : merged) {
        if (objs.size() > 1) { // v8: dedup dito (mura) para magaan ang appendUnique sort sa dulo
            std::sort(objs.begin(), objs.end());
            objs.erase(std::unique(objs.begin(), objs.end()), objs.end());
        }
        tasks[ti].targetVector.appendUnique(objs);
    }

    g_LastScanMs.store((long long)std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now() - tStart).count(), std::memory_order_relaxed);
    g_BatchScanProgress.store(1.0f, std::memory_order_relaxed);
    g_BatchScanActive.store(false, std::memory_order_relaxed);
}

// ==========================================
// INITIALIZER WITH FLEXIBLE REFINEMENT
// ==========================================

void InitializeAllConfigsViaCtor() {
    // Structure Syntax:
    // { Name, CtorRVA, TargetVector, TargetOffset (0x18), { {Offset1, Min1, Max1}, {Offset2, Min2, Max2}, ... } }

    std::vector<CtorBatchTask> tasks = {
        {
            "KillEffectItemConfConfigAddress", 
            gOff["KillEffectItemConfConfigAddress"], 
            killEffectItemInstance, 
            0x18, 
            { {0x2C, 520000000, 529999999, TYPE_INT} }
        },
        {
            "MythicSightConfig", 
            gOff["MythicSightConfigAddress"], 
            mythicSightInstance, 
            0x18, 
            { {0x20, 730000000, 739999999, TYPE_INT} }
        },
        {
            "MythicArmorConfigAddress", 
            gOff["MythicArmorConfigAddress"], 
            mythicArmorInstance, 
            0x18, 
            { {0x24, 670000000, 679999999, TYPE_INT} }
        },
        {
            "GunFlameItemConf", 
            gOff["xGunFlameItemConfConfig"], 
            GunFlameItemConfInstance, 
            0x18, 
            { {0x2C, 100, 999999999, TYPE_INT} }
        },
        {
            "WeaponConf", 
            gOff["WeaponConfAddress"], 
            weaponConfInstance, 
            0x18, 
            { {0x34, 10000000, 19999999, TYPE_INT} }
        },
        {
            "WeaponConfExtra", 
            gOff["WeaponConfExtraAddress"], 
            weaponExtraInstance, 
            0x18, 
            { {0x24, 10000000, 19999999, TYPE_INT} }
        },
        {
            "ItemResource", 
            gOff["ItemResourceAddress"], 
            itemResourceConfigInstance, 
            0x18, 
            { {0x1C, 10000, 999999999, TYPE_INT} }
        },
        {
            "Item2Inventory", 
            gOff["Item2InventoryAddress"], 
            itemInventoryInstance, 
            0x18, 
            { {0x20, 100000, 99999999, TYPE_INT} }
        },
        {
            "WeaponAssetGroup", 
            gOff["WeaponAssetGroupAddress"], 
            weaponAssetGroupInstance, 
            0x18, 
            { {0x8, 0, 0, TYPE_INT} }
        },
        {
            "WeaponPartAssetGroup", 
            gOff["xWeaponPartAssetGroupConfig"], 
            weaponPartAssetGroupConfig, 
            0x18, 
            { {0x8, 0, 0, TYPE_INT} } 
        },
        {
            "weaponFireEffectInstance", 
            gOff["WeaponFireEffectAddress"], 
            weaponFireEffectInstance, 
            0x18, 
            { {0x8, 0, 0, TYPE_INT} } 
        },       
        {
            "WeaponCamo", 
            gOff["WeaponCamoAddress"], 
            WeaponCamoInstance, 
            0x18, 
            { {0x8, 0, 0, TYPE_INT} } 
        },   
        {
            "VehicleSkinConf", 
            gOff["VehicleSkinConfAddress"], 
            VehicleSkinConfInstance, 
            0x18, 
            { {0x8, 0, 0, TYPE_INT} } 
        },        
        {
            "BRDropPlaneSkin", 
            gOff["BRDropPlaneSkinAddress"], 
            BRDropPlaneSkinConfigInstance, 
            0x18, 
            { {0x8, 0, 0, TYPE_INT} } 
        },       
        {
            "BREquipmentSkin", 
            gOff["BREquipmentSkinAddress"], 
            BREquipmentSkinInstance, 
            0x18, 
            { {0x8, 0, 0, TYPE_INT} } 
        },             
        {
            "BRProfessionChip",
            gOff["BRProfessionChipAddress"],
            BRProfessionChipInstance,
            0x18,
            { {0x16, 0, 6, TYPE_BYTE} }
        },
        {
            "BRProfessionChipSkin",
            gOff["BRProfessionChipSkinAddress"],
            BRProfessionChipSkinInstance,
            0x18,
            { {0x20, 0, 6, TYPE_BYTE} }
        },
        {
            "CharacterModel", 
            gOff["CharacterModelAddress"], 
            CharacterModelConfigInstance, 
            0x18, 
            { {0x8, 0, 0, TYPE_INT} } 
        },        
        {
            "BRDeadboxSkin", 
            gOff["BRDeadboxSkinAddress"], 
            BRDeadboxSkinConfigInstance, 
            0x18, 
            { {0x8, 0, 0, TYPE_INT} } 
        },                  
        {
            "RoleConf", 
            gOff["RoleConfAddress"], 
            RoleConfConfigInstance, 
            0x18, 
            { {0x34, 100, 999999999, TYPE_INT}, {0x22, 0, 5, TYPE_BYTE} }
        },         
        {
            "RoleSkin", 
            gOff["RoleSkinAddress"], 
            RoleSkinConfigInstance, 
            0x18, 
            { {0x60, 200000000, 299999999, TYPE_INT} }
        },           
        {
            "RolePackConf", 
            gOff["RolePackConfAddress"], 
            RolePackConfConfigInstance, 
            0x18, 
            { {0x8, 0, 0, TYPE_INT} } 
        },           
        {
            "ExecutionConf", 
            gOff["ExecutionConfAddress"], 
            ExecutionConfConfigInstance, 
            0x18, 
            { {0x8, 0, 0, TYPE_INT} } 
        }
        /*
        {
            // Button instances pre-existing the ctor hook (e.g. lobby built before
            // init). No fingerprint filters: UpdateCharacterAssetMap validates entries
            // (nonzero IDs + live CharacterModel join) and drops the rest.
            "AssetDownloadBtn",
            gOff["kAssetDownloadBtnTemplate"],
            AssetDownloadBtnTemplate,
            0x18,
            { }
        }
        */
    };

    grabAllByCtorChainBatchFast(tasks, "libunity.so");
}

