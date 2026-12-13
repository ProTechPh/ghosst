#pragma once
#include <stdio.h>
#include <stdarg.h>
#include <string.h>
#include <dlfcn.h>
#include <jni.h>
#include <unistd.h>
#include <android/log.h>
#include <unwind.h>
#include <dlfcn.h>

/*

std::string getLibraryName(void *address)
{
    Dl_info info;
    if (!dladdr(address, &info) || !info.dli_fname)
        return "unknown";

    std::string path(info.dli_fname);

    static const std::vector<std::string> libraries = {
    "libzstd.so",
    "libWGRecorderApi.so",
    "libWGRecorder.so",
    "libvideotexture.so",
    "libunity.so",
    "libtgpa.so",
    "libTDataMaster.so",
    "libTCUpload.so",
    "libsnapdragon_services_qape.qti.so",
    "libsnapdragon_services_adk.qti.so",
    "libsaf.so",
    "libRoosterNN.so",
    "libResonanceAudioFX.so",
    "libQtsVFS.so",
    "libQAPECSharp.qti.so",
    "libPxKit3.so",
    "libPxGameletCore.so",
    "libPxExtJava.so",
    "libPxExtFFi.so",
    "libPxEntryLite.so",
    "libPxEmbedded.so",
    "libPluginCrosCurl.so",
    "libPixVideo.so",
    "libpixuiCurl.so",
    "libPixUI_Unity.so",
    "libPixFFmpeg.so",
    "libpandora.so",
    "libMSDKUnityAdapter.so",
    "libMSDKPIXWebView.so",
    "libMSDKPIXTDM.so",
    "libMSDKPIXSystem.so",
    "libMSDKPIXGarena.so",
    "libMSDKPIXFirebase.so",
    "libMSDKPIXCore.so",
    "libMSDKPIXAppsFlyer.so",
    "libMMCodecSdk.so",
    "libMcDSP.so",
    "libmagt.so",
    "libitophttpdns.so",
    "libGVoicePlugin.so",
    "libGPixUI.so",
    "libGemPlugin.so",
    "libGCloudVoice.so",
    "libgcloudcore.so",
    "libgcloud.so",
    "libDolbyStereoRenderer.so",
    "libDolbyAtmosRenderer.so",
    "libcrosCurl.so",
    "libCrashSightTest.so",
    "libCrashSightPlugin.so",
    "libCrashSight.so",
    "libCrankcaseAudioREVModelPlayer.so",
    "libavbase.so",
    "libApmInterceptor.so",
    "libApmBacktrace.so",
    "libapm.so",
    "libanort.so",
    "libanogs.so",
    "libAkStereoDelay.so",
    "libAkSoundEngine.so",
    "libAkMotion.so",
    "libAkDelayWG.so",
    "libAkConvolutionReverb.so"
    };

    for (const auto &lib : libraries)
    {
        if (path.find(lib) != std::string::npos)
            return lib;
    }

    return path; // fallback = full path
}
*/


std::string getRegionName(void* addr)
{
    uintptr_t target = (uintptr_t)addr;

    std::ifstream maps("/proc/self/maps");
    std::string line;

    while (std::getline(maps, line)) {
        uintptr_t start, end;
        char perm[5];
        char path[256] = {0};

        if (sscanf(line.c_str(),
                   "%lx-%lx %4s %*s %*s %*s %255s",
                   &start, &end, perm, path) >= 3) {

            if (target >= start && target < end) {
                if (path[0])
                    return std::string(path);
                else
                    return "[anon]";
            }
        }
    }
    return "unknown";
}

std::string identifyRegion(void* addr)
{
    Dl_info info;
    if (dladdr(addr, &info) && info.dli_fname)
        return info.dli_fname;

    return getRegionName(addr);
}



#define MAX_BT 10

typedef struct {
    uintptr_t pcs[MAX_BT];
    int count;
} bt_ctx_t;

static _Unwind_Reason_Code bt_unwind_cb(struct _Unwind_Context *ctx, void *arg)
{
    bt_ctx_t *bt = (bt_ctx_t *)arg;
    if (bt->count >= MAX_BT)
        return _URC_END_OF_STACK;

    uintptr_t pc = _Unwind_GetIP(ctx);
    if (pc)
        bt->pcs[bt->count++] = pc;

    return _URC_NO_REASON;
}

