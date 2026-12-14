package com.iamnabink.mastg_security.security

import android.accessibilityservice.AccessibilityServiceInfo
import android.content.Context
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.os.Build
import android.view.accessibility.AccessibilityManager

/**
 * Finds enabled accessibility services that could log what the user types or
 * tap on their behalf (MASVS-PLATFORM-3). A service is trusted only when it is
 * preinstalled or came from a trusted store; `isAccessibilityTool` is declared
 * by the service itself, so sideloaded malware can claim it.
 */
class AccessibilityServiceDetector(
    private val context: Context,
    private val isTrustedInstaller: (String?) -> Boolean
) {

    fun untrustedServicePackages(): List<String> {
        val manager = context.getSystemService(Context.ACCESSIBILITY_SERVICE)
            as? AccessibilityManager ?: return emptyList()
        val packageManager = context.packageManager
        return manager
            .getEnabledAccessibilityServiceList(AccessibilityServiceInfo.FEEDBACK_ALL_MASK)
            .mapNotNull { it.resolveInfo?.serviceInfo?.applicationInfo }
            .filterNot { app ->
                isPreinstalled(app) ||
                    isTrustedInstaller(packageManager.installerOf(app.packageName))
            }
            .map { it.packageName }
            .distinct()
    }

    private fun isPreinstalled(app: ApplicationInfo): Boolean =
        (app.flags and (ApplicationInfo.FLAG_SYSTEM or ApplicationInfo.FLAG_UPDATED_SYSTEM_APP)) != 0
}

/** Installer package of [packageName], or null when unknown or not visible. */
internal fun PackageManager.installerOf(packageName: String): String? = try {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
        getInstallSourceInfo(packageName).installingPackageName
    } else {
        @Suppress("DEPRECATION")
        getInstallerPackageName(packageName)
    }
} catch (_: Exception) {
    null
}
