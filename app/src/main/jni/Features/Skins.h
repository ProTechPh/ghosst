#pragma once
#include <mutex>
#include <vector>
#include <unordered_set>
#include <unordered_map>
#include <tuple>
#include <string>
#include <atomic>
#include <algorithm>
#include "SafeSig.h"

// defined in mem.h, which is included after this header in 0x.cpp
void ReconcileGenericWeaponParts();

#ifndef TRY_HOOK
#define TRY_HOOK(...) ((void)0)
#endif
#ifndef LOG_W
#define LOG_W(...) LogToFile(__VA_ARGS__)
#endif

extern std::atomic<float> g_BatchScanProgress;
void InitializeAllConfigsViaCtor();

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

void ProcessWeaponSkins();
void ProcessCharacterSkins();

#include <vector>
#include <unordered_map>
#include <string>
#include <mutex>
#include <algorithm>
#include <setjmp.h>
#include <signal.h>

template <typename T>
bool UltraSafeRead(uintptr_t addr, T& outValue) {
    addr &= 0x00FFFFFFFFFFFFFFULL;
    if (!addr || addr < 0x10000 || addr > 0x7FFFFFFFFFFFULL) return false;
    if (!Tools::IsPtrValid((void*)addr)) return false;

    SafeSig::Scope sc;
    volatile bool success = false;
    if (sigsetjmp(sc.env, 1) == 0) {
        sc.arm();
        outValue = *reinterpret_cast<volatile T*>(addr);
        success = true;
    }
    return success;
}

std::mutex g_dataMutex;

#define SANITIZE_PTR(ptr) ((uintptr_t)(ptr) & 0x00FFFFFFFFFFFFFFULL)

inline bool SkinProbeOK(const void* p) {
    if (!p) return false;
    uintptr_t a = SANITIZE_PTR(p);
    int v0 = 0, v1 = 0;
    return UltraSafeRead(a, v0) && UltraSafeRead(a + 0x78, v1);
}

#define ReadInt(base, offset) (*(int*)(SANITIZE_PTR(base) + (offset)))
#define ReadBool(base, offset) (*(bool*)(SANITIZE_PTR(base) + (offset)))
#define ReadFloat(base, offset) (*(float*)(SANITIZE_PTR(base) + (offset)))
#define ReadByte(base, offset) (*(uint8_t*)(SANITIZE_PTR(base) + (offset)))
#define READ_PTR(type, base, offset) (*(type**)(SANITIZE_PTR(base) + (offset)))

inline std::unordered_map<std::string, bool> getplane;
inline std::unordered_map<std::string, bool> getguns;
inline std::unordered_map<std::string, std::string> nameA;

std::unordered_set<std::string> localUploadedCache;
std::string globalBatchJson = "";
bool hasNewDataToUpload = false;

static size_t BlankWriteCallback(void* contents, size_t size, size_t nmemb, void* userp) {
    return size * nmemb;
}

void uploadBatchToServerThread() {
    if (globalBatchJson.empty() || !hasNewDataToUpload) return;

    std::string finalPayload = "[\n" + globalBatchJson + "\n]";

    size_t lastComma = finalPayload.find_last_of(",");
    if (lastComma != std::string::npos && finalPayload[lastComma + 1] == '\n' && finalPayload[lastComma + 2] == ']') {
        finalPayload.erase(lastComma, 1);
    }

    CURL* curl = curl_easy_init();
    if (!curl) return;

    struct curl_slist* headers = NULL;
    headers = curl_slist_append(headers, "Content-Type: application/json");

    curl_easy_setopt(curl, CURLOPT_URL, Links::SKIN_SAVE_URL);
    curl_easy_setopt(curl, CURLOPT_HTTPHEADER, headers);
    curl_easy_setopt(curl, CURLOPT_POSTFIELDS, finalPayload.c_str());
    curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, BlankWriteCallback);
    curl_easy_setopt(curl, CURLOPT_TIMEOUT, 15L);
    curl_easy_setopt(curl, CURLOPT_SSL_VERIFYPEER, 0L);
    curl_easy_setopt(curl, CURLOPT_SSL_VERIFYHOST, 0L);

    curl_easy_perform(curl);

    curl_slist_free_all(headers);
    curl_easy_cleanup(curl);

    globalBatchJson = "";
    hasNewDataToUpload = false;
}

void appendCharacterToBatch(std::string name, int modelBag, int modelHead, int modelLobby, int modelBR, int effectBind, int effectClip, int defaultModelID, int guarder1P, int guarder3P, int guarderBag, int guarderHead, int guarderLobby, int traitor1P, int traitor3P, int fxAsset, int invModelID, int modelRaw, unsigned short sprMini, unsigned short sprSmall, unsigned short sprNormal, unsigned short sprSquare, int leftArm, int finalSuit, int holoID, int colorID, int colorSubID, int showRare, int levelGroupID, int rolePackID, int rcIDS, int packID, int loadingFrame, int exeCID, int watchID) {
    if (name.empty() || name == "UnknownName") return;
    if (localUploadedCache.find(name) != localUploadedCache.end()) return;
    localUploadedCache.insert(name);

    if (!globalBatchJson.empty()) globalBatchJson += ",\n";

    globalBatchJson += "  {\n";
    globalBatchJson += "    \"type\": \"character\",\n";
    globalBatchJson += "    \"name\": \"" + name + "\",\n";
    globalBatchJson += "    \"fields1\": [" + std::to_string(modelBag) + "," + std::to_string(modelHead) + "," + std::to_string(modelLobby) + "," + std::to_string(modelBR) + "," + std::to_string(effectBind) + "," + std::to_string(effectClip) + "," + std::to_string(defaultModelID) + "," + std::to_string(guarder1P) + "," + std::to_string(guarder3P) + "," + std::to_string(guarderBag) + "," + std::to_string(guarderHead) + "," + std::to_string(guarderLobby) + "," + std::to_string(traitor1P) + "," + std::to_string(traitor3P) + "],\n";
    globalBatchJson += "    \"fields2\": [" + std::to_string(fxAsset) + "," + std::to_string(invModelID) + "," + std::to_string(modelRaw) + "],\n";
    globalBatchJson += "    \"sprites\": [" + std::to_string(sprMini) + "," + std::to_string(sprSmall) + "," + std::to_string(sprNormal) + "," + std::to_string(sprSquare) + "],\n";
    globalBatchJson += "    \"fields3\": [" + std::to_string(leftArm) + "," + std::to_string(finalSuit) + "," + std::to_string(holoID) + "," + std::to_string(colorID) + "," + std::to_string(colorSubID) + "," + std::to_string(showRare) + "," + std::to_string(levelGroupID) + "," + std::to_string(rolePackID) + "," + std::to_string(rcIDS) + "],\n";
    globalBatchJson += "    \"pack\": [" + std::to_string(packID) + "," + std::to_string(loadingFrame) + "],\n";
    globalBatchJson += "    \"exeCID\": " + std::to_string(exeCID) + ",\n";
    globalBatchJson += "    \"watchID\": " + std::to_string(watchID) + "\n";
    globalBatchJson += "  }";
    hasNewDataToUpload = true;
}

void appendWeaponToBatch(std::string name, int itemBase, int skin2, int skin3, int modified, int eName, int confBase, int confColor, int confID, int broadcast, int extraOrig, int mythicArmor1, int sightMythic1, int deadReplay, int killEffect, int killEffect2, int killEffect3, int sightMythic2, int sightMythic3, int mythicArmor2, int assetID, int fireIds, int xItem1, int xItem2, int xItem3, unsigned short spr1, unsigned short spr2, unsigned short spr3, unsigned short spr4) {
    if (name.empty()) return;
    if (localUploadedCache.find(name) != localUploadedCache.end()) return;
    localUploadedCache.insert(name);

    if (!globalBatchJson.empty()) globalBatchJson += ",\n";

    globalBatchJson += "  {\n";
    globalBatchJson += "    \"type\": \"weapon\",\n";
    globalBatchJson += "    \"name\": \"" + name + "\",\n";
    globalBatchJson += "    \"fields1\": [" + std::to_string(itemBase) + "," + std::to_string(skin2) + "," + std::to_string(skin3) + "," + std::to_string(modified) + "," + std::to_string(eName) + "],\n";
    globalBatchJson += "    \"fields2\": [" + std::to_string(confBase) + "," + std::to_string(confColor) + "," + std::to_string(confID) + "," + std::to_string(broadcast) + "],\n";
    globalBatchJson += "    \"fields3\": [" + std::to_string(extraOrig) + "," + std::to_string(mythicArmor1) + "," + std::to_string(sightMythic1) + "," + std::to_string(deadReplay) + "," + std::to_string(killEffect) + "," + std::to_string(killEffect2) + "," + std::to_string(killEffect3) + "," + std::to_string(sightMythic2) + "," + std::to_string(sightMythic3) + "," + std::to_string(mythicArmor2) + "],\n";
    globalBatchJson += "    \"assets\": [" + std::to_string(assetID) + "," + std::to_string(fireIds) + "],\n";
    globalBatchJson += "    \"xItems\": [" + std::to_string(xItem1) + "," + std::to_string(xItem2) + "," + std::to_string(xItem3) + "],\n";
    globalBatchJson += "    \"sprites\": [" + std::to_string(spr1) + "," + std::to_string(spr2) + "," + std::to_string(spr3) + "," + std::to_string(spr4) + "]\n";
    globalBatchJson += "  }";
    hasNewDataToUpload = true;
}

void appendCamoToBatch(std::string name, int textureAssetID, int textureSpecialAssetID, int camoItemID) {
    if (name.empty()) return;
    if (localUploadedCache.find(name) != localUploadedCache.end()) return;
    localUploadedCache.insert(name);

    if (!globalBatchJson.empty()) globalBatchJson += ",\n";

    globalBatchJson += "  {\n";
    globalBatchJson += "    \"type\": \"camo\",\n";
    globalBatchJson += "    \"name\": \"" + name + "\",\n";
    globalBatchJson += "    \"textureAssetID\": " + std::to_string(textureAssetID) + ",\n";
    globalBatchJson += "    \"textureSpecialAssetID\": " + std::to_string(textureSpecialAssetID) + ",\n";
    globalBatchJson += "    \"camoItemID\": " + std::to_string(camoItemID) + "\n";
    globalBatchJson += "  }";
    hasNewDataToUpload = true;
}

static size_t LoadWriteCallback(void* contents, size_t size, size_t nmemb, void* userp) {
    ((std::string*)userp)->append((char*)contents, size * nmemb);
    return size * nmemb;
}

std::vector<int> parseJsonArray(const std::string& str, const std::string& key) {
    std::vector<int> result;
    size_t pos = str.find("\"" + key + "\":");
    if (pos == std::string::npos) return result;

    size_t start = str.find("[", pos);
    size_t end = str.find("]", start);
    if (start == std::string::npos || end == std::string::npos) return result;

    std::string arrayContent = str.substr(start + 1, end - start - 1);
    std::stringstream ss(arrayContent);
    std::string value;
    while (std::getline(ss, value, ',')) {
        if(!value.empty()) {
            result.push_back(std::stoi(value));
        }
    }
    return result;
}

std::string parseJsonString(const std::string& str, const std::string& key) {
    size_t pos = str.find("\"" + key + "\":");
    if (pos == std::string::npos) return "";
    size_t start = str.find("\"", pos + key.size() + 3);
    size_t end = str.find("\"", start + 1);
    if (start == std::string::npos || end == std::string::npos) return "";
    return str.substr(start + 1, end - start - 1);
}

int parseJsonInt(const std::string& str, const std::string& key) {
    size_t pos = str.find("\"" + key + "\":");
    if (pos == std::string::npos) return 0;
    size_t start = pos + key.size() + 3;
    size_t end = str.find_first_of(",}\n", start);
    if (end == std::string::npos) return 0;
    return std::stoi(str.substr(start, end - start));
}

void LoadSkinsFromServer() {
    CURL* curl = curl_easy_init();
    std::string jsonResponse = "";

    if (curl) {
        curl_easy_setopt(curl, CURLOPT_URL, Links::SKIN_LOAD_URL);
        curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, LoadWriteCallback);
        curl_easy_setopt(curl, CURLOPT_WRITEDATA, &jsonResponse);
        curl_easy_setopt(curl, CURLOPT_TIMEOUT, 15L);
        curl_easy_perform(curl);
        curl_easy_cleanup(curl);

        curl_easy_setopt(curl, CURLOPT_SSL_VERIFYPEER, 0L);
        curl_easy_setopt(curl, CURLOPT_SSL_VERIFYHOST, 0L);

    }

    if (jsonResponse.empty() || jsonResponse == "[]") return;

    size_t blockStart = 0;
    while ((blockStart = jsonResponse.find("{", blockStart)) != std::string::npos) {
        size_t blockEnd = jsonResponse.find("}", blockStart);
        if (blockEnd == std::string::npos) break;

        std::string block = jsonResponse.substr(blockStart, blockEnd - blockStart + 1);
        blockStart = blockEnd + 1;

        std::string type = parseJsonString(block, "type");
        std::string name = parseJsonString(block, "name");

        if (name.empty()) continue;

        localUploadedCache.insert(name);

        if (type == "character") {
            auto f1 = parseJsonArray(block, "fields1");
            auto f2 = parseJsonArray(block, "fields2");
            auto spr = parseJsonArray(block, "sprites");
            auto f3 = parseJsonArray(block, "fields3");
            auto pack = parseJsonArray(block, "pack");
            int exeCID = parseJsonInt(block, "exeCID");
            int watchID = parseJsonInt(block, "watchID");

            if(f1.size() >= 14 && f2.size() >= 3 && spr.size() >= 4 && f3.size() >= 9 && pack.size() >= 2) {
                charData.push_back({
                    name,
                    {f1[0], f1[1], f1[2], f1[3], f1[4], f1[5], f1[6], f1[7], f1[8], f1[9], f1[10], f1[11], f1[12], f1[13]},
                    {f2[0], f2[1], f2[2]},
                    {(unsigned short)spr[0], (unsigned short)spr[1], (unsigned short)spr[2], (unsigned short)spr[3]},
                    {f3[0], f3[1], f3[2], f3[3], f3[4], f3[5], f3[6], f3[7], f3[8]},
                    {pack[0], pack[1]},
                    {exeCID},
                    {watchID}
                });
            }
        }

        else if (type == "weapon") {
            auto f1 = parseJsonArray(block, "fields1");
            auto f2 = parseJsonArray(block, "fields2");
            auto f3 = parseJsonArray(block, "fields3");
            auto assets = parseJsonArray(block, "assets");
            auto xItems = parseJsonArray(block, "xItems");
            auto spr = parseJsonArray(block, "sprites");

            if(f1.size() >= 5 && f2.size() >= 4 && f3.size() >= 10 && assets.size() >= 2 && xItems.size() >= 3 && spr.size() >= 4) {
                itemData.push_back({
                    name,
                    {f1[0], f1[1], f1[2], f1[3], f1[4]},
                    {f2[0], f2[1], f2[2], f2[3]},
                    {f3[0], f3[1], f3[2], f3[3], f3[4], f3[5], f3[6], f3[7], f3[8], f3[9]},
                    {assets[0], assets[1]},
                    {xItems[0], xItems[1], xItems[2]},
                    {(unsigned short)spr[0], (unsigned short)spr[1], (unsigned short)spr[2], (unsigned short)spr[3]},
                    {},
                    {},
                    {}
                });
            }
        }

        else if (type == "camo") {
            int textureAssetID = parseJsonInt(block, "textureAssetID");
            int textureSpecialAssetID = parseJsonInt(block, "textureSpecialAssetID");
            int camoItemID = parseJsonInt(block, "camoItemID");

            WeaponCams.push_back({name, textureAssetID, textureSpecialAssetID, camoItemID});
        }
    }
}

struct brequip_Shadow {
    std::string name = "";
    uint8_t ColorID = 0;
    uint8_t EquipmentType = 0;
    bool IsJetpackWingsuit = false;
    uint8_t SkinType = 0;
    int AssetID3P = 0;
    int BelongtoID = 0;
    int CamoID = 0;
    int TailAssetID = 0;
    int UIModelID = 0;
};
inline std::vector<brequip_Shadow> brequipment_Shadow;

struct BRD_Shadow {
    std::string name;
    int ColorID;
    int DeadBoxEffectAsset;
    int Flag;
    int FlagAsset;
    int ID;
    int ModelAsset3P;
    int ModelAssetUI;
};
inline std::vector<BRD_Shadow> BrDEAD_Shadow;

struct BRP_Shadow {
    std::string name;
    int ColorID;
    int ID;
    int ModelAsset1P;
    int ModelAsset3P;
    int ModelAssetCutScene;
    int ModelAssetUI;
    int Priority;
};
inline std::vector<BRP_Shadow> dropplane_Shadow;

inline bool loadBrEquip_Shadow = false;
inline bool brded_Shadow = false;
inline bool planesDone_Shadow = false;

