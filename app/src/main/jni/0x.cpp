#include "SafeSig.h"
#include <jni.h>
#include <string>
#include <iostream>
#include <sstream>
#include <fstream>
#include <thread>
#include <mutex>
#include <chrono>
#include <ctime>
#include <cstdlib>
#include <cstdio>
#include <cstring>
#include <cstdint>
#include <cstdarg>
#include <dlfcn.h>
#include <unistd.h>
#include <sys/stat.h>
#include <sys/mman.h>
#include <sys/types.h>
#include <fcntl.h>
#include <android/log.h>
#include <dirent.h>
#include <vector>
#include <map>
#include <set>
#include <atomic>
#include <cmath>
#include <pthread.h>
#include <setjmp.h>
#include <signal.h>
#include <EGL/egl.h>
#include <GLES3/gl3.h>
#include <curl/curl.h>
#include <openssl/rsa.h>
#include <openssl/pem.h>
#include <openssl/evp.h>
#include <openssl/err.h>
#include <openssl/md5.h>
#include <iomanip>
#include <unwind.h>
#include <unordered_set>
#include <libzip/zip.h>
#include <sys/wait.h>
#include <regex>
#include <queue>
#include <condition_variable>
#include <algorithm>
#include <functional>
#include <sys/ptrace.h>

typedef int64_t __int64;
typedef int16_t __int16;
typedef unsigned __int128 uint128_t;

#include <stdio.h>
#include <stdarg.h>
#include <mutex>
#include <time.h>

std::mutex logMutex;

void LogToFile(const char *format, ...) {

    std::lock_guard<std::mutex> lock(logMutex);

    FILE *logFile = fopen("/sdcard/log.txt", "a");
    if (logFile) {

        time_t now = time(nullptr);
        struct tm *t = localtime(&now);
        if (t) {
            fprintf(logFile, "[%02d:%02d:%02d pid=%d] ", t->tm_hour, t->tm_min, t->tm_sec, (int)getpid());
        }
        va_list args;
        va_start(args, format);
        vfprintf(logFile, format, args);
        fprintf(logFile, "\n");
        va_end(args);

        fclose(logFile);
    }
}

void LogFile(const char* txt)
{
    FILE* fp = fopen("/sdcard/log_extra.txt", "a");
    if (!fp) return;
    fputs(txt, fp);
    fclose(fp);
}

std::string GetFilesDirPath();

static uintptr_t g_libUnityBase = 0, g_libUnityEnd = 0;
static uintptr_t g_myLibBase = 0, g_myLibEnd = 0;
static uintptr_t g_anogsBase = 0, g_anogsEnd = 0;
static uintptr_t g_il2cppBase = 0, g_il2cppEnd = 0;
static sigjmp_buf g_touchJmp;
static volatile sig_atomic_t g_inTouchGuard = 0;
static bool g_touchCrashed = false;

#include "Includes/obfuscate.h"
#include "Includes/Logger.h"
#include "Includes/KittyMemory/MemoryPatch.h"
#include "Includes/Macros.h"
#include "Includes/Utils.h"
#include "ImGui/Call_ImGui.h"
#include "ImGui/imgui_internal.h"
#include "Includes/BStructs/Call_Structs.h"

#include "Includes/Il2Cpp.h"
#include "Includes/OxFADED/oxorany.h"
#include "Includes/OxFADED/oxorany_include.h"
#include "Includes/OxFADED/StrEnc.h"
#include "Includes/OxFADED/json.hpp"
#include "Includes/OxFADED/md5.h"
#include "Includes/enc/base64.h"
#include "Includes/Tools2.h"
#include "Links.h"

#include "sleeputils.h"

#include "IMAGE/IMG/ImageTools.h"

#include "FONT/Eternal.h"
#include "FONT/orbitron.h"
#include "FONT/BOPS.h"

#include "FONT/FontAwesomeFunc.h"
#include "FONT/FontAwesome.h"
#include "FONT/NotoR.h"
#include "FONT/NotoSC.h"
#include "FONT/NotoKR.h"

#define SLEEP_TIME (1000LL / 2LL)

inline std::string dumpS         = Links::DUMP_ZIP_URL;
inline std::string modifiedDumpS = Links::DUMP_PHP_URL;

JavaVM* VM = nullptr;
uintptr_t m_Anogs = 0, m_unity = 0;

bool clearMousePos = true;
bool bValid = false;
bool loadKey = false;
std::string EXP, getVip, errMsg, err;
std::string err1 = "sENC";
std::string token = "d";
std::string ExpirationLong, CurrentTimeLong;
char logintext[32];
bool hookingLoaded = false;
int dumperload = 0;

std::atomic<bool> memAccess{false};
std::atomic<bool> codeAccess{false};
static int onlineNow;
float toastTimer = 0.0f;
int toastType = 0;
static float percent1 = 0.0f;

bool chksig = false;
static float remainingTime = 300.0f;
bool loadFtsMode = false;
std::string Set_DeviceModel = "";
std::string Set_DeviceBrand = "";
std::string Set_HWID = "";
std::string Set_CurrentHash = "";
int Set_Width = 0;
int Set_Height = 0;
static std::set<std::string> localFavorites;
static bool favoritesLoaded = false;
std::string ImGuiStatusMod = "";

int onlineHours = 0;
int onlineMinutes = 0;
int onlineSeconds = 0;
bool skinloadv = false;

pthread_barrier_t ourFtsBarrier;
pthread_barrier_t ourNNBarrier;

void ShowToastCenter(int type) {
    toastType = type;
    toastTimer = 4.0f;
}
SafeMap<std::string, bool> sBool;
SafeMap<std::string, bool> sPrevBool;
SafeMap<std::string, bool> xBool;
SafeMap<std::string, int> sInt;
SafeMap<std::string, float> sFloat;

#include "Features/LiteFeats.h"

ImFont* notosan;

const char *armTrue = "20 00 80 D2 C0 03 5F D6";
const char *armFalse = "00 00 80 D2 C0 03 5F D6";
const char *armNop = "1F 20 03 D5";

std::string armLDR = "40 00 00 1C C0 03 5F D6";

#include "SafeVector.h"

