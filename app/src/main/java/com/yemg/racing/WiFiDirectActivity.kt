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
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView

class WiFiDirectActivity : Activity() {
    private lateinit var manager:WifiP2pManager
    private lateinit var channel:WifiP2pManager.Channel
    private lateinit var status:TextView
    private lateinit var peersBox:LinearLayout
    private var peers=emptyList<android.net.wifi.p2p.WifiP2pDevice>()
    private val perms=if(Build.VERSION.SDK_INT>=33) arrayOf(Manifest.permission.NEARBY_WIFI_DEVICES) else arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)
    private val receiver=object:BroadcastReceiver() {
        override fun onReceive(context:Context?,intent:android.content.Intent?) {
            when(intent?.action) {
                WifiP2pManager.WIFI_P2P_STATE_CHANGED_ACTION -> status.text="Wi-Fi Direct "+if(intent.getIntExtra(WifiP2pManager.EXTRA_WIFI_STATE,-1)==WifiP2pManager.WIFI_P2P_STATE_ENABLED) "activado" else "apagado"
                WifiP2pManager.WIFI_P2P_PEERS_CHANGED_ACTION -> if(hasPermission()) manager.requestPeers(channel) { list -> peers=list.deviceList.toList(); renderPeers(); status.text="Encontrados: ${peers.size}. Selecciona un teléfono." }
                WifiP2pManager.WIFI_P2P_CONNECTION_CHANGED_ACTION -> if(hasPermission()) manager.requestConnectionInfo(channel) { info -> status.text=if(info.groupFormed) "Conexión directa creada. Host=${info.isGroupOwner}; IP=${info.groupOwnerAddress?.hostAddress ?: "n/d"}" else "No conectado. Busca y enlaza un dispositivo." }
            }
        }
    }
    override fun onCreate(savedInstanceState:Bundle?) {
        super.onCreate(savedInstanceState); manager=getSystemService(Context.WIFI_P2P_SERVICE) as WifiP2pManager; channel=manager.initialize(this,mainLooper,null)
        val root=LinearLayout(this).apply { orientation=LinearLayout.VERTICAL; setPadding(24,20,24,20); setBackgroundColor(0xFF080D16.toInt()) }
        root.addView(TextView(this).apply { text="YEMG RACING · WI-FI DIRECT"; textSize=21f; setTextColor(0xFF19E6C2.toInt()) })
        status=TextView(this).apply { text="Permite Wi-Fi Direct y busca teléfonos."; textSize=15f; setTextColor(0xFFF5F8FC.toInt()); setPadding(0,18,0,18) }; root.addView(status)
        root.addView(Button(this).apply { text="BUSCAR TELÉFONOS"; setOnClickListener { discover() } })
        root.addView(Button(this).apply { text="VOLVER"; setOnClickListener { finish() } })
        val scroll=ScrollView(this); peersBox=LinearLayout(this).apply { orientation=LinearLayout.VERTICAL }; scroll.addView(peersBox); root.addView(scroll,LinearLayout.LayoutParams(-1,0,1f)); setContentView(root)
    }
    override fun onResume() {
        super.onResume(); val filter=IntentFilter().apply { addAction(WifiP2pManager.WIFI_P2P_STATE_CHANGED_ACTION); addAction(WifiP2pManager.WIFI_P2P_PEERS_CHANGED_ACTION); addAction(WifiP2pManager.WIFI_P2P_CONNECTION_CHANGED_ACTION) }
        if(Build.VERSION.SDK_INT>=33) registerReceiver(receiver,filter,Context.RECEIVER_EXPORTED) else registerReceiver(receiver,filter)
        if(!hasPermission()) requestPermissions(perms,77)
    }
    override fun onPause() { super.onPause(); runCatching { unregisterReceiver(receiver) } }
    private fun hasPermission()=perms.all { checkSelfPermission(it)==PackageManager.PERMISSION_GRANTED }
    private fun discover() {
        if(!hasPermission()) { requestPermissions(perms,77); return }
        manager.discoverPeers(channel,object:WifiP2pManager.ActionListener {
            override fun onSuccess() { status.text="Escaneo iniciado. Ambos teléfonos necesitan Wi-Fi encendido." }
            override fun onFailure(reason:Int) { status.text="Error buscando peers: código $reason. Reintenta." }
        })
    }
    private fun renderPeers() {
        peersBox.removeAllViews(); peers.forEach { device -> peersBox.addView(Button(this).apply { text="${device.deviceName.ifBlank { "Android" }} · ${device.deviceAddress}"; setOnClickListener { connect(device) } }) }
    }
    private fun connect(device:android.net.wifi.p2p.WifiP2pDevice) {
        if(!hasPermission()) { requestPermissions(perms,77); return }
        val cfg=android.net.wifi.p2p.WifiP2pConfig().apply { deviceAddress=device.deviceAddress }; status.text="Solicitando conexión a ${device.deviceName}…"
        manager.connect(channel,cfg,object:WifiP2pManager.ActionListener {
            override fun onSuccess() { status.text="Solicitud enviada. Confirma en el otro teléfono." }
            override fun onFailure(reason:Int) { status.text="Enlace fallido (código $reason). Reintenta." }
        })
    }
}