inline std::atomic<float> g_SkinScanProgress_Shadow{1.0f};

struct brequip {
    std::string name = "";
    uint8_t ColorID = 0;
    uint8_t EquipmentType = 0;
    bool IsJetpackWingsuit = false;
    uint8_t SkinType = 0;
    int AssetID3P = 0;
    int BelongtoID = 0;
    int CamoID = 0;
    int TailAssetID = 0;
    int UIModelID = 0;
};
inline std::vector<brequip> brequipment;

struct BRD {
    std::string name;
    int ColorID;
    int DeadBoxEffectAsset;
    int Flag;
    int FlagAsset;
    int ID;
    int ModelAsset3P;
    int ModelAssetUI;
};
inline std::vector<BRD> BrDEAD;

struct BRP {
    std::string name;
    int ColorID;
    int ID;
    int ModelAsset1P;
    int ModelAsset3P;
    int ModelAssetCutScene;
    int ModelAssetUI;
    int Priority;
};
inline std::vector<BRP> dropplane;

inline bool loadBrEquip = false;
inline bool brded = false;
inline bool planesDone = false;

struct wConf {
    std::string name = "";
    uint8_t ColorID = 0;
    int base = 0;
    int ID = 0;
    int itemIDskin2 = 0;
    int itemIDskin3 = 0;
    int DefaultKillBrocast = 0;
    void *LOCID_Desc = nullptr;
    void *LOCID_Name = nullptr;
    void *UIProperty = nullptr;
    void *UIPropertyUnlockLevel = nullptr;

    int extraOrig = 0;
    int deadReplay = 0;
    int killEffect = 0;
    int killEffect2 = 0;
    int killEffect3 = 0;
    std::vector<WeaponConfExtraFields*> weaponConfExtras;

    int mythicArmor1 = 0;
    int mythicArmor2 = 0;
    std::vector<int> mythicArmors;
    int sightMythic1 = 0;
    int sightMythic2 = 0;
    int sightMythic3 = 0;

    int xItem1 = 0;
    int xItem2 = 0;
    int xItem3 = 0;
    unsigned short spr1 = 0;
    unsigned short spr2 = 0;
    unsigned short spr3 = 0;
    unsigned short spr4 = 0;

    std::vector<WeaponPartAsset*> weaponsParts;

    int eWeaponName = 0;
    int WeaponAssetGroupID = 0;
    int WeaponIconID = 0;

    int fireIds = 0;
    int assetID = 0;
    int assetID2 = 0;

};

struct cConf {
    std::string name = "";
    uint8_t ColorID = 0;
    uint32_t ID = 0;
    bool ShowInBag = false;
    int WatchID = 0;
    uint32_t roleLeftArmID = 0;
    uint32_t roleFinalSuitID = 0;
    uint32_t roleBasicHologramID = 0;
    uint8_t ColorSubID = 0;
    bool ShowRare = false;
    uint8_t RoleLvGroupID = 0;
    int RolePackID = 0;

    uint8_t BindEffect1PType = 0;
    bool Female = false;
    uint32_t AvatarAnimationType = 0;
    int BRBagModel = 0;
    int BRHeadModel = 0;
    int BRLobby = 0;
    int BRModel = 0;
    int BindEffect1P = 0;
    int ChangeClipEffect1P = 0;
    int DefaultModelID = 0;
    int Guarder1P = 0;
    int Guarder3P = 0;
    int GuarderBagModel = 0;
    int GuarderHeadModel = 0;
    int GuarderLobby = 0;
    int HeadIgnoreGUPSkin = 0;
    int SpReceiveAnimType = 0;
    int Traitor1P = 0;
    int Traitor3P = 0;

    int FxAssetID = 0;
    int IDRes = 0;
    int InventoryModelID = 0;
    int ModelAssetIDRaw = 0;

    unsigned short UIMiniSpriteNameIndex = 0;
    unsigned short UISmallSpriteNameIndex = 0;
    unsigned short UISpriteNameIndex = 0;
    unsigned short UISquareSpriteNameIndex = 0;
    uintptr_t AvatarModelID = 0;

    int rolePackID2 = 0;
    int LoadingFrame = 0;
};

inline std::unordered_map<std::string, wConf> xConfMap;
inline std::mutex xConfMutex;

inline std::unordered_map<std::string, cConf> ccConfMap;
inline std::mutex ccConfMutex;

inline std::unordered_set<int> liveCharTargets;
inline std::mutex liveCharMutex;

struct RoleTraitInfo {
    int traitor1P = 0;
    int traitor3P = 0;
    std::string name;
};
inline std::unordered_map<int, RoleTraitInfo> roleTraitMap;
inline std::mutex roleTraitMutex;

inline std::unordered_set<uintptr_t> seenRolePtr;
inline std::unordered_set<uintptr_t> seenCharPtr;
inline std::unordered_map<int, RolePackFields*> rolePackMemo;
inline std::unordered_map<uintptr_t, CharacterModelFields*> avatarModelMap;
inline std::string lastCharName;
inline int lastCharID = 0;

void CharactersMerge();

inline std::atomic<unsigned long long> btnSeq{0};
inline std::unordered_map<uintptr_t, unsigned long long> btnTick;
inline std::mutex btnTickMutex;
inline std::vector<std::string> pendingWeaponSkins;
inline std::vector<std::string> pendingCharacterSkins;
inline std::mutex pendingMutex;

void OnSelectWeaponSkin(const std::string& skinName) {
    if (skinName.empty()) return;
    std::lock_guard<std::mutex> lock(pendingMutex);
    pendingWeaponSkins.push_back(skinName);

    try { sBool["Skin Activator"] = true; } catch (...) {}
}

void OnSelectCharacterSkin(const std::string& charName) {
    if (charName.empty()) return;
    std::lock_guard<std::mutex> lock(pendingMutex);
    pendingCharacterSkins.push_back(charName);

    try { sBool["Skin Activator"] = true; } catch (...) {}
}

static bool isCamoEnable = false;
static bool isResoDone = false;

