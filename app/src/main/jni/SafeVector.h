#pragma once

#include <vector>
#include <mutex>
#include <algorithm>

// From shadow-2 (main.cpp), LogInfo removed (BootLog stripped).
// Purpose: the ConfigInstance vectors in 0x.cpp are SafeVector so the
// CallInstance.h batch scanner works (get_copy/appendUnique/clear)
// WITHOUT modifying Skins.h and mem.h — they use the same API
// (range-for, .empty(), .size(), .get_copy(), .push_back()).
template <typename T>
class SafeVector {
private:
    std::vector<T>          vec;
    std::mutex              mtx;
    const char*             name = "?";
    static inline std::vector<SafeVector*> g_registry;

public:
    SafeVector(const char* n = "?") : name(n) { g_registry.push_back(this); }

    void push_back(const T& val) {
        std::lock_guard<std::mutex> lock(mtx);
        if (std::find(vec.begin(), vec.end(), val) == vec.end())
            vec.push_back(val);
    }

    bool   empty() { std::lock_guard<std::mutex> l(mtx); return vec.empty(); }
    size_t size()  { std::lock_guard<std::mutex> l(mtx); return vec.size();  }

    void clear() {
        std::lock_guard<std::mutex> l(mtx);
        vec.clear();
    }

    std::vector<T> get_copy() {
        std::lock_guard<std::mutex> l(mtx);
        return vec;
    }

    auto begin()       { return vec.begin(); }
    auto end()         { return vec.end();   }
    auto begin() const { return vec.begin(); }
    auto end()   const { return vec.end();   }

    void appendUnique(std::vector<T>& src) {
        if (src.empty()) return;
        std::lock_guard<std::mutex> l(mtx);
        vec.insert(vec.end(), src.begin(), src.end());
        std::sort(vec.begin(), vec.end());
        vec.erase(std::unique(vec.begin(), vec.end()), vec.end());
    }
};
