#pragma once
// ===== LITE FEATS (ported from shadow; additive, menu layout unchanged) =====
// VERSION MODE: FULL (default, everything works) vs LITE (only the feats
// picked in CUSTOMIZE LITE stay on). Picks persist in liteset.ini.

// --- FULL / LITE version gate ---
inline bool LiteOn() {
    auto it = sBool.find("Lite Mode");
    return it != sBool.end() && it->second;
}
// --- LITE customize: is feature <feat> part of Lite? ---
inline bool LiteHas(const char* feat) {
    auto it = sBool.find(std::string("LiteFeat:") + (feat ? feat : ""));
    if (it != sBool.end()) return it->second;
    // first run, before InitLiteFeatDefaults: the 6 default feats
    std::string f(feat ? feat : "");
    return (f == "Wallhack" || f == "SmoothAimbot" || f == "MagicBullet" ||
            f == "NoShake" || f == "Skinhack" || f == "SettingsTab");
}
// --- LITE tab groups: does Lite include anything from this tab? ---
inline bool LiteHasAnyEsp() {
    const char* f[] = {"EspEnable","EspLine","EspBox","EspSkeleton","EspDistance","EspCount","Spectate","Crosshair","EspName","EspHealth"};
    for (unsigned i = 0; i < sizeof(f)/sizeof(f[0]); i++) if (LiteHas(f[i])) return true;
    return false;
}
inline bool LiteHasAnyBullet() {
    const char* f[] = {"BulletTrack","SpreadTarget","TeleportBullet","Hdfov","Aimbot","HdfovAim"};
    for (unsigned i = 0; i < sizeof(f)/sizeof(f[0]); i++) if (LiteHas(f[i])) return true;
    return false;
}
inline bool LiteHasAnyMem() {
    const char* f[] = {"Wallhack","RedWallhack","AdvUav","EspV1","EspV2","FHJ","Speedhack","UnderWater","AutoPara","NoFall","FastSwim","SilentSteps","FogRemover","ColdBlooded","AlwaysSprint","HighJump","NoRecoil","NoSpread","NoReload","NoShake","AutoFire","SprintDelay","FastSwitch","FastScope","FastSniper","RapidFire","WeaponRange","OneShot","NoOverheat","NoFlinch","NoCostAmmo","FovSlider"};
    for (unsigned i = 0; i < sizeof(f)/sizeof(f[0]); i++) if (LiteHas(f[i])) return true;
    return false;
}
inline bool LiteHasAnyCfg() {
    const char* f[] = {"SmoothAimbot","MagicBullet","PickupRange","SpeedSlider","Snowboard","LongSlide","FastDive"};
    for (unsigned i = 0; i < sizeof(f)/sizeof(f[0]); i++) if (LiteHas(f[i])) return true;
    return false;
}

// Spectate Warning cache (atomic, safe cross-thread). Single definition here;
// Feats.h (producer) and DrawESP.h (consumer) share it (this header is
// included before both in 0x.cpp).
inline std::atomic<bool> g_IsSpectated{false};

