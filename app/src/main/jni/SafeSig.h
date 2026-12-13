#pragma once
// Shared crash-guard + thread-safe settings map.
// Replaces the per-file sigaction/sigsetjmp guards that raced across threads
// and longjmp'd into already-returned constructor frames.
#include <signal.h>
#include <setjmp.h>
#include <string.h>
#include <mutex>
#include <string>
#include <unordered_map>

namespace SafeSig {
    inline thread_local sigjmp_buf* tl_env = nullptr;
    inline std::mutex g_m;
    inline int g_ref = 0;
    inline struct sigaction g_oldSegv, g_oldBus;

    inline void Handler(int sig, siginfo_t* info, void* ctx) {
        if (tl_env) {
            sigjmp_buf* e = tl_env;
            tl_env = nullptr;
            siglongjmp(*e, 1);
        }
        struct sigaction* o = (sig == SIGBUS) ? &g_oldBus : &g_oldSegv;
        if (o->sa_flags & SA_SIGINFO) {
            if (o->sa_sigaction) { o->sa_sigaction(sig, info, ctx); return; }
        } else if (o->sa_handler && o->sa_handler != SIG_DFL && o->sa_handler != SIG_IGN) {
            o->sa_handler(sig);
            return;
        }
        signal(sig, SIG_DFL);
    }

    inline void Acquire() {
        std::lock_guard<std::mutex> l(g_m);
        if (g_ref++ == 0) {
            struct sigaction a;
            memset(&a, 0, sizeof(a));
            a.sa_sigaction = Handler;
            sigemptyset(&a.sa_mask);
            a.sa_flags = SA_SIGINFO | SA_ONSTACK;
            sigaction(SIGSEGV, &a, &g_oldSegv);
            sigaction(SIGBUS, &a, &g_oldBus);
        }
    }
    inline void Release() {
        std::lock_guard<std::mutex> l(g_m);
        if (g_ref > 0 && --g_ref == 0) {
            sigaction(SIGSEGV, &g_oldSegv, nullptr);
            sigaction(SIGBUS, &g_oldBus, nullptr);
        }
    }

    // sigsetjmp MUST be called by the function that owns the Scope (never inside a ctor).
    struct Scope {
        sigjmp_buf env;
        sigjmp_buf* prev = nullptr;
        bool armed = false;
        void arm() { prev = tl_env; tl_env = &env; Acquire(); armed = true; }
        ~Scope() { if (armed) { tl_env = prev; Release(); } }
    };
}

#define SAFESIG_GUARD_OR_RETURN(name) \
    SafeSig::Scope name; \
    if (sigsetjmp(name.env, 1) != 0) return; \
    name.arm();

// unordered_map whose lookups/inserts are serialized. Element references stay
// valid across rehash, so &map["key"] held by the UI is still fine.
template <class K, class V>
struct SafeMap : std::unordered_map<K, V> {
    using Base = std::unordered_map<K, V>;
    mutable std::recursive_mutex m;
    SafeMap() = default;
    SafeMap(const SafeMap& o) : Base(static_cast<const Base&>(o)) {}
    SafeMap& operator=(const SafeMap& o) {
        if (this != &o) { std::lock_guard<std::recursive_mutex> l(m); Base::operator=(static_cast<const Base&>(o)); }
        return *this;
    }
    V& operator[](const K& k) { std::lock_guard<std::recursive_mutex> l(m); return Base::operator[](k); }
    V& operator[](K&& k) { std::lock_guard<std::recursive_mutex> l(m); return Base::operator[](std::move(k)); }
    typename Base::iterator find(const K& k) { std::lock_guard<std::recursive_mutex> l(m); return Base::find(k); }
    typename Base::const_iterator find(const K& k) const { std::lock_guard<std::recursive_mutex> l(m); return Base::find(k); }
    size_t count(const K& k) const { std::lock_guard<std::recursive_mutex> l(m); return Base::count(k); }
};
