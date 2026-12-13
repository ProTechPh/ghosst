#include <android/log.h>
#include <libgen.h>
#include <fcntl.h>
#include <inttypes.h>
#include <jni.h>
#include <unistd.h>
#include <sys/mman.h>
#include <chrono>

#include "Tools2.h"
#include "obfuscate.h"

#if defined(__arm__)
#define process_vm_readv_syscall 376
#define process_vm_writev_syscall 377
#elif defined(__aarch64__)
#define process_vm_readv_syscall 270
#define process_vm_writev_syscall 271
#elif defined(__i386__)
#define process_vm_readv_syscall 347
#define process_vm_writev_syscall 348
#else
#define process_vm_readv_syscall 310
#define process_vm_writev_syscall 311
#endif

pid_t target_pid = -1;
#define INRANGE(x, a, b)        (x >= a && x <= b)
#define getBits(x)              (INRANGE(x,'0','9') ? (x - '0') : ((x&(~0x20)) - 'A' + 0xa))
#define getByte(x)              (getBits(x[0]) << 4 | getBits(x[1]))

ssize_t process_v(pid_t __pid, const struct iovec *__local_iov, unsigned long __local_iov_count, const struct iovec *__remote_iov, unsigned long __remote_iov_count, unsigned long __flags, bool iswrite) {
    return syscall((iswrite ? process_vm_writev_syscall : process_vm_readv_syscall), __pid, __local_iov, __local_iov_count, __remote_iov, __remote_iov_count, __flags);
}


void restore_protection(void *addr) {
        unsigned long page_size = sysconf(_SC_PAGESIZE);
        void *p = (void *) ((uintptr_t) addr - ((uintptr_t) addr % page_size));
        mprotect(p, page_size, PROT_EXEC | PROT_READ);
    }
    
    


bool Tools::PVMR(void *address, void *buffer, size_t size, bool write) {
    struct iovec local[1];
    struct iovec remote[1];

    local[0].iov_base = buffer;
    local[0].iov_len = size;
    remote[0].iov_base = address;
    remote[0].iov_len = size;

    if (target_pid == -1) {
        target_pid = getpid();
    }

    ssize_t bytes = process_v(target_pid, local, 1, remote, 1, 0, write);
    return bytes == size;
}


void Tools::Hook(void *target, void *replace, void **backup) {
    unsigned long page_size = sysconf(_SC_PAGESIZE);
                void *page_start = (void *) ((uintptr_t) target - ((uintptr_t) target % page_size));
        
        if (mprotect(page_start, page_size, PROT_EXEC | PROT_READ | PROT_WRITE) == 0) {         
            DobbyHook(target, replace, backup);
           // restore_protection(target);
            
        } else {
           
           // fprintf(stderr, "Error setting mprotect for hook target.\n");
        }
}


bool Tools::Read(void *addr, void *buffer, size_t length) {
    // NOTE: the old "skip repeated read" cache returned true WITHOUT copying,
    // leaving stale data in the caller's buffer. Always copy.
    if (!addr || !buffer || length == 0) return false;
    if (!IsPtrValid(addr)) return false;
    uintptr_t end = (uintptr_t)addr + length - 1;
    if (!IsPtrValid((void*)end)) return false;
    memcpy(buffer, addr, length);
    return true;
}


bool Tools::Write(void *addr, void *buffer, size_t length) {
    // NOTE: old version kept a static vector cache across threads with no lock
    // (heap data race) and skipped writes. Always write through.
    if (!addr || !buffer || length == 0) return false;
    if (!IsPtrValid(addr)) return false;
    uintptr_t end = (uintptr_t)addr + length - 1;
    if (!IsPtrValid((void*)end)) return false;
    memcpy(addr, buffer, length);
    return true;
}

bool Tools::ReadAddr(void *addr, void *buffer, size_t length) {
    // No skip-cache (it returned true without copying) and no mprotect games
    // on live game mappings — plain validated copy.
    if (!addr || !buffer || length == 0) return false;
    if (!IsPtrValid(addr)) return false;
    uintptr_t end = (uintptr_t)addr + length - 1;
    if (!IsPtrValid((void*)end)) return false;
    memcpy(buffer, addr, length);
    return true;
}


bool Tools::WriteAddr(void *addr, void *buffer, size_t length) {
    // No cross-thread static vector cache (heap data race), no mprotect games.
    if (!addr || !buffer || length == 0) return false;
    if (!IsPtrValid(addr)) return false;
    uintptr_t end = (uintptr_t)addr + length - 1;
    if (!IsPtrValid((void*)end)) return false;
    memcpy(addr, buffer, length);
    return true;
}


bool Tools::PVM_ReadAddr(void *addr, void *buffer, size_t length) {
    // Old cache returned true without filling the buffer on repeat reads.
    if (!addr || !buffer || length == 0) return false;
    return Tools::PVMR(addr, buffer, length, false);
}

bool Tools::PVM_WriteAddr(void *addr, void *buffer, size_t length) {
    if (!addr || !buffer || length == 0) return false;
    return Tools::PVMR(addr, buffer, length, true);
}


