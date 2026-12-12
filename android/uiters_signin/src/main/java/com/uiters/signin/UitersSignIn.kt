package com.uiters.signin

import android.util.Log
import androidx.core.content.ContextCompat
import androidx.credentials.ClearCredentialStateRequest
import androidx.credentials.CredentialManager
import androidx.credentials.CredentialManagerCallback
import androidx.credentials.CustomCredential
import androidx.credentials.GetCredentialRequest
import androidx.credentials.GetCredentialResponse
import androidx.credentials.exceptions.ClearCredentialException
import androidx.credentials.exceptions.GetCredentialCancellationException
import androidx.credentials.exceptions.GetCredentialException
import androidx.credentials.exceptions.NoCredentialException
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot

/**
 * Google sign-in through Credential Manager, and the game's session token kept under an Android Keystore key (PD-100).
 * The Google ID token only passes through to the game, which sends it to the server; it is never stored or logged.
 * The GDScript side is game/scripts/net/android_sign_in.gd.
 */
class UitersSignIn(godot: Godot) : GodotPlugin(godot) {

    override fun getPluginName() = "UitersSignIn"

    override fun getPluginSignals() = setOf(
        SignalInfo(TOKEN, String::class.java),
        SignalInfo(FAILED, String::class.java),
    )

    /**
     * Opens Google's account sheet. [webClientId] is the server's OAuth Web client: the ID token is issued for it and
     * carries [nonce], the one the server gave this connection (PD-109).
     */
    @UsedByGodot
    fun signIn(webClientId: String, nonce: String) {
        val host = activity ?: return emitSignal(FAILED, UNAVAILABLE)
        runOnUiThread {
            try {
                val request = GetCredentialRequest.Builder()
                    .addCredentialOption(GetSignInWithGoogleOption.Builder(webClientId).setNonce(nonce).build())
                    .build()
                CredentialManager.create(host)
                    .getCredentialAsync(host, request, null, ContextCompat.getMainExecutor(host), SignInCallback())
            } catch (error: RuntimeException) {
                Log.w(TAG, "Sign-in could not start: ${error.javaClass.simpleName}")
                emitSignal(FAILED, UNAVAILABLE)
            }
        }
    }

    /** Logout: the next sign-in asks which Google account to use. */
    @UsedByGodot
    fun signOut() {
        val host = activity ?: return
        runOnUiThread {
            CredentialManager.create(host).clearCredentialStateAsync(
                ClearCredentialStateRequest(), null, ContextCompat.getMainExecutor(host),
                object : CredentialManagerCallback<Void?, ClearCredentialException> {
                    override fun onResult(result: Void?) = Unit
                    override fun onError(e: ClearCredentialException) {
                        Log.w(TAG, "Clearing the credential state failed: ${e.type}")
                    }
                },
            )
        }
    }

    /** Keeps the game's session token; an empty one erases it. */
    @UsedByGodot
    fun saveSession(token: String) {
        context?.let { SessionVault(it).save(token) }
    }

    @UsedByGodot
    fun loadSession(): String = context?.let { SessionVault(it).load() } ?: ""

    private inner class SignInCallback : CredentialManagerCallback<GetCredentialResponse, GetCredentialException> {
        override fun onResult(result: GetCredentialResponse) {
            val credential = result.credential
            if (credential is CustomCredential &&
                credential.type == GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL
            ) {
                try {
                    emitSignal(TOKEN, GoogleIdTokenCredential.createFrom(credential.data).idToken)
                    return
                } catch (error: Exception) {
                    Log.w(TAG, "Unreadable Google credential: ${error.javaClass.simpleName}")
                }
            }
            emitSignal(FAILED, UNAVAILABLE)
        }

        override fun onError(e: GetCredentialException) {
            Log.w(TAG, "Sign-in ended: ${e.type}: ${e.message}")
            // Google reports a wrong package name or signing key (SHA-1) as a cancellation, "Account reauth failed".
            val misconfigured = e.message?.contains("reauth") == true
            emitSignal(
                FAILED,
                when {
                    e is GetCredentialCancellationException && !misconfigured -> "cancelled"
                    e is NoCredentialException -> "no_account"
                    else -> UNAVAILABLE
                },
            )
        }
    }

    private companion object {
        const val TAG = "UitersSignIn"
        const val TOKEN = "token_received"
        const val FAILED = "sign_in_failed"
        const val UNAVAILABLE = "unavailable"
    }
}
