package com.iamnabink.mastg_security.security

import com.google.android.play.core.integrity.model.IntegrityErrorCode
import org.junit.Assert.assertEquals
import org.junit.Test

class PlayIntegrityErrorsTest {

    @Test
    fun badNonceOrProjectNumberIsInvalidArgument() {
        listOf(
            IntegrityErrorCode.NONCE_TOO_SHORT,
            IntegrityErrorCode.NONCE_TOO_LONG,
            IntegrityErrorCode.NONCE_IS_NOT_BASE64,
            IntegrityErrorCode.CLOUD_PROJECT_NUMBER_IS_INVALID,
        ).forEach {
            assertEquals(PlayIntegrityErrors.INVALID_ARGUMENT, PlayIntegrityErrors.codeFor(it))
        }
    }

    @Test
    fun missingOrOutdatedPlayIsServiceUnavailable() {
        listOf(
            IntegrityErrorCode.API_NOT_AVAILABLE,
            IntegrityErrorCode.PLAY_STORE_NOT_FOUND,
            IntegrityErrorCode.PLAY_STORE_ACCOUNT_NOT_FOUND,
            IntegrityErrorCode.PLAY_SERVICES_NOT_FOUND,
            IntegrityErrorCode.PLAY_STORE_VERSION_OUTDATED,
            IntegrityErrorCode.PLAY_SERVICES_VERSION_OUTDATED,
            IntegrityErrorCode.CANNOT_BIND_TO_SERVICE,
        ).forEach {
            assertEquals(PlayIntegrityErrors.SERVICE_UNAVAILABLE, PlayIntegrityErrors.codeFor(it))
        }
    }

    @Test
    fun retryableFailuresAreTransient() {
        listOf(
            IntegrityErrorCode.NETWORK_ERROR,
            IntegrityErrorCode.TOO_MANY_REQUESTS,
            IntegrityErrorCode.GOOGLE_SERVER_UNAVAILABLE,
            IntegrityErrorCode.CLIENT_TRANSIENT_ERROR,
            IntegrityErrorCode.INTERNAL_ERROR,
        ).forEach {
            assertEquals(PlayIntegrityErrors.TRANSIENT_ERROR, PlayIntegrityErrors.codeFor(it))
        }
    }

    @Test
    fun appIdentityProblemsAndUnknownCodesFailAttestation() {
        listOf(
            IntegrityErrorCode.APP_NOT_INSTALLED,
            IntegrityErrorCode.APP_UID_MISMATCH,
            -999,
        ).forEach {
            assertEquals(PlayIntegrityErrors.ATTESTATION_FAILED, PlayIntegrityErrors.codeFor(it))
        }
    }
}
