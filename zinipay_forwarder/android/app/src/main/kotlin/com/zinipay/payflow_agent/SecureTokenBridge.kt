package com.zinipay.payflow_agent

import android.content.Context
import androidx.security.crypto.EncryptedSharedPreferences
import androidx.security.crypto.MasterKey

/**
 * Android Keystore-backed encrypted vault shared cleanly between Flutter (via MainActivity MethodChannel)
 * and Kotlin background BroadcastReceiver / NotificationListenerService (RT2-08 + v1.4.1 background sync fix).
 */
object SecureTokenBridge {
    private const val PREFS_NAME = "easypay_secure_bg_vault"
    private const val KEY_DEVICE_TOKEN = "device_token"
    private const val KEY_BACKEND_URL = "backend_url"

    private fun getEncryptedPrefs(context: Context) = try {
        val masterKey = MasterKey.Builder(context.applicationContext)
            .setKeyScheme(MasterKey.KeyScheme.AES256_GCM)
            .build()
        EncryptedSharedPreferences.create(
            context.applicationContext,
            PREFS_NAME,
            masterKey,
            EncryptedSharedPreferences.PrefKeyEncryptionScheme.AES256_SIV,
            EncryptedSharedPreferences.PrefValueEncryptionScheme.AES256_GCM
        )
    } catch (_: Exception) {
        null
    }

    fun saveCredentials(context: Context, token: String, backendUrl: String?) {
        val prefs = getEncryptedPrefs(context) ?: return
        prefs.edit().apply {
            putString(KEY_DEVICE_TOKEN, token.trim())
            if (!backendUrl.isNullOrBlank()) {
                putString(KEY_BACKEND_URL, backendUrl.trim())
            }
            apply()
        }
    }

    fun clearCredentials(context: Context) {
        val prefs = getEncryptedPrefs(context)
        if (prefs != null) {
            prefs.edit().clear().apply()
        } else {
            // AUD-021: Fallback wipe if Android Keystore is unavailable so stale encrypted prefs never linger
            try {
                if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.N) {
                    context.applicationContext.deleteSharedPreferences(PREFS_NAME)
                } else {
                    context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit().clear().apply()
                }
            } catch (_: Exception) {}
        }
    }

    fun getDeviceToken(context: Context): String? {
        val encrypted = getEncryptedPrefs(context)?.getString(KEY_DEVICE_TOKEN, null)
        if (!encrypted.isNullOrBlank()) return encrypted.trim()
        return null
    }

    fun getBackendUrl(context: Context): String {
        val encrypted = getEncryptedPrefs(context)?.getString(KEY_BACKEND_URL, null)
        if (!encrypted.isNullOrBlank()) return encrypted.trim()
        val legacyPrefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        return legacyPrefs.getString("flutter.zp_backend_url", "https://easypay-bd.vercel.app")
            ?: "https://easypay-bd.vercel.app"
    }
}
