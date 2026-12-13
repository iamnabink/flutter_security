# Applied to apps that depend on flutter_mastg_security.
# Keep only what the plugin needs: R8 must not rename the plugin class
# (Flutter registers it by name) or the JNI methods (C symbols are bound
# by their Java names).
-keep class com.iamnabink.mastg_security.** { *; }
-keepclasseswithmembernames class com.iamnabink.mastg_security.** {
    native <methods>;
}
