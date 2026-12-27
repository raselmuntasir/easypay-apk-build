package com.zinipay.payflow_agent

import android.app.Notification
import android.content.Context
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class MfsNotificationListener : NotificationListenerService() {

    companion object {
        private const val TAG = "MfsNotificationListener"
        var notificationCallback: ((data: Map<String, Any?>) -> Unit)? = null

        // RT-05: Strict exact official MFS package map (NO substring package matching!)
        val MFS_PACKAGE_PROVIDERS = mapOf(
            "com.bKash.customerapp" to "bKash",
            "com.bKash.merchantapp" to "bKash",
            "com.konasl.nagad" to "Nagad",
            "com.konasl.nagad.customer" to "Nagad",
            "com.konasl.nagad.merchant" to "Nagad",
            "com.konasl.nagad.uddokta" to "Nagad",
            "com.dbbl.nexus.pay" to "Rocket",
            "com.dbbl.rocket" to "Rocket",
            "com.dbbl.mbs.apps.main" to "Rocket",
            "com.upay.customer" to "Upay",
            "com.ucb.upay" to "Upay",
            "bd.com.upay.agent" to "Upay"
        )

        private val ALLOWED_BACKEND_HOSTS = setOf("easypay-bd.vercel.app")
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return

        val packageName = sbn.packageName ?: ""
        // RT-05: Strict exact package match only — blocks spoofed third-party apps containing "bkash"/"nagad" in package name
        val provider = MFS_PACKAGE_PROVIDERS[packageName] ?: return

        val extras = sbn.notification?.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString() ?: ""
        val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString() ?: ""
        val bigText = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString() ?: ""
        val subText = extras.getCharSequence(Notification.EXTRA_SUB_TEXT)?.toString() ?: ""

        val fullBody = when {
            bigText.isNotBlank() -> bigText
            text.isNotBlank() -> text
            else -> subText
        }

        if (fullBody.isBlank() && title.isBlank()) return
        // AUD-021: Block OTP, login alert, promo, and outgoing debit notifications before forwarding off-device
        if (!SmsListenerReceiver.isIncomingCreditMessage("$title $fullBody")) return

        // RT-16: Never log raw MFS notification bodies/OTPs to logcat
        Log.d(TAG, "MFS Credit Notification intercepted from verified package $packageName ($provider)")

        val notificationData = mapOf(
            "package_name" to packageName,
            "provider" to provider,
            "title" to title,
            "body" to fullBody,
            "timestamp" to System.currentTimeMillis(),
            "source" to "APP_NOTIFICATION"
        )

        val callback = notificationCallback
        if (callback != null) {
            callback(notificationData)
        } else {
            forwardNotificationToBackend(this, provider, title, fullBody)
        }
    }

    private fun forwardNotificationToBackend(context: Context, provider: String, title: String, body: String) {
        val token = SecureTokenBridge.getDeviceToken(context)
        if (token.isNullOrBlank()) return

        // RT-13 & RT-06: Replace dangling legacy domain and enforce HTTPS allowlisted host
        val baseUrl = SecureTokenBridge.getBackendUrl(context)
        val parsed = try { URL(baseUrl) } catch (_: Exception) { return }
        if (parsed.protocol != "https" || !ALLOWED_BACKEND_HOSTS.contains(parsed.host.lowercase())) {
            Log.w(TAG, "Blocked notification forwarding to untrusted host")
            return
        }

        val endpoint = baseUrl.trimEnd('/') + "/api/v1/device/sms/ingest"

        CoroutineScope(Dispatchers.IO).launch {
            try {
                val url = URL(endpoint)
                val conn = url.openConnection() as HttpURLConnection
                conn.requestMethod = "POST"
                conn.setRequestProperty("Content-Type", "application/json; utf-8")
                conn.setRequestProperty("Authorization", "Bearer $token")
                conn.setRequestProperty("X-App-Version", "1.4.5")
                conn.connectTimeout = 12000
                conn.readTimeout = 12000
                conn.doOutput = true

                val payload = JSONObject().apply {
                    put("sms", "$title: $body")
                    put("sender", provider)
                    put("source", "APP_NOTIFICATION")
                    put("app_version", "1.4.5")
                    put("received_at", SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", Locale.US).format(Date()))
                }

                conn.outputStream.use { os ->
                    val bytes = payload.toString().toByteArray(Charsets.UTF_8)
                    os.write(bytes, 0, bytes.size)
                }

                val code = conn.responseCode
                Log.i(TAG, "Notification forward response code: $code")
                conn.disconnect()
            } catch (e: Exception) {
                Log.e(TAG, "Error forwarding notification")
            }
        }
    }
}
