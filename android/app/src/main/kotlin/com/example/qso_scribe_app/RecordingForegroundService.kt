package com.example.qso_scribe_app

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.content.res.Configuration
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import java.util.UUID

/** Activity permission gate. The service and notification never start a new capture. */
internal class RecordingForegroundBridge(
    private val activity: MainActivity,
    private val channel: MethodChannel,
) {
    private var permissionRequest: CaptureRequest? = null

    init {
        channel.setMethodCallHandler { call, reply ->
            when (call.method) {
                "start" -> {
                    if (!activity.recordingUiVisible || permissionRequest != null) {
                        reply.error("recording_visible_required", null, null)
                    } else {
                        val request = CaptureRequest(
                            radio = call.argument<Boolean>("radio") == true,
                            chinese = call.argument<Boolean>("chinese") == true,
                            sampleRate = call.argument<Int>("sampleRate") ?: 16000,
                            channels = call.argument<Int>("channels") ?: 1,
                            channel = channel,
                            reply = reply,
                        )
                        val preferences = activity.getPreferences(Context.MODE_PRIVATE)
                        val permissions = buildList {
                            if (!request.radio && !granted(Manifest.permission.RECORD_AUDIO)) {
                                add(Manifest.permission.RECORD_AUDIO)
                            }
                            if (Build.VERSION.SDK_INT >= 33 &&
                                !granted(Manifest.permission.POST_NOTIFICATIONS) &&
                                !preferences.getBoolean("recording_notification_requested", false)
                            ) {
                                add(Manifest.permission.POST_NOTIFICATIONS)
                            }
                        }
                        if (permissions.isEmpty()) {
                            start(request)
                        } else {
                            permissionRequest = request
                            if (Build.VERSION.SDK_INT >= 33 &&
                                Manifest.permission.POST_NOTIFICATIONS in permissions
                            ) {
                                preferences.edit().putBoolean("recording_notification_requested", true).apply()
                            }
                            activity.requestPermissions(permissions.toTypedArray(), REQUEST_PERMISSIONS)
                        }
                    }
                }
                "status" -> {
                    RecordingForegroundService.currentFor(channel)?.showStatus(call.arguments as? String)
                    reply.success(null)
                }
                "stop" -> {
                    RecordingForegroundService.currentFor(channel)?.finish()
                    reply.success(null)
                }
                else -> reply.notImplemented()
            }
        }
    }

    fun onPermissionResult(requestCode: Int) {
        if (requestCode != REQUEST_PERMISSIONS) return
        val request = permissionRequest ?: return
        permissionRequest = null
        activity.window.decorView.post { start(request) }
    }

    private fun granted(permission: String): Boolean =
        ContextCompat.checkSelfPermission(activity, permission) == PackageManager.PERMISSION_GRANTED

    private fun start(request: CaptureRequest) {
        if (!activity.recordingUiVisible || activity.isFinishing || activity.isDestroyed) {
            request.reply.error("recording_visible_required", null, null)
            return
        }
        if (!request.radio && !granted(Manifest.permission.RECORD_AUDIO)) {
            request.reply.error("microphone_permission_denied", null, null)
            return
        }
        if (request.radio && Build.VERSION.SDK_INT >= 31 && !granted(Manifest.permission.BLUETOOTH_CONNECT)) {
            request.reply.error("vrn76_not_connected", null, null)
            return
        }
        RecordingForegroundService.start(activity, request)
    }

    fun close() {
        permissionRequest?.reply?.error("recording_visible_required", null, null)
        permissionRequest = null
        RecordingForegroundService.detach(channel)
        channel.setMethodCallHandler(null)
    }

    private companion object {
        const val REQUEST_PERMISSIONS = 2043
    }
}

internal data class CaptureRequest(
    val radio: Boolean,
    val chinese: Boolean,
    val sampleRate: Int,
    val channels: Int,
    val channel: MethodChannel,
    val reply: MethodChannel.Result,
)

