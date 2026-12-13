#pragma clang diagnostic push
#pragma ide diagnostic ignored "OCDFAInspection"
#pragma once

#include <malloc.h>
#include <errno.h>
#include <stdarg.h>

#include <vector>
#include <mutex>
#include <algorithm>
#include <cctype>



std::unordered_map<uintptr_t, bool> g_PawnVisibilityCache;
std::mutex g_CacheMutex;

// ==================== SKELETON ARTICULATION (Biped discovery, ported from shadow) ===
// Real arm/leg bones via Pawn.GetBipTransform + child-walk + name classify.
// Discovered once per pawn per match; falls back to proportional estimates.
// BipedNaming::GetBoneType/Side CRASH when called direct — classify by name,
// never call it.
struct SkelJoints {
    Transform *spineB = nullptr;
    Transform *uaL = nullptr, *faL = nullptr, *haL = nullptr;
    Transform *uaR = nullptr, *faR = nullptr, *haR = nullptr;
    Transform *thL = nullptr, *caL = nullptr, *ftL = nullptr;
    Transform *thR = nullptr, *caR = nullptr, *ftR = nullptr;
    bool ok = false;
};
static std::unordered_map<uintptr_t, SkelJoints> g_SkelCache;
static std::unordered_map<uintptr_t, int> g_SkelRetry;
static std::mutex g_SkelMutex;
static int g_SkelFrame = 0;
static inline bool SkelPos(Transform *t, const Vector3 &feet, Vector3 &p) {
    if (!Tools::IsPtrValid(t)) return false;
    p = t->get_position();
    if (Vector3::Distance(p, feet) > 4.0f) return false;
    if (p.y < feet.y - 0.5f || p.y > feet.y + 2.5f) return false;
    return true;
}
static void SkelWalk(Transform *t, int depth, std::vector<Transform*> &out) {
    if (!Tools::IsPtrValid(t) || depth > 8 || (int)out.size() >= 220) return;
    out.push_back(t);
    int n = t->get_childCount();
    if (n <= 0 || n > 64) return;
    for (int i = 0; i < n; i++) {
        Transform *c = t->GetChild(i);
        if (Tools::IsPtrValid(c) && c != t) SkelWalk(c, depth + 1, out);
    }
}
static bool DiscoverSkeleton(uintptr_t pawnAddr, const Vector3 &neckW, const Vector3 &hipsW, SkelJoints &j) {
    Pawn *pawn = (Pawn*)pawnAddr;
    Transform *root = nullptr;
    int rootSrc = 0; // 1=GetBipTransform 2=m_Mesh field
    {
        using fn_t = Transform *(*)(Pawn *);
        uintptr_t bipAddr = Class_Pawn_GetBipTransform;
        auto fn = reinterpret_cast<fn_t>(bipAddr);
        // unresolved lookup = m_unity+0 == m_unity (NOT null) — must compare
        // against m_unity, a plain !addr check passes garbage.
        if (bipAddr > m_unity && Tools::IsPtrValid((void*)fn)) {
            root = fn(pawn);
            if (Tools::IsPtrValid(root)) rootSrc = 1;
        }
    }
    if (!Tools::IsPtrValid(root) && Class_Pawn_m_Mesh) {
        uintptr_t a = pawnAddr + Class_Pawn_m_Mesh;
        root = Tools::IsPtrValid((void*)a) ? *(Transform**)a : nullptr;
        if (Tools::IsPtrValid(root)) rootSrc = 2;
    }
    if (!Tools::IsPtrValid(root)) {
        static int n = 0; if (n < 4) { n++; LogToFile("[SKEL] no bip root"); }
        return false;
    }
    std::vector<Transform*> all;
    SkelWalk(root, 0, all);
    if (all.size() < 10) {
        static int n = 0; if (n < 4) { n++; LogToFile("[SKEL] walk too small: %d src=%d", (int)all.size(), rootSrc); }
        return false;
    }
    struct Cand { Transform *t; Vector3 p; };
    std::vector<Cand> spineC, armL, armR, legL, legR;
    for (auto *t : all) {
        String *nm = t->get_name();
        if (!Tools::IsPtrValid(nm)) continue;
        std::string s = nm->CString();
        std::string l = s;
        for (char &ch : l) ch = (char)tolower((unsigned char)ch);
        auto has = [&](const char *k) { return l.find(k) != std::string::npos; };
        if (has("weapon") || has("gun") || has("prop") || has("shield") || has("attach") ||
            has("holster") || has("pack") || has("pouch") || has("ammo") || has("grenade") ||
            has("knife") || has("melee") || has("sword") || has("head") || has("neck") ||
            has("eye") || has("hair") || has("hat") || has("helmet") || has("jaw")) continue;
        bool isL = has("left") || has("_l_") || has("_l") || has(" l");
        bool isR = has("right") || has("_r_") || has("_r") || has(" r");
        bool arm = has("arm") || has("hand") || has("shoulder") || has("elbow") ||
                 has("wrist") || has("finger") || has("palm");
        bool leg = has("leg") || has("thigh") || has("calf") || has("knee") ||
                 has("ankle") || has("foot") || has("toe");
        bool spine = has("spine") || has("pelvis") || has("hips") || has("chest") || has("waist");
        Vector3 p = t->get_position();
        if (spine && !arm && !leg) spineC.push_back({t, p});
        else if (arm && !leg && isL && !isR) armL.push_back({t, p});
        else if (arm && !leg && isR && !isL) armR.push_back({t, p});
        else if (leg && !arm && isL && !isR) legL.push_back({t, p});
        else if (leg && !arm && isR && !isL) legR.push_back({t, p});
    }
    auto byDist = [](const Vector3 &ref, std::vector<Cand> &v) {
        std::sort(v.begin(), v.end(), [&](const Cand &a, const Cand &b) {
            return Vector3::Distance(a.p, ref) < Vector3::Distance(b.p, ref);
        });
    };
    if (armL.size() >= 2) { byDist(neckW, armL); j.uaL = armL[0].t; j.haL = armL.back().t; if (armL.size() >= 3) j.faL = armL[1].t; }
    if (armR.size() >= 2) { byDist(neckW, armR); j.uaR = armR[0].t; j.haR = armR.back().t; if (armR.size() >= 3) j.faR = armR[1].t; }
    if (legL.size() >= 2) { byDist(hipsW, legL); j.thL = legL[0].t; j.ftL = legL.back().t; if (legL.size() >= 3) j.caL = legL[1].t; }
    if (legR.size() >= 2) { byDist(hipsW, legR); j.thR = legR[0].t; j.ftR = legR.back().t; if (legR.size() >= 3) j.caR = legR[1].t; }
    if (!spineC.empty()) {
        Vector3 mid = neckW; Vector3 d = hipsW; d -= neckW; d *= 0.5f; mid += d;
        Cand best = spineC[0]; float bd = Vector3::Distance(best.p, mid);
        for (size_t k = 1; k < spineC.size(); k++) {
            float dd = Vector3::Distance(spineC[k].p, mid);
            if (dd < bd) { bd = dd; best = spineC[k]; }
        }
        j.spineB = best.t;
    }
    j.ok = (j.uaL && j.uaR && j.thL && j.thR);
    return j.ok;
}
static inline bool SkelApiValid() {
    return Class_Pawn_GetBipTransform > m_unity && Class_Transform_GetChild > m_unity &&
           Class_Transform_get_childCount > m_unity && Class_Object_get_name > m_unity;
}
static bool SkelGet(uintptr_t pawnAddr, const Vector3 &neckW, const Vector3 &hipsW, SkelJoints &out) {
    {
        static bool apiLogged = false;
        if (!apiLogged) {
            apiLogged = true;
            LogToFile("[SKEL] api: bip=%d child=%d count=%d name=%d esp=%d",
            (int)(Class_Pawn_GetBipTransform > m_unity),
            (int)(Class_Transform_GetChild > m_unity),
            (int)(Class_Transform_get_childCount > m_unity),
            (int)(Class_Object_get_name > m_unity),
            (int)sBool["Esp Skeleton"]);
        }
    }
    if (!SkelApiValid()) {
        static bool logged = false;
        if (!logged) { logged = true; LogToFile("[SKEL] bip API missing, fallback mode"); }
        return false;
    }
    {
        std::lock_guard<std::mutex> lk(g_SkelMutex);
        auto it = g_SkelCache.find(pawnAddr);
        if (it != g_SkelCache.end()) {
            if (!it->second.ok) return false;
            out = it->second;
            return true;
        }
        auto rt = g_SkelRetry.find(pawnAddr);
        if (rt != g_SkelRetry.end() && g_SkelFrame - rt->second < 120) return false;
        g_SkelRetry[pawnAddr] = g_SkelFrame;
    }
    SkelJoints j;
    if (!DiscoverSkeleton(pawnAddr, neckW, hipsW, j)) return false;
    {
        std::lock_guard<std::mutex> lk(g_SkelMutex);
        g_SkelCache[pawnAddr] = j;
    }
    LogToFile("[SKEL] mapped pawn=%llx", (unsigned long long)pawnAddr);
    out = j;
    return true;
}

