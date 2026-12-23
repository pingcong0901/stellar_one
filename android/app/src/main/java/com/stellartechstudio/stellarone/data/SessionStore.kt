package com.stellartechstudio.stellarone.data

import android.content.SharedPreferences
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import android.util.Log
import androidx.core.content.edit
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/** Where the serialized auth session (access / refresh tokens) is kept. */
interface SessionStore {
    fun read(): String?
    fun write(value: String)
    fun clear()
}

/**
 * Keeps the session encrypted with an AES-256-GCM key that lives in the Android Keystore,
 * so the tokens are never stored in plain text and the key cannot be copied off the device.
 * The ciphertext sits in SharedPreferences (excluded from backup by res/xml/backup_rules.xml and data_extraction_rules.xml).
 *
 * A plain-text session written by an older build is encrypted on first read. If the key is
 * gone (for example after a device restore), the stored value cannot be decrypted: it is
 * dropped and the user signs in again.
 */
class KeystoreSessionStore(private val prefs: SharedPreferences) : SessionStore {

    override fun read(): String? {
        val legacy = prefs.getString(KEY_LEGACY_PLAIN, null)
        if (legacy != null) {
            write(legacy)
            prefs.edit { remove(KEY_LEGACY_PLAIN) }
            return legacy
        }
        val stored = prefs.getString(KEY_ENCRYPTED, null) ?: return null
        return runCatching { decrypt(stored) }
            .onFailure {
                Log.w(TAG, "stored session could not be decrypted; signing out", it)
                clear()
            }
            .getOrNull()
    }

    override fun write(value: String) {
        prefs.edit {
            putString(KEY_ENCRYPTED, encrypt(value))
            remove(KEY_LEGACY_PLAIN)
        }
    }

    override fun clear() {
        prefs.edit {
            remove(KEY_ENCRYPTED)
            remove(KEY_LEGACY_PLAIN)
        }
    }

    private fun encrypt(plain: String): String {
        val cipher = Cipher.getInstance(TRANSFORMATION)
        cipher.init(Cipher.ENCRYPT_MODE, key())
        val sealed = cipher.iv + cipher.doFinal(plain.toByteArray(Charsets.UTF_8))
        return Base64.encodeToString(sealed, Base64.NO_WRAP)
    }

    private fun decrypt(stored: String): String {
        val sealed = Base64.decode(stored, Base64.NO_WRAP)
        require(sealed.size > IV_BYTES) { "ciphertext too short" }
        val cipher = Cipher.getInstance(TRANSFORMATION)
        cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(TAG_BITS, sealed, 0, IV_BYTES))
        return String(cipher.doFinal(sealed, IV_BYTES, sealed.size - IV_BYTES), Charsets.UTF_8)
    }

    private fun key(): SecretKey {
        val keyStore = KeyStore.getInstance(ANDROID_KEYSTORE).apply { load(null) }
        (keyStore.getKey(KEY_ALIAS, null) as? SecretKey)?.let { return it }
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, ANDROID_KEYSTORE)
        generator.init(
            KeyGenParameterSpec.Builder(KEY_ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .build(),
        )
        return generator.generateKey()
    }

    private companion object {
        const val TAG = "SessionStore"
        const val ANDROID_KEYSTORE = "AndroidKeyStore"
        const val KEY_ALIAS = "stellar.auth.session"
        const val TRANSFORMATION = "AES/GCM/NoPadding"
        const val IV_BYTES = 12
        const val TAG_BITS = 128
        /** Plain-text JSON written by builds before this change. */
        const val KEY_LEGACY_PLAIN = "session"
        const val KEY_ENCRYPTED = "session.enc"
    }
}