class RecordingForegroundService : Service() {
    private var session: CaptureRequest? = null
    private var microphone: RecordingMicrophone? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var stopping = false
    private var faultSent = false
    private var status: String? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            if (!stopping && session != null && intent.dataString == actionIdentity) {
                stopping = true
                microphone?.stop()
                session?.channel?.invokeMethod("stopRequested", null)
                showStatus("saving")
            }
            // An old notification cannot stop a later recording.
            if (session == null) stopSelf(startId)
            return START_NOT_STICKY
        }

        if (session != null) return START_NOT_STICKY
        val request = pending
        pending = null
        if (request == null) {
            stopSelf(startId)
            return START_NOT_STICKY
        }
        session = request
        current = this
        actionIdentity = "qso-recording:${UUID.randomUUID()}"
        var foregroundReady = false
        try {
            val serviceType = if (request.radio) {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE
            } else {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
            }
            createChannel()
            ServiceCompat.startForeground(this, NOTIFICATION_ID, notification("starting"), serviceType)
            foregroundReady = true
            wakeLock = getSystemService(PowerManager::class.java)
                .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "$packageName:recording").apply {
                    setReferenceCounted(false)
                    acquire()
                }
            val startedAt = if (request.radio) {
                System.currentTimeMillis()
            } else {
                val input = RecordingMicrophone(
                    this, request.sampleRate, request.channels,
                    onPcm = { if (!stopping) request.channel.invokeMethod("pcm", it) },
                    onFailure = ::fail,
                )
                microphone = input
                input.start()
            }
            val notifications = NotificationManagerCompat.from(this).areNotificationsEnabled() &&
                (Build.VERSION.SDK_INT < 26 ||
                    getSystemService(NotificationManager::class.java)
                        .getNotificationChannel(CHANNEL_ID)?.importance != NotificationManager.IMPORTANCE_NONE)
            request.reply.success(mapOf("startedAt" to startedAt, "notificationVisible" to notifications))
        } catch (_: Exception) {
            finish()
            request.reply.error(
                if (foregroundReady) "recording_input_unavailable" else "recording_foreground_unavailable",
                null, null,
            )
        }
        return START_NOT_STICKY
    }

    private var actionIdentity = ""

    fun showStatus(value: String?) {
        if (session == null || status == value) return
        if (stopping && value != "saving") return
        status = value
        runCatching {
            getSystemService(NotificationManager::class.java).notify(NOTIFICATION_ID, notification(value))
        }
    }

    private fun localizedContext(): Context = createConfigurationContext(Configuration(resources.configuration).apply {
        setLocale(if (session?.chinese == true) Locale.SIMPLIFIED_CHINESE else Locale.ENGLISH)
    })

    private fun createChannel() {
        if (Build.VERSION.SDK_INT >= 26) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    localizedContext().getString(R.string.recording_notification_channel),
                    NotificationManager.IMPORTANCE_LOW,
                ),
            )
        }
    }

    private fun notification(value: String?): android.app.Notification {
        val context = localizedContext()
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val open = PendingIntent.getActivity(this, 0,
            Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            }, flags)
        val stop = PendingIntent.getService(this, 0,
            Intent(this, RecordingForegroundService::class.java).apply {
                action = ACTION_STOP
                data = android.net.Uri.parse(actionIdentity)
            }, flags)
        val label = when (value) {
            "recording" -> R.string.recording_notification_active
            "waiting" -> R.string.recording_notification_waiting
            "saving" -> R.string.recording_notification_saving
            else -> R.string.recording_notification_starting
        }
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_btn_speak_now)
            .setContentTitle(context.getString(R.string.recording_notification_channel))
            .setContentText(context.getString(label))
            .setContentIntent(open)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .apply {
                if (value == "recording" || value == "waiting") {
                    addAction(android.R.drawable.ic_menu_save,
                        context.getString(R.string.recording_notification_stop), stop)
                }
            }
            .build()
    }

    private fun fail(reason: String) {
        if (faultSent || stopping) return
        faultSent = true
        stopping = true
        microphone?.stop()
        session?.channel?.invokeMethod("fault", reason)
        showStatus("saving")
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        fail("recording_input_unavailable")
        // Flutter's journal can recover the WAV even if the engine is torn down first.
        finish()
        super.onTaskRemoved(rootIntent)
    }

    fun finish() {
        stopping = true
        releaseResources()
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun releaseResources() {
        microphone?.stop()
        microphone = null
        wakeLock?.let { if (it.isHeld) it.release() }
        wakeLock = null
        if (current === this) current = null
    }

    override fun onDestroy() {
        if (!stopping) fail("recording_foreground_unavailable")
        releaseResources()
        super.onDestroy()
    }

    companion object {
        private const val ACTION_STOP = "com.example.qso_scribe_app.STOP_RECORDING"
        private const val CHANNEL_ID = "qso_recording"
        private const val NOTIFICATION_ID = 2043
        private var pending: CaptureRequest? = null
        private var current: RecordingForegroundService? = null

        internal fun start(context: Context, request: CaptureRequest) {
            if (pending != null || current != null) {
                request.reply.error("recording_already_started", null, null)
                return
            }
            pending = request
            try {
                ContextCompat.startForegroundService(context, Intent(context, RecordingForegroundService::class.java))
            } catch (_: Exception) {
                pending = null
                request.reply.error("recording_foreground_unavailable", null, null)
            }
        }

        internal fun currentFor(channel: MethodChannel) =
            current?.takeIf { it.session?.channel === channel }

        internal fun detach(channel: MethodChannel) {
            if (pending?.channel === channel) {
                val request = pending
                pending = null
                request?.reply?.error("recording_visible_required", null, null)
            }
            currentFor(channel)?.finish()
        }
    }
}