SafeVector<void *> itemInventoryInstance        ("itemInventoryInstance");
SafeVector<void *> weaponExtraInstance           ("weaponExtraInstance");
SafeVector<void *> weaponFireEffectInstance      ("weaponFireEffectInstance");
SafeVector<void *> weaponConfInstance            ("weaponConfInstance");
SafeVector<void *> weaponAssetGroupInstance      ("weaponAssetGroupInstance");
SafeVector<void *> mythicArmorInstance           ("mythicArmorInstance");
SafeVector<void *> mythicSightInstance           ("mythicSightInstance");
SafeVector<void *> killEffectItemInstance        ("killEffectItemInstance");
SafeVector<void *> weaponSkinConfigInstance      ("weaponSkinConfigInstance");
SafeVector<void *> itemResourceConfigInstance    ("itemResourceConfigInstance");
SafeVector<void *> weaponPartAssetGroupConfig    ("weaponPartAssetGroupConfig");
SafeVector<void *> LethalandTacticalInstance     ("LethalandTacticalInstance");
SafeVector<void *> BRWeaponConfigInstance        ("BRWeaponConfigInstance");
SafeVector<void *> BREquipmentSkinInstance       ("BREquipmentSkinInstance");
SafeVector<void *> BRProfessionChipInstance      ("BRProfessionChipInstance");
SafeVector<void *> BRProfessionChipSkinInstance  ("BRProfessionChipSkinInstance");

SafeVector<void *> CharacterModelConfigInstance  ("CharacterModelConfigInstance");
SafeVector<void *> ExecutionConfConfigInstance   ("ExecutionConfConfigInstance");
SafeVector<void *> RoleConfConfigInstance        ("RoleConfConfigInstance");
SafeVector<void *> WeaponCamoInstance            ("WeaponCamoInstance");
SafeVector<void *> RoleSkinConfigInstance        ("RoleSkinConfigInstance");
SafeVector<void *> RolePackConfConfigInstance    ("RolePackConfConfigInstance");
SafeVector<void *> BRDeadboxSkinConfigInstance   ("BRDeadboxSkinConfigInstance");
SafeVector<void *> BRDropPlaneSkinConfigInstance ("BRDropPlaneSkinConfigInstance");
SafeVector<void *> GunFlameItemConfInstance      ("GunFlameItemConfInstance");
SafeVector<void *> RoleBaseCharacterInstance     ("RoleBaseCharacterInstance");
SafeVector<void *> LoadoutWeaponsweaponid        ("LoadoutWeaponsweaponid");
SafeVector<void *> AssetDownloadBtnTemplate      ("AssetDownloadBtnTemplate");
SafeVector<void *> VehicleSkinConfInstance       ("VehicleSkinConfInstance");

#ifndef SAFE_HOOK

#define SAFE_HOOK(addr, hook, orig) do { \
    uintptr_t _ha = (uintptr_t)(addr); \
    if (_ha != 0 && (orig) == nullptr) { \
        A64HookFunction((void*)_ha, (void*)(hook), (void**)&(orig)); \
        ; \
    } else { \
        ; \
    } \
} while (0)
#endif

#define SAFE_HOOK_RVA(lib, cls, cat, name, hook, orig) \
    do { uintptr_t _rva = getOffset(cls, cat, name); \
        ; \
        if (_rva) { SAFE_HOOK(getAbsoluteAddress(lib, _rva), hook, orig); } \
        else { ; } \
    } while (0)

