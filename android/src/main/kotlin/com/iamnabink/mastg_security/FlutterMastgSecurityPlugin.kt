package com.iamnabink.mastg_security

import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.view.View
import android.view.WindowManager
import android.util.Log
import androidx.annotation.RequiresApi
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import com.iamnabink.mastg_security.security.*
import com.google.android.play.core.integrity.IntegrityManagerFactory
import com.google.android.play.core.integrity.IntegrityServiceException
import com.google.android.play.core.integrity.IntegrityTokenRequest
import java.security.MessageDigest
import android.os.Build
import java.util.function.Consumer

/**
 * FlutterMastgSecurityPlugin - Production-Grade Security Plugin for Flutter
 *
 * Facade class that orchestrates security checks by delegating to specialized detectors.
 * 
 * Architecture:
 * - FlutterMastgSecurityPlugin (Controller/Facade)
 *   -> EmulatorDetector (Domain Logic)
 *   -> RootDetector (Domain Logic)
 *   -> ProxyDetector (Domain Logic)
 *   -> VpnDetector (Domain Logic)
 *   -> DebuggerDetector (Domain Logic)
 *   -> Native C Layer (Low-level Checks)
 */
class FlutterMastgSecurityPlugin : FlutterPlugin, MethodCallHandler, ActivityAware {

    private lateinit var channel: MethodChannel
    private lateinit var screenCaptureChannel: EventChannel
    private var screenCaptureSink: EventChannel.EventSink? = null
    private var screenRecordingCallback: Consumer<Int>? = null
    private var screenRecordingWindowManager: WindowManager? = null
    private lateinit var context: Context
    private var activity: Activity? = null
    private val scope = CoroutineScope(Dispatchers.Main + SupervisorJob())
    private var nativeLibLoaded = false
    private var overlayProtectionEnabled = false

    // Detectors
    private lateinit var emulatorDetector: EmulatorDetector
    private lateinit var rootDetector: RootDetector
    private lateinit var proxyDetector: ProxyDetector
    private lateinit var vpnDetector: VpnDetector
    private lateinit var debuggerDetector: DebuggerDetector
    private lateinit var developerOptionsDetector: DeveloperOptionsDetector
    private lateinit var accessibilityServiceDetector: AccessibilityServiceDetector