#define Class_AIController_IsPawnInSight (uintptr_t) gOff["kisPawninsight"]

bool IsPawnVisible(uintptr_t localPawn, uintptr_t targetPawn) {
    if (!Tools::IsPtrValid((void*)localPawn) || !Tools::IsPtrValid((void*)targetPawn)) return false;

    auto AIController_IsPawnInSight = (bool(*)(uintptr_t, uintptr_t, bool))(Class_AIController_IsPawnInSight);
    auto get_Controller = (uintptr_t(*)(uintptr_t))(gOff["kget_Controller"]);

    if (!AIController_IsPawnInSight || !get_Controller) return false;

    uintptr_t localControllerAddr = get_Controller(localPawn);
    if (!Tools::IsPtrValid((void*)localControllerAddr)) return false;

    return AIController_IsPawnInSight(localControllerAddr, targetPawn, true);
}

void (*oFixedUpdate)(void *ins);
void hFixedUpdate(void *ins) {
    { static bool fLogged = false; if (!fLogged) { fLogged = true; LogToFile("WARN hFixedUpdate FIRED (was assumed dormant)"); } }
    if (oFixedUpdate) oFixedUpdate(ins);

    BaseGame *match = GamePlay::get_MatchGame();
    Pawn *local = GamePlay::get_LocalPawn();
    if (!Tools::IsPtrValid(match) || !Tools::IsPtrValid(local)) return;

    // --- AUTO FIRE MEMORY WRITE ---
    if (sBool["Auto Fire 0 Cd"]) {
        auto gweapons = (uintptr_t (*)(uintptr_t)) get_CurrentWeapon;
        if (Tools::IsPtrValid((void *) gweapons)) {
            auto currentW = gweapons((uintptr_t) local);
            if (Tools::IsPtrValid((void *) currentW)) {
                uintptr_t rates = currentW + getOffset("Weapon", "Fields", "m_AutoAssistAimRatesAiming");
                uintptr_t lock = currentW + getOffset("Weapon", "Fields", "m_AutoLockTime");
                if (Tools::IsPtrValid((void *) rates)) *(float*) rates = 0.0f;      
                if (Tools::IsPtrValid((void *) lock)) *(float*) lock = 0.0f;
            }
        }
    }

    List<Pawn *> *EnemyPawns = match->enemyPawn();
    if (!Tools::IsPtrValid(EnemyPawns)) return;

    int size = EnemyPawns->getSize();
    Pawn **pawns = (Pawn **)EnemyPawns->getItems();
    if (!Tools::IsPtrValid(pawns) || size <= 0) return;

    std::unordered_map<uintptr_t, bool> tempVisibilityMap;

    for (int i = 0; i < size; i++) {
        Pawn *pawn = pawns[i];
        if (!Tools::IsPtrValid(pawn)) continue;
        if (!*(bool*)( (uintptr_t)pawn + Class_Pawn_m_IsAlive )) continue;

        uintptr_t pawnAddr = (uintptr_t)pawn;

        // --- HITBOX MODIFICATION ---
        if (sBool["MBM"] || sBool["Normal Hitbox"]) {
            static uintptr_t offColl = getOffset("AttackableTarget", "Fields", "m_AvatarColliderList");
            auto AvatarCollider = *(List<uintptr_t> **)(pawnAddr + offColl);
            if (Tools::IsPtrValid(AvatarCollider)) {
                auto items = AvatarCollider->getItems();
                int collSize = AvatarCollider->getSize();
                if (Tools::IsPtrValid(items) && collSize > 0 && collSize < 50) {
                    for (int q = 0; q < collSize; q++) {
                        uintptr_t AvaC = items[q]; if (!AvaC) continue;
                        *(int*)(AvaC + 0x20) = (sInt["Modify Hitbox"] == 1) ? 1 : 12;
                        *(float*)(AvaC + 0x14) = sFloat["Increase++"];
                    }
                }
            }
        }

        // --- VISCHECK PROCESS ---
        if (sBool["VISCHECK"]) {
            if (!*(bool*)( (uintptr_t)local + gOff["km_InSlideTackle"] ) && !*(bool*)( (uintptr_t)local + gOff["km_IsJumpingUp"] )) {
                tempVisibilityMap[pawnAddr] = IsPawnVisible((uintptr_t)local, pawnAddr);
            } else {
                tempVisibilityMap[pawnAddr] = false;
            }
        }
    }

    // Mabilisang swap ng cache gamit ang mutex
    {
        std::lock_guard<std::mutex> lock(g_CacheMutex);
        g_PawnVisibilityCache = std::move(tempVisibilityMap);
    }
}

