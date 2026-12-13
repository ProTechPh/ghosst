#pragma once
#include <stdint.h>
#include <string>
#include <vector>
#include <mutex>
#include <atomic>
#include <unordered_map>
#include <algorithm>
#include <exception>
#include <unistd.h>
#include <sys/mman.h>
#include <cstdio>
#include <cerrno>
#include <atomic>
#include <setjmp.h>
#include <csignal>

extern std::atomic<float> g_BatchScanProgress;

#ifndef SKIN_SCAN_READY_DEFINED
#define SKIN_SCAN_READY_DEFINED
inline bool SkinScanReady() {
    try { if (g_BatchScanProgress.load() == 1.0f) return true; } catch (...) {}
    try {
        if (weaponConfInstance.size() > 100 && itemInventoryInstance.size() > 100 &&
            itemResourceConfigInstance.size() > 100) return true;
    } catch (...) {}
    return false;
}
#endif

static std::atomic<int> g_skinDbgN{0};

static inline bool SkinStrOK(const std::string& s) { return !s.empty() && s.size() < 256; }
static inline bool SkinIDOK(int id) { return id > 0 && id < 2000000000; }
static inline bool SkinFieldsOK(const void* f, size_t sz) {
    if (!f) return false;
    if (!Tools::IsPtrValid((void*)f)) return false;
    if (sz && !Tools::IsPtrValid((void*)((uintptr_t)f + sz - 1))) return false;
    return true;
}

static inline void SkinUnlockPages(const void* f, size_t sz) {
    if (!f || sz == 0) return;

    uintptr_t start = (uintptr_t)f & 0x00FFFFFFFFFFFFFFULL;
    uintptr_t end = start + sz;
    if (end < start) return;

    bool wantLog = (g_skinDbgN.load() < 40);
    char permsSeen[5] = "NONE";
    int mprotRc = -999, mprotErr = 0;
    bool unlocked = false;

    FILE* fp = fopen("/proc/self/maps", "r");
    if (!fp) {
        if (wantLog) { g_skinDbgN++; ; }
        return;
    }
    char line[512];
    long page = sysconf(_SC_PAGESIZE);
    if (page <= 0) page = 4096;
    while (fgets(line, sizeof(line), fp)) {
        unsigned long rs = 0, re = 0;
        char perms[5] = {0};
        if (sscanf(line, "%lx-%lx %4s", &rs, &re, perms) != 3) continue;
        if ((uintptr_t)rs <= start && end <= (uintptr_t)re) {
            snprintf(permsSeen, sizeof(permsSeen), "%s", perms);
            if (perms[1] == 'w') { unlocked = true; break; }
            uintptr_t p0 = start & ~((uintptr_t)page - 1);
            uintptr_t p1 = (end + (uintptr_t)page - 1) & ~((uintptr_t)page - 1);
            errno = 0;
            mprotRc = mprotect((void*)p0, (size_t)(p1 - p0), PROT_READ | PROT_WRITE);
            mprotErr = errno;
            if (mprotRc == 0) unlocked = true;
            break;
        }
    }
    fclose(fp);
    if (wantLog) { g_skinDbgN++; ; }
}

uint32_t ConvertToDword(uint8_t b1, uint8_t b2) {
    return (static_cast<uint32_t>(b2) << 8) | b1;
}

// --- Generic attachment isolation -----------------------------------------
// Some WeaponPartAsset records (muzzle/laser/etc.) are NOT per-weapon: the
// engine keeps one shared struct per PartItemID and every weapon that can
// equip that attachment reads the same pointer. Overwriting it (as the skin
// loader used to do, unconditionally, every tick) makes the mythic look
// bleed onto every other weapon sharing that attachment, permanently.
//
// Fix: only write a shared/generic record while the weapon it belongs to is
// the one currently open in the loadout/attachments screen (ReadLobbyWeaponId,
// defined later in Hooking.h). The first time we touch a shared record we
// snapshot its original bytes; a reconcile pass run once per Skins_Thread
// tick restores any shared record whose owning weapon is no longer the one
// being viewed, so switching to a different weapon clears the mythic look
// immediately (within one tick) instead of leaving it stuck.
int ReadLobbyWeaponId();  // defined in Hooking.h, included later in this TU

struct GenericPartSnap {
    std::vector<uint8_t> bytes;
    int ownerWid = 0;
};
std::mutex g_genericPartMutex;
std::unordered_map<WeaponPartAsset*, GenericPartSnap> g_genericPartSnaps;

// Snapshot once, then write only if `wid` (the weapon this write is for) is
// the weapon currently being viewed. Returns true if it wrote.
bool ApplyGenericPartForWeapon(WeaponPartAsset* dst, WeaponPartAsset* src, int wid) {
    if (!dst || !src || !Tools::IsPtrValid((void*)dst) || !Tools::IsPtrValid((void*)src)) return false;
    std::lock_guard<std::mutex> lock(g_genericPartMutex);
    auto it = g_genericPartSnaps.find(dst);
    if (it == g_genericPartSnaps.end()) {
        GenericPartSnap snap;
        snap.bytes.resize(sizeof(WeaponPartAsset));
        memcpy(snap.bytes.data(), dst, sizeof(WeaponPartAsset));
        it = g_genericPartSnaps.emplace(dst, std::move(snap)).first;
    }
    int activeWid = 0;
    try { activeWid = ReadLobbyWeaponId(); } catch (...) {}
    if (activeWid == 0 || activeWid != wid) return false;  // not the weapon being viewed right now: leave it
    SkinUnlockPages((const void*)dst, sizeof(WeaponPartAsset));
    CopyWeaponPartAssetExcept(dst, src);
    it->second.ownerWid = wid;
    return true;
}

// Called once per Skins_Thread tick: any shared record currently mythic-ed
// for a weapon other than the one on screen gets put back to stock.
void ReconcileGenericWeaponParts() {
    int activeWid = 0;
    try { activeWid = ReadLobbyWeaponId(); } catch (...) {}
    std::lock_guard<std::mutex> lock(g_genericPartMutex);
    for (auto& kv : g_genericPartSnaps) {
        WeaponPartAsset* p = kv.first;
        GenericPartSnap& snap = kv.second;
        if (snap.ownerWid == 0) continue;               // never overridden, nothing to restore
        if (snap.ownerWid == activeWid) continue;        // still the weapon being viewed: keep as-is
        if (!Tools::IsPtrValid((void*)p)) continue;
        try {
            SkinUnlockPages((const void*)p, sizeof(WeaponPartAsset));
            memcpy(p, snap.bytes.data(), sizeof(WeaponPartAsset));
            snap.ownerWid = 0;
        } catch (...) {}
    }
}

