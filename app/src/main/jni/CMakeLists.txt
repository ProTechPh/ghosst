cmake_minimum_required(VERSION 3.22.1)
project("HELLKNOWN")

# Android target (ShadowNew update: explicit platform 24 = Android 7.0+, 16KB page ready)
set(ANDROID_PLATFORM android-24)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# ccache: malaking tulong sa Android Studio / AndroidIDE incremental build
find_program(CCACHE_BIN ccache)
if(CCACHE_BIN)
    set(CMAKE_C_COMPILER_LAUNCHER ${CCACHE_BIN})
    set(CMAKE_CXX_COMPILER_LAUNCHER ${CCACHE_BIN})
endif()

set(COMMON_FLAGS "-Wno-error=format-security -fvisibility=hidden -ffunction-sections -fdata-sections -w")
set(CMAKE_C_FLAGS "${CMAKE_C_FLAGS} ${COMMON_FLAGS}")
# Ox keeps -frtti (may dynamic_cast sa Skins/Hooking); Shadow uses -fno-rtti pero delikado dito kaya keep -frtti
set(CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS} ${COMMON_FLAGS} -fpermissive -fexceptions -frtti")

# 16KB page-size (Android 15+ requirement) + gc-sections + static stdc++
set(CMAKE_SHARED_LINKER_FLAGS "${CMAKE_SHARED_LINKER_FLAGS} -Wl,--no-keep-memory -Wl,--threads=1 -Wl,--gc-sections -Wl,-z,max-page-size=16384 -static-libstdc++")
set(CMAKE_CXX_FLAGS_RELEASE "${CMAKE_CXX_FLAGS_RELEASE} -O3 -flto -fvisibility=hidden -fvisibility-inlines-hidden")
set(CMAKE_SHARED_LINKER_FLAGS_RELEASE "${CMAKE_SHARED_LINKER_FLAGS_RELEASE} -Wl,--gc-sections -Wl,--strip-all -Wl,-z,max-page-size=16384")

add_library(libcurl STATIC IMPORTED)
set_target_properties(libcurl PROPERTIES IMPORTED_LOCATION
    ${CMAKE_CURRENT_SOURCE_DIR}/curl/curl-android-${ANDROID_ABI}/lib/libcurl.a)

add_library(libssl STATIC IMPORTED)
set_target_properties(libssl PROPERTIES IMPORTED_LOCATION
    ${CMAKE_CURRENT_SOURCE_DIR}/curl/openssl-android-${ANDROID_ABI}/lib/libssl.a)

add_library(libcrypto STATIC IMPORTED)
set_target_properties(libcrypto PROPERTIES IMPORTED_LOCATION
    ${CMAKE_CURRENT_SOURCE_DIR}/curl/openssl-android-${ANDROID_ABI}/lib/libcrypto.a)

add_library(libdobby STATIC IMPORTED)
set_target_properties(libdobby PROPERTIES IMPORTED_LOCATION
    ${CMAKE_CURRENT_SOURCE_DIR}/Includes/Dobby/libraries/${ANDROID_ABI}/libdobby.a)

# Shadowhook (ShadowNew update): optional — kung na-copy mo Shadowhook/ folder, auto-link; kung wala, Dobby pa rin gagana
if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/Shadowhook/libraries/${ANDROID_ABI}/libShadowhook.a")
    add_library(libShadowhook STATIC IMPORTED)
    set_target_properties(libShadowhook PROPERTIES IMPORTED_LOCATION
        ${CMAKE_CURRENT_SOURCE_DIR}/Shadowhook/libraries/${ANDROID_ABI}/libShadowhook.a)
    set(SHADOWHOOK_LIB libShadowhook)
else()
    set(SHADOWHOOK_LIB "")
endif()

file(GLOB SOURCE_FILES
    "${CMAKE_CURRENT_SOURCE_DIR}/*.cpp"
    "${CMAKE_CURRENT_SOURCE_DIR}/*.c"
    "${CMAKE_CURRENT_SOURCE_DIR}/ImGui/*.cpp"
    "${CMAKE_CURRENT_SOURCE_DIR}/Includes/KittyMemory/*.cpp"
    "${CMAKE_CURRENT_SOURCE_DIR}/Includes/IL2Cpp/*.cpp"
    "${CMAKE_CURRENT_SOURCE_DIR}/Includes/OxFADED/*.cpp"
    "${CMAKE_CURRENT_SOURCE_DIR}/Includes/Substrate/*.cpp"
    "${CMAKE_CURRENT_SOURCE_DIR}/Includes/Substrate/*.c"
    "${CMAKE_CURRENT_SOURCE_DIR}/Includes/enc/*.cpp"
    "${CMAKE_CURRENT_SOURCE_DIR}/Includes/enc/*.c"
    "${CMAKE_CURRENT_SOURCE_DIR}/libzip/*.c"
    "${CMAKE_CURRENT_SOURCE_DIR}/Includes/Tools.cpp"
)

add_library(HELLKNOWN SHARED ${SOURCE_FILES})

set_target_properties(HELLKNOWN PROPERTIES
    LIBRARY_OUTPUT_DIRECTORY "${CMAKE_SOURCE_DIR}/../jniLibs/${ANDROID_ABI}"
    OUTPUT_NAME "HELLKNOWN"
)

target_include_directories(HELLKNOWN PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}
    ${CMAKE_CURRENT_SOURCE_DIR}/curl/curl-android-${ANDROID_ABI}/include
    ${CMAKE_CURRENT_SOURCE_DIR}/curl/openssl-android-${ANDROID_ABI}/include
    ${CMAKE_CURRENT_SOURCE_DIR}/libzip
    ${CMAKE_CURRENT_SOURCE_DIR}/Includes
    ${CMAKE_CURRENT_SOURCE_DIR}/Includes/Dobby
    ${CMAKE_CURRENT_SOURCE_DIR}/Includes/IL2Cpp
    ${CMAKE_CURRENT_SOURCE_DIR}/Includes/KittyMemory
    ${CMAKE_CURRENT_SOURCE_DIR}/Includes/OxFADED
    ${CMAKE_CURRENT_SOURCE_DIR}/Includes/BStructs
)

# Shadowhook headers kung present
if(SHADOWHOOK_LIB)
    target_include_directories(HELLKNOWN PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/Shadowhook)
endif()

target_link_libraries(HELLKNOWN
    ${SHADOWHOOK_LIB}
    libdobby
    libcurl
    libssl
    libcrypto
    log
    android
    z
    EGL
    GLESv2
    GLESv3
    atomic
    m
)

# ShadowNew update: siguraduhing makopya sa jniLibs (Android Studio reliably picks this up)
add_custom_command(
    TARGET HELLKNOWN POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E make_directory "${CMAKE_CURRENT_SOURCE_DIR}/../jniLibs/${ANDROID_ABI}"
    COMMAND ${CMAKE_COMMAND} -E copy $<TARGET_FILE:HELLKNOWN> "${CMAKE_CURRENT_SOURCE_DIR}/../jniLibs/${ANDROID_ABI}/"
    COMMENT "Kinokopya libHELLKNOWN.so sa jniLibs/${ANDROID_ABI}..."
)
