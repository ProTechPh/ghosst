#pragma once

const char* offsetToString(uintptr_t offset) {
    static char buf[32];
    sprintf(buf, "0x%lX", (unsigned long)offset);
    return buf;
}