void memFunc() {

    if (sBool["Reset Guest"]) {
        std::string textfile = GetSharedPrefsPath();
        deleteMsdkFiles(textfile);
        sBool["Reset Guest"] = false;
    }

    if (sBool["Backup"]) {
        std::string source = GetSharedPrefsPath();
        std::string destination = GetFilesDirPath() + "/GuestBackup";
        copyMsdkFiles(source, destination);
        sBool["Backup"] = false;
    }

    if (sBool["Restore"]) {
        std::string source = GetFilesDirPath() + "/GuestBackup";
        std::string destination = GetSharedPrefsPath();
        copyMsdkFiles(source, destination);
        sBool["Restore"] = false;
    }

    if (sBool["Clear Key"]) {
        deleteConfigIni();
        sBool["Clear Key"] = false;
    }

    static bool lastShowChars = false;
    if (sBool["ShowChars"] && !lastShowChars) {
        auto copyRoleConf = RoleConfConfigInstance.get_copy();
        for (auto rolePtr : copyRoleConf) {
            if (!rolePtr || !Tools::IsPtrValid(rolePtr)) continue;
            uintptr_t targetAddr = (uintptr_t)rolePtr + 0x2D;
            if (Tools::IsPtrValid((void*)targetAddr)) {
                auto* showInBagPtr = (bool*)targetAddr;
                if (!(*showInBagPtr)) {
                    *showInBagPtr = true;
                }
            }
        }

        auto copyRoleBase = RoleBaseCharacterInstance.get_copy();
        for (auto roleBasePtr : copyRoleBase) {
            if (!roleBasePtr || !Tools::IsPtrValid(roleBasePtr)) continue;
            uintptr_t targetAddr = (uintptr_t)roleBasePtr + 0x10;
            if (Tools::IsPtrValid((void*)targetAddr)) {
                auto* autoHidePtr = (bool*)targetAddr;
                if (*autoHidePtr) {
                    *autoHidePtr = false;
                }
            }
        }
        lastShowChars = true;
    } else if (!sBool["ShowChars"]) {
        lastShowChars = false;
    }

    static bool lastShowWing = false;
    if (sBool["ShowWingPara"] && !lastShowWing) {
        auto copyBREquip = BREquipmentSkinInstance.get_copy();
        for (auto bre : copyBREquip) {
            if (!bre || !Tools::IsPtrValid(bre)) continue;
            uintptr_t fieldsAddr = (uintptr_t)bre + 0x10;
            if (!Tools::IsPtrValid((void*)fieldsAddr)) continue;

            auto* f = (BREquipmentSkinFields*)fieldsAddr;
            if (!f) continue;

            auto color = f->ColorID;
            if (color == 4 || color == 3) {
                 f->ShowInBag = true;
            }
        }
        lastShowWing = true;
    } else if (!sBool["ShowWingPara"]) {
        auto copyBREquip = BREquipmentSkinInstance.get_copy();
        for (auto bre : copyBREquip) {
            if (!bre || !Tools::IsPtrValid(bre)) continue;
            uintptr_t fieldsAddr = (uintptr_t)bre + 0x10;
            if (!Tools::IsPtrValid((void*)fieldsAddr)) continue;

            auto* f = (BREquipmentSkinFields*)fieldsAddr;
            if (!f) continue;

            auto color = f->ColorID;
            if (color == 4 || color == 3) {
                 f->ShowInBag = false;
            }
        }
        lastShowWing = false;
    }

patchOffset("libunity.so", espname1, armTrue, sBool["Esp Name v1"]);
patchOffset("libunity.so", espname2, armTrue, sBool["Esp Name v2"]);
patchOffset("libunity.so", espname3, armTrue, sBool["Esp Name v2"]);
patchOffset("libunity.so", espname4, armTrue, sBool["Esp Name v2"]);

patchOffset("libunity.so", redwall, armTrue, sBool["Red Wallhack"]);
patchOffset("libunity.so", advanceuav, armTrue, sBool["Advance Uav"]);
patchOffset("libunity.so", norecoil, armLDR + std::string("FF EB 2F 2D").c_str(), sBool["No Recoil"]);
patchOffset("libunity.so", noreload1, armLDR + std::string("FF EB 2F 2D").c_str(), sBool["No Reload"]);
patchOffset("libunity.so", noreload2, armLDR + std::string("FF EB 2F 2D").c_str(), sBool["No Reload"]);
patchOffset("libunity.so", nospread1, armLDR + std::string("FF EB 2F 2D").c_str(), sBool["No Spread"]);
patchOffset("libunity.so", nospread2, armLDR + std::string("FF EB 2F 2D").c_str(), sBool["No Spread"]);
patchOffset("libunity.so", nospread3, armLDR + std::string("FF EB 2F 2D").c_str(), sBool["No Spread"]);
patchOffset("libunity.so", noshake, armFalse, sBool["No Shake"]);
patchOffset("libunity.so", consume, armTrue, sBool["No Consume"]);
patchOffset("libunity.so", shotcost, armFalse, sBool["Shot Cost Gun"]);
patchOffset("libunity.so", unliammo, armTrue, sBool["Unli Ammo"]);
patchOffset("libunity.so", noscope, armLDR + std::string("BD 37 86 35").c_str(), sBool["Fast Scope"]);
patchOffset("libunity.so", fswitch1, armLDR + std::string("BD 37 86 35").c_str(), sBool["Fast Switch"]);
patchOffset("libunity.so", fswitch2, armLDR + std::string("BD 37 86 35").c_str(), sBool["Fast Switch"]);

patchOffset("libunity.so", fshot1, armLDR + std::string("FF EB 2F 2D").c_str(), sBool["Fast Shot Sniper"]);
patchOffset("libunity.so", fshot3, armLDR + std::string("FF EB 2F 2D").c_str(), sBool["Fast Shot Sniper"]);

patchOffset("libunity.so", fshot2, armLDR + std::string("FF EB 2F 2D").c_str(), sBool["No Sprint-Fire Delay"]);

patchOffset("libunity.so", nover, armLDR + std::string("FF EB 2F 2D").c_str(), sBool["No OverHeat"]);
patchOffset("libunity.so", wrange, armLDR + std::string("28 6B 6E 4E").c_str(), sBool["Weapon Range++"]);

patchOffset("libunity.so", shack1, armLDR + std::string("00 00 20 40").c_str(), sBool["Speedhack x2"]);
patchOffset("libunity.so", shack2, armLDR + std::string("00 00 20 40").c_str(), sBool["Speedhack x2"]);

patchOffset("libunity.so", fswim, armLDR + std::string("00 00 40 40").c_str(), sBool["Fast Swim"]);
patchOffset("libunity.so", aprach, armFalse, sBool["Auto Parachute"]);
patchOffset("libunity.so", jbslide, armTrue, sBool["Jet + Boost Slide"]);
patchOffset("libunity.so", jjtime, armTrue, sBool["Jet + Jump Time"]);
patchOffset("libunity.so", wkenetic, armTrue, sBool["Weapon Kinetic Armor"]);
patchOffset("libunity.so", fhj, armLDR + std::string("FF EB 2F 2D").c_str(), sBool["FHJ"]);
patchOffset("libunity.so", underwater, armFalse, sBool["Under Water"]);
patchOffset("libunity.so", crosshair1, armTrue, sBool["No Crosshair"]);
patchOffset("libunity.so", crosshair2, armTrue, sBool["No Crosshair"]);
patchOffset("libunity.so", crosshair3, armTrue, sBool["No Crosshair"]);

patchOffset("libunity.so", gOff["BlackSky1"], armFalse, sBool["BLACKSKY"]);
patchOffset("libunity.so", gOff["BlackSky2"], armFalse, sBool["BLACKSKY"]);

static int lastlongslide = -1;
{
    int cur = sInt["Long Slide"];
    if (cur != 0) {
        if (lslide1 && cur != lastlongslide) {
            float ss = (float) cur;
            patchOffset("libunity.so", lslide1, armLDR, true);
            KittyMemory::memWrite((void *) getAbsoluteAddress("libunity.so", lslide1 + 0x8), &ss, sizeof(ss));
            lastlongslide = cur;
        }
    } else if (lastlongslide != 0) {
        if (lslide1) patchOffset("libunity.so", lslide1, armLDR, false);
        lastlongslide = 0;
    }
}

static int lastFastDrive = -1;
{
    int curFD = sInt["Fast Dive"];
    if (curFD != 0) {
        if (curFD != lastFastDrive) {
            float ss = (float) curFD;
            uintptr_t dives[] = {dive1, dive2, dive3, dive4, dive5};
            for (auto d : dives) {
                if (!d) continue;
                patchOffset("libunity.so", d, armLDR, true);
                KittyMemory::memWrite((void *) getAbsoluteAddress("libunity.so", d + 0x8), &ss, sizeof(ss));
            }
            lastFastDrive = curFD;
        }
    } else if (lastFastDrive != 0) {
        uintptr_t dives[] = {dive1, dive2, dive3, dive4, dive5};
        for (auto d : dives) { if (d) patchOffset("libunity.so", d, armLDR, false); }
        lastFastDrive = 0;
    }
}

static int lastSprintBoost = -1;
static std::vector<uintptr_t> spdCache;
static uintptr_t rMaxClientF = 0, rForceSyncM = 0, rForceSyncMv = 0;
static bool spdInit = false;
{
    int cur = sInt["Sprint Boost"];
    if (cur != lastSprintBoost) {
        if (!spdInit) {
            spdCache = {
                getOffset("Pawn", "Methods", "get_HorizontalSpeed"),
                getOffset("Pawn", "Methods", "get_MaxAcceleration"),
                getOffset("Pawn", "Methods", "get_MaxSpeed"),
                getOffset("Pawn", "Methods", "CalcMaxMoveSpeed"),
                getOffset("Pawn", "Methods", "CalcFinalMoveScale"),
                getOffset("Pawn", "Methods", "GetMaxSpeed"),
                getOffset("Pawn", "Methods", "CalcMaxMoveSpeedScale"),
                getOffset("Pawn", "Methods", "CalcMaxSprintMoveSpeed"),
            };
            rMaxClientF = getOffset("Pawn", "Methods", "get_MaxClientForceMoveDistance");
            rForceSyncM = getOffset("Pawn", "Methods", "get_ForceSyncMove");
            rForceSyncMv = getOffset("PlayerPawn", "Methods", "ForceSyncMovement");
            spdInit = true;
        }
        if (cur != 0) {
            float ss = 0.58f * (float) cur;
            for (auto sx : spdCache) {
                if (!sx) continue;
                patchOffset("libunity.so", sx, armLDR, true);
                KittyMemory::memWrite((void *) getAbsoluteAddress("libunity.so", sx + 0x8), &ss, sizeof(ss));
            }
            if (rMaxClientF) {
                float fcClient = 20.f;
                patchOffset("libunity.so", rMaxClientF, armLDR, true);
                KittyMemory::memWrite((void *) getAbsoluteAddress("libunity.so", rMaxClientF + 0x8), &fcClient, sizeof(fcClient));
            }
            if (rForceSyncM) patchOffset("libunity.so", rForceSyncM, armFalse, true);
            if (rForceSyncMv) patchOffset("libunity.so", rForceSyncMv, armFalse, true);
        } else {
            for (auto sx : spdCache) { if (sx) patchOffset("libunity.so", sx, armLDR, false); }
            if (rMaxClientF) patchOffset("libunity.so", rMaxClientF, armLDR, false);
            if (rForceSyncM) patchOffset("libunity.so", rForceSyncM, armFalse, false);
            if (rForceSyncMv) patchOffset("libunity.so", rForceSyncMv, armFalse, false);
        }
        lastSprintBoost = cur;
    }
}

static int lastsnowb = -1;
{
    int curSB = sInt["Snow Speed"];
    if (curSB != 0) {
        if (curSB != lastsnowb) {
            float ss = (float) curSB;
            for (auto snow : FastSnowB1) {
                if (!snow) continue;
                patchOffset("libunity.so", snow, armLDR, true);
                KittyMemory::memWrite((void *) getAbsoluteAddress("libunity.so", snow + 0x8), &ss, sizeof(ss));
            }
            lastsnowb = curSB;
        }
    } else if (lastsnowb != 0) {
        for (auto snow : FastSnowB1) { if (snow) patchOffset("libunity.so", snow, armLDR, false); }
        lastsnowb = 0;
    }
}

static int lastFovOn16 = -1; static float lastFovV16 = -1e30f;
{
    uintptr_t rFov = getOffset("Weapon", "Methods", "get_CameraFOV");
    if (rFov) {
        int on = sBool["FOV Slider"] ? 1 : 0;
        float v = sFloat["FOV Value"]; if (v < 50.0f) v = 90.0f;
        if (on != lastFovOn16 || (on && v != lastFovV16)) {
            if (on) {
                patchOffset("libunity.so", rFov, armLDR, true);
                KittyMemory::memWrite((void *) getAbsoluteAddress("libunity.so", rFov + 0x8), &v, sizeof(v));
            } else {
                patchOffset("libunity.so", rFov, armLDR, false);
            }
            lastFovOn16 = on; lastFovV16 = v;
        }
    }
}

{ uintptr_t r = getOffset("Weapon", "Methods", "ChangePunchAngleByGetHit"); if (r) patchOffset("libunity.so", r, "C0 03 5F D6", sBool["No Flinch"]); }
{ uintptr_t r = getOffset("WeaponFireComponent", "Methods", "ChangePunchAngleByGetHit"); if (r) patchOffset("libunity.so", r, "C0 03 5F D6", sBool["No Flinch"]); }

{ uintptr_t r = getOffset("Pawn", "Methods", "GetFootstepAuditionRange"); if (r) patchOffset("libunity.so", r, armFalse, sBool["Silent Steps"]); }
{ uintptr_t r = getOffset("PlayerPawn", "Methods", "GetFootstepAuditionRange"); if (r) patchOffset("libunity.so", r, armFalse, sBool["Silent Steps"]); }

{ uintptr_t r = getOffset("AtmosphericScattering", "Methods", "SetFogDensity"); if (r) patchOffset("libunity.so", r, "C0 03 5F D6", sBool["Fog Remover"]); }

static int lastJumpOn16 = -1; static float lastJumpP16 = -1e30f;
{
    uintptr_t rJ = getOffset("Pawn", "Methods", "GetMaxJumpHeight");
    if (rJ) {
        int on = sBool["High Jump"] ? 1 : 0;
        float p = sFloat["Jump Power"]; if (p < 1.0f) p = 1.5f;
        float absH = 1.5f * p;
        if (on != lastJumpOn16 || (on && absH != lastJumpP16)) {
            if (on) {
                patchOffset("libunity.so", rJ, armLDR, true);
                KittyMemory::memWrite((void *) getAbsoluteAddress("libunity.so", rJ + 0x8), &absH, sizeof(absH));
            } else {
                patchOffset("libunity.so", rJ, armLDR, false);
            }
            lastJumpOn16 = on; lastJumpP16 = absH;
        }
    }
}

{ uintptr_t r = getOffset("WeaponAttachment", "Methods", "IsHideSelfInMiniMapWhenFiring"); if (r) patchOffset("libunity.so", r, armTrue, sBool["Cold-Blooded"]); }

{ uintptr_t rN = getOffset("Pawn", "Methods", "get_AccumulateFallingHeight"); if (!rN) rN = getOffset("Pawn", "Methods", "AccumulateFallingHeight"); if (rN) patchOffset("libunity.so", rN, armFalse, sBool["No Fall Damage"]); }

{ uintptr_t r = getOffset("SystemSetting", "Methods", "GetMaxFrameRateLevel"); if (r) patchOffset("libunity.so", r, "08 00 80 D2 C0 03 5F D6", sBool["Unlock Max FPS"]); }
{ uintptr_t r = getOffset("SystemSetting", "Methods", "IsFramerateCustomizeAvailable"); if (r) patchOffset("libunity.so", r, armTrue, sBool["Unlock Max FPS"]); }
{ uintptr_t r = getOffset("SystemSetting", "Methods", "get_EnableFramerateCustomize"); if (r) patchOffset("libunity.so", r, armTrue, sBool["Unlock Max FPS"]); }
{ uintptr_t r = getOffset("SystemSetting", "Methods", "CheckFrameRateBlacklist"); if (r) patchOffset("libunity.so", r, armFalse, sBool["Unlock Max FPS"]); }
{ uintptr_t r = getOffset("SystemSetting", "Methods", "GetUltraFrameRateLevel"); if (r) patchOffset("libunity.so", r, "08 00 80 D2 C0 03 5F D6", sBool["Unlock Max FPS"]); }

static int lastFrt16 = 0;
{
    uintptr_t r = getOffset("SystemSetting", "Methods", "GetFrameRateValue");
    if (r) {
        int frt = sInt["FRT"];
        if (frt != lastFrt16) {
            if (frt != 0) {
                patchOffset("libunity.so", r, "40 00 00 18 C0 03 5F D6", true);
                KittyMemory::memWrite((void *) getAbsoluteAddress("libunity.so", r + 0x8), &frt, sizeof(frt));
            } else {
                patchOffset("libunity.so", r, "40 00 00 18 C0 03 5F D6", false);
            }
            lastFrt16 = frt;
        }
    }
}

{ uintptr_t r = getOffset("CSAccountReportUserReq", "Methods", "Write"); if (r) patchOffset("libunity.so", r, "C0 03 5F D6", sBool["Anti Report"]); }
{ uintptr_t r = getOffset("GCloudVoiceEngine", "Methods", "ReportPlayer"); if (r) patchOffset("libunity.so", r, armFalse, sBool["Anti Report"]); }
{ uintptr_t r = getOffset("GVoiceSystem", "Methods", "DoReportPlayer"); if (r) patchOffset("libunity.so", r, armFalse, sBool["Anti Report"]); }
{ uintptr_t r = getOffset("GVoiceSystem", "Methods", "DoSetReportedPlayerInfo"); if (r) patchOffset("libunity.so", r, armFalse, sBool["Anti Report"]); }
{ uintptr_t r = getOffset("GVoiceSystem", "Methods", "ReportPlayer"); if (r) patchOffset("libunity.so", r, "C0 03 5F D6", sBool["Anti Report"]); }
{ uintptr_t r = getOffset("GVoiceSystem", "Methods", "ReportPlayerQuietly"); if (r) patchOffset("libunity.so", r, "C0 03 5F D6", sBool["Anti Report"]); }

    patchOffset("libunity.so", skinunlock, armTrue, sBool["SkinUnlock"]);
}