void WeaponsLoad() {

        {
      static int wlN = 0;
      if (wlN < 4 || (wlN % 120) == 0) {
        int nW=0,nI=0,nA=0,nF=0,nE=0,nK=0,nAr=0,nSi=0,nR=0,nP=0;
        try { nW = (int)weaponConfInstance.size(); } catch (...) {}
        try { nI = (int)itemInventoryInstance.size(); } catch (...) {}
        try { nA = (int)weaponAssetGroupInstance.size(); } catch (...) {}
        try { nF = (int)weaponFireEffectInstance.size(); } catch (...) {}
        try { nE = (int)weaponExtraInstance.size(); } catch (...) {}
        try { nK = (int)killEffectItemInstance.size(); } catch (...) {}
        try { nAr = (int)mythicArmorInstance.size(); } catch (...) {}
        try { nSi = (int)mythicSightInstance.size(); } catch (...) {}
        try { nR = (int)itemResourceConfigInstance.size(); } catch (...) {}
        try { nP = (int)weaponPartAssetGroupConfig.size(); } catch (...) {}
        
      }
      wlN++;
    }
    if (SkinScanReady()) {

    static size_t lastBuiltTotal = 0;
    size_t totalInst = 0;
    try {
        totalInst = weaponConfInstance.size() + BRWeaponConfigInstance.size() +
            weaponAssetGroupInstance.size() + GunFlameItemConfInstance.size() +
            itemInventoryInstance.size() + weaponExtraInstance.size() +
            mythicArmorInstance.size() + mythicSightInstance.size() +
            killEffectItemInstance.size() + weaponPartAssetGroupConfig.size() +
            WeaponCamoInstance.size() + itemResourceConfigInstance.size();
    } catch (...) {}
    bool rebuildAllow = true;
    try { auto _r = sBool.find("Skin Rebuild"); if (_r != sBool.end()) rebuildAllow = _r->second; } catch (...) {}
    if (loadSks.load() && (!rebuildAllow || totalInst <= lastBuiltTotal)) return;

    SAFESIG_GUARD_OR_RETURN(loadGuard)

    static size_t lastResoCount = 0;
    size_t resoCount = 0;
    try { resoCount = itemResourceConfigInstance.size(); } catch (...) {}
    if (resoCount > lastResoCount && !itemResourceConfigInstance.empty()) {
        auto copyRes = itemResourceConfigInstance.get_copy();
        try {
            fastItemResource.reserve(fastItemResource.size() + copyRes.size());
            itemResourceMap.reserve(itemResourceMap.size() + copyRes.size());
            resMap.reserve(resMap.size() + copyRes.size());
        } catch (...) {}

        for (const auto& itemResource : copyRes) {
            if (!itemResource || !Tools::IsPtrValid(itemResource)) continue;
            auto* IRes = (ItemResourceFields*)((uintptr_t)itemResource + 0x10);
            if (!IRes || !Tools::IsPtrValid((void*)IRes)) continue;

            fastItemResource[IRes->ID] = IRes;
            resMap[IRes->ID] = IRes;
            itemResourceMap[IRes->ID] = IRes;
        }
        lastResoCount = resoCount;
        isResoDone = true;
    }

    {
        bool rosterEmpty = true;
        try { std::lock_guard<std::mutex> _re(xConfMutex); rosterEmpty = xConfMap.empty(); } catch (...) {}
        if (!isWeaponChanged.load() && !rosterEmpty) return;
    }

    {
        std::lock_guard<std::mutex> lock(g_dataMutex);
        if (weaponConfInstance.empty() && BRWeaponConfigInstance.empty() &&
            weaponAssetGroupInstance.empty() && GunFlameItemConfInstance.empty() &&
            itemInventoryInstance.empty() && weaponExtraInstance.empty() &&
            mythicArmorInstance.empty() && mythicSightInstance.empty() &&
            killEffectItemInstance.empty() && weaponPartAssetGroupConfig.empty() &&
            WeaponCamoInstance.empty())
        {
            return;
        }
    }

    auto sConf = weaponConfInstance.get_copy();
    auto sBR = BRWeaponConfigInstance.get_copy();
    auto sAsset = weaponAssetGroupInstance.get_copy();
    auto sGunFlame = GunFlameItemConfInstance.get_copy();
    auto sInv = itemInventoryInstance.get_copy();
    auto sExtra = weaponExtraInstance.get_copy();
    auto sArmor = mythicArmorInstance.get_copy();
    auto sSight = mythicSightInstance.get_copy();
    auto sKill = killEffectItemInstance.get_copy();
    auto sPart = weaponPartAssetGroupConfig.get_copy();
    auto sCamo = WeaponCamoInstance.get_copy();

    std::vector<wConf> tempConf;
    std::unordered_map<std::string, int> nameCounts;

    for (const auto& conf : sConf) {
        if (!conf || !Tools::IsPtrValid(conf)) continue;
        auto* fFields = (WeaponConfFields*)((uintptr_t)conf + 0x20);
        if (!fFields || !Tools::IsPtrValid((void*)fFields)) continue;

        fastWeaponConf[fFields->ID] = fFields;
        uint8_t color = fFields->ColorID;

        if (color == 4 || color == 5 || color == 3) {
            std::string getName = GetNameString(WeaponConfName, conf);
            if (getName.empty()) continue;

            std::string baseAName = (color == 5) ? ICON_MYTHIC " " + getName :
                                    (color == 4) ? ICON_LEGENDARY " " + getName :
                                    (color == 3) ? ICON_EPIC " " + getName : getName;

            std::string finalAName = baseAName;
            if (nameCounts.find(baseAName) != nameCounts.end()) {
                nameCounts[baseAName]++;
                finalAName = baseAName + " +" + std::to_string(nameCounts[baseAName]);
            } else {
                nameCounts[baseAName] = 0;
            }

            wConf wC;
            wC.name = finalAName;
            wC.ColorID = fFields->ColorID;
            wC.base = fFields->BaseWeaponId;
            wC.ID = fFields->ID;
            wC.DefaultKillBrocast = fFields->DefaultKillBrocast;
            wC.LOCID_Desc = fFields->LOCID_Desc;
            wC.LOCID_Name = fFields->LOCID_Name;
            wC.UIProperty = fFields->UIProperty;
            wC.UIPropertyUnlockLevel = fFields->UIPropertyUnlockLevel;

            tempConf.push_back(wC);
        }
    }

    std::unordered_map<int, size_t> skinIdToTempIdx;
    skinIdToTempIdx.reserve(tempConf.size());
    for (size_t i = 0; i < tempConf.size(); ++i) {
        skinIdToTempIdx[tempConf[i].ID] = i;
    }

    brWeaponsAll.clear();
    for (const auto& brweap : sBR) {
        if (!brweap || !Tools::IsPtrValid(brweap)) continue;
        auto* brw = (BRWeaponFields*)((uintptr_t)brweap + 0x10);
        if (!brw || !Tools::IsPtrValid((void*)brw)) continue;
        brWeaponsAll.push_back(brw);
    }

    std::unordered_map<int, int> assetMap;
    for (const auto& asset : sAsset) {
        if (!asset || !Tools::IsPtrValid(asset)) continue;
        auto* ass = (WeaponAssetGroupFields*)((uintptr_t)asset + 0x40);
        if (!ass || !Tools::IsPtrValid((void*)ass)) continue;
        fastWeaponAssetGroup[ass->Id] = ass;
        assetMap[ass->Id] = ass->Id;
    }

std::unordered_map<int, int> gunFlameMap;
for (const auto& gunflame : sGunFlame) {
     if (!gunflame || !Tools::IsPtrValid(gunflame)) continue;

     int gSkin = *(int*)((uintptr_t)gunflame + 0x30);
     int gFlame = *(int*)((uintptr_t)gunflame + 0x18);
     if (gSkin <= 0) continue;
     gunFlameMap[gSkin] = gFlame;
}
{ static bool gfDump = false; if (!gfDump) { gfDump = true;
    for (auto &kv : gunFlameMap) ;
    { auto mm = gunFlameMap.find(10106173); ; }
{ static bool feProbe = false; if (!feProbe) { feProbe = true;
    int targets[4] = {10106173, 10309206, 10314002, 10120999};
    for (int ti = 0; ti < 4; ti++) { int found = 0;
      for (auto wfe : weaponFireEffectInstance) {
        if (!wfe || !Tools::IsPtrValid(wfe) || found >= 3) continue;
        uintptr_t b = (uintptr_t)wfe;
        for (int off = 0; off <= 0xC0; off += 4) {
          if (*(int*)(b + off) == targets[ti]) { found++;
            ; } } }
      ; } } }
} }
{ static bool rawOnce = false; if (!rawOnce) { rawOnce = true;
    int nMyth = 0; for (auto &q : getItemsP) if (q.AName.find(ICON_MYTHIC) != std::string::npos) nMyth++;
    { int fi = 0; for (auto gunflame : GunFlameItemConfInstance) { if (!gunflame || fi >= 3) continue;
        ; fi++; } }
    { int ri = 0; for (auto gunflame : GunFlameItemConfInstance) { if (!gunflame || ri >= 8) continue;
        uintptr_t b = (uintptr_t)gunflame;
        ; ri++; } }
    for (auto &s : getItemsP) {
        int keys[3] = { s.itemIDskin3, s.baseID, s.itemIDskin2 };
        const char* kn[3] = { "skin3", "base", "skin2" };
        for (int k = 0; k < 3; k++) {
            if (keys[k] == 0) continue;
            for (auto gunflame : GunFlameItemConfInstance) {
                if (!gunflame) continue;
                uintptr_t b = (uintptr_t)gunflame;
                for (int off = 0; off <= 0x40; off += 4) {
                    if (*(int*)(b + off) == keys[k]) {
                    }
                }
            }
        }
    }
} }
for (auto& s : getItemsP) {
     auto fit = gunFlameMap.find(s.itemIDskin3);
     if (fit == gunFlameMap.end()) fit = gunFlameMap.find(s.baseID);
     if (fit == gunFlameMap.end()) fit = gunFlameMap.find(s.itemIDskin2);
      if (fit == gunFlameMap.end()) fit = gunFlameMap.find(s.confID);
     if (fit != gunFlameMap.end()) s.fireIds = fit->second;
     if (s.AName.find(ICON_MYTHIC) != std::string::npos) ;
}

    struct InvSkins { int eName; int assetGroupID; int iconID; int skin2; int skin3; };
    std::unordered_map<int, InvSkins> inventorySkins;
    inventoryCache.clear();
    for (const auto& item : sInv) {
        if (!item || !Tools::IsPtrValid(item)) continue;
        auto* itemx = (Item2InventoryFields*)((uintptr_t)item + 0x10);
        if (!itemx || !Tools::IsPtrValid((void*)itemx)) continue;

        fastItem2[itemx->ItemID] = itemx;
        inventoryCache[itemx->ItemID] = { itemx->m_EWeaponName, itemx->WeaponAssetGroupID, itemx->WeaponIconID };

        int skin2 = 0, skin3 = 0;
        try {
            if (!UltraSafeRead((uintptr_t)item + 0x24, skin2)) skin2 = 0;
            if (!UltraSafeRead((uintptr_t)item + 0x28, skin3)) skin3 = 0;
        } catch (...) { skin2 = 0; skin3 = 0; }
        inventorySkins[itemx->ItemID] = { itemx->m_EWeaponName, itemx->WeaponAssetGroupID, itemx->WeaponIconID, skin2, skin3 };
    }

    for (auto& s : tempConf) {
        auto invSkinsID = inventorySkins.find(s.ID);
        if (invSkinsID != inventorySkins.end()) {
            s.itemIDskin2 = invSkinsID->second.skin2;
            s.itemIDskin3 = invSkinsID->second.skin3;
        } else {
            auto invSkinsBase = inventorySkins.find(s.base);
            if (invSkinsBase != inventorySkins.end()) {
                s.itemIDskin2 = invSkinsBase->second.skin2;
                s.itemIDskin3 = invSkinsBase->second.skin3;
            }
        }

        auto invIt1 = inventoryCache.find(s.ID);
        if (invIt1 != inventoryCache.end()) {
            auto [eName, s2, s3] = invIt1->second;
            auto assetIt = assetMap.find(s2);
            if (assetIt != assetMap.end()) s.assetID2 = assetIt->second;
        }

        auto invIt2 = inventoryCache.find(s.base);
        if (invIt2 != inventoryCache.end()) {
            auto [eName, s2, s3] = invIt2->second;
            s.eWeaponName = eName;
            s.WeaponAssetGroupID = s2;
            s.WeaponIconID = s3;

            auto assetIt = assetMap.find(s2);
            if (assetIt != assetMap.end()) s.assetID = assetIt->second;

            auto flameIt = gunFlameMap.find(s.ID);
            if (flameIt != gunFlameMap.end()) s.fireIds = flameIt->second;
        }
    }

    for (const auto& extra : sExtra) {
        if (!extra || !Tools::IsPtrValid(extra)) continue;
        auto* wef = (WeaponConfExtraFields*)((uintptr_t)extra + 0x10);
        if (!wef || !Tools::IsPtrValid((void*)wef)) continue;

        fastWeaponExtra[wef->ID] = wef;

        auto it = skinIdToTempIdx.find(wef->ID);
        if (it != skinIdToTempIdx.end()) {
            auto& s = tempConf[it->second];
            s.deadReplay = wef->DefaultDeadReplayEffectId;
            s.killEffect = wef->DefaultKillEffectId;
            if (wef->FireEffectGroupID != 0) s.fireIds = wef->FireEffectGroupID;
            { static int efN = 0;
              if (efN < 60 && s.name.find(ICON_MYTHIC) != std::string::npos) { efN++;
                int mapFire = 0; auto mf = gunFlameMap.find(s.ID);
                if (mf != gunFlameMap.end()) mapFire = mf->second;
                ; } }

            s.weaponConfExtras.push_back(wef);
        }

        for (auto& s : tempConf) {
            if (s.base == wef->ID) {
                s.extraOrig = wef->ID;
                s.weaponConfExtras.push_back(wef);
            }
        }
    }

    { static int rcN = 0;
      for (auto& s : tempConf) {
        if (s.name.find(ICON_MYTHIC) == std::string::npos) continue;
        int tableFire = 0; { auto tf = gunFlameMap.find(s.ID); if (tf != gunFlameMap.end()) tableFire = tf->second; }
        int groupFire = 0; { auto gf = fastWeaponAssetGroup.find(s.assetID2); if (gf != fastWeaponAssetGroup.end() && gf->second) groupFire = gf->second->FireEffectGroupID; }
        int ruleFire = (groupFire != 0) ? (groupFire + 1) : 0;
        if (ruleFire != 0) s.fireIds = ruleFire; else if (tableFire != 0) s.fireIds = tableFire;
        if (rcN < 60) { rcN++;
          ; }
      } }
    for (auto& s : tempConf) {
        if (s.name.find(ICON_MYTHIC) == std::string::npos) continue;
        if (s.fireIds != 0) continue;
        int groupFire = 0;
        try {
            auto gf = fastWeaponAssetGroup.find(s.assetID2);
            if (gf != fastWeaponAssetGroup.end() && gf->second && Tools::IsPtrValid((void*)gf->second)) {
                if (!UltraSafeRead(SANITIZE_PTR(gf->second) + 0x00, groupFire)) groupFire = 0;
                else {

                    int tmp = 0;

                    if (SkinProbeOK(gf->second)) tmp = gf->second->FireEffectGroupID;
                    groupFire = tmp;
                }
            }
        } catch (...) { groupFire = 0; }
        if (groupFire != 0) s.fireIds = groupFire + 1;
    }

    gunArmorMap.clear();
    for (const auto& armor : sArmor) {
        if (!armor || !Tools::IsPtrValid(armor)) continue;
        auto* mythicarmorFields = (MythicArmorFields*)((uintptr_t)armor + 0x10);
        if (!mythicarmorFields || !Tools::IsPtrValid((void*)mythicarmorFields)) continue;

        int secondTab = mythicarmorFields->SecondTab;
        int thirdTab = mythicarmorFields->ThirdTab;

        auto it = skinIdToTempIdx.find(secondTab);
        if (it != skinIdToTempIdx.end()) {
            auto& s = tempConf[it->second];
            if ((thirdTab == 5 || thirdTab == 3) && s.name.find(ICON_MYTHIC) != std::string::npos) {
                gunArmorMap[secondTab].addArmor(mythicarmorFields->AssetID);
            }
        }
    }

    for (auto& s : tempConf) {
        if (s.name.find(ICON_MYTHIC) != std::string::npos) {
            auto it = gunArmorMap.find(s.ID);
            if (it != gunArmorMap.end()) {
                s.mythicArmor1 = it->second.level1;
                s.mythicArmor2 = it->second.level2;
            }
        }
    }

    gunSightsMap.clear();
    for (const auto& sight : sSight) {
        if (!sight || !Tools::IsPtrValid(sight)) continue;
        auto sightID = *(int*)((uintptr_t)sight + 0x14);
        auto equipArray = *(Array<int>**)((uintptr_t)sight + 0x38);

        if (equipArray && Tools::IsPtrValid((void*)equipArray) && equipArray->getLength() > 0) {

            int lastIndex = equipArray->getLength();
            if (lastIndex < 0) continue;
            int skinID = equipArray->m_Items[lastIndex];

            auto it = skinIdToTempIdx.find(skinID);
            if (it != skinIdToTempIdx.end()) {
                auto& s = tempConf[it->second];
                if (s.name.find(ICON_MYTHIC) != std::string::npos) {
                    gunSightsMap[skinID].addSight(sightID);
                }
            }
        }
    }

    for (auto& s : tempConf) {
        if (s.name.find(ICON_MYTHIC) != std::string::npos) {
            auto it = gunSightsMap.find(s.ID);
            if (it != gunSightsMap.end()) {
                s.sightMythic1 = it->second.level1;
                s.sightMythic2 = it->second.level2;
                s.sightMythic3 = it->second.level3;
            }
        }
    }

        for (const auto& wKilling : sKill) {
        if (!wKilling || !Tools::IsPtrValid(wKilling)) continue;
        auto* equipArray = *(Array<int>**)((uintptr_t)wKilling + 0x90);
        if (!equipArray || !Tools::IsPtrValid((void*)equipArray) || equipArray->getLength() <= 0) continue;

        auto* realAssetIDs = *(Array<int>**)((uintptr_t)wKilling + 0x10);

        if (realAssetIDs && Tools::IsPtrValid((void*)realAssetIDs) && realAssetIDs->getLength() >= 3) {
            int lastIdx = equipArray->getLength();
            int targetSkinID = equipArray->m_Items[lastIdx];

            auto it = skinIdToTempIdx.find(targetSkinID);
            if (it != skinIdToTempIdx.end()) {
                auto& s = tempConf[it->second];
                if (s.name.find(ICON_MYTHIC) != std::string::npos) {
                    s.killEffect = realAssetIDs->m_Items[1];
                    s.killEffect2 = realAssetIDs->m_Items[2];
                    s.killEffect3 = realAssetIDs->m_Items[3];
                }
            }
        }
    }

    { static bool kDbg = false; if (!kDbg) { kDbg = true;
      { int ri = 0; for (auto wK : sKill) { if (!wK || ri >= 6) continue;
        uintptr_t b = (uintptr_t)wK;
        auto eq = *(Array<int>**)(b + 0x90);
        auto ra = *(Array<int>**)(b + 0x10);
        int eql = eq ? eq->getLength() : -1;
        int rln = ra ? ra->getLength() : -1;
        ri++; } }
      int kN = 0;
      for (auto& s : tempConf) {
        if (s.name.find(ICON_MYTHIC) == std::string::npos || kN >= 40) continue;
        kN++;
        int eqHit = 0, r0 = 0, r1 = 0, r2 = 0;
        for (auto wK : sKill) {
          if (!wK || !Tools::IsPtrValid(wK)) continue;
          auto eq = *(Array<int>**)((uintptr_t)wK + 0x90);
          if (!eq || !Tools::IsPtrValid((void*)eq) || !Tools::IsPtrValid((void*)eq->m_Items)) continue;
          for (int i = 0; i < eq->getLength(); i++) {
            if (eq->m_Items[i] == s.ID) { eqHit = 1;
              auto ra = *(Array<int>**)((uintptr_t)wK + 0x10);
              if (ra && Tools::IsPtrValid((void*)ra) && Tools::IsPtrValid((void*)ra->m_Items) && ra->getLength() >= 3) { r0 = ra->m_Items[0]; r1 = ra->m_Items[1]; r2 = ra->m_Items[2]; }
              break; } }
          if (eqHit) break;
        }
      } } }

    for (auto& s : tempConf) {
        ItemResourceFields* rf = nullptr;
        auto it = resMap.find(s.base);
        if (it != resMap.end()) rf = it->second;
        if (!rf) {
            it = resMap.find(s.ID);
            if (it != resMap.end()) rf = it->second;
        }
        if (!rf && s.itemIDskin2 != 0) {
            it = resMap.find(s.itemIDskin2);
            if (it != resMap.end()) rf = it->second;
        }
        if (!rf && s.itemIDskin3 != 0) {
            it = resMap.find(s.itemIDskin3);
            if (it != resMap.end()) rf = it->second;
        }
        if (!rf && s.assetID != 0 && s.assetID != s.base && s.assetID != s.ID &&
            s.assetID != s.itemIDskin2 && s.assetID != s.itemIDskin3) {
            auto ita = resMap.find(s.assetID);
            if (ita != resMap.end()) rf = ita->second;
        }
        if (!rf || !Tools::IsPtrValid((void*)rf) || !SkinProbeOK(rf)) continue;
        try {
            int _x1=0,_x2=0,_x3=0; unsigned short _p1=0,_p2=0,_p3=0,_p4=0;
            bool ok = true;
            try { ok = UltraSafeRead(SANITIZE_PTR(rf) + 0x00, _x1); } catch (...) { ok = false; }

            try { s.xItem1 = rf->FxAssetID; s.xItem2 = rf->InventoryModelID; s.xItem3 = rf->ModelAssetIDRaw; s.spr1 = rf->UIMiniSpriteNameIndex; s.spr2 = rf->UISmallSpriteNameIndex; s.spr3 = rf->UISpriteNameIndex; s.spr4 = rf->UISquareSpriteNameIndex; } catch (...) { continue; }
            (void)_x1; (void)_x2; (void)_x3; (void)_p1; (void)_p2; (void)_p3; (void)_p4; (void)ok;
        } catch (...) { continue; }
    }

    std::unordered_map<int, std::vector<WeaponPartAsset*>> partsByItem;
    for (const auto& part : sPart) {
        if (!part || !Tools::IsPtrValid(part)) continue;
        auto* wp = (WeaponPartAsset*)((uintptr_t)part + 0x10);
        if (!wp || !Tools::IsPtrValid((void*)wp)) continue;
        if (wp->WeaponItemID != -1) {
            auto it = skinIdToTempIdx.find(wp->WeaponItemID);
            if (it != skinIdToTempIdx.end()) {
                tempConf[it->second].weaponsParts.push_back(wp);
            } else {
                try { partsByItem[wp->WeaponItemID].push_back(wp); } catch (...) {}
            }
        }
    }
    for (auto& s : tempConf) {
        if (!s.weaponsParts.empty()) continue;
        int keys[2] = { s.itemIDskin2, s.itemIDskin3 };
        for (int k = 0; k < 2; k++) {
            int key = keys[k];
            if (key == 0 || key == s.ID) continue;
            auto it = partsByItem.find(key);
            if (it == partsByItem.end()) continue;
            try {
                for (auto* wp : it->second) {
                    if (wp && Tools::IsPtrValid((void*)wp)) s.weaponsParts.push_back(wp);
                }
            } catch (...) {}
            if (!s.weaponsParts.empty()) break;
        }
    }

    static size_t lastCamoCount = 0;
    static std::unordered_set<std::string> camoAdded;
    if (sCamo.size() > lastCamoCount && !sCamo.empty()) {
        std::unordered_set<std::string> seenNames;
        for (const auto& camo : sCamo) {
            if (!camo || !Tools::IsPtrValid(camo) || *(uint8_t*)((uintptr_t)camo + 0x10) != 2) continue;

            uintptr_t strPtr = *(uintptr_t*)((uintptr_t)camo + 0x38);
            std::string getName = (strPtr && Tools::IsPtrValid((void*)strPtr)) ? ReadHalfString(strPtr) : "";

            if (getName.empty()) {
                uintptr_t altStr = *(uintptr_t*)((uintptr_t)camo + 0x50);
                if (altStr && Tools::IsPtrValid((void*)altStr)) getName = ((String*)altStr)->CString();
            }
            if (getName.empty()) continue;

            std::string prefix = "LOC_CAMOSCONF_";
            if (getName.rfind(prefix, 0) == 0) getName.erase(0, prefix.length());

            if (seenNames.insert(getName).second && camoAdded.insert(getName).second) {
                auto cID = *(int*)((uintptr_t)camo + 0x18);
                auto tID = *(int*)((uintptr_t)camo + 0x28);
                if (cID != -1 && tID != -1) {
                    WeaponCams.push_back({ getName, tID, *(int*)((uintptr_t)camo + 0x2C), cID, (void*)camo });
                }
            }
        }
        lastCamoCount = sCamo.size();
        isCamoEnable = true;
    }

    if (!tempConf.empty()) {
        std::lock_guard<std::mutex> lock(xConfMutex);
        xConfMap.clear();
        xConfMap.reserve(tempConf.size());

        for (auto& item : tempConf) {
            xConfMap[item.name] = std::move(item);
        }

        try {
            int zN = 0;
            for (auto &kv : xConfMap) {
                if (kv.second.ID == 0 && kv.second.base == 0) {
                    if (zN < 20) {  }
                    zN++;
                }
            }
            if (zN) {  }
        } catch (...) {}
        try {
            int lN = 0;
            for (auto &kv : xConfMap) {
                if (kv.first.find("Lotus Flames") != std::string::npos) {
                    
                    if (++lN >= 10) break;
                }
            }
            if (!lN) {  }
        } catch (...) {}
        loadSks.store(true);
        lastBuiltTotal = totalInst;
    }

    }
}

