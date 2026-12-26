package com.example.qso_scribe_app

import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.ActivityInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.provider.OpenableColumns
import android.view.WindowManager
import androidx.core.content.FileProvider
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private var reviewCacheChecked = false
    }

    private var recordingForeground: RecordingForegroundBridge? = null
    internal var recordingUiVisible = false
        private set
    private var localSpeech: LocalSpeech? = null
    private var vrn76: Vrn76Receiver? = null
    private data class BackupTransfer(
        val file: File,
        val exporting: Boolean,
        val limit: Long,
        val result: MethodChannel.Result,
        val describeExport: Boolean = false,
    )

    private val backupRequest = 2042
    private var backupTransfer: BackupTransfer? = null
    private var player: MediaPlayer? = null
    private var pendingPlayResult: MethodChannel.Result? = null
    private val playbackHandler = Handler(Looper.getMainLooper())
    private var scheduledStop: Runnable? = null
    private var abandonPlaybackFocus: (() -> Unit)? = null
    private val playbackAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()
    private data class CockpitDisplay(
        val orientation: Int,
        val behavior: Int,
        val statusBarVisible: Boolean,
        val navigationBarVisible: Boolean,
    )
    private var cockpitDisplay: CockpitDisplay? = null
    private var cloudNetwork: CloudNetwork? = null

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        stopAudio()
        recordingForeground?.close()
        recordingForeground = null
        vrn76?.dispose()
        vrn76 = null
        localSpeech?.close()
        localSpeech = null
        cloudNetwork?.dispose()
        cloudNetwork = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (!reviewCacheChecked) {
            File(cacheDir, "qso-review-clips").deleteRecursively()
            reviewCacheChecked = true
        }
        recordingForeground = RecordingForegroundBridge(this,
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "qso_scribe/recording_foreground"))
        vrn76 = Vrn76Receiver(this, flutterEngine.dartExecutor.binaryMessenger)
        cloudNetwork = CloudNetwork(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        localSpeech = LocalSpeech(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "qso_scribe/display")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "keepAwake" -> {
                        val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                        if (call.arguments == true) window.addFlags(flag) else window.clearFlags(flag)
                        result.success(null)
                    }
                    "cockpit" -> {
                        setCockpitDisplay(call.arguments == true)
                        result.success(null)
                    }
                    "openAppSettings" -> {
                        result.success(runCatching {
                            startActivity(Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.fromParts("package", packageName, null),
                            ))
                            true
                        }.getOrDefault(false))
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "qso_scribe/audio_playback",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "play" -> {
                    val path = call.argument<String>("path")
                    if (path.isNullOrBlank()) {
                        result.error("invalid_audio_path", "Audio path is required", null)
                    } else {
                        playAudio(
                            path,
                            call.argument<Number>("startMs")?.toInt(),
                            call.argument<Number>("endMs")?.toInt(),
                            call.argument<Boolean>("strictRange") == true,
                            result,
                        )
                    }
                }
                "stop" -> {
                    stopAudio()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "qso_scribe/local_backup")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "save", "saveReport", "open", "saveLogExport" -> {
                        val path = call.argument<String>("path")
                        val limit = call.argument<Number>("limit")?.toLong()
                        val file = path?.let { File(it).canonicalFile }
                        if (file == null || limit == null || limit <= 0 ||
                            !file.path.startsWith(cacheDir.canonicalPath + File.separator) ||
                            backupTransfer != null
                        ) {
                            result.error("backup_request", null, null)
                            return@setMethodCallHandler
                        }
                        val exporting = call.method != "open"
                        val intent = Intent(if (exporting) Intent.ACTION_CREATE_DOCUMENT else Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            if (call.method != "saveLogExport") putExtra(Intent.EXTRA_LOCAL_ONLY, true)
                            type = when (call.method) {
                                "saveReport" -> "text/plain"
                                "saveLogExport" -> call.argument<String>("mime") ?: "text/plain"
                                "save" -> "application/octet-stream"
                                else -> "*/*"
                            }
                            if (exporting) putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
                        }
                        backupTransfer = BackupTransfer(
                            file, exporting, limit, result, call.method == "saveLogExport"
                        )
                        try {
                            startActivityForResult(intent, backupRequest)
                        } catch (_: ActivityNotFoundException) {
                            backupTransfer = null
                            result.error("backup_picker", null, null)
                        }
                    }
                    "canOpenLogExport", "openLogExport", "previewLogExport" -> {
                        val uri = (call.arguments as? String)?.let(Uri::parse)
                        val granted = uri?.scheme == "content" &&
                            contentResolver.persistedUriPermissions.any {
                                it.uri == uri && it.isReadPermission
                            }
                        val type = if (granted && uri != null) {
                            runCatching {
                                contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME),
                                    null, null, null)?.use { it.moveToFirst() } == true
                            }.getOrDefault(false)
                        } else false
                        if (call.method == "previewLogExport") {
                            if (!type || uri == null) result.success(null)
                            else previewLogExport(uri, result)
                        } else if (call.method == "canOpenLogExport" || !type || uri == null) {
                            result.success(type)
                        } else {
                            result.success(runCatching {
                                startActivity(Intent(Intent.ACTION_VIEW, uri).apply {
                                    if (contentResolver.getType(uri) == "application/x-adif") {
                                        setDataAndType(uri, "text/plain")
                                    }
                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                })
                                true
                            }.getOrDefault(false))
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "qso_scribe/map_report")
            .setMethodCallHandler { call, result ->
                if (call.method != "share") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val text = call.arguments as? String
                if (text.isNullOrBlank() || text.toByteArray(Charsets.UTF_8).size > 256 * 1024) {
                    result.error("report_size", null, null)
                    return@setMethodCallHandler
                }
                val intent = Intent(Intent.ACTION_SEND).apply {
                    type = "text/plain"
                    putExtra(Intent.EXTRA_TEXT, text)
                }
                try {
                    startActivity(Intent.createChooser(intent, null))
                    result.success(null)
                } catch (_: ActivityNotFoundException) {
                    result.error("report_share", null, null)
                }
            }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "qso_scribe/app_update",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "installApk" -> installApk(call.argument<String>("path"), result)
                else -> result.notImplemented()
            }
        }
    }

    private fun previewLogExport(uri: Uri, result: MethodChannel.Result) {
        Thread {
            val preview = runCatching {
                val limit = 64 * 1024
                contentResolver.openInputStream(uri)?.use { input ->
                    val output = ByteArrayOutputStream()
                    val buffer = ByteArray(8192)
                    while (output.size() < limit) {
                        val count = input.read(buffer, 0, minOf(buffer.size, limit - output.size()))
                        if (count <= 0) break
                        output.write(buffer, 0, count)
                    }
                    mapOf("bytes" to output.toByteArray(), "truncated" to (input.read() != -1))
                }
            }.getOrNull()
            runOnUiThread { result.success(preview) }
        }.start()
    }

    private fun setCockpitDisplay(enabled: Boolean) {
        val controller = WindowCompat.getInsetsController(window, window.decorView)
        val statusBars = WindowInsetsCompat.Type.statusBars()
        val navigationBars = WindowInsetsCompat.Type.navigationBars()
        if (enabled) {
            if (cockpitDisplay != null) return
            val insets = ViewCompat.getRootWindowInsets(window.decorView)
            cockpitDisplay = CockpitDisplay(
                requestedOrientation,
                controller.systemBarsBehavior,
                insets?.isVisible(statusBars) ?: true,
                insets?.isVisible(navigationBars) ?: true,
            )
            requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE
            controller.systemBarsBehavior =
                WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            controller.hide(statusBars or navigationBars)
        } else {
            val previous = cockpitDisplay ?: return
            cockpitDisplay = null
            requestedOrientation = previous.orientation
            controller.systemBarsBehavior = previous.behavior
            if (previous.statusBarVisible) controller.show(statusBars) else controller.hide(statusBars)
            if (previous.navigationBarVisible) controller.show(navigationBars) else controller.hide(navigationBars)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        recordingForeground?.onPermissionResult(requestCode)
        vrn76?.onPermission(requestCode)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (localSpeech?.onActivityResult(requestCode, resultCode, data?.data) == true) return
        if (requestCode != backupRequest) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val transfer = backupTransfer ?: return
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            backupTransfer = null
            transfer.result.success(if (transfer.describeExport) null else false)
            return
        }
        Thread {
            val completed = try {
                val input = if (transfer.exporting) transfer.file.inputStream() else
                    requireNotNull(contentResolver.openInputStream(uri))
                input.use { source ->
                    val output = if (transfer.exporting) requireNotNull(contentResolver.openOutputStream(uri, "w")) else
                        transfer.file.outputStream()
                    output.use { destination ->
                        val buffer = ByteArray(64 * 1024)
                        var total = 0L
                        while (true) {
                            val count = source.read(buffer)
                            if (count < 0) break
                            total += count
                            check(total <= transfer.limit)
                            destination.write(buffer, 0, count)
                        }
                    }
                }
                true
            } catch (_: Exception) {
                false
            }
            val exportedFile = if (completed && transfer.describeExport) {
                val name = runCatching {
                    contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME),
                        null, null, null)?.use { if (it.moveToFirst()) it.getString(0) else null }
                }.getOrNull()
                val retained = runCatching {
                    contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }.isSuccess
                mapOf("name" to name, "uri" to if (retained) uri.toString() else null)
            } else null
            runOnUiThread {
                backupTransfer = null
                if (completed) transfer.result.success(exportedFile ?: true)
                else transfer.result.error("backup_transfer", null, null)
            }
        }.start()
    }

    override fun onDestroy() {
        stopAudio()
        super.onDestroy()
    }

    override fun onStart() {
        super.onStart()
        recordingUiVisible = true
    }

    override fun onStop() {
        recordingUiVisible = false
        stopAudio()
        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        super.onStop()
    }

    private fun playAudio(
        path: String,
        startMs: Int?,
        endMs: Int?,
        strictRange: Boolean,
        result: MethodChannel.Result,
    ) {
        if (!recordingUiVisible) {
            result.success(null)
            return
        }
        if (startMs != null && startMs < 0 ||
            endMs != null && endMs < 0 ||
            startMs != null && endMs != null && endMs <= startMs
        ) {
            result.error("invalid_audio_range", "Invalid audio playback range", null)
            return
        }
        val file = File(path)
        if (!file.exists()) {
            result.error("audio_file_missing", "Audio file does not exist", null)
            return
        }

        stopAudio()
        val mediaPlayer = MediaPlayer()
        player = mediaPlayer
        pendingPlayResult = result
        try {
            mediaPlayer.setAudioAttributes(playbackAttributes)
            mediaPlayer.setDataSource(file.absolutePath)
            mediaPlayer.setOnCompletionListener {
                if (player === mediaPlayer) finishPlayback(null, null)
            }
            mediaPlayer.setOnErrorListener { _, what, extra ->
                if (player === mediaPlayer) {
                    finishPlayback("audio_playback_failed", "MediaPlayer error $what/$extra")
                }
                true
            }
            mediaPlayer.setOnPreparedListener {
                if (player === mediaPlayer) {
                    startPreparedPlayback(mediaPlayer, startMs ?: 0, endMs, strictRange)
                }
            }
            mediaPlayer.prepareAsync()
        } catch (error: Exception) {
            finishPlayback("audio_playback_failed", error.localizedMessage)
        }
    }

    private fun startPreparedPlayback(
        mediaPlayer: MediaPlayer,
        startMs: Int,
        endMs: Int?,
        strictRange: Boolean,
    ) {
        try {
            val durationMs = mediaPlayer.duration
            if ((durationMs > 0 && startMs >= durationMs) ||
                (strictRange && (durationMs <= 0 || endMs == null || endMs > durationMs))
            ) {
                finishPlayback(
                    "invalid_audio_range",
                    "Audio start offset is outside the recording",
                )
                return
            }
            val resolvedEndMs = endMs?.let { requestedEnd ->
                if (durationMs > 0) minOf(requestedEnd, durationMs) else requestedEnd
            }
            if (resolvedEndMs != null && resolvedEndMs <= startMs) {
                finishPlayback(
                    "invalid_audio_range",
                    "Audio end offset must be after the start offset",
                )
                return
            }

            fun startPreparedPlayback() {
                if (player !== mediaPlayer) return
                try {
                    if (!requestPlaybackFocus(mediaPlayer)) {
                        finishPlayback("audio_playback_failed", "Audio focus unavailable")
                        return
                    }
                    mediaPlayer.start()
                    if (resolvedEndMs != null) {
                        val stop = Runnable {
                            if (player === mediaPlayer) finishPlayback(null, null)
                        }
                        scheduledStop = stop
                        playbackHandler.postDelayed(stop, (resolvedEndMs - startMs).toLong())
                    }
                } catch (error: Exception) {
                    finishPlayback("audio_playback_failed", error.localizedMessage)
                }
            }

            if (startMs > 0) {
                mediaPlayer.setOnSeekCompleteListener {
                    startPreparedPlayback()
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    mediaPlayer.seekTo(startMs.toLong(), MediaPlayer.SEEK_CLOSEST)
                } else {
                    mediaPlayer.seekTo(startMs)
                }
            } else {
                startPreparedPlayback()
            }
        } catch (error: Exception) {
            finishPlayback(
                "audio_playback_failed",
                error.localizedMessage ?: "Unable to play audio",
            )
        }
    }

    @Suppress("DEPRECATION")
    private fun requestPlaybackFocus(mediaPlayer: MediaPlayer): Boolean {
        val manager = getSystemService(AudioManager::class.java)
        val listener = AudioManager.OnAudioFocusChangeListener { change ->
            if (change < 0 && player === mediaPlayer) stopAudio()
        }
        val status = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(playbackAttributes)
                .setOnAudioFocusChangeListener(listener, playbackHandler)
                .setWillPauseWhenDucked(true)
                .build()
            manager.requestAudioFocus(request).also {
                if (it == AudioManager.AUDIOFOCUS_REQUEST_GRANTED) {
                    abandonPlaybackFocus = { manager.abandonAudioFocusRequest(request) }
                }
            }
        } else {
            manager.requestAudioFocus(
                listener, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT,
            ).also {
                if (it == AudioManager.AUDIOFOCUS_REQUEST_GRANTED) {
                    abandonPlaybackFocus = { manager.abandonAudioFocus(listener) }
                }
            }
        }
        return status == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
    }

    private fun stopAudio() {
        finishPlayback(null, null)
    }

    private fun finishPlayback(errorCode: String?, errorMessage: String?) {
        cancelScheduledStop()
        val current = player
        player = null
        current?.release()
        abandonPlaybackFocus?.invoke()
        abandonPlaybackFocus = null

        val result = pendingPlayResult
        pendingPlayResult = null
        if (errorCode == null) {
            result?.success(null)
        } else {
            result?.error(errorCode, errorMessage, null)
        }
    }

    private fun cancelScheduledStop() {
        val stop = scheduledStop
        scheduledStop = null
        if (stop != null) {
            playbackHandler.removeCallbacks(stop)
        }
    }

    private fun installApk(path: String?, result: MethodChannel.Result) {
        if (path.isNullOrBlank()) {
            result.error("invalid_apk_path", "APK path is required", null)
            return
        }

        val file = File(path)
        if (!file.exists()) {
            result.error("invalid_apk_path", "APK file does not exist", null)
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            !packageManager.canRequestPackageInstalls()
        ) {
            val intent = Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:$packageName"),
            )
            try {
                startActivity(intent)
                result.error(
                    "install_permission_required",
                    "Install permission is required",
                    null,
                )
            } catch (_: ActivityNotFoundException) {
                result.error("installer_unavailable", "Install settings unavailable", null)
            }
            return
        }

        val apkUri = FileProvider.getUriForFile(
            this,
            "$packageName.fileprovider",
            file,
        )
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(apkUri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        try {
            startActivity(intent)
            result.success(null)
        } catch (_: ActivityNotFoundException) {
            result.error("installer_unavailable", "No installer is available", null)
        }
    }
}
