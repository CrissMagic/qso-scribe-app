package com.example.qso_scribe_app

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Process
import android.os.StatFs
import android.system.Os
import androidx.annotation.Keep
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.InputStream
import java.io.RandomAccessFile
import java.net.URL
import java.net.SocketTimeoutException
import java.net.UnknownHostException
import java.security.MessageDigest
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import javax.net.ssl.HttpsURLConnection
import javax.net.ssl.SSLException
import kotlin.math.abs

@Keep
internal object LocalWhisper {
    init {
        System.loadLibrary("qso_local_speech")
    }

    @Keep
    data class Segment(val startMs: Long, val endMs: Long, val text: ByteArray)

    external fun open(path: String): Long
    external fun decode(handle: Long, audio: FloatArray, threads: Int): Array<Segment>?
    external fun close(handle: Long)
}

internal class LocalSpeech(private val activity: Activity, messenger: BinaryMessenger) {
    private class Failure(val code: String) : Exception()

    companion object {
        private const val PICK_MODEL = 2043
        private const val MODEL_NAME = "ggml-tiny-q5_1.bin"
        private const val MODEL_BYTES = 32_152_673L
        private const val MODEL_SHA256 = "818710568da3ca15689e31a743197b520007872ff9576237bda97bd1b469c3d7"
        private const val MODEL_URL = "https://huggingface.co/ggerganov/whisper.cpp/resolve/c521a4b02f422512d734391fdf08bb08c0862f68/$MODEL_NAME"
        private const val SAMPLE_RATE = 16_000
        private const val WINDOW_SAMPLES = 25 * SAMPLE_RATE
        private const val MAX_AUDIO_BYTES = 2L * 60 * 60 * SAMPLE_RATE * 2
        private const val SPACE_RESERVE = 2L * 1024 * 1024
    }

    private val channel = MethodChannel(messenger, "qso_scribe/local_speech")
    private val worker = Executors.newSingleThreadExecutor()
    private val model = File(activity.noBackupFilesDir, MODEL_NAME)
    private val staging = File(model.path + ".part")
    private val cancelled = AtomicBoolean()
    private var picking: MethodChannel.Result? = null
    private var operation: String? = null
    @Volatile private var received = 0L
    @Volatile private var transferStage: String? = null
    @Volatile private var httpStatus: Int? = null
    @Volatile private var redirects = 0
    private var lastTransferError: String? = null
    private val supported = Process.is64Bit()

