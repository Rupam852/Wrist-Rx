package com.wristrx.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.telephony.SmsManager
import java.util.concurrent.atomic.AtomicInteger
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.wristrx.app/sms"
    private val NOTIF_CHANNEL = "com.wristrx.app/notifications"
    private val reminderNotifSeq = AtomicInteger(10000)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "sendDirectSms") {
                val phone = call.argument<String>("phone")
                val message = call.argument<String>("message")
                if (!phone.isNullOrEmpty() && !message.isNullOrEmpty()) {
                    try {
                        val smsManager: SmsManager = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            context.getSystemService(SmsManager::class.java)
                        } else {
                            @Suppress("DEPRECATION")
                            SmsManager.getDefault()
                        }
                        val parts = smsManager.divideMessage(message)
                        smsManager.sendMultipartTextMessage(phone, null, parts, null, null)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("SMS_FAILED", e.localizedMessage ?: e.toString(), null)
                    }
                } else {
                    result.error("INVALID_ARGS", "Phone or message missing", null)
                }
            } else {
                result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NOTIF_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "showUpdateNotification" -> {
                    val title = call.argument<String>("title") ?: "Wrist Rx Update Available"
                    val body = call.argument<String>("body") ?: "A new version is ready to download."
                    showHighPriorityNotification(
                        notifId = 2026,
                        channelId = "wrist_rx_updates",
                        channelName = "App Updates",
                        title = title,
                        body = body
                    )
                    result.success(true)
                }
                "showReminderNotification" -> {
                    val title = call.argument<String>("title") ?: "Medicine Reminder"
                    val body = call.argument<String>("body") ?: "Time to take your medicine."
                    val rawId = call.argument<Int>("id")
                    val notifId = if (rawId != null && rawId >= 10000) rawId else reminderNotifSeq.getAndIncrement()
                    showHighPriorityNotification(
                        notifId = notifId,
                        channelId = "wrist_rx_reminders",
                        channelName = "Medicine Reminders",
                        title = title,
                        body = body
                    )
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun showHighPriorityNotification(
        notifId: Int,
        channelId: String,
        channelName: String,
        title: String,
        body: String
    ) {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                channelId,
                channelName,
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = channelName
                enableVibration(true)
            }
            manager.createNotificationChannel(channel)
        }

        val intent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pendingIntent = PendingIntent.getActivity(this, notifId, intent, pendingFlags)

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, channelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        val notification = builder
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentIntent(pendingIntent)
            .setAutoCancel(true)
            .build()

        manager.notify(notifId, notification)
    }
}
