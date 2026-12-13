#pragma once

#include <openssl/md5.h>




std::string secretKey = Links::SECRET_KEY_B64; // dating oxorany, nasa Links.h na


//=================================================================\\







bool isWhitespace(unsigned char c) {
    if (c == ' ' || c == '\t' || c == '\n' ||
        c == '\r' || c == '\f' || c == '\v' || 
        c == '.' || c == '*' || c == ':' || c == ';' || c == '!' || c == '?' || c == '@' || c == '#' || c == '$' || c == '_' || c == '&' || c == '+' || c == '(' || c == ')' || c == '/' || c == ',' || c == '[' || c == ']' || c == '{' || c == '}' || c == '=' || c == '%' || c == '~' || c == '^' ) {
        return true;
    } else {
        return false;
    }
}



//======================ENCRYPTION=========================

std::vector<uint8_t> sha256i(const std::string &key) {
    std::vector<uint8_t> hash(32);
    SHA256(reinterpret_cast<const unsigned char *>(key.c_str()), key.length(), hash.data());
    return hash;
}


std::string decryptAES256CBC(const std::string &base64Decoded, const std::string &secretKey) {
    auto key = sha256i(secretKey);

    const uint8_t *data = reinterpret_cast<const uint8_t *>(base64Decoded.data());
    size_t totalSize = base64Decoded.size();

    if (totalSize < 16) return "";

    const uint8_t *iv = data;
    const uint8_t *cipher = data + 16;
    int cipherLen = totalSize - 16;

    std::vector<uint8_t> plain(cipherLen + 16);
    int len = 0, plainLen = 0;

    EVP_CIPHER_CTX *ctx = EVP_CIPHER_CTX_new();
    EVP_DecryptInit_ex(ctx, EVP_aes_256_cbc(), nullptr, key.data(), iv);
    EVP_DecryptUpdate(ctx, plain.data(), &len, cipher, cipherLen);
    plainLen = len;
    EVP_DecryptFinal_ex(ctx, plain.data() + len, &len);
    plainLen += len;
    EVP_CIPHER_CTX_free(ctx);

    plain.resize(plainLen);
    return std::string(plain.begin(), plain.end());
}


std::string czkDecode(const std::string &encryptedText, const std::string &secretKey00000) {
std::string base64 = encryptedText; 
std::string decoded = base64_decode(base64);
return decryptAES256CBC(decoded, secretKey00000);
}

//======================ENCRYPTION=========================




class TimeChecker {
public:
static bool isExpired(const std::string& rngExpired, const std::string& rngCurrent) {
        std::string::size_type sz;
        long long expiredTimestamp = std::stoll(rngExpired, &sz);
        long long currentTimestamp = std::stoll(rngCurrent, &sz);

        return expiredTimestamp >= currentTimestamp;
    }
};



std::string getClipboard() {
    std::string result;
    JNIEnv* env = GetJNIEnv();
    if (!env) {
        return "Failed to get JNIEnv.";
    }

    auto looperClass = env->FindClass(OBFUSCATE("android/os/Looper"));
    auto prepareMethod = env->GetStaticMethodID(looperClass, OBFUSCATE("prepare"), OBFUSCATE("()V"));
    env->CallStaticVoidMethod(looperClass, prepareMethod);

    jclass activityThreadClass = env->FindClass(OBFUSCATE("android/app/ActivityThread"));
    jfieldID sCurrentActivityThreadField = env->GetStaticFieldID(activityThreadClass, OBFUSCATE("sCurrentActivityThread"), OBFUSCATE("Landroid/app/ActivityThread;"));
    jobject sCurrentActivityThread = env->GetStaticObjectField(activityThreadClass, sCurrentActivityThreadField);

    jfieldID mInitialApplicationField = env->GetFieldID(activityThreadClass, OBFUSCATE("mInitialApplication"), OBFUSCATE("Landroid/app/Application;"));
    jobject mInitialApplication = env->GetObjectField(sCurrentActivityThread, mInitialApplicationField);

    auto contextClass = env->FindClass(OBFUSCATE("android/content/Context"));
    auto getSystemServiceMethod = env->GetMethodID(contextClass, OBFUSCATE("getSystemService"), OBFUSCATE("(Ljava/lang/String;)Ljava/lang/Object;"));

    auto str = env->NewStringUTF(OBFUSCATE("clipboard"));
    auto clipboardManager = env->CallObjectMethod(mInitialApplication, getSystemServiceMethod, str);
    env->DeleteLocalRef(str);

    jclass ClipboardManagerClass = env->FindClass(OBFUSCATE("android/content/ClipboardManager"));
    auto getText = env->GetMethodID(ClipboardManagerClass, OBFUSCATE("getText"), OBFUSCATE("()Ljava/lang/CharSequence;"));

    jclass CharSequenceClass = env->FindClass(OBFUSCATE("java/lang/CharSequence"));
    auto toStringMethod = env->GetMethodID(CharSequenceClass, OBFUSCATE("toString"), OBFUSCATE("()Ljava/lang/String;"));

    auto text = env->CallObjectMethod(clipboardManager, getText);
    if (text) {
        str = (jstring) env->CallObjectMethod(text, toStringMethod);
        result = env->GetStringUTFChars(str, 0);
        env->DeleteLocalRef(str);
        env->DeleteLocalRef(text);
    }

    env->DeleteLocalRef(CharSequenceClass);
    env->DeleteLocalRef(ClipboardManagerClass);
    env->DeleteLocalRef(clipboardManager);
    env->DeleteLocalRef(contextClass);
    env->DeleteLocalRef(mInitialApplication);
    env->DeleteLocalRef(activityThreadClass);
    return result.c_str();
}





