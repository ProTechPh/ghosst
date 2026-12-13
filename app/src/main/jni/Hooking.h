
    HOOK_INSTANCE(Item2InventoryAddress, itemInventoryInstance)
    HOOK_INSTANCE(ItemResourceAddress, itemResourceConfigInstance)
    HOOK_INSTANCE(WeaponConfAddress, weaponConfInstance)
    HOOK_INSTANCE(WeaponConfExtraAddress, weaponExtraInstance)
    HOOK_INSTANCE(WeaponFireEffectAddress, weaponFireEffectInstance)
    HOOK_INSTANCE(WeaponAssetGroupAddress, weaponAssetGroupInstance)
    HOOK_INSTANCE(WeaponSkinAddress, weaponSkinConfigInstance)
    HOOK_INSTANCE(WeaponPartAssetGroupConfig, weaponPartAssetGroupConfig)
    HOOK_INSTANCE(GunFlameItemConfConfig, GunFlameItemConfInstance)
    HOOK_INSTANCE(MythicArmorConfigAddress, mythicArmorInstance)
    HOOK_INSTANCE(MythicSightConfigAddress, mythicSightInstance)
    HOOK_INSTANCE(CharacterModelAddress, CharacterModelConfigInstance)
    HOOK_INSTANCE(RoleConfAddress, RoleConfConfigInstance)
    HOOK_INSTANCE(RoleSkinAddress, RoleSkinConfigInstance)
    HOOK_INSTANCE(RolePackConfAddress, RolePackConfConfigInstance)
    HOOK_INSTANCE(BRDeadboxSkinAddress, BRDeadboxSkinConfigInstance)
    HOOK_INSTANCE(BRDropPlaneSkinAddress, BRDropPlaneSkinConfigInstance)
    HOOK_INSTANCE(KillEffectItemConfConfigAddress, killEffectItemInstance)
    HOOK_INSTANCE(LethalAndTacticalAddress, LethalandTacticalInstance)
    HOOK_INSTANCE(RoleBaseCharacterAddress, RoleBaseCharacterInstance)
    HOOK_INSTANCE(WeaponCamoAddress, WeaponCamoInstance)
    HOOK_INSTANCE(ExecutionConfConfigAddress, ExecutionConfConfigInstance)
    HOOK_INSTANCE(VehicleSkinConfAddress, VehicleSkinConfInstance)

int (*oset_CurFrameRateLevel)(void *thiz, int a, int b);
int hset_CurFrameRateLevel(void *thiz, int a, int b) {
    if (thiz != NULL) {
       if (sInt["#AdjustFps"] != 0) {
           switch (sInt["#AdjustFps"]) {
               case 0: return oset_CurFrameRateLevel(thiz, a, b); break;
               case 1: return 60; break;
               case 2: return 90; break;
               case 3: return 120; break;
               case 5: return 144; break;
               case 6: return 200; break;
               case 7: return 500; break;
               case 8: return 1000; break;
           }
       }
    }
    return oset_CurFrameRateLevel(thiz, a, b);
}

float (*orig_GetAssitAimSpeed)(void* _this, void* assistCentorPos, float assistDis, float dis, float angle, bool isPVE, bool gamepadInput);
float hk_SmoothAim(void* _this, void* assistCentorPos, float assistDis, float dis, float angle, bool isPVE, bool gamepadInput) {
    if (_this != NULL) {
    if (sBool["SMBOOT"]) {
    return (float) sInt["Aim Assist"];
    }
    }
    return orig_GetAssitAimSpeed(_this, assistCentorPos, assistDis, dis, angle, isPVE, gamepadInput);
}

Vector2 (*oGetFireRadius)(void *thiz, float dis, bool gamepadInput);
Vector2 hGetFireRadius(void *thiz, float dis, bool gamepadInput) {
    if (thiz != NULL && sBool["SMBOOT"]) {
        auto get_MatchGame = GamePlay::get_MatchGame();
        if (Tools::IsPtrValid((void *) get_MatchGame)) {

                auto LocalPawn = GamePlay::get_LocalPawn();
                if (LocalPawn) {

                Vector2 fire = oGetFireRadius(thiz, dis, gamepadInput);
                fire.x = sFloat["Aim Assist AdjusterX"];
                fire.y = sFloat["Aim Assist AdjusterX"];

                return fire;
          }}
    }
    return oGetFireRadius(thiz, dis, gamepadInput);
}

