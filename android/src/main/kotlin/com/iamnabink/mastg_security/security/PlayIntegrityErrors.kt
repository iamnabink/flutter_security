package com.iamnabink.mastg_security.security

import com.google.android.play.core.integrity.model.IntegrityErrorCode

/**
 * Maps Play Integrity error codes to the plugin's AttestationException codes,
 * so apps handle Android and iOS failures the same way.
 */
object PlayIntegrityErrors {
    const val INVALID_ARGUMENT = "INVALID_ARGUMENT"
    const val SERVICE_UNAVAILABLE = "SERVICE_UNAVAILABLE"
    const val TRANSIENT_ERROR = "TRANSIENT_ERROR"
    const val ATTESTATION_FAILED = "ATTESTATION_FAILED"

    fun codeFor(playErrorCode: Int): String = when (playErrorCode) {
        IntegrityErrorCode.NONCE_TOO_SHORT,
        IntegrityErrorCode.NONCE_TOO_LONG,
        IntegrityErrorCode.NONCE_IS_NOT_BASE64,
        IntegrityErrorCode.CLOUD_PROJECT_NUMBER_IS_INVALID -> INVALID_ARGUMENT

        IntegrityErrorCode.API_NOT_AVAILABLE,
        IntegrityErrorCode.PLAY_STORE_NOT_FOUND,
        IntegrityErrorCode.PLAY_STORE_ACCOUNT_NOT_FOUND,
        IntegrityErrorCode.PLAY_SERVICES_NOT_FOUND,
        IntegrityErrorCode.PLAY_STORE_VERSION_OUTDATED,
        IntegrityErrorCode.PLAY_SERVICES_VERSION_OUTDATED,
        IntegrityErrorCode.CANNOT_BIND_TO_SERVICE -> SERVICE_UNAVAILABLE

        IntegrityErrorCode.NETWORK_ERROR,
        IntegrityErrorCode.TOO_MANY_REQUESTS,
        IntegrityErrorCode.GOOGLE_SERVER_UNAVAILABLE,
        IntegrityErrorCode.CLIENT_TRANSIENT_ERROR,
        IntegrityErrorCode.INTERNAL_ERROR -> TRANSIENT_ERROR

        else -> ATTESTATION_FAILED
    }
}