void CharactersLoad() {

    SAFESIG_GUARD_OR_RETURN(charLoadGuard)

    auto copyCharModel = CharacterModelConfigInstance.get_copy();
    auto copyRoleConf = RoleConfConfigInstance.get_copy();
    auto copyRoleSkin = RoleSkinConfigInstance.get_copy();
    auto copyRolePack = RolePackConfConfigInstance.get_copy();
    auto copyExecution = ExecutionConfConfigInstance.get_copy();

    size_t charTotal = 0;
    try {
        charTotal = copyCharModel.size() + copyRoleConf.size() + copyRoleSkin.size() +
            copyRolePack.size() + copyExecution.size();
    } catch (...) {}
    static size_t lastCharBuilt = 0;
    bool rebuildAllowC = true;
    try { auto _r = sBool.find("Skin Rebuild"); if (_r != sBool.end()) rebuildAllowC = _r->second; } catch (...) {}
    if (loadCharacter && (!rebuildAllowC || charTotal <= lastCharBuilt)) { CharactersMerge(); return; }
    { static int ncN = 0;
      if (ncN < 8 || (ncN % 100) == 0) {
        
      }
      ncN++;
    }
    if (copyCharModel.empty() ||
        copyRoleConf.empty())
    {
        return;
    }

    try {
        if (itemResourceMap.empty() && !itemResourceConfigInstance.empty()) {
            auto copyRes = itemResourceConfigInstance.get_copy();
            for (const auto& itemResource : copyRes) {
                if (!itemResource || !Tools::IsPtrValid(itemResource)) continue;
                auto* IRes = (ItemResourceFields*)((uintptr_t)itemResource + 0x10);
                if (!IRes || !Tools::IsPtrValid((void*)IRes)) continue;
                if (fastItemResource.size() < 60000) fastItemResource[IRes->ID] = IRes;
                resMap[IRes->ID] = IRes;
                itemResourceMap[IRes->ID] = IRes;
            }
            isResoDone = true;
        }
    } catch (...) {}

    std::vector<cConf> tempcConf;
    nameCountChar.clear();
    fastWatchChar.clear();

    std::unordered_map<int, RolePackFields*> rolePackMap;
    for (const auto& packPtr : copyRolePack) {
        if (!packPtr || !Tools::IsPtrValid(packPtr)) continue;
        auto* f = (RolePackFields*)((uintptr_t)packPtr + 0x10);
        if (!f) continue;

        fastRolePack[f->RolePackID] = f;
        if (f->LoadingFrame && f->LobbySceneType == 0) {
            rolePackMap[f->RolePackID] = f;
            rolePackMemo[f->RolePackID] = f;
        }
    }

    std::unordered_map<int, CharacterModelFields*> CharacterModelMap;
    for (const auto& characterPtr : copyCharModel) {
        if (!characterPtr || !Tools::IsPtrValid(characterPtr)) continue;
        auto* charFields = (CharacterModelFields*)((uintptr_t)characterPtr + 0x10);
        if (!charFields) continue;

        fastCharacterModel[charFields->Traitor1P] = charFields;
        CharacterModelMap[charFields->ItemID] = charFields;
        avatarModelMap[charFields->ItemID] = charFields;

    }

    for (const auto& skinPtr : copyRoleSkin) {
        if (!skinPtr || !Tools::IsPtrValid(skinPtr)) continue;

        std::string wName = GetNameString(GetNameRoleSkin, (void*)skinPtr);

        if (wName.find("Holo Screensaver") != std::string::npos || wName.find("Watch Face") != std::string::npos) {
            auto baseIDPtr = *(uintptr_t*)((uintptr_t)skinPtr + 0x10);
            if (baseIDPtr && Tools::IsPtrValid((void*)baseIDPtr)) {
                auto getBasePtr = *(uintptr_t*)((uintptr_t)baseIDPtr + 0x10);
                if (getBasePtr && Tools::IsPtrValid((void*)getBasePtr)) {
                    watchChar WC;
                    WC.name = wName;
                    WC.baseID = *(int*)((uintptr_t)skinPtr + 0x50);
                    int originalBaseID = *(int*)((uintptr_t)getBasePtr + 0x20);

                    if (originalBaseID > 0) {
                        fastWatchChar[originalBaseID].push_back(WC);
                    }
                }
            }
        }
    }

    for (auto& entry : fastWatchChar) {
        std::sort(entry.second.begin(), entry.second.end(), [](const watchChar& a, const watchChar& b) {
            return a.baseID < b.baseID;
        });
    }

    std::unordered_map<int, int> watchIndexTrack;
    tempcConf.reserve(copyRoleConf.size());

    for (const auto& rolePtr : copyRoleConf) {
        if (!rolePtr || !Tools::IsPtrValid(rolePtr)) continue;
        auto* f = (RoleConfFields*)((uintptr_t)rolePtr + 0x10);
        if (!f) continue;

        fastRoleConf[f->ID] = f;
        uint8_t color = f->ColorID;

        if (color == 4 || color == 5 || color == 3 || color == 0) {
            int packID = 0, loadingFrame = 0;

            auto packIt = rolePackMap.find(f->RolePackID);
            if (packIt != rolePackMap.end()) {
                packID = packIt->second->RolePackID;
                loadingFrame = packIt->second->LoadingFrame;
            }

            std::string roleName = GetNameString(GetRoleConfName, rolePtr);
            int localRolePackID = f->RolePackID;

            if (roleName.empty()) {
                roleName = !lastCharName.empty() ? lastCharName : "UnknownName";
                if (localRolePackID > 0) localRolePackID--;
            } else {
                lastCharName = roleName;
                lastCharID = f->ID;
            }

            int& count = nameCountChar[roleName];
            std::string finalName = roleName;
            if (count > 0) {
                finalName += " A+";
                if (count > 1) finalName += std::to_string(count);
            }
            count++;

            finalName = (color == 5) ? ICON_MYTHIC " " + finalName :
                        (color == 4) ? ICON_LEGENDARY " " + finalName :
                        (color == 3) ? ICON_EPIC " " + finalName : finalName;

            int watchID = 0;
            int searchID = f->ID;
            auto fW = fastWatchChar.find(searchID);

            if (fW == fastWatchChar.end()) {
                if (lastCharID > 0 && fastWatchChar.count(lastCharID)) {
                    searchID = lastCharID;
                    fW = fastWatchChar.find(searchID);
                } else if (fastWatchChar.count(f->ID - 1)) {
                    searchID = f->ID - 1;
                    fW = fastWatchChar.find(searchID);
                }
            }

            if (fW != fastWatchChar.end() && !fW->second.empty()) {
                int currentIdx = watchIndexTrack[searchID]++;
                if (currentIdx < (int)fW->second.size()) {
                    watchID = fW->second[currentIdx].baseID;
                } else {
                    watchID = fW->second.back().baseID;
                }
            }

            cConf cC;
            cC.name = finalName;
            cC.ID = f->ID;
            cC.ShowInBag = f->ShowInBag;
            cC.WatchID = watchID;
            cC.roleLeftArmID = f->roleLeftArmID;
            cC.roleFinalSuitID = f->roleFinalSuitID;
            cC.roleBasicHologramID = f->roleBasicHologramID;
            cC.ColorID = color;
            cC.ColorSubID = f->ColorSubID;
            cC.ShowRare = f->ShowRare;
            cC.RoleLvGroupID = f->RoleLvGroupID;
            cC.RolePackID = localRolePackID;
            cC.rolePackID2 = packID;
            cC.LoadingFrame = loadingFrame;

            tempcConf.push_back(cC);
        }
    }

    if (!tempcConf.empty()) {
        for (auto& c : tempcConf) {
            auto charReso = itemResourceMap.find(c.ID);
            if (charReso != itemResourceMap.end() && charReso->second) {
                auto* res = charReso->second;
                c.FxAssetID = res->FxAssetID;
                c.IDRes = res->ID;
                c.InventoryModelID = res->InventoryModelID;
                c.ModelAssetIDRaw = res->ModelAssetIDRaw;
                c.UIMiniSpriteNameIndex = res->UIMiniSpriteNameIndex;
                c.UISmallSpriteNameIndex = res->UISmallSpriteNameIndex;
                c.UISpriteNameIndex = res->UISpriteNameIndex;
                c.UISquareSpriteNameIndex = res->UISquareSpriteNameIndex;
                c.AvatarModelID = res->AvatarModelID;

            }

            auto charModel = CharacterModelMap.find(c.AvatarModelID);
            if (charModel != CharacterModelMap.end() && charModel->second) {
                auto* charM = charModel->second;
                c.BindEffect1PType = charM->BindEffect1PType;
                c.Female = charM->Female;
                c.AvatarAnimationType = charM->AvatarAnimationType;
                c.BRBagModel = charM->BRBagModel;
                c.BRHeadModel = charM->BRHeadModel;
                c.BRLobby = charM->BRLobby;
                c.BRModel = charM->BRModel;
                c.BindEffect1P = charM->BindEffect1P;
                c.ChangeClipEffect1P = charM->ChangeClipEffect1P;
                c.DefaultModelID = charM->DefaultModelID;
                c.Guarder1P = charM->Guarder1P;
                c.Guarder3P = charM->Guarder3P;
                c.GuarderBagModel = charM->GuarderBagModel;
                c.GuarderHeadModel = charM->GuarderHeadModel;
                c.GuarderLobby = charM->GuarderLobby;
                c.HeadIgnoreGUPSkin = charM->HeadIgnoreGUPSkin;
                c.SpReceiveAnimType = charM->SpReceiveAnimType;
                c.Traitor1P = charM->Traitor1P;
                c.Traitor3P = charM->Traitor3P;

            }
        }
    }

    try {
        std::unordered_map<int, RoleTraitInfo> tmpTrait;
        tmpTrait.reserve(copyRoleConf.size());
        for (const auto& rolePtr : copyRoleConf) {
            if (!rolePtr || !Tools::IsPtrValid(rolePtr)) continue;
            auto* rf = (RoleConfFields*)((uintptr_t)rolePtr + 0x10);
            if (!rf || !Tools::IsPtrValid((void*)rf)) continue;
            int rid = (int)rf->ID;
            if (rid == 0 || tmpTrait.find(rid) != tmpTrait.end()) continue;
            try {
                auto ri = itemResourceMap.find(rid);
                if (ri == itemResourceMap.end() || !ri->second) continue;
                auto cm = CharacterModelMap.find(ri->second->AvatarModelID);
                if (cm == CharacterModelMap.end() || !cm->second) continue;
                if (cm->second->Traitor1P == 0) continue;
                RoleTraitInfo ti;
                ti.traitor1P = cm->second->Traitor1P;
                ti.traitor3P = cm->second->Traitor3P;
                try { ti.name = GetNameString(GetRoleConfName, (void*)rolePtr); } catch (...) { ti.name.clear(); }
                tmpTrait[rid] = std::move(ti);
            } catch (...) { continue; }
        }
        std::lock_guard<std::mutex> tlock(roleTraitMutex);
        roleTraitMap = std::move(tmpTrait);
    } catch (...) { ; }

    {
        int _n = 0;
        for (auto& item : tempcConf) { try { auto it = sBool.find(item.name); if (it == sBool.end()) sBool[item.name] = false; _n++; } catch (...) {} }
    }

    try {
        if (charData.empty() && !tempcConf.empty()) {
            charData.reserve(tempcConf.size());
            for (auto &c : tempcConf) {
                charData.push_back({c.name,
                    {c.BRBagModel, c.BRHeadModel, c.BRLobby, c.BRModel, c.BindEffect1P, c.ChangeClipEffect1P,
                     c.DefaultModelID, c.Guarder1P, c.Guarder3P, c.GuarderBagModel, c.GuarderHeadModel, c.GuarderLobby, c.Traitor1P, c.Traitor3P},
                    {c.FxAssetID, c.InventoryModelID, c.ModelAssetIDRaw},
                    {c.UIMiniSpriteNameIndex, c.UISmallSpriteNameIndex, c.UISpriteNameIndex, c.UISquareSpriteNameIndex},
                    {(int)c.roleLeftArmID, (int)c.roleFinalSuitID, (int)c.roleBasicHologramID, (int)c.ColorID, (int)c.ColorSubID, (int)c.ShowRare, (int)c.RoleLvGroupID, (int)c.RolePackID, (int)c.ID},
                    {c.rolePackID2, c.LoadingFrame},
                    {0},
                    {c.WatchID}});
            }
            
        }
    } catch (...) {}
    {
        std::lock_guard<std::mutex> lock(ccConfMutex);
        ccConfMap.clear();
        ccConfMap.reserve(tempcConf.size());

        for (auto& item : tempcConf) {
            ccConfMap[item.name] = std::move(item);
        }
    }

    try {
        for (const auto& p : copyCharModel) { if (p) seenCharPtr.insert(SANITIZE_PTR(p)); }
        for (const auto& p : copyRoleConf) { if (p) seenRolePtr.insert(SANITIZE_PTR(p)); }
    } catch (...) {}

    loadCharacter = true;
    lastCharBuilt = charTotal;
    try {
        std::unordered_set<int> tmpLive;
        tmpLive.reserve(fastCharacterModel.size());
        for (const auto& [k, v] : fastCharacterModel) { if (k != 0 && v) tmpLive.insert(k); }
        std::lock_guard<std::mutex> liveLock(liveCharMutex);
        liveCharTargets = std::move(tmpLive);
    } catch (...) { ; }
}