Vector2 (*oGetFireRadius_Normal)(void *thiz, float dis);
Vector2 hGetFireRadius_Normal(void *thiz, float dis) {
    if (thiz != NULL && sBool["SMBOOT"]) {

        auto get_MatchGame = GamePlay::get_MatchGame();
        if (Tools::IsPtrValid((void *) get_MatchGame)) {

                auto LocalPawn = GamePlay::get_LocalPawn();
                if (LocalPawn) {

                Vector2 fire = oGetFireRadius_Normal(thiz, dis);
                fire.x = sFloat["Aim Assist AdjusterX"];
                fire.y = sFloat["Aim Assist AdjusterX"];

                return fire;
          }}}

    return oGetFireRadius_Normal(thiz, dis);
}

int (*oGetMaxSupportedFrameRateLevel)(void *ins, int val);
int hGetMaxSupportedFrameRateLevel(void *ins, int val) {
    if (ins != NULL) {

        return 8;
    }
    return oGetMaxSupportedFrameRateLevel(ins, val);
}

int (*oGetMaxSupportedFrameRateLevelForDevice)(void *ins);
int hGetMaxSupportedFrameRateLevelForDevice(void *ins) {
    if (ins != NULL) {
        return 8;
    }
    return oGetMaxSupportedFrameRateLevelForDevice(ins);
}

bool (*oIsVeryHighEndDevice)(void *ins);
bool hIsVeryHighEndDevice(void *ins) {
    if (ins != NULL) {
        return true;
    }
    return oIsVeryHighEndDevice(ins);
}

bool (*oIsSupermeDefaultVeryHighDevice_Android)(void *ins);
bool hIsSupermeDefaultVeryHighDevice_Android(void *ins) {
    if (ins != NULL) {
        return true;
        }
    return oIsSupermeDefaultVeryHighDevice_Android(ins);
}

#include <mutex>
#include <unordered_map>
#include <vector>

struct playF {
    int weaponid;
    uint64_t feedbackSound;
    void* bgName;
    void* frontSpName;
    int effectID;
};

struct callingC {
    int weaponid;
    Color nameColor;
    int eventID;
    uint64_t cardID;
    int playerLevel;
    int ladderLevel;
    int boardItemID;
};

struct msgcell {
    Color color;
    int weaponskinid;
};

std::mutex dataMutex;

std::unordered_map<int, int> applykilleffects;
std::map<int, int> applyfireeffects;
std::vector<playF> playFeedbackData;
std::unordered_map<int, playF> fbData;
std::unordered_map<int, int> playfbdata;
std::vector<callingC> callCardDataVec;
std::unordered_map<int, callingC> callCardData;
std::unordered_map<int, int> savedID;
std::unordered_map<int, msgcell> msgcelldata;

inline bool FxIdOK(int id) { return id > 0 && id < 2000000000; }
inline bool SkinWidOK(int id) { return id > 10000000 && id < 99999999; }
std::atomic<int> g_LastAppliedBase{0};
std::unordered_map<int, int> activeKillEffects;
std::mutex g_ActiveKillFxMutex;
std::unordered_map<int, int> g_KillFxStore;
std::mutex g_KillFxMutex;

int (*oGetCurrentWeaponKillEffect)(void *thiz);
int (*oGetCurrentWeaponFireEffect)(void *thiz);
bool (*oPlayFeedBack)(void *thiz, String* iconName, String* feedbackName, uint64_t feedbackSound, int levelUpFeedback, bool isCheckPending, void* bgName, void* frontSpName, int effectID, int difficulty);
void (*oShowDemoAnim)(void *thiz, String* iconName, String* feedbackName, uint64_t feedbackSound, int levelUpFeedback, bool isCheckPending, void* bgName, void* frontSpName, int effectID);
void (*oSetCardInfo)(void* thiz, uint32_t playerID, Color nameColor, int eventID, int killBoardItemID);
void (*oShowCallingCard)(void* thiz, String* playerName, Color nameColor, int eventID, uint64_t cardID, int playerLevel, int ladderLevel, int boardItemID);
void (*oKillMessageCell)(void *thiz, void* killmessagedate);

