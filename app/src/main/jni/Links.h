#pragma once
// ============================================================
// Links.h — IISANG FILE PARA SA LAHAT NG LINKS / URL / SECRETS
// ============================================================
// Nandito NA LAHAT ng URLs na dating kalat sa:
//   0x.cpp, Online.h, Menu.h, Features/Skins.h, Includes/native.h
// Para magpalit ng server/URL: DITO LANG mag-edit, rebuild, tapos.
// NOTE: sadya itong PLAIN TEXT (hindi na naka-StrEnc/oxorany) para
// madaling palitan. Kung gusto mong ibalik ang obfuscation,
// balutin lang ng oxorany(...) / StrEnc(...) ang constant na gagamitin.
//
// Orphan/deprecated: Includes/Jni_Stuff.h (hindi naka-include sa
// build) ay may lumang "https://kasiko.tk/connect" — nakalista sa
// ibaba bilang DEPRECATED, huwag nang gamitin.
// ============================================================
#include <string>

namespace Links {

// ---- ShadowUltra backend (auth + dump) ----
inline const char* DUMP_ZIP_URL = "https://shadowultra.site/dump/dump_v.zip";
inline const char* DUMP_PHP_URL = "https://shadowultra.site/dump/dump_v.php";
inline const char* CONFIG_URL   = "https://shadowultra.site/get_config"; // reserved (dating GetConfig flow)
inline const char* CONNECT_URL  = "https://panel.ghossthub.com/connect";

// ---- Sylvie legacy (dating StrEnc-obfuscated sa 0x.cpp) ----
inline const char* CHECK_URL   = "https://shadowultra.site/library/check.php";
inline const char* UPDATE_URL  = "https://shadowultra.site/library/update.php";
inline const char* TRACKER_URL = "https://shadowultra.site/onlineuser/tracker.php";
inline const char* BYET_COOKIE_FALLBACK = "__test=742ef5fe471bd8ff8b54eb816dae9242";

// ---- F4DED Online ----
inline const char* SKINS_JSON_URL = "https://f4ded.online/skins.json";
inline const char* SKIN_SAVE_URL  = "https://f4ded.online/skins/save.php";
inline const char* SKIN_LOAD_URL  = "https://f4ded.online/skins/load.php";
inline const char* CLOUD_CONFIG_BASE_URL = "https://f4ded.online/save/config.php";
inline const char* WHITE_LOG_URL       = "https://f4ded.online/white/log.php";
inline const char* WHITE_WHITELIST_URL = "https://f4ded.online/white/whitelist.php";

// ---- 3rd party ----
inline const char* IP_API_URL        = "http://ip-api.com/line/?fields=city,country";
inline const char* TELEGRAM_API_BASE = "https://api.telegram.org/bot"; // + TOKEN + "/sendPhoto"

// ---- Auth secrets / salts (dating kalat sa Online.h / 0x.cpp) ----
inline const char* SERVER_SALT         = "CR4ZYK1LL3R";
inline const char* SERVER_TOKEN_SECRET = "ExF4DED_Crypt0_S3cr3t_2026!";
inline const char* SECRET_KEY_B64      = "Y3prbW9kbWVudQ==";
inline const char* ADMIN_KEY           = "OXF4DED";
inline const char* LIB_NAME            = "libHELLKNOWN.so";

// ---- Game IDs (dating hardcoded sa Online.h Login) ----
inline const char* GAME_GARENA = "XTREME";
inline const char* GAME_GARENA_FALLBACK = "XTREME"; // susubukan kapag "USER OR GAME NOT REGISTERED"
inline const char* GAME_GLOBAL = "CODMGL";
inline const char* GAME_KR     = "CODMKR";
inline const char* GAME_VNG    = "CODMVNG";

// ---- Telegram per-brand (dating 3x inulit sa Menu.h) ----
inline const char* RB_CT   = "CTCODM";
inline const char* TOK_CT  = "8599696005:AAG0PjSP2zhV0mg7xloJUxr_6O3he1g49Fk";
inline const char* CHAT_CT = "-1001866421052";
inline const char* RB_XYLO   = "Xylo v2";
inline const char* TOK_XYLO  = "8397033942:AAEOlvhby6_g5-8A2ACQArwHfwJCa9xs9Bs";
inline const char* CHAT_XYLO = "-1003172579625";
inline const char* RB_OX   = "OxF4DED";
inline const char* TOK_OX  = "8364767102:AAHk564Fc2Q8FheGUfPlal68K0K5zyL-rxc";
inline const char* CHAT_OX = "-1003845287712";

// Kapalit ng 3x na if/else block sa Menu.h. Tawag:
//   Links::SetupTelegramForVip(getVip, RB_NAME, TG_TOKEN, TG_CHAT_ID);
inline void SetupTelegramForVip(const std::string& vip,
                                std::string& rbName,
                                std::string& tgToken,
                                std::string& tgChatId) {
    if (vip.find("CT") != std::string::npos) {
        rbName = RB_CT; tgToken = TOK_CT; tgChatId = CHAT_CT;
    } else if (vip.find("XYLO") != std::string::npos) {
        rbName = RB_XYLO; tgToken = TOK_XYLO; tgChatId = CHAT_XYLO;
    } else {
        rbName = RB_OX; tgToken = TOK_OX; tgChatId = CHAT_OX;
    }
}

// ---- DEPRECATED (huwag gamitin) ----
inline const char* DEPRECATED_KASIKO_URL = "https://kasiko.tk/connect"; // lumang PUBG auth, orphan file lang

} // namespace Links