    init {
        channel.setMethodCallHandler { call, result ->
            when {
                call.method == "status" -> result.success(
                    mapOf(
                        "supported" to supported,
                        "installed" to model.isFile,
                        "bytes" to model.length(),
                        "expectedBytes" to MODEL_BYTES,
                        "receivedBytes" to received,
                        "operation" to operation,
                        "transferStage" to transferStage,
                        "httpStatus" to httpStatus,
                        "redirects" to redirects,
                        "transferError" to lastTransferError,
                    ),
                )
                !supported -> result.error("local_asr_unsupported", null, null)
                call.method == "cancel" -> {
                    if (operation == "download" || operation == "import") cancelled.set(true)
                    result.success(true)
                }
                operation != null || picking != null -> result.error("local_asr_busy", null, null)
                else -> when (call.method) {
                    "download" -> run("download", result) { download(); true }
                    "import" -> pick(result)
                    "verify" -> run("verify", result) { verify(); true }
                    "delete" -> run("delete", result) {
                        if (model.exists() && !model.delete()) throw Failure("local_asr_storage")
                        true
                    }
                    "transcribe" -> run("transcribe", result) {
                        transcribe(File(call.arguments as String))
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    fun close() {
        channel.setMethodCallHandler(null)
        cancelled.set(true)
        worker.shutdown()
    }

    private fun run(name: String, result: MethodChannel.Result, action: () -> Any) {
        operation = name
        received = 0
        cancelled.set(false)
        if (name == "download" || name == "import") {
            transferStage = "preparing"
            httpStatus = null
            redirects = 0
            lastTransferError = null
        }
        worker.execute {
            val response = runCatching(action)
            activity.runOnUiThread {
                operation = null
                response.fold(
                    onSuccess = {
                        if (name == "download" || name == "import") transferStage = "complete"
                        result.success(it)
                    },
                    onFailure = { error ->
                        val code = when {
                            cancelled.get() -> "local_asr_cancelled"
                            error is Failure -> error.code
                            name == "download" -> "local_asr_download_failed"
                            name == "import" || name == "delete" -> "local_asr_storage"
                            else -> "local_asr_failed"
                        }
                        if (name == "download" || name == "import") {
                            lastTransferError = code
                        }
                        result.error(code, null, null)
                    },
                )
            }
        }
    }

    private fun pick(result: MethodChannel.Result) {
        val picker = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            putExtra(Intent.EXTRA_LOCAL_ONLY, true)
            type = "*/*"
        }
        try {
            picking = result
            activity.startActivityForResult(picker, PICK_MODEL)
        } catch (_: android.content.ActivityNotFoundException) {
            picking = null
            result.error("local_asr_storage", null, null)
        }
    }

    fun onActivityResult(request: Int, resultCode: Int, uri: Uri?): Boolean {
        if (request != PICK_MODEL) return false
        val result = picking ?: return true
        picking = null
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(false)
        } else {
            run("import", result) {
                install {
                    activity.contentResolver.openInputStream(uri)
                        ?: throw Failure("local_asr_storage")
                }
                true
            }
        }
        return true
    }

    private fun download() {
        var connection: HttpsURLConnection? = null
        try {
            install {
                val source = openModelDownload()
                connection = source
                source.inputStream
            }
        } catch (_: SocketTimeoutException) {
            throw Failure("local_asr_download_timeout")
        } catch (_: UnknownHostException) {
            throw Failure("local_asr_download_dns")
        } catch (_: SSLException) {
            throw Failure("local_asr_download_tls")
        } finally {
            connection?.disconnect()
        }
    }

    private fun openModelDownload(): HttpsURLConnection {
        var url = URL(MODEL_URL)
        repeat(6) {
            checkCancelled()
            transferStage = "connecting"
            val connection = url.openConnection() as HttpsURLConnection
            var opened = false
            try {
                connection.instanceFollowRedirects = false
                connection.connectTimeout = 15_000
                connection.readTimeout = 15_000
                connection.setRequestProperty("Accept-Encoding", "identity")
                val status = connection.responseCode
                httpStatus = status
                if (status == HttpsURLConnection.HTTP_OK) {
                    opened = true
                    return connection
                }
                if (status !in setOf(301, 302, 303, 307, 308)) {
                    throw Failure("local_asr_download_http")
                }
                val destination = connection.getHeaderField("Location")
                    ?: throw Failure("local_asr_download_redirect")
                url = try {
                    URL(url, destination)
                } catch (_: java.net.MalformedURLException) {
                    throw Failure("local_asr_download_redirect")
                }
                if (url.protocol != "https" || url.userInfo != null) {
                    throw Failure("local_asr_download_redirect")
                }
                redirects++
            } finally {
                if (!opened) connection.disconnect()
            }
        }
        throw Failure("local_asr_download_redirect")
    }

    private fun checkCancelled() {
        if (cancelled.get()) throw Failure("local_asr_cancelled")
    }

    private fun availableBytes() = StatFs(model.parentFile!!.path).availableBytes

    private fun install(open: () -> InputStream) {
        staging.delete()
        if (availableBytes() < MODEL_BYTES + SPACE_RESERVE) throw Failure("local_asr_space")
        try {
            val hash = MessageDigest.getInstance("SHA-256")
            open().use { input ->
                transferStage = "transferring"
                staging.outputStream().use { output ->
                    val buffer = ByteArray(64 * 1024)
                    while (true) {
                        checkCancelled()
                        val count = input.read(buffer)
                        if (count < 0) break
                        if (received + count > MODEL_BYTES) throw Failure("local_asr_corrupt")
                        output.write(buffer, 0, count)
                        hash.update(buffer, 0, count)
                        received += count
                    }
                    transferStage = "verifying"
                    if (received != MODEL_BYTES || hash.hex() != MODEL_SHA256) {
                        throw Failure("local_asr_corrupt")
                    }
                    output.fd.sync()
                }
            }
            checkCancelled()
            Os.rename(staging.path, model.path)
        } catch (error: Exception) {
            if (availableBytes() < SPACE_RESERVE) throw Failure("local_asr_space")
            throw error
        } finally {
            staging.delete()
        }
    }

    private fun MessageDigest.hex() = digest().joinToString("") { "%02x".format(it) }

    private fun verify() {
        if (!model.isFile) throw Failure("local_asr_missing")
        if (model.length() != MODEL_BYTES) throw Failure("local_asr_corrupt")
        val hash = MessageDigest.getInstance("SHA-256")
        model.inputStream().use { input ->
            val buffer = ByteArray(64 * 1024)
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                hash.update(buffer, 0, count)
            }
        }
        if (hash.hex() != MODEL_SHA256) throw Failure("local_asr_corrupt")
    }

    private fun transcribe(file: File): List<Map<String, Any>> {
        verify()
        if (!file.isFile) throw Failure("local_asr_audio_missing")
        RandomAccessFile(file, "r").use { wav ->
            val audioBytes = wav.pcmBytes()
            if (audioBytes > MAX_AUDIO_BYTES) throw Failure("local_asr_too_long")
            val handle = LocalWhisper.open(model.path)
            if (handle == 0L) throw Failure("local_asr_failed")
            try {
                val result = mutableListOf<Map<String, Any>>()
                val buffer = ByteArray(WINDOW_SAMPLES * 2)
                val threads = Runtime.getRuntime().availableProcessors().coerceIn(1, 4)
                var consumed = 0L
                while (consumed < audioBytes) {
                    checkCancelled()
                    val count = minOf(buffer.size.toLong(), audioBytes - consumed).toInt()
                    wav.readFully(buffer, 0, count)
                    val samples = FloatArray(count / 2) { i ->
                        ((buffer[2 * i].toInt() and 255) or
                            (buffer[2 * i + 1].toInt() shl 8)) / 32768f
                    }
                    val start = consumed * 1000 / (2 * SAMPLE_RATE)
                    consumed += count
                    val end = consumed * 1000 / (2 * SAMPLE_RATE)
                    if (samples.none { abs(it) > 0.001f }) continue
                    val segments = LocalWhisper.decode(handle, samples, threads)
                        ?: throw Failure("local_asr_failed")
                    for (segment in segments) {
                        val text = segment.text.toString(Charsets.UTF_8).trim()
                        val from = (start + segment.startMs).coerceIn(start, end)
                        val to = (start + segment.endMs).coerceIn(from, end)
                        if (text.isNotEmpty()) {
                            result.add(mapOf("text" to text, "startMs" to from, "endMs" to to))
                        }
                    }
                }
                if (result.isEmpty()) throw Failure("local_asr_empty")
                return result
            } finally {
                LocalWhisper.close(handle)
            }
        }
    }

    private fun RandomAccessFile.pcmBytes(): Long {
        if (length() < 44 || readInt() != 0x52494646) throw Failure("local_asr_audio")
        skipBytes(4)
        if (readInt() != 0x57415645) throw Failure("local_asr_audio")
        var pcm = false
        while (length() - filePointer >= 8) {
            val type = readInt()
            val bytes = Integer.toUnsignedLong(Integer.reverseBytes(readInt()))
            val end = filePointer + bytes
            if (end > length()) throw Failure("local_asr_audio")
            if (type == 0x666d7420 && bytes >= 16) {
                pcm = readUnsignedShort() == 0x0100 &&
                    readUnsignedShort() == 0x0100 &&
                    Integer.reverseBytes(readInt()) == SAMPLE_RATE
                if (pcm) {
                    skipBytes(6)
                    pcm = readUnsignedShort() == 0x1000
                }
            }
            if (type == 0x64617461 && pcm && bytes > 0 && bytes % 2 == 0L) return bytes
            seek(end + bytes % 2)
        }
        throw Failure("local_asr_audio")
    }
}