void (*oFeedBackItemInit)(void* thiz, String* bgName, String* frontSpName, String* iconName, String* feedbackName, uint64_t iSoundID, int levelUp, int effectID);
void hFeedBackItemInit(void* thiz, String* bgName, String* frontSpName, String* iconName, String* feedbackName, uint64_t iSoundID, int levelUp, int effectID) {

    if (oFeedBackItemInit) oFeedBackItemInit(thiz, bgName, frontSpName, iconName, feedbackName, iSoundID, levelUp, effectID);
}
void* (*oGetFeedbackItem)(void *thiz, int levelUpFeedBack);
void* hGetFeedbackItem(void *thiz, int levelUpFeedBack) {

    if (oGetFeedbackItem) return oGetFeedbackItem(thiz, levelUpFeedBack);
    return nullptr;
}
void (*oFeedBackItemLoadEffect)(void* thiz, int effectID);
void hFeedBackItemLoadEffect(void* thiz, int effectID) {

    if (oFeedBackItemLoadEffect) oFeedBackItemLoadEffect(thiz, effectID);
}
void (*oFeedBackItemOnLoadEffectFinish)(void* thiz, int assetID, void* userdata, bool isSucc);
void hFeedBackItemOnLoadEffectFinish(void* thiz, int assetID, void* userdata, bool isSucc) {

    if (oFeedBackItemOnLoadEffectFinish) oFeedBackItemOnLoadEffectFinish(thiz, assetID, userdata, isSucc);
}
void (*oFeedBackItemPlay)(void* thiz);
void hFeedBackItemPlay(void* thiz) {

    if (oFeedBackItemPlay) oFeedBackItemPlay(thiz);
}

int hGetCurrentWeaponFireEffect(void *thiz) {

    if (!oGetCurrentWeaponFireEffect) return 0;

    if (thiz != nullptr && !sBool["killbullettrace"] &&
        (sBool["RandomKillEffect"] || !fireAll.empty() || !killAll.empty() ||
         !applyfireeffects.empty() || (!itemData.empty() && loadskinhack))) {
        auto match = GamePlay::get_MatchGame();
        if (Tools::IsPtrValid((void *) match)) {
            uintptr_t local = (uintptr_t) GamePlay::get_LocalPawn();
            if (Tools::IsPtrValid((void *) local)) {

               auto playerinfos = *(uintptr_t*) (local + Class_Pawn_m_PlayerInfo);
                if (Tools::IsPtrValid((void *) playerinfos)) {
                    auto enemycount = *(int *) (playerinfos + 0x310);

                    static int lastEnemyCount = 0;
                    static int currentRandomEffect = 0;

                    if (sBool["RandomKillEffect"] && !fireAll.empty()) {
                         if (enemycount != lastEnemyCount) {
                            auto it = fireAll.begin();
                            std::advance(it, rand() % fireAll.size());
                            currentRandomEffect = *it;
                            lastEnemyCount = enemycount;
                        }
                        if (currentRandomEffect != 0) {
                            return currentRandomEffect;
                        }
                    }

                auto weapon1 = (uintptr_t (*)(uintptr_t)) (get_CurrentWeapon);
                if (weapon1) {
                    uintptr_t weaponfinal = weapon1(local);
                    if (Tools::IsPtrValid((void*)weaponfinal)) {

                        auto GetWeaponId2 = (int (*)(uintptr_t)) (GetWeaponId);
                        if (GetWeaponId2) {
                            int weaponid = GetWeaponId2(weaponfinal);

                            std::lock_guard<std::mutex> lock(dataMutex);

                            if (!itemData.empty() && loadskinhack) {
                                for (const auto& getitem : itemData) {

                                    if (xBool[getitem.itemName]) {
                                        for (int id : getitem.Item2Inventory) {
                                            if (weaponid == id) {

                                                int newFireEffect = getitem.WeaponAsset[1];
                                                if (newFireEffect == 0) continue;
                                                applyfireeffects[weaponid] = newFireEffect;
                                                return newFireEffect;
                                            }
                                        }
                                    }
                                }
                            }

                            auto it = applyfireeffects.find(weaponid);
                            if (it != applyfireeffects.end()) return it->second;
                        }
                    }
                }
            }
        }
    }
}
    return oGetCurrentWeaponFireEffect(thiz);
}

int killiconSp = 0;

