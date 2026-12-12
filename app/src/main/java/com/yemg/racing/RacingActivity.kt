package com.yemg.racing

import android.app.Activity
import android.app.AlertDialog
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import kotlin.math.max
import kotlin.math.min

class RacingActivity : Activity() {
    private val handler = Handler(Looper.getMainLooper())
    private lateinit var gameView: RaceCanvas
    private lateinit var hud: TextView
    private var throttle = 0f
    private var nitro = 100f
    private var nitroHeld = false
    private var steer = 0f
    private var speed = 0f
    private var distance = 0f
    private var rivalDistance = 0f
    private var peerProgress = 0f
    private var peerSteer = 0f
    private var peerHasState = false
    private var lastNetworkSend = 0L
    private var finished = false
    private var lastTick = 0L
    private val track by lazy { intent.getStringExtra("track") ?: "NEON CITY" }
    private val vehicle by lazy { intent.getStringExtra("vehicle") ?: "YEMG PHANTOM" }
    private val bike by lazy { intent.getBooleanExtra("motorcycle", false) }
    private val difficulty by lazy { intent.getStringExtra("difficulty") ?: "NORMAL" }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.statusBarColor = Color.rgb(8,13,22)
        window.navigationBarColor = Color.rgb(8,13,22)
        val root=LinearLayout(this).apply { orientation=LinearLayout.VERTICAL; setPadding(dp(12),dp(8),dp(12),dp(10)); setBackgroundColor(Color.rgb(8,13,22)) }
        val header=LinearLayout(this).apply { orientation=LinearLayout.HORIZONTAL; gravity=Gravity.CENTER_VERTICAL }
        val title=TextView(this).apply { text="YEMG RACING · TEST"; textSize=18f; setTextColor(Color.rgb(25,230,194)); setPadding(dp(4),dp(8),dp(4),dp(8)) }
        header.addView(title,LinearLayout.LayoutParams(0,-2,1f))
        header.addView(Button(this).apply { text="SALIR"; setOnClickListener { finish() } })
        root.addView(header)
        hud=TextView(this).apply { text="VELOCIDAD 0 · PROGRESO 0%"; textSize=14f; setTextColor(Color.WHITE); gravity=Gravity.CENTER; setPadding(dp(4),dp(8),dp(4),dp(8)) }
        root.addView(hud)
        gameView=RaceCanvas()
        root.addView(gameView,LinearLayout.LayoutParams(-1,0,1f))
        root.addView(TextView(this).apply { text="$track · $vehicle · ${if(bike) "MOTO" else "AUTO"} · IA $difficulty"; textSize=11f; setTextColor(Color.rgb(128,144,165)); gravity=Gravity.CENTER; setPadding(0,dp(6),0,dp(6)) })
        val controls=LinearLayout(this).apply { orientation=LinearLayout.HORIZONTAL; gravity=Gravity.CENTER; weightSum=4f }
        controls.addView(steerButton("◀",-1f),LinearLayout.LayoutParams(0,dp(60),1f))
        controls.addView(throttleButton("FRENO",false),LinearLayout.LayoutParams(0,dp(60),1f))
        controls.addView(throttleButton("ACELERAR",true),LinearLayout.LayoutParams(0,dp(60),1f))
        controls.addView(steerButton("▶",1f),LinearLayout.LayoutParams(0,dp(60),1f))
        controls.addView(nitroButton(),LinearLayout.LayoutParams(0,dp(60),1f))
        root.addView(controls)
        setContentView(root)
        RaceNetwork.listener = { packet -> runOnUiThread { handlePeerPacket(packet) } }
        RaceNetwork.send("RACE_START|track=$track|timestamp=${System.currentTimeMillis()}")
        lastTick=System.currentTimeMillis()
        handler.post(tick)
    }

    private fun throttleButton(label:String,accelerate:Boolean)=Button(this).apply {
        text=label; textSize=10f; isAllCaps=false
        setOnTouchListener { _,event ->
            when(event.action) {
                MotionEvent.ACTION_DOWN -> { throttle=if(accelerate) 1f else -0.55f; true }
                MotionEvent.ACTION_UP,MotionEvent.ACTION_CANCEL -> { throttle=0f; true }
                else -> true
            }
        }
    }
    private fun steerButton(label:String,value:Float)=Button(this).apply {
        text=label; textSize=20f
        setOnTouchListener { _,event ->
            when(event.action) {
                MotionEvent.ACTION_DOWN -> { steer=value; true }
                MotionEvent.ACTION_UP,MotionEvent.ACTION_CANCEL -> { steer=0f; true }
                else -> true
            }
        }
    }

    private fun nitroButton()=Button(this).apply {
        text="NITRO"; textSize=10f; isAllCaps=false
        setOnTouchListener { _,event ->
            when(event.action) {
                MotionEvent.ACTION_DOWN -> { nitroHeld=true; true }
                MotionEvent.ACTION_UP,MotionEvent.ACTION_CANCEL -> { nitroHeld=false; true }
                else -> true
            }
        }
    }

    private val tick=object:Runnable {
        override fun run() {
            if(finished) return
            val now=System.currentTimeMillis()
            val dt=((now-lastTick).coerceIn(1,100))/1000f
            lastTick=now
            val boost=nitroHeld && nitro>0f && throttle>0f
            if(boost) nitro=max(0f,nitro-34f*dt) else nitro=min(100f,nitro+12f*dt)
            speed=when { throttle>0 -> min(if(boost) 235f else 180f,speed+(if(boost) 155f else 95f)*dt); throttle<0 -> max(0f,speed-150f*dt); else -> max(0f,speed-28f*dt) }
            if(kotlin.math.abs(steer)>0.85f) speed=max(0f,speed-22f*dt)
            distance=(distance+(speed/180f)*dt*0.16f).coerceAtMost(1f)
            val aiPace=when(difficulty) { "ROOKIE"->0.075f; "PRO"->0.145f; else->0.105f }
            rivalDistance=if(peerHasState) peerProgress.coerceIn(0f,1f) else (rivalDistance+aiPace*dt).coerceAtMost(1f)
            if(now-lastNetworkSend>=100L) {
                lastNetworkSend=now
                RaceNetwork.send("RACE_STATE|progress=$distance|speed=$speed|steer=$steer")
            }
            hud.text="VEL ${speed.toInt()} km/h · ${(distance*100).toInt()}% · RIVAL ${(rivalDistance*100).toInt()}% · NITRO ${nitro.toInt()}%"+(if(boost) " · BOOST!" else "")+(if(RaceNetwork.isConnected()) " · WI-FI" else " · IA")
            gameView.invalidate()
            val aiFinished=!peerHasState && rivalDistance>=1f
            if(distance>=1f || aiFinished) {
                finished=true
                val win=distance>=rivalDistance
                AlertDialog.Builder(this@RacingActivity).setTitle(if(win) "¡META!" else "CARRERA FINALIZADA")
                    .setMessage(if(win) "Has cruzado la meta antes del rival. Carrera de prueba completada." else "El rival cruzó primero. Puedes repetir y probar los controles.")
                    .setPositiveButton("REPETIR") { _,_ -> recreate() }
                    .setNegativeButton("VOLVER") { _,_ -> val reward=if(win) 40 else 10; setResult(Activity.RESULT_OK,android.content.Intent().apply { putExtra("raceFinished",true); putExtra("raceWin",win); putExtra("raceReward",reward); putExtra("raceTrack",track); putExtra("raceVehicle",vehicle); putExtra("raceDifficulty",difficulty) }); finish() }.show()
            } else handler.postDelayed(this,50)
        }
    }

    private fun handlePeerPacket(packet:String) {
        if(packet.startsWith("RACE_STATE|")) {
            val fields=packet.split("|").drop(1).mapNotNull { part ->
                val kv=part.split("=",limit=2)
                if(kv.size==2) kv[0] to kv[1] else null
            }.toMap()
            peerProgress=fields["progress"]?.toFloatOrNull() ?: peerProgress
            peerSteer=fields["steer"]?.toFloatOrNull() ?: peerSteer
            peerHasState=true
        } else if(packet.startsWith("RACE_START|")) {
            peerProgress=0f
            peerSteer=0f
            peerHasState=true
        }
    }

    private fun dp(value:Int):Int=(value*resources.displayMetrics.density).toInt()
    override fun onDestroy() { handler.removeCallbacks(tick); RaceNetwork.listener=null; super.onDestroy() }

    private inner class RaceCanvas:View(this@RacingActivity) {
        private val paint=Paint(Paint.ANTI_ALIAS_FLAG)
        override fun onDraw(canvas:Canvas) {
            super.onDraw(canvas)
            val w=width.toFloat(); val h=height.toFloat()
            canvas.drawColor(Color.rgb(9,18,29))
            val road=RectF(w*0.12f,0f,w*0.88f,h)
            paint.color=Color.rgb(38,45,56); canvas.drawRoundRect(road,18f,18f,paint)
            paint.color=Color.rgb(225,230,235); paint.strokeWidth=5f
            canvas.drawLine(w*0.16f,0f,w*0.16f,h,paint); canvas.drawLine(w*0.84f,0f,w*0.84f,h,paint)
            paint.color=Color.rgb(25,230,194); paint.strokeWidth=3f
            val dashOffset=(distance*h*7)%70f
            var y=-70f+dashOffset
            while(y<h) { canvas.drawLine(w*0.5f,y,w*0.5f,y+32f,paint); y+=70f }
            val rivalX=(w*0.5f+peerSteer*w*0.23f).coerceIn(w*0.24f,w*0.76f)
            val rivalY=h*(0.12f+(1f-rivalDistance)*0.72f)
            drawCar(canvas,rivalX,rivalY,Color.rgb(255,174,60),0.82f)
            val playerX=(w*0.5f+steer*w*0.23f).coerceIn(w*0.24f,w*0.76f)
            if(bike) drawMotorcycle(canvas,playerX,h*0.78f,Color.rgb(25,230,194)) else drawCar(canvas,playerX,h*0.78f,Color.rgb(25,230,194),1f)
            paint.color=Color.WHITE; paint.textSize=18f; paint.textAlign=Paint.Align.CENTER
            canvas.drawText("META",w*0.5f,30f,paint)
        }
        private fun drawMotorcycle(canvas:Canvas,x:Float,y:Float,color:Int) {
            val wheel=width*0.025f
            paint.color=Color.BLACK
            canvas.drawCircle(x,y-height*0.035f,wheel,paint)
            canvas.drawCircle(x,y+height*0.035f,wheel,paint)
            paint.color=color
            canvas.drawRoundRect(RectF(x-width*0.025f,y-height*0.045f,x+width*0.025f,y+height*0.045f),wheel,wheel,paint)
            paint.color=Color.rgb(20,35,50)
            canvas.drawCircle(x,y-height*0.012f,width*0.018f,paint)
            paint.color=Color.WHITE
            canvas.drawCircle(x,y-height*0.047f,width*0.009f,paint)
        }
        private fun drawCar(canvas:Canvas,x:Float,y:Float,color:Int,scale:Float) {
            val cw=width*0.13f*scale; val ch=height*0.10f*scale
            paint.color=Color.BLACK
            canvas.drawRoundRect(RectF(x-cw*0.62f,y-ch*0.42f,x-cw*0.38f,y+ch*0.42f),5f,5f,paint)
            canvas.drawRoundRect(RectF(x+cw*0.38f,y-ch*0.42f,x+cw*0.62f,y+ch*0.42f),5f,5f,paint)
            paint.color=color
            canvas.drawRoundRect(RectF(x-cw/2,y-ch/2,x+cw/2,y+ch/2),12f,12f,paint)
            paint.color=Color.rgb(20,35,50)
            canvas.drawRoundRect(RectF(x-cw*0.32f,y-ch*0.28f,x+cw*0.32f,y+ch*0.12f),7f,7f,paint)
            paint.color=Color.WHITE
            canvas.drawRect(x-cw*0.28f,y-ch*0.44f,x-cw*0.08f,y-ch*0.34f,paint)
            canvas.drawRect(x+cw*0.08f,y-ch*0.44f,x+cw*0.28f,y-ch*0.34f,paint)
        }
    }
}