void CharactersMerge() {
try {
    auto copyCharModel = CharacterModelConfigInstance.get_copy();
    auto copyRoleConf = RoleConfConfigInstance.get_copy();
    auto copyRolePack = RolePackConfConfigInstance.get_copy();
    if (copyCharModel.empty() || copyRoleConf.empty()) return;

    try {
        for (const auto& p : copyRolePack) {
            if (!p || !Tools::IsPtrValid(p)) continue;
            auto* f = (RolePackFields*)(SANITIZE_PTR(p) + 0x10);
            if (!f || !Tools::IsPtrValid((void*)f)) continue;
            if (f->LoadingFrame && f->LobbySceneType == 0) rolePackMemo[f->RolePackID] = f;
        }
    } catch (...) {}

    bool cmAdded = false;
    for (const auto& ptr : copyCharModel) {
        if (!ptr || !Tools::IsPtrValid(ptr)) continue;
        uintptr_t key = SANITIZE_PTR(ptr);
        if (key < 0x1000ULL || seenCharPtr.find(key) != seenCharPtr.end()) continue;
        try {
            auto* f = (CharacterModelFields*)(key + 0x10);
            if (!f || !Tools::IsPtrValid((void*)f)) continue;
            if (f->Traitor1P == 0) { seenCharPtr.insert(key); continue; }
            fastCharacterModel[f->Traitor1P] = f;
            avatarModelMap[f->ItemID] = f;
            seenCharPtr.insert(key);
            cmAdded = true;
        } catch (...) { continue; }
    }

    int addedRoster = 0, addedTrait = 0;
    for (const auto& ptr : copyRoleConf) {
        if (!ptr || !Tools::IsPtrValid(ptr)) continue;
        uintptr_t key = SANITIZE_PTR(ptr);
        if (key < 0x1000ULL || seenRolePtr.find(key) != seenRolePtr.end()) continue;
        try {
            auto* f = (RoleConfFields*)(key + 0x10);
            if (!f || !Tools::IsPtrValid((void*)f)) continue;
            int rid = (int)f->ID;
            if (rid == 0) { seenRolePtr.insert(key); continue; }
            fastRoleConf[f->ID] = f;
            uint8_t color = f->ColorID;
            bool actionable = (color == 4 || color == 5 || color == 3 || color == 0);

            bool traitDone = false;
            std::string roleNameForTrait;
            try {
                auto ri = itemResourceMap.find(rid);
                auto* res = (ri != itemResourceMap.end()) ? ri->second : nullptr;
                if (res && SkinProbeOK(res)) {
                    uintptr_t avid = 0;

                    if (UltraSafeRead(SANITIZE_PTR(res) + 0x18, avid) && avid) {
                        auto cm = avatarModelMap.find(avid);
                        auto* charM = (cm != avatarModelMap.end()) ? cm->second : nullptr;
                        if (charM && SkinProbeOK(charM)) {
                            int t1 = 0, t3 = 0;

                            if (UltraSafeRead(SANITIZE_PTR(charM) + 0x40, t1) &&
                                UltraSafeRead(SANITIZE_PTR(charM) + 0x44, t3) && t1 != 0) {
                                RoleTraitInfo ti;
                                ti.traitor1P = t1;
                                ti.traitor3P = t3;
                                try { ti.name = GetNameString(GetRoleConfName, (void*)ptr); } catch (...) {}
                                roleNameForTrait = ti.name;
                                std::lock_guard<std::mutex> tl(roleTraitMutex);
                                roleTraitMap[rid] = std::move(ti);
                                traitDone = true;
                                addedTrait++;
                            }
                        }
                    }
                }
            } catch (...) {}

            bool rosterDone = false;
            if (actionable && traitDone) {
                try {
                    int packID = 0, loadingFrame = 0;
                    auto packIt = rolePackMemo.find(f->RolePackID);
                    if (packIt != rolePackMemo.end() && packIt->second) {
                        packID = packIt->second->RolePackID;
                        loadingFrame = packIt->second->LoadingFrame;
                    }
                    std::string roleName = roleNameForTrait;
                    if (roleName.empty()) {
                        try { roleName = GetNameString(GetRoleConfName, (void*)ptr); } catch (...) {}
                    }
                    int localRolePackID = f->RolePackID;
                    if (roleName.empty()) {
                        roleName = !lastCharName.empty() ? lastCharName : "UnknownName";
                        if (localRolePackID > 0) localRolePackID--;
                    } else {
                        lastCharName = roleName;
                        lastCharID = rid;
                    }
                    int& count = nameCountChar[roleName];
                    std::string finalName = roleName;
                    if (count > 0) {
                        finalName += " A+";
                        if (count > 1) finalName += std::to_string(count);
                    }
                    count++;

                    finalName = (color == 5) ? ICON_MYTHIC " " + finalName :
                                (color == 4) ? ICON_LEGENDARY " " + finalName :
                                (color == 3) ? ICON_EPIC " " + finalName : finalName;

                    cConf cC;
                    cC.name = finalName;
                    cC.ID = f->ID;
                    cC.ShowInBag = f->ShowInBag;
                    cC.WatchID = 0;
                    cC.roleLeftArmID = f->roleLeftArmID;
                    cC.roleFinalSuitID = f->roleFinalSuitID;
                    cC.roleBasicHologramID = f->roleBasicHologramID;
                    cC.ColorID = color;
                    cC.ColorSubID = f->ColorSubID;
                    cC.ShowRare = f->ShowRare;
                    cC.RoleLvGroupID = f->RoleLvGroupID;
                    cC.RolePackID = localRolePackID;
                    cC.rolePackID2 = packID;
                    cC.LoadingFrame = loadingFrame;

                    auto ri2 = itemResourceMap.find(rid);
                    auto* res = (ri2 != itemResourceMap.end()) ? ri2->second : nullptr;
                    if (!res || !SkinProbeOK(res)) throw 0;
                    cC.FxAssetID = res->FxAssetID;
                    cC.IDRes = res->ID;
                    cC.InventoryModelID = res->InventoryModelID;
                    cC.ModelAssetIDRaw = res->ModelAssetIDRaw;
                    cC.UIMiniSpriteNameIndex = res->UIMiniSpriteNameIndex;
                    cC.UISmallSpriteNameIndex = res->UISmallSpriteNameIndex;
                    cC.UISpriteNameIndex = res->UISpriteNameIndex;
                    cC.UISquareSpriteNameIndex = res->UISquareSpriteNameIndex;
                    cC.AvatarModelID = res->AvatarModelID;

                    auto cm2 = avatarModelMap.find(res->AvatarModelID);
                    auto* charM = (cm2 != avatarModelMap.end()) ? cm2->second : nullptr;
                    if (!charM || !SkinProbeOK(charM)) throw 0;
                    cC.BindEffect1PType = charM->BindEffect1PType;
                    cC.Female = charM->Female;
                    cC.AvatarAnimationType = charM->AvatarAnimationType;
                    cC.BRBagModel = charM->BRBagModel;
                    cC.BRHeadModel = charM->BRHeadModel;
                    cC.BRLobby = charM->BRLobby;
                    cC.BRModel = charM->BRModel;
                    cC.BindEffect1P = charM->BindEffect1P;
                    cC.ChangeClipEffect1P = charM->ChangeClipEffect1P;
                    cC.DefaultModelID = charM->DefaultModelID;
                    cC.Guarder1P = charM->Guarder1P;
                    cC.Guarder3P = charM->Guarder3P;
                    cC.GuarderBagModel = charM->GuarderBagModel;
                    cC.GuarderHeadModel = charM->GuarderHeadModel;
                    cC.GuarderLobby = charM->GuarderLobby;
                    cC.HeadIgnoreGUPSkin = charM->HeadIgnoreGUPSkin;
                    cC.SpReceiveAnimType = charM->SpReceiveAnimType;
                    cC.Traitor1P = charM->Traitor1P;
                    cC.Traitor3P = charM->Traitor3P;

                    std::string insName = cC.name;
                    { std::lock_guard<std::mutex> lock(ccConfMutex); ccConfMap[insName] = std::move(cC); }
                    try { if (sBool.find(insName) == sBool.end()) sBool[insName] = false; } catch (...) {}
                    rosterDone = true;
                    addedRoster++;
                } catch (...) { rosterDone = false; }
            }

            if (!actionable || (traitDone && rosterDone)) seenRolePtr.insert(key);
        } catch (...) { continue; }
    }

    int swept = 0;
    try {
        for (const auto& [srid, res] : itemResourceMap) {
            if (!res || !SkinProbeOK(res)) continue;
            bool have = false;
            try { std::lock_guard<std::mutex> tl(roleTraitMutex); have = (roleTraitMap.find(srid) != roleTraitMap.end()); } catch (...) { continue; }
            if (have) continue;
            uintptr_t avid = 0;

            if (!UltraSafeRead(SANITIZE_PTR(res) + 0x18, avid) || !avid) continue;
            auto cm = avatarModelMap.find(avid);
            auto* charM = (cm != avatarModelMap.end()) ? cm->second : nullptr;
            if (!charM || !SkinProbeOK(charM)) continue;
            int t1 = 0, t3 = 0;
            if (!UltraSafeRead(SANITIZE_PTR(charM) + 0x40, t1) ||
                !UltraSafeRead(SANITIZE_PTR(charM) + 0x44, t3) || t1 == 0) continue;
            RoleTraitInfo ti;
            ti.traitor1P = t1;
            ti.traitor3P = t3;
            try { std::lock_guard<std::mutex> tl(roleTraitMutex); roleTraitMap[srid] = std::move(ti); swept++; } catch (...) {}
        }
    } catch (...) {}

    try {
        bool anyNameless = false;
        try { std::lock_guard<std::mutex> tl(roleTraitMutex); for (const auto& [k, v] : roleTraitMap) { if (v.name.empty()) { anyNameless = true; break; } } } catch (...) {}
        if (anyNameless) {
            for (const auto& ptr : copyRoleConf) {
                if (!ptr || !Tools::IsPtrValid(ptr)) continue;
                auto* f = (RoleConfFields*)(SANITIZE_PTR(ptr) + 0x10);
                if (!f || !Tools::IsPtrValid((void*)f)) continue;
                int rid = (int)f->ID;
                if (rid == 0) continue;
                bool need = false;
                try { std::lock_guard<std::mutex> tl(roleTraitMutex); auto it = roleTraitMap.find(rid); need = (it != roleTraitMap.end() && it->second.name.empty()); } catch (...) {}
                if (!need) continue;
                std::string nm;
                try { nm = GetNameString(GetRoleConfName, (void*)ptr); } catch (...) {}
                if (nm.empty()) continue;
                try { std::lock_guard<std::mutex> tl(roleTraitMutex); auto it = roleTraitMap.find(rid); if (it != roleTraitMap.end() && it->second.name.empty()) it->second.name = std::move(nm); } catch (...) {}
            }
        }
    } catch (...) {}

    if (cmAdded || addedRoster > 0 || addedTrait > 0 || swept > 0) {
        size_t liveN = 0;
        try {
            std::unordered_set<int> tmpLive;
            tmpLive.reserve(fastCharacterModel.size());
            for (const auto& [k, v] : fastCharacterModel) { if (k != 0 && v) tmpLive.insert(k); }
            std::lock_guard<std::mutex> liveLock(liveCharMutex);
            liveCharTargets = std::move(tmpLive);
            liveN = liveCharTargets.size();
        } catch (...) {}
    }
} catch (...) { ; } }

void profession() {

    if (SkinScanReady()) {

    if (BREquipmentSkinInstance.empty() && BRDeadboxSkinConfigInstance.empty() && RoleConfConfigInstance.empty() && BRDropPlaneSkinConfigInstance.empty()) return;

    auto copyBREquip = BREquipmentSkinInstance.get_copy();
    if (!loadBrEquip && !copyBREquip.empty()) {
        for (auto brp : copyBREquip) {
            if (!brp || !Tools::IsPtrValid(brp)) continue;

            auto* f = (BREquipmentSkinFields*)((uintptr_t)brp + 0x10);
            if (!f || !Tools::IsPtrValid((void*)f)) continue;

            auto color = f->ColorID;
            brequipmentEdit[color].push_back(f);

            if (color == 4 || color == 3) {
                std::string names = GetNameString(gOff["BREquipmentSkinConfig_get_Name"], brp);
                if (names.empty()) names = "BR Equipment";

                std::string finalName = (color == 5) ? ICON_MYTHIC " " + names :
                                        (color == 4) ? ICON_LEGENDARY " " + names :
                                        (color == 3) ? ICON_EPIC " " + names : names;

                brequip bre;
                bre.name = finalName;
                bre.ColorID = color;
                bre.EquipmentType = f->EquipmentType;
                bre.IsJetpackWingsuit = f->IsJetpackWingsuit;
                bre.SkinType = f->SkinType;
                bre.AssetID3P = f->AssetID3P;
                bre.BelongtoID = f->BelongtoID;
                bre.CamoID = f->CamoID;
                bre.TailAssetID = f->TailAssetID;
                bre.UIModelID = f->UIModelID;

                brequipment.push_back(bre);
            }
        }
        loadBrEquip = true;
    }

    auto copyDeadbox = BRDeadboxSkinConfigInstance.get_copy();
    auto copyRoleConf = RoleConfConfigInstance.get_copy();

    if (!brded && !copyDeadbox.empty() && !copyRoleConf.empty()) {
        std::string _g = "";

        for (const auto &z : copyDeadbox) {
            if (!z || !Tools::IsPtrValid(z)) continue;

            auto *y = (BRDeadboxSkinFields *)((uintptr_t)z + 0x10);
            if (!y || !Tools::IsPtrValid((void*)y)) continue;

            BRDeadBox[y->ID] = y;
            bool matched = false;

            for (const auto &q : copyRoleConf) {
                if (!q || !Tools::IsPtrValid(q)) continue;

                std::string s = GetNameString(GetRoleConfName, q);
                std::string boxClueName = s + " Deadbox";

                if ((y->ID & 0xFFFFFFF) != 0) {
                    auto fx = (int (*)(void *))(GetDeadBoxIDAddress);
                    if (!Tools::IsPtrValid((void *)fx)) continue;

                    int k = fx(q);

                    auto pushToBrDEAD = [&](const std::string &rawName) {
                        if (rawName.empty()) return;

                        auto color = y->ColorID;
                        std::string finalName = (color == 5) ? ICON_MYTHIC " " + rawName :
                                                (color == 4) ? ICON_LEGENDARY " " + rawName :
                                                (color == 3) ? ICON_EPIC " " + rawName : rawName;

                        if (color == 5 || color == 4 || color == 3) {
                            BRD brdeadbox;
                            brdeadbox.name = finalName;
                            brdeadbox.ID = y->ID;
                            brdeadbox.DeadBoxEffectAsset = y->DeadBoxEffectAsset;
                            brdeadbox.Flag = y->Flag;
                            brdeadbox.FlagAsset = y->FlagAsset;
                            brdeadbox.ModelAsset3P = y->ModelAsset3P;
                            brdeadbox.ModelAssetUI = y->ModelAssetUI;

                            BrDEAD.push_back(brdeadbox);
                        }
                    };

                    if (y->ID == k && !matched) {
                        if (y->ColorID == 5) {
                            _g = boxClueName;
                            pushToBrDEAD(boxClueName);
                            matched = true;
                        } else {
                            pushToBrDEAD(boxClueName);
                        }
                    }

                    if (matched) break;

                    if (k + 1 == y->ID) {
                        if (y->ColorID == 5 && y->FlagAsset != 0 && !_g.empty()) {
                            std::string variantName = _g + " (Variant)";
                            pushToBrDEAD(variantName);
                        }
                    }
                }
            }
        }
        brded = true;
    }

    auto copyPlane = BRDropPlaneSkinConfigInstance.get_copy();
    if (!planesDone && !copyPlane.empty()) {
        for (const auto &plane : copyPlane) {
            if (!plane || !Tools::IsPtrValid(plane)) continue;

            auto *dropplaneFields = (BRDropPlaneSkinFields *)((uintptr_t)plane + 0x10);
            if (!dropplaneFields || !Tools::IsPtrValid((void*)dropplaneFields)) continue;

            BRDropPlane[dropplaneFields->ID].push_back(dropplaneFields);

            std::string planeName = GetNameString(GetDropPlaneName, plane);
            if (planeName.empty()) continue;

            if (dropplaneFields->ModelAsset1P != 0 && !getplane[planeName]) {
                getplane[planeName] = true;

                auto color = dropplaneFields->ColorID;
                std::string finalName = (color == 5) ? ICON_MYTHIC " " + planeName :
                                        (color == 4) ? ICON_LEGENDARY " " + planeName :
                                        (color == 3) ? ICON_EPIC " " + planeName : planeName;

                BRP planeData;
                planeData.name = finalName;
                planeData.ColorID = color;
                planeData.ModelAsset1P = dropplaneFields->ModelAsset1P;
                planeData.ModelAsset3P = dropplaneFields->ModelAsset3P;
                planeData.ModelAssetCutScene = dropplaneFields->ModelAssetCutScene;
                planeData.ModelAssetUI = dropplaneFields->ModelAssetUI;
                planeData.Priority = dropplaneFields->Priority;

                dropplane.push_back(planeData);
            }
        }
        planesDone = true;
    }

    }
}

void (*oLoadoutWeaponsControllerWeaponID)(void *thiz);
void hLoadoutWeaponsControllerWeaponID(void *thiz) {
    if (thiz) {
        std::lock_guard<std::mutex> lock(g_dataMutex);
          LoadoutWeaponsweaponid.push_back(thiz);

    }
    oLoadoutWeaponsControllerWeaponID(thiz);
}

inline SafeVector<void*> SelCharCtl("SelCharCtl");
inline std::atomic<uintptr_t> gSelOffRoleList{0};
inline std::atomic<uintptr_t> gSelOffIsSel{0};

inline std::atomic<uintptr_t> gSelOffRoleId{0};
inline std::once_flag gSelOffOnce;

void (*oSelCharCtl)(void *thiz);
void hSelCharCtl(void *thiz) {
    if (thiz) {
        try { SelCharCtl.push_back(thiz); } catch (...) {}
    }
    if (oSelCharCtl) oSelCharCtl(thiz);
}

void ResolveSelOffsets() {
    std::call_once(gSelOffOnce, []{
        uintptr_t b = GetValidFields("LoadoutCharacterMainControllerNew", "m_RoleDataList", 2);
        uintptr_t c = GetValidFields("RoleItemData", "m_IsSelected", 2);
        uintptr_t e = GetValidFields("RoleItemData", "m_RoleIdentifier", 2);
        if (!b) b = 0x128;
        if (!c) c = 0x25;
        if (!e) e = 0x10;
        gSelOffRoleList.store(b);
        gSelOffIsSel.store(c);
        gSelOffRoleId.store(e);
    });
}

bool ReadSelectedSoldierId(uint32_t& outId) {
    outId = 0;
    uintptr_t offList = gSelOffRoleList.load();
    uintptr_t offIsSel = gSelOffIsSel.load();
    uintptr_t offRole = gSelOffRoleId.load();
    if (!offList || !offIsSel) return false;
    if (!offRole) offRole = 0x10;
    std::vector<void*> ctls;
    try { ctls = SelCharCtl.get_copy(); } catch (...) { return false; }
    if (ctls.empty()) return false;
    uintptr_t ctl = SANITIZE_PTR(ctls.back());
    if (ctl < 0x10000ULL || ctl > 0x7FFFFFFFFFFFULL) return false;
    uintptr_t listObj = 0;
    if (UltraSafeRead(ctl + offList, listObj) && listObj) {
        uintptr_t arr = 0;
        int count = 0;
        if (UltraSafeRead(SANITIZE_PTR(listObj) + 0x10, arr) && arr &&
            UltraSafeRead(SANITIZE_PTR(arr) + 0x18, count) && count > 0) {
            if (count > 512) count = 512;
            for (int i = 0; i < count; i++) {
                uintptr_t item = 0;
                if (!UltraSafeRead(SANITIZE_PTR(arr) + 0x20 + (uintptr_t)i * 8, item) || !item) continue;
                item = SANITIZE_PTR(item);
                if (item < 0x10000ULL || item > 0x7FFFFFFFFFFFULL) continue;
                uint8_t sel = 0;
                if (!UltraSafeRead(item + offIsSel, sel) || !sel) continue;
                uint32_t roleId = 0;
                if (!UltraSafeRead(item + offRole, roleId) || !roleId) continue;
                outId = roleId;
                static int roleOkN = 0;
                if (roleOkN < 3) {
                    roleOkN++;
                }
                return true;
            }
        }
    }
    return false;
}

bool GetViewedSoldierTarget(int& outTraitor1P, int& outTraitor3P, int& outRoleId, std::string& outName) {
    outTraitor1P = 0; outTraitor3P = 0; outRoleId = 0; outName.clear();
    try {
        uint32_t roleId = 0;
        if (!ReadSelectedSoldierId(roleId) || !roleId) return false;
        try {
            std::lock_guard<std::mutex> tl(roleTraitMutex);
            auto it = roleTraitMap.find((int)roleId);
            if (it == roleTraitMap.end() || it->second.traitor1P == 0) return false;
            outTraitor1P = it->second.traitor1P;
            outTraitor3P = it->second.traitor3P;
            outName = it->second.name;
        } catch (...) { return false; }
        outRoleId = (int)roleId;
        return true;
    } catch (...) { return false; }
}