int (*oGetWeaponIdforKFX)(void *thiz) = nullptr;
int hGetWeaponIdforKFX(void *thiz) {
    int result = 0;
    if (thiz != NULL) {
        try {
            Pawn *local = GamePlay::get_LocalPawn();
            if (Tools::IsPtrValid((void*)local)) {
                auto weapon1 = (uintptr_t (*)(uintptr_t))(get_CurrentWeapon);
                uintptr_t currentweapon = 0;
                if (weapon1 && Tools::IsPtrValid((void*)weapon1)) currentweapon = weapon1((uintptr_t)local);
                if (Tools::IsPtrValid((void*)currentweapon) && oGetWeaponIdforKFX) {
                    result = oGetWeaponIdforKFX((void*)currentweapon);
                    if (FxIdOK(result)) {
                        try { g_LastAppliedBase.store(result); } catch (...) {}
                    } else result = 0;
                }
            }
        } catch (...) { result = 0; }
    }
    if (result == 0) {
        if (oGetWeaponIdforKFX) return oGetWeaponIdforKFX(thiz);
        return 0;
    }
    return result;
}

inline int ProbeWeaponId() {
    int probeID = 0;
    try {
        Pawn *lp = GamePlay::get_LocalPawn();
        if (Tools::IsPtrValid((void*)lp)) {
            auto weapon1 = (uintptr_t (*)(uintptr_t))(get_CurrentWeapon);
            if (weapon1 && Tools::IsPtrValid((void*)weapon1)) {
                uintptr_t cw = weapon1((uintptr_t)lp);
                if (Tools::IsPtrValid((void*)cw) && oGetWeaponIdforKFX)
                    probeID = oGetWeaponIdforKFX((void*)cw);
            }
        }
    } catch (...) { probeID = 0; }
    if (!SkinWidOK(probeID)) { try { probeID = g_LastAppliedBase.load(); } catch (...) {} }
    if (!SkinWidOK(probeID)) { try { probeID = m_WeaponID.load(); } catch (...) {} }
    return SkinWidOK(probeID) ? probeID : 0;
}

int hGetCurrentWeaponKillEffect(void *thiz) {

    if (!oGetCurrentWeaponKillEffect) return 0;
    int probeID = ProbeWeaponId();
    if (!SkinWidOK(probeID)) {
        return oGetCurrentWeaponKillEffect ? oGetCurrentWeaponKillEffect(thiz) : 0;
    }
    try {
        std::lock_guard<std::mutex> al(g_ActiveKillFxMutex);
        auto it = activeKillEffects.find(probeID);
        if (it != activeKillEffects.end() && SkinWidOK(it->second)) return it->second;
    } catch (...) {}
    try {
        std::lock_guard<std::mutex> kl(g_KillFxMutex);
        auto it = g_KillFxStore.find(probeID);
        if (it != g_KillFxStore.end() && SkinWidOK(it->second)) {
            int fx = it->second;
            try { std::lock_guard<std::mutex> al(g_ActiveKillFxMutex); activeKillEffects[probeID] = fx; } catch (...) {}
            return fx;
        }
    } catch (...) {}

    int enemycount = 0;
    try {
        Pawn *local = GamePlay::get_LocalPawn();
        if (Tools::IsPtrValid((void*)local)) {
            uintptr_t localAddr = (uintptr_t)local;
            auto playerinfos = *(uintptr_t*)(localAddr + Class_Pawn_m_PlayerInfo);
            if (Tools::IsPtrValid((void*)playerinfos) && Tools::IsPtrValid((void*)(playerinfos + 0x310))) {
                enemycount = *(int*)(playerinfos + 0x310);
                if (enemycount < 0 || enemycount > 100) enemycount = 0;
            }
        }
    } catch (...) {}
    int newEffect = 0;
    try {
        std::lock_guard<std::mutex> lock(xConfMutex);
        if (!xConfMap.empty()) {
            for (const auto& [name, getitem] : xConfMap) {
                auto bit = xBool.find(getitem.name);
                if (bit == xBool.end() || !bit->second) continue;
                if (probeID != getitem.base) continue;
                if (getitem.ColorID == 5) {
                    if (enemycount > 5)      newEffect = getitem.killEffect3;
                    else if (enemycount > 2) newEffect = getitem.killEffect2;
                    else                     newEffect = getitem.killEffect;
                } else {
                    newEffect = getitem.killEffect;
                }
                break;
            }
        }
    } catch (...) {}
    if (newEffect != 0) {
        killiconSp = newEffect;
        try { std::lock_guard<std::mutex> kl(g_KillFxMutex); g_KillFxStore[probeID] = newEffect; } catch (...) {}
        try { std::lock_guard<std::mutex> al(g_ActiveKillFxMutex); activeKillEffects[probeID] = newEffect; } catch (...) {}
        try { applykilleffects[probeID] = newEffect; } catch (...) {}
        return newEffect;
    }
    try {
        auto it = applykilleffects.find(probeID);
        if (it != applykilleffects.end() && it->second != 0) return it->second;
    } catch (...) {}
    return oGetCurrentWeaponKillEffect ? oGetCurrentWeaponKillEffect(thiz) : 0;
}

