package com.yemg.racing.bridge

import android.Manifest
import android.app.Activity
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.net.wifi.p2p.WifiP2pConfig
import android.net.wifi.p2p.WifiP2pDevice
import android.net.wifi.p2p.WifiP2pManager
import android.os.Build
import android.util.Log
import com.google.zxing.integration.android.IntentIntegrator
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot

class YemgMobileBridge(godot: Godot) : GodotPlugin(godot) {
    companion object {
        private const val TAG = "YemgMobileBridge"
        private const val QR_PORT = 24567
        private const val WIFI_PERMISSION_REQUEST = 7301
        private val READY = SignalInfo("wifi_direct_ready", String::class.java, String::class.java, String::class.java)
        private val SCANNED = SignalInfo("qr_scanned", String::class.java)
        private val ERROR = SignalInfo("bridge_error", String::class.java)
    }

    private var manager: WifiP2pManager? = null
    private var channel: WifiP2pManager.Channel? = null
    private var receiverRegistered = false
    private var scanPending = false
    private var pendingAction = ""
    private var ownDeviceAddress = ""
    private var groupOwner = false
    private var lastReadyRole = ""
    private var lastReadyIp = ""

    override fun getPluginName() = "YemgMobileBridge"
    override fun getPluginSignals() = mutableSetOf(READY, SCANNED, ERROR)