bool isProxyEnabled() {
    JNIEnv* env = GetJNIEnv();
    if (!env) return false;
    
   
    jclass systemClass = env->FindClass("java/lang/System");
    jmethodID getProp = env->GetStaticMethodID(systemClass, "getProperty", "(Ljava/lang/String;)Ljava/lang/String;");

    jstring proxyHost = (jstring)env->CallStaticObjectMethod(systemClass, getProp, env->NewStringUTF("http.proxyHost"));
    jstring proxyPort = (jstring)env->CallStaticObjectMethod(systemClass, getProp, env->NewStringUTF("http.proxyPort"));

    if (proxyHost != NULL || proxyPort != NULL) {
        if (proxyHost) env->DeleteLocalRef(proxyHost);
        if (proxyPort) env->DeleteLocalRef(proxyPort);
        return true; 
    }

    jclass networkInterfaceClass = env->FindClass("java/net/NetworkInterface");
    jmethodID getNetworkInterfaces = env->GetStaticMethodID(networkInterfaceClass, "getNetworkInterfaces", "()Ljava/util/Enumeration;");
    jobject interfaces = env->CallStaticObjectMethod(networkInterfaceClass, getNetworkInterfaces);

    if (interfaces != NULL) {
        jclass enumerationClass = env->FindClass("java/util/Enumeration");
        jmethodID hasMoreElements = env->GetMethodID(enumerationClass, "hasMoreElements", "()Z");
        jmethodID nextElement = env->GetMethodID(enumerationClass, "nextElement", "()Ljava/lang/Object;");
        jmethodID getName = env->GetMethodID(networkInterfaceClass, "getName", "()Ljava/lang/String;");

        while (env->CallBooleanMethod(interfaces, hasMoreElements)) {
            jobject interfaceObj = env->CallObjectMethod(interfaces, nextElement);
            jstring name = (jstring)env->CallObjectMethod(interfaceObj, getName);
            const char* interfaceName = env->GetStringUTFChars(name, 0);

            if (strstr(interfaceName, "tun") || strstr(interfaceName, "ppp") || strstr(interfaceName, "utun")) {
                env->ReleaseStringUTFChars(name, interfaceName);
                    std::string textfile;
                    textfile += GetFilesDirPath().c_str();
                    textfile += "/codm.ini";

                    if (remove(textfile.c_str()) != 0) {
                        std::cerr << "Failed to delete config file." << std::endl;
                    }
    
                exit(0);
                return true; 
            }

            env->ReleaseStringUTFChars(name, interfaceName);
            env->DeleteLocalRef(interfaceObj);
        }
    }

  
    return false; 
}




//========================= MAIN LOGIN =======================\\


//================ GETCONFIG -> CONNECT (ShadowNew flow, Ox-compatible) ============
// OxF4DED login: DIRETSO POST sa /connect (walang GetConfig na kailangan),
// token signature check (raw-sig). Garena game code: CODMGRSHADOW,
// auto-retry sa CODMGR pag "USER OR GAME NOT REGISTERED".