void DrawESP(ImDrawList* draw, int sWidth, int sHeight) {
    g_SkelFrame++; // v12: skeleton discovery retry clock
    { static bool mLogged = false; if (!mLogged) { BaseGame *mE = GamePlay::get_MatchGame(); if (Tools::IsPtrValid(mE)) { mLogged = true; LogToFile("MATCH entered (DrawESP sees match)"); } } }
    if (!sBool["hdfov"] && sInt["#DIST"] == 1) {
        draw->AddCircle(ImVec2(sWidth/2.0f, sHeight/2.0f), sInt["fov"] * 1.f, IM_COL32(255,255,255,255), 64, 1.0f);
    }

    // Aim FOV ring (cyan, follows the aimbot FOV). Hidden by Hide FOV Aim.
    if (!sBool["hdfovAim"] && (sBool["Aimbot"] || sBool["Bullet"])) {
        draw->AddCircle(ImVec2(sWidth/2.0f, sHeight/2.0f), sInt["fov"] * 1.f, IM_COL32(0,240,255,190), 64, 1.2f);
    }

    if (LiteOn() && !LiteHas("EspEnable") && !LiteHas("EspSkeleton") && !LiteHas("Crosshair")) return; // LITE: ESP overlay only for selected feats

    if (!(sBool["Esp Enable"] || sBool["MBM"] || sBool["Normal Hitbox"] || sBool["Auto Fire 0 Cd"])) return;

    BaseGame *match = GamePlay::get_MatchGame();
    Pawn *local = GamePlay::get_LocalPawn();
    
    if (!Tools::IsPtrValid(match) || !Tools::IsPtrValid(local)) return;
    
    List<Pawn *> *EnemyPawns = match->enemyPawn();
    if (!Tools::IsPtrValid(EnemyPawns)) return;

    int size = EnemyPawns->getSize();
    Pawn **pawns = (Pawn **)EnemyPawns->getItems();
    if (!Tools::IsPtrValid(pawns) || size <= 0) return;
    
    int totalBots = 0, totalEnemies = 0;
    char name[32];
    float hpPct2 = 0.0f;

    ImU32 colorEnemy = IM_COL32(255, 0, 0, 255);
    ImU32 colorBot = IM_COL32(255, 255, 255, 255);
    ImU32 colorText = IM_COL32(255, 255, 255, 255);
    ImU32 colorShadow = IM_COL32(0, 0, 0, 160);
    
    // Kopyahin ang buong visibility map ng mabilisan para hindi ma-lock ng matagal ang draw thread
    std::unordered_map<uintptr_t, bool> localVisibilityCache;
    {
        std::lock_guard<std::mutex> lock(g_CacheMutex);
        localVisibilityCache = g_PawnVisibilityCache;
    }
    
    for (int i = 0; i < size; i++) {
        Pawn *pawn = pawns[i];
        if (!Tools::IsPtrValid(pawn) || pawn == local) continue;
        if (!*(bool*)( (uintptr_t)pawn + Class_Pawn_m_IsAlive )) continue;
        uintptr_t pawnAddr = (uintptr_t)pawn; // v12: used by hitbox writer + skeleton
        
        float distance = Vector3::Distance(local->get_LastPawnPos(), pawn->get_LastPawnPos());
        if (distance > 200.0f) continue;

        // --- HITBOX WRITER (MBM / Normal Hitbox, v12: moved here from dead
        // hFixedUpdate so Magic Bullet + Hitbox actually work) ---
        if (sBool["MBM"] || sBool["Normal Hitbox"]) {
            static uintptr_t offColl = 0; static bool offCollInit = false;
            if (!offCollInit) { offCollInit = true; offColl = getOffset("AttackableTarget", "Fields", "m_AvatarColliderList"); }
            if (offColl) {
                auto AvatarCollider = *(List<uintptr_t>**)(pawnAddr + offColl);
                if (Tools::IsPtrValid(AvatarCollider)) {
                    auto items = AvatarCollider->getItems();
                    int collSize = AvatarCollider->getSize();
                    if (Tools::IsPtrValid(items) && collSize > 0 && collSize < 50) {
                        int targetType = (sInt["Modify Hitbox"] == 1) ? 1 : 12; // 1=Box, 12=Sphere
                        float targetSize = sFloat["Increase++"];
                        if (targetSize <= 0.0f) targetSize = 0.3f; // slider at 0 = no-op guard
                        for (int q = 0; q < collSize; q++) {
                            uintptr_t AvaC = items[q]; if (!AvaC) continue;
                            *(int*)(AvaC + 0x20) = targetType;
                            *(float*)(AvaC + 0x14) = targetSize;
                        }
                    }
                }
            }
        }

        // --- AUTO FIRE (Auto Fire 0 Cd, v12: moved here from dead code) ---
        if (sBool["Auto Fire 0 Cd"] && get_CurrentWeapon) {
            static uintptr_t offAutoAim = 0, offLockTime = 0; static bool afInit = false;
            if (!afInit) { afInit = true; offAutoAim = getOffset("Weapon", "Fields", "m_AutoAssistAimRatesAiming"); offLockTime = getOffset("Weapon", "Fields", "m_AutoLockTime"); }
            auto gweapons = (uintptr_t (*)(uintptr_t))get_CurrentWeapon;
            uintptr_t currentW = gweapons((uintptr_t)local);
            if (Tools::IsPtrValid((void*)currentW)) {
                if (offAutoAim) *(float*)(currentW + offAutoAim) = 0.0f;
                if (offLockTime) *(float*)(currentW + offLockTime) = 0.0f;
            }
        }
        
        Vector3 headSc = WorldToScreenPoint(pawn->get_HeadPosition());
        Vector3 rootSc = WorldToScreenPoint(pawn->get_LastPawnPos());
        if (headSc.z <= 0) continue;

        bool isBot = *(bool*)((uintptr_t)pawn + Class_Pawn_m_IsBot);
        if (isBot) totalBots++; else totalEnemies++;

        // Layout Calculations
        float h = fabsf(headSc.y - rootSc.y);
        float w = h * 0.55f;
        float x = rootSc.x - w / 2.0f;
        float y = sHeight - headSc.y;
        
        // --- [FIXED & OPTIMIZED LOOKUP] ---
        bool visicheck = false;
        if (sBool["VISCHECK"]) {
            auto it = localVisibilityCache.find((uintptr_t)pawn);
            if (it != localVisibilityCache.end()) {
                visicheck = it->second;
            }
        }
        
        ImU32 themeColor = visicheck ? IM_COL32(0, 255, 0, 255) : (isBot ? colorBot : colorEnemy);
        
        // --- [0] BOX LOGIC ---
        if (sBool["Esp Box"]) {
            if (sInt["#Box"] == 0) {
                float lineW = w * 0.25f; float lineH = h * 0.20f; float thick = 1.5f;
                draw->AddLine(ImVec2(x, y), ImVec2(x + lineW, y), themeColor, thick);
                draw->AddLine(ImVec2(x, y), ImVec2(x, y + lineH), themeColor, thick);
                draw->AddLine(ImVec2(x + w, y), ImVec2(x + w - lineW, y), themeColor, thick);
                draw->AddLine(ImVec2(x + w, y), ImVec2(x + w, y + lineH), themeColor, thick);
                draw->AddLine(ImVec2(x, y + h), ImVec2(x + lineW, y + h), themeColor, thick);
                draw->AddLine(ImVec2(x, y + h), ImVec2(x, y + h - lineH), themeColor, thick);
                draw->AddLine(ImVec2(x + w, y + h), ImVec2(x + w - lineW, y + h), themeColor, thick);
                draw->AddLine(ImVec2(x + w, y + h), ImVec2(x + w, y + h - lineH), themeColor, thick);
            } else if (sInt["#Box"] == 1) {
                float thick = 1.5f;
                draw->AddRect(ImVec2(x - 1, y - 1), ImVec2(x + w + 1, y + h + 1), IM_COL32(0, 0, 0, 200), 0, 0, thick + 1.0f);
                draw->AddRect(ImVec2(x, y), ImVec2(x + w, y + h), themeColor, 0, 0, thick);
                draw->AddRectFilled(ImVec2(x, y), ImVec2(x + w, y + h), IM_COL32(0, 0, 0, 30));
            } else if (sInt["#Box"] == 2) {
                float thick = 2.0f; float gap = w * 0.15f;
                draw->AddLine(ImVec2(x + gap, y), ImVec2(x + w - gap, y), themeColor, thick);
                draw->AddLine(ImVec2(x + gap, y + h), ImVec2(x + w - gap, y + h), themeColor, thick);
                float sideGap = h * 0.25f;
                draw->AddLine(ImVec2(x, y + sideGap), ImVec2(x, y + h - sideGap), themeColor, thick);
                draw->AddLine(ImVec2(x + w, y + sideGap), ImVec2(x + w, y + h - sideGap), themeColor, thick);
                draw->AddCircleFilled(ImVec2(x + w/2.0f, y + h/2.0f), 1.5f, themeColor);
            }
        }
        
        // --- [1] NAME & DISTANCE LOGIC ---
        if (sBool["Esp Name"]) {
            const char* rawName = isBot ? "AI UNIT" : (pawn->get_PlayerName() ? pawn->get_PlayerName()->CString() : "PLAYER");
            snprintf(name, sizeof(name), "%s", rawName);

            uintptr_t pInfo = *(uintptr_t *)( (uintptr_t)pawn + Class_Pawn_m_PlayerInfo );
            if (Tools::IsPtrValid((void*)pInfo)) {
                float curHP = *(float *)(pInfo + Class_AttackableTarget_m_Health);
                float maxHP = *(float *)(pInfo + Class_AttackableTarget_m_MaxHealth);
                hpPct2 = std::clamp(curHP / (maxHP <= 0 ? 100.0f : maxHP), 0.0f, 1.0f);
            }

            char distBuf[16];
            snprintf(distBuf, sizeof(distBuf), "%dm", (int)distance);

            ImVec2 nameSize = ImGui::CalcTextSize(name);
            ImVec2 distSize = ImGui::CalcTextSize(distBuf);
            
            float paddingX = 8.0f; float paddingY = 5.0f; float accentW = 3.5f; 
            float totalW = nameSize.x + distSize.x + (paddingX * 3) + accentW;
            float totalH = nameSize.y + (paddingY * 2);
            
            float centerX = x + w / 2.0f;
            float startX = centerX - totalW / 2.0f;
            float startY = y - totalH - 15.0f;

            draw->AddRectFilled(ImVec2(startX, startY), ImVec2(startX + totalW, startY + totalH), IM_COL32(10, 10, 10, 210), 5.0f);
            draw->AddRectFilled(ImVec2(startX, startY), ImVec2(startX + accentW, startY + totalH), themeColor, 5.0f, ImDrawFlags_RoundCornersLeft);
            draw->AddText(NULL, 13.5f, ImVec2(startX + accentW + paddingX, startY + paddingY - 1), colorText, name);
            
            if (sBool["Esp Distance"]) {
                draw->AddText(NULL, 11.0f, ImVec2(startX + accentW + nameSize.x + (paddingX * 2), startY + paddingY + 1.0f), IM_COL32(180, 180, 180, 230), distBuf);
            }

            // --- HEALTH BAR ---
            ImU32 dynHpColor = IM_COL32(255 - (int)(255 * hpPct2), (int)(255 * hpPct2), 80, 255);
            if (sInt["#hp"] == 0) { 
                if (hpPct2 > 0.0f) {
                    float hpBarW = (totalW - accentW) * hpPct2;
                    draw->AddRectFilled(ImVec2(startX + accentW, startY + totalH - 2.5f), ImVec2(startX + accentW + hpBarW, startY + totalH), dynHpColor, 2.0f, ImDrawFlags_RoundCornersBottomRight);
                }
            } else if (sInt["#hp"] == 1 || sInt["#hp"] == 2) { 
                float barT = 2.5f; float barO = 5.0f;
                ImVec2 vS = (sInt["#hp"] == 1) ? ImVec2(x - barO - barT, y) : ImVec2(x + w + barO, y);
                ImVec2 vE = (sInt["#hp"] == 1) ? ImVec2(x - barO, y + h) : ImVec2(x + w + barO + barT, y + h);
                draw->AddRectFilled(vS, vE, IM_COL32(0, 0, 0, 180), 1.0f);
                if (hpPct2 > 0.0f) {
                    float curH = h * hpPct2;
                    draw->AddRectFilled(ImVec2(vS.x, vE.y - curH), vE, dynHpColor, 1.0f);
                }
            }
            draw->AddTriangleFilled(ImVec2(centerX - 5, startY + totalH), ImVec2(centerX + 5, startY + totalH), ImVec2(centerX, startY + totalH + 5), themeColor);
        }

        // --- [2] LINE LOGIC ---
        if (sBool["Esp Line"]) {
            if (sInt["#line"] == 0) {
                draw->AddLine(ImVec2(sWidth / 2.0f, 50.0f), ImVec2(rootSc.x, y), themeColor, 1.0f);
            } else if (sInt["#line"] == 1) {
                draw->AddLine(ImVec2(sWidth / 2.0f, (float)sHeight), ImVec2(rootSc.x, rootSc.y), themeColor, 1.0f);
            } else if (sInt["#line"] == 2) {
                draw->AddLine(ImVec2(sWidth / 2.0f, sHeight / 2.0f), ImVec2(x + w / 2.0f, y + h / 2.0f), themeColor, 0.8f);
            }
        }

        // --- [2b] SKELETON (shadow-style: real bone articulation + proportional fallback) ---
        // v12: sinusunod na ang galaw ng kalaban (GetBipTransform discovery),
        // hindi na stuck stickman. Falls back sa proportional kapag walang bones.
        if (sBool["Esp Skeleton"] && distance < 200.0f) {
            static uintptr_t offSpine = 0, offNeck = 0, offHips = 0, offAnkL = 0, offAnkR = 0;
            static bool skelOffInit = false;
            if (!skelOffInit) {
                skelOffInit = true;
                offSpine = gOff["m_SpineBone"]; offNeck = gOff["m_NeckBone"]; offHips = gOff["m_HipsBone"];
                offAnkL = gOff["m_LeftAnkleBone"]; offAnkR = gOff["m_RightAnkleBone"];
            }
            Vector3 worldPos = pawn->get_LastPawnPos();
            Vector3 headPos = pawn->get_HeadPosition();
            auto lerpW = [](const Vector3 &a, const Vector3 &b, float t) -> Vector3 {
                Vector3 r = a; Vector3 d = b; d -= a; d *= t; r += d; return r;
            };
            auto readBone = [&](uintptr_t off, const Vector3 &fb) -> Vector3 {
                if (off == 0) return fb;
                uintptr_t ab = pawnAddr + off;
                Transform *bt = Tools::IsPtrValid((void*)ab) ? *(Transform**)ab : nullptr;
                if (!Tools::IsPtrValid(bt)) return fb;
                Vector3 p = bt->get_position();
                if (Vector3::Distance(p, worldPos) > 4.0f) return fb;
                if (p.y < worldPos.y - 0.5f || p.y > worldPos.y + 2.5f) return fb;
                return p;
            };
            auto projS = [&](const Vector3 &wpos, ImVec2 &o) -> bool {
                Vector3 sc = WorldToScreenPoint(wpos);
                if (sc.z <= 0.0f) return false;
                o = ImVec2(sc.x, (float)sHeight - sc.y);
                return true;
            };
            float segT = 1.2f, segO = segT + 1.0f;
            auto seg = [&](ImVec2 a, ImVec2 b) {
                draw->AddLine(a, b, IM_COL32(0,0,0,160), segO);
                draw->AddLine(a, b, themeColor, segT);
            };
            Vector3 headW = readBone(Class_Pawn_m_HeadBone, headPos);
            Vector3 neckW  = readBone(offNeck,  lerpW(headW, worldPos, 0.14f));
            Vector3 spineW = readBone(offSpine, lerpW(headW, worldPos, 0.34f));
            Vector3 hipsW  = readBone(offHips,  lerpW(headW, worldPos, 0.52f));
            Vector3 ankLW  = worldPos; ankLW.x -= 0.11f;
            Vector3 ankRW  = worldPos; ankRW.x += 0.11f;
            ankLW = readBone(offAnkL, ankLW);
            ankRW = readBone(offAnkR, ankRW);
            // real articulation override (discovered once per pawn per match)
            SkelJoints sj;
            bool realSkel = SkelGet(pawnAddr, neckW, hipsW, sj);
            Vector3 kneeLW, kneeRW, uaLW, faLW, haLW, uaRW, faRW, haRW;
            bool kneeLok = false, kneeRok = false, armLok = false, armRok = false;
            if (realSkel) {
                Vector3 p;
                if (SkelPos(sj.spineB, worldPos, p)) spineW = p;
                if (SkelPos(sj.caL, worldPos, p)) { kneeLW = p; kneeLok = true; }
                if (SkelPos(sj.ftL, worldPos, p)) ankLW = p;
                if (SkelPos(sj.caR, worldPos, p)) { kneeRW = p; kneeRok = true; }
                if (SkelPos(sj.ftR, worldPos, p)) ankRW = p;
                if (SkelPos(sj.uaL, worldPos, uaLW) && SkelPos(sj.haL, worldPos, haLW)) {
                    armLok = true;
                    if (!SkelPos(sj.faL, worldPos, faLW)) faLW = lerpW(uaLW, haLW, 0.5f);
                }
                if (SkelPos(sj.uaR, worldPos, uaRW) && SkelPos(sj.haR, worldPos, haRW)) {
                    armRok = true;
                    if (!SkelPos(sj.faR, worldPos, faRW)) faRW = lerpW(uaRW, haRW, 0.5f);
                }
            }
            ImVec2 headS, neckS, spineS, hipsS, ankLS, ankRS;
            bool hH = projS(headW, headS);
            bool hN = projS(neckW, neckS), hS = projS(spineW, spineS);
            bool hP = projS(hipsW, hipsS), hL = projS(ankLW, ankLS), hR = projS(ankRW, ankRS);
            float ppm = h / 1.6f;
            if (hN && hP) {
                float wD = Vector3::Distance(neckW, hipsW);
                if (wD > 0.05f) {
                    float sD = sqrtf((neckS.x - hipsS.x) * (neckS.x - hipsS.x) + (neckS.y - hipsS.y) * (neckS.y - hipsS.y));
                    if (sD > 1.0f) ppm = sD / wD;
                }
            }
            if (hH) {
                float rH = ppm * 0.11f;
                if (rH < 2.0f) rH = 2.0f; if (rH > 10.0f) rH = 10.0f;
                draw->AddCircle(headS, rH, IM_COL32(0,0,0,160), 12, segO);
                draw->AddCircle(headS, rH, themeColor, 12, segT);
                if (hN) seg(headS, neckS);
            }
            if (hN && hS) seg(neckS, spineS);
            if (hS && hP) seg(spineS, hipsS);
            if (hP && hL) {
                ImVec2 kneeL;
                if (kneeLok && projS(kneeLW, kneeL)) { seg(hipsS, kneeL); seg(kneeL, ankLS); }
                else { kneeL = ImVec2((hipsS.x + ankLS.x) * 0.5f, (hipsS.y + ankLS.y) * 0.5f); seg(hipsS, kneeL); seg(kneeL, ankLS); }
            }
            if (hP && hR) {
                ImVec2 kneeR;
                if (kneeRok && projS(kneeRW, kneeR)) { seg(hipsS, kneeR); seg(kneeR, ankRS); }
                else { kneeR = ImVec2((hipsS.x + ankRS.x) * 0.5f, (hipsS.y + ankRS.y) * 0.5f); seg(hipsS, kneeR); seg(kneeR, ankRS); }
            }
            ImVec2 uaLS, faLS, haLS, uaRS, faRS, haRS;
            bool pArmL = armLok && hN && projS(uaLW, uaLS) && projS(faLW, faLS) && projS(haLW, haLS);
            bool pArmR = armRok && hN && projS(uaRW, uaRS) && projS(faRW, faRS) && projS(haRW, haRS);
            if (pArmL) { seg(neckS, uaLS); seg(uaLS, faLS); seg(faLS, haLS); }
            if (pArmR) { seg(neckS, uaRS); seg(uaRS, faRS); seg(faRS, haRS); }
            if ((!pArmL || !pArmR) && hN && hP) {
                ImVec2 sDir = ImVec2(hipsS.x - neckS.x, hipsS.y - neckS.y);
                float sl = sqrtf(sDir.x * sDir.x + sDir.y * sDir.y);
                if (sl < 1e-3f) sDir = ImVec2(0.0f, 1.0f); else { sDir.x /= sl; sDir.y /= sl; }
                ImVec2 perp = ImVec2(-sDir.y, sDir.x);
                if (!pArmL) {
                    ImVec2 shL = ImVec2(neckS.x + perp.x * 0.23f * ppm, neckS.y + perp.y * 0.23f * ppm);
                    ImVec2 elL = ImVec2(shL.x + perp.x * 0.06f * ppm + sDir.x * 0.30f * ppm, shL.y + perp.y * 0.06f * ppm + sDir.y * 0.30f * ppm);
                    ImVec2 haL2 = ImVec2(shL.x + perp.x * 0.10f * ppm + sDir.x * 0.58f * ppm, shL.y + perp.y * 0.10f * ppm + sDir.y * 0.58f * ppm);
                    seg(neckS, shL); seg(shL, elL); seg(elL, haL2);
                }
                if (!pArmR) {
                    ImVec2 shR = ImVec2(neckS.x - perp.x * 0.23f * ppm, neckS.y - perp.y * 0.23f * ppm);
                    ImVec2 elR = ImVec2(shR.x - perp.x * 0.06f * ppm + sDir.x * 0.30f * ppm, shR.y - perp.y * 0.06f * ppm + sDir.y * 0.30f * ppm);
                    ImVec2 haR2 = ImVec2(shR.x - perp.x * 0.10f * ppm + sDir.x * 0.58f * ppm, shR.y - perp.y * 0.10f * ppm + sDir.y * 0.58f * ppm);
                    seg(neckS, shR); seg(shR, elR); seg(elR, haR2);
                }
            }
        }

        // --- [1b] STANDALONE HEALTH (Esp Health without Esp Name) ---
        if (sBool["Esp Health"] && !sBool["Esp Name"]) {
            float curHP = 0.0f, maxHP = 100.0f;
            uintptr_t pInfoH = *(uintptr_t *)((uintptr_t)pawn + Class_Pawn_m_PlayerInfo);
            if (Tools::IsPtrValid((void*)pInfoH)) {
                curHP = *(float *)(pInfoH + Class_AttackableTarget_m_Health);
                maxHP = *(float *)(pInfoH + Class_AttackableTarget_m_MaxHealth);
            }
            float hpPctH = std::clamp(curHP / (maxHP <= 0 ? 100.0f : maxHP), 0.0f, 1.0f);
            ImU32 hpColH = IM_COL32(255 - (int)(255 * hpPctH), (int)(255 * hpPctH), 80, 255);
            if (sInt["#hp"] == 0) {
                if (hpPctH > 0.0f)
                    draw->AddRectFilled(ImVec2(x, y - 4.0f), ImVec2(x + w * hpPctH, y - 1.5f), hpColH);
            } else {
                ImVec2 vS = (sInt["#hp"] == 1) ? ImVec2(x - 7.5f, y) : ImVec2(x + w + 5.0f, y);
                ImVec2 vE = (sInt["#hp"] == 1) ? ImVec2(x - 5.0f, y + h) : ImVec2(x + w + 7.5f, y + h);
                draw->AddRectFilled(vS, vE, IM_COL32(0,0,0,180), 1.0f);
                if (hpPctH > 0.0f) draw->AddRectFilled(ImVec2(vS.x, vE.y - h * hpPctH), vE, hpColH, 1.0f);
            }
        }
    }

    // --- [3] ESP COUNT RADAR ---
    if (sBool["Esp Count"]) {
        char countBuf[64]; snprintf(countBuf, sizeof(countBuf), "E: %d  |  B: %d", totalEnemies, totalBots);
        ImVec2 cSize = ImGui::CalcTextSize(countBuf);
        float bgW = cSize.x + 30.0f;
        draw->AddRectFilled(ImVec2(sWidth/2.0f - bgW/2.0f, 20.0f), ImVec2(sWidth/2.0f + bgW/2.0f, 55.0f), colorShadow, 10.0f);
        draw->AddRect(ImVec2(sWidth/2.0f - bgW/2.0f, 20.0f), ImVec2(sWidth/2.0f + bgW/2.0f, 55.0f), colorEnemy, 10.0f, 0, 1.5f);
        draw->AddText(NULL, 16.0f, ImVec2(sWidth/2.0f - cSize.x/2.0f, 28.0f), colorText, countBuf);
    }

    // --- [4] PERSONAL OVERLAYS ---
    if (sBool["Custom Crosshair"]) {
        float cx = sWidth * 0.5f, cy = sHeight * 0.5f;
        ImU32 chCol = IM_COL32(0, 255, 150, 220);
        draw->AddLine(ImVec2(cx - 15.0f, cy), ImVec2(cx - 6.0f, cy), chCol, 1.5f);
        draw->AddLine(ImVec2(cx + 6.0f, cy), ImVec2(cx + 15.0f, cy), chCol, 1.5f);
        draw->AddLine(ImVec2(cx, cy - 15.0f), ImVec2(cx, cy - 6.0f), chCol, 1.5f);
        draw->AddLine(ImVec2(cx, cy + 6.0f), ImVec2(cx, cy + 15.0f), chCol, 1.5f);
        draw->AddCircleFilled(ImVec2(cx, cy), 1.6f, chCol, 8);
    }
    if (sBool["Spectate Warning"] && g_IsSpectated.load()) {
        const char* spTxt = "SPECTATED - PLAY SAFE";
        ImVec2 spSz = ImGui::CalcTextSize(spTxt);
        float spX = sWidth * 0.5f - spSz.x * 0.5f, spY = 52.0f;
        draw->AddRectFilled(ImVec2(spX - 10.0f, spY - 5.0f), ImVec2(spX + spSz.x + 10.0f, spY + spSz.y + 5.0f), IM_COL32(120, 10, 15, 200), 6.0f);
        draw->AddText(NULL, 15.0f, ImVec2(spX, spY), IM_COL32(255, 70, 75, 255), spTxt);
    }
}




