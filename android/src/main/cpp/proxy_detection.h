#ifndef FLUTTER_MASTG_SECURITY_PROXY_DETECTION_H
#define FLUTTER_MASTG_SECURITY_PROXY_DETECTION_H

#include "common.h"

/**
 * Check if a proxy is configured
 *
 * Checks system proxy settings
 *
 * @return DETECTION_TRUE if proxy detected, DETECTION_FALSE otherwise
 */
int detect_proxy(void);

#endif // FLUTTER_MASTG_SECURITY_PROXY_DETECTION_H