static int collect_backtrace(uintptr_t *out, int max)
{
    bt_ctx_t bt;
    bt.count = 0;

    _Unwind_Backtrace(bt_unwind_cb, &bt);

    int n = bt.count < max ? bt.count : max;
    memcpy(out, bt.pcs, n * sizeof(uintptr_t));
    return n;
}



void LogCallChain(const char *tag)
{
    uintptr_t bt[MAX_BT];
    int n = collect_backtrace(bt, MAX_BT);

    LogToFile("========== [%s] CALL CHAIN ==========", tag);

    for (int i = 0; i < n; i++)
    {
        Dl_info info;
        if (dladdr((void *)bt[i], &info) && info.dli_fname)
        {
            uintptr_t off = bt[i] - (uintptr_t)info.dli_fbase;
            std::string lib = getLibraryName((void *)bt[i]);

            LogToFile(
                "#%02d | %s | 0x%lX | %s",
                i,
                lib.c_str(),
                off,
                info.dli_fname
            );
        }
        else
        {
            LogToFile("#%02d | unknown | 0x%lX", i, bt[i]);
        }
    }

    LogToFile("====================================");
}







static inline uintptr_t GetCallerOffset() {
    uintptr_t ret = (uintptr_t)__builtin_return_address(0);
    return ret - m_Anogs;
}


void GetLog(const char *fmt, ...) {
    uintptr_t off = GetCallerOffset();

    char buf[1024];

    va_list args;
    va_start(args, fmt);
    vsnprintf(buf, sizeof(buf), fmt, args);
    va_end(args);

    LogToFile("0x%lX : \"%s\"", off, buf);
}



void GetLog() {
uintptr_t off = GetCallerOffset();
LogToFile("0x%lX", off);
}

// ===============================
// STRING FILTER (ANTI-CRASH)
// ===============================
static inline bool isPrintable(const void *p, size_t n) {
    if (!p || n == 0 || n > 0x1000) return false;
    const unsigned char *c = (const unsigned char *)p;
    for (size_t i = 0; i < n; i++) {
        if (c[i] == 0) break;
        if (c[i] < 0x20 || c[i] > 0x7E)
            return false;
    }
    return true;
}

static inline bool is_printable_str(const char *s, size_t max = 128) {
    if (!s) return false;
    for (size_t i = 0; i < max && s[i]; i++) {
        if (!isprint((unsigned char)s[i]))
            return false;
    }
    return true;
}


// ===============================
// memcpy / memmove
// ===============================
static void* (*orig_memcpy)(void*, const void*, size_t);
static void* hook_memcpy(void* dst, const void* src, size_t n) {
   // GetLog();
    
    if (isPrintable(src, n)) {
        uintptr_t off = GetCallerOffset();
        
        LogToFile("[memcpy] caller=0x%lX str=\"%.*s\"",
            off, (int)n, (char*)src);
            
    }
    
    return orig_memcpy(dst, src, n);
}

static void* (*orig_memmove)(void*, const void*, size_t);
static void* hook_memmove(void* dst, const void* src, size_t n) {
    if (isPrintable(src, n)) {
        /*
        if (strcmp((char*) src, "libanogs.so") == 0 ||
            strcmp((char*) src, "mrpcs_a_L53.data") == 0
            ) {
            return 0;
        }
        */
        LogToFile("[memmove] caller=%p str=\"%.*s\"",
            __builtin_return_address(0), (int)n, (char*)src);
            
    }
    return orig_memmove(dst, src, n);
}

// ===============================
// strcpy / strncpy
// ===============================
static char* (*orig_strcpy)(char*, const char*);
static char* hook_strcpy(char* dst, const char* src) {
    if (isPrintable(src, 256)) {
        auto off = GetCallerOffset();
        LogToFile("[strcpy] caller=%p str=\"%s\"",
            off, src);
            
    }
    return orig_strcpy(dst, src);
}

static char* (*orig_strncpy)(char*, const char*, size_t);
static char* hook_strncpy(char* dst, const char* src, size_t n) {
    if (isPrintable(src, n)) {
        LogToFile("[strncpy] caller=%p str=\"%.*s\"",
            __builtin_return_address(0), (int)n, src);
    }
    return orig_strncpy(dst, src, n);
}


// ===============================
// strcmp / strncmp
// ===============================
static int (*orig_strcmp)(const char*, const char*);
static int hook_strcmp(const char* a, const char* b) {
    if (isPrintable(a, 128) || isPrintable(b, 128)) {
        LogToFile("[strcmp] caller=%p A=\"%s\" B=\"%s\"",
            __builtin_return_address(0),
            a ? a : "NULL",
            b ? b : "NULL");
    }
    return orig_strcmp(a, b);
}