#define HOOK_INSTANCE(name, vector_name) \
void (*o##name)(void *thiz); \
void h##name(void *thiz) { \
    if (!o##name) return; \
 \
    if (thiz != NULL) { \
         \
        if (std::find(vector_name.begin(), vector_name.end(), thiz) == vector_name.end()) { \
            vector_name.push_back(thiz); \
        } \
    } \
    o##name(thiz); \
}

namespace Edit {

    bool String(String* target, const char* newText)
    {
        if (!target || !newText)
            return false;

        const int maxLen = target->getLength();

        uint16_t* dst = &target->start_char;
        int len = 0;
        const unsigned char* src = (const unsigned char*)newText;

        while (*src && len < maxLen)
        {
            unsigned char c = *src;
            if (c < 0x80)
            {
                dst[len++] = c;
                src++;
            }
            else if ((c & 0xE0) == 0xC0)
            {
                dst[len++] = ((c & 0x1F) << 6) | (src[1] & 0x3F);
                src += 2;
            }
            else if ((c & 0xF0) == 0xE0)
            {
                dst[len++] = ((c & 0x0F) << 12) | ((src[1] & 0x3F) << 6) | (src[2] & 0x3F);
                src += 3;
            }
            else
            {

                src += 4;
            }
        }

        dst[len] = 0;
        target->length = len;

        return true;
    }

}

#include "Includes/OxFADED/json.hpp"
using json = nlohmann::json;

#include "Includes/native.h"
#include "StringHook.h"
#include "loadDump.h"
#include "Online.h"
#include "ImGuiRqd.h"
#include "Offsets.h"
#include "btnFunc.h"
#include "Features/Fields.h"
#include "Menu.h"
#include "Features/Skins.h"
#include "Features/StructSDK.h"
#include "Features/DrawESP.h"
#include "mem.h"
#include "Hooking.h"
#include "Features/Feats.h"
#include "CallInstance.h"

void BuildSkinList() {
    if (weaponConfInstance.empty()) return;
    std::vector<void*> snap = weaponConfInstance.get_copy();
    std::unordered_map<std::string, SkinListEntry> tmp;
    for (void* conf : snap) {
        if (!conf || !Tools::IsPtrValid((void*)conf)) continue;
        uint8_t color = *(uint8_t*)((uintptr_t)conf + 0x22);
        if (color != 5 && color != 4 && color != 3) continue;
        std::string getName = GetNameString(WeaponConfName, conf);
        if (getName.empty()) continue;
        std::string full = (color == 5) ? (std::string(ICON_MYTHIC) + " " + getName) :
                           (color == 4) ? (std::string(ICON_LEGENDARY) + " " + getName) :
                                         (std::string(ICON_EPIC) + " " + getName);
        int base = *(int*)((uintptr_t)conf + 0x34);
        tmp.emplace(full, SkinListEntry{full, base});
    }
    if (!tmp.empty()) {
        std::lock_guard<std::mutex> lock(g_SkinListMutex);
        g_SkinList.swap(tmp);
    }
}

void* SkinScanThread(void*) {
    while (codeAccess.load()) {
        if (sBool["InitializeSkin"]) {
            sBool["InitializeSkin"] = false;
            InitializeAllConfigsViaCtor();
            BuildSkinList();
            { std::lock_guard<std::mutex> lock(g_SkinListMutex); ; }
            try { profession_ShadowPort(); } catch (...) { ; }
        }
        SafeSleep(ms(200));
    }
    return nullptr;
}

void *runhookonce(void *) {
    while (codeAccess.load()) {

    if (!loadFtsMode) {

    pthread_t GU;
    pthread_t mem;
    pthread_t scanEarly;

    pthread_create(&GU, nullptr, GameUpdate, nullptr);
    pthread_create(&mem, nullptr, memFunc, nullptr);
    pthread_create(&scanEarly, nullptr, SkinScanThread, nullptr);

    pthread_detach(GU);
    pthread_detach(mem);
    pthread_detach(scanEarly);

    static constexpr bool kInstallBulletAim = true;
    static constexpr bool kInstallLoadoutHook = true;
    static constexpr bool kInstallSMBOOT = true;

    if (kInstallLoadoutHook) {
    { uintptr_t _rva = getOffset("LoadoutWeaponsController", "Methods", "_ctor");
      if (_rva) { SAFE_HOOK(getAbsoluteAddress("libunity.so", _rva), hLoadoutWeaponsControllerWeaponID, oLoadoutWeaponsControllerWeaponID); }
      else { ; } }
    } else { ; }

    if (kInstallBulletAim) {
    try { HookingLIB_BulletAim(); } catch (...) { ; }
    } else { ; }

    if (kInstallSMBOOT) {

    try {
    SAFE_HOOK(getAbsoluteAddress("libunity.so", getOffset("Weapon", "Methods", "GetFireRadius")), hGetFireRadius, oGetFireRadius);
    SAFE_HOOK(getAbsoluteAddress("libunity.so", getOffset("Weapon", "Methods", "GetFireRadius_Normal")), hGetFireRadius_Normal, oGetFireRadius_Normal);
    SAFE_HOOK(getAbsoluteAddress("libunity.so", getOffset("PlayerController", "Methods", "GetAssitAimSpeed")), hk_SmoothAim, orig_GetAssitAimSpeed);
    } catch (...) {

    }
    } else { ; }

    static constexpr bool kInstallKillFxHooks = true;
    if (kInstallKillFxHooks) {
    SAFE_HOOK_RVA("libunity.so", "WeaponPromotionInfo", "Methods", "GetCurrentWeaponKillEffect", hGetCurrentWeaponKillEffect, oGetCurrentWeaponKillEffect);
    SAFE_HOOK_RVA("libunity.so", "Weapon", "Methods", "GetWeaponId", hGetWeaponIdforKFX, oGetWeaponIdforKFX);

    }

    if (statusModStep == 3 && ImGuiStatusMod == "Bypass and Hook Features is loaded...") {
        ImGuiStatusMod = "All hooks are now active.";
        statusModStep = 4;
    }

    loadFtsMode = true;
    }

    if (loadFtsMode) {
        break;
        }

    SafeSleep(seconds(1));
    }
    return nullptr;
}

void TakeScreenshot(int width, int height, const char* savePath) {

    int size = width * height * 4;
    unsigned char* pixels = new unsigned char[size];

    glReadPixels(0, 0, width, height, GL_RGBA, GL_UNSIGNED_BYTE, pixels);

    stbi_flip_vertically_on_write(1);

    int stride = width * 4;
    int success = stbi_write_png(savePath, width, height, 4, pixels, stride);

    if (success) {
    }

    delete[] pixels;
}

static bool g_unityTouchOk = false;
static void RefreshModuleRanges() {
    char selfBase[128] = {0};
    {
        Dl_info di; memset(&di, 0, sizeof(di));
        if (dladdr((void*)&RefreshModuleRanges, &di)) {
            if (di.dli_fbase && !g_myLibBase) g_myLibBase = (uintptr_t)di.dli_fbase;
            if (di.dli_fname) {
                const char *bn = strrchr(di.dli_fname, '/');
                bn = bn ? bn + 1 : di.dli_fname;
                size_t n = strlen(bn); if (n > 120) n = 120;
                memcpy(selfBase, bn, n); selfBase[n] = 0;
            }
        }
    }
    FILE *fp = fopen("/proc/self/maps", "r");
    if (!fp) return;
    char line[1024];
    while (fgets(line, sizeof(line), fp)) {
        unsigned long long s = 0, e = 0;
        if (sscanf(line, "%llx-%llx", &s, &e) != 2) continue;
        if (strstr(line, "libunity.so")) { if (!g_libUnityBase || s < g_libUnityBase) g_libUnityBase = (uintptr_t)s; if (e > g_libUnityEnd) g_libUnityEnd = (uintptr_t)e; }
        else if (strstr(line, "libanogs.so")) { if (!g_anogsBase || s < g_anogsBase) g_anogsBase = (uintptr_t)s; if (e > g_anogsEnd) g_anogsEnd = (uintptr_t)e; }
        else if (strstr(line, "libil2cpp.so")) { if (!g_il2cppBase || s < g_il2cppBase) g_il2cppBase = (uintptr_t)s; if (e > g_il2cppEnd) g_il2cppEnd = (uintptr_t)e; }
        else if ((selfBase[0] && strstr(line, selfBase)) || strstr(line, "HELLKNOWN")) { if (!g_myLibBase || s < g_myLibBase) g_myLibBase = (uintptr_t)s; if (e > g_myLibEnd) g_myLibEnd = (uintptr_t)e; }
    }
    fclose(fp);
}
static bool ProbeReadable(uintptr_t addr) {
    if (!addr) return false;
    if (g_libUnityBase && (addr < g_libUnityBase || addr >= g_libUnityEnd)) return false;
    uintptr_t page = addr & ~(uintptr_t)0xFFF;
    return msync((void*)page, 1, MS_ASYNC) == 0;
}
EGLBoolean (*old_eglSwapBuffers)(EGLDisplay dpy, EGLSurface surface);
EGLBoolean hook_eglSwapBuffers(EGLDisplay dpy, EGLSurface surface) {

    if (dpy == EGL_NO_DISPLAY || surface == EGL_NO_SURFACE)
        return old_eglSwapBuffers(dpy, surface);

    static std::atomic<bool> initialized{false};
    static std::mutex imguiMutex;

    if (!initialized.load()) {
        std::lock_guard<std::mutex> lock(imguiMutex);
        if (!initialized.load()) {

            IMGUI_CHECKVERSION();
            ImGui::CreateContext();
            ImGuiIO &io = ImGui::GetIO();

            io.ConfigFlags |= ImGuiConfigFlags_NavEnableKeyboard;
            io.ConfigWindowsMoveFromTitleBarOnly = true;

            ImGui::StyleColorsDark();

            ImGui_ImplAndroid_Init();
            ImGui_ImplOpenGL3_Init("#version 300 es");

            LoadTexture();

ImFontConfig cfgOrbit;
cfgOrbit.PixelSnapH = true;
cfgOrbit.MergeMode = false;

io.Fonts->AddFontFromMemoryTTF(
    (void*)BOPS_data,
    BOPS_size,
    25.f,
    &cfgOrbit
);

static const ImWchar icon_ranges[] = { 0xE001, 0xE9E6, 0 };

ImFontConfig cfgIcons;
cfgIcons.PixelSnapH = true;
cfgIcons.MergeMode = true;

io.Fonts->AddFontFromMemoryTTF(
    (void*)FontAwesome_data,
    FontAwesome_size,
    70.f,
    &cfgIcons,
    icon_ranges
);

ImFontConfig cfgNotoBase;
cfgNotoBase.PixelSnapH = true;
cfgNotoBase.MergeMode = false;

notosan = io.Fonts->AddFontFromMemoryTTF(
    (void*)NotoR_data,
    NotoR_size,
    20.f,
    &cfgNotoBase,
    io.Fonts->GetGlyphRangesVietnamese()
);

ImFontConfig cfgMerge;
cfgMerge.PixelSnapH = true;
cfgMerge.MergeMode = true;

io.Fonts->AddFontFromMemoryTTF(
    (void*)NotoSC_data,
    NotoSC_size,
    20.f,
    &cfgMerge,
    io.Fonts->GetGlyphRangesChineseSimplifiedCommon()
);

io.Fonts->AddFontFromMemoryTTF(
    (void*)NotoKR_data,
    NotoKR_size,
    20.f,
    &cfgMerge,
    io.Fonts->GetGlyphRangesKorean()
);

            io.Fonts->Build();
            ImGui_ImplOpenGL3_CreateFontsTexture();

            initialized.store(true);
        }
    }

    {
        EGLint ew = 0, eh = 0;
        if (eglQuerySurface(dpy, surface, EGL_WIDTH, &ew) == EGL_TRUE &&
            eglQuerySurface(dpy, surface, EGL_HEIGHT, &eh) == EGL_TRUE && ew > 0 && eh > 0) {
            Set_Width = (int)ew; Set_Height = (int)eh;
        }
    }

    if (Set_Width <= 0 || Set_Height <= 0)
        return old_eglSwapBuffers(dpy, surface);

    ImGuiIO &io = ImGui::GetIO();
    if (g_unityTouchOk) {
        ImGui_GetTouch(&io, Set_Height);
    } else if (!g_touchCrashed) {
        g_inTouchGuard = 1;
        if (sigsetjmp(g_touchJmp, 1) == 0) {
            ImGui_GetTouch(&io, Set_Height);
            g_inTouchGuard = 0;
            g_unityTouchOk = true;

        } else {

        }
    }
    { static bool f0 = false; if (!f0) { f0 = true; } }
    ImGui_ImplOpenGL3_NewFrame();
    ImGui_ImplAndroid_NewFrame(Set_Width, Set_Height);
    ImGui::NewFrame();

    { static bool fm = false; if (!fm) { fm = true; } }
    RenderMenu();
    { static bool fm2 = false; if (!fm2) { fm2 = true; } }

    if (hookingLoaded && ImGui::GetCurrentContext()) {
        DrawESP(ImGui::GetBackgroundDrawList(), Set_Width, Set_Height);

    }

    if (clearMousePos) {
        io.MousePos = ImVec2(-1, -1);
        clearMousePos = false;
    }

    ImGui::Render();
    ImGui_ImplOpenGL3_RenderDrawData(ImGui::GetDrawData());

    return old_eglSwapBuffers(dpy, surface);
}

struct DevicePair {
    std::string model;
    std::string brand;
    bool operator==(const DevicePair& o) const { return model == o.model && brand == o.brand; }
};

struct DevicePairHash {
    size_t operator()(const DevicePair& d) const {
        return std::hash<std::string>()(d.model) ^ (std::hash<std::string>()(d.brand) << 1);
    }
};

static const std::unordered_set<DevicePair, DevicePairHash> DEVICE_WHITELIST = {
    { "v2061", "vivo" },
    { "2412DPC0AG", "POCO" },
    { "TECNO CK7n", "TECNO" },
    { "2201116SG", "Redmi" },
    { "Infinix X6871", "Infinix" },
    { "2410CRP4CG", "Xiaomi" }
};

static bool IsDeviceWhitelisted(const std::string& model, const std::string& brand) {
    std::string lm = ToLower(model);
    std::string lb = ToLower(brand);
    for (const auto& d : DEVICE_WHITELIST) {
        if (ToLower(d.model) == lm && ToLower(d.brand) == lb) return true;
    }
    return false;
}

size_t writeSign(void* contents, size_t size, size_t nmemb, void* userp) {
    ((std::string*)userp)->append((char*)contents, size * nmemb);
    return size * nmemb;
}

std::string getSelfMD5() {
    Dl_info info;
    if (dladdr((void*)getSelfMD5, &info)) {
        std::ifstream file(info.dli_fname, std::ios::binary);
        if (!file) return "";

        class MD5 hash_gen;
        char buffer[8192];
        while (file.read(buffer, sizeof(buffer)) || file.gcount()) {
            hash_gen.update((unsigned char*)buffer, (MD5::size_type)file.gcount());
        }
        hash_gen.finalize();
        return hash_gen.hexdigest();
    }
    return "";
}

bool verifyWithServer(std::string myHash) {
    CURL* curl;
    CURLcode res;
    std::string readBuffer;
    bool isAuthorized = false;

    curl = curl_easy_init();
    if(curl) {

        curl_easy_setopt(curl, CURLOPT_URL, Links::CHECK_URL);
        curl_easy_setopt(curl, CURLOPT_COOKIE, Links::BYET_COOKIE_FALLBACK);

        std::string libName = Links::LIB_NAME;
        std::string postData = "hash=" + myHash + "&lib_name=" + libName;

        curl_easy_setopt(curl, CURLOPT_POSTFIELDS, postData.c_str());

        curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, writeSign);
        curl_easy_setopt(curl, CURLOPT_WRITEDATA, &readBuffer);

        curl_easy_setopt(curl, CURLOPT_SSL_VERIFYPEER, 0);
        res = curl_easy_perform(curl);

        if(res == CURLE_OK) {

            if(readBuffer == "ANM1") {
                isAuthorized = true;
            }
        }
        curl_easy_cleanup(curl);
    }
    return isAuthorized;
}