/*
void DrawESP(ImDrawList* draw, int sWidth, int sHeight) {
    
    
    BaseGame *match = GamePlay::get_MatchGame();
    if (!Tools::IsPtrValid(match)) return;

    Pawn *local = GamePlay::get_LocalPawn();
    if (!Tools::IsPtrValid(local)) return;

    List<Pawn *> *EnemyPawns = match->enemyPawn();
    if (!Tools::IsPtrValid(EnemyPawns)) return;

    int size = EnemyPawns->getSize();
    if (size <= 0 || size > 80) return; 

    Pawn **pawns = (Pawn **)EnemyPawns->getItems();
    if (!Tools::IsPtrValid(pawns)) return;

    // --- FIX: DECLARE COUNTERS HERE ---
    int totalBots = 0;
    int totalEnemies = 0;

    // --- COLOR PALETTE ---
    ImU32 colorEnemy = IM_COL32(255, 0, 0, 255); // Teal
    ImU32 colorBot = IM_COL32(180, 180, 180, 255);   // Slate
    ImU32 colorText = IM_COL32(255, 255, 255, 255);
    ImU32 colorShadow = IM_COL32(0, 0, 0, 160);

    for (int i = 0; i < size; i++) {
        Pawn *pawn = pawns[i];
        if (!Tools::IsPtrValid(pawn) || !*(bool*)(pawn + Class_Pawn_m_IsAlive)) continue;

        // Count logic
        bool isBot = *(bool*)((uintptr_t)pawn + Class_Pawn_m_IsBot);
        if (isBot) totalBots++; else totalEnemies++;

        Vector3 headSc = WorldToScreenPoint(pawn->get_HeadPosition());
        Vector3 rootSc = WorldToScreenPoint(pawn->get_LastPawnPos());

        if (headSc.z <= 0) continue;

        float h = fabsf(headSc.y - rootSc.y);
        float w = h * 0.55f;
        float x = rootSc.x - w / 2;
        float y = sHeight - headSc.y;
        float dist = Vector3::Distance(local->get_LastPawnPos(), pawn->get_LastPawnPos());

        ImU32 themeColor = isBot ? colorBot : colorEnemy;

        
        if (sInt["#Box"] == 0) {
    // [0] CORNER BOX (Yung dati mo)
    float lineW = w * 0.25f;
    float lineH = h * 0.20f;
    float thick = 1.5f;

    draw->AddLine(ImVec2(x, y), ImVec2(x + lineW, y), themeColor, thick);
    draw->AddLine(ImVec2(x, y), ImVec2(x, y + lineH), themeColor, thick);
    draw->AddLine(ImVec2(x + w, y), ImVec2(x + w - lineW, y), themeColor, thick);
    draw->AddLine(ImVec2(x + w, y), ImVec2(x + w, y + lineH), themeColor, thick);
    draw->AddLine(ImVec2(x, y + h), ImVec2(x + lineW, y + h), themeColor, thick);
    draw->AddLine(ImVec2(x, y + h), ImVec2(x, y + h - lineH), themeColor, thick);
    draw->AddLine(ImVec2(x + w, y + h), ImVec2(x + w - lineW, y + h), themeColor, thick);
    draw->AddLine(ImVec2(x + w, y + h), ImVec2(x + w, y + h - lineH), themeColor, thick);

} else if (sInt["#Box"] == 1) {
    // [1] FULL BORDER BOX (Clean & Professional)
    // Nagdagdag ako ng manipis na itim na border (outline) para litaw kahit sa maliwanag na map
    float thick = 1.5f;
    
    // Black Outline/Shadow
    draw->AddRect(ImVec2(x - 1, y - 1), ImVec2(x + w + 1, y + h + 1), IM_COL32(0, 0, 0, 200), 0, 0, thick + 1.0f);
    
    // Main Teal/Slate Box
    draw->AddRect(ImVec2(x, y), ImVec2(x + w, y + h), themeColor, 0, 0, thick);
    
    // Subtle Fill (Semi-transparent background sa loob ng box)
    draw->AddRectFilled(ImVec2(x, y), ImVec2(x + w, y + h), IM_COL32(0, 0, 0, 30));

} else if (sInt["#Box"] == 2) {
    // [2] BRACKET / TARGET LOCK (Modern Style)
    // Ito ay parang Corner Box pero may "Targeting" feel
    float thick = 2.0f;
    float gap = w * 0.15f; // Maliit na space sa gitna ng bawat side

    // Top & Bottom Brackets
    draw->AddLine(ImVec2(x + gap, y), ImVec2(x + w - gap, y), themeColor, thick); // Top
    draw->AddLine(ImVec2(x + gap, y + h), ImVec2(x + w - gap, y + h), themeColor, thick); // Bottom
    
    // Left & Right Brackets
    float sideGap = h * 0.25f;
    draw->AddLine(ImVec2(x, y + sideGap), ImVec2(x, y + h - sideGap), themeColor, thick); // Left
    draw->AddLine(ImVec2(x + w, y + sideGap), ImVec2(x + w, y + h - sideGap), themeColor, thick); // Right

    // Maliit na Dot sa gitna (Crosshair feel)
    draw->AddCircleFilled(ImVec2(x + w/2, y + h/2), 1.5f, themeColor);
}

        
        

        if (sBool["Esp Name"]) {
            char nameBuf[32];
            char distBuf[16];
            
            // 1. Identify Target
            const char* rawName = isBot ? "AI UNIT" : (pawn->get_PlayerName() ? pawn->get_PlayerName()->CString() : "PLAYER");
            strncpy(nameBuf, rawName, sizeof(nameBuf));
            sprintf(distBuf, "%dm", (int)dist);

            // 2. Fetch Health Data
            float hpPct = 0.0f;
            uintptr_t pInfo = *(uintptr_t *)(pawn + Class_Pawn_m_PlayerInfo); 
            if (Tools::IsPtrValid((void*)pInfo)) {
                float curHP = *(float *)(pInfo + Class_AttackableTarget_m_Health);
                float maxHP = *(float *)(pInfo + Class_AttackableTarget_m_MaxHealth);
                if (maxHP <= 0.0f) maxHP = 100.0f;
                hpPct = std::clamp(curHP / maxHP, 0.0f, 1.0f);
            }

            // 3. UI Layout & Styling
            ImVec2 nameSize = ImGui::CalcTextSize(nameBuf);
            ImVec2 distSize = ImGui::CalcTextSize(distBuf);
            
            float paddingX = 8.0f;
            float paddingY = 5.0f;
            float accentBarWidth = 3.5f; 
            float totalWidth = nameSize.x + distSize.x + (paddingX * 3) + accentBarWidth;
            float totalHeight = nameSize.y + (paddingY * 2);
            
            float centerX = x + w / 2;
            float startX = centerX - totalWidth / 2;
            float startY = y - totalHeight - 15; // Gap sa taas ng head box

            // --- BACKGROUND (Dark Glass) ---
            draw->AddRectFilled(ImVec2(startX, startY), ImVec2(startX + totalWidth, startY + totalHeight), 
                                IM_COL32(10, 10, 10, 210), 5.0f);
            
            // --- LEFT ACCENT (Indicates Bot or Player) ---
            draw->AddRectFilled(ImVec2(startX, startY), ImVec2(startX + accentBarWidth, startY + totalHeight), 
                                themeColor, 5.0f, ImDrawFlags_RoundCornersLeft);

            // --- TEXT (Name & Distance) ---
            draw->AddText(NULL, 13.5f, ImVec2(startX + accentBarWidth + paddingX, startY + paddingY - 1), 
                          IM_COL32(255, 255, 255, 255), nameBuf);
            
            if (sBool["Esp Distance"]) {
            draw->AddText(NULL, 11.0f, ImVec2(startX + accentBarWidth + nameSize.x + (paddingX * 2), startY + paddingY + 1.0f), 
                          IM_COL32(180, 180, 180, 230), distBuf);
            }
            
            // --- INTEGRATED UNDERLINE HEALTHBAR (Para sa Name Tag) ---
            
            ImU32 dynHpColor = IM_COL32(255 - (255 * hpPct), 255 * hpPct, 80, 255);
            
            if (sInt["#hp"] == 0) {
            if (hpPct > 0.0f) {
                float hpBarW = (totalWidth - accentBarWidth) * hpPct;
                // Dynamic Health Color (Green to Red)
                ImU32 dynHpColor = IM_COL32(255 - (255 * hpPct), 255 * hpPct, 100, 255);
                
                draw->AddRectFilled(ImVec2(startX + accentBarWidth, startY + totalHeight - 2.5f), 
                                    ImVec2(startX + accentBarWidth + hpBarW, startY + totalHeight), 
                                    dynHpColor, 2.0f, ImDrawFlags_RoundCornersBottomRight);
            }

            } else if (sInt["#hp"] == 1) {
            
                        // Design: Slim bar sa kaliwa or kanan ng main box
            float barThickness = 2.5f;
            float barOffset = 5.0f;
            ImVec2 vStart(x - barOffset - barThickness, y);
            ImVec2 vEnd(x - barOffset, y + h);

            // Background / Shadow
            draw->AddRectFilled(vStart, vEnd, IM_COL32(0, 0, 0, 180), 1.0f);
            
            // Vertical Fill (Upward progress)
            if (hpPct > 0.0f) {
                float currentHpHeight = h * hpPct;
                ImU32 dynHpColor = IM_COL32(255 - (255 * hpPct), 255 * hpPct, 50, 255);
                draw->AddRectFilled(ImVec2(vStart.x, vEnd.y - currentHpHeight), vEnd, dynHpColor, 1.0f);
            }
            
            } else if (sInt["#hp"] == 2) {

                float barThickness = 2.5f;
                float barOffset = 5.0f;
                // Calculation: x + w (box width) + offset
                ImVec2 vStart(x + w + barOffset, y);
                ImVec2 vEnd(x + w + barOffset + barThickness, y + h);
        
                if (hpPct > 0.0f) {
                draw->AddRectFilled(vStart, vEnd, IM_COL32(0, 0, 0, 180), 1.0f); // Shadow
                float currentHpHeight = h * hpPct;
                
                draw->AddRectFilled(ImVec2(vStart.x, vEnd.y - currentHpHeight), vEnd, dynHpColor, 1.0f);
                }
            }
            
            
            // --- POINTER ARROW (Sa ilalim ng Tag) ---
            draw->AddTriangleFilled(ImVec2(centerX - 5, startY + totalHeight), 
                                    ImVec2(centerX + 5, startY + totalHeight), 
                                    ImVec2(centerX, startY + totalHeight + 5), 
                                    themeColor);
        }



        // 4. LINE
       if (sInt["#line"] == 0) {
    // [0] TOP CENTER LINE (Yung dati mo)
    draw->AddLine(ImVec2(sWidth / 2, 50), ImVec2(rootSc.x, y), themeColor, 1.0f);

} else if (sInt["#line"] == 1) {
    // [1] BOTTOM CENTER LINE (Standard Mobile Style)
    // Mula sa ibaba ng screen papunta sa paa (root) ng enemy
    // Mas malinis ito dahil hindi humaharang sa paningin sa taas
    draw->AddLine(ImVec2(sWidth / 2, sHeight), ImVec2(rootSc.x, rootSc.y), themeColor, 1.0f);
    
    // Optional: Maliit na glow sa pinagmumulan ng line
    draw->AddCircleFilled(ImVec2(sWidth / 2, sHeight), 3.0f, themeColor);

} else if (sInt["#line"] == 2) {
    // [2] CROSSHAIR CENTER LINE (Focus Style)
    // Mula sa gitna mismo ng screen papunta sa gitna ng enemy box
    // Ginagamit ito para malaman kung gaano kalayo ang aim mo sa target (FOV check)
    float midX = sWidth / 2.0f;
    float midY = sHeight / 2.0f;
    
    // Ginawa nating mas manipis (0.5f) para hindi distracting sa aim
    draw->AddLine(ImVec2(midX, midY), ImVec2(x + w / 2, y + h / 2), themeColor, 0.8f);
}

        
              if (sInt["Modify Hitbox"] != 0 || sBool["Normal Hitbox"]) {
    static uintptr_t offColliderList = getOffset("AttackableTarget", "Fields", "m_AvatarColliderList");
    auto AvatarCollider = *(List<uintptr_t> **)((uintptr_t)pawn + offColliderList);
    
    if (Tools::IsPtrValid(AvatarCollider)) {
        int collSize = AvatarCollider->getSize();
        auto items = AvatarCollider->getItems();
        
        if (Tools::IsPtrValid(items) && collSize > 0 && collSize < 50) {
            for (int q = 0; q < collSize; q++) {
                uintptr_t AvaC = items[q];
                if (!Tools::IsPtrValid((void *)AvaC)) continue;
                
                // Pointers for Type and Size
                int* addrType = (int*)(AvaC + 0x20);
                float* addrSize = (float*)(AvaC + 0x14);

                // Optimization: I-update lang kung magkaiba ang value sa settings
                int targetType = (sInt["Modify Hitbox"] == 1) ? 1 : 12; // 1=Box, 12=Sphere
                if (*addrType != targetType) *addrType = targetType;
                
                float targetSize = sFloat["Increase++"];
                if (*addrSize != targetSize) *addrSize = targetSize;
            }
        }
    }
}


if (sBool["Auto Fire 0 Cd"]) {
    static uintptr_t offAutoAim = getOffset("Weapon", "Fields", "m_AutoAssistAimRatesAiming");
    static uintptr_t offLockTime = getOffset("Weapon", "Fields", "m_AutoLockTime");
    
    auto gweapons = (uintptr_t (*)(uintptr_t)) get_CurrentWeapon;
    if (Tools::IsPtrValid((void *)gweapons)) {
        uintptr_t currentW = gweapons((uintptr_t)local); // 'local' is your LocalPawn pointer
        if (Tools::IsPtrValid((void *)currentW)) {
            
            // Bypass cooldowns/lock timers
            float* ratePtr = (float*)(currentW + offAutoAim);
            float* lockPtr = (float*)(currentW + offLockTime);
            
            if (Tools::IsPtrValid(ratePtr)) *ratePtr = 0.0f;
            if (Tools::IsPtrValid(lockPtr)) *lockPtr = 0.0f;
        }
    }
}

        
    }

    // --- UNIQUE COUNTER UI ---
    if (sBool["Esp Count"]) {
        char countBuf[64];
        sprintf(countBuf, "E: %d  |  B: %d", totalEnemies, totalBots);
        ImVec2 cSize = ImGui::CalcTextSize(countBuf);
        
        float bgW = cSize.x + 30;
        draw->AddRectFilled(ImVec2(sWidth/2 - bgW/2, 20), ImVec2(sWidth/2 + bgW/2, 55), colorShadow, 10.0f);
        draw->AddRect(ImVec2(sWidth/2 - bgW/2, 20), ImVec2(sWidth/2 + bgW/2, 55), colorEnemy, 10.0f, 0, 1.5f);
        draw->AddText(NULL, 16.0f, ImVec2(sWidth/2 - cSize.x/2, 28), colorText, countBuf);
    }
    
    
    
}

*/

        
        


