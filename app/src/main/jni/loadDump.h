
using json = nlohmann::json;

// Cache dir may or may not end with '/' depending on the native.h variant —
// normalize once so paths never become ".../cacheGarena.json".
inline std::string NormDir(std::string d) {
    if (!d.empty() && d.back() != '/') d += '/';
    return d;
}

float g_DownloadProgress = 0.0f;
float g_ExtractProgress  = 0.0f;

bool  g_IsDownloading    = false;
bool  g_IsExtracting     = false;
bool  g_IsUpToDate       = false;

char  g_DownloadStatus[128] = "Preparing...";
char  g_LastDlError[192] = "";

bool  g_ShowLoadedMsg = false;
float g_LoadedMsgTimer = 0.0f;
float g_UpToDateTimer  = 0.0f;

static std::unordered_map<std::string, uintptr_t> g_OffsetCache;

static size_t writeToString(void* ptr, size_t size, size_t nmemb, void* userdata)
{
    std::string* str = static_cast<std::string*>(userdata);
    str->append((char*)ptr, size * nmemb);
    return size * nmemb;
}

static int curlProgressCallback(void*, curl_off_t total, curl_off_t now, curl_off_t, curl_off_t)
{
    if (total > 0)
        g_DownloadProgress = (float)now / (float)total;
    return 0;
}

long getServerLastModified(const std::string& phpUrl)
{
    CURL* curl = curl_easy_init();
    if (!curl) return -1;

    std::string response;

    curl_easy_setopt(curl, CURLOPT_URL, phpUrl.c_str());
    curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, writeToString);
    curl_easy_setopt(curl, CURLOPT_WRITEDATA, &response);
    curl_easy_setopt(curl, CURLOPT_FOLLOWLOCATION, 1L);
    curl_easy_setopt(curl, CURLOPT_TIMEOUT, 20L);
    curl_easy_setopt(curl, CURLOPT_SSL_VERIFYPEER, 0L);

    CURLcode res = curl_easy_perform(curl);
    curl_easy_cleanup(curl);

    if (res != CURLE_OK) {
        snprintf(g_LastDlError, sizeof(g_LastDlError), "php fail: %.150s", curl_easy_strerror(res));
        return -1;
    }

    auto j = json::parse(response, nullptr, false);
    if (j.is_discarded()) { strcpy(g_LastDlError, "php bad reply"); return -1; }

    return j.value("last_modified", -1L);
}

bool extractZipWithProgress(const std::string& zipPath,
                            const std::string& jsonFileName,
                            const std::string& outputPath)
{
    g_IsExtracting = true;
    g_ExtractProgress = 0.0f;

    int err = 0;
    zip* z = zip_open(zipPath.c_str(), ZIP_RDONLY, &err);
    if (!z) { strcpy(g_LastDlError, "zip open fail"); return false; }

    struct zip_stat zs;
    zip_stat_init(&zs);
    if (zip_stat(z, jsonFileName.c_str(), 0, &zs) != 0) {
        zip_close(z);
        return false;
    }

    zip_file* zf = zip_fopen(z, jsonFileName.c_str(), 0);
    if (!zf) {
        zip_close(z);
        return false;
    }

    std::ofstream out(outputPath, std::ios::binary);
    if (!out.is_open()) {
        zip_fclose(zf);
        zip_close(z);
        return false;
    }

    uint64_t total = zs.size;
    uint64_t done  = 0;
    bool ok = true;

    char buf[8192];
    zip_int64_t readBytes;

    while ((readBytes = zip_fread(zf, buf, sizeof(buf))) > 0) {
        out.write(buf, readBytes);
        if (!out) { ok = false; break; } // disk full / write error
        done += (uint64_t)readBytes;
        if (total > 0)
            g_ExtractProgress = (float)((double)done / (double)total);
    }

    if (readBytes < 0) ok = false; // corrupt zip

    out.close();

    // Make sure the extract is COMPLETE, otherwise delete the broken file
    if (!ok || (total > 0 && done != total)) {
        strcpy(g_LastDlError, "zip incomplete");
        remove(outputPath.c_str());
        zip_fclose(zf);
        zip_close(z);
        g_ExtractProgress = 0.0f;
        g_IsExtracting = false;
        return false;
    }

    zip_fclose(zf);
    zip_close(z);

    g_ExtractProgress = 1.0f;
    g_IsExtracting = false;
    return true;
}

