package com.zinipay.payflow_agent

import android.app.ActivityManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.os.BatteryManager
import android.os.Build
import android.os.IBinder
import android.telephony.SubscriptionManager
import android.util.Log
import androidx.core.app.NotificationCompat
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL

class ForegroundSyncService : Service() {

    companion object {
        private const val TAG = "EasyPayForegroundSvc"
        const val CHANNEL_ID = "zinipay_agent_channel"
        const val NOTIFICATION_ID = 9021
        const val ACTION_START = "ACTION_START"
        const val ACTION_STOP = "ACTION_STOP"
        private const val HEARTBEAT_INTERVAL_MS = 60_000L
        private const val APP_VERSION = "1.4.5"
        private val ALLOWED_BACKEND_HOSTS = setOf("easypay-bd.vercel.app")
    }

    private val serviceScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private var heartbeatJob: Job? = null

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            heartbeatJob?.cancel()
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
            return START_NOT_STICKY
        }

        val notification = buildNotification(
            "EasyPay Agent Active",
            "Monitoring incoming MFS payments in real-time"
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
        startBackgroundHeartbeatLoop()

        return START_STICKY
    }

    private fun startBackgroundHeartbeatLoop() {
        if (heartbeatJob?.isActive == true) return
        heartbeatJob = serviceScope.launch {
            while (isActive) {
                try {
                    sendNativeHeartbeat()
                } catch (e: Exception) {
                    Log.w(TAG, "Background heartbeat notice: ${e.message}")
                }
                delay(HEARTBEAT_INTERVAL_MS)
            }
        }
    }

    private fun sendNativeHeartbeat() {
        val token = SecureTokenBridge.getDeviceToken(applicationContext)
        if (token.isNullOrBlank()) return

        val baseUrl = SecureTokenBridge.getBackendUrl(applicationContext)
        val parsed = try { URL(baseUrl) } catch (_: Exception) { return }
        if (parsed.protocol != "https" || !ALLOWED_BACKEND_HOSTS.contains(parsed.host.lowercase())) {
            return
        }

        val endpoint = baseUrl.trimEnd('/') + "/api/v1/device/heartbeat"
        val payload = buildTelemetryPayload(token)

        val conn = (URL(endpoint).openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            setRequestProperty("Content-Type", "application/json; utf-8")
            setRequestProperty("Authorization", "Bearer $token")
            setRequestProperty("X-App-Version", APP_VERSION)
            connectTimeout = 10_000
            readTimeout = 10_000
            doOutput = true
        }

        try {
            conn.outputStream.use { os ->
                os.write(payload.toString().toByteArray(Charsets.UTF_8))
            }
            val code = conn.responseCode
            Log.d(TAG, "Background heartbeat HTTP $code")
        } finally {
            conn.disconnect()
        }
    }

    private fun buildTelemetryPayload(token: String): JSONObject {
        val json = JSONObject()
        json.put("device_token", token)
        json.put("app_version", APP_VERSION)

        try {
            val bIntent = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
            if (bIntent != null) {
                val level = bIntent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
                val scale = bIntent.getIntExtra(BatteryManager.EXTRA_SCALE, -1)
                val batteryPct = if (level >= 0 && scale > 0) (level * 100) / scale else 0
                val status = bIntent.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
                val isCharging = status == BatteryManager.BATTERY_STATUS_CHARGING || status == BatteryManager.BATTERY_STATUS_FULL
                val chargePlug = bIntent.getIntExtra(BatteryManager.EXTRA_PLUGGED, -1)
                val chargerType = when (chargePlug) {
                    BatteryManager.BATTERY_PLUGGED_AC -> "AC"
                    BatteryManager.BATTERY_PLUGGED_USB -> "USB"
                    BatteryManager.BATTERY_PLUGGED_WIRELESS -> "WIRELESS"
                    else -> "BATTERY"
                }
                val tempCelsius = bIntent.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 0) / 10.0

                json.put("battery_level", batteryPct)
                json.put("is_charging", isCharging)
                json.put("charger_type", chargerType)
                json.put("battery_temp", tempCelsius)
            }
        } catch (_: Exception) {}

        try {
            val actManager = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
            val memInfo = ActivityManager.MemoryInfo()
            actManager.getMemoryInfo(memInfo)
            json.put("free_ram_mb", (memInfo.availMem / (1024 * 1024)).toInt())
        } catch (_: Exception) {}

        try {
            val manufacturer = Build.MANUFACTURER?.replaceFirstChar { if (it.isLowerCase()) it.titlecase() else it.toString() } ?: "Android"
            val model = Build.MODEL ?: "Device"
            val fullDeviceName = if (model.startsWith(manufacturer, ignoreCase = true)) model else "$manufacturer $model"
            json.put("device_name", fullDeviceName)
            json.put("device_model", model)
            json.put("android_version", "Android ${Build.VERSION.RELEASE} (API ${Build.VERSION.SDK_INT})")
        } catch (_: Exception) {}

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP_MR1) {
                val subManager = getSystemService(Context.TELEPHONY_SUBSCRIPTION_SERVICE) as? SubscriptionManager
                val activeList = subManager?.activeSubscriptionInfoList
                if (!activeList.isNullOrEmpty()) {
                    val simArr = JSONArray()
                    for (sub in activeList) {
                        val s = JSONObject()
                        s.put("slot_index", sub.simSlotIndex)
                        s.put("carrier", sub.displayName?.toString() ?: sub.carrierName?.toString() ?: "SIM")
                        s.put("sim_id", sub.subscriptionId)
                        simArr.put(s)
                    }
                    json.put("sim_slots", simArr)
                }
            }
        } catch (_: Exception) {}

        return json
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val name = "EasyPay Payment Service"
            val descriptionText = "Keeps EasyPay payment verification active 24/7"
            val importance = NotificationManager.IMPORTANCE_LOW
            val channel = NotificationChannel(CHANNEL_ID, name, importance).apply {
                description = descriptionText
            }
            val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            notificationManager.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(title: String, content: String): Notification {
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(title)
            .setContentText(content)
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setOngoing(true)
            .build()
    }

    override fun onDestroy() {
        heartbeatJob?.cancel()
        serviceScope.cancel()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
