#ifndef FLUTTER_MASTG_SECURITY_COMMON_H
#define FLUTTER_MASTG_SECURITY_COMMON_H

#include <android/log.h>
#include <jni.h>

// Logging macros. Release builds log nothing: logcat must not show which check
// found what. The dead branch keeps the arguments compiled, so a variable used
// only for logging is not reported as unused.
#define LOG_TAG "FlutterMastgSecurityNative"
#ifdef NDEBUG
#define LOG_ENABLED 0
#else
#define LOG_ENABLED 1
#endif
#define LOG_AT(level, ...)                                \
  do {                                                    \
    if (LOG_ENABLED) {                                    \
      __android_log_print(level, LOG_TAG, __VA_ARGS__);   \
    }                                                     \
  } while (0)
#define LOGI(...) LOG_AT(ANDROID_LOG_INFO, __VA_ARGS__)
#define LOGE(...) LOG_AT(ANDROID_LOG_ERROR, __VA_ARGS__)
#define LOGD(...) LOG_AT(ANDROID_LOG_DEBUG, __VA_ARGS__)

// Common return values
#define DETECTION_TRUE 1
#define DETECTION_FALSE 0

#endif // FLUTTER_MASTG_SECURITY_COMMON_H
