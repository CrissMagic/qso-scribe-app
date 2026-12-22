package com.example.qso_scribe_app

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothSocket
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.app.ActivityCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.nio.charset.Charset
import java.util.UUID
import java.util.concurrent.Executors
import java.util.concurrent.Semaphore

@SuppressLint("MissingPermission") // Every adapter entry point is gated by BLUETOOTH_CONNECT.
internal class Vrn76Receiver(
    private val activity: MainActivity,
    messenger: BinaryMessenger,
) : EventChannel.StreamHandler {
    private val adapter get() = activity.getSystemService(BluetoothManager::class.java)?.adapter
    private val main = Handler(Looper.getMainLooper())
    private val workers = Executors.newCachedThreadPool()
    private val methodChannel = MethodChannel(messenger, "qso_scribe/vrn76")
    private val eventChannel = EventChannel(messenger, "qso_scribe/vrn76_events")
    private var sink: EventChannel.EventSink? = null
    private var pendingPermission: MethodChannel.Result? = null
    private var paired = emptyMap<Int, BluetoothDevice>()
    private var nextDeviceId = 0
    private var audio: Lane? = null
    private var control: Lane? = null
    private var controlTarget: Lane? = null
    private var player: AudioTrack? = null

    init {
        eventChannel.setStreamHandler(this)
        methodChannel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "paired" -> listPaired(result)
                    "inspect" -> result.success(inspect(call.argument<Int>("device")))
                    "connect" -> connect(call.argument<Int>("device"), call.argument<Int>("session"), result)
                    "disconnect" -> {
                        disconnect()
                        result.success(null)
                    }
                    "retryControl" -> retryControl(
                        call.argument<Int>("session"), call.argument<Int>("attempt"), result,
                    )
                    "closeControl" -> {
                        control?.takeIf {
                            it.session == call.argument<Int>("session") &&
                                it.attempt == call.argument<Int>("attempt")
                        }?.let { end(it, "control_closed") }
                        result.success(null)
                    }
                    "query" -> query(
                        call.argument<Int>("session"),
                        call.argument<Int>("attempt"),
                        call.argument<String>("operation"),
                        call.argument<Int>("channel"),
                        result,
                    )
                    "decodeName" -> {
                        val bytes = call.arguments as? ByteArray
                        result.success(bytes?.takeIf { it.size <= 10 }
                            ?.toString(Charset.forName("GBK"))?.trim())
                    }
                    "listen" -> {
                        setListening(call.arguments == true)
                        result.success(null)
                    }
                    "speaker" -> {
                        val pcm = call.arguments as? ByteArray
                        if (pcm != null && pcm.size <= 131072) {
                            player?.write(pcm, 0, pcm.size, AudioTrack.WRITE_NON_BLOCKING)
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (_: SecurityException) {
                result.error("permission_denied", null, null)
            } catch (_: RuntimeException) {
                result.error("platform_error", null, null)
            }
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        sink = events
    }

    override fun onCancel(arguments: Any?) {
        sink = null
        disconnect()
    }

    private fun hasPermission() = Build.VERSION.SDK_INT < 31 ||
        ActivityCompat.checkSelfPermission(activity, Manifest.permission.BLUETOOTH_CONNECT) ==
        PackageManager.PERMISSION_GRANTED

    @Suppress("DEPRECATION")
    private fun inspect(deviceId: Int?): Map<String, Any?> {
        val bluetooth = adapter
        val allowed = hasPermission()
        val enabled = if (allowed) bluetooth?.isEnabled else null
        val version = activity.packageManager.getPackageInfo(activity.packageName, 0)
        return mapOf(
            "appVersion" to version.versionName,
            "appBuild" to if (Build.VERSION.SDK_INT >= 28) version.longVersionCode else version.versionCode,
            "androidVersion" to Build.VERSION.RELEASE,
            "androidSdk" to Build.VERSION.SDK_INT,
            "permission" to allowed,
            "hasBluetooth" to (bluetooth != null),
            "enabled" to enabled,
            "pairedCount" to if (enabled == true) bluetooth?.bondedDevices
                ?.count { it.type != BluetoothDevice.DEVICE_TYPE_LE } else null,
            "selectedPaired" to if (enabled == true && deviceId != null) {
                paired[deviceId]?.bondState == BluetoothDevice.BOND_BONDED
            } else null,
        )
    }

    private fun listPaired(result: MethodChannel.Result) {
        if (adapter == null) {
            result.error("bluetooth_unavailable", null, null)
        } else if (hasPermission()) {
            returnPaired(result)
        } else if (pendingPermission != null) {
            result.error("permission_pending", null, null)
        } else {
            pendingPermission = result
            ActivityCompat.requestPermissions(activity, arrayOf(Manifest.permission.BLUETOOTH_CONNECT), REQUEST)
        }
    }

    fun onPermission(requestCode: Int): Boolean {
        if (requestCode != REQUEST) return false
        val result = pendingPermission
        pendingPermission = null
        if (result != null) {
            if (hasPermission()) returnPaired(result)
            else result.error("permission_denied", null, null)
        }
        return true
    }

    private fun returnPaired(result: MethodChannel.Result) {
        val bluetooth = adapter
        if (bluetooth?.isEnabled != true) {
            result.error("bluetooth_off", null, null)
            return
        }
        val previousIds = paired.entries.associate { (id, device) -> device to id }
        paired = bluetooth.bondedDevices
            .filter { it.type != BluetoothDevice.DEVICE_TYPE_LE }
            .sortedBy { it.name.orEmpty() }
            .associateBy { previousIds[it] ?: nextDeviceId++ }
        result.success(paired.map { (id, device) ->
            mapOf("id" to id, "name" to device.name.orEmpty())
        })
    }

    private fun connect(index: Int?, session: Int?, result: MethodChannel.Result) {
        val device = index?.let { paired[it] }
        when {
            !hasPermission() -> result.error("permission_denied", null, null)
            adapter?.isEnabled != true -> result.error("bluetooth_off", null, null)
            device == null || session == null || device.bondState != BluetoothDevice.BOND_BONDED ->
                result.error("device_not_paired", null, null)
            else -> {
                disconnect()
                val audioLane = Lane(session, "audio", device, AUDIO)
                audio = audioLane
                val controlLane = Lane(session, "control", device, SPP)
                controlTarget = controlLane
                control = controlLane
                // Resolve SPP first, as in HTCommander. Start AOC once SPP's
                // socket attempt resolves, regardless of its result.
                controlLane.start()
                result.success(null)
            }
        }
    }

    // The platform bridge cannot send raw RFCOMM bytes. Only these fixed GAIA
    // reads and the link-scoped status subscription have an output path.
    private fun retryControl(session: Int?, attempt: Int?, result: MethodChannel.Result) {
        val target = controlTarget
        when {
            !hasPermission() -> result.error("permission_denied", null, null)
            adapter?.isEnabled != true -> result.error("bluetooth_off", null, null)
            target == null || target.session != session || attempt == null ||
                attempt <= target.attempt || !target.bonded ->
                result.error("control_unavailable", null, null)
            else -> {
                control?.close()
                val next = target.controlRetry(attempt)
                controlTarget = next
                control = next
                // Serialize socket opening with any initial audio attempt.
                if (audio?.opening != true) next.start()
                result.success(null)
            }
        }
    }

    private fun query(session: Int?, attempt: Int?, operation: String?, channel: Int?, result: MethodChannel.Result) {
        if (!hasPermission()) {
            result.error("permission_denied", null, null)
            return
        }
        val lane = control
        val request = when (operation) {
            "info" -> frame(4, 3)
            "batteryPercent" -> frame(5, 0, 4)
            "batteryLevel" -> frame(5, 0, 1)
            "subscribe" -> channel?.takeIf { it in listOf(1, 5, 6, 14) }?.let { frame(6, it) }
            "settings" -> frame(10)
            "channel" -> channel?.takeIf { it in 0..253 }?.let { frame(13, it) }
            "status" -> frame(20)
            "vfo" -> frame(36)
            else -> null
        }
        if (lane == null || lane.session != session || lane.attempt != attempt ||
            request == null || !lane.connected
        ) {
            result.error("control_unavailable", null, null)
            return
        }
        if (!lane.bonded) {
            end(lane, "device_not_paired")
            result.error("device_not_paired", null, null)
            return
        }
        workers.execute {
            try {
                lane.writeControl(request)
                main.post { result.success(null) }
            } catch (_: IOException) {
                main.post {
                    end(lane, "control_lost")
                    result.error("control_lost", null, null)
                }
            } catch (_: SecurityException) {
                main.post {
                    end(lane, "permission_denied")
                    result.error("permission_denied", null, null)
                }
            }
        }
    }

    private fun frame(opcode: Int, vararg body: Int): ByteArray =
        byteArrayOf(0xff.toByte(), 1, 0, body.size.toByte(), 0, 2, 0, opcode.toByte()) +
            body.map { it.toByte() }.toByteArray()

    private fun disconnect() {
        audio?.close()
        control?.close()
        audio = null
        control = null
        controlTarget = null
        setListening(false)
    }

    fun dispose() {
        pendingPermission?.error("permission_denied", null, null)
        pendingPermission = null
        disconnect()
        workers.shutdownNow()
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        sink = null
    }

    private fun setListening(enabled: Boolean) {
        if (!enabled) {
            player?.release()
            player = null
        } else if (player == null && audio?.connected == true) {
            val rate = 16000
            val mono = AudioFormat.CHANNEL_OUT_MONO
            val encoding = AudioFormat.ENCODING_PCM_16BIT
            val minimum = AudioTrack.getMinBufferSize(rate, mono, encoding)
            check(minimum > 0)
            val track = AudioTrack.Builder()
                .setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).build())
                .setAudioFormat(AudioFormat.Builder().setSampleRate(rate).setEncoding(encoding)
                    .setChannelMask(mono).build())
                .setBufferSizeInBytes(maxOf(minimum, 6400))
                .setTransferMode(AudioTrack.MODE_STREAM)
                .build()
            try {
                track.play()
                player = track
            } catch (error: RuntimeException) {
                track.release()
                throw error
            }
        }
    }

    private fun isCurrent(lane: Lane) = lane === audio || lane === control

    private fun publish(lane: Lane, event: String, extra: Map<String, Any> = emptyMap()) {
        if (isCurrent(lane)) {
            sink?.success(mapOf(
                "session" to lane.session, "lane" to lane.name, "attempt" to lane.attempt, "event" to event,
            ) + extra)
        }
    }

    private fun end(lane: Lane, code: String) {
        if (!isCurrent(lane)) return
        publish(lane, "closed", mapOf("code" to code))
        if (lane === audio) {
            setListening(false)
            audio = null
            startIfPending(control)
        } else {
            control = null
            startIfPending(audio)
        }
        lane.close()
    }

    private fun startIfPending(lane: Lane?) {
        if (lane != null && !lane.started) lane.start()
    }

    private inner class Lane(
        val session: Int,
        val name: String,
        private val device: BluetoothDevice,
        private val uuid: UUID,
        val attempt: Int = 1,
    ) {
        private val lock = Any()
        private val deliverySlots = Semaphore(32)
        private var socket: BluetoothSocket? = null
        private var closed = false
        var started = false
            private set
        @Volatile var connected = false
            private set
        val opening get() = started && !connected
        val bonded get() = device.bondState == BluetoothDevice.BOND_BONDED
        private val deadline = Runnable { end(this, "sdp_timeout") }

        fun controlRetry(attempt: Int) = Lane(session, name, device, uuid, attempt)

        fun start() {
            started = true
            publish(this, "connecting")
            main.postDelayed(deadline, 12000)
            workers.execute(::receive)
        }

        private fun receive() {
            try {
                // The BS radio family uses the public null-auth SDP socket.
                // Only the selected, still-bonded device is eligible above.
                val link = synchronized(lock) {
                    if (closed) return
                    if (!bonded) {
                        main.post { end(this, "device_not_paired") }
                        return
                    }
                    device.createInsecureRfcommSocketToServiceRecord(uuid).also { socket = it }
                }
                link.connect()
                connected = true
                main.post {
                    main.removeCallbacks(deadline)
                    if (isCurrent(this)) {
                        publish(this, "connected")
                        startIfPending(if (this === audio) control else audio)
                    }
                }
                val input = link.inputStream
                val buffer = ByteArray(4096)
                while (true) {
                    val count = input.read(buffer)
                    if (count < 0) break
                    if (count == 0) continue
                    if (!deliverySlots.tryAcquire()) {
                        main.post { end(this, "input_overrun") }
                        return
                    }
                    val bytes = buffer.copyOf(count)
                    main.post {
                        deliverySlots.release()
                        publish(this, "bytes", mapOf("bytes" to bytes))
                    }
                }
                main.post { end(this, "link_lost") }
            } catch (_: SecurityException) {
                main.post { end(this, "permission_denied") }
            } catch (_: IOException) {
                main.post {
                    val enabled = try { adapter?.isEnabled == true } catch (_: SecurityException) { false }
                    end(this, if (!enabled) "bluetooth_off" else if (connected) "link_lost" else "sdp_failed")
                }
            }
        }

        fun writeControl(request: ByteArray) {
            check(name == "control")
            val link = synchronized(lock) { socket } ?: throw IOException()
            link.outputStream.write(request)
        }

        fun close() {
            main.removeCallbacks(deadline)
            val previous = synchronized(lock) {
                closed = true
                socket.also { socket = null }
            }
            try {
                previous?.close()
            } catch (_: IOException) {
            }
        }
    }

    private companion object {
        const val REQUEST = 2076
        val AUDIO: UUID = UUID.fromString("39144315-32fa-40db-85ed-fbfeba2d86e6")
        val SPP: UUID = UUID.fromString("00001101-0000-1000-8000-00805f9b34fb")
    }
}