bool reportSignature(std::string myHash) {
    CURL* curl;
    CURLcode res;
    std::string readBuffer;
    bool isUpdated = false;

    curl = curl_easy_init();
    if(curl) {

        curl_easy_setopt(curl, CURLOPT_URL, Links::UPDATE_URL);
        curl_easy_setopt(curl, CURLOPT_COOKIE, Links::BYET_COOKIE_FALLBACK);

        std::string postData = "MD5=" + myHash + "&admin_key=" + Links::ADMIN_KEY;
        curl_easy_setopt(curl, CURLOPT_POSTFIELDS, postData.c_str());

        curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, writeSign);
        curl_easy_setopt(curl, CURLOPT_WRITEDATA, &readBuffer);
        curl_easy_setopt(curl, CURLOPT_SSL_VERIFYPEER, 0);

        res = curl_easy_perform(curl);

        if(res == CURLE_OK) {
            if(readBuffer == "XP1") {
                isUpdated = true;
            }
        }
        curl_easy_cleanup(curl);
    }
    return isUpdated;
}

int getOnlineUsersCount(const std::string& brand, const std::string& model, const std::string& hwid) {
    CURL* curl = curl_easy_init();
    if (!curl) return -1;

    int count = -1;
    MemoryStruct chunk = {(char*)malloc(1), 0};

    char* encBrand = curl_easy_escape(curl, brand.c_str(), 0);
    char* encModel = curl_easy_escape(curl, model.c_str(), 0);
    char* encHWID  = curl_easy_escape(curl, hwid.c_str(), 0);

    if (encBrand && encModel && encHWID) {
        std::string postData = "brand=" + std::string(encBrand) +
                               "&model=" + std::string(encModel) +
                               "&hwid="  + std::string(encHWID);

        curl_easy_setopt(curl, CURLOPT_URL, Links::TRACKER_URL);
        curl_easy_setopt(curl, CURLOPT_COOKIE, Links::BYET_COOKIE_FALLBACK);
        curl_easy_setopt(curl, CURLOPT_POST, 1L);
        curl_easy_setopt(curl, CURLOPT_POSTFIELDS, postData.c_str());
        curl_easy_setopt(curl, CURLOPT_NOSIGNAL, 1L);
        curl_easy_setopt(curl, CURLOPT_SSL_VERIFYPEER, 0L);
        curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, WriteMemoryCallback);
        curl_easy_setopt(curl, CURLOPT_WRITEDATA, (void*)&chunk);
        curl_easy_setopt(curl, CURLOPT_TIMEOUT, 10L);

        if (curl_easy_perform(curl) == CURLE_OK && chunk.size > 0) {
            try {
                std::string response(chunk.memory);
                response.erase(std::remove_if(response.begin(), response.end(), ::isspace), response.end());
                if (!response.empty()) count = std::stoi(response);
            } catch (...) { count = -1; }
        }
    }

    if (encBrand) curl_free(encBrand);
    if (encModel) curl_free(encModel);
    if (encHWID) curl_free(encHWID);
    free(chunk.memory);
    curl_easy_cleanup(curl);
    return count;
}