enum class SkinLoadState {
    IDLE,
    LOAD_WEAPONS,
    LOAD_CHARACTERS,
    LOAD_LOADOUT,
    LOAD_ASSETS,
    DONE
};

static SkinLoadState currentSkinState = SkinLoadState::IDLE;

void ProcessWeaponSkins() {
try {
SAFESIG_GUARD_OR_RETURN(_swg)
    std::vector<std::string> toProcess;
    {
        try {
            std::lock_guard<std::mutex> pLock(pendingMutex);
            if (pendingWeaponSkins.empty()) return;
            if (pendingWeaponSkins.size() > 64) pendingWeaponSkins.resize(64);
            toProcess = std::move(pendingWeaponSkins);
            pendingWeaponSkins.clear();
        } catch (...) { ; return; }
    }

    try {
        std::lock_guard<std::mutex> lock(xConfMutex);
        if (xConfMap.empty()) {
            try {
                std::lock_guard<std::mutex> pLock(pendingMutex);
                pendingWeaponSkins.insert(pendingWeaponSkins.end(), toProcess.begin(), toProcess.end());
            } catch (...) {}
            { static int rqN = 0; if (rqN < 3 || (rqN % 300) == 0) ; rqN++; }
            return;
        }
    } catch (...) { ; return; }

    std::vector<std::pair<std::string,wConf>> jobs;
    jobs.reserve(toProcess.size());
    try {
        std::lock_guard<std::mutex> lock(xConfMutex);
        auto normFn = [](const std::string& s) -> std::string {
            size_t a = 0, b = s.size();
            while (a < b) { unsigned char ch = (unsigned char)s[a]; if ((ch >= 'A' && ch <= 'Z') || (ch >= 'a' && ch <= 'z') || (ch >= '0' && ch <= '9')) break; a++; }
            while (b > a && (s[b-1]==' '||s[b-1]=='\t'||s[b-1]=='\r'||s[b-1]=='\n')) b--;

            if (b > a && s[b-1] == ']') { size_t lb = s.rfind('[', b-1); if (lb != std::string::npos && lb >= a) { b = lb; while (b > a && (s[b-1]==' '||s[b-1]=='\t')) b--; } }
            if (b > a) { size_t e = b; while (e > a && s[e-1]>='0' && s[e-1]<='9') e--; if (e < b && e > a && s[e-1]=='+' && e >= 2 && s[e-2]==' ') { b = e-2; while (b > a && (s[b-1]==' '||s[b-1]=='\t')) b--; } }
            if (a >= b) return std::string();
            return s.substr(a, b-a);
        };
        for (const auto& skinName : toProcess) {
            try {
                if (!SkinStrOK(skinName)) continue;
                auto it = xConfMap.find(skinName);
                if (it != xConfMap.end()) { jobs.emplace_back(it->first, it->second); continue; }
                std::string nt = normFn(skinName);
                if (nt.empty()) continue;
                std::string best;
                for (auto &kv : xConfMap) {
                    if (kv.first == skinName) { best = kv.first; break; }
                    if (normFn(kv.first) == nt) { if (best.empty() || kv.first.size() < best.size()) best = kv.first; }
                }
                if (best.empty()) { try { snprintf(gProbeSkin, sizeof(gProbeSkin), "%s", skinName.c_str()); } catch (...) {} gProbeRes = 0;  continue; }
                auto it2 = xConfMap.find(best);
                if (it2 != xConfMap.end()) jobs.emplace_back(it2->first, it2->second);
            } catch (...) {}
        }
    } catch (...) {}
    for (auto &job : jobs) {
    try {
        const std::string& skinName = job.first;
        wConf getitem = job.second;
        { snprintf(gProbeSkin, sizeof(gProbeSkin), "%s", skinName.c_str()); gProbeRes = -1; gProbeXb = getitem.base; gProbeXi = getitem.ID; gProbeFwB = 0; gProbeFwI = 0; gProbeFrB = 0; }

        if (!SkinStrOK(getitem.name)) {  continue; }
        if (!SkinIDOK(getitem.ID) && !SkinIDOK(getitem.base)) {  continue; }
        { gProbeRes = 1; gProbeXb = getitem.base; gProbeXi = getitem.ID;
          gProbeFwB = (int)fastWeaponConf.count(getitem.base);
          gProbeFwI = (int)fastWeaponConf.count(getitem.ID);
          gProbeFrB = (int)fastItemResource.count(getitem.base); }

        try {
            int fastItemKeys[] = {getitem.base, getitem.base + 200, getitem.base + 201, getitem.base + 202, getitem.base + 203, getitem.base + 204};
            for (auto fik : fastItemKeys) {
                try {
                    auto it = fastWeaponConf.find(fik);
                    if (it == fastWeaponConf.end()) continue;
                    if (!SkinFieldsOK(it->second, 0x40)) continue; SkinUnlockPages((const void*)(it->second), 0x40);
                    it->second->ColorID = getitem.ColorID;
                    it->second->DefWeaponSkinID = getitem.ID;
                    it->second->DefaultKillBrocast = getitem.DefaultKillBrocast;
                    it->second->LOCID_Desc = getitem.LOCID_Desc;
                    it->second->LOCID_Name = getitem.LOCID_Name;
                } catch (...) { ; continue; }
            }
        } catch (...) { ; }

        try {
            auto it = fastWeaponConf.find(getitem.ID);
            if (it != fastWeaponConf.end() && SkinFieldsOK(it->second, 0x40)
                && !WeaponCams.empty() && !WeaponCamoInstance.empty()) { SkinUnlockPages((const void*)(it->second), 0x40);
                for (const auto& c : WeaponCams) {
                    try {
                        if (!SkinStrOK(c.name)) continue;
                        auto sb = sBool.find(c.name);
                        if (sb == sBool.end() || !sb->second) continue;
                        it->second->DefWeaponSkinID = c.CamoID;
                    } catch (...) { continue; }
                }
            }
        } catch (...) { ; }

        try {
            
            int assetkey[] = {getitem.assetID, getitem.assetID2};
            for (int key : assetkey) {
                try {
                    if (!SkinIDOK(key)) continue;
                    auto it = fastWeaponAssetGroup.find(key);
                    if (it == fastWeaponAssetGroup.end()) continue;
                    auto f = it->second;
                    if (!SkinFieldsOK(f, 0x40)) continue; SkinUnlockPages((const void*)(f), 0x40);
                    if (getitem.name.find(ICON_MYTHIC) != std::string::npos && (f->Id == getitem.assetID || f->Id == getitem.assetID2)) {
                        if (getitem.fireIds != 0) f->FireEffectGroupID = getitem.fireIds;
                    }
                } catch (...) { continue; }
            }
        } catch (...) { ; }

        try {
            bool isMythic = (getitem.name.find(ICON_MYTHIC) != std::string::npos);
            auto it = fastWeaponExtra.find(getitem.ID);
            uint8_t sightID = 0;
            uint8_t armorID = 0;
            if (it != fastWeaponExtra.end() && isMythic && SkinFieldsOK(it->second, 0x40)) { SkinUnlockPages((const void*)(it->second), 0x40);
                auto f = it->second;
                if (selectedArmorLevel == 2)      armorID = (uint8_t)getitem.mythicArmor1;
                else if (selectedArmorLevel == 3) armorID = (uint8_t)getitem.mythicArmor2;
                else                              armorID = (f->DefaultMythicArmor == 0) ? 0 : f->DefaultMythicArmor;
                if (armorID == 0) armorID = (uint8_t)(getitem.mythicArmor1 ? getitem.mythicArmor1 : getitem.mythicArmor2);
                if (armorID != 0) f->DefaultMythicArmor = armorID;
                if (selectedSightLevel == 2)      sightID = (uint8_t)getitem.sightMythic1;
                else if (selectedSightLevel == 3) sightID = (uint8_t)getitem.sightMythic2;
                else                              sightID = (uint8_t)getitem.sightMythic3;
                if (sightID == 0) sightID = (uint8_t)(getitem.sightMythic1 ? getitem.sightMythic1 : (getitem.sightMythic2 ? getitem.sightMythic2 : getitem.sightMythic3));
                if (sightID != 0) f->DefaultMythicSig = sightID;
                f->DefaultDeadReplayEffectId = getitem.deadReplay;
            }
            
        } catch (...) { ; }

        try {
            auto it = fastItemResource.find(getitem.base);
            if (it != fastItemResource.end() && SkinFieldsOK(it->second, 0x40)) { SkinUnlockPages((const void*)(it->second), 0x40);
                auto f = it->second;
                f->UIMiniSpriteNameIndex = getitem.spr1;
                f->UISmallSpriteNameIndex = getitem.spr2;
                f->UISpriteNameIndex = getitem.spr3;
                f->UISquareSpriteNameIndex = getitem.spr4;
            }
        } catch (...) { ; }

        try {
            if (!getitem.weaponsParts.empty() && getitem.weaponsParts.size() <= 64) {
                auto copyParts = weaponPartAssetGroupConfig.get_copy();
                int partsHit = 0;
                if (copyParts.size() < 3000) {
                } else if (copyParts.size() > 30000) {
                } else {
                int checkedParts = 0;
                const int kMaxPartCheck = 15000;
                for (auto part : copyParts) {
                    if (++checkedParts > kMaxPartCheck) break;
                    try {
                        if (!part || !Tools::IsPtrValid((void*)part)) continue;
                        uintptr_t weaponPartAddr = (uintptr_t)part + 0x10;
                        if (!Tools::IsPtrValid((void*)weaponPartAddr)) continue;
                        WeaponPartAsset* weaponpartAsset = (WeaponPartAsset*)weaponPartAddr;
                        if (!SkinFieldsOK(weaponpartAsset, sizeof(WeaponPartAsset))) continue;
                        if (weaponpartAsset->EWeaponName != 0 && weaponpartAsset->EWeaponName != getitem.eWeaponName) continue;
                        for (auto wpart : getitem.weaponsParts) {
                            try {
                                if (!SkinFieldsOK(wpart, sizeof(WeaponPartAsset))) continue;

                                // Per-weapon only. Two cases:
                                //  - EWeaponName != 0: the record already belongs to this weapon's own
                                //    archetype, so writing it is always safe (engine already scopes it).
                                //  - EWeaponName == 0: a SHARED record (muzzle/laser/etc.) read by every
                                //    weapon with this attachment. Writing it unconditionally is exactly
                                //    what made the look bleed onto other weapons, so it only gets written
                                //    while this weapon is the one on screen, and gets restored the moment
                                //    a different weapon's screen is opened (see ReconcileGenericWeaponParts).
                                int _dw = weaponpartAsset->WeaponItemID;
                                bool _boundHere = (_dw == getitem.base || _dw == getitem.ID ||
                                     _dw == getitem.itemIDskin2 || _dw == getitem.itemIDskin3);
                                bool _otherWeapon = (_dw != -1 && _dw != 0 && !_boundHere);
                                if (_otherWeapon) continue;
                                bool partIdMatch = (weaponpartAsset->PartItemID == wpart->PartItemID);
                                if (weaponpartAsset->EWeaponName == 0) {
                                    if (!partIdMatch || weaponpartAsset->SraLineEffectAssetID != wpart->SraLineEffectAssetID) continue;
                                    int ownWid = getitem.base ? getitem.base : getitem.ID;
                                    if (ApplyGenericPartForWeapon(weaponpartAsset, wpart, ownWid)) partsHit++;
                                    continue;
                                }
                                if (weaponpartAsset->EWeaponName != getitem.eWeaponName || !partIdMatch) continue;
                                SkinUnlockPages((const void*)(weaponpartAsset), sizeof(WeaponPartAsset));
                                CopyWeaponPartAssetExcept(weaponpartAsset, wpart);
                                partsHit++;
                            } catch (...) { continue; }
                        }
                    } catch (...) { continue; }
                }
                }
            }
        } catch (...) { ; }

        try { sBool[getitem.name] = false; } catch (...) {}
        try { xBool[getitem.name] = true; } catch (...) {}
        gProbeRes = 2;
        try { sBool["Skin Activator"] = false; } catch (...) {}
    } catch (...) { ; continue; }
    }
} catch (...) { ; } }

