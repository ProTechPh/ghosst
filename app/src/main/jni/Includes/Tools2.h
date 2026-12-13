#include <map>
#include <jni.h>
#include "Dobby/dobby.h"

namespace Tools {
    
    
    
    bool PVMR(void *address, void *buffer, size_t size, bool write = false);
    void Hook(void *target, void *replace, void **backup);
    bool Read(void *addr, void *buffer, size_t length);
    bool Write(void *addr, void *buffer, size_t length);
    bool ReadAddr(void *addr, void *buffer, size_t length);
    bool WriteAddr(void *addr, void *buffer, size_t length);

    bool PVM_ReadAddr(void *addr, void *buffer, size_t length);
    bool PVM_WriteAddr(void *addr, void *buffer, size_t length);
    
    bool IsPtrValid(void* addr);
    
    
    uintptr_t GetBaseAddress(const char *name);
	uintptr_t GetRealOffsets(const char *libraryName, uintptr_t relativeAddr);
    uintptr_t GetEndAddress(const char *name);
    uintptr_t FindPattern(const char *lib, const char* pattern);

    std::string RandomString(const int len);
    std::string GetPackageName(JNIEnv *env, jobject context);
    uint64_t GetTickCount64();
    bool memcpy_g(void* dst, const void* src, size_t size);
}

template<typename T>
inline bool SafeRead(uintptr_t addr, T &outValue) {
    if (addr < 0x1000)     
        return false;
    if (addr % alignof(void*) != 0) 
        return false;

    return Tools::memcpy_g(&outValue, (void*)addr, sizeof(T));
}

template<typename T>
inline T SafeReadPtr(uintptr_t addr) {
    uintptr_t tmp = 0;

    if (!SafeRead(addr, tmp))
        return 0;

    if (tmp < 0x1000) 
        return 0;

    return reinterpret_cast<T>(tmp);
}


template <typename T>
inline bool SafeWrite(uintptr_t addr, const T& value) {
    if (addr < 0x1000)             // null / invalid
        return false;

    if (addr % alignof(void*) != 0) // alignment check
        return false;

    return Tools::memcpy_g((void*)addr, &value, sizeof(T));
}

