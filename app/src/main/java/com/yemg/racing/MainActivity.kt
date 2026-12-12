package com.yemg.racing

import android.app.Activity
import android.os.Bundle
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.view.Gravity
import android.view.View
import android.widget.*
import org.json.JSONArray
import kotlin.math.max
import kotlin.random.Random
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class MainActivity : Activity() {
    private val bg = Color.rgb(8,13,22)
    private val panel = Color.rgb(16,26,41)
    private val mint = Color.rgb(25,230,194)
    private val white = Color.rgb(245,248,252)
    private val muted = Color.rgb(128,144,165)
    private val prefs by lazy { getSharedPreferences("yemg_racing_native", MODE_PRIVATE) }
    private var tab = "PISTA"
    private var track = "NEON CITY"
    private var difficulty = "NORMAL"
    private var selected = 0
    private var credits = 120
    private var prizes = 0
    private var races = 0
    private var dailyRaces = 0
    private var dailyClaimed = false
    private fun todayKey() = SimpleDateFormat("yyyyMMdd", Locale.US).format(Date())
    private var last = "Todavía no has corrido."
    private var history = mutableListOf<String>()
    private data class Vehicle(val name:String,val kind:String,val color:Int,var speed:Int,var accel:Int,var handling:Int,var durability:Int,var level:Int=0,val unlockCost:Int=0,var unlocked:Boolean=true)
    private val cars = mutableListOf(
        Vehicle("YEMG PHANTOM","AUTO",mint,68,62,70,75),
        Vehicle("VOLT R1","MOTO",Color.rgb(255,181,71),74,78,65,54),
        Vehicle("NIGHTFALL GT","AUTO",Color.rgb(155,140,255),78,58,61,80),
        Vehicle("STORM ZX","MOTO",Color.rgb(255,90,125),82,86,73,58),
        Vehicle("YANGWANG U9 X","AUTO",Color.rgb(40,210,255),99,98,88,76,0,180),
        Vehicle("SSC TUATARA","AUTO",Color.rgb(255,75,75),98,96,84,78,0,170),
        Vehicle("BUGATTI SS 300+","AUTO",Color.rgb(40,100,255),97,95,86,82,0,160),
        Vehicle("JESKO ABSOLUT","AUTO",Color.rgb(255,210,40),98,99,91,72,0,190),
        Vehicle("RIMAC NEVERA R","AUTO",Color.rgb(150,90,255),96,100,94,75,0,155),
        Vehicle("MCLAREN SPEEDTAIL","AUTO",Color.rgb(255,130,40),95,94,91,70,0,145),
        Vehicle("KAWASAKI H2R","MOTO",Color.rgb(30,230,90),99,98,80,55,0,140),
        Vehicle("LIGHTNING LS-218","MOTO",Color.rgb(70,190,255),96,100,90,58,0,135),
        Vehicle("BMW M 1000 RR","MOTO",Color.rgb(255,255,255),92,94,96,62,0,110),
        Vehicle("DUCATI PANIGALE V4 R","MOTO",Color.rgb(255,35,35),94,96,94,60,0,125),
        Vehicle("NINJA ZX-10RR","MOTO",Color.rgb(70,220,90),91,92,93,63,0,105)
    )

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.statusBarColor = bg
        window.navigationBarColor = bg
        loadState()
        render()
    }

    private fun loadState() {
        credits = prefs.getInt("credits",120); prizes = prefs.getInt("prizes",0)
        races = prefs.getInt("races",0)
        val day=todayKey()
        if(prefs.getString("missionDay","")!=day) { dailyRaces=0; dailyClaimed=false } else { dailyRaces=prefs.getInt("dailyRaces",0); dailyClaimed=prefs.getBoolean("dailyClaimed",false) }
        selected = prefs.getInt("selected",0).coerceIn(0,cars.lastIndex)
        track = prefs.getString("track","NEON CITY") ?: "NEON CITY"
        difficulty = prefs.getString("difficulty","NORMAL") ?: "NORMAL"
        last = prefs.getString("last","Todavía no has corrido.") ?: ""
        for(i in cars.indices) {
            val p="v$i-"
            cars[i].level=prefs.getInt(p+"level",0); cars[i].unlocked=prefs.getBoolean(p+"unlocked",cars[i].unlocked)
            cars[i].speed=prefs.getInt(p+"speed",cars[i].speed)
            cars[i].accel=prefs.getInt(p+"accel",cars[i].accel)
            cars[i].handling=prefs.getInt(p+"handling",cars[i].handling)
            cars[i].durability=prefs.getInt(p+"durability",cars[i].durability)
        }
        val arr=runCatching { JSONArray(prefs.getString("history","[]")) }.getOrNull() ?: JSONArray()
        history.clear(); for(i in 0 until arr.length()) history.add(arr.optString(i))
    }

    private fun saveState() {
        val e=prefs.edit().putInt("credits",credits).putInt("prizes",prizes).putInt("races",races)
            .putInt("selected",selected).putInt("dailyRaces",dailyRaces).putBoolean("dailyClaimed",dailyClaimed).putString("missionDay",todayKey()).putString("track",track).putString("difficulty",difficulty)
            .putString("last",last)
        cars.forEachIndexed { i,v -> val p="v$i-"; e.putInt(p+"level",v.level).putBoolean(p+"unlocked",v.unlocked).putInt(p+"speed",v.speed).putInt(p+"accel",v.accel).putInt(p+"handling",v.handling).putInt(p+"durability",v.durability) }
        val arr=JSONArray(); history.take(20).forEach { arr.put(it) }; e.putString("history",arr.toString()).apply()
    }

    private fun render() {
        val root=LinearLayout(this).apply { orientation=LinearLayout.VERTICAL; setBackgroundColor(bg) }
        val header=LinearLayout(this).apply { orientation=LinearLayout.HORIZONTAL; gravity=Gravity.CENTER_VERTICAL; setPadding(dp(20),dp(16),dp(20),dp(16)) }
        val brand=column(); brand.addView(text("YEMG RACING",22,white,true)); brand.addView(text("RACE  ·  UPGRADE  ·  DOMINATE",9,muted,true))
        header.addView(brand,LinearLayout.LayoutParams(0,-2,1f)); header.addView(text("● OFFLINE",10,mint,true))
        root.addView(header)
        val scroll=ScrollView(this); val body=LinearLayout(this).apply { orientation=LinearLayout.VERTICAL; setPadding(dp(16),dp(10),dp(16),dp(22)) }
        scroll.addView(body); root.addView(scroll,LinearLayout.LayoutParams(-1,0,1f))
        when(tab) {
            "PISTA" -> pista(body)
            "GARAJE" -> garage(body)
            "WALLET" -> wallet(body)
            else -> profile(body)
        }
        val nav=LinearLayout(this).apply { orientation=LinearLayout.HORIZONTAL; setPadding(dp(6),dp(7),dp(6),dp(7)); setBackgroundColor(Color.rgb(12,20,32)) }
        listOf("PISTA","GARAJE","WALLET","PERFIL").forEach { name ->
            val b=Button(this).apply { text=name; textSize=10f; isAllCaps=false; setTextColor(if(tab==name)mint else muted); setBackgroundColor(Color.TRANSPARENT); setOnClickListener { tab=name; render() } }
            nav.addView(b,LinearLayout.LayoutParams(0,dp(54),1f))
        }
        root.addView(nav); setContentView(root)
    }

    private fun pista(body:LinearLayout) {
        body.addView(text("TEMPORADA 01 / CIRCUITO DE PRUEBA",10,mint,true))
        body.addView(text("DOMINA LA PISTA.",28,white,true))
        panel(body) {
            addView(text("CIRCUITO",11,white,true))
            choices(this,listOf("NEON CITY","DESERT RUN","COASTLINE"),track) { track=it; saveState(); render() }
            addView(text("DIFICULTAD",11,white,true),spaced())
            choices(this,listOf("ROOKIE","NORMAL","PRO"),difficulty) { difficulty=it; saveState(); render() }
        }
        val v=cars[selected]
        panel(body) {
            addView(text("VEHÍCULO SELECCIONADO · NIVEL ${v.level}/5",10,muted,true))
            addView(Vehicle3DView(this@MainActivity, v.kind=="MOTO",v.color).apply { layoutParams=LinearLayout.LayoutParams(-1,dp(240)) })
            addView(text(v.name,20,white,true).apply { gravity=Gravity.CENTER })
            addView(text("${v.kind} / CLASE A",10,muted,true).apply { gravity=Gravity.CENTER })
            stats(this,v)
            addView(action("▶  CARRERA OFFLINE CONTRA LA MÁQUINA",mint) { startRaceTest() },spaced())
            addView(action("JUGAR CON OTRO TELÉFONO · QR WI-FI",white) { startActivity(android.content.Intent(this@MainActivity, WiFiDirectActivity::class.java)) },spaced())
            addView(text("$track · $difficulty · Carrera offline de demostración",10,muted,false).apply { gravity=Gravity.CENTER })
        }
        panel(body) {
            addView(text("RESUMEN DEL PILOTO",11,white,true))
            addView(text("Carreras: $races       Premios simulados: $prizes YRT",15,mint,true))
            addView(text(last,12,muted,false))
            addView(text("MISIÓN DIARIA · Completa 3 carreras · $dailyRaces/3 · Premio 60 YRT demo",12,white,true),spaced())
            addView(action(if(dailyClaimed) "✓ PREMIO DIARIO RECLAMADO" else "RECLAMAR PREMIO DIARIO · 60 YRT",if(dailyClaimed) muted else mint) { claimDailyMission() },spaced())
        }
    }

    private fun garage(body:LinearLayout) {
        body.addView(text("TU COLECCIÓN",10,mint,true)); body.addView(text("EL GARAJE.",28,white,true)); body.addView(text("Autos y motos de alto rendimiento. Desbloqueo con YRT de prueba.",11,muted,false))
        cars.forEachIndexed { i,v ->
            panel(body) {
                addView(text("${v.name} · ${v.kind} · ${if(v.unlocked) "DESBLOQUEADO" else "BLOQUEADO"}",12,if(v.unlocked) white else muted,true))
                stats(this,v)
                if(v.unlocked) addView(action("${if(i==selected) "✓ SELECCIONADO · " else "ELEGIR · "}${v.name}",if(i==selected)mint else white) { selected=i; saveState(); render() })
                else addView(action("🔒 DESBLOQUEAR · ${v.unlockCost} YRT",mint) { unlockVehicle(i) })
            }
        }
        panel(body) {
            addView(text("MEJORA SELECCIONADA · 40 YRT",11,white,true))
            addView(action("⬆  MEJORAR ${cars[selected].name}",mint) { upgrade() })
            addView(text("Mejoras hasta nivel 5. Los créditos son solo de demostración.",10,muted,false))
        }
    }

    private fun wallet(body:LinearLayout) {
        body.addView(text("ECONOMÍA DE PRUEBA",10,mint,true)); body.addView(text("TU WALLET.",28,white,true))
        panel(body) {
            addView(text("CRÉDITOS DE DEMOSTRACIÓN",10,muted,true))
            addView(text("$credits YRT",32,mint,true))
            addView(text("Créditos internos no retirables y sin valor monetario.",11,muted,false))
        }
        panel(body) {
            addView(text("PREMIOS SIMULADOS",10,muted,true)); addView(text("$prizes YRT",30,white,true))
            addView(text("Registro separado. No son fondos reales.",11,muted,false))
        }
        body.addView(action("COMPRAR CRÉDITOS · DESACTIVADO",muted) { toast("Compras USDT/USDC desactivadas en esta APK de prueba.") })
        body.addView(text("MOVIMIENTOS",12,white,true),spaced())
        history.forEach { body.addView(text(it,12,muted,false),spaced()) }
    }

    private fun profile(body:LinearLayout) {
        body.addView(text("PANEL DEL JUGADOR",10,mint,true)); body.addView(text("PILOTO YEMG.",28,white,true))
        panel(body) {
            addView(text("RACER #0001",20,white,true))
            addView(action("📡  CONECTAR TELÉFONOS POR WI-FI DIRECT",mint) { startActivity(android.content.Intent(this@MainActivity, WiFiDirectActivity::class.java)) },spaced())
            addView(text("Carreras: $races     Vehículos desbloqueados: ${cars.count { it.unlocked }} / ${cars.size}",13,muted,false))
            addView(text("""Juego offline: activo
Guardado local: activo
Wi-Fi Direct: canal de datos TCP disponible
USDT / USDC: desactivado
Retiros y oráculo: desactivados""",13,white,false))
        }
        panel(body) {
            addView(text("HISTORIAL DE CARRERAS",12,white,true))
            if(history.isEmpty()) addView(text("Completa tu primera carrera.",12,muted,false))
            else history.forEach { addView(text(it,12,muted,false),spaced()) }
        }
    }

    private fun startRaceTest() {
        val v=cars[selected]
        startActivityForResult(android.content.Intent(this, RacingActivity::class.java).apply {
            putExtra("track",track); putExtra("vehicle",v.name); putExtra("motorcycle",v.kind=="MOTO"); putExtra("difficulty",difficulty); putExtra("offlineAI",true)
        },410)
    }

    @Deprecated("Legacy activity result used for the native race flow")
    override fun onActivityResult(requestCode:Int,resultCode:Int,data:android.content.Intent?) {
        super.onActivityResult(requestCode,resultCode,data)
        if(requestCode==410 && resultCode==Activity.RESULT_OK && data?.getBooleanExtra("raceFinished",false)==true) {
            val won=data.getBooleanExtra("raceWin",false)
            val reward=data.getIntExtra("raceReward",0)
            val raceVehicle=data.getStringExtra("raceVehicle") ?: cars[selected].name
            val raceTrack=data.getStringExtra("raceTrack") ?: track
            val raceDifficulty=data.getStringExtra("raceDifficulty") ?: difficulty
            races++; dailyRaces++; credits+=reward; prizes+=reward
            last="CARRERA ${if(won) "GANADA" else "PERDIDA"} · +$reward YRT DEMO"
            history.add(0,"$raceVehicle · $raceTrack · $raceDifficulty · ${if(won) "VICTORIA" else "DERROTA"} · +$reward YRT")
            if(history.size>20) history=history.take(20).toMutableList()
            saveState(); render()
            toast("Resultado guardado. +$reward YRT de demostración.")
        }
    }

    private fun runRace() {
        val v=cars[selected]
        val rating=v.speed*.34+v.accel*.28+v.handling*.25+v.durability*.13
        val trackBonus=when(track) { "DESERT RUN"->v.durability*.06; "COASTLINE"->v.handling*.07; else->v.accel*.06 }
        val diff=when(difficulty) { "PRO"->-12.0; "ROOKIE"->10.0; else->0.0 }
        val score=(rating+72*.18+trackBonus+diff+Random.nextDouble(0.0,18.0)).toInt()
        val pos=when { score>91->1; score>77->2; score>62->3; else->4 }
        val reward=when(pos) { 1->50; 2->30; 3->20; else->0 }
        val duration=42+Random.nextInt(28)
        races++; prizes+=reward
        last="RESULTADO: PUESTO #$pos  ·  $score PTS  ·  $duration s  ·  +$reward YRT"
        history.add(0,"${cars[selected].name} · $track · $difficulty · #$pos · $score pts · $reward YRT")
        if(history.size>20) history=history.take(20).toMutableList()
        saveState(); render()
        android.app.AlertDialog.Builder(this).setTitle(if(pos==1) "¡VICTORIA!" else "CARRERA FINALIZADA")
            .setMessage("Puesto #$pos\nPuntuación: $score\nPremio de demostración: $reward YRT")
            .setPositiveButton("CONTINUAR",null).show()
    }

    private fun claimDailyMission() {
        if(dailyClaimed) { toast("Premio diario ya reclamado."); return }
        if(dailyRaces<3) { toast("Completa ${3-dailyRaces} carrera(s) más hoy."); return }
        dailyClaimed=true; credits+=60; prizes+=60
        history.add(0,"MISIÓN DIARIA · 3 carreras · +60 YRT demo")
        saveState(); render(); toast("Premio diario añadido: 60 YRT demo.")
    }

    private fun unlockVehicle(index:Int) {
        val v=cars[index]
        if(v.unlocked) { selected=index; saveState(); render(); return }
        if(credits<v.unlockCost) { toast("Faltan ${v.unlockCost-credits} YRT de prueba."); return }
        credits-=v.unlockCost
        v.unlocked=true
        selected=index
        history.add(0,"DESBLOQUEO · ${v.name} · -${v.unlockCost} YRT")
        saveState(); render()
        toast("${v.name} desbloqueado con créditos simulados.")
    }

    private fun upgrade() {
        val v=cars[selected]
        if(v.level>=5) { toast("Este vehículo ya alcanzó el nivel máximo."); return }
        if(credits<40) { toast("Necesitas 40 YRT de demostración."); return }
        credits-=40; v.level++; v.speed=minOf(100,v.speed+3); v.accel=minOf(100,v.accel+3)
        v.handling=minOf(100,v.handling+2); v.durability=minOf(100,v.durability+2)
        saveState(); render(); toast("Vehículo mejorado al nivel ${v.level}.")
    }

    private fun stats(parent:LinearLayout,v:Vehicle) {
        val row=LinearLayout(this).apply { orientation=LinearLayout.HORIZONTAL }
        listOf("VEL" to v.speed,"ACC" to v.accel,"MAN" to v.handling,"RES" to v.durability).forEach { (k,n) ->
            val box=column(); box.addView(text(k,9,muted,true)); box.addView(text("$n",17,white,true))
            row.addView(box,LinearLayout.LayoutParams(0,-2,1f))
        }
        parent.addView(row,spaced())
    }

    private fun choices(parent:LinearLayout,items:List<String>,current:String,onPick:(String)->Unit) {
        val row=LinearLayout(this).apply { orientation=LinearLayout.HORIZONTAL }
        items.forEach { item ->
            val b=Button(this).apply { text=item; textSize=9f; isAllCaps=false; setTextColor(if(item==current)mint else muted); setBackgroundColor(if(item==current)Color.rgb(19,42,43) else Color.rgb(23,37,56)); setOnClickListener { onPick(item) } }
            val lp=LinearLayout.LayoutParams(0,dp(48),1f); lp.setMargins(dp(2),dp(5),dp(2),dp(5)); row.addView(b,lp)
        }
        parent.addView(row)
    }

    private fun panel(parent:LinearLayout,build:LinearLayout.()->Unit) {
        val box=LinearLayout(this).apply { orientation=LinearLayout.VERTICAL; setPadding(dp(15),dp(15),dp(15),dp(15)); background=shape(panel,Color.rgb(36,50,71),16); build() }
        val lp=LinearLayout.LayoutParams(-1,-2); lp.setMargins(0,dp(8),0,dp(8)); parent.addView(box,lp)
    }
    private fun action(label:String,color:Int,onClick:()->Unit)=Button(this).apply {
        text=label; textSize=12f; isAllCaps=false; setTextColor(if(color==mint) bg else color)
        setBackground(shape(if(color==mint) mint else Color.rgb(23,40,58),Color.TRANSPARENT,12))
        setPadding(dp(12),dp(12),dp(12),dp(12)); setOnClickListener { onClick() }
    }
    private fun text(value:String,size:Int,color:Int,bold:Boolean)=TextView(this).apply {
        text=value; textSize=size.toFloat(); setTextColor(color); if(bold) typeface=Typeface.DEFAULT_BOLD
        setPadding(0,5,0,5)
    }
    private fun column()=LinearLayout(this).apply { orientation=LinearLayout.VERTICAL }
    private fun spaced()=LinearLayout.LayoutParams(-1,-2).apply { topMargin=dp(9) }
    private fun shape(color:Int,stroke:Int,radius:Int)=GradientDrawable().apply {
        setColor(color); cornerRadius=radius.toFloat(); if(stroke!=Color.TRANSPARENT) setStroke(1,stroke)
    }
    private fun dp(value:Int):Int=(value*resources.displayMetrics.density).toInt()
    private fun toast(s:String)=Toast.makeText(this,s,Toast.LENGTH_SHORT).show()
}