void ProcessCharacterSkins() {
try {
SAFESIG_GUARD_OR_RETURN(_swg)
    std::vector<std::string> toProcess;
    {
        try {
            std::lock_guard<std::mutex> pLock(pendingMutex);
            if (pendingCharacterSkins.empty()) return;
            if (pendingCharacterSkins.size() > 64) pendingCharacterSkins.resize(64);
            toProcess = std::move(pendingCharacterSkins);
            pendingCharacterSkins.clear();
        } catch (...) { ; return; }
    }

    {
        try {
            std::lock_guard<std::mutex> lock(ccConfMutex);
            if (ccConfMap.empty() || !loadCharacter) {
                try {
                    std::lock_guard<std::mutex> pLock(pendingMutex);
                    pendingCharacterSkins.insert(pendingCharacterSkins.end(), toProcess.begin(), toProcess.end());
                } catch (...) {}
                return;
            }
        } catch (...) { ; return; }
    }

    int safeCasset = SkinIDOK(CassetID) ? CassetID : 0;
    int safeCgood = SkinIDOK(CgoodID) ? CgoodID : 0;

    {
        bool needTarget = false;
        try {
            bool cmHit = (safeCasset != 0 && fastCharacterModel.find(safeCasset) != fastCharacterModel.end());
            bool rcHit = (safeCgood != 0 && fastRoleConf.find(safeCgood) != fastRoleConf.end());
            needTarget = !(cmHit && rcHit);
        } catch (...) { needTarget = true; }
        if (needTarget) {
            try {
                uint32_t autoId = 0;
                if (ReadSelectedSoldierId(autoId) && autoId != 0) {
                    int autoAsset = 0;
                    try {
                        std::lock_guard<std::mutex> atl(roleTraitMutex);
                        auto ati = roleTraitMap.find((int)autoId);
                        if (ati != roleTraitMap.end() && ati->second.traitor1P != 0) autoAsset = ati->second.traitor1P;
                    } catch (...) {}
                    if (autoAsset != 0) {
                        safeCasset = autoAsset; safeCgood = (int)autoId;
                    }
                }
            } catch (...) {}
        }
    }
    for (const auto& charName : toProcess) {
    try {
        if (!SkinStrOK(charName)) continue;
        cConf getcharCopy;
        {
            try {
                std::lock_guard<std::mutex> lock(ccConfMutex);
                auto itConf = ccConfMap.find(charName);
                if (itConf == ccConfMap.end()) { ; continue; }
                getcharCopy = itConf->second;
            } catch (...) { ; continue; }
        }
        const auto& getchar = getcharCopy;
        if (!SkinStrOK(getchar.name)) continue;
        if (getchar.Traitor1P == 0 && getchar.ID == 0) { ; continue; }

        auto itCM = (safeCasset != 0) ? fastCharacterModel.find(safeCasset) : fastCharacterModel.end();
        bool cmIsFallback = false;
        try {
            if (itCM == fastCharacterModel.end()) { itCM = fastCharacterModel.find(getchar.Traitor1P); cmIsFallback = (itCM != fastCharacterModel.end()); }
        } catch (...) { ; }
        try {
            if (itCM != fastCharacterModel.end() && SkinFieldsOK(itCM->second, 0x44)) { SkinUnlockPages((const void*)(itCM->second), 0x44);
                auto* f = itCM->second;
                if (getchar.BRBagModel != 0) f->BRBagModel = getchar.BRBagModel;
                if (getchar.BRHeadModel != 0) f->BRHeadModel = getchar.BRHeadModel;
                if (getchar.BRLobby != 0) f->BRLobby = getchar.BRLobby;
                if (getchar.BRModel != 0) f->BRModel = getchar.BRModel;
                if (getchar.BindEffect1P != 0 || (getchar.ColorID == 5 && getchar.WatchID != 0)) f->BindEffect1P = (getchar.ColorID == 5) ? getchar.WatchID : getchar.BindEffect1P;
                if (getchar.ChangeClipEffect1P != 0) f->ChangeClipEffect1P = getchar.ChangeClipEffect1P;
                if (getchar.DefaultModelID != 0) f->DefaultModelID = getchar.DefaultModelID;
                if (getchar.Guarder1P != 0) f->Guarder1P = getchar.Guarder1P;
                if (getchar.Guarder3P != 0) f->Guarder3P = getchar.Guarder3P;
                if (getchar.GuarderBagModel != 0) f->GuarderBagModel = getchar.GuarderBagModel;
                if (getchar.GuarderHeadModel != 0) f->GuarderHeadModel = getchar.GuarderHeadModel;
                if (getchar.GuarderLobby != 0) f->GuarderLobby = getchar.GuarderLobby;
            }
        } catch (...) { ; }

        auto itRes = (safeCgood != 0) ? fastItemResource.find(safeCgood) : fastItemResource.end();
        bool resIsFallback = false;
        try {
            if (itRes == fastItemResource.end()) { itRes = fastItemResource.find((int)getchar.ID); resIsFallback = (itRes != fastItemResource.end()); }
        } catch (...) { ; }
        try {
            if (itRes != fastItemResource.end() && SkinFieldsOK(itRes->second, 0x40)) { SkinUnlockPages((const void*)(itRes->second), 0x40);
                auto* f = itRes->second;
                if (getchar.UIMiniSpriteNameIndex != 0) f->UIMiniSpriteNameIndex = getchar.UIMiniSpriteNameIndex;
                if (getchar.UISmallSpriteNameIndex != 0) f->UISmallSpriteNameIndex = getchar.UISmallSpriteNameIndex;
                if (getchar.UISpriteNameIndex != 0) f->UISpriteNameIndex = getchar.UISpriteNameIndex;
                if (getchar.UISquareSpriteNameIndex != 0) f->UISquareSpriteNameIndex = getchar.UISquareSpriteNameIndex;
                if (getchar.FxAssetID != 0) f->FxAssetID = getchar.FxAssetID;
                if (getchar.InventoryModelID != 0) f->InventoryModelID = getchar.InventoryModelID;
                if (getchar.ModelAssetIDRaw != 0) f->ModelAssetIDRaw = getchar.ModelAssetIDRaw;
            }
        } catch (...) { ; }

        auto itRC = (safeCgood != 0) ? fastRoleConf.find(safeCgood) : fastRoleConf.end();
        bool rcIsFallback = false;
        try {
            if (itRC == fastRoleConf.end()) { itRC = fastRoleConf.find((int)getchar.ID); rcIsFallback = (itRC != fastRoleConf.end()); }
        } catch (...) { ; }
        try {
            if (itRC != fastRoleConf.end() && SkinFieldsOK(itRC->second, 0x40)) { SkinUnlockPages((const void*)(itRC->second), 0x40);
                auto* f = itRC->second;
                f->roleLeftArmID       = getchar.roleLeftArmID;
                f->roleFinalSuitID     = getchar.roleFinalSuitID;
                f->roleBasicHologramID = getchar.roleBasicHologramID;
                f->ColorID             = getchar.ColorID;
                f->ColorSubID          = getchar.ColorSubID;
                f->ShowRare            = getchar.ShowRare;
                f->RoleLvGroupID       = getchar.RoleLvGroupID;
                if (getchar.RolePackID > 0) f->RolePackID = getchar.RolePackID;
            }
        } catch (...) { ; }
        if (getchar.rolePackID2 > 0) {
            int targetPackIdx = getchar.rolePackID2 - 1;
            if (targetPackIdx >= 0) {
                try {
                    auto itp = fastRolePack.find(targetPackIdx);
                    if (itp != fastRolePack.end() && SkinFieldsOK(itp->second, 0x70)) { SkinUnlockPages((const void*)(itp->second), 0x70); itp->second->LoadingFrame = getchar.LoadingFrame; }
                } catch (...) { ; }
            }
        }

        const char* cmHit = (itCM != fastCharacterModel.end() ? "hit" : "MISS");
        const char* cmMode = (itCM != fastCharacterModel.end() ? (cmIsFallback ? "(fb)" : "(tgt)") : "");
        const char* resHit = (itRes != fastItemResource.end() ? "hit" : "MISS");
        const char* resMode = (itRes != fastItemResource.end() ? (resIsFallback ? "(fb)" : "(tgt)") : "");
        const char* rcHit = (itRC != fastRoleConf.end() ? "hit" : "MISS");
        const char* rcMode = (itRC != fastRoleConf.end() ? (rcIsFallback ? "(fb)" : "(tgt)") : "");
        try { sBool["Skin Activator"] = false; } catch (...) {}
    } catch (...) { ; continue; }
    }
} catch (...) { ; } }