uintptr_t PickTarget(int mode) {
    uintptr_t result = 0;
    float MaxDist = std::numeric_limits<float>::infinity();

    auto match = GamePlay::get_MatchGame();
    if (!Tools::IsPtrValid(match)) return 0;
        
    auto EnemyPawns = match->enemyPawn();
    if (!Tools::IsPtrValid(EnemyPawns) || EnemyPawns->getSize() <= 0) return 0;

    Pawn** pawns = (Pawn**)EnemyPawns->getItems();
    if (!Tools::IsPtrValid(pawns)) return 0;

    auto local = GamePlay::get_LocalPawn();
    if (!Tools::IsPtrValid(local)) return 0;

    Vector3 MyPos{0, 0, 0};
    auto localMesh = *(Transform**)(local + Class_Pawn_m_Mesh);
    if (Tools::IsPtrValid(localMesh)) {
        MyPos = localMesh->get_position();
    }

    // [OPTIMIZATION] Kumuha ng mabilisang kopya ng visibility cache para hindi magka-deadlock sa main loop
    std::unordered_map<uintptr_t, bool> localVisibilityCache;
    {
        std::lock_guard<std::mutex> lock(g_CacheMutex);
        localVisibilityCache = g_PawnVisibilityCache;
    }
    
    int size = EnemyPawns->getSize();
    int w = Set_Width / 2;
    int h = Set_Height / 2;
    int rad = sInt["fov"];

    for (int i = 0; i < size; i++) {
        Pawn* pawn = pawns[i];
        if (!Tools::IsPtrValid(pawn) || pawn == local) continue;
        
        uintptr_t pawnAddr = (uintptr_t)pawn;

        // [OPTIMIZATION] O(1) Visibility lookup (Wala nang nested loop!)
        if (sBool["VISCHECKAIMING"]) {
            auto it = localVisibilityCache.find(pawnAddr);
            bool isVisible = (it != localVisibilityCache.end()) ? it->second : false;
            if (!isVisible) continue;
        }
        
        bool alive = *(bool*)(pawnAddr + Class_Pawn_m_IsAlive);
        if (!alive) continue;

        Transform* headBone = *(Transform**)(pawnAddr + Class_Pawn_m_HeadBone);
        Transform* mesh = *(Transform**)(pawnAddr + Class_Pawn_m_Mesh);
        if (!Tools::IsPtrValid(headBone) || !Tools::IsPtrValid(mesh)) continue;

        Vector3 head = headBone->get_position();
        Vector3 root = mesh->get_position();

        if (mode == 1) { // Distance Mode
            float Distance = Vector3::Distance(MyPos, root);
            if (Distance < MaxDist) {
                MaxDist = Distance;
                result = pawnAddr;
            }
        }
        else if (mode == 2) { // FOV / Crosshair Mode
            Vector3 headSc = WorldToScreenPoint(head);
            if (headSc.z <= 0) continue;

            int dx = (int)headSc.x - w;
            int dy = (int)headSc.y - h;

            bool inside = !rad ? true : (dx * dx + dy * dy) <= (rad * rad);
            if (!inside) continue;

            float DistScreen = sqrtf((float)(dx * dx + dy * dy));
            if (DistScreen < MaxDist) {
                MaxDist = DistScreen;
                result = pawnAddr;
            }
        }
    }
    return result;
}