inline std::string GetServerSalt() { return Links::SERVER_SALT; }
inline std::string GetServerTokenSecret() { return Links::SERVER_TOKEN_SECRET; }
// (tinanggal: GetDefaultConfigUrl — dating gamit lang ng dead na FetchAndValidate; URL nasa Links::CONFIG_URL kung kailanganin)
inline std::string GetDefaultConnectUrl() { return Links::CONNECT_URL; }

inline std::string md5HexOx(const std::string &s) {
    unsigned char digest[16];
    ::MD5(reinterpret_cast<const unsigned char*>(s.data()), s.size(), digest);
    char buf[33];
    for (int i = 0; i < 16; i++) sprintf(buf + i * 2, "%02x", digest[i]);
    buf[32] = 0;
    return std::string(buf, 32);
}

// (tinanggal: FetchAndValidateServerEndpoint — dead code, walang tumatawag; tingnan ang Links::CONFIG_URL)

//========================= MAIN LOGIN =======================\\

inline std::vector<unsigned char> HexToBytesOx(const std::string &h) {
    std::vector<unsigned char> out;
    if (h.size() == 0 || h.size() % 2 != 0) return out;
    auto hv = [](char c)->int {
        if (c >= '0' && c <= '9') return c - '0';
        if (c >= 'a' && c <= 'f') return c - 'a' + 10;
        if (c >= 'A' && c <= 'F') return c - 'A' + 10;
        return -1;
    };
    out.reserve(h.size() / 2);
    for (size_t i = 0; i < h.size(); i += 2) {
        int hi = hv(h[i]), lo = hv(h[i + 1]);
        if (hi < 0 || lo < 0) { out.clear(); return out; }
        out.push_back((unsigned char)((hi << 4) | lo));
    }
    return out;
}

// Byethost testcookie solver: GET challenge page -> AES-128-CBC decrypt(c, key=a, iv=b) -> "__test=<hex>"
inline std::string SolveByetCookie(const std::string &pageUrl) {
    CURL *g = curl_easy_init();
    if (!g) return "";
    struct MemoryStruct ch{}; ch.memory = (char *)malloc(1); ch.size = 0;
    curl_easy_setopt(g, CURLOPT_URL, pageUrl.c_str());
    curl_easy_setopt(g, CURLOPT_HTTPGET, 1L);
    curl_easy_setopt(g, CURLOPT_WRITEFUNCTION, WriteMemoryCallback);
    curl_easy_setopt(g, CURLOPT_WRITEDATA, (void *)&ch);
    curl_easy_setopt(g, CURLOPT_FOLLOWLOCATION, 1L);
    curl_easy_setopt(g, CURLOPT_CONNECTTIMEOUT, 15L);
    curl_easy_setopt(g, CURLOPT_TIMEOUT, 30L);
    curl_easy_setopt(g, CURLOPT_NOSIGNAL, 1L);
    curl_easy_setopt(g, CURLOPT_SSL_VERIFYPEER, 0L);
    curl_easy_setopt(g, CURLOPT_SSL_VERIFYHOST, 0L);
    curl_easy_setopt(g, CURLOPT_USERAGENT, GetServerSalt().c_str());
    CURLcode gr = curl_easy_perform(g);
    curl_easy_cleanup(g);
    if (gr != CURLE_OK || !ch.memory || ch.size == 0) { if (ch.memory) free(ch.memory); return ""; }
    std::string html(ch.memory, ch.size);
    free(ch.memory);
    if (html.find("toNumbers(") == std::string::npos) { return ""; }
    std::vector<std::string> hexes;
    size_t pos = 0;
    const std::string tag = "toNumbers(\"";
    while (hexes.size() < 3) {
        size_t f = html.find(tag, pos);
        if (f == std::string::npos) break;
        size_t s = f + tag.size(), e = html.find('"', s);
        if (e == std::string::npos || e - s != 32) { pos = s; continue; }
        hexes.push_back(html.substr(s, 32));
        pos = e + 1;
    }
    if (hexes.size() < 3) { return ""; }
    std::vector<unsigned char> k = HexToBytesOx(hexes[0]);
    std::vector<unsigned char> iv = HexToBytesOx(hexes[1]);
    std::vector<unsigned char> ct = HexToBytesOx(hexes[2]);
    if (k.size() != 16 || iv.size() != 16 || ct.size() != 16) { return ""; }
    unsigned char out[32]; int len = 0, tl = 0;
    EVP_CIPHER_CTX *ctx = EVP_CIPHER_CTX_new();
    if (!ctx) return "";
    std::string cookie;
    if (EVP_DecryptInit_ex(ctx, EVP_aes_128_cbc(), nullptr, k.data(), iv.data()) == 1
        && EVP_CIPHER_CTX_set_padding(ctx, 0) == 1
        && EVP_DecryptUpdate(ctx, out, &len, ct.data(), 16) == 1) {
        tl = len;
        int fl = 0;
        if (EVP_DecryptFinal_ex(ctx, out + len, &fl) == 1) tl += fl;
        if (tl == 16) {
            static const char *hx = "0123456789abcdef";
            cookie.reserve(32);
            for (int i = 0; i < 16; i++) { cookie.push_back(hx[out[i] >> 4]); cookie.push_back(hx[out[i] & 15]); }
        }
    }
    EVP_CIPHER_CTX_free(ctx);
    if (cookie.size() != 32) { return ""; }
    return std::string("__test=") + cookie;
}