void ProcessVehicleSkins() {
try {
SAFESIG_GUARD_OR_RETURN(_swg)
    std::vector<void*> copyVehicleInstance;
    try { copyVehicleInstance = VehicleSkinConfInstance.get_copy(); } catch (...) { ; return; }
    if (copyVehicleInstance.empty()) return;
    if (copyVehicleInstance.size() > 512) { ; return; }

    for (auto veh : copyVehicleInstance) {
    try {
        if (!veh || !Tools::IsPtrValid((void*)veh)) continue;
        uintptr_t fieldsAddr = (uintptr_t)veh + 0x10;
        if (!Tools::IsPtrValid((void*)fieldsAddr)) continue;
        VehicleSkinConfFields* fields = (VehicleSkinConfFields*)fieldsAddr;
        if (!SkinFieldsOK(fields, 0x40)) continue; SkinUnlockPages((const void*)(fields), 0x40);
        if (!SkinIDOK(fields->VehicleId)) continue;
        if ((fields->ColorID == 5 || fields->ColorID == 4) && fields->NewVehicleResId == 122200002) {
            fields->ShowInBag = true;
            try { savedVehicleSkins[fields->VehicleId] = *fields; } catch (...) {}
        }
    } catch (...) { continue; }
    }

    for (auto veh : copyVehicleInstance) {
    try {
        if (!veh || !Tools::IsPtrValid((void*)veh)) continue;
        uintptr_t fieldsAddr = (uintptr_t)veh + 0x10;
        if (!Tools::IsPtrValid((void*)fieldsAddr)) continue;
        VehicleSkinConfFields* fields = (VehicleSkinConfFields*)fieldsAddr;
        if (!SkinFieldsOK(fields, 0x40)) continue; SkinUnlockPages((const void*)(fields), 0x40);
        if (fields->ColorID < 3) {
            try {
                auto it = savedVehicleSkins.find(fields->VehicleId);
                if (it != savedVehicleSkins.end()) {
                    CopyVehicleSkins(fields, &it->second);
                }
            } catch (...) {}
        }
    } catch (...) { continue; }
    }
} catch (...) { ; }
}