void securityCheck() {
    std::string myModel = Set_DeviceModel.c_str() ? Set_DeviceModel.c_str() : "Unknown";
    std::string myBrand = Set_DeviceBrand.c_str() ? Set_DeviceBrand.c_str() : "Unknown";

    if (!IsDeviceWhitelisted(myModel, myBrand)) {

        if (Set_CurrentHash.empty()) {
            SafeSleep(seconds(1));
            return;
        }

        if (verifyWithServer(Set_CurrentHash)) {

            chksig = false;
        } else {

            chksig = true;
        }

        reportSignature(Set_CurrentHash);
    } else {

        chksig = false;
    }
}

void* onlineUSER(void* arg) {

    while (true) {

        int result = getOnlineUsersCount(Set_DeviceBrand, Set_DeviceModel, Set_HWID);
        if (result >= 0) onlineNow = result;

    }
    return nullptr;
}

static bool SafePatchAbs(const char *tag, uintptr_t absAddr, const char *hex) {
    char lg[160]; snprintf(lg, sizeof(lg), "patch %s target=%llx", tag, (unsigned long long)absAddr);
    FILE *fp = fopen("/proc/self/maps", "r");
    bool ok = false;
    if (fp) {
        char line[1024];
        while (fgets(line, sizeof(line), fp)) {
            unsigned long long s = 0, e = 0; char perms[8] = {0};
            if (sscanf(line, "%llx-%llx %7s", &s, &e, perms) != 3) continue;
            if (absAddr >= s && absAddr + 8 <= e && strstr(line, "libunity.so") && perms[0] == 'r' && perms[2] == 'x') { ok = true; break; }
        }
        fclose(fp);
    }
    if (!ok) { return false; }
    MemoryPatch p = MemoryPatch::createWithHex(absAddr, std::string(hex));
    if (!p.isValid()) { return false; }
    bool r = p.Modify();

    return r;
}
static bool SafeWriteAbs(const char *tag, uintptr_t absAddr, const void *data, size_t len) {
    char lg[160]; snprintf(lg, sizeof(lg), "write %s target=%llx len=%u", tag, (unsigned long long)absAddr, (unsigned)len);
    FILE *fp = fopen("/proc/self/maps", "r");
    bool ok = false;
    if (fp) {
        char line[1024];
        while (fgets(line, sizeof(line), fp)) {
            unsigned long long s = 0, e = 0; char perms[8] = {0};
            if (sscanf(line, "%llx-%llx %7s", &s, &e, perms) != 3) continue;
            if (absAddr >= s && absAddr + len <= e && strstr(line, "libunity.so") && perms[0] == 'r' && perms[1] == 'w') { ok = true; break; }
        }
        fclose(fp);
    }
    if (!ok) { return false; }
    if (KittyMemory::memWrite((void*)absAddr, data, len) == KittyMemory::Memory_Status::SUCCESS) { return true; }

    return false;
}

