#pragma once
#include <chrono>
#include <thread>


using ms = std::chrono::milliseconds;
using seconds = std::chrono::seconds;


inline void SafeSleep(ms t) {
    std::this_thread::sleep_for(t);
}

inline void SafeSleep(seconds t) {
    std::this_thread::sleep_for(t);
}