void brequipmentThread() {
try {
SAFESIG_GUARD_OR_RETURN(_swg)
    if (brequipment.empty()) return;
    if (brequipment.size() > 512) { ; return; }
    for (const auto& bre : brequipment) {
    try {
        if (!SkinStrOK(bre.name)) continue;
        bool want = false;
        try { auto sb = sBool.find(bre.name); want = (sb != sBool.end() && sb->second); } catch (...) { continue; }
        if (want) {
            for (uint8_t targetColor = 1; targetColor <= 3; ++targetColor) {
                try {
                auto it = brequipmentEdit.find(targetColor);
                if (it != brequipmentEdit.end()) {
                    if (it->second.size() > 1024) continue;
                    for (auto f : it->second) {
                    try {
                        if (!SkinFieldsOK(f, 0x40)) continue; SkinUnlockPages((const void*)(f), 0x40);
                        if (bre.EquipmentType == f->EquipmentType) {
                            f->EquipmentType     = bre.EquipmentType;
                            f->IsJetpackWingsuit = bre.IsJetpackWingsuit;
                            f->SkinType          = bre.SkinType;
                            f->AssetID3P         = bre.AssetID3P;
                            f->BelongtoID        = bre.BelongtoID;
                            f->CamoID            = bre.CamoID;
                            f->TailAssetID       = bre.TailAssetID;
                            f->UIModelID         = bre.UIModelID;
                        }
                    } catch (...) { continue; }
                    }
                }
                } catch (...) { continue; }
            }
            try { sBool[bre.name] = false; } catch (...) {}
        }
    } catch (...) { ; continue; }
    }

    try {
    if (!BrDEAD.empty() && BrDEAD.size() <= 512) {
    for (const auto& brd : BrDEAD) {
    try {
        if (!SkinStrOK(brd.name)) continue;
        bool want = false;
        try { auto sb = sBool.find(brd.name); want = (sb != sBool.end() && sb->second); } catch (...) { continue; }
        if (want) {
            try {
                auto it = BRDeadBox.find(180300004);
                if (it != BRDeadBox.end() && SkinFieldsOK(it->second, 0x40)) { SkinUnlockPages((const void*)(it->second), 0x40);
                    auto f = it->second;
                    f->ColorID = brd.ColorID;
                    f->DeadBoxEffectAsset = brd.DeadBoxEffectAsset;
                    f->Flag = brd.Flag;
                    f->FlagAsset = brd.FlagAsset;
                    f->ModelAsset3P = brd.ModelAsset3P;
                    f->ModelAssetUI = brd.ModelAssetUI;
                }
            } catch (...) {}
            try { sBool[brd.name] = false; } catch (...) {}
        }
    } catch (...) { continue; }
    }
    }
    } catch (...) { ; }
} catch (...) { ; }
}

void dropPlaneThread() {
try {
SAFESIG_GUARD_OR_RETURN(_swg)
    if (dropplane.empty()) return;
    if (dropplane.size() > 512) return;
    for (const auto& brd : dropplane) {
    try {
        if (!SkinStrOK(brd.name)) continue;
        bool want = false;
        try { auto sb = sBool.find(brd.name); want = (sb != sBool.end() && sb->second); } catch (...) { continue; }
        if (want) {
            try {
                auto it = BRDropPlane.find(0);
                if (it != BRDropPlane.end() && it->second.size() <= 1024) {
                    for (auto f : it->second) {
                    try {
                        if (!SkinFieldsOK(f, 0x40)) continue; SkinUnlockPages((const void*)(f), 0x40);
                        f->ColorID = brd.ColorID;
                        f->ModelAsset1P = brd.ModelAsset1P;
                        f->ModelAsset3P = brd.ModelAsset3P;
                        f->ModelAssetCutScene = brd.ModelAssetCutScene;
                        f->ModelAssetUI = brd.ModelAssetUI;
                        f->Priority = brd.Priority;
                    } catch (...) { continue; }
                    }
                }
            } catch (...) {}
            try { sBool[brd.name] = false; } catch (...) {}
        }
    } catch (...) { continue; }
    }
} catch (...) { ; }
}

