#ifndef FLUTTER_MASTG_SECURITY_DEBUGGER_DETECTION_H
#define FLUTTER_MASTG_SECURITY_DEBUGGER_DETECTION_H

#include "common.h"

/**
 * Check if a debugger is attached
 * Checks specifically for active debuggers (TracerPid)
 */
int detect_active_debugger(void);

/**
 * Checks specifically for hooking frameworks (Frida, Xposed)
 */
int detect_hooking_framework(void);

#endif // FLUTTER_MASTG_SECURITY_DEBUGGER_DETECTION_H