void *il1(void *) {
    g_BootPhase = 1;

while (!m_unity)
    {
      m_unity = Tools::GetBaseAddress("libunity.so");
      SafeSleep(seconds(1));
    }

    Set_DeviceModel = GetDeviceModel();
    Set_DeviceBrand = GetDeviceBrand();
    std::string uid = Set_DeviceBrand + " " + Set_DeviceModel;
    Set_HWID = GetDeviceUniqueIdentifier(uid.c_str());
    Set_CurrentHash = getSelfMD5();
    g_BootPhase = 2;

    UpdateAllOffset();

    if (TutorialManage_IsTutorial != 0) {
        SafePatchAbs("tut", (uintptr_t)TutorialManage_IsTutorial, armFalse);
    } else {
    }

    for (int vi = 0; vi < 3; vi++) {
        if (SystemSettings_vulkan[vi] != 0)
            SafePatchAbs("vulk", (uintptr_t)SystemSettings_vulkan[vi], "00 00 80 D2 C0 03 5F D6");
        else
            ;
    }

    SAFE_HOOK(dlsym(RTLD_NEXT, "eglSwapBuffers"), hook_eglSwapBuffers, old_eglSwapBuffers);

    if (statusModStep == 1 && ImGuiStatusMod == "Bypass Loaded") {
        ImGuiStatusMod = "Bypass Loaded";
        statusModStep = 2;
    }

    {
        pthread_t oFearly;
        if (pthread_create(&oFearly, nullptr, onlineFunc, nullptr) == 0) pthread_detach(oFearly);
    }

    bool isloadjson = false;

    while (!isloadjson) {
        g_BootPhase = 3; g_BootRetry++;

    std::string xDump = dumpS;
    std::string modifiedDump = modifiedDumpS;

    std::string path;
    std::string jsonFile;

    std::string dir = GetFilesDirPath();
    if (dir.find("com.garena.game.codm") != std::string::npos) {
        jsonFile = "Garena.json";
    } else if (dir.find("com.tencent.tmgp.kr.codm") != std::string::npos) {
        jsonFile = "Korea.json";
    } else if (dir.find("com.vng.codmvn") != std::string::npos) {
        jsonFile = "Vng.json";
    } else if (dir.find("com.activision.callofduty.shooter") != std::string::npos) {
        jsonFile = "Global.json";
    } else {
        SafeSleep(seconds(1));
        strcpy(g_DownloadStatus, "Unknown game dir");
        snprintf(g_LastDlError, sizeof(g_LastDlError), "game dir?-no-match");
        continue;
    }

    isloadjson = playLoadJson(xDump, modifiedDump, jsonFile, NormDir(GetCacheDir()) + jsonFile);

    if (isloadjson)
        break;

    SafeSleep(seconds(1));
}

    if (isloadjson) {

    LoadSkinOffsetsEarly();

    do {
        g_BootPhase = 4;
        hookingLoaded = hooking();
        SafeSleep(seconds(1));
    } while(!hookingLoaded);

    if (hookingLoaded) {

    if (statusModStep == 2 && ImGuiStatusMod == "Bypass Loaded") {
        ImGuiStatusMod = "Bypass and Hook Features is loaded...";
        statusModStep = 3;
    }

    SafeSleep(seconds(4));

    codeAccess.store(true);

    SafeSleep(seconds(1));

    pthread_t x2;
    pthread_t hkonce;
    pthread_t thread;

    pthread_create(&x2, nullptr, onlineUSER, nullptr);
    pthread_create(&hkonce, nullptr, runhookonce, nullptr);
    pthread_create(&thread, NULL, WorkerThread, NULL);

    pthread_detach(x2);
    pthread_detach(hkonce);
    pthread_detach(thread);
    g_BootPhase = 5;

}
}

pthread_exit(nullptr);
return nullptr;
}

#define SPAMSINT0() int __xbypass_any = __LINE__; int any_xbypass = __LINE__; if (!strstr(oxorany("stoler"), oxorany("relots"))) { __xbypass_any--; any_xbypass++; if (__xbypass_any != any_xbypass && strstr(oxorany("better"), oxorany("better"))) { __xbypass_any--; any_xbypass++; if (!strstr(oxorany("learn"), oxorany("nrael"))) { __xbypass_any--; any_xbypass++; if (!strstr(oxorany("first"), oxorany("tsrif"))) { __xbypass_any++; any_xbypass--; if (strstr(oxorany("you"), oxorany("you"))) { __xbypass_any++; any_xbypass--; if (!strstr(oxorany("are"), oxorany("era"))) { __xbypass_any++; any_xbypass--; if (strstr(oxorany("DUMB"), oxorany("DUMB"))) { __xbypass_any = __xbypass_any - any_xbypass; any_xbypass = any_xbypass + __xbypass_any; } else { __xbypass_any = __xbypass_any + any_xbypass; any_xbypass = any_xbypass - __xbypass_any; } } else { __xbypass_any--; any_xbypass++; } } else { __xbypass_any--; any_xbypass++; } } else { __xbypass_any--; any_xbypass++; }  } else { __xbypass_any++; any_xbypass--; } } else { __xbypass_any++; any_xbypass--; } } else { __xbypass_any++; any_xbypass--; } return (__xbypass_any & any_xbypass)

static std::mutex log_mutex;

void LogPureDynamicStackTrace(const char* hook_name, const char* target_str = nullptr) {

    std::lock_guard<std::mutex> lock(log_mutex);

    if (target_str != nullptr) {
    }

    void** frame_pointer;
    asm volatile("mov %0, x29" : "=r"(frame_pointer));

    int depth = 0;

    while (frame_pointer != nullptr) {
        uint64_t lr = (uint64_t)frame_pointer[1];

        if (lr == 0) {
            break;
        }

        Dl_info info;
        if (dladdr((void*)lr, &info)) {
            if (info.dli_fname && strstr(info.dli_fname, "libanogs.so")) {
                uint64_t current_offset = lr - m_Anogs;

                if (info.dli_sname != nullptr) {
                } else {
                }
            } else {
                break;
            }
        } else {
               break;
        }

        frame_pointer = (void**)*frame_pointer;
        depth++;

        if (depth > 64) {
            break;
        }
    }

}

bool IsValidStringPointer(const char* ptr) {
    if (!ptr) return false;

    int nullfd = open("/dev/null", O_WRONLY);
    if (nullfd < 0) return true;

    int result = write(nullfd, ptr, 4);
    close(nullfd);

    return result >= 0;
}

bool IsPureNumeric(const char* str) {
    if (str == nullptr || *str == '\0') return false;

    while (*str) {
        if (!isdigit((unsigned char)*str)) {
            return false;
        }
        str++;
    }
    return true;
}

bool IsHexOrNumeric(const char* str) {
    if (str == nullptr || *str == '\0') return false;

    while (*str) {
        if (!isxdigit((unsigned char)*str)) {
            return false;
        }
        str++;
    }
    return true;
}

bool ShouldSkipLog(const char* str) {
    if (str == nullptr || *str == '\0') return true;

    size_t len = strlen(str);

    if (len < 4) {
        if (strchr(str, '.') || strchr(str, '=')) {
            return true;
        }
    }

    if (strcmp(str, "C=") == 0 || strcmp(str, "ST=") == 0 ||
        strcmp(str, "L=") == 0 || strcmp(str, "O=") == 0 ||
        strcmp(str, "OU=") == 0 || strcmp(str, "CN=") == 0) {
        return true;
    }

    if (str[0] == '.' && len > 1 && isdigit((unsigned char)str[1])) {
        return true;
    }

    return false;
}