void xSkin() {
    static std::atomic_flag busy = ATOMIC_FLAG_INIT;
    if (busy.test_and_set(std::memory_order_acquire)) return;
    struct XSkinRel { std::atomic_flag* f; ~XSkinRel() { f->clear(std::memory_order_release); } } _rel{&busy};

    auto NormSkinKey = [](const std::string& s) -> std::string {
        size_t a = 0, b = s.size();
        while (a < b) {
            unsigned char ch = (unsigned char)s[a];
            if ((ch >= 'A' && ch <= 'Z') || (ch >= 'a' && ch <= 'z') || (ch >= '0' && ch <= '9')) break;
            a++;
        }
        while (b > a && (s[b - 1] == ' ' || s[b - 1] == '\t' || s[b - 1] == '\r' || s[b - 1] == '\n')) b--;

        if (b > a && s[b - 1] == ']') {
            size_t lb = s.rfind('[', b - 1);
            if (lb != std::string::npos && lb >= a) {
                b = lb;
                while (b > a && (s[b - 1] == ' ' || s[b - 1] == '\t')) b--;
            }
        }
        if (b > a) {
            size_t e = b;
            while (e > a && s[e - 1] >= '0' && s[e - 1] <= '9') e--;
            if (e < b && e > a && s[e - 1] == '+' && e >= 2 && s[e - 2] == ' ') {
                b = e - 2;
                while (b > a && (s[b - 1] == ' ' || s[b - 1] == '\t')) b--;
            }
        }
        if (a >= b) return std::string();
        return s.substr(a, b - a);
    };
    try {
        std::vector<std::string> wq, cq;
        std::string plainToClear;
        try {
            std::lock_guard<std::mutex> lk(xConfMutex);
            for (auto &kv : xConfMap) {
                try { auto it = sBool.find(kv.first); if (it != sBool.end() && it->second) wq.push_back(kv.first); } catch (...) {}
            }
        } catch (...) {}
        try {
            std::lock_guard<std::mutex> lk(ccConfMutex);
            for (auto &kv : ccConfMap) {
                try { auto it = sBool.find(kv.first); if (it != sBool.end() && it->second) cq.push_back(kv.first); } catch (...) {}
            }
        } catch (...) {}

        try {
            std::string tapped;
            try { tapped = pendingSkinName; } catch (...) {}
            bool want = false;
            try { auto it = sBool.find(tapped); want = (!tapped.empty() && it != sBool.end() && it->second); } catch (...) {}
            if (want) {
                bool handled = false;
                try { for (auto &n : wq) { if (n == tapped) { handled = true; break; } } } catch (...) {}
                if (!handled) {
                    std::string nt = NormSkinKey(tapped);
                    if (!nt.empty()) {
                        try {
                            std::lock_guard<std::mutex> lk(xConfMutex);
                            std::string best;
                            for (auto &kv : xConfMap) {
                                if (kv.first == tapped) { best = kv.first; break; }
                                if (NormSkinKey(kv.first) == nt) {
                                    if (best.empty() || kv.first.size() < best.size()) best = kv.first;
                                }
                            }
                            if (!best.empty()) {
                                wq.push_back(best);
                                if (best != tapped) plainToClear = tapped;
                            }
                        } catch (...) {}
                    }
                }
            }
        } catch (...) {}
        if (!wq.empty() || !cq.empty()) {
            try {
                std::lock_guard<std::mutex> pl(pendingMutex);
                for (auto &n : wq) { pendingWeaponSkins.push_back(n); try { sBool[n] = false; } catch (...) {} }
                for (auto &n : cq) { pendingCharacterSkins.push_back(n); try { sBool[n] = false; } catch (...) {} }
                if (!plainToClear.empty()) { try { sBool[plainToClear] = false; } catch (...) {} }
            } catch (...) {}
            try { sBool["Skin Activator"] = true; } catch (...) {}
        }
    } catch (...) {}

    {
        static int xsN = 0;
        if (xsN < 3 || (xsN % 120) == 0) {
            int act = -1; size_t wq = 0, cq = 0;
            try { auto it = sBool.find("Skin Activator"); if (it != sBool.end()) act = it->second ? 1 : 0; } catch (...) {}
            try { std::lock_guard<std::mutex> pLock(pendingMutex); wq = pendingWeaponSkins.size(); cq = pendingCharacterSkins.size(); } catch (...) {}
        }
        xsN++;
    }
    if (SkinScanReady()) {

    auto itAct = sBool.find("Skin Activator");
    if (itAct != sBool.end() && itAct->second) {

           try { ProcessWeaponSkins(); } catch (...) { ; }
           { static int wdN = 0; if (wdN < 5 || (wdN % 60) == 0) ; wdN++; }

           try { ProcessCharacterSkins(); } catch (...) { ; }
           { static int cdN = 0; if (cdN < 5 || (cdN % 60) == 0) ; cdN++; }

        try {
            bool stillPending = false;
            try {
                std::lock_guard<std::mutex> pLock(pendingMutex);
                stillPending = !pendingWeaponSkins.empty() || !pendingCharacterSkins.empty();
            } catch (...) {}
            if (stillPending) { try { sBool["Skin Activator"] = true; } catch (...) {} }
        } catch (...) {}

        try { brequipmentThread(); } catch (...) { ; }

        try { dropPlaneThread(); } catch (...) { ; }

        try {
            auto lv = sBool.find("legsnowb");
            if (lv != sBool.end() && lv->second) {
               try { ProcessVehicleSkins(); } catch (...) { ; }
               sBool["legsnowb"] = false;
            }
        } catch (...) {}
    }

    }
}

