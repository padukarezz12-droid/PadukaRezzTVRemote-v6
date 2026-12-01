package com.padukarezz.tvremote

import android.app.StatusBarManager
import android.content.ComponentName
import android.content.Context
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Build
import android.graphics.drawable.Icon
import android.net.wifi.WifiManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.padukarezz.tvremote/discovery"
    private var multicastLock: WifiManager.MulticastLock? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "acquireMulticastLock" -> {
                        try {
                            acquireDiscoveryMulticastLock()
                            result.success(null)
                        } catch (error: Exception) {
                            result.error("MULTICAST_LOCK_FAILED", error.message, null)
                        }
                    }
                    "releaseMulticastLock" -> {
                        releaseDiscoveryMulticastLock()
                        result.success(null)
                    }
                    "requestAddQuickSettingsTile" -> requestQuickSettingsTile(result)
                    "deviceInfo" -> result.success(
                        mapOf(
                            "manufacturer" to Build.MANUFACTURER,
                            "model" to Build.MODEL,
                            "release" to Build.VERSION.RELEASE,
                            "sdk" to Build.VERSION.SDK_INT
                        )
                    )
                    "networkStatus" -> {
                        try {
                            result.success(readNetworkStatus())
                        } catch (error: Exception) {
                            result.error("NETWORK_STATUS_FAILED", error.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }


    private fun requestQuickSettingsTile(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) {
            result.success("unsupported")
            return
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success("manual")
            return
        }
        try {
            val statusBarManager = getSystemService(StatusBarManager::class.java)
            if (statusBarManager == null) {
                result.error("QS_UNAVAILABLE", "Quick Settings service tidak tersedia.", null)
                return
            }
            statusBarManager.requestAddTileService(
                ComponentName(this, PadukaRemoteTileService::class.java),
                getString(R.string.qs_tile_label),
                Icon.createWithResource(this, R.drawable.ic_qs_tv),
                mainExecutor
            ) { requestResult ->
                result.success(requestResult)
            }
        } catch (error: Exception) {
            result.error("QS_REQUEST_FAILED", error.message ?: "Permintaan tile gagal.", null)
        }
    }

    private fun readNetworkStatus(): Map<String, Any> {
        val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        val network = cm.activeNetwork
        val caps = if (network != null) cm.getNetworkCapabilities(network) else null
        return mapOf(
            "connected" to (caps != null),
            "wifi" to (caps?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true),
            "cellular" to (caps?.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) == true),
            "ethernet" to (caps?.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) == true),
            "vpn" to (caps?.hasTransport(NetworkCapabilities.TRANSPORT_VPN) == true),
            "validated" to (caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED) == true)
        )
    }

    private fun acquireDiscoveryMulticastLock() {
        val wifiManager = applicationContext
            .getSystemService(Context.WIFI_SERVICE) as WifiManager
        if (multicastLock == null) {
            multicastLock = wifiManager.createMulticastLock("PadukaRezzTVRemoteDiscovery")
                .apply { setReferenceCounted(false) }
        }
        if (multicastLock?.isHeld != true) {
            multicastLock?.acquire()
        }
    }

    private fun releaseDiscoveryMulticastLock() {
        if (multicastLock?.isHeld == true) {
            multicastLock?.release()
        }
    }

    override fun onDestroy() {
        releaseDiscoveryMulticastLock()
        super.onDestroy()
    }
}