inline int ResolveLobbyWeaponId() {
    try {
        uintptr_t off = 0;
        try { auto oit = gOff.find("kbaseWeaponID"); if (oit != gOff.end()) off = oit->second; } catch (...) {}
        if (off == 0) return 0;
        std::vector<void*> snap;
        try { snap = LoadoutWeaponsweaponid.get_copy(); } catch (...) { return 0; }
        for (auto it = snap.rbegin(); it != snap.rend(); ++it) {
            void* lwc = *it;
            if (!Tools::IsPtrValid((void*)lwc)) continue;
            int wps = 0;
            try { wps = *(int*)((uintptr_t)lwc + off); } catch (...) { continue; }
            if (wps > 10000000 && wps < 99999999) return wps;
        }
    } catch (...) {}
    return 0;
}
inline int ReadLobbyWeaponId() {
    int wid = 0;
    try { wid = m_WeaponID.load(); } catch (...) {}
    if (wid == 0) {
        wid = ResolveLobbyWeaponId();
        if (wid != 0) { try { m_WeaponID.store(wid); } catch (...) {} }
    }
    return wid;
}

bool hPlayFeedBack(void *thiz, String* iconName, String* feedbackName, uint64_t feedbackSound, int levelUpFeedback, bool isCheckPending, void* bgName, void* frontSpName, int effectID, int difficulty) {

    if (!oPlayFeedBack) return false;

    if (thiz != nullptr && (!fbData.empty() || !playFeedbackData.empty())) {
        int weaponid = ProbeWeaponId();
        if (weaponid != 0) {
            std::lock_guard<std::mutex> lock(dataMutex);
            for (auto &pf : playFeedbackData) {
                if (pf.weaponid == weaponid) {
                    fbData[weaponid] = pf;
                    break;
                }
            }
            auto it = fbData.find(weaponid);
            if (it != fbData.end()) {
                feedbackSound = it->second.feedbackSound;
                { uint64_t _p = 0;
                  if (!it->second.bgName || UltraSafeRead((uintptr_t)it->second.bgName, _p)) bgName = it->second.bgName;
                  if (!it->second.frontSpName || UltraSafeRead((uintptr_t)it->second.frontSpName, _p)) frontSpName = it->second.frontSpName; }
                effectID = it->second.effectID;
                
            } else {
                static int fbMissN = 0;
                if (fbMissN < 8) {  }
                fbMissN++;
            }
        }
    }
    return oPlayFeedBack(thiz, iconName, feedbackName, feedbackSound, levelUpFeedback, isCheckPending, bgName, frontSpName, effectID, difficulty);
}

void hShowDemoAnim(void *thiz, String* iconName, String* feedbackName, uint64_t feedbackSound, int levelUpFeedback, bool isCheckPending, void* bgName, void* frontSpName, int effectID) {

    if (!oShowDemoAnim) return;
    if (thiz != nullptr) {
        int ls = 0;
        try { auto it = sBool.find("LoadAllSkin"); ls = (it != sBool.end() && it->second) ? 1 : 0; } catch (...) {}
        int wid = ReadLobbyWeaponId();
        { static int gn = 0; if (gn < 5) {  } gn++; }
        if (ls && wid != 0) {
            bool stored = false; size_t total = 0;
            try {
                std::lock_guard<std::mutex> lock(dataMutex);
                if (playfbdata.find(wid) == playfbdata.end()) {
                    playFeedbackData.push_back({ wid, feedbackSound, bgName, frontSpName, effectID });
                    playfbdata[wid] = wid;
                    stored = true;
                    try { ShowToastCenter(1); } catch (...) {}
                }
                total = playFeedbackData.size();
            } catch (...) {}
            if (stored) {  }
        }
    }
    oShowDemoAnim(thiz, iconName, feedbackName, feedbackSound, levelUpFeedback, isCheckPending, bgName, frontSpName, effectID);
}