void UpdateCharacterAssetMap() {

    { auto scIt = sBool.find("Char ID Scan"); if (scIt != sBool.end() && !scIt->second) return; }
    auto copyAssetBtn = AssetDownloadBtnTemplate.get_copy();
    static int assetDbgN = 0;
    bool assetDbg = (assetDbgN < 5 || (assetDbgN % 40) == 0);
    if (assetDbg) ;
    assetDbgN++;
    if (copyAssetBtn.empty()) return;

    auto assetID_offset = gOff.find("k_assetID");
    auto goodID_offset  = gOff.find("kgoodID");

    if (assetID_offset == gOff.end() || goodID_offset == gOff.end()) {
        if (assetDbg) ;
        return;
    }

    std::unordered_map<int, GetCharacterID> tempCterMap;
    int nBadIds = 0, nZeroAss = 0, nDerived = 0, nUnverified = 0, nHooked = 0;
    char sampBuf[512]; sampBuf[0] = 0; size_t sampOff = 0; int nSamp = 0;

    static uintptr_t sAdoptA = 0, sAdoptG = 0;
    static long long sAdoptPair = 0;
    uintptr_t effAOff = (sAdoptA != 0 ? sAdoptA : (uintptr_t)assetID_offset->second);
    uintptr_t effGOff = (sAdoptG != 0 ? sAdoptG : (uintptr_t)goodID_offset->second);
    std::unordered_map<uintptr_t, unsigned long long> tickCopy;
    { std::lock_guard<std::mutex> tlock(btnTickMutex); tickCopy = btnTick; }
    uintptr_t assetIDSOffset = GetValidFields("AssetDownloadBtnTemplate", "_assetIDS");
    if (assetDbg) ;

    for (const auto& adbt : copyAssetBtn) {
        if (!adbt) continue;

        uintptr_t btn = SANITIZE_PTR(adbt);
        if (btn < 0x10000ULL || btn > 0x7FFFFFFFFFFFULL) continue;
        int btnHooked = (tickCopy.find(btn) != tickCopy.end()) ? 1 : 0;
        nHooked += btnHooked;

        uintptr_t assetAddr = btn + effAOff;
        uintptr_t goodAddr  = btn + effGOff;

        int assetID = 0, goodID = 0;
        if (!UltraSafeRead(assetAddr, assetID) || !UltraSafeRead(goodAddr, goodID)) continue;

        if (assetID == 0 || goodID == 0) {
            nBadIds++;
            if (assetDbg && nSamp < 4) {
                int w = snprintf(sampBuf + sampOff, sizeof(sampBuf) - sampOff,
                    "%sa=%d g=%d ass=0 len=-1 h=%d", (nSamp ? " " : ""), assetID, goodID, btnHooked);
                if (w > 0) sampOff += (size_t)w;
                nSamp++;
            }
            continue;
        }

        int ass1 = 0, ass2 = 0;
        int arrLen = -1;

        if (assetIDSOffset != 0) {
            uintptr_t listAsset = 0;
            if (UltraSafeRead(btn + assetIDSOffset, listAsset) && listAsset) {
                uintptr_t itemsArray = 0;
                if (UltraSafeRead(SANITIZE_PTR(listAsset) + 0x10, itemsArray) && itemsArray) {
                    int len = 0;
                    if (UltraSafeRead(SANITIZE_PTR(itemsArray) + 0x18, len)) arrLen = len;
                    if (arrLen >= 1) UltraSafeRead(SANITIZE_PTR(itemsArray) + 0x20, ass1);
                    if (arrLen >= 2) UltraSafeRead(SANITIZE_PTR(itemsArray) + 0x24, ass2);
                }
            }
        }

        GetCharacterID getC;
        getC.assetID = assetID;
        getC.goodID  = goodID;
        getC.ass1    = ass1;
        getC.ass2    = ass2;

        if (ass1 == 0) {

            try {
                std::lock_guard<std::mutex> tlock(roleTraitMutex);
                auto rtIt = roleTraitMap.find(goodID);
                if (rtIt != roleTraitMap.end() && rtIt->second.traitor1P != 0) {
                    ass1 = rtIt->second.traitor1P;
                    ass2 = rtIt->second.traitor3P;
                    nDerived++;
                }
            } catch (...) {}

            if (ass1 == 0) {
                try {
                    auto cmIt = fastCharacterModel.find(assetID);
                    if (cmIt != fastCharacterModel.end() && cmIt->second) { ass1 = assetID; ass2 = 0; nDerived++; }
                } catch (...) {}
            }
        }
        if (assetDbg && nSamp < 4) {
            int w = snprintf(sampBuf + sampOff, sizeof(sampBuf) - sampOff,
                "%sa=%d g=%d ass=%d len=%d h=%d", (nSamp ? " " : ""), assetID, goodID, ass1, arrLen, btnHooked);
            if (w > 0) sampOff += (size_t)w;
            nSamp++;
        }
        if (ass1 == 0) { nZeroAss++; continue; }

        getC.ass1 = ass1;
        getC.ass2 = ass2;
        { auto st = tickCopy.find(btn); getC.seq = (st != tickCopy.end() ? st->second : 0); }
        tempCterMap[ass1] = getC;
    }

    if (assetDbg && sAdoptA == 0) {
        try {
            std::unordered_map<long long, int> pairVotes;
            for (const auto& adbt : copyAssetBtn) {
                if (!adbt) continue;
                uintptr_t b = SANITIZE_PTR(adbt);
                if (b < 0x10000ULL || b > 0x7FFFFFFFFFFFULL) continue;
                int vals[56]; bool vok[56] = { false };
                for (int s = 0; s < 56; s++) {
                    int v = 0;
                    if (UltraSafeRead(b + 0x10 + (uintptr_t)s * 4, v)) { vals[s] = v; vok[s] = true; }
                }
                int aS[56], gS[56]; int aN = 0, gN = 0;
                for (int s = 0; s < 56; s++) {
                    if (!vok[s] || vals[s] == 0) continue;
                    bool inCM = false;
                    try { inCM = (fastCharacterModel.find(vals[s]) != fastCharacterModel.end()); } catch (...) {}
                    if (inCM) { if (aN < 56) aS[aN++] = s; }
                }
                try {
                    std::lock_guard<std::mutex> tl(roleTraitMutex);
                    for (int s = 0; s < 56; s++) {
                        if (!vok[s] || vals[s] == 0) continue;
                        if (roleTraitMap.find(vals[s]) != roleTraitMap.end()) { if (gN < 56) gS[gN++] = s; }
                    }
                } catch (...) {}
                if (aN == 0 || gN == 0 || aN > 8 || gN > 8) continue;
                for (int ai = 0; ai < aN; ai++)
                    for (int gi = 0; gi < gN; gi++)
                        pairVotes[((long long)(unsigned)aS[ai] << 32) | (unsigned)gS[gi]]++;
            }

            long long bestPair = 0; int bestVotes = 0;
            {
                std::vector<std::pair<long long, int>> cands;
                cands.reserve(pairVotes.size());
                for (const auto& [pr, vt] : pairVotes) { if (vt >= 3) cands.push_back({ pr, vt }); }
                std::sort(cands.begin(), cands.end(), [](const auto& x, const auto& y) {
                    return (x.second != y.second) ? (x.second > y.second) : (x.first < y.first);
                });
                if (!cands.empty()) { bestPair = cands[0].first; bestVotes = cands[0].second; }
            }
            static long long sWinPair = 0; static int sWinRuns = 0;
            if (bestPair != 0) {
                if (bestPair == sWinPair) sWinRuns++; else { sWinPair = bestPair; sWinRuns = 1; }
                int bestA = (int)(((unsigned long long)bestPair) >> 32), bestG = (int)((unsigned long long)bestPair & 0xFFFFFFFFULL);
                if (sWinRuns >= 2) {
                    sAdoptA = 0x10 + (uintptr_t)bestA * 4;
                    sAdoptG = 0x10 + (uintptr_t)bestG * 4;
                    sAdoptPair = bestPair;
                }
            } else {
                sWinRuns = 0;
            }
        } catch (...) { ; }
    }

    if (assetDbg) ;
    if (!tempCterMap.empty()) {
        std::lock_guard<std::mutex> lock(getCterIDMutex);
        getCterID = std::move(tempCterMap);
        if (assetDbg) ;
    }
}

int lastWeaponIDFound = 0;
size_t lastCharMapSize = 0;

void getDefID() {

    if (!LoadoutWeaponsweaponid.empty()) {

        auto snapW = LoadoutWeaponsweaponid.get_copy();
        int newWid = 0;
        { auto oitW = gOff.find("kbaseWeaponID");
          if (oitW != gOff.end()) {
            for (auto it = snapW.rbegin(); it != snapW.rend(); ++it) {
                void* lwc = *it;
                if (!Tools::IsPtrValid((void*)lwc)) continue;
                auto wps = *(int*)((uintptr_t)lwc + oitW->second);
                if (wps > 10000000 && wps < 99999999) { newWid = wps; break; }
            } } }
        if (newWid != 0 && m_WeaponID.load() != newWid) {
            m_WeaponID.store(newWid);
            try { isWeaponChanged.store(true); } catch (...) {}
        }
    }
    {
        static int ldN = 0;
        if (ldN < 5 || (ldN % 60) == 0) {
            uintptr_t off = 0;
            size_t vecN = 0;
            auto oit = gOff.find("kbaseWeaponID");
            if (oit != gOff.end()) off = oit->second;
            std::string vals = "";
            try {
                auto vc = LoadoutWeaponsweaponid.get_copy();
                vecN = vc.size();
                int shown = 0;
                for (auto it = vc.rbegin(); it != vc.rend() && shown < 4; ++it, ++shown) {
                    void* lwc = *it;
                    int wv = -1;
                    if (lwc && Tools::IsPtrValid((void*)lwc) && off != 0) wv = *(int*)((uintptr_t)lwc + off);
                    vals += std::to_string(wv); vals += ",";
                }
            } catch (...) {}
        }
        ldN++;
    }

    if (SkinScanReady()) {

        auto match = GamePlay::get_MatchGame();
        if (Tools::IsPtrValid((void *)match)) {
            uintptr_t local = (uintptr_t)GamePlay::get_LocalPawn();
            if (Tools::IsPtrValid((void *)local)) {

                auto weapon1 = (uintptr_t (*)(uintptr_t, void*))(get_CurrentWeapon);
                if (weapon1 && Tools::IsPtrValid((void*)weapon1)) {
                    uintptr_t weaponfinal = 0;

                    try {
                        weaponfinal = weapon1(local, nullptr);
                    } catch (...) {
                        weaponfinal = 0;
                    }

                    if (Tools::IsPtrValid((void*)weaponfinal)) {
                        auto GetWeaponId2 = (int (*)(uintptr_t, void*))(GetWeaponId);
                        if (GetWeaponId2 && Tools::IsPtrValid((void*)GetWeaponId2)) {
                            int weaponid = 0;

                            try {
                                weaponid = GetWeaponId2(weaponfinal, nullptr);
                            } catch (...) {
                                weaponid = 0;
                            }

                            if (weaponid != 0 && m_WeaponID.load() != weaponid) {
                                isWeaponChanged.store(true);
                                m_WeaponID.store(weaponid);
                            }
                        }
                    }
                }
            }
        }

    }

    try { UpdateCharacterAssetMap(); } catch (...) {}
}

inline void *memFunc(void *) {
    while (codeAccess.load()) { memFunc(); xSkin(); SafeSleep(seconds(1)); }
    return nullptr;
}
inline void *xSkin(void *) {
    while (codeAccess.load()) { xSkin(); SafeSleep(seconds(1)); }
    return nullptr;
}