bool downloadFileWithProgress(const std::string& url,
                              const std::string& path)
{
    if (g_IsDownloading)
        return false; 

    g_IsDownloading = true;
    g_DownloadProgress = 0.0f;
    strcpy(g_DownloadStatus, "Downloading dump.zip...");

    CURL* curl = curl_easy_init();
    if (!curl) {
        g_IsDownloading = false;
        return false;
    }

    FILE* fp = fopen(path.c_str(), "wb");
    if (!fp) {
        curl_easy_cleanup(curl);
        g_IsDownloading = false;
        strcpy(g_DownloadStatus, "Download failed");
        snprintf(g_LastDlError, sizeof(g_LastDlError), "fopen fail: %.120s", path.c_str());
        return false;
    }

    curl_easy_setopt(curl, CURLOPT_URL, url.c_str());
    curl_easy_setopt(curl, CURLOPT_WRITEDATA, fp);

    
    curl_easy_setopt(curl, CURLOPT_NOPROGRESS, 0L);
    curl_easy_setopt(curl, CURLOPT_XFERINFOFUNCTION, curlProgressCallback);

    
    curl_easy_setopt(curl, CURLOPT_FOLLOWLOCATION, 1L);

    
    curl_easy_setopt(curl, CURLOPT_CONNECTTIMEOUT, 20L);   
    curl_easy_setopt(curl, CURLOPT_TIMEOUT, 600L);         

    
    curl_easy_setopt(curl, CURLOPT_LOW_SPEED_LIMIT, 1024L); 
    curl_easy_setopt(curl, CURLOPT_LOW_SPEED_TIME, 30L);    

    
    curl_easy_setopt(curl, CURLOPT_SSL_VERIFYPEER, 0L);
    curl_easy_setopt(curl, CURLOPT_SSL_VERIFYHOST, 0L);

    
    curl_easy_setopt(curl, CURLOPT_NOSIGNAL, 1L);

    
    curl_easy_setopt(curl, CURLOPT_HTTP_VERSION, CURL_HTTP_VERSION_1_1);
    curl_easy_setopt(curl, CURLOPT_USERAGENT, "AndroidDownloader/1.0");

    CURLcode res = curl_easy_perform(curl);

    fclose(fp);
    curl_easy_cleanup(curl);

    g_IsDownloading = false;

    if (res != CURLE_OK) {
        remove(path.c_str()); 
        strcpy(g_DownloadStatus, "Download failed");
        snprintf(g_LastDlError, sizeof(g_LastDlError), "DL fail: %.150s", curl_easy_strerror(res));
        return false;
    }

    strcpy(g_DownloadStatus, "Download complete");
    return true;
}

bool loadAndBuildCache(const std::string& jsonPath)
{
    std::ifstream file(jsonPath);
    if (!file.is_open()) return false;

    json j;
    try {
        j = json::parse(file);
    } catch (const json::parse_error&) {
        return false; // broken JSON — handled by self-heal in playLoadJson
    }

    if (!j.is_object()) return false;

    std::unordered_map<std::string, uintptr_t> newCache;
    newCache.reserve(200000);

    try {
        for (auto& [cls, cats] : j.items()) {
            if (!cats.is_object()) continue;
            for (auto& [cat, entries] : cats.items()) {
                if (!entries.is_object()) continue;
                for (auto& [name, hexVal] : entries.items()) {
                    if (!hexVal.is_string()) continue; // skip non-strings

                    std::string hex = hexVal.get<std::string>();
                    if (hex.rfind("0x", 0) == 0 || hex.rfind("0X", 0) == 0)
                        hex = hex.substr(2);

                    uintptr_t val = strtoull(hex.c_str(), nullptr, 16);
                    newCache.emplace(cls + "::" + cat + "::" + name, val);
                }
            }
        }
    } catch (const json::exception&) {
        return false;
    }

    // swap instead of clear() — safer if another thread reads while loading
    g_OffsetCache.swap(newCache);

    return true;
}




bool playLoadJson(const std::string& zipUrl,
                  const std::string& phpUrl,
                  const std::string& jsonFileName,
                  const std::string& jsonOutPath)
{
    std::string cacheDir     = NormDir(GetCacheDir());
    std::string zipCachePath = cacheDir + "dump.zip";
    std::string metaPath     = cacheDir + "dump.meta";

    long localTime = -1;
    std::ifstream metaIn(metaPath);
    if (metaIn.is_open()) metaIn >> localTime;

    long serverTime = getServerLastModified(phpUrl);
    bool needDownload = (serverTime != localTime || !std::ifstream(jsonOutPath).good());

    if (needDownload) {
        if (downloadFileWithProgress(zipUrl, zipCachePath) &&
            extractZipWithProgress(zipCachePath, jsonFileName, jsonOutPath)) {
            std::ofstream metaOut(metaPath);
            if (metaOut.is_open()) metaOut << serverTime;
        } else if (!std::ifstream(jsonOutPath).good()) {
            return false; // walang local copy: ulitin sa susunod na ikot
        }
        // Kung may lumang local json: ituloy gamit yun (offline/server-down tolerant)
    }

    if (!loadAndBuildCache(jsonOutPath)) {
        // SELF-HEAL (from shadow-2): if the cache is corrupt, delete meta
        // and json so the next loop re-downloads cleanly.
        remove(metaPath.c_str());
        remove(jsonOutPath.c_str());
        strcpy(g_DownloadStatus, "Corrupt cache, retry next launch");
        return false;
    }

    g_LastDlError[0] = 0;
    g_ShowLoadedMsg = true;
    g_LoadedMsgTimer = 2.0f;
    return true;
}


uintptr_t getOffset(const std::string& cls,
                        const std::string& cat,
                        const std::string& name)
{
    std::string key = cls + "::" + cat + "::" + name;
    auto it = g_OffsetCache.find(key);
    return (it != g_OffsetCache.end()) ? it->second : 0;
}

