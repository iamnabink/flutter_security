cmake_minimum_required(VERSION 3.22.1)

project("flutter_mastg_security_native")

# Security hardening flags
set(CMAKE_C_FLAGS "${CMAKE_C_FLAGS} -Wall -Werror -fvisibility=hidden -fstack-protector-strong")
set(CMAKE_C_FLAGS_RELEASE "${CMAKE_C_FLAGS_RELEASE} -s -fomit-frame-pointer -O3")

# Position-independent code
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

# Create the native library
add_library(
    flutter_mastg_security_native
    SHARED
    flutter_mastg_security_native.c
    emulator_detection.c
    root_detection.c
    debugger_detection.c
    proxy_detection.c
    vpn_detection.c
)

# Link required libraries
target_link_libraries(
    flutter_mastg_security_native
    android
    log
    dl
)

# Enforce 16KB page size for Android 15 support
target_link_options(
    flutter_mastg_security_native
    PRIVATE
    "-Wl,-z,max-page-size=16384"
)

# Hide symbols
set_target_properties(
    flutter_mastg_security_native
    PROPERTIES
    C_VISIBILITY_PRESET hidden
)
