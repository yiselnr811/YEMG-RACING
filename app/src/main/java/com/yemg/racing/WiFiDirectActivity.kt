package com.yemg.racing

import android.Manifest
import android.app.Activity
import android.content.BroadcastReceiver
import android.content.Context
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.net.wifi.p2p.WifiP2pManager
import android.os.Build
import android.os.Bundle
import android.view.Gravity
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import java.io.BufferedReader
import java.io.InputStreamReader
import java.io.PrintWriter
import java.net.ServerSocket
import java.net.Socket
import kotlin.concurrent.thread

class WiFiDirectActivity : Activity() {
    companion object { private const val PORT = 8988 }
    private lateinit var manager: WifiP2pManager
    private lateinit var channel: WifiP2pManager.Channel
    private lateinit var status: TextView
    private lateinit var localHud: TextView
    private lateinit var peerHud: TextView
    private lateinit var feed: TextView
    private lateinit var peersBox: LinearLayout
    private var peers = emptyList<android.net.wifi.p2p.WifiP2pDevice>()
    @Volatile private var dataSocket: Socket? = null
    @Volatile private var writer: PrintWriter? = null
    @Volatile private var serverStarted = false
    @Volatile private var isHost = false
    @Volatile private var raceStarted = false
    private var localPosition = 0
    private var localThrottle = 0
    private var localSteer = 0
    @Volatile private var remotePosition = 0
    @Volatile private var remoteThrottle = 0
    @Volatile private var remoteSteer = 0
    private val permissions = if (Build.VERSION.SDK_INT >= 33) arrayOf(Manifest.permission.NEARBY_WIFI_DEVICES) else arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)

    private val receiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: android.content.Intent?) {
            when (intent?.action) {
                WifiP2pManager.WIFI_P2P_STATE_CHANGED_ACTION -> status.text =
                    "Wi-Fi Direct " + if (intent.getIntExtra(WifiP2pManager.EXTRA_WIFI_STATE, -1) == WifiP2pManager.WIFI_P2P_STATE_ENABLED) "activado" else "apagado"
                WifiP2pManager.WIFI_P2P_PEERS_CHANGED_ACTION -> if (hasPermission()) manager.requestPeers(channel) { list ->
                    peers = list.deviceList.toList()
                    renderPeers()
                    status.text = "Teléfonos encontrados: ${peers.size}. Selecciona uno."
                }
                WifiP2pManager.WIFI_P2P_CONNECTION_CHANGED_ACTION -> if (hasPermission()) manager.requestConnectionInfo(channel) { info ->
                    if (info.groupFormed) {
                        isHost = info.isGroupOwner
                        status.text = "Wi-Fi Direct enlazado. ${if (isHost) "Este teléfono es HOST" else "Este teléfono es CLIENTE"}. IP host: ${info.groupOwnerAddress?.hostAddress ?: "—"}"
                        openDataChannel(isHost, info.groupOwnerAddress?.hostAddress)
                    } else status.text = "Sin enlace Wi-Fi Direct. Busca un teléfono y conecta."
                }
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        manager = getSystemService(Context.WIFI_P2P_SERVICE) as WifiP2pManager
        channel = manager.initialize(this, mainLooper, null)
        val root = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setPadding(dp(20),dp(16),dp(20),dp(16)); setBackgroundColor(0xFF080D16.toInt()) }
        root.addView(TextView(this).apply { text="YEMG RACING · MULTIJUGADOR DIRECTO"; textSize=20f; setTextColor(0xFF19E6C2.toInt()) })
        status = TextView(this).apply { text="Conecta dos teléfonos usando Wi-Fi Direct."; textSize=14f; setTextColor(0xFFF5F8FC.toInt()); setPadding(0,dp(12),0,dp(12)) }
        root.addView(status)
        localHud = TextView(this).apply { text="TÚ · posición 0 · acelerador 0%"; textSize=13f; setTextColor(0xFF19E6C2.toInt()); setPadding(0,dp(4),0,dp(4)) }
        peerHud = TextView(this).apply { text="OTRO TELÉFONO · esperando paquetes"; textSize=13f; setTextColor(0xFFFFB64D.toInt()); setPadding(0,dp(4),0,dp(10)) }
        root.addView(localHud); root.addView(peerHud)
        root.addView(Button(this).apply { text="BUSCAR TELÉFONOS"; setOnClickListener { discover() } })
        root.addView(Button(this).apply { text="INICIAR / SINCRONIZAR CARRERA"; setOnClickListener {
            raceStarted = true; localPosition = 0; refreshRaceHud(); sendMessage("RACE_START|track=NEON_CITY|timestamp=${System.currentTimeMillis()}"); append("Carrera iniciada: paquete RACE_START enviado.")
        } })
        val controls = LinearLayout(this).apply { orientation=LinearLayout.HORIZONTAL; gravity=Gravity.CENTER }
        controls.addView(Button(this).apply { text="ACELERAR"; setOnClickListener { localThrottle=(localThrottle+25).coerceAtMost(100); if(raceStarted) localPosition=(localPosition+maxOf(1,localThrottle/25)).coerceAtMost(100); refreshRaceHud(); sendMessage("CONTROL|throttle=$localThrottle|steer=$localSteer|position=$localPosition"); append("Control enviado: acelerador $localThrottle%.") } })
        controls.addView(Button(this).apply { text="IZQUIERDA"; setOnClickListener { localSteer=(-1); refreshRaceHud(); sendMessage("CONTROL|throttle=$localThrottle|steer=$localSteer|position=$localPosition"); append("Control enviado: dirección izquierda.") } })
        controls.addView(Button(this).apply { text="DERECHA"; setOnClickListener { localSteer=1; refreshRaceHud(); sendMessage("CONTROL|throttle=$localThrottle|steer=$localSteer|position=$localPosition"); append("Control enviado: dirección derecha.") } })
        root.addView(controls)
        root.addView(Button(this).apply { text="ABRIR CARRERA EN RED"; setOnClickListener { startActivity(android.content.Intent(this@WiFiDirectActivity, RacingActivity::class.java).apply { putExtra("track","NEON CITY"); putExtra("vehicle","YEMG PHANTOM") }) } })\n        root.addView(Button(this).apply { text="VOLVER AL JUEGO"; setOnClickListener { finish() } })
        val scroll=ScrollView(this)
        val content=LinearLayout(this).apply { orientation=LinearLayout.VERTICAL }
        peersBox=LinearLayout(this).apply { orientation=LinearLayout.VERTICAL }
        content.addView(peersBox)
        feed=TextView(this).apply { text="Registro de datos de carrera\n"; textSize=12f; setTextColor(0xFFB9C8DA.toInt()); setPadding(0,dp(12),0,dp(12)) }
        content.addView(feed); scroll.addView(content); root.addView(scroll,LinearLayout.LayoutParams(-1,0,1f))
        setContentView(root)
    }

    override fun onResume() {
        super.onResume()
        val filter=IntentFilter().apply {
            addAction(WifiP2pManager.WIFI_P2P_STATE_CHANGED_ACTION)
            addAction(WifiP2pManager.WIFI_P2P_PEERS_CHANGED_ACTION)
            addAction(WifiP2pManager.WIFI_P2P_CONNECTION_CHANGED_ACTION)
        }
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(receiver,filter,Context.RECEIVER_EXPORTED) else registerReceiver(receiver,filter)
        if (!hasPermission()) requestPermissions(permissions,77)
    }
    override fun onPause() { super.onPause(); runCatching { unregisterReceiver(receiver) } }
    override fun onDestroy() { super.onDestroy(); closeDataChannel() }

    private fun hasPermission() = permissions.all { checkSelfPermission(it)==PackageManager.PERMISSION_GRANTED }
    private fun discover() {
        if (!hasPermission()) { requestPermissions(permissions,77); return }
        manager.discoverPeers(channel,object:WifiP2pManager.ActionListener {
            override fun onSuccess() { status.text="Búsqueda activa. Ambos teléfonos deben activar Wi-Fi." }
            override fun onFailure(reason:Int) { status.text="No se pudo escanear (código $reason). Reintenta." }
        })
    }
    private fun renderPeers() {
        peersBox.removeAllViews()
        peers.forEach { device -> peersBox.addView(Button(this).apply {
            text="${device.deviceName.ifBlank { "Android" }} · ${device.deviceAddress}"
            setOnClickListener { connect(device) }
        }) }
    }
    private fun connect(device:android.net.wifi.p2p.WifiP2pDevice) {
        if (!hasPermission()) { requestPermissions(permissions,77); return }
        val cfg=android.net.wifi.p2p.WifiP2pConfig().apply { deviceAddress=device.deviceAddress }
        status.text="Solicitando enlace con ${device.deviceName}…"
        manager.connect(channel,cfg,object:WifiP2pManager.ActionListener {
            override fun onSuccess() { status.text="Solicitud enviada; acepta la conexión en el otro teléfono." }
            override fun onFailure(reason:Int) { status.text="Conexión fallida (código $reason)." }
        })
    }

    private fun openDataChannel(host:Boolean, hostIp:String?) {
        if (dataSocket?.isConnected == true) return
        if (host) {
            if (serverStarted) return
            serverStarted=true
            thread(name="yemg-race-server") {
                try {
                    val server=ServerSocket(PORT)
                    append("Host TCP escuchando en puerto $PORT.")
                    val socket=server.accept()
                    attachSocket(socket)
                    server.close()
                } catch (e:Exception) { append("Servidor TCP: ${e.message ?: "error"}"); serverStarted=false }
            }
        } else {
            if (hostIp.isNullOrBlank()) { append("IP del host no disponible."); return }
            thread(name="yemg-race-client") {
                try { attachSocket(Socket(hostIp,PORT)) }
                catch (e:Exception) { append("Cliente TCP: ${e.message ?: "error"}") }
            }
        }
    }
    private fun attachSocket(socket:Socket) {
        dataSocket=socket
        writer=PrintWriter(socket.getOutputStream(),true)\n        RaceNetwork.attach(socket,writer!!)
        runOnUiThread { status.text = status.text.toString() + "\nCanal TCP de datos de carrera conectado." }
        append("Socket TCP establecido. Comienza el intercambio de paquetes.")
        thread(name="yemg-race-reader") {
            try {
                val reader=BufferedReader(InputStreamReader(socket.getInputStream()))
                while(true) {
                    val line=reader.readLine() ?: break
                    runOnUiThread { append("RECIBIDO ← $line") }
                    when {
                        line.startsWith("RACE_START|") -> { raceStarted=true; runOnUiThread { peerHud.text="OTRO TELÉFONO · carrera sincronizada (RACE_START)" } }
                        line.startsWith("CONTROL|") -> {
                            val fields=line.split("|").drop(1).mapNotNull { part -> val kv=part.split("=",limit=2); if(kv.size==2) kv[0] to kv[1] else null }.toMap()
                            remotePosition=fields["position"]?.toIntOrNull() ?: 0
                            remoteThrottle=fields["throttle"]?.toIntOrNull() ?: 0
                            remoteSteer=fields["steer"]?.toIntOrNull() ?: 0
                            runOnUiThread { refreshRaceHud() }
                        }
                    }
                }
            } catch (e:Exception) { append("Lectura TCP cerrada: ${e.message ?: "fin"}") }
            finally { RaceNetwork.detach(socket); runOnUiThread { status.text="Canal de datos desconectado." }; dataSocket=null; writer=null }
        }
    }
    private fun refreshRaceHud() {
        if(::localHud.isInitialized) localHud.text="TÚ · posición $localPosition · acelerador $localThrottle% · dirección $localSteer"
        if(::peerHud.isInitialized) peerHud.text="OTRO TELÉFONO · posición $remotePosition · acelerador $remoteThrottle% · dirección $remoteSteer"
    }

    private fun sendMessage(message:String) {
        val out=writer
        if(out==null) { append("No se envió: conecta Wi-Fi Direct y espera canal TCP."); return }
        thread(name="yemg-race-send") {
            out.println(message)
            if(out.checkError()) append("Error al transmitir paquete.")
            else append("ENVIADO → $message")
        }
    }
    private fun append(message:String) {
        runOnUiThread { if(::feed.isInitialized) feed.append(message+"\n") }
    }
    private fun dp(value:Int):Int=(value*resources.displayMetrics.density).toInt()
    private fun closeDataChannel() { runCatching { dataSocket?.close() }; dataSocket=null; writer=null }
}
