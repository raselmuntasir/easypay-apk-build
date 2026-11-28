package com.zinipay.payflow_agent

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.Telephony
import android.telephony.SubscriptionManager
import android.util.Log
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import java.net.HttpURLConnection
import java.net.URL
import org.json.JSONObject

class SmsListenerReceiver : BroadcastReceiver() {
    companion object {
        private const val TAG = "EasyPaySmsReceiver"
        var smsListenerCallback: ((data: Map<String, Any?>) -> Unit)? = null

        // RT-01 / RT-05: Strict official MFS & Bank sender ID allowlist (normalized uppercase alphanumeric)
        private val OFFICIAL_SENDERS = setOf(
            "BKASH", "16247",
            "NAGAD", "16167",
            "ROCKET", "16216", "DBBL", "DUTCHBANGLA",
            "UPAY", "16268",
            "BRACBANK", "BRAC",
            "IBBL", "ISLAMIBANK",
            "CITYBANK", "CBTXN"
        )

        private val ALLOWED_BACKEND_HOSTS = setOf("easypay-bd.vercel.app")

        fun isOfficialMfsSender(sender: String): Boolean {
            val clean = sender.trim().replace(Regex("[\\s-]"), "")
            if (clean.isEmpty() || Regex("^\\+?\\d{7,}$").matches(clean)) {
                return false
            }
            val normalized = sender.trim().uppercase().replace(Regex("[\\s\\-_]"), "")
            return OFFICIAL_SENDERS.contains(normalized)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Telephony.Sms.Intents.SMS_RECEIVED_ACTION) {
            val messages = Telephony.Sms.Intents.getMessagesFromIntent(intent)
            if (messages.isNullOrEmpty()) return

            val simSlot = extractSimSlot(intent)
            val carrier = extractCarrier(context, simSlot)

            // Concatenate multi-part SMS PDUs per sender so long MFS SMS (>160 chars or Unicode) are never split in half
            val groupedBodies = LinkedHashMap<String, StringBuilder>()
            for (sms in messages) {
                val sender = sms.displayOriginatingAddress ?: ""
                val part = sms.displayMessageBody ?: ""
                groupedBodies.getOrPut(sender) { StringBuilder() }.append(part)
            }

            for ((sender, bodyBuilder) in groupedBodies) {
                val body = bodyBuilder.toString()

                // RT-16: Never log raw SMS/OTP bodies to Android logcat
                Log.d(TAG, "Incoming SMS (Slot $simSlot, Carrier $carrier) from $sender [body redacted]")

                // RT-01: Strictly filter by exact official MFS/Bank sender ID allowlist (never by body keywords)
                if (isOfficialMfsSender(sender)) {
                    val smsData = mapOf(
                        "sender" to sender,
                        "body" to body,
                        "sim_slot" to simSlot,
                        "carrier" to carrier,
                        "received_at" to System.currentTimeMillis()
                    )

                    val callback = smsListenerCallback
                    if (callback != null) {
                        callback(smsData)
                    } else {
                        forwardToBackend(context, sender, body, simSlot, carrier)
                    }
                }
            }
        }
    }

    private fun extractSimSlot(intent: Intent): Int {
        val slotKeys = arrayOf("simSlot", "slot", "phone", "subscription", "simId", "sim_slot", "com.android.phone.extra.slot")
        for (key in slotKeys) {
            if (intent.hasExtra(key)) {
                val value = intent.getIntExtra(key, -1)
                if (value in 0..1) return value
            }
        }
        return 0
    }

    private fun extractCarrier(context: Context, slot: Int): String {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP_MR1) {
                val subManager = context.getSystemService(Context.TELEPHONY_SUBSCRIPTION_SERVICE) as? SubscriptionManager
                val activeList = subManager?.activeSubscriptionInfoList
                if (!activeList.isNullOrEmpty()) {
                    for (sub in activeList) {
                        if (sub.simSlotIndex == slot) {
                            return sub.displayName?.toString() ?: sub.carrierName?.toString() ?: "Unknown"
                        }
                    }
                    return activeList.firstOrNull()?.carrierName?.toString() ?: "Cellular"
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "Carrier extraction notice")
        }
        return "Cellular"
    }

    private fun forwardToBackend(context: Context, sender: String, body: String, simSlot: Int, carrier: String) {
        val token = SecureTokenBridge.getDeviceToken(context)
        if (token.isNullOrBlank()) return

        val baseUrl = SecureTokenBridge.getBackendUrl(context)
        val parsed = try { URL(baseUrl) } catch (_: Exception) { return }
        // RT-06: Enforce HTTPS and trusted official backend host before transmitting SMS data
        if (parsed.protocol != "https" || !ALLOWED_BACKEND_HOSTS.contains(parsed.host.lowercase())) {
            Log.w(TAG, "Blocked SMS forwarding to untrusted backend host")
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
                    put("device_id", token)
                    put("sms", body)
                    put("sender", sender)
                    put("sim_slot", simSlot)
                    put("carrier", carrier)
                    put("source", "SMS")
                    put("app_version", "1.4.5")
                    put("received_at", java.text.SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", java.util.Locale.US).format(java.util.Date()))
                }

                conn.outputStream.use { os ->
                    val input = payload.toString().toByteArray(Charsets.UTF_8)
                    os.write(input, 0, input.size)
                }

                val responseCode = conn.responseCode
                Log.i(TAG, "Ingested SMS to backend. Status: $responseCode")
                conn.disconnect()
            } catch (e: Exception) {
                Log.e(TAG, "Offline/Error during background SMS ingest")
            }
        }
    }
}