    companion object {
        private const val TAG = "FlutterMastgSecurity"
        private const val CHANNEL_NAME = "com.iamnabink.mastg_security/security"
        private const val SCREEN_CAPTURE_CHANNEL_NAME = "com.iamnabink.mastg_security/screen_capture"
        var cloudProjectNumber: Long = 0L

        // Trusted install sources
        private val TRUSTED_INSTALLERS = setOf(
            "com.android.vending", "com.amazon.venezia", "com.huawei.appmarket",
            "com.sec.android.app.samsungapps", "com.oppo.market", "com.xiaomi.mipicks"
        )
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, CHANNEL_NAME)
        channel.setMethodCallHandler(this)
        screenCaptureChannel = EventChannel(binding.binaryMessenger, SCREEN_CAPTURE_CHANNEL_NAME)
        screenCaptureChannel.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                screenCaptureSink = events
                startScreenRecordingDetection()
            }

            override fun onCancel(arguments: Any?) {
                stopScreenRecordingDetection()
                screenCaptureSink = null
            }
        })
        context = binding.applicationContext
        loadNativeLibrary()
        initializeDetectors()
    }

    private fun loadNativeLibrary() {
        try {
            System.loadLibrary("flutter_mastg_security_native")
            nativeLibLoaded = true
        } catch (e: UnsatisfiedLinkError) {
            Log.e(TAG, "Failed to load native library", e)
            nativeLibLoaded = false
        }
    }

    private fun initializeDetectors() {
        // Initialize detectors with Dependency Injection for native checks
        emulatorDetector = EmulatorDetector(context) { nativeCheck { nativeIsEmulator() } }
        rootDetector = RootDetector(context) { nativeCheck { nativeIsRooted() } }
        proxyDetector = ProxyDetector(context) { nativeCheck { nativeIsProxyEnabled() } }
        vpnDetector = VpnDetector(context) { nativeCheck { nativeIsVpnActive() } }
        developerOptionsDetector = DeveloperOptionsDetector(context)
        accessibilityServiceDetector = AccessibilityServiceDetector(context) {
            it in TRUSTED_INSTALLERS
        }
        debuggerDetector = DebuggerDetector(
            context,
            nativeCheck = { nativeCheck { nativeIsDebuggerAttached() } },
            nativeHookCheck = { nativeCheck { nativeIsHooked() } }
        )
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        screenCaptureChannel.setStreamHandler(null)
        stopScreenRecordingDetection()
        screenCaptureSink = null
        scope.cancel()
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "configure" -> {
                cloudProjectNumber = (call.argument<Number>("cloudProjectNumber"))?.toLong() ?: 0L
                result.success(true)
            }
            "requestAttestation" -> {
                val nonce = call.argument<String>("nonce")
                if (nonce != null) {
                    requestAttestation(nonce, result)
                } else {
                    result.error("INVALID_ARGUMENT", "Nonce is required", null)
                }
            }
            "getDeviceSecurityInfo", "runFullSecurityCheck" -> {
                scope.launch {
                    runFullSecurityCheck(result)
                }
            }
            "isRooted" -> result.success(rootDetector.isRooted())
            "isEmulator" -> result.success(emulatorDetector.isEmulator())
            "isDebuggerAttached" -> result.success(debuggerDetector.isDebuggerAttached())
            "isHookingDetected" -> result.success(debuggerDetector.isHookingDetected())
            "isDeveloperOptionsEnabled" ->
                result.success(developerOptionsDetector.isDeveloperOptionsEnabled())
            "isAdbEnabled" -> result.success(developerOptionsDetector.isAdbEnabled())
            "getAndroidId" -> {
                 val androidId = android.provider.Settings.Secure.getString(
                     context.contentResolver, 
                     android.provider.Settings.Secure.ANDROID_ID
                 )
                 result.success(androidId)
            }
            "verifySignature" -> {
                @Suppress("UNCHECKED_CAST")
                val expected = call.argument<List<String>>("expectedSignatures") ?: emptyList()
                result.success(verifySignature(expected))
            }
            "getPlatformVersion" -> result.success("Android ${Build.VERSION.RELEASE}")
            "isFromTrustedSource" -> result.success(getInstallSource() in TRUSTED_INSTALLERS)
            "getSignature" -> result.success(getSignatureSha256())
            "isProxyEnabled" -> result.success(proxyDetector.isProxyEnabled())
            "isVpnActive" -> result.success(vpnDetector.isVpnActive())
            "enableScreenProtection" -> result.success(setScreenProtection(true))
            "disableScreenProtection" -> result.success(setScreenProtection(false))
            "enableOverlayProtection" -> result.success(setOverlayProtection(true))
            "disableOverlayProtection" -> result.success(setOverlayProtection(false))
            "getUntrustedAccessibilityServices" ->
                result.success(accessibilityServiceDetector.untrustedServicePackages())
            else -> result.notImplemented()
        }
    }

    private fun setScreenProtection(enabled: Boolean): Boolean {
        val currentActivity = activity ?: return false
        return try {
            if (enabled) {
                currentActivity.window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
            } else {
                currentActivity.window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
            }
            true
        } catch (e: Exception) {
            Log.e(TAG, "Failed to toggle screen protection", e)
            false
        }
    }

    private fun setOverlayProtection(enabled: Boolean): Boolean {
        overlayProtectionEnabled = enabled
        val currentActivity = activity ?: return false
        return applyOverlayProtection(currentActivity, enabled)
    }

    // Flutter draws the whole UI in one view under the decor view, so
    // protecting the decor view covers every screen (MASVS-PLATFORM-3).
    private fun applyOverlayProtection(activity: Activity, enabled: Boolean): Boolean {
        return try {
            val window = activity.window
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                window.setHideOverlayWindows(enabled)
            }
            val root = window.decorView
            root.filterTouchesWhenObscured = enabled
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                // Descendants inherit this, and events from Flutter's virtual
                // accessibility nodes take it from their host view.
                root.setAccessibilityDataSensitive(
                    if (enabled) View.ACCESSIBILITY_DATA_SENSITIVE_YES
                    else View.ACCESSIBILITY_DATA_SENSITIVE_AUTO
                )
            }
            true
        } catch (e: Exception) {
            Log.e(TAG, "Failed to toggle overlay protection", e)
            false
        }
    }

    private fun startScreenRecordingDetection() {
        val sink = screenCaptureSink ?: return
        // Android 14 and lower have no public API to detect recording or
        // screen sharing; FLAG_SECURE still blanks those captures.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.VANILLA_ICE_CREAM) {
            sink.success(false)
            return
        }
        val currentActivity = activity ?: return
        addScreenRecordingCallback(currentActivity, sink)
    }

    @RequiresApi(Build.VERSION_CODES.VANILLA_ICE_CREAM)
    private fun addScreenRecordingCallback(activity: Activity, sink: EventChannel.EventSink) {
        if (screenRecordingCallback != null) return
        val windowManager = activity.windowManager
        val callback = Consumer<Int> { state ->
            screenCaptureSink?.success(state == WindowManager.SCREEN_RECORDING_STATE_VISIBLE)
        }
        try {
            val initialState = windowManager.addScreenRecordingCallback(activity.mainExecutor, callback)
            screenRecordingCallback = callback
            screenRecordingWindowManager = windowManager
            sink.success(initialState == WindowManager.SCREEN_RECORDING_STATE_VISIBLE)
        } catch (e: SecurityException) {
            Log.e(TAG, "DETECT_SCREEN_RECORDING permission missing", e)
        }
    }

    private fun stopScreenRecordingDetection() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.VANILLA_ICE_CREAM) {
            val callback = screenRecordingCallback
            if (callback != null) {
                screenRecordingWindowManager?.removeScreenRecordingCallback(callback)
            }
        }
        screenRecordingCallback = null
        screenRecordingWindowManager = null
    }

    // Classic Play Integrity request: it takes the server's nonce as is, so one
    // nonce works for both platforms. The token is encrypted and only the
    // server can decode it, so no verdict is read here.
    private fun requestAttestation(nonce: String, result: Result) {
        val builder = IntegrityTokenRequest.builder().setNonce(nonce)
        if (cloudProjectNumber > 0) builder.setCloudProjectNumber(cloudProjectNumber)

        IntegrityManagerFactory.create(context.applicationContext)
            .requestIntegrityToken(builder.build())
            .addOnSuccessListener { response ->
                result.success(
                    mapOf(
                        "token" to response.token(),
                        "platform" to "android",
                        "timestamp" to System.currentTimeMillis(),
                        "metadata" to mapOf(
                            "packageName" to context.packageName,
                            "requestType" to "classic"
                        )
                    )
                )
            }
            .addOnFailureListener { e ->
                if (e is IntegrityServiceException) {
                    result.error(
                        PlayIntegrityErrors.codeFor(e.errorCode),
                        "Play Integrity error ${e.errorCode}",
                        e.errorCode
                    )
                } else {
                    result.error(
                        PlayIntegrityErrors.ATTESTATION_FAILED,
                        "Play Integrity request failed",
                        null
                    )
                }
            }
    }

    private suspend fun runFullSecurityCheck(result: Result) = withContext(Dispatchers.Default) {
        try {
            val threats = mutableListOf<Map<String, Any>>()
            
            // Collect status from detectors
            val isRooted = rootDetector.isRooted()
            val isEmulator = emulatorDetector.isEmulator()
            val isDebuggerAttached = debuggerDetector.isDebuggerAttached()
            val isHookingDetected = debuggerDetector.isHookingDetected()
            val isDebuggable = isDebuggable()
            val isProxyEnabled = proxyDetector.isProxyEnabled()
            val isVpnActive = vpnDetector.isVpnActive()
            val isDeveloperOptionsEnabled = developerOptionsDetector.isDeveloperOptionsEnabled()
            val isAdbEnabled = developerOptionsDetector.isAdbEnabled()
            val isUntrustedAccessibilityServiceEnabled =
                accessibilityServiceDetector.untrustedServicePackages().isNotEmpty()

            // Run all checks using delegated detectors
            if (isRooted) {
                threats.add(mapOf("code" to "ROOT_DETECTED", "severity" to "high", "blocking" to true,
                    "message" to "Device is rooted"))
            }
            if (isEmulator) {
                threats.add(mapOf("code" to "EMULATOR_DETECTED", "severity" to "medium", "blocking" to false,
                    "message" to "Running on emulator"))
            }
            if (isDebuggerAttached) {
                threats.add(mapOf("code" to "DEBUGGER_DETECTED", "severity" to "critical", "blocking" to true,
                    "message" to "Debugger attached"))
            }
            if (isHookingDetected) {
                threats.add(mapOf("code" to "HOOKING_DETECTED", "severity" to "critical", "blocking" to true,
                    "message" to "Hooking framework detected"))
            }
            if (isDebuggable) {
                threats.add(mapOf("code" to "DEBUG_BUILD", "severity" to "low", "blocking" to false,
                    "message" to "Debug build"))
            }
            if (isProxyEnabled) {
                threats.add(mapOf("code" to "PROXY_DETECTED", "severity" to "high", "blocking" to true,
                    "message" to "HTTP proxy enabled"))
            }
            if (isVpnActive) {
                threats.add(mapOf("code" to "VPN_DETECTED", "severity" to "medium", "blocking" to false,
                    "message" to "VPN connection active"))
            }
            if (isDeveloperOptionsEnabled) {
                threats.add(
                    mapOf(
                        "code" to "DEVELOPER_OPTIONS_ENABLED",
                        "severity" to "medium",
                        "blocking" to false,
                        "message" to "Developer options are enabled"
                    )
                )
            }
            if (isAdbEnabled) {
                threats.add(
                    mapOf(
                        "code" to "ADB_ENABLED",
                        "severity" to "high",
                        "blocking" to false,
                        "message" to "USB debugging (ADB) is enabled"
                    )
                )
            }

            if (isUntrustedAccessibilityServiceEnabled) {
                threats.add(
                    mapOf(
                        "code" to "UNTRUSTED_ACCESSIBILITY_SERVICE",
                        "severity" to "high",
                        "blocking" to false,
                        "message" to "Untrusted accessibility service is enabled"
                    )
                )
            }

            val installer = getInstallSource()
            if (installer !in TRUSTED_INSTALLERS && installer != "unknown") {
                 threats.add(mapOf("code" to "UNTRUSTED_INSTALL_SOURCE", "severity" to "low", "blocking" to false,
                    "message" to "Installed from untrusted source: $installer"))
            }
            
            val packageInfo = context.packageManager.getPackageInfo(context.packageName, 0)
            val versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                packageInfo.longVersionCode
            } else {
                @Suppress("DEPRECATION")
                packageInfo.versionCode.toLong()
            }

            val response = mapOf(
                "platform" to "android",
                "model" to Build.MODEL,
                "manufacturer" to Build.MANUFACTURER,
                "osVersion" to Build.VERSION.RELEASE,
                "sdkVersion" to Build.VERSION.SDK_INT,
                "appVersion" to packageInfo.versionName,
                "appVersionCode" to versionCode,
                "packageName" to context.packageName,
                "isRooted" to isRooted,
                "isEmulator" to isEmulator,
                "isDebuggerAttached" to isDebuggerAttached,
                "isHookingDetected" to isHookingDetected,
                "isDebuggable" to isDebuggable,
                "isProxyEnabled" to isProxyEnabled,
                "isVpnActive" to isVpnActive,
                "isDeveloperOptionsEnabled" to isDeveloperOptionsEnabled,
                "isAdbEnabled" to isAdbEnabled,
                "isUntrustedAccessibilityServiceEnabled" to isUntrustedAccessibilityServiceEnabled,
                "installSource" to installer,
                "isFromTrustedSource" to (installer in TRUSTED_INSTALLERS),
                "signatureSha256" to getSignatureSha256(),
                "securityPatch" to Build.VERSION.SECURITY_PATCH,
                "threats" to threats,
                "isSecure" to threats.none { it["blocking"] == true },
                "timestamp" to System.currentTimeMillis()
            )

            withContext(Dispatchers.Main) {
                result.success(response)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Security check failed", e)
            withContext(Dispatchers.Main) {
                result.error("SECURITY_CHECK_FAILED", e.message, null)
            }
        }
    }

    // ==================== UTILITY FUNCTIONS (Remaining in Plugin) ====================

    private fun isDebuggable(): Boolean {
        return (context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
    }

    private fun verifySignature(expectedSignatures: List<String>): Boolean {
        Log.d(TAG, "verifySignature called with expected: $expectedSignatures")
        if (expectedSignatures.isEmpty()) {
            Log.d(TAG, "verifySignature: Expected signatures list is empty, returning true")
            return true
        }
        val actualSignature = getSignatureSha256()
        Log.d(TAG, "verifySignature: Fetched actual signature: $actualSignature")
        
        if (actualSignature == null) {
            Log.e(TAG, "verifySignature: Failed to retrieve actual signature, returning false")
            return false
        }

        val result = expectedSignatures.any { expected ->
            val normalizedExpected = expected.replace(":", "")
            val isMatch = normalizedExpected.equals(actualSignature, ignoreCase = true)
            Log.d(TAG, "verifySignature: Comparing '$normalizedExpected' vs '$actualSignature' -> Match: $isMatch")
            isMatch
        }
        
        Log.d(TAG, "verifySignature: Final Verification Result: $result")
        return result
    }

    @Suppress("DEPRECATION", "PackageManagerGetSignatures")
    private fun getSignatureSha256(): String? {
        Log.d(TAG, "getSignatureSha256 called")
        return try {
            val packageInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                context.packageManager.getPackageInfo(
                    context.packageName,
                    PackageManager.GET_SIGNING_CERTIFICATES
                )
            } else {
                context.packageManager.getPackageInfo(
                    context.packageName,
                    PackageManager.GET_SIGNATURES
                )
            }

            val signature = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                packageInfo.signingInfo?.apkContentsSigners?.firstOrNull()
            } else {
                packageInfo.signatures?.firstOrNull()
            }

            if (signature == null) {
                 Log.e(TAG, "getSignatureSha256: Signature object is null in PackageInfo")
            }

            signature?.let {
                val md = MessageDigest.getInstance("SHA-256")
                val digest = md.digest(it.toByteArray())
                val hexSignature = digest.joinToString("") { byte -> "%02X".format(byte) }
                Log.d(TAG, "getSignatureSha256: Computed SHA-256: $hexSignature")
                hexSignature
            }
        } catch (e: Exception) {
            Log.e(TAG, "getSignatureSha256: Error computing signature", e)
            null
        }
    }

    private fun getInstallSource(): String =
        context.packageManager.installerOf(context.packageName) ?: "unknown"

    // ==================== NATIVE METHODS (JNI Bridge) ====================

    private external fun nativeIsRooted(): Boolean
    private external fun nativeIsEmulator(): Boolean
    private external fun nativeIsDebuggerAttached(): Boolean
    private external fun nativeIsHooked(): Boolean
    private external fun nativeIsProxyEnabled(): Boolean
    private external fun nativeIsVpnActive(): Boolean

    private inline fun nativeCheck(check: () -> Boolean): Boolean {
        return if (nativeLibLoaded) {
            try {
                check()
            } catch (e: UnsatisfiedLinkError) {
                false
            }
        } else false
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
        reapplyOverlayProtection()
        startScreenRecordingDetection()
    }

    override fun onDetachedFromActivityForConfigChanges() {
        stopScreenRecordingDetection()
        activity = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
        reapplyOverlayProtection()
        startScreenRecordingDetection()
    }

    // A recreated activity has a new window without the protection.
    private fun reapplyOverlayProtection() {
        val currentActivity = activity ?: return
        if (overlayProtectionEnabled) applyOverlayProtection(currentActivity, true)
    }

    override fun onDetachedFromActivity() {
        stopScreenRecordingDetection()
        activity = null
    }
}