struct LiteFeatDef { const char* id; const char* label; };
static const LiteFeatDef kLiteFeats[] = {
    {"EspEnable","ESP"}, {"EspLine","ESP Line"}, {"EspBox","ESP Box"},
    {"EspSkeleton","ESP Skel"}, {"EspDistance","Distance"}, {"EspCount","Count"},
    {"Spectate","Spectate"}, {"Crosshair","Crosshair"}, {"EspName","Name+HP"},
    {"EspHealth","HP Bars"},
    {"BulletTrack","Bullet Track"}, {"SpreadTarget","Multi Target"},
    {"TeleportBullet","Wallshot"}, {"Hdfov","Hide FOV"}, {"Aimbot","Aimbot"},
    {"HdfovAim","Hide FOV Aim"},
    {"Wallhack","Wallhack"}, {"RedWallhack","Red WH"}, {"AdvUav","UAV"},
    {"EspV1","ESP V1"}, {"EspV2","ESP V2"}, {"FHJ","FHJ"},
    {"Speedhack","Speed x2"}, {"UnderWater","Underwater"}, {"AutoPara","Auto Para"},
    {"NoFall","No Fall"}, {"FastSwim","Fast Swim"}, {"SilentSteps","Silent"},
    {"FogRemover","No Fog"}, {"ColdBlooded","ColdBlood"}, {"AlwaysSprint","Sprint"},
    {"HighJump","HighJump"}, {"NoRecoil","No Recoil"}, {"NoSpread","No Spread"},
    {"NoReload","No Reload"}, {"NoShake","No Shake"}, {"AutoFire","Auto Fire"},
    {"SprintDelay","No FireDelay"}, {"FastSwitch","Fast Switch"},
    {"FastScope","Fast Scope"}, {"FastSniper","Fast Sniper"}, {"RapidFire","RapidFire"},
    {"WeaponRange","Range++"}, {"OneShot","1 Shot"}, {"NoOverheat","No Overheat"},
    {"NoFlinch","No Flinch"}, {"NoCostAmmo","Free Ammo"}, {"FovSlider","FOV"},
    {"SmoothAimbot","Smooth Aim"}, {"MagicBullet","Magic Bullet"}, {"PickupRange","Pickup"},
    {"SpeedSlider","Speed"}, {"Snowboard","Snowboard"}, {"LongSlide","LongSlide"},
    {"FastDive","FastDive"},
    {"Skinhack","Skinhack"}, {"SettingsTab","Settings"}, {"SaveLoad","Save/Load"},
};
static const int kLiteFeatCount = (int)(sizeof(kLiteFeats) / sizeof(kLiteFeats[0]));

