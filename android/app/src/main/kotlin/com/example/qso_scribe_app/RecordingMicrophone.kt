package com.example.qso_scribe_app

import android.annotation.SuppressLint
import android.content.Context
import android.media.AudioDeviceInfo
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.AudioRecordingConfiguration
import android.media.MediaRecorder
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.content.ContextCompat
import java.util.concurrent.Semaphore

/** Only the phone source uses this input. The service reports OS silencing separately from quiet PCM. */
internal class RecordingMicrophone(
    private val context: Context,
    private val sampleRate: Int,
    private val channels: Int,
    private val onPcm: (ByteArray) -> Unit,
    private val onFailure: (String) -> Unit,
) {
    private val handler = Handler(Looper.getMainLooper())
    private val deliverySlots = Semaphore(16)
    @Volatile private var running = false
    private var input: AudioRecord? = null

    @SuppressLint("MissingPermission") // The foreground bridge checks the runtime grant before start.
    fun start(): Long {
        val mask = if (channels == 1) AudioFormat.CHANNEL_IN_MONO else AudioFormat.CHANNEL_IN_STEREO
        val encoding = AudioFormat.ENCODING_PCM_16BIT
        val bufferSize = AudioRecord.getMinBufferSize(sampleRate, mask, encoding)
        check(bufferSize > 0)
        val record = AudioRecord(MediaRecorder.AudioSource.MIC, sampleRate, mask, encoding, maxOf(bufferSize, 4096))
        input = record
        try {
            check(record.state == AudioRecord.STATE_INITIALIZED)
            // Do not negotiate Bluetooth SCO or reroute HT audio.
            context.getSystemService(AudioManager::class.java).getDevices(AudioManager.GET_DEVICES_INPUTS)
                .firstOrNull { it.type == AudioDeviceInfo.TYPE_BUILTIN_MIC }
                ?.let { record.preferredDevice = it }
            if (Build.VERSION.SDK_INT >= 29) {
                record.registerAudioRecordingCallback(ContextCompat.getMainExecutor(context),
                    object : AudioManager.AudioRecordingCallback() {
                        override fun onRecordingConfigChanged(configs: List<AudioRecordingConfiguration>) {
                            if (running && configs.any { it.isClientSilenced }) {
                                onFailure("recording_microphone_silenced")
                            }
                        }
                    })
            }
            record.startRecording()
            check(record.recordingState == AudioRecord.RECORDSTATE_RECORDING)
            val startedAt = System.currentTimeMillis()
            running = true
            Thread({ read(record) }, "qso-microphone").start()
            return startedAt
        } catch (error: Exception) {
            running = false
            input = null
            record.release()
            throw error
        }
    }

    private fun read(record: AudioRecord) {
        val buffer = ByteArray(4096)
        try {
            while (running) {
                val count = record.read(buffer, 0, buffer.size)
                if (!running) break
                if (count <= 0 || !deliverySlots.tryAcquire()) {
                    handler.post { if (running) onFailure("recording_input_unavailable") }
                    break
                }
                val pcm = buffer.copyOf(count)
                handler.post {
                    try {
                        if (running) onPcm(pcm)
                    } finally {
                        deliverySlots.release()
                    }
                }
            }
        } catch (_: Exception) {
            handler.post { if (running) onFailure("recording_input_unavailable") }
        } finally {
            handler.post {
                if (input === record) input = null
                record.release()
            }
        }
    }

    fun stop() {
        if (!running) return
        running = false
        input?.let { runCatching { it.stop() } }
    }
}