bool Tools::IsPtrValid(void* addr) {
    if (!addr) return false;

    // 1. STRIP TAG BITS (for Android 16 MTE and 64-bit pointer tagging)
    uintptr_t clean_addr = reinterpret_cast<uintptr_t>(addr) & 0x00FFFFFFFFFFFFFFULL;
    if (clean_addr < 0x1000) return false;

    // Fast probe via a safe system call check (no alignment requirement).

    // 2. PRIMARY PROBE: mincore system call — asks whether the page is resident.
    // Safe, very fast, and not blocked by Android 16 SELinux for our own app.
    unsigned char vec = 0;
    long page_size = sysconf(_SC_PAGESIZE);
    void* page_start = reinterpret_cast<void*>(clean_addr & ~(page_size - 1));
    
    if (mincore(page_start, 1, &vec) == 0) {
        return true;
    }

    // 3. FALLBACK PROBE (in case mincore fails on some custom kernels):
    // attempt a write to a dummy invalid fd (-1). Invalid memory -> kernel returns EFAULT;
    // valid memory -> kernel returns EBADF (bad fd, but memory itself is readable).
    int result = write(-1, reinterpret_cast<void*>(clean_addr), 1);
    if (result == -1 && errno == EFAULT) {
        return false; // genuinely invalid memory
    }

    // EBADF means the system accepted the memory and only rejected the fd (pointer is valid).
    return (errno == EBADF);
}


uintptr_t Tools::GetBaseAddress(const char *name) {
    uintptr_t base = 0;
    char line[512];

    FILE *f = fopen(OBFUSCATE("/proc/self/maps"), OBFUSCATE("r"));

    if (!f) {
        return 0;
    }
    while (fgets(line, sizeof line, f)) {
        uintptr_t tmpBase;
        char tmpName[256];
        if (sscanf(line, "%" PRIXPTR "-%*" PRIXPTR "%*s %*s %*s %*s %s", &tmpBase, tmpName) > 0) {
            if (!strcmp(basename(tmpName), name)) {
                base = tmpBase;
                break;
            }
        }
    }

    fclose(f);
    return base;
}

uintptr_t Tools::GetRealOffsets(const char *libraryName, uintptr_t relativeAddr) {
	uintptr_t libBase = Tools::GetBaseAddress(libraryName);
	if (libBase == 0)
		return 0;
	return (reinterpret_cast<uintptr_t>(libBase + relativeAddr));
}


uintptr_t Tools::GetEndAddress(const char *name) {
    uintptr_t end = 0;
    char line[512];

    FILE *f = fopen(OBFUSCATE("/proc/self/maps"), OBFUSCATE("r"));

    if (!f) {
        return 0;
    }

    bool found = false;
    while (fgets(line, sizeof line, f)) {
        uintptr_t tmpEnd;
        char tmpName[256];
        if (sscanf(line, "%*" PRIXPTR "-%" PRIXPTR "%*s %*s %*s %*s %s", &tmpEnd, tmpName) > 0) {
            if (!strcmp(basename(tmpName), name)) {
                if (!found) {
                    found = true;
                }
            } else {
                if (found) {
                    end = tmpEnd;
                    break;
                }
            }
        }
    }

    fclose(f);
    return end;
}


uintptr_t Tools::FindPattern(const char *lib, const char *pattern) {
    auto start = GetBaseAddress(lib);
    if (!start)
        return 0;
    auto end = GetEndAddress(lib);
    if (!end)
        return 0;
    auto curPat = reinterpret_cast<const unsigned char *>(pattern);
    uintptr_t firstMatch = 0;
    for (uintptr_t pCur = start; pCur < end; ++pCur) {
        if (*(uint8_t *) curPat == (uint8_t) '\?' || *(uint8_t *) pCur == getByte(curPat)) {
            if (!firstMatch) {
                firstMatch = pCur;
            }
            curPat += (*(uint16_t *) curPat == (uint16_t) '\?\?' || *(uint8_t *) curPat != (uint8_t) '\?') ? 2 : 1;
            if (!*curPat) {
                return firstMatch;
            }
            curPat++;
            if (!*curPat) {
                return firstMatch;
            }
        } else if (firstMatch) {
            pCur = firstMatch;
            curPat = reinterpret_cast<const unsigned char *>(pattern);
            firstMatch = 0;
        }
    }
    return 0;
}

template<typename T>
void Writes(uintptr_t address, T data) {
    Tools::PVMR((void *) address, reinterpret_cast<void *>(&data), sizeof(T), true);
}

template<typename T = uintptr_t>
T Read(uintptr_t addr) {
    T result{};
    if (Tools::PVM_ReadAddr((void *) addr, &result, sizeof(T))) {
        return result;
    }
    return result;
}

std::string Tools::RandomString(const int len) {
    static const char alphanumerics[] = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz";
    srand((unsigned) time(0) * getpid());
    std::string tmp;
    tmp.reserve(len);
    for (int i = 0; i < len; ++i) {
        tmp += alphanumerics[rand() % (sizeof(alphanumerics) - 1)];
    }
    return tmp;
}

std::string Tools::GetPackageName(JNIEnv *env, jobject context) {
    jclass contextClass = env->FindClass("android/content/Context");
    jmethodID getPackageNameId = env->GetMethodID(contextClass, "getPackageName", "()Ljava/lang/String;");
    auto str = (jstring) env->CallObjectMethod(context, getPackageNameId);
    return env->GetStringUTFChars(str, 0);
}


uint64_t Tools::GetTickCount64() {
    auto now = std::chrono::steady_clock::now();
    auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(now.time_since_epoch()).count();
    return static_cast<uint64_t>(ms);
}


bool Tools::memcpy_g(void* dst, const void* src, size_t size) {
        if (!src) return false;
        uintptr_t a = (uintptr_t)src;

        if (a == 0 || a < 0x1000) return false;
        if (a % alignof(void*) != 0) return false;

        try {
            memcpy(dst, src, size);
            return true;
        } catch (...) {
            return false;
        }
    }