static const int kBulletCount = 3; // SpreadTarget: bullets fanned across top targets

// Multi-target pick (ported from shadow): nearest-N by distance or screen-space.
std::vector<uintptr_t> PickMultiTargets(int mode, float fovRadius, int maxTargets) {
    std::vector<uintptr_t> result;

    auto match = GamePlay::get_MatchGame();
    if (!Tools::IsPtrValid(match)) return result;

    auto local = GamePlay::get_LocalPawn();
    if (!Tools::IsPtrValid(local)) return result;

    auto EnemyPawns = match->enemyPawn();
    if (!Tools::IsPtrValid(EnemyPawns) || EnemyPawns->getSize() <= 0) return result;

    Pawn** pawns = (Pawn**)EnemyPawns->getItems();
    if (!Tools::IsPtrValid(pawns)) return result;

    Vector3 MyPos{0, 0, 0};
    auto localMesh = *(Transform**)(local + Class_Pawn_m_Mesh);
    if (Tools::IsPtrValid(localMesh)) {
        MyPos = localMesh->get_position();
    }

    int size = EnemyPawns->getSize();
    if (size > 128) size = 128; // match-transition guard: stale lists die here
    int w = Set_Width / 2;
    int h = Set_Height / 2;

    struct TargetData { uintptr_t addr; float metric; };
    std::vector<TargetData> validTargets;

    for (int i = 0; i < size; i++) {
        Pawn* pawn = pawns[i];
        if (!Tools::IsPtrValid(pawn) || pawn == local) continue;

        uintptr_t pawnAddr = (uintptr_t)pawn;

        bool alive = *(bool*)(pawnAddr + Class_Pawn_m_IsAlive);
        if (!alive) continue;

        Transform* headBone = *(Transform**)(pawnAddr + Class_Pawn_m_HeadBone);
        Transform* mesh = *(Transform**)(pawnAddr + Class_Pawn_m_Mesh);
        if (!Tools::IsPtrValid(headBone) || !Tools::IsPtrValid(mesh)) continue;

        Vector3 head = headBone->get_position();
        Vector3 root = mesh->get_position();

        if (mode == 1) {
            float Distance = Vector3::Distance(MyPos, root);
            validTargets.push_back({pawnAddr, Distance});
        } else if (mode == 2) {
            Vector3 headSc = WorldToScreenPoint(head);
            if (headSc.z <= 0) continue;

            int dx = (int)headSc.x - w;
            int dy = (int)headSc.y - h;

            bool inside = (fovRadius <= 0.0f) ? true : ((dx * dx + dy * dy) <= (fovRadius * fovRadius));
            if (!inside) continue;

            float DistScreen = sqrtf((float)(dx * dx + dy * dy));
            validTargets.push_back({pawnAddr, DistScreen});
        }
    }

    std::sort(validTargets.begin(), validTargets.end(), [](const TargetData& a, const TargetData& b) {
        return a.metric < b.metric;
    });

    for (size_t i = 0; i < validTargets.size() && i < (size_t)maxTargets; i++) {
        result.push_back(validTargets[i].addr);
    }

    return result;
}