void hSetCardInfo(void* thiz, uint32_t playerID, Color nameColor, int eventID, int killBoardItemID) {

    if (!oSetCardInfo) return;

    if (thiz != nullptr && (!callCardData.empty() || !callCardDataVec.empty())) {
        int weaponid = ProbeWeaponId();
        if (weaponid != 0) {
            std::lock_guard<std::mutex> lock(dataMutex);
            for (auto &cc : callCardDataVec) {
                if (cc.weaponid == weaponid) {
                    callCardData[weaponid] = cc;
                    break;
                }
            }
            auto it = callCardData.find(weaponid);
            if (it != callCardData.end()) {
                nameColor = it->second.nameColor;
                killBoardItemID = it->second.boardItemID;
                
            } else {
                static int ccMissN = 0;
                if (ccMissN < 8) {  }
                ccMissN++;
            }
        }
    }
    oSetCardInfo(thiz, playerID, nameColor, eventID, killBoardItemID);
}

void hShowCallingCard(void* thiz, String* playerName, Color nameColor, int eventID, uint64_t cardID, int playerLevel, int ladderLevel, int boardItemID) {

    if (!oShowCallingCard) return;
    if (thiz != nullptr) {
        int ls = 0;
        try { auto it = sBool.find("LoadAllSkin"); ls = (it != sBool.end() && it->second) ? 1 : 0; } catch (...) {}
        int wid = ReadLobbyWeaponId();
        { static int gn = 0; if (gn < 5) {  } gn++; }
        if (ls && wid != 0) {
            bool stored = false; size_t total = 0;
            try {
                std::lock_guard<std::mutex> lock(dataMutex);
                if (savedID.find(wid) == savedID.end()) {
                    callCardDataVec.push_back({ wid, nameColor, eventID, cardID, playerLevel, ladderLevel, boardItemID });
                    savedID[wid] = wid;
                    stored = true;
                    try { ShowToastCenter(2); } catch (...) {}
                }
                total = callCardDataVec.size();
            } catch (...) {}
            if (stored) {  }
        }
    }
    oShowCallingCard(thiz, playerName, nameColor, eventID, cardID, playerLevel, ladderLevel, boardItemID);
}

void hKillMessageCell(void *thiz, void* killmessagedate) {

    if (!oKillMessageCell) return;

    uintptr_t kWoff = 0;
    { auto it0 = gOff.find("kWeaponID"); if (it0 != gOff.end()) kWoff = it0->second; }
    if (thiz != nullptr && kWoff != 0 && Tools::IsPtrValid(killmessagedate)) {
        auto match = GamePlay::get_MatchGame();
        if (Tools::IsPtrValid((void *) match)) {
            uintptr_t base = (uintptr_t)killmessagedate;
            int m_weaponIdx = *(int *)(base + kWoff);
            std::lock_guard<std::mutex> lock(dataMutex);
            auto it = msgcelldata.find(m_weaponIdx);
            if (it != msgcelldata.end()) {
                *(Color *)(base + 0x58) = it->second.color;
                *(int *)(base + 0x8C) = it->second.weaponskinid;
            }
            if (sBool["LoadAllSkin"] && m_WeaponID != 0) {
                if (msgcelldata.find(m_WeaponID) == msgcelldata.end()) {
                    for (const auto& getitem : itemData) {
                        if (xBool[getitem.itemName]) {
                            msgcell n;
                            if (getitem.WeaponConf[1] == 5) n.color = Color(255, 0, 0, 255);
                            else if (getitem.WeaponConf[1] == 4) n.color = Color(255, 255, 0, 255);
                            n.weaponskinid = getitem.WeaponConf[2];
                            msgcelldata[m_WeaponID] = n;
                            ShowToastCenter(3);
                            break;
                        }
                    }
                }
            }
        }
    }
    oKillMessageCell(thiz, killmessagedate);
}