// --- LITE customize: make sure feat keys exist with defaults (runs once) ---
static void InitLiteFeatDefaults() {
    static bool done = false; if (done) return; done = true;
    auto put = [](const char* f, bool v) { sBool[std::string("LiteFeat:") + f] = v; };
    put("Wallhack", true); put("SmoothAimbot", true); put("MagicBullet", true);
    put("NoShake", true); put("Skinhack", true); put("SettingsTab", true);
    sBool["LiteFeatInit"] = true;
}
static void ApplyLiteDefaults() {
    // Turn OFF every customizable feat that is NOT selected for Lite.
    // Selected feats keep their current ON/OFF state. (jni1 key mapping.)
    if (!LiteHas("EspEnable")) sBool["Esp Enable"] = false;
    if (!LiteHas("EspLine")) sBool["Esp Line"] = false;
    if (!LiteHas("EspBox")) sBool["Esp Box"] = false;
    if (!LiteHas("EspSkeleton")) sBool["Esp Skeleton"] = false;
    if (!LiteHas("EspDistance")) sBool["Esp Distance"] = false;
    if (!LiteHas("EspCount")) sBool["Esp Count"] = false;
    if (!LiteHas("Spectate")) sBool["Spectate Warning"] = false;
    if (!LiteHas("Crosshair")) sBool["Custom Crosshair"] = false;
    if (!LiteHas("EspName")) sBool["Esp Name"] = false;
    if (!LiteHas("EspHealth")) sBool["Esp Health"] = false;
    if (!LiteHas("BulletTrack")) sBool["Bullet"] = false;
    if (!LiteHas("SpreadTarget")) sBool["SpreadTarget"] = false;
    if (!LiteHas("TeleportBullet")) sBool["TeleportBullet"] = false;
    if (!LiteHas("Hdfov")) sBool["hdfov"] = false;
    if (!LiteHas("Aimbot")) sBool["Aimbot"] = false;
    if (!LiteHas("HdfovAim")) sBool["hdfovAim"] = false;
    if (!LiteHas("Wallhack")) sBool["Wallhack"] = false;
    if (!LiteHas("RedWallhack")) sBool["Red Wallhack"] = false;
    if (!LiteHas("AdvUav")) sBool["Advance Uav"] = false;
    if (!LiteHas("EspV1")) sBool["Esp Name v1"] = false;
    if (!LiteHas("EspV2")) sBool["Esp Name v2"] = false;
    if (!LiteHas("FHJ")) sBool["FHJ"] = false;
    if (!LiteHas("Speedhack")) sBool["Speedhack x2"] = false;
    if (!LiteHas("UnderWater")) sBool["Under Water"] = false;
    if (!LiteHas("AutoPara")) sBool["Auto Parachute"] = false;
    if (!LiteHas("NoFall")) sBool["No Fall Damage"] = false;
    if (!LiteHas("FastSwim")) sBool["Fast Swim"] = false;
    if (!LiteHas("SilentSteps")) sBool["Silent Steps"] = false;
    if (!LiteHas("FogRemover")) sBool["Fog Remover"] = false;
    if (!LiteHas("ColdBlooded")) sBool["Cold-Blooded"] = false;
    if (!LiteHas("AlwaysSprint")) sBool["Always Sprint"] = false;
    if (!LiteHas("HighJump")) sBool["High Jump"] = false;
    if (!LiteHas("NoRecoil")) sBool["No Recoil"] = false;
    if (!LiteHas("NoSpread")) sBool["No Spread"] = false;
    if (!LiteHas("NoReload")) sBool["No Reload"] = false;
    if (!LiteHas("NoShake")) sBool["No Shake"] = false;
    if (!LiteHas("AutoFire")) sBool["Auto Fire 0 Cd"] = false;
    if (!LiteHas("SprintDelay")) sBool["No Sprint-Fire Delay"] = false;
    if (!LiteHas("FastSwitch")) sBool["Fast Switch"] = false;
    if (!LiteHas("FastScope")) sBool["Fast Scope"] = false;
    if (!LiteHas("FastSniper")) sBool["Fast Shot Sniper"] = false;
    if (!LiteHas("RapidFire")) sBool["Rapid Fire"] = false;
    if (!LiteHas("WeaponRange")) sBool["Weapon Range++"] = false;
    if (!LiteHas("OneShot")) { sBool["1 Shot Cost"] = false; sBool["Shot Cost Gun"] = false; }
    if (!LiteHas("NoOverheat")) sBool["No OverHeat"] = false;
    if (!LiteHas("NoFlinch")) sBool["No Flinch"] = false;
    if (!LiteHas("NoCostAmmo")) sBool["No-Cost Ammo"] = false;
    if (!LiteHas("FovSlider")) sBool["FOV Slider"] = false;
    if (!LiteHas("SmoothAimbot")) sBool["SMOOTH AIMBOT"] = false;
    if (!LiteHas("MagicBullet")) sBool["MBM"] = false;
    if (!LiteHas("PickupRange")) sBool["brpickuprange2"] = false;
    if (!LiteHas("SpeedSlider")) sBool["spdhack"] = false;
    if (!LiteHas("Snowboard")) sBool["snowboard"] = false;
    if (!LiteHas("LongSlide")) sBool["longslide"] = false;
    if (!LiteHas("FastDive")) sBool["fastdive"] = false;
    if (!LiteHas("Skinhack")) sBool["SkinUnlock"] = false;
}
// --- LITE customize persistence: feat set is saved to liteset.ini on every
// change and auto-loaded on next run, so Lite keeps your picks. ---
static std::string LiteFeatFilePath() { return GetFilesDirPath() + "/liteset.ini"; }
static void SaveLiteFeatSet() {
    std::ofstream f(LiteFeatFilePath(), std::ios::trunc);
    if (!f.is_open()) return;
    for (int i = 0; i < kLiteFeatCount; i++) {
        f << kLiteFeats[i].id << "=" << (LiteHas(kLiteFeats[i].id) ? "1" : "0") << "\n";
    }
    f.close();
}
static void LoadLiteFeatSet() {
    static bool loaded = false; if (loaded) return; loaded = true;
    std::ifstream f(LiteFeatFilePath());
    if (!f.is_open()) return;
    std::string line;
    while (std::getline(f, line)) {
        if (!line.empty() && line[line.size() - 1] == '\r') line.erase(line.size() - 1);
        size_t eq = line.find('=');
        if (eq == std::string::npos || eq == 0) continue;
        std::string id = line.substr(0, eq);
        bool on = (line.size() > eq + 1 && line[eq + 1] == '1');
        for (int i = 0; i < kLiteFeatCount; i++) {
            if (id == kLiteFeats[i].id) { sBool[std::string("LiteFeat:") + id] = on; break; }
        }
    }
    f.close();
}
static void LiteMenuInitOnce() {
    static bool done = false; if (done) return; done = true;
    InitLiteFeatDefaults();
    LoadLiteFeatSet(); // saved Lite picks override the defaults (once)
    if (LiteOn()) ApplyLiteDefaults();
}