// Resolve (start,dir) for one target. TeleportBullet=true: spawn the bullet
// right at the target (wallshot) instead of from the muzzle.
static inline Vector3 BulletCamPos() {
    auto main = Camera::get_main();
    if (!Tools::IsPtrValid((void*)main)) return Vector3{0, 0, 0};
    auto mainView = ((Component *)main)->get_transform();
    if (!Tools::IsPtrValid((void*)mainView)) return Vector3{0, 0, 0};
    return mainView->get_position();
}
static inline bool BulletAimParams(uintptr_t Target, Vector3 camPos, Vector3 startPos, Vector3* outStart, Vector3* outDir) {
    auto m_HeadBone2 = *(Transform **)(Target + Class_Pawn_m_HeadBone);
    if (!Tools::IsPtrValid((void*)m_HeadBone2)) return false;
    Vector3 targetPos = m_HeadBone2->get_position();
    if (sInt["#TARG"] == 1) targetPos.y -= 0.2f;
    else if (sInt["#TARG"] == 2) targetPos.y -= 0.4f;
    Vector3 bStart = startPos;
    if (sBool["TeleportBullet"]) {
        Vector3 n = targetPos - camPos;
        float len = sqrtf(n.x * n.x + n.y * n.y + n.z * n.z);
        if (len > 0.001f) { n.x /= len; n.y /= len; n.z /= len; bStart = targetPos - n * 0.5f; }
    }
    *outStart = bStart;
    *outDir = targetPos - camPos;
    return true;
}