std::string Login(const char *user_key) {
    JNIEnv* env = GetJNIEnv();
    if (!env) {
        return "Failed to get JNIEnv.";
    }
    VM->AttachCurrentThread(&env, nullptr);

    std::string hwid = user_key;
    hwid += "-";
    hwid += Set_DeviceModel;
    hwid += "-";
    hwid += Set_DeviceBrand;
    hwid += "-";
    hwid += getOsVersion();

    getVip = user_key;

    hwid.erase(std::remove_if(hwid.begin(), hwid.end(), isWhitespace), hwid.end());

    if (getVip.find("SVIP") == std::string::npos) {
    isProxyEnabled();
    }

    VM->DetachCurrentThread();

    // --- DIRETSO /connect (Shadow-style key system, walang GetConfig). ---
    std::string targetConnectUrl = GetDefaultConnectUrl();

    const std::string filesDir = GetFilesDirPath();
    std::string gameStr;
    if (filesDir.find("com.garena.game.codm") != std::string::npos) {
        gameStr = Links::GAME_GARENA;
    } else if (filesDir.find("com.activision.callofduty.shooter") != std::string::npos) {
        gameStr = Links::GAME_GLOBAL;
    } else if (filesDir.find("com.tencent.tmgp.kr.codm") != std::string::npos) {
        gameStr = Links::GAME_KR;
    } else if (filesDir.find("com.vng.codmvn") != std::string::npos) {
        gameStr = Links::GAME_VNG;
    } else {
        errMsg = "UNSUPPORTED_GAME";
        return errMsg;
    }
    std::string authentication = gameStr;

    // Shadow DB = CODMGRSHADOW, Ox DB = CODMGR. Subukan pareho (Garena lang).
    std::vector<std::string> gameTries;
    gameTries.push_back(gameStr);
    if (gameStr == Links::GAME_GARENA) gameTries.push_back(Links::GAME_GARENA_FALLBACK);

    struct MemoryStruct chunk{};
    chunk.memory = (char *) malloc(1);
    chunk.size = 0;

    CURL *curl;
    CURLcode res;
    curl = curl_easy_init();

    if (curl) {
    curl_easy_setopt(curl, CURLOPT_CUSTOMREQUEST, /*POST*/ StrEnc("=lY3", "\x6D\x23\x0A\x67", 4).c_str());
    curl_easy_setopt(curl, CURLOPT_URL, targetConnectUrl.c_str());
    std::string byetCookie = SolveByetCookie(targetConnectUrl);
    if (byetCookie.empty()) { byetCookie = Links::BYET_COOKIE_FALLBACK; }
    curl_easy_setopt(curl, CURLOPT_COOKIE, byetCookie.c_str());
    curl_easy_setopt(curl, CURLOPT_DEFAULT_PROTOCOL, /*https*/ StrEnc("/FO(F", "\x47\x32\x3B\x58\x35", 5).c_str());
    curl_easy_setopt(curl, CURLOPT_USERAGENT, GetServerSalt().c_str());

    struct curl_slist *headers = NULL;
    headers = curl_slist_append(headers, StrEnc("@;Ls\\(KP4Qrop`b#d3094/r1cf<c<=H)AiiBG6i|Ta66s2[", "\x03\x54\x22\x07\x39\x46\x3F\x7D\x60\x28\x02\x0A\x4A\x40\x03\x53\x14\x5F\x59\x5A\x55\x5B\x1B\x5E\x0D\x49\x44\x4E\x4B\x4A\x3F\x04\x27\x06\x1B\x2F\x6A\x43\x1B\x10\x31\x0F\x55\x59\x17\x57\x3F", 47).c_str());
    std::string appSigHeader = std::string("X-App-Signature: ") + GetServerTokenSecret();
    headers = curl_slist_append(headers, appSigHeader.c_str());
    curl_easy_setopt(curl, CURLOPT_HTTPHEADER, headers);

    curl_easy_setopt(curl, CURLOPT_POST, 1);
    curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, WriteMemoryCallback);
    curl_easy_setopt(curl, CURLOPT_WRITEDATA, (void *) &chunk);
    curl_easy_setopt(curl, CURLOPT_FOLLOWLOCATION, 1L);
    curl_easy_setopt(curl, CURLOPT_CONNECTTIMEOUT, 15L);
    curl_easy_setopt(curl, CURLOPT_TIMEOUT, 30L);
    curl_easy_setopt(curl, CURLOPT_NOSIGNAL, 1L);

    curl_easy_setopt(curl, CURLOPT_SSL_VERIFYPEER, 0);
    curl_easy_setopt(curl, CURLOPT_SSL_VERIFYHOST, 0);
    curl_easy_setopt(curl, CURLOPT_SSL_VERIFYSTATUS, 0);

    char data[4096];
    for (size_t tryIdx = 0; tryIdx < gameTries.size(); ++tryIdx) {
        free(chunk.memory);
        chunk.memory = (char *) malloc(1);
        chunk.size = 0;

        snprintf(data, sizeof(data), "game=%s&user_key=%s&serial=%s", gameTries[tryIdx].c_str(), user_key, hwid.c_str());
        if (strlen(data) >= sizeof(data) - 1) {
            errMsg = "REQUEST_TOO_LARGE";
            break;
        }
        curl_easy_setopt(curl, CURLOPT_POSTFIELDS, data);

        res = curl_easy_perform(curl);
        if (res != CURLE_OK) {
            std::string netErr = curl_easy_strerror(res);
            errMsg = netErr;
            token = netErr;
            break;
        }
        try {
            json result = json::parse(chunk.memory);
            if (result[std::string(OBFUSCATE("status"))] == true) {
                ExpirationLong = czkDecode(result[std::string(OBFUSCATE("data"))][std::string(OBFUSCATE("Expiration"))].get<std::string>(), secretKey);
                CurrentTimeLong = czkDecode(result[std::string(OBFUSCATE("data"))][std::string(OBFUSCATE("CurrentTime"))].get<std::string>(), secretKey);

                if (TimeChecker::isExpired(ExpirationLong, CurrentTimeLong)) {
                    std::string receivedToken = result[std::string(OBFUSCATE("data"))][std::string(OBFUSCATE("token"))].get<std::string>();
                    {
                        size_t dash = receivedToken.find_last_of('-');
                        if (dash != std::string::npos && dash + 1 + 32 <= receivedToken.size()) {
                            std::string raw = receivedToken.substr(0, dash);
                            std::string sig = receivedToken.substr(dash + 1);
                            if (sig.size() == 32 && md5HexOx(raw + GetServerTokenSecret()) != sig) {
                                errMsg = "TTSM";
                                bValid = false;
                                break;
                            }
                        }
                    }
                    token = receivedToken;
                    EXP = czkDecode(result[oxorany("data")][oxorany("EXP")].get<std::string>(), secretKey);
                    // (tinanggal: session_id/features na isinusulat pero hindi binabasa)

                    bValid = true;
                } else {
                    errMsg = "KEY_EXPIRED";
                }
                break;
            } else {
                std::string reason = result[/*reason*/ StrEnc("LW(3(c", "\x3E\x32\x49\x40\x47\x0D", 6).c_str()].get<std::string>();
                if (reason == "USER OR GAME NOT REGISTERED" && tryIdx + 1 < gameTries.size()) {
                    continue;
                }
                errMsg = reason;
                break;
            }
        } catch (json::exception &e) {
            errMsg = "{";
            errMsg += e.what();
            errMsg += "}\n{";
            errMsg += chunk.memory;
            errMsg += "}";
            break;
        }
    }
    curl_slist_free_all(headers);
    }
    if (chunk.memory) free(chunk.memory);
    curl_easy_cleanup(curl);

    return bValid ? token.c_str() : errMsg;
}
