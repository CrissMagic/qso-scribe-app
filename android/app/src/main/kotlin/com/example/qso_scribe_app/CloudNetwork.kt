package com.example.qso_scribe_app

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

internal class CloudNetwork(context: Context, messenger: BinaryMessenger) : EventChannel.StreamHandler {
    private val connectivity = context.getSystemService(ConnectivityManager::class.java)
    private val main = Handler(Looper.getMainLooper())
    private var sink: EventChannel.EventSink? = null
    private var registered = false
    private val methods = MethodChannel(messenger, "qso_scribe/cloud_network")
    private val events = EventChannel(messenger, "qso_scribe/cloud_network_changes")

    private val callback = object : ConnectivityManager.NetworkCallback() {
        override fun onAvailable(network: Network) = changed()

        override fun onCapabilitiesChanged(network: Network, capabilities: NetworkCapabilities) = changed()

        override fun onLost(network: Network) = changed()
    }

    init {
        methods.setMethodCallHandler { call, result ->
            if (call.method == "current") result.success(current()) else result.notImplemented()
        }
        events.setStreamHandler(this)
    }

    private fun current(): String {
        val manager = connectivity ?: return "unknown"
        return try {
            val network = manager.activeNetwork ?: return "offline"
            val capabilities = manager.getNetworkCapabilities(network) ?: return "unknown"
            when {
                !capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) -> "offline"
                !capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED) -> "unknown"
                capabilities.hasTransport(NetworkCapabilities.TRANSPORT_VPN) -> "connected"
                capabilities.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> "wifi"
                else -> "connected"
            }
        } catch (_: SecurityException) {
            "unknown"
        }
    }

    private fun changed() {
        main.post { sink?.success(null) }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        sink = events
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N && !registered) {
            try {
                connectivity?.let {
                    it.registerDefaultNetworkCallback(callback)
                    registered = true
                }
            } catch (_: RuntimeException) {
                // Foreground resume and request dispatch still query the network.
            }
        }
        changed()
    }

    override fun onCancel(arguments: Any?) {
        sink = null
        if (registered) connectivity?.unregisterNetworkCallback(callback)
        registered = false
    }

    fun dispose() {
        onCancel(null)
        methods.setMethodCallHandler(null)
        events.setStreamHandler(null)
    }
}
