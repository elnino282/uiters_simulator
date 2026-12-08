package com.uiters.signin

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import android.util.Log
import java.security.GeneralSecurityException
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/** The session token in the app's private preferences, encrypted with AES-GCM under a key that never leaves Keystore. */
internal class SessionVault(context: Context) {
    private val preferences = context.getSharedPreferences("uiters_session", Context.MODE_PRIVATE)

    fun save(token: String) {
        preferences.edit().remove(ENTRY).apply()
        if (token.isEmpty()) return
        try {
            val cipher = Cipher.getInstance(CIPHER).apply { init(Cipher.ENCRYPT_MODE, key()) }
            val sealed = cipher.iv + cipher.doFinal(token.toByteArray())
            preferences.edit().putString(ENTRY, Base64.encodeToString(sealed, Base64.NO_WRAP)).apply()
        } catch (error: GeneralSecurityException) {
            Log.w(TAG, "The session was not saved: ${error.javaClass.simpleName}")
        }
    }

    /** Empty when there is none, or when it cannot be read any more (the key was lost): the player logs in again. */
    fun load(): String {
        val stored = preferences.getString(ENTRY, null) ?: return ""
        return try {
            val sealed = Base64.decode(stored, Base64.NO_WRAP)
            val cipher = Cipher.getInstance(CIPHER)
            cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(TAG_BITS, sealed, 0, IV_BYTES))
            String(cipher.doFinal(sealed, IV_BYTES, sealed.size - IV_BYTES))
        } catch (error: Exception) {
            Log.w(TAG, "The saved session is unreadable: ${error.javaClass.simpleName}")
            save("")
            ""
        }
    }

    private fun key(): SecretKey {
        val store = KeyStore.getInstance(PROVIDER).apply { load(null) }
        (store.getKey(ALIAS, null) as? SecretKey)?.let { return it }
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, PROVIDER)
        generator.init(
            KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .build(),
        )
        return generator.generateKey()
    }

    private companion object {
        const val TAG = "UitersSignIn"
        const val PROVIDER = "AndroidKeyStore"
        const val ALIAS = "uiters_session"
        const val ENTRY = "token"
        const val CIPHER = "AES/GCM/NoPadding"
        const val IV_BYTES = 12
        const val TAG_BITS = 128
    }
}
