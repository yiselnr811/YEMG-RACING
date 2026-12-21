package com.yemg.racing.bridge

import android.Manifest
import android.app.Activity
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.net.wifi.p2p.WifiP2pConfig
import android.net.wifi.p2p.WifiP2pManager
import java.security.SecureRandom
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
        private const val SCAN_REQUEST = 0x0000c0de
        private val READY = SignalInfo("wifi_direct_ready", String::class.java, String::class.java, String::class.java)
        private val SCANNED = SignalInfo("qr_scanned", String::class.java)
        private val ERROR = SignalInfo("bridge_error", String::class.java)
    }

    private var manager: WifiP2pManager? = null
    private var channel: WifiP2pManager.Channel? = null
    private var receiverRegistered = false
    private var scanPending = false
    private var pendingAction = ""
    private var ownGroupName = ""
    private var ownGroupPassphrase = ""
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
        if (!scanPending || requestCode != SCAN_REQUEST) return
        val result = IntentIntegrator.parseActivityResult(requestCode, resultCode, data) ?: return
        scanPending = false
        val payload = result.contents?.trim().orEmpty()
        val parts = payload.split("|")
        if (parts.size == 5 && parts[0] == "YEMGRACE" && parts[1] == "2" && parts[2] == "LAN") {
            runOnRenderThread { emitSignal(SCANNED.name, payload) }
            return
        }
        if (parts.size != 5 || parts[0] != "YEMGRACE" || parts[1] != "WFD2" ||
            !parts[2].matches(Regex("DIRECT-[A-Za-z0-9]{2}[A-Za-z0-9_-]{1,24}")) ||
            parts[3].length !in 8..63 || parts[3].any { it.code !in 33..126 } ||
            parts[4].toIntOrNull() != QR_PORT) {
            fail("El QR no pertenece a una sala YEMG RACING compatible.")
            return
        }
        runOnRenderThread { emitSignal(SCANNED.name, payload) }
        withWifiPermission("connectgroup:${parts[2]}|${parts[3]}")
    }

    private fun executeWifiAction(action: String) {
        val wifiManager = manager ?: return fail("Este teléfono no ofrece Wi-Fi Direct.")
        val wifiChannel = channel ?: return fail("No se pudo iniciar el canal Wi-Fi Direct.")
        when {
            action == "host" -> {
                if (Build.VERSION.SDK_INT < 29) {
                    fail("El QR Wi-Fi Direct seguro requiere Android 10+. Usa LAN en la misma Wi-Fi.")
                    return
                }
                val token = java.util.UUID.randomUUID().toString().replace("-", "").take(12).uppercase()
                ownGroupName = "DIRECT-YE$token"
                ownGroupPassphrase = buildString {
                    val alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789"
                    val random = SecureRandom()
                    repeat(16) { append(alphabet[random.nextInt(alphabet.length)]) }
                }
                val config = android.net.wifi.p2p.WifiP2pConfig.Builder()
                    .setNetworkName(ownGroupName)
                    .setPassphrase(ownGroupPassphrase)
                    .build()
                wifiManager.createGroup(wifiChannel, config, object : WifiP2pManager.ActionListener {
                    override fun onSuccess() {
                        // Ask immediately for the group-owner address. The
                        // connection-changed broadcast remains as a fallback
                        // for Android builds that report the group later.
                        requestConnectionInfo()
                    }
                    override fun onFailure(reason: Int) = fail("No se pudo crear el grupo Wi-Fi Direct: $reason")
                })
            }
            action == "discover" -> wifiManager.discoverPeers(wifiChannel, object : WifiP2pManager.ActionListener {
                override fun onSuccess() = Unit
                override fun onFailure(reason: Int) = fail("No se pudo buscar teléfonos: $reason")
            })
            action.startsWith("connectgroup:") -> {
                val credentials = action.removePrefix("connectgroup:").split("|", limit = 2)
                if (credentials.size != 2) fail("Credenciales Wi-Fi Direct incompletas.")
                else connectToGroup(credentials[0], credentials[1])
            }
            action.startsWith("connect:") -> fail("El QR antiguo basado en MAC ya no es compatible; escanea el QR actualizado.")
        }
    }

    private fun connectToGroup(networkName: String, passphrase: String) {
        if (Build.VERSION.SDK_INT < 29) return fail("Este QR Wi-Fi Direct requiere Android 10 o superior.")
        val wifiManager = manager ?: return fail("Este teléfono no ofrece Wi-Fi Direct.")
        val wifiChannel = channel ?: return fail("No se pudo iniciar el canal Wi-Fi Direct.")
        lastReadyRole = ""
        lastReadyIp = ""
        val config = try {
            WifiP2pConfig.Builder().setNetworkName(networkName).setPassphrase(passphrase).build()
        } catch (e: Exception) {
            fail("Datos Wi-Fi Direct no válidos: ${e.message}")
            return
        }
        wifiManager.connect(wifiChannel, config, object : WifiP2pManager.ActionListener {
            override fun onSuccess() {
                // Request the negotiated group IP as soon as Android accepts
                // the connection request; broadcast callback retries if early.
                requestConnectionInfo()
            }
            override fun onFailure(reason: Int) = fail("No se pudo solicitar el enlace Wi-Fi Direct: $reason")
        })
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
            val qr = if (groupOwner && ownGroupName.isNotBlank() && ownGroupPassphrase.isNotBlank()) "YEMGRACE|WFD2|$ownGroupName|$ownGroupPassphrase|$QR_PORT" else ""
            runOnRenderThread { emitSignal(READY.name, role, hostIp, qr) }
        }
    }

    private fun fail(message: String) {
        Log.w(TAG, message)
        runOnRenderThread { emitSignal(ERROR.name, message) }
    }
}