std::string GetLiveDetectDiag() {
    try {
        size_t selN = 0, btnN = 0, tickN = 0, cterN = 0;
        uintptr_t oL = 0, oS = 0, oR = 0;
        int hasA = 0, hasG = 0;
        try { selN = SelCharCtl.get_copy().size(); } catch (...) {}
        try { btnN = AssetDownloadBtnTemplate.get_copy().size(); } catch (...) {}
        try { std::lock_guard<std::mutex> tlock(btnTickMutex); tickN = btnTick.size(); } catch (...) {}
        try { std::lock_guard<std::mutex> lk(getCterIDMutex); cterN = getCterID.size(); } catch (...) {}
        try { oL = gSelOffRoleList.load(); oS = gSelOffIsSel.load(); oR = gSelOffRoleId.load(); } catch (...) {}
        try { hasA = (gOff.find("k_assetID") != gOff.end()); hasG = (gOff.find("kgoodID") != gOff.end()); } catch (...) {}
        char b[256];
        snprintf(b, sizeof(b), "selCtl=%zu selOff=%llx/%llx/%llx btns=%zu ticks=%zu cter=%zu offA=%d offG=%d",
            selN, (unsigned long long)oL, (unsigned long long)oS, (unsigned long long)oR, btnN, tickN, cterN, hasA, hasG);
        return std::string(b);
    } catch (...) { return std::string("diag-fail"); }
}

void (*oAssetDownloadBtn)(void *thiz);
void hAssetDownloadBtn(void *thiz) {
    if (thiz) {
        std::lock_guard<std::mutex> lock(g_dataMutex);
          AssetDownloadBtnTemplate.push_back(thiz);
          { std::lock_guard<std::mutex> tlock(btnTickMutex); btnTick[SANITIZE_PTR(thiz)] = ++btnSeq; if (btnTick.size() > 512) btnTick.clear(); }

    }
    oAssetDownloadBtn(thiz);
}

extern void getDefID();
extern void xSkin();
extern void memFunc();

extern int (*oGetCurrentWeaponKillEffect)(void *thiz);
extern int hGetCurrentWeaponKillEffect(void *thiz);
extern int (*oGetWeaponIdforKFX)(void *thiz);
extern int hGetWeaponIdforKFX(void *thiz);
extern bool (*oPlayFeedBack)(void *thiz, String* iconName, String* feedbackName, uint64_t feedbackSound, int levelUpFeedback, bool isCheckPending, void* bgName, void* frontSpName, int effectID, int difficulty);
extern bool hPlayFeedBack(void *thiz, String* iconName, String* feedbackName, uint64_t feedbackSound, int levelUpFeedback, bool isCheckPending, void* bgName, void* frontSpName, int effectID, int difficulty);
extern void (*oShowDemoAnim)(void *thiz, String* iconName, String* feedbackName, uint64_t feedbackSound, int levelUpFeedback, bool isCheckPending, void* bgName, void* frontSpName, int effectID);
extern void hShowDemoAnim(void *thiz, String* iconName, String* feedbackName, uint64_t feedbackSound, int levelUpFeedback, bool isCheckPending, void* bgName, void* frontSpName, int effectID);
extern void (*oFeedBackItemInit)(void* thiz, String* bgName, String* frontSpName, String* iconName, String* feedbackName, uint64_t iSoundID, int levelUp, int effectID);
extern void hFeedBackItemInit(void* thiz, String* bgName, String* frontSpName, String* iconName, String* feedbackName, uint64_t iSoundID, int levelUp, int effectID);
extern void* (*oGetFeedbackItem)(void *thiz, int levelUpFeedBack);
extern void* hGetFeedbackItem(void *thiz, int levelUpFeedBack);
extern void (*oFeedBackItemLoadEffect)(void* thiz, int effectID);
extern void hFeedBackItemLoadEffect(void* thiz, int effectID);
extern void (*oFeedBackItemOnLoadEffectFinish)(void* thiz, int assetID, void* userdata, bool isSucc);
extern void hFeedBackItemOnLoadEffectFinish(void* thiz, int assetID, void* userdata, bool isSucc);
extern void (*oFeedBackItemPlay)(void* thiz);
extern void hFeedBackItemPlay(void* thiz);
extern void (*oSetCardInfo)(void* thiz, uint32_t playerID, Color nameColor, int eventID, int killBoardItemID);
extern void hSetCardInfo(void* thiz, uint32_t playerID, Color nameColor, int eventID, int killBoardItemID);
extern void (*oShowCallingCard)(void* thiz, String* playerName, Color nameColor, int eventID, uint64_t cardID, int playerLevel, int ladderLevel, int boardItemID);
extern void hShowCallingCard(void* thiz, String* playerName, Color nameColor, int eventID, uint64_t cardID, int playerLevel, int ladderLevel, int boardItemID);
extern void (*oKillMessageCell)(void *thiz, void* killmessagedate);
extern void hKillMessageCell(void *thiz, void *killmessagedate);

void (*oBRProfessionChipConfig)(void *thiz);
void hBRProfessionChipConfig(void *thiz) {
    if (thiz) {
        std::lock_guard<std::mutex> lock(g_dataMutex);
         BRProfessionChipInstance.push_back(thiz);
    }
    if (oBRProfessionChipConfig) oBRProfessionChipConfig(thiz);
}

void (*oBRProfessionChipSkinConfig)(void *thiz);
void hBRProfessionChipSkinConfig(void *thiz) {
    if (thiz) {
        std::lock_guard<std::mutex> lock(g_dataMutex);
         BRProfessionChipSkinInstance.push_back(thiz);
    }
    if (oBRProfessionChipSkinConfig) oBRProfessionChipSkinConfig(thiz);
}

void Skins_Thread() {

    while (!m_unity)
    {
        sleep(1);
    }

    while (!hookingLoaded) {
    usleep(300000);
    }

            { static bool btnHookLogged = false; if (!btnHookLogged) { btnHookLogged = true; ; } }
            SAFE_HOOK(gOff["kAssetDownloadBtnTemplate"], hAssetDownloadBtn, oAssetDownloadBtn);
            if (m_unity && gOff["BRProfessionChipAddress"]) SAFE_HOOK((void*)(m_unity + (uintptr_t)gOff["BRProfessionChipAddress"]), hBRProfessionChipConfig, oBRProfessionChipConfig);
            if (m_unity && gOff["BRProfessionChipSkinAddress"]) SAFE_HOOK((void*)(m_unity + (uintptr_t)gOff["BRProfessionChipSkinAddress"]), hBRProfessionChipSkinConfig, oBRProfessionChipSkinConfig);
            SAFE_HOOK(gOff["xLoadoutWeaponsController"], hLoadoutWeaponsControllerWeaponID, oLoadoutWeaponsControllerWeaponID);

    while (true)
    {

        if (sBool["InitializeSkin"]) {
        InitializeAllConfigsViaCtor();
        try {
            auto btnSnap = AssetDownloadBtnTemplate.get_copy();
            std::lock_guard<std::mutex> tlock(btnTickMutex);
            for (void* b : btnSnap) { if (b) btnTick[SANITIZE_PTR(b)] = ++btnSeq; }
            if (btnTick.size() > 512) btnTick.clear();
        } catch (...) {}
        sBool["InitializeSkin"] = false;
        }

        static bool killIconsHook = false;
        static bool killIconsHook2 = false;

        TRY_HOOK("WeaponPromotionInfo", "GetCurrentWeaponKillEffect", hGetCurrentWeaponKillEffect, oGetCurrentWeaponKillEffect, killIconsHook);

        static bool fbDemoHook = false;
        static bool fbPlayHook = false;
        static bool fbItemInitHook = false;
        static bool killCellHook = false;
        TRY_HOOK("FeedBackHUD", "ShowDemoAnim", hShowDemoAnim, oShowDemoAnim, fbDemoHook);
        static bool selCtlHook = false;
        TRY_HOOK("LoadoutCharacterMainControllerNew", "_ctor", hSelCharCtl, oSelCharCtl, selCtlHook);
        ResolveSelOffsets();
        TRY_HOOK("FeedBackHUD", "PlayFeedBack", hPlayFeedBack, oPlayFeedBack, fbPlayHook);
        if (!fbItemInitHook) {

            uintptr_t ioff = getOffset("FeedBackItem", "Methods", "Init");
            if (ioff == 0) {
                uintptr_t pb = getOffset("FeedBackHUD", "Methods", "PlayFeedBack");
                if (pb == 0x996B360) { ioff = 0x996BE98; }

            }
            if (ioff != 0) {
                uintptr_t iaddr = (uintptr_t)getAbsoluteAddress("libunity.so", ioff);
                if (iaddr != 0) {
                    SAFE_HOOK(iaddr, hFeedBackItemInit, oFeedBackItemInit);
                    fbItemInitHook = true;
                } else {
                    static int initFailN = 0;
                    if (initFailN < 3 || (initFailN % 60) == 0) ;
                    initFailN++;
                }
            } else {
                static int initFailN2 = 0;
                if (initFailN2 < 3 || (initFailN2 % 60) == 0) ;
                initFailN2++;
            }
        }
        TRY_HOOK("KillMessageCell", "Bind", hKillMessageCell, oKillMessageCell, killCellHook);

        static bool fbProbeHook = false;
        if (!fbProbeHook) {
            uintptr_t pb = getOffset("FeedBackHUD", "Methods", "PlayFeedBack");
            if (pb == 0x996B360) {
                uintptr_t gaddr = (uintptr_t)getAbsoluteAddress("libunity.so", 0x996BCB0);
                uintptr_t laddr = (uintptr_t)getAbsoluteAddress("libunity.so", 0x996D20C);
                uintptr_t faddr = (uintptr_t)getAbsoluteAddress("libunity.so", 0x996D430);
                uintptr_t paddr = (uintptr_t)getAbsoluteAddress("libunity.so", 0x996D9F8);
                bool gok = false, lok = false, fok = false, pok = false;
                if (gaddr != 0) { SAFE_HOOK(gaddr, hGetFeedbackItem, oGetFeedbackItem); gok = true; }
                if (laddr != 0) { SAFE_HOOK(laddr, hFeedBackItemLoadEffect, oFeedBackItemLoadEffect); lok = true; }
                if (faddr != 0) { SAFE_HOOK(faddr, hFeedBackItemOnLoadEffectFinish, oFeedBackItemOnLoadEffectFinish); fok = true; }
                if (paddr != 0) { SAFE_HOOK(paddr, hFeedBackItemPlay, oFeedBackItemPlay); pok = true; }
                if (gok && lok && fok && pok) fbProbeHook = true;
            }
        }

        static bool ccSetHook = false;
        static bool ccShowHook = false;
        TRY_HOOK("CallingCardHUD", "SetCardInfo", hSetCardInfo, oSetCardInfo, ccSetHook);
        TRY_HOOK("CallingCardHUD", "ShowCallingCard", hShowCallingCard, oShowCallingCard, ccShowHook);

        memFunc();
        {
        WeaponsLoad();
        CharactersLoad();
        profession();

        getDefID();
        xSkin();
        try { ReconcileGenericWeaponParts(); } catch (...) {}
        }

        std::this_thread::sleep_for(std::chrono::milliseconds(500));
    }

}

void profession_ShadowPort() {

    if (g_SkinScanProgress_Shadow == 1.0f) {

    if (BREquipmentSkinInstance.empty() && BRDeadboxSkinConfigInstance.empty() && RoleConfConfigInstance.empty() && BRDropPlaneSkinConfigInstance.empty()) return;

    auto copyBREquip = BREquipmentSkinInstance.get_copy();
    if (!loadBrEquip_Shadow && !copyBREquip.empty()) {
        for (auto brp : copyBREquip) {
            if (!brp || !Tools::IsPtrValid(brp)) continue;

            auto* f = (BREquipmentSkinFields*)((uintptr_t)brp + 0x10);
            if (!f || !Tools::IsPtrValid((void*)f)) continue;

            auto color = f->ColorID;
            brequipmentEdit[color].push_back(f);

            if (color == 4 || color == 3) {
                std::string names = GetNameString(gOff["BREquipmentSkinConfig_get_Name"], brp);
                if (names.empty()) names = "BR Equipment";

                std::string finalName = (color == 5) ? ICON_MYTHIC " " + names :
                                        (color == 4) ? ICON_LEGENDARY " " + names :
                                        (color == 3) ? ICON_EPIC " " + names : names;

                brequip_Shadow bre;
                bre.name = finalName;
                bre.ColorID = color;
                bre.EquipmentType = f->EquipmentType;
                bre.IsJetpackWingsuit = f->IsJetpackWingsuit;
                bre.SkinType = f->SkinType;
                bre.AssetID3P = f->AssetID3P;
                bre.BelongtoID = f->BelongtoID;
                bre.CamoID = f->CamoID;
                bre.TailAssetID = f->TailAssetID;
                bre.UIModelID = f->UIModelID;

                brequipment_Shadow.push_back(bre);
            }
        }
        loadBrEquip_Shadow = true;
    }

    auto copyDeadbox = BRDeadboxSkinConfigInstance.get_copy();
    auto copyRoleConf = RoleConfConfigInstance.get_copy();

    if (!brded_Shadow && !copyDeadbox.empty() && !copyRoleConf.empty()) {
        std::string _g = "";

        for (const auto &z : copyDeadbox) {
            if (!z || !Tools::IsPtrValid(z)) continue;

            auto *y = (BRDeadboxSkinFields *)((uintptr_t)z + 0x10);
            if (!y || !Tools::IsPtrValid((void*)y)) continue;

            BRDeadBox[y->ID] = y;
            bool matched = false;

            for (const auto &q : copyRoleConf) {
                if (!q || !Tools::IsPtrValid(q)) continue;

                std::string s = GetNameString(GetRoleConfName, q);
                std::string boxClueName = s + " Deadbox";

                if ((y->ID & 0xFFFFFFF) != 0) {
                    auto fx = (int (*)(void *))(GetDeadBoxIDAddress);
                    if (!Tools::IsPtrValid((void *)fx)) continue;

                    int k = fx(q);

                    auto pushToBrDEAD_Shadow = [&](const std::string &rawName) {
                        if (rawName.empty()) return;

                        auto color = y->ColorID;
                        std::string finalName = (color == 5) ? ICON_MYTHIC " " + rawName :
                                                (color == 4) ? ICON_LEGENDARY " " + rawName :
                                                (color == 3) ? ICON_EPIC " " + rawName : rawName;

                        if (color == 5 || color == 4 || color == 3) {
                            BRD_Shadow brdeadbox;
                            brdeadbox.name = finalName;
                            brdeadbox.ID = y->ID;
                            brdeadbox.DeadBoxEffectAsset = y->DeadBoxEffectAsset;
                            brdeadbox.Flag = y->Flag;
                            brdeadbox.FlagAsset = y->FlagAsset;
                            brdeadbox.ModelAsset3P = y->ModelAsset3P;
                            brdeadbox.ModelAssetUI = y->ModelAssetUI;

                            BrDEAD_Shadow.push_back(brdeadbox);
                        }
                    };

                    if (y->ID == k && !matched) {
                        if (y->ColorID == 5) {
                            _g = boxClueName;
                            pushToBrDEAD_Shadow(boxClueName);
                            matched = true;
                        } else {
                            pushToBrDEAD_Shadow(boxClueName);
                        }
                    }

                    if (matched) break;

                    if (k + 1 == y->ID) {
                        if (y->ColorID == 5 && y->FlagAsset != 0 && !_g.empty()) {
                            std::string variantName = _g + " (Variant)";
                            pushToBrDEAD_Shadow(variantName);
                        }
                    }
                }
            }
        }
        brded_Shadow = true;
    }

    auto copyPlane = BRDropPlaneSkinConfigInstance.get_copy();
    if (!planesDone_Shadow && !copyPlane.empty()) {
        for (const auto &plane : copyPlane) {
            if (!plane || !Tools::IsPtrValid(plane)) continue;

            auto *dropplaneFields = (BRDropPlaneSkinFields *)((uintptr_t)plane + 0x10);
            if (!dropplaneFields || !Tools::IsPtrValid((void*)dropplaneFields)) continue;

            BRDropPlane[dropplaneFields->ID].push_back(dropplaneFields);

            std::string planeName = GetNameString(GetDropPlaneName, plane);
            if (planeName.empty()) continue;

            if (dropplaneFields->ModelAsset1P != 0 && !getplane[planeName]) {
                getplane[planeName] = true;

                auto color = dropplaneFields->ColorID;
                std::string finalName = (color == 5) ? ICON_MYTHIC " " + planeName :
                                        (color == 4) ? ICON_LEGENDARY " " + planeName :
                                        (color == 3) ? ICON_EPIC " " + planeName : planeName;

                BRP_Shadow planeData;
                planeData.name = finalName;
                planeData.ColorID = color;
                planeData.ModelAsset1P = dropplaneFields->ModelAsset1P;
                planeData.ModelAsset3P = dropplaneFields->ModelAsset3P;
                planeData.ModelAssetCutScene = dropplaneFields->ModelAssetCutScene;
                planeData.ModelAssetUI = dropplaneFields->ModelAssetUI;
                planeData.Priority = dropplaneFields->Priority;

                dropplane_Shadow.push_back(planeData);
            }
        }
        planesDone_Shadow = true;
    }

    }
}