bool IsCleanText(const char* str) {
    if (str == nullptr || *str == '\0') return false;

    size_t printable_count = 0;
    size_t total_count = 0;

    while (str[total_count] != '\0') {
        unsigned char ch = (unsigned char)str[total_count];

        if (isprint(ch) || ch == '\n' || ch == '\r' || ch == '\t') {
            printable_count++;
        }
        total_count++;
    }

    if (total_count == 0) return false;

    double printable_ratio = (double)printable_count / total_count;
    return (printable_ratio > 0.85);
}

uint64_t (*orig_sub_4E7D90)(uint64_t a1) = nullptr;

uint64_t my_sub_4E7D90_proxy(uint64_t a1) {
    char target_info[128] = "Unknown Target";

    if (a1 != 0) {
        uint64_t* vtable = *(uint64_t**)a1;
        if (vtable != nullptr) {

            uint64_t callee_address = vtable[2];
            uint64_t static_offset = callee_address - m_Anogs;

            snprintf(target_info, sizeof(target_info), "sub_4E7D90 -> Tinatawag nito: sub_%lX", static_offset);
        }
    }

    LogPureDynamicStackTrace("sub_4E7D90_Analyzer", target_info);

    return orig_sub_4E7D90(a1);
}

uint64_t __fastcall (*osub_2354CC)(uint64_t a1, char *a2, char a3, char a4);
uint64_t __fastcall sub_2354CC(uint64_t a1, char *a2, char a3, char a4)
{

    LogPureDynamicStackTrace("sub_2354CC", a2);
    return osub_2354CC(a1, a2, a3, a4);
}

void __fastcall (*osub_216A60)(void);
void __fastcall sub_216A60(void)
{
    return;
}

int (*osub_4BFBB0)(char *a1, long long a2, const char *a3, ...);
int sub_4BFBB0(char *a1, long long a2, const char *a3, ...)
{

    if (a1) {
        char* detection_match = strstr(a1, "libHELLKNOWN.so");
        if (detection_match) {
            strncpy(detection_match, "libunity.so  ", strlen("libHELLKNOWN.so"));
        }
        if (
        strstr(a1, "opt") ||
        strstr(a1, "ace") ||
        strstr(a1, "model") ||
        strstr(a1, "ano") ||
        strstr(a1, "com.garena.game.codm") ||
        strstr(a1, "dl.listdl.com") ||
        IsPureNumeric(a1) ||
        ShouldSkipLog(a1) ||
        IsHexOrNumeric(a1) && strlen(a1) > 8 ||
        !IsCleanText(a1)
        ) {
            return 0;
        }
    }
    return osub_4BFBB0(a1, a2, a3);
}

void * __fastcall (*osub_4D2E5C)(void *addr, uint64_t len, int prot, int flags, int fd, uint64_t offset);
void * __fastcall sub_4D2E5C(void *addr, uint64_t len, int prot, int flags, int fd, uint64_t offset)
{
    return NULL;
}

uint64_t __fastcall (*osub_470B70)(uint64_t a1, void *a2, size_t a3, int a4, uint64_t a5);
uint64_t __fastcall sub_470B70(uint64_t a1, void *a2, size_t a3, int a4, uint64_t a5)
{
    return 0;
}

bool __fastcall (*osub_470D58)(int *a1, int a2, const char *a3);
bool __fastcall sub_470D58(int *a1, int a2, const char *a3)
{
    LogPureDynamicStackTrace("sub_4D2E5C");
    return false;
}

uint64_t __fastcall (*osub_474488)(uint64_t a1, uint64_t a2);
uint64_t __fastcall sub_474488(uint64_t a1, uint64_t a2)
{
    return 0;
}

uint64_t __fastcall (*osub_4705F8)(uint64_t a1, const void *a2, uint64_t a3);
uint64_t __fastcall sub_4705F8(uint64_t a1, const void *a2, uint64_t a3)
{
    return 0;
}

uint64_t __fastcall (*osub_470434)(uint64_t a1, uint64_t a2, uint64_t a3, void *a4);
uint64_t __fastcall sub_470434(uint64_t a1, uint64_t a2, uint64_t a3, void *a4)
{
    return 0;
}

uint64_t __fastcall (*osub_377C0C)(uint8_t *a1, void **a2, int a3, const char *a4, uint64_t *a5, int a6, int a7, int a8, int a9, int a10, int a11, int a12, int a13, int a14, int a15, int a16, int a17, int a18, int a19, int a20, int a21, uint64_t a22);
uint64_t __fastcall sub_377C0C(uint8_t *a1, void **a2, int a3, const char *a4, uint64_t *a5, int a6, int a7, int a8, int a9, int a10, int a11, int a12, int a13, int a14, int a15, int a16, int a17, int a18, int a19, int a20, int a21, uint64_t a22)
{

    if (a4 && strcmp(a4, "libanogs.so") == 0) {
       return 0;
    }

    return osub_377C0C(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22);
}

char * __fastcall (*osub_37907C)(uint8_t *a1, const char *a2, char *a3, int a4, int a5, int a6, int a7, int a8, int a9, int a10, int a11, int a12, int a13, int a14, int a15, int a16, int a17, int a18, int a19, uint64_t a20);
char * __fastcall sub_37907C(uint8_t *a1, const char *a2, char *a3, int a4, int a5, int a6, int a7, int a8, int a9, int a10, int a11, int a12, int a13, int a14, int a15, int a16, int a17, int a18, int a19, uint64_t a20)
{

    if (a2 && strcmp(a2, "libanogs.so") == 0) {
       return nullptr;
    }

    return osub_37907C(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19, a20);
}

void __fastcall (*osub_246470)(void);
void __fastcall sub_246470(void)
{
    return;
}

void __fastcall (*osub_258FC4)(void);
void __fastcall sub_258FC4(void)
{
    return;
}

void __fastcall (*osub_1C6178)(void);
void __fastcall sub_1C6178(void)
{
    return;
}

uint64_t __fastcall (*osub_29CD18)(void);
uint64_t __fastcall sub_29CD18(void)
{
    return 0;
}

uint64_t __fastcall (*osub_4DD6F4)(uint64_t a1, uint64_t a2, int a3, char a4);
uint64_t __fastcall sub_4DD6F4(uint64_t a1, uint64_t a2, int a3, char a4)
{
    return 0;
}

extern "C" int prctl(int option, ...);

void* (*orig_dlsym)(void* handle, const char* symbol);

int my_mprotect(void *addr, size_t len, int prot) {
    uint64_t lr = (uint64_t)__builtin_return_address(1);
    uint64_t caller_offset = lr - m_Anogs;
    Dl_info target_info;
    if (dladdr(addr, &target_info) && target_info.dli_fname != nullptr) {
        uint64_t target_offset = (uint64_t)addr - (uint64_t)target_info.dli_fbase;
    } else {
    }
    return mprotect(addr, len, prot);
}