// --- HELPER FUNCTION PARA SA TRIGGER CHECK ---
inline bool IsTriggerReady(uintptr_t localPawn) {
    if (sInt["#TRIG"] == 1) {
        auto Pawn_get_IsFiring = (bool (*)(uintptr_t))(Class_Pawn_get_IsFiring);
        return Pawn_get_IsFiring ? Pawn_get_IsFiring(localPawn) : true;
    } else if (sInt["#TRIG"] == 2) {
        auto Pawn_IsAiming = (bool (*)(uintptr_t))(Class_Pawn_IsAiming);
        return Pawn_IsAiming ? Pawn_IsAiming(localPawn) : true;
    }
    return true; // Default trigger state (Always On)
}

void (*oWeaponFireComponent_Instant_CreateBulletLine)(uintptr_t thiz, Vector3 startPos, Vector3 dir, bool isDualFire);
void WeaponFireComponent_Instant_CreateBulletLine(uintptr_t thiz, Vector3 startPos, Vector3 dir, bool isDualFire) {
    if (!oWeaponFireComponent_Instant_CreateBulletLine) return; // v6: never call a null orig
    { static bool fired = false; if (!fired) { fired = true; LogToFile("FIRE CreateBulletLine (weapon fired in match)"); } }
    if (sBool["Bullet"]) {
        auto matchGame = GamePlay::get_MatchGame();
        auto localPawn = GamePlay::get_LocalPawn();

        if (Tools::IsPtrValid((void*)matchGame) && Tools::IsPtrValid((void*)localPawn)) {
            if (IsTriggerReady((uintptr_t)localPawn)) {
                int mode = (sInt["#DIST"] == 0) ? 1 : 2;
                Vector3 camPos = BulletCamPos();

                if (sBool["SpreadTarget"]) {
                    float bulletFov = (sInt["#DIST"] == 1) ? (float)sInt["fov"] : 0.0f;
                    std::vector<uintptr_t> targets = PickMultiTargets(mode, bulletFov, kBulletCount);
                    if (!targets.empty()) {
                        for (int i = 0; i < kBulletCount; i++) {
                            uintptr_t Target = (i < (int)targets.size()) ? targets[i] : targets.back();
                            Vector3 bStart = startPos, bDir = dir;
                            if (!BulletAimParams(Target, camPos, startPos, &bStart, &bDir)) continue;
                            oWeaponFireComponent_Instant_CreateBulletLine(thiz, bStart, bDir, isDualFire);
                        }
                        return;
                    }
                } else {
                    uintptr_t Target = PickTarget(mode);

                    if (Target) {
                        Vector3 bStart = startPos, bDir = dir;
                        if (BulletAimParams(Target, camPos, startPos, &bStart, &bDir)) {
                            dir = bDir; startPos = bStart;
                        }
                    }
                }
            }
        }
    }
    return oWeaponFireComponent_Instant_CreateBulletLine(thiz, startPos, dir, isDualFire);
}

void (*oWeaponFireComponent_Instant_CreateBulletProjectile)(void* thiz, Vector3 startPos, Vector3 dir, void* weaponImpact, int itemID, int flySmokeAssetID, bool enableVirtualStartPos, Vector3 virtualStartPos);
void WeaponFireComponent_Instant_CreateBulletProjectile(void* thiz, Vector3 startPos, Vector3 dir, void* weaponImpact, int itemID, int flySmokeAssetID, bool enableVirtualStartPos, Vector3 virtualStartPos) {
    if (!oWeaponFireComponent_Instant_CreateBulletProjectile) return; // v6: never call a null orig
    { static bool fired = false; if (!fired) { fired = true; LogToFile("FIRE CreateBulletProjectile"); } }
    if (sBool["Bullet"]) {
        auto matchGame = GamePlay::get_MatchGame();
        auto localPawn = GamePlay::get_LocalPawn();

        if (Tools::IsPtrValid((void*)matchGame) && Tools::IsPtrValid((void*)localPawn)) {
            if (IsTriggerReady((uintptr_t)localPawn)) {
                int mode = (sInt["#DIST"] == 0) ? 1 : 2;
                Vector3 camPos = BulletCamPos();

                if (sBool["SpreadTarget"]) {
                    float bulletFov = (sInt["#DIST"] == 1) ? (float)sInt["fov"] : 0.0f;
                    std::vector<uintptr_t> targets = PickMultiTargets(mode, bulletFov, kBulletCount);
                    if (!targets.empty()) {
                        for (int i = 0; i < kBulletCount; i++) {
                            uintptr_t Target = (i < (int)targets.size()) ? targets[i] : targets.back();
                            Vector3 bStart = startPos, bDir = dir;
                            if (!BulletAimParams(Target, camPos, startPos, &bStart, &bDir)) continue;
                            oWeaponFireComponent_Instant_CreateBulletProjectile(
                                thiz, bStart, bDir, weaponImpact, itemID,
                                flySmokeAssetID, enableVirtualStartPos, virtualStartPos);
                        }
                        return;
                    }
                } else {
                    uintptr_t Target = PickTarget(mode);

                    if (Target) {
                        Vector3 bStart = startPos, bDir = dir;
                        if (BulletAimParams(Target, camPos, startPos, &bStart, &bDir)) {
                            dir = bDir; startPos = bStart;
                        }
                    }
                }
            }
        }
    }
    return oWeaponFireComponent_Instant_CreateBulletProjectile(thiz, startPos, dir, weaponImpact, itemID, flySmokeAssetID, enableVirtualStartPos, virtualStartPos);
}

void (*oset_AimRotation)(void *thiz, Quaternion value);
void hset_AimRotation(void *thiz, Quaternion value) {
    if (!oset_AimRotation) return; // v6: never call a null orig
    { static bool fired = false; if (!fired) { fired = true; LogToFile("FIRE set_AimRotation"); } }
    if (sBool["Aimbot"]) {
        auto matchGame = GamePlay::get_MatchGame();
        auto localPawn = GamePlay::get_LocalPawn();

        if (Tools::IsPtrValid((void*)matchGame) && Tools::IsPtrValid((void*)localPawn) && thiz == (void*)localPawn) {
            if (IsTriggerReady((uintptr_t)localPawn)) {
                uintptr_t Target = PickTarget((sInt["#DIST"] == 0) ? 1 : 2);

                if (Target) {
                    auto m_HeadBone2 = *(Transform **)(Target + Class_Pawn_m_HeadBone);
                    if (Tools::IsPtrValid((void*)m_HeadBone2)) {
                        Vector3 targetPos = m_HeadBone2->get_position();

                        if (sInt["#TARG"] == 1) targetPos.y -= 0.2f;
                        else if (sInt["#TARG"] == 2) targetPos.y -= 0.4f;

                        auto mainCam = Camera::get_main();
                        if (mainCam) {
                            auto mainView = ((Component *)mainCam)->get_transform();
                            if (mainView) {
                                Vector3 currentPos = mainView->get_position();
                                Vector3 dir = targetPos - currentPos;

                                Quaternion targetRotation = Quaternion::LookRotation(dir, Vector3::Up());

                                float smoothFactor = sFloat["smootaim"];
                                if (smoothFactor <= 0.0f || smoothFactor > 1.0f) smoothFactor = 1.0f;

                                Quaternion smoothRotation = Quaternion::Slerp(value, targetRotation, smoothFactor);
                                return oset_AimRotation(thiz, smoothRotation);                            }
                        }
                    }
                }
            }
        }
    }
    return oset_AimRotation(thiz, value);
}







// Bullet/aim hook installer (v6). Installs ONLY the 3 hooks this file defines.
// Every hook body is sBool-gated (OFF = pure pass-through) + orig-null
// guarded. RVA-checked: a missing offset skips instead of hooking lib base.
// Called once from runhookonce.
inline void HookingLIB_BulletAim() {
    { uintptr_t _rva = getOffset("WeaponFireComponent_Instant", "Methods", "CreateBulletLine");
      LogToFile("HOOK-TRY WFC_Instant.CreateBulletLine rva=0x%llx", (unsigned long long)_rva);
      if (_rva) { SAFE_HOOK(getAbsoluteAddress("libunity.so", _rva), WeaponFireComponent_Instant_CreateBulletLine, oWeaponFireComponent_Instant_CreateBulletLine); }
      else { LogToFile("SKIP CreateBulletLine hook (missing offset)"); } }
    { uintptr_t _rva = getOffset("WeaponFireComponent_Instant", "Methods", "CreateBulletProjectile");
      LogToFile("HOOK-TRY WFC_Instant.CreateBulletProjectile rva=0x%llx", (unsigned long long)_rva);
      if (_rva) { SAFE_HOOK(getAbsoluteAddress("libunity.so", _rva), WeaponFireComponent_Instant_CreateBulletProjectile, oWeaponFireComponent_Instant_CreateBulletProjectile); }
      else { LogToFile("SKIP CreateBulletProjectile hook (missing offset)"); } }
    { uintptr_t _rva = getOffset("Pawn", "Methods", "set_AimRotation");
      LogToFile("HOOK-TRY Pawn.set_AimRotation rva=0x%llx", (unsigned long long)_rva);
      if (_rva) { SAFE_HOOK(getAbsoluteAddress("libunity.so", _rva), hset_AimRotation, oset_AimRotation); }
      else { LogToFile("SKIP set_AimRotation hook (missing offset)"); } }
}

#pragma clang diagnostic pop