void *GameUpdate(void *) {

    while (true) {

        {

      try {

        try {
          static bool liveHooksDone = false;
          if (!liveHooksDone) {
            bool selOk = false, btnOk = false;
            try {
              uintptr_t soff = getOffset("LoadoutCharacterMainControllerNew", "Methods", "_ctor");
              if (soff != 0) {
                uintptr_t saddr = (uintptr_t)getAbsoluteAddress("libunity.so", soff);
                if (saddr != 0) { SAFE_HOOK(saddr, hSelCharCtl, oSelCharCtl); selOk = (oSelCharCtl != nullptr); }
              }
            } catch (...) {}
            try {
              uintptr_t baddr = 0;
              try { baddr = gOff["kAssetDownloadBtnTemplate"]; } catch (...) {}
              if (baddr != 0) { SAFE_HOOK(baddr, hAssetDownloadBtn, oAssetDownloadBtn); btnOk = (oAssetDownloadBtn != nullptr); }
            } catch (...) {}
            try { ResolveSelOffsets(); } catch (...) {}
            
            if (selOk && btnOk) liveHooksDone = true;

            try {
              static bool fxHooksDone = false;
              if (!fxHooksDone) {
                int n = 0;
                try { uintptr_t r = getOffset("FeedBackHUD", "Methods", "ShowDemoAnim"); if (r) { SAFE_HOOK(getAbsoluteAddress("libunity.so", r), hShowDemoAnim, oShowDemoAnim); if (oShowDemoAnim) n++; } } catch (...) {}
                try { uintptr_t r = getOffset("FeedBackHUD", "Methods", "PlayFeedBack"); if (r) { SAFE_HOOK(getAbsoluteAddress("libunity.so", r), hPlayFeedBack, oPlayFeedBack); if (oPlayFeedBack) n++; } } catch (...) {}
                try { uintptr_t r = getOffset("CallingCardHUD", "Methods", "SetCardInfo"); if (r) { SAFE_HOOK(getAbsoluteAddress("libunity.so", r), hSetCardInfo, oSetCardInfo); if (oSetCardInfo) n++; } } catch (...) {}
                try { uintptr_t r = getOffset("CallingCardHUD", "Methods", "ShowCallingCard"); if (r) { SAFE_HOOK(getAbsoluteAddress("libunity.so", r), hShowCallingCard, oShowCallingCard); if (oShowCallingCard) n++; } } catch (...) {}
                
                if (n == 4) fxHooksDone = true;

                try {
                  static bool widHookDone = false;
                  if (!widHookDone) {
                    int w = 0;
                    try { uintptr_t r = getOffset("Weapon", "Methods", "GetWeaponId"); if (r) { SAFE_HOOK(getAbsoluteAddress("libunity.so", r), hGetWeaponIdforKFX, oGetWeaponIdforKFX); if (oGetWeaponIdforKFX) w++; } } catch (...) {}
                    
                    if (w == 1) widHookDone = true;
                  }
                } catch (...) {}
              }
            } catch (...) {}
          }
        } catch (...) {}
        bool act = false;
        try { auto _ait = sBool.find("Skin Activator"); act = (_ait != sBool.end() && _ait->second); } catch (...) {}
        if (act && SkinScanReady()) {
          size_t _wq = 0, _cq = 0;
          try { std::lock_guard<std::mutex> _pl(pendingMutex); _wq = pendingWeaponSkins.size(); _cq = pendingCharacterSkins.size(); } catch (...) {}
          if (_wq || _cq) {
            static int gdN = 0;
            size_t _rw = 0, _rc = 0;
            try { _rw = xConfMap.size(); _rc = ccConfMap.size(); } catch (...) {}

            if ((_wq && _rw == 0) || (_cq && _rc == 0)) {
              if (gdN < 5 || (gdN % 300) == 0) {
                try { if (_wq && _rw == 0) { loadSks.store(false); WeaponsLoad(); _rw = xConfMap.size(); } } catch (...) { ; }
                try { if (_cq && _rc == 0) { CharactersLoad(); _rc = ccConfMap.size(); } } catch (...) { ; }
              }
            }
            if (gdN < 3 || (gdN % 600) == 0) ;
            gdN++;
            try { ProcessWeaponSkins(); } catch (...) { ; }
            try { ProcessCharacterSkins(); } catch (...) { ; }
          }
        }

        try {
          if (SkinScanReady()) {
            size_t _rw2 = 0;
            try { _rw2 = xConfMap.size(); } catch (...) {}
            if (_rw2 == 0 && weaponConfInstance.size() > 0) {
              static int weN = 0;
              if (weN < 6 || (weN % 20) == 0) {
                try { loadSks.store(false); } catch (...) {}
                try { isWeaponChanged.store(true); } catch (...) {}
                try { WeaponsLoad(); } catch (...) {}
                
              }
              weN++;
            }
          }
        } catch (...) {}

        try {
          if (SkinScanReady()) {
            size_t _rc2 = 0;
            try { _rc2 = ccConfMap.size(); } catch (...) {}
            if (_rc2 == 0 && CharacterModelConfigInstance.size() > 0 && RoleConfConfigInstance.size() > 0) {
              static int ceN = 0;
              if (ceN < 6 || (ceN % 20) == 0) {
                try { CharactersLoad(); } catch (...) {}
                
              }
              ceN++;
            }
          }
        } catch (...) {}

        try {
          static auto lastDef = std::chrono::steady_clock::now() - std::chrono::seconds(5);
          auto nowDef = std::chrono::steady_clock::now();
          if (nowDef - lastDef >= std::chrono::seconds(1)) {
            lastDef = nowDef;
            try { getDefID(); } catch (...) {}
          }
        } catch (...) {}
      } catch (...) {}
    }
    if (hookingLoaded) {
    if (!err.empty()) {
    if (err1 == token) {
    if (!getVip.empty()) {

    if (sBool["LoadAllSkin"])
    {
        skinloadv = true;
    }

    if (skinloadv) {

    { static int cgN = 0;
      if (cgN < 8 || (cgN % 100) == 0) {
        
      }
      cgN++;
    }
    if (!loadCharacter &&
    CharacterModelConfigInstance.size() > 0 &&
    itemResourceConfigInstance.size() > 0 &&
    RoleConfConfigInstance.size() > 0)
{

for (auto &skinPtr : RoleSkinConfigInstance.get_copy()) {
    if (!skinPtr || !Tools::IsPtrValid((void*)skinPtr)) continue;

    watchChar WC;
    int originalBaseID = 0;

    WC.name = GetNameString(GetNameRoleSkin, (void *) skinPtr);

    if (WC.name.find("Holo Screensaver") != std::string::npos || WC.name.find("Watch Face") != std::string::npos) {

    if (!Tools::IsPtrValid((void*)((uintptr_t) skinPtr + 0x10))) continue;
    auto baseID = *(uintptr_t*) ((uintptr_t) skinPtr + 0x10);
    if (baseID && Tools::IsPtrValid((void*)baseID)) {
        if (!Tools::IsPtrValid((void*)((uintptr_t) baseID + 0x10))) continue;
        auto getBase = *(uintptr_t*) ((uintptr_t) baseID + 0x10);
        if (getBase && Tools::IsPtrValid((void*)getBase)) {
            originalBaseID = *(int *) ((uintptr_t) getBase + 0x20);
            WC.baseID = *(int *) ((uintptr_t) skinPtr + 0x50);
        }
    }

    }

    fastWatchChar[originalBaseID] = std::vector<watchChar>{WC};
}

    for (auto &CharExe : ExecutionConfConfigInstance.get_copy()) {
        if (!CharExe || !Tools::IsPtrValid((void*)CharExe)) continue;

        auto *exeFields = (exeChar *) ((uintptr_t) CharExe + 0x10);

        auto ExecutionID = exeFields->ExecutionID;
        auto BelongRoleID = exeFields->BelongRoleID;

        if (ExecutionID != 1) {

            fastexeChar[BelongRoleID] = exeFields;

        }

        }

    std::string lastColor5Name = "";

    for (auto &deadboxPtr : BRDeadboxSkinConfigInstance.get_copy()) {
        if (!deadboxPtr || !Tools::IsPtrValid((void*)deadboxPtr)) continue;

        auto *dbFields = (BRDeadboxSkinFields *) ((uintptr_t) deadboxPtr + 0x10);
        bool matchedOnce = false;

        for (auto &rolePtr : RoleConfConfigInstance.get_copy()) {
            if (!rolePtr) continue;

            auto *roleFields = (RoleConfFields *) ((uintptr_t) rolePtr + 0x10);
            std::string roleName = GetNameString(GetRoleConfName, rolePtr);

            if ((dbFields->ID & 0xFFFFFFF) == 0) continue;

            auto getDeadboxID = (int (*)(void *))(GetDeadBoxIDAddress);
            int deadboxID = getDeadboxID(rolePtr);

            if (dbFields->ID == deadboxID && !matchedOnce) {

                auto dumpDeadbox = [&](const std::string &nm) {
                    deadboxF.push_back({nm, {
                        dbFields->ColorID,
                        dbFields->DeadBoxEffectAsset,
                        dbFields->Flag,
                        dbFields->FlagAsset,
                        dbFields->ModelAsset3P,
                        dbFields->ModelAssetUI
                    }});
                };

                if (dbFields->ColorID == 5) {
                    lastColor5Name = roleName;
                    dumpDeadbox(roleName);
                    matchedOnce = true;
                } else {
                    dumpDeadbox(roleName);
                }
            }

            if (matchedOnce) break;

            if (deadboxID + 1 == dbFields->ID) {
                if (dbFields->ColorID == 5 &&
                    dbFields->FlagAsset != 0 &&
                    !lastColor5Name.empty())
                {
                    std::string variantName = lastColor5Name + " A+";
                    deadboxF.push_back({variantName, {
                        dbFields->ColorID,
                        dbFields->DeadBoxEffectAsset,
                        dbFields->Flag,
                        dbFields->FlagAsset,
                        dbFields->ModelAsset3P,
                        dbFields->ModelAssetUI
                    }});
                }
            }
        }
    }

int lastKnownExecID = 0;
int lastKnownWatchID = 0;

for (auto characterPtr : CharacterModelConfigInstance.get_copy()) {
    if (!characterPtr || !Tools::IsPtrValid((void*)characterPtr)) continue;

    auto *charFields = (CharacterModelFields *) ((uintptr_t) characterPtr + 0x10);

    int itemID = charFields->ItemID;

    int modelBag       = charFields->BRBagModel;
    int modelHead      = charFields->BRHeadModel;
    int modelLobby     = charFields->BRLobby;
    int modelBR        = charFields->BRModel;
    int effectBind     = charFields->BindEffect1P;
    int effectClip     = charFields->ChangeClipEffect1P;
    int defaultModelID = charFields->DefaultModelID;
    int guarder1P      = charFields->Guarder1P;
    int guarder3P      = charFields->Guarder3P;
    int guarderBag     = charFields->GuarderBagModel;
    int guarderHead    = charFields->GuarderHeadModel;
    int guarderLobby   = charFields->GuarderLobby;
    int traitor1P      = charFields->Traitor1P;
    int traitor3P      = charFields->Traitor3P;

    for (auto itemPtr : itemResourceConfigInstance.get_copy()) {
        if (!itemPtr) continue;

        auto *itemFields = (ItemResourceFields *) ((uintptr_t) itemPtr + 0x10);

        int avatarModelID = itemFields->AvatarModelID;

        if (itemID != avatarModelID) continue;

        int fxAsset       = itemFields->FxAssetID;
        int invModelID    = itemFields->InventoryModelID;
        int modelRaw      = itemFields->ModelAssetIDRaw;
        unsigned short sprMini     = itemFields->UIMiniSpriteNameIndex;
        unsigned short sprSmall    = itemFields->UISmallSpriteNameIndex;
        unsigned short sprNormal   = itemFields->UISpriteNameIndex;
        unsigned short sprSquare   = itemFields->UISquareSpriteNameIndex;
        int resourceID    = itemFields->ID;

        for (auto rolePtr : RoleConfConfigInstance.get_copy()) {
            if (!rolePtr || !Tools::IsPtrValid((void*)rolePtr)) continue;

            auto *rc = (RoleConfFields *) ((uintptr_t) rolePtr + 0x10);

            if (rc->ID != resourceID) continue;

            int leftArm       = rc->roleLeftArmID;
            int finalSuit     = rc->roleFinalSuitID;
            int holoID        = rc->roleBasicHologramID;
            int colorID       = rc->ColorID;
            int colorSubID    = rc->ColorSubID;
            int showRare      = rc->ShowRare;
            int levelGroupID  = rc->RoleLvGroupID;
            int rolePackID    = rc->RolePackID;
            int rcIDS         = rc->ID;
            int packID = 0, loadingFrame = 0;
            int exeCID = 0, watchID = 0;

            if (auto it = fastexeChar.find(rc->ID); it != fastexeChar.end()) {
                auto f = it->second;
                exeCID = f->ExecutionID;
            }

            if (auto it = fastWatchChar.find(rc->ID); it != fastWatchChar.end()) {
                auto &f = it->second;
                if (!f.empty()) watchID = f.front().baseID;
            }

            for (auto packPtr : RolePackConfConfigInstance.get_copy()) {
                if (!packPtr) continue;

                auto *packFields = (RolePackFields *) ((uintptr_t) packPtr + 0x10);

                if (packFields->RolePackID != rolePackID) continue;

                if (packFields->LoadingFrame && packFields->LobbySceneType == 0) {
                    packID = packFields->RolePackID;
                    loadingFrame = packFields->LoadingFrame;
                }
            }

            std::string roleName = GetNameString(GetRoleConfName, rolePtr);

            if (roleName.empty()) {
                if (!lastKnownName.empty()) {
                    char suffix = 'A' + emptyNameCount++;
                    roleName = lastKnownName + " " + suffix + "+";

                    exeCID = lastKnownExecID;
                    watchID = lastKnownWatchID;
                } else {
                    roleName = "UnknownName";
                }
            } else {
                lastKnownName = roleName;
                lastKnownExecID = exeCID;
                lastKnownWatchID = watchID;
                emptyNameCount = 0;
            }

            std::string nameKey = roleName + "_" + std::to_string(itemID);
            if (nameCountChar.count(nameKey)) {
                nameCountChar[nameKey]++;
                roleName += " +" + std::to_string(nameCountChar[nameKey]);
            } else {
                nameCountChar[nameKey] = 0;
            }

            std::string finalName;
            if (colorID == 5)      finalName = ICON_MYTHIC    " " + roleName;
            else if (colorID == 4) finalName = ICON_LEGENDARY " " + roleName;
            else if (colorID == 3) finalName = ICON_EPIC      " " + roleName;
            else                   finalName = roleName;

            if (finalName.find("A+") != std::string::npos) {
                rolePackID--;
            }

            charData.push_back({
                finalName,
                {modelBag, modelHead, modelLobby, modelBR, effectBind, effectClip,
                 defaultModelID, guarder1P, guarder3P, guarderBag, guarderHead, guarderLobby, traitor1P, traitor3P},
                {fxAsset, invModelID, modelRaw},
                {sprMini, sprSmall, sprNormal, sprSquare},
                {leftArm, finalSuit, holoID, colorID, colorSubID, showRare, levelGroupID, rolePackID, rcIDS},
                {packID, loadingFrame},
                {exeCID},
                {watchID},
            });

        }

            break;
        }
    }
    {  }

    loadCharacter = true;
}

if (!loadskinhack
    && weaponConfInstance.size() > 0
    && itemInventoryInstance.size() > 0
    && weaponAssetGroupInstance.size() > 0
    && weaponFireEffectInstance.size() > 0
    && weaponExtraInstance.size() > 0
    && killEffectItemInstance.size() > 0
    && mythicArmorInstance.size() > 0
    && mythicSightInstance.size() > 0
    && itemResourceConfigInstance.size() > 0
    && weaponPartAssetGroupConfig.size() > 0) {

        for (auto conf : weaponConfInstance.get_copy()) {
            if (!conf) continue;

            weaponconfFields = (WeaponConfFields*) ((uintptr_t) conf + 0x20);

            pushItems ax;

            ax.conf = conf;
            ax.baseID = *(int *) ((uintptr_t) conf + 0x34);
            ax.confID = *(int *) ((uintptr_t) conf + 0x40);

            ax.weaponConfCopyAll.push_back(weaponconfFields);

            getItemsP.push_back(ax);

        }

        for (auto item : itemInventoryInstance.get_copy()) {
            if (!item) continue;

            auto itemIDbase = *(int *) ((uintptr_t) item + 0x20);

            for (auto& s : getItemsP) {

                    int itemBase;
                    int itemBaseModified;
                    int EWeaponName;
                    if (s.baseID == itemIDbase) {
                    itemBase =  *(int *) ((uintptr_t) item + 0x20);
                    itemBaseModified = itemBase + 200;
                    EWeaponName = *(int *) ((uintptr_t) item + 0x10);
                    s.eWeaponName = EWeaponName;
                    s.itemBase = itemBase;
                    s.itemBaseModified = itemBaseModified;
                    }

                    if (s.confID == itemIDbase) {
                    auto confcolorID = *(uint8_t *) ((uintptr_t) s.conf + 0x22);
                    auto itemIDskin2 = *(int *) ((uintptr_t) item + 0x24);
                    auto itemIDskin3 = *(int *) ((uintptr_t) item + 0x28);

                    std::string AName;
                    std::string getName = GetNameString(WeaponConfName, s.conf);

                    if (confcolorID == 5) {
                    AName += ICON_MYTHIC " " + getName;
                    } else if (confcolorID == 4) {
                    AName += ICON_LEGENDARY " " + getName;
                    } else if (confcolorID == 3) {
                    AName += ICON_EPIC " " + getName;
                    } else {

                    }

                    if (nameA.find(AName) != nameA.end()) {
                        nameA[AName] = AName;
                    } else {
                        nameA[AName] = AName;
                    }

                    int confbaseskin = 0, confSkinID = 0, confBrocastID = 0, confColorID = 0;
                    if (s.confID == itemIDbase) {
                    confbaseskin = ReadInt(s.conf, 0x34);
                    confColorID = ReadByte(s.conf, 0x22);
                    confSkinID = ReadInt(s.conf, 0x38);
                    confBrocastID = ReadInt(s.conf, 0x3C);
                    }

                    if (!nameA[AName].empty()) {
                    s.AName = nameA[AName];
                    s.confcolorID = confcolorID;
                    s.itemIDskin2 = itemIDskin2;
                    s.itemIDskin3 = itemIDskin3;
                    s.confbaseskin = confbaseskin;
                    s.confColorID = confColorID;
                    s.confSkinID = confSkinID;
                    s.confBrocastID = confBrocastID;
                    }

                    }

            }

        }

        for (auto asset : weaponAssetGroupInstance.get_copy()) {
            if (!asset) continue;
            auto assetID = *(int *) ((uintptr_t) asset + 0x44);

            for (auto& s : getItemsP) {

            if (s.itemIDskin2 == assetID) {
            s.assetID = assetID;
            }
            }

        }

        for (auto gunflame : GunFlameItemConfInstance.get_copy()) {
             if (!gunflame) continue;

             if (!Tools::IsPtrValid(gunflame)) continue;
              int gSkinB = *(int*)((uintptr_t)gunflame + 0x30);
              int gFlameB = *(int*)((uintptr_t)gunflame + 0x18);

             for (auto& s : getItemsP) {

             if (gSkinB > 0 && gSkinB == s.confID) {
             if (s.fireIds == 0 && gFlameB != 0) ;
              s.fireIds = gFlameB;
             }

             }

        }

        int mythicArmor = 0, deadReplay = 0, killEffect = 0, extraOrig = 0;
           for (auto extra : weaponExtraInstance.get_copy()) {
              if (!extra) continue;

                 weaponextraFields = (WeaponConfExtraFields*) ((uintptr_t) extra + 0x10);

                 for (auto& s : getItemsP) {

                 auto extraID = weaponextraFields->ID;

                 if (s.baseID == extraID) {
                     extraOrig = weaponextraFields->ID;
                     s.extraOrig = extraOrig;
                     s.weaponConfExtras.push_back(weaponextraFields);
                 }

                 if (s.confID == extraID) {

                     deadReplay = weaponextraFields->DefaultDeadReplayEffectId;
                     killEffect = weaponextraFields->DefaultKillEffectId;
                     s.deadReplay = deadReplay;
                     s.killEffect = killEffect;
                      if (weaponextraFields->FireEffectGroupID != 0) {
                        if (s.fireIds == 0) ;
                        s.fireIds = weaponextraFields->FireEffectGroupID;
                      }
                     s.weaponConfExtras.push_back(weaponextraFields);

                 }

                 }

            }

            { static int rxN = 0;
              for (auto& s : getItemsP) {
                if (s.AName.find(ICON_MYTHIC) == std::string::npos) continue;
                int grp = 0;
                for (auto item : itemInventoryInstance.get_copy()) {
                  if (!item) continue;
                  if (*(int*)((uintptr_t)item + 0x20) == s.confID) { grp = *(int*)((uintptr_t)item + 0x24); break; }
                }
                int rf = 0;
                if (grp != 0) { auto gf = fastWeaponAssetGroup.find(grp); if (gf != fastWeaponAssetGroup.end() && gf->second && gf->second->FireEffectGroupID != 0) rf = gf->second->FireEffectGroupID + 1; }
                if (rf != 0) { if (s.fireIds != rf && rxN < 20) { rxN++; ; } s.fireIds = rf; }
              } }
                                for (auto armor : mythicArmorInstance.get_copy()) {
                                    if (!armor) continue;

                                    mythicarmorFields = (MythicArmorFields*) ((uintptr_t) armor + 0x10);

                                    auto armorassetID = mythicarmorFields->AssetID;
                                    auto secondTab = mythicarmorFields->SecondTab;
                                    auto thirdTab = mythicarmorFields->ThirdTab;

                                    for (auto& s : getItemsP) {

                                    if (s.itemIDskin3 == secondTab) {
                                        if (thirdTab == 5 || thirdTab == 3) {
                                            if (s.AName.find(ICON_MYTHIC) != std::string::npos) {
                                            gunArmorMap[secondTab].addArmor(armorassetID);
                                            }
                                        }
                                    }
                                    }

                                }

                                for (auto& s : getItemsP) {
                                        if (s.AName.find(ICON_MYTHIC) != std::string::npos) {

                                            auto it = gunArmorMap.find(s.itemIDskin3);
                                            if (it != gunArmorMap.end()) {

                                                MythicArmor armor = it->second;

                                                s.mythicArmor1 = armor.level1;
                                                s.mythicArmor2 = armor.level2;

                                             }
                                        }
                                    }

                                for (auto sight : mythicSightInstance.get_copy()) {
                                    if (!sight || !Tools::IsPtrValid((void*)sight)) continue;
                                    if (!Tools::IsPtrValid((void*)((uintptr_t)sight + 0x14)) || !Tools::IsPtrValid((void*)((uintptr_t)sight + 0x38))) continue;

                                    auto sightID = *(int*)((uintptr_t)sight + 0x14);
                                    auto equipArray = *(Array<int>**)((uintptr_t)sight + 0x38);

                                    if (equipArray && Tools::IsPtrValid((void*)equipArray) && equipArray->getLength() > 0 && Tools::IsPtrValid((void*)equipArray->m_Items)) {
                                        int lastElementIndex = equipArray->getLength() - 1;
                                        if (lastElementIndex < 0) lastElementIndex = 0;
                                        int skinID = equipArray->m_Items[lastElementIndex];

                                        gunSightsMap[skinID].addSight(sightID);

                                    }

                                }

                                for (auto& s : getItemsP) {
                                        if (s.AName.find(ICON_MYTHIC) != std::string::npos) {

                                            auto it = gunSightsMap.find(s.itemIDskin3);
                                            if (it != gunSightsMap.end()) {

                                                MythicSights sights = it->second;

                                                s.sightMythic1 = sights.level1;
                                                s.sightMythic2 = sights.level2;
                                                s.sightMythic3 = sights.level3;

                                             }
                                        }
                                    }

                              for (auto wKilling : killEffectItemInstance.get_copy()) {
                                  if (!wKilling || !Tools::IsPtrValid((void*)wKilling)) continue;
                                  killeffectFields = (KillEffectItemFields*) ((uintptr_t) wKilling + 0x10);
                                  for (auto& s : getItemsP) {

                                  auto equipArray = *(Array<int> **) ((uintptr_t) wKilling + 0x90);

                                  int canEquip = 0;
                                  if (equipArray && Tools::IsPtrValid((void*)equipArray) && equipArray->getLength() > 0 && Tools::IsPtrValid((void*)equipArray->m_Items)) {
                                  canEquip = equipArray->m_Items[equipArray->getLength() - 1];
                                  }

                                  auto realAssetIDs_1 = *(Array<int> **) ((uintptr_t) wKilling + 0x10);
                                  int lastAssetID = 0, lastAssetID2 = 0, lastAssetID3 = 0;
                                  if (realAssetIDs_1 && Tools::IsPtrValid((void*)realAssetIDs_1) && realAssetIDs_1->getLength() >= 3 && Tools::IsPtrValid((void*)realAssetIDs_1->m_Items)) {
                                  lastAssetID = realAssetIDs_1->m_Items[0];
                                  lastAssetID2 = realAssetIDs_1->m_Items[1];
                                  lastAssetID3 = realAssetIDs_1->m_Items[2];
                                  }

                                  if (s.itemIDskin3 == canEquip) {
                                      if (s.AName.find(ICON_MYTHIC) != std::string::npos) {
                                          s.killEffect = lastAssetID;
                                          s.killEffect2 = lastAssetID2;
                                          s.killEffect3 = lastAssetID3;
                                      }
                                  }

                                  }
                              }

                              unsigned short spr1 = 0;
                              unsigned short spr2 = 0;
                              unsigned short spr3 = 0;
                              unsigned short spr4 = 0;
                              { static bool kSt = false; if (!kSt) { kSt = true;
                                 int m = 0, k = 0; for (auto& s : getItemsP) if (s.AName.find(ICON_MYTHIC) != std::string::npos) { m++; if (s.killEffect != 0) k++; }
                                 ; } }
                               int xItem1 = 0, xItem2 = 0, xItem3 = 0;
                              for (auto itemResource : itemResourceConfigInstance.get_copy()) {
                              if (!itemResource) continue;
                              itemFields = (ItemResourceFields*) ((uintptr_t) itemResource + 0x10);
                              for (auto& s : getItemsP) {
                              auto checkItem = itemFields->ID;

                              auto sItem1 = itemFields->FxAssetID;
                              auto sItem2 = itemFields->InventoryModelID;
                              auto sItem3 = itemFields->ModelAssetIDRaw;

                              auto sprite1 = itemFields->UIMiniSpriteNameIndex;
                               auto sprite2 = itemFields->UISmallSpriteNameIndex;
                              auto sprite3 = itemFields->UISpriteNameIndex;
                              auto sprite4 = itemFields->UISquareSpriteNameIndex;

                              if (checkItem == s.confID) {
                              s.xItem1 = sItem1;
                              s.xItem2 = sItem2;
                              s.xItem3 = sItem3;

                              s.spr1 = sprite1;
                              s.spr2 = sprite2;
                              s.spr3 = sprite3;
                              s.spr4 = sprite4;

                              }
                              }
                              }

                              for (auto part : weaponPartAssetGroupConfig) {
                                  if (!part) continue;
                                  weaponpartAsset = (WeaponPartAsset*) ((uintptr_t) part + 0x10);

                                  for (auto& s : getItemsP) {
                                      if (weaponpartAsset->WeaponItemID == s.itemIDskin3) {
                                          s.weaponsParts.push_back(weaponpartAsset);
                                      }
                                  }
                              }

for (auto& s : getItemsP) {
    if (!s.AName.empty() || s.itemIDskin2 != 0 || s.confColorID == 5 || s.confColorID == 4 || s.confColorID == 3) {

        fireAll.insert(s.fireIds);
        killAll.insert(s.killEffect2);

        if (s.eWeaponName == -1) {
        s.eWeaponName = 0;
        }
        itemData.push_back({s.AName,
            {s.itemBase, s.itemIDskin2, s.itemIDskin3, s.itemBaseModified, s.eWeaponName},
            {s.confbaseskin, s.confColorID, s.confID, s.confBrocastID},
            {s.extraOrig, s.mythicArmor1, s.sightMythic1, s.deadReplay, s.killEffect, s.killEffect2, s.killEffect3, s.sightMythic2, s.sightMythic3, s.mythicArmor2},
            {s.assetID, s.fireIds},
            {s.xItem1, s.xItem2, s.xItem3},
            {s.spr1, s.spr2, s.spr3, s.spr4},
            s.weaponsParts,
            s.weaponConfExtras,
            s.weaponConfCopyAll
        });

    }
}

  if (!WeaponCamoInstance.empty()) {
    std::unordered_set<std::string> seenNames;

    for (auto camo : WeaponCamoInstance.get_copy()) {
        if (!camo || !Tools::IsPtrValid(camo)) continue;

        uint8_t CamoType = *(uint8_t*) ((uintptr_t) camo + 0x10);

        if (CamoType == 2) {

            auto EName = *(uintptr_t *) ((uintptr_t) camo + 0x38);
            std::string getName = ReadHalfString(EName);

            if (getName.empty()) {
                uintptr_t altStr = *(uintptr_t*)((uintptr_t)camo + 0x50);
                if (altStr && Tools::IsPtrValid((void*)altStr)) {
                    getName = ((String*)altStr)->CString();
                }
            }

            if (getName.empty()) continue;

            std::string prefix = "LOC_CAMOSCONF_";
            if (getName.rfind(prefix, 0) == 0) {
                getName.erase(0, prefix.length());
            }

            if (seenNames.insert(getName).second) {
                auto CamoItemID = *(int *) ((uintptr_t) camo + 0x18);
                auto TextureAssetID = *(int *) ((uintptr_t) camo + 0x28);
                auto TextureSpecialAssetID = *(int *) ((uintptr_t) camo + 0x2C);

                WeaponCams.push_back({getName, TextureAssetID, TextureSpecialAssetID, CamoItemID});

                appendCamoToBatch(getName, TextureAssetID, TextureSpecialAssetID, CamoItemID);
            }

        }
    }
}

        loadskinhack = true;
    }

    if (!loadFastChar && loadCharacter &&
    CharacterModelConfigInstance.size() > 0 &&
    itemResourceConfigInstance.size() > 0 &&
    RoleConfConfigInstance.size() > 0 &&
    RoleSkinConfigInstance.size() > 0 &&
    RolePackConfConfigInstance.size() > 0 &&
    BRDeadboxSkinConfigInstance.size() > 0)
    {

    for (auto charModel : CharacterModelConfigInstance.get_copy()) {
        if (!charModel) continue;
        characterfields = (CharacterModelFields *) ((uintptr_t) charModel + 0x10);
        fastCharacterModel[characterfields->Traitor1P] = characterfields;
        fastCharacterModel[characterfields->Traitor3P] = characterfields;
        fastCharacterModel[characterfields->DefaultModelID] = characterfields;
        fastCharacterModel[characterfields->BRModel] = characterfields;
        if (characterfields->ItemID) fastCharacterModel[(int)(characterfields->ItemID & 0xFFFFFFFF)] = characterfields;
        }

    for (auto roles : RoleConfConfigInstance.get_copy()) {
        if (!roles) continue;
        RoleConfFields *roleF = (RoleConfFields*)((uintptr_t) roles + 0x10);
        fastRoleConf[roleF->ID] = roleF;
        }

    for (auto pack : RolePackConfConfigInstance.get_copy()) {
        if (!pack) continue;
        packfields = (RolePackFields*)((uintptr_t) pack + 0x10);
        fastRolePack[packfields->RolePackID] = packfields;
     }

    loadFastChar = true;
    }

   if (!loadFastSkin && loadskinhack
    && weaponConfInstance.size() > 0
    && itemInventoryInstance.size() > 0
    && weaponAssetGroupInstance.size() > 0
    && weaponFireEffectInstance.size() > 0
    && weaponExtraInstance.size() > 0
    && killEffectItemInstance.size() > 0
    && mythicArmorInstance.size() > 0
    && mythicSightInstance.size() > 0
    && itemResourceConfigInstance.size() > 0) {

              for (auto item : itemInventoryInstance.get_copy()) {
                  if (!item) continue;
                    item2Fields = (Item2InventoryFields*) ((uintptr_t) item + 0x10);
                    fastItem2[item2Fields->ItemID] = item2Fields;
              }

              for (auto conf : weaponConfInstance.get_copy()) {
                if (!conf) continue;
                    weaponconfFields = (WeaponConfFields*) ((uintptr_t) conf + 0x20);
                    fastWeaponConf[weaponconfFields->ID] = weaponconfFields;
              }

              for (auto extra : weaponExtraInstance.get_copy()) {
                if (!extra) continue;
                weaponextraFields = (WeaponConfExtraFields*) ((uintptr_t) extra + 0x10);
                fastWeaponExtra[weaponextraFields->ID] = weaponextraFields;
                }

                for (auto asset : weaponAssetGroupInstance.get_copy()) {
                if (!asset) continue;
                    weaponAssetFields = (WeaponAssetGroupFields*) ((uintptr_t) asset + 0x40);
                fastWeaponAssetGroup[weaponAssetFields->Id] = weaponAssetFields;
                }

                for (auto itemResource : itemResourceConfigInstance.get_copy()) {
                if (!itemResource) continue;
                itemFields = (ItemResourceFields*) ((uintptr_t) itemResource + 0x10);

                fastItemResource[itemFields->ID] = itemFields;
                }

            loadFastSkin = true;
          }

          if (loadskinhack && loadCharacter && loadFastChar && loadFastSkin) {

             return nullptr;
          }

         SafeSleep(seconds(3));

            skinloadv = false;
            }
       }}}}

        SafeSleep(seconds(3));
    }
    return nullptr;
}