static int (*orig_strncmp)(const char*, const char*, size_t);
static int hook_strncmp(const char* a, const char* b, size_t n) {
    if (isPrintable(a, n) || isPrintable(b, n)) {
        LogToFile("[strncmp] caller=%p A=\"%.*s\" B=\"%.*s\"",
            __builtin_return_address(0),
            (int)n, a ? a : "",
            (int)n, b ? b : "");
    }
    return orig_strncmp(a, b, n);
}

// ===============================
// snprintf / vsnprintf
// ===============================
static int (*orig_snprintf)(char*, size_t, const char*, ...);
static int hook_snprintf(char* buf, size_t size, const char* fmt, ...) {

    if (isPrintable(fmt, 256)) {
        LogToFile("[snprintf] caller=%p fmt=\"%s\"",
            __builtin_return_address(0), fmt);
    }

    va_list ap;
    va_start(ap, fmt);
    int r = vsnprintf(buf, size, fmt, ap);
    va_end(ap);

    if (isPrintable(buf, size)) {
        LogToFile("[snprintf OUT] \"%s\"", buf);
    }
    return r;
}

// ===============================
// open / fopen
// ===============================
/*
static int (*orig_open)(const char*, int, ...);
static int hook_open(const char* path, int flags, ...) {
    if (path) {
        LogToFile("[open] caller=%p path=\"%s\"",
            __builtin_return_address(0), path);
    }
    return orig_open(path, flags);
}


static FILE* (*orig_fopen)(const char*, const char*);
static FILE* hook_fopen(const char* path, const char* mode) {
    if (path) {
        LogToFile("[fopen] caller=%p path=\"%s\"",
            __builtin_return_address(0), path);
    }
    return orig_fopen(path, mode);
}
*/

// ===============================
// dlopen / dlsym
// ===============================
static void* (*orig_dlopen)(const char*, int);
static void* hook_dlopen(const char* lib, int flag) {
    if (lib) {
        LogToFile("[dlopen] \"%s\"", lib);
    }
    return orig_dlopen(lib, flag);
}
/*
static void* (*orig_dlsym)(void*, const char*);
static void* hook_dlsym(void* h, const char* sym) {
    if (sym) {
        LogToFile("[dlsym] \"%s\"", sym);
    }
    return orig_dlsym(h, sym);
}
*/

void *(*omemset)(void *s, int c, size_t n);
void *hmemset(void *s, int c, size_t n) {
    LogCallChain("memset");
    return omemset(s, c, n);
}

void *(*ommap)(void *addr, size_t len, int prot, int flags, int fd, uint64_t offset);
void *hmmap(void *addr, size_t len, int prot, int flags, int fd, uint64_t offset) {
    
    LogCallChain("mmap");
    
    return ommap(addr, len, prot, flags, fd, offset);
}


static int (*orig_nanosleep)(const struct timespec *req, struct timespec *rem);
int hooked_nanosleep(const struct timespec *req,
                     struct timespec *rem)
{
    
    LogCallChain("nano");

    return orig_nanosleep(req, rem);
}



static size_t (*orig_strlen)(const char *);
size_t hooked_strlen(const char *s)
{
    if (s && is_printable_str(s) && strlen(s) > 4) {
        uintptr_t off = GetCallerOffset();
        LogToFile("offset: 0x%lX \"%s\"", off, s);
        
    }
    return orig_strlen(s);
}

/*
static char *(*orig_strstr)(const char *, const char *);
char *hooked_strstr(const char *haystack, const char *needle)
{
    if (haystack && needle &&
        is_printable_str(haystack) &&
        is_printable_str(needle))
    {
       // LogToFile("[strstr] \"%s\" ⊃ \"%s\"", haystack, needle);
        GetLog(haystack);
    }
    return orig_strstr(haystack, needle);
}
*/



// ===============================
// JNI STRING
// ===============================
static jstring (*orig_NewStringUTF)(JNIEnv*, const char*);
static jstring hook_NewStringUTF(JNIEnv* env, const char* s) {
    if (isPrintable(s, 256)) {
        LogToFile("[JNI NewStringUTF] \"%s\"", s);
    }
    return orig_NewStringUTF(env, s);
}