void* my_memset(void *s, int c, size_t n) {
    uint64_t lr = (uint64_t)__builtin_return_address(1);
    uint64_t caller_offset = lr - m_Anogs;
    Dl_info target_info;
    if (dladdr(s, &target_info) && target_info.dli_fname != nullptr) {
        uint64_t target_offset = (uint64_t)s - (uint64_t)target_info.dli_fbase;
    } else {
    }
    return memset(s, c, n);
}

void* my_memcpy(void *dest, const void *src, size_t n) {
    uint64_t lr = (uint64_t)__builtin_return_address(1);
    uint64_t caller_offset = lr - m_Anogs;
    Dl_info src_info, dest_info;
    uint64_t src_off = 0, dest_off = 0;
    const char* src_name = "Raw";
    const char* dest_name = "Raw";
    if (dladdr(src, &src_info) && src_info.dli_fname != nullptr) {
        src_name = src_info.dli_fname;
        src_off = (uint64_t)src - (uint64_t)src_info.dli_fbase;
    }
    if (dladdr(dest, &dest_info) && dest_info.dli_fname != nullptr) {
        dest_name = dest_info.dli_fname;
        dest_off = (uint64_t)dest - (uint64_t)dest_info.dli_fbase;
    }
    return memcpy(dest, src, n);
}

char* my_strstr(const char *haystack, const char *needle) {
    uint64_t lr = (uint64_t)__builtin_return_address(1);
    uint64_t caller_offset = lr - m_Anogs;
    return const_cast<char*>(strstr(haystack, needle));
}

int my_open(const char *pathname, int flags, ...) {
    uint64_t lr = (uint64_t)__builtin_return_address(1);
    uint64_t caller_offset = lr - m_Anogs;
    return open(pathname, flags);
}

int my_prctl(int option, unsigned long arg2, unsigned long arg3, unsigned long arg4, unsigned long arg5) {
    uint64_t lr = (uint64_t)__builtin_return_address(1);
    uint64_t caller_offset = lr - m_Anogs;

    return prctl(option, arg2, arg3, arg4, arg5);
}

void* hook_dlsym(void* handle, const char* symbol) {
    if (symbol) {
        if (strcmp(symbol, "mprotect") == 0) return (void*)my_mprotect;
        if (strcmp(symbol, "memset") == 0) return (void*)my_memset;
        if (strcmp(symbol, "memcpy") == 0) return (void*)my_memcpy;
        if (strcmp(symbol, "strstr") == 0) return (void*)my_strstr;
        if (strcmp(symbol, "open") == 0) return (void*)my_open;
        if (strcmp(symbol, "prctl") == 0) return (void*)my_prctl;
    }
    return orig_dlsym(handle, symbol);
}

uint64_t __fastcall (*osub_3771A8)(uint64_t (__fastcall *a1)(uint64_t, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t), uint64_t a2, uint64_t a3, uint64_t a4, uint64_t a5, uint64_t a6, uint64_t a7, uint64_t a8, uint64_t a9);
uint64_t __fastcall sub_3771A8(uint64_t (__fastcall *a1)(uint64_t, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t), uint64_t a2, uint64_t a3, uint64_t a4, uint64_t a5, uint64_t a6, uint64_t a7, uint64_t a8, uint64_t a9)
{
    return 0;
}

__attribute__((always_inline)) inline void block_ida_decompiler() {
#if defined(__aarch64__)
    asm volatile (
        "mov w0, #1\n"
        "cbz w0, 1f\n"
        "b 2f\n"
        ".byte 0x00, 0x00, 0x00, 0x00\n"
        "1:\n"
        ".byte 0xFF, 0xFF, 0xFF, 0xFF\n"
        "2:\n"
        : : : "w0"
    );
#elif defined(__arm__)
    asm volatile (
        "mov r0, #1\n"
        "cmp r0, #0\n"
        "beq 1f\n"
        "b 2f\n"
        ".byte 0xDE, 0xAD, 0xBE, 0xEF\n"
        "1:\n"
        ".byte 0xFF, 0xFF, 0xFF, 0xFF\n"
        "2:\n"
        : : : "r0"
    );
#endif
}

bool runSecurityProtections() {
    block_ida_decompiler();

    FILE* fp = fopen("/proc/self/status", "r");
    if (fp) {
        char line[256];
        while (fgets(line, sizeof(line), fp)) {
            if (strncmp(line, "TracerPid:", 10) == 0) {
                int tracer_pid = atoi(&line[10]);
                if (tracer_pid != 0) {
                    fclose(fp);
                    return false;
                }
                break;
            }
        }
        fclose(fp);
    }

    fp = fopen("/proc/self/maps", "r");
    if (fp) {
        char line[512];
        while (fgets(line, sizeof(line), fp)) {
            if (strstr(line, "frida") || strstr(line, "xposed") || strstr(line, "libfrida") ||
                strstr(line, "gg-") || strstr(line, "GameGuardian") ||
                (strstr(line, "/data/local/tmp") && strstr(line, "stack"))) {
                fclose(fp);
                return false;
            }
        }
        fclose(fp);
    }

    return true;
}

#include "AnogsBypass.h"

void* stealth_thread(void*) {

    { std::string fdlog = std::string("filesdir=") + GetFilesDirPath(); (void)fdlog; }
    JNIEnv* env;
    bool isAttached = false;
    if (VM->GetEnv((void**)&env, JNI_VERSION_1_6) == JNI_EDETACHED) {
        if (VM->AttachCurrentThread(&env, nullptr) == JNI_OK) {
            isAttached = true;
        }
    }

    while (!m_Anogs) {
       m_Anogs = Tools::GetBaseAddress("libanogs.so");
       SafeSleep(seconds(1));
    }

    int abrc = InstallAnogsBypass();

    if (statusModStep == 0 && ImGuiStatusMod.empty()) {
        ImGuiStatusMod = "Bypass Loaded";
        statusModStep = 1;
    }

    pthread_t il;
    if (pthread_create(&il, nullptr, il1, nullptr) == 0) {
    pthread_detach(il);
    }

    if (isAttached) {
        VM->DetachCurrentThread();
    }

return nullptr;
}

extern "C" void initHooks() {
    pthread_t t;
    pthread_create(&t, nullptr, stealth_thread, nullptr);
    pthread_detach(t);
}

JNIEXPORT jint JNICALL JNI_OnLoad(JavaVM *vm, void *reserved) {
    VM = vm;

    JNIEnv *env;
    if (vm->GetEnv((void **)&env, JNI_VERSION_1_6) != JNI_OK) {
        return JNI_ERR;
    }

    initHooks();

    return JNI_VERSION_1_6;
}