    private val receiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            when (intent?.action) {
                WifiP2pManager.WIFI_P2P_CONNECTION_CHANGED_ACTION -> requestConnectionInfo()
                WifiP2pManager.WIFI_P2P_STATE_CHANGED_ACTION -> {
                    val enabled = intent.getIntExtra(WifiP2pManager.EXTRA_WIFI_STATE, -1) == WifiP2pManager.WIFI_P2P_STATE_ENABLED
                    if (!enabled) fail("Activa Wi-Fi para usar Wi-Fi Direct.")
                }
            }
        }
    }

    override fun onMainCreate(activity: Activity?): android.view.View? {
        activity ?: return null
        manager = activity.getSystemService(Context.WIFI_P2P_SERVICE) as? WifiP2pManager
        channel = manager?.initialize(activity, activity.mainLooper, null)
        registerReceiverIfNeeded(activity)
        return null
    }

    override fun onMainResume() {
        super.onMainResume()
        getActivity()?.let { registerReceiverIfNeeded(it) }
    }

    override fun onMainPause() {
        super.onMainPause()
        val activity = getActivity() ?: return
        if (receiverRegistered) {
            runCatching { activity.unregisterReceiver(receiver) }
            receiverRegistered = false
        }
    }

    override fun onMainDestroy() {
        super.onMainDestroy()
        val activity = getActivity()
        if (activity != null && receiverRegistered) runCatching { activity.unregisterReceiver(receiver) }
        receiverRegistered = false
    }

    private fun registerReceiverIfNeeded(activity: Activity) {
        if (receiverRegistered) return
        val filter = IntentFilter().apply {
            addAction(WifiP2pManager.WIFI_P2P_STATE_CHANGED_ACTION)
            addAction(WifiP2pManager.WIFI_P2P_CONNECTION_CHANGED_ACTION)
        }
        try {
            if (Build.VERSION.SDK_INT >= 33) activity.registerReceiver(receiver, filter, Context.RECEIVER_EXPORTED)
            else activity.registerReceiver(receiver, filter)
            receiverRegistered = true
        } catch (e: Exception) {
            fail("No se pudo activar el receptor Wi-Fi Direct: ${e.message}")
        }
    }

    private fun wifiPermissions(): Array<String> =
        if (Build.VERSION.SDK_INT >= 33) arrayOf(Manifest.permission.NEARBY_WIFI_DEVICES)
        else arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)

    private fun hasWifiPermission(activity: Activity): Boolean =
        wifiPermissions().all { activity.checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED }

    private fun withWifiPermission(action: String) {
        val activity = getActivity() ?: return fail("Actividad Android no disponible.")
        registerReceiverIfNeeded(activity)
        if (!hasWifiPermission(activity)) {
            pendingAction = action
            activity.requestPermissions(wifiPermissions(), WIFI_PERMISSION_REQUEST)
            return
        }
        executeWifiAction(action)
    }

    override fun onMainRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onMainRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != WIFI_PERMISSION_REQUEST) return
        if (grantResults.isEmpty() || grantResults.any { it != PackageManager.PERMISSION_GRANTED }) {
            pendingAction = ""
            fail("Permiso Wi-Fi denegado. Puedes usar LAN por la misma red Wi-Fi.")
            return
        }
        val action = pendingAction
        pendingAction = ""
        executeWifiAction(action)
    }

    @UsedByGodot
    fun startHost() {
        lastReadyRole = ""
        lastReadyIp = ""
        withWifiPermission("host")
    }

    @UsedByGodot
    fun startDiscovery() = withWifiPermission("discover")

    @UsedByGodot
    fun connectByMac(mac: String) {
        if (!mac.matches(Regex("([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}"))) {
            fail("Dirección Wi-Fi Direct no válida.")
            return
        }
        lastReadyRole = ""
        lastReadyIp = ""
        withWifiPermission("connect:$mac")
    }

    @UsedByGodot
    fun scanQr() {
        val activity = getActivity() ?: return fail("Actividad Android no disponible.")
        runOnUiThread {
            try {
                scanPending = true
                IntentIntegrator(activity)
                    .setDesiredBarcodeFormats(IntentIntegrator.QR_CODE)
                    .setPrompt("Escanea el QR de la sala YEMG RACING")
                    .setBeepEnabled(false)
                    .setOrientationLocked(false)
                    .initiateScan()
            } catch (e: Exception) {
                scanPending = false
                fail("No se pudo abrir la cámara QR: ${e.message}")
            }
        }
    }

    override fun onMainActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onMainActivityResult(requestCode, resultCode, data)
        if (!scanPending) return
        val result = IntentIntegrator.parseActivityResult(requestCode, resultCode, data) ?: return
        scanPending = false
        val payload = result.contents?.trim().orEmpty()
        val parts = payload.split("|")
        if (parts.size == 5 && parts[0] == "YEMGRACE" && parts[1] == "2" && parts[2] == "LAN") {
            runOnRenderThread { emitSignal(SCANNED.name, payload) }
            return
        }
        if (parts.size != 4 || parts[0] != "YEMGRACE" || parts[1] != "WFD" ||
            !parts[2].matches(Regex("([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}")) ||
            parts[3].toIntOrNull() != QR_PORT) {
            fail("El QR no pertenece a una sala YEMG RACING compatible.")
            return
        }
        runOnRenderThread { emitSignal(SCANNED.name, payload) }
        connectByMac(parts[2])
    }

    private fun executeWifiAction(action: String) {
        val wifiManager = manager ?: return fail("Este teléfono no ofrece Wi-Fi Direct.")
        val wifiChannel = channel ?: return fail("No se pudo iniciar el canal Wi-Fi Direct.")
        when {
            action == "host" -> wifiManager.createGroup(wifiChannel, object : WifiP2pManager.ActionListener {
                override fun onSuccess() {
                    if (Build.VERSION.SDK_INT >= 29) requestOwnDeviceAddress()
                    else fail("El QR Wi-Fi Direct requiere Android 10+. En Android 9 usa LAN en la misma Wi-Fi.")
                }
                override fun onFailure(reason: Int) = fail("No se pudo crear el grupo Wi-Fi Direct: $reason")
            })
            action == "discover" -> wifiManager.discoverPeers(wifiChannel, object : WifiP2pManager.ActionListener {
                override fun onSuccess() = Unit
                override fun onFailure(reason: Int) = fail("No se pudo buscar teléfonos: $reason")
            })
            action.startsWith("connect:") -> {
                val mac = action.removePrefix("connect:")
                val config = WifiP2pConfig().apply { deviceAddress = mac }
                wifiManager.connect(wifiChannel, config, object : WifiP2pManager.ActionListener {
                    override fun onSuccess() = Unit
                    override fun onFailure(reason: Int) = fail("No se pudo solicitar Wi-Fi Direct: $reason")
                })
            }
        }
    }

    private fun requestOwnDeviceAddress() {
        if (Build.VERSION.SDK_INT < 29) return
        val wifiManager = manager ?: return
        val wifiChannel = channel ?: return
        wifiManager.requestDeviceInfo(wifiChannel) { device: WifiP2pDevice? ->
            ownDeviceAddress = device?.deviceAddress.orEmpty()
            if (ownDeviceAddress.isBlank() || ownDeviceAddress == "02:00:00:00:00:00") {
                fail("Android no entregó la dirección P2P del anfitrión. Usa LAN en la misma Wi-Fi.")
            } else requestConnectionInfo()
        }
    }

    private fun requestConnectionInfo() {
        val wifiManager = manager ?: return
        val wifiChannel = channel ?: return
        wifiManager.requestConnectionInfo(wifiChannel) { info ->
            if (info == null || !info.groupFormed) return@requestConnectionInfo
            groupOwner = info.isGroupOwner
            val hostIp = info.groupOwnerAddress?.hostAddress.orEmpty()
            if (hostIp.isBlank()) return@requestConnectionInfo
            val role = if (groupOwner) "HOST" else "CLIENT"
            if (lastReadyRole == role && lastReadyIp == hostIp) return@requestConnectionInfo
            lastReadyRole = role
            lastReadyIp = hostIp
            val qr = if (groupOwner && ownDeviceAddress.isNotBlank()) "YEMGRACE|WFD|$ownDeviceAddress|$QR_PORT" else ""
            runOnRenderThread { emitSignal(READY.name, role, hostIp, qr) }
        }
    }

    private fun fail(message: String) {
        Log.w(TAG, message)
        runOnRenderThread { emitSignal(ERROR.name, message) }
    }
}
