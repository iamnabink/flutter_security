#ifndef FLUTTER_MASTG_SECURITY_ROOT_DETECTION_H
#define FLUTTER_MASTG_SECURITY_ROOT_DETECTION_H

#include "common.h"

/**
 * Check if the device is rooted
 *
 * Uses multiple detection methods:
 * - SU binary checks
 * - Root management app checks
 * - System partition write access
 * - Dangerous properties
 *
 * @return DETECTION_TRUE if root detected, DETECTION_FALSE otherwise
 */
int detect_root(void);

#endif // FLUTTER_MASTG_SECURITY_ROOT_DETECTION_H
