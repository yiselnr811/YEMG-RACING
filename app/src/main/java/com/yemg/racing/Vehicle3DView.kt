package com.yemg.racing

import android.content.Context
import android.graphics.Color
import android.opengl.GLSurfaceView
import android.opengl.GLES20
import android.opengl.Matrix
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer
import javax.microedition.khronos.egl.EGLConfig
import javax.microedition.khronos.opengles.GL10

class Vehicle3DView(context: Context, private val motorcycle: Boolean, private val vehicleColor:Int=Color.rgb(25,230,194)) : GLSurfaceView(context) {
    init { setEGLContextClientVersion(2); setRenderer(Renderer3D(motorcycle,vehicleColor)); renderMode=RENDERMODE_CONTINUOUSLY }
}
private class Renderer3D(private val bike:Boolean,private val vehicleColor:Int) : GLSurfaceView.Renderer {
    private val bodyR=Color.red(vehicleColor)/255f; private val bodyG=Color.green(vehicleColor)/255f; private val bodyB=Color.blue(vehicleColor)/255f
    private val projection=FloatArray(16); private val view=FloatArray(16); private val model=FloatArray(16); private val mvp=FloatArray(16)
    private var program=0; private var spin=0f; private lateinit var vertices:FloatBuffer
    private val vs="attribute vec4 aPosition; uniform mat4 uMvp; void main(){gl_Position=uMvp*aPosition;}"
    private val fs="precision mediump float; uniform vec4 uColor; void main(){gl_FragColor=uColor;}"
    override fun onSurfaceCreated(gl:GL10?,config:EGLConfig?) {
        GLES20.glClearColor(0.025f,0.045f,0.075f,1f); GLES20.glEnable(GLES20.GL_DEPTH_TEST)
        val v=floatArrayOf(-1f,-1f,-1f,1f,-1f,-1f,1f,1f,-1f,-1f,-1f,-1f,1f,1f,-1f,-1f,1f,-1f,
        -1f,-1f,1f,1f,-1f,1f,1f,1f,1f,-1f,-1f,1f,1f,1f,1f,-1f,1f,1f,
        -1f,-1f,-1f,-1f,1f,-1f,-1f,1f,1f,-1f,-1f,-1f,-1f,1f,1f,-1f,-1f,1f,
        1f,-1f,-1f,1f,1f,-1f,1f,1f,1f,1f,-1f,-1f,1f,1f,1f,1f,-1f,1f,
        -1f,1f,-1f,1f,1f,-1f,1f,1f,1f,-1f,1f,-1f,1f,1f,1f,-1f,1f,1f,
        -1f,-1f,-1f,1f,-1f,-1f,1f,-1f,1f,-1f,-1f,-1f,1f,-1f,1f,-1f,-1f,1f)
        vertices=ByteBuffer.allocateDirect(v.size*4).order(ByteOrder.nativeOrder()).asFloatBuffer(); vertices.put(v).position(0)
        val s=shader(GLES20.GL_VERTEX_SHADER,vs); val f=shader(GLES20.GL_FRAGMENT_SHADER,fs)
        program=GLES20.glCreateProgram().also { GLES20.glAttachShader(it,s); GLES20.glAttachShader(it,f); GLES20.glLinkProgram(it) }
    }
    override fun onSurfaceChanged(gl:GL10?,w:Int,h:Int) { GLES20.glViewport(0,0,w,h); Matrix.perspectiveM(projection,0,45f,w.toFloat()/h.coerceAtLeast(1),0.1f,100f) }
    override fun onDrawFrame(gl:GL10?) {
        GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT or GLES20.GL_DEPTH_BUFFER_BIT); spin+=0.4f
        Matrix.setLookAtM(view,0,4.5f,3.1f,6.2f,0f,0f,0f,0f,1f,0f); Matrix.setIdentityM(model,0)
        box(0f,-1.05f,0f,8f,0.12f,8f,0.08f,0.10f,0.15f)
        for(i in -3..3) box(i*0.65f,-0.97f,-2f,0.035f,0.012f,4f,0.12f,0.8f,0.68f)
        Matrix.setIdentityM(model,0); Matrix.rotateM(model,0,spin,0f,1f,0f)
        if(bike) {
            box(0f,-0.25f,0f,0.24f,0.38f,1.25f,bodyR,bodyG,bodyB)
            box(0f,0.15f,-0.15f,0.32f,0.35f,0.48f,0.96f,0.42f,0.08f)
            box(0f,-0.55f,-0.75f,0.17f,0.48f,0.17f,0.035f,0.04f,0.05f)
            box(0f,-0.55f,0.75f,0.17f,0.48f,0.17f,0.035f,0.04f,0.05f)
            box(0f,0.42f,-0.48f,0.65f,0.06f,0.08f,0.7f,0.78f,0.85f)
        } else {
            box(0f,-0.22f,0f,1.35f,0.42f,2.05f,bodyR,bodyG,bodyB)
            box(0f,0.12f,-0.2f,0.9f,0.42f,0.9f,0.06f,0.18f,0.28f)
            box(0f,0.32f,-0.2f,0.75f,0.04f,0.7f,0.3f,0.72f,0.86f)
            for(x in listOf(-0.72f,0.72f)) for(z in listOf(-0.68f,0.68f)) box(x,-0.52f,z,0.25f,0.48f,0.36f,0.035f,0.04f,0.05f)
            box(-0.42f,-0.02f,-1.04f,0.18f,0.12f,0.04f,0.95f,0.96f,0.88f); box(0.42f,-0.02f,-1.04f,0.18f,0.12f,0.04f,0.95f,0.96f,0.88f)
        }
    }
    private fun box(x:Float,y:Float,z:Float,sx:Float,sy:Float,sz:Float,r:Float,g:Float,b:Float) {
        val local=FloatArray(16); Matrix.setIdentityM(local,0); Matrix.translateM(local,0,x,y,z); Matrix.scaleM(local,0,sx,sy,sz)
        val rotated=FloatArray(16); Matrix.multiplyMM(rotated,0,model,0,local,0); val mv=FloatArray(16); Matrix.multiplyMM(mv,0,view,0,rotated,0); Matrix.multiplyMM(mvp,0,projection,0,mv,0)
        GLES20.glUseProgram(program); val pos=GLES20.glGetAttribLocation(program,"aPosition"); GLES20.glEnableVertexAttribArray(pos); GLES20.glVertexAttribPointer(pos,3,GLES20.GL_FLOAT,false,0,vertices)
        GLES20.glUniformMatrix4fv(GLES20.glGetUniformLocation(program,"uMvp"),1,false,mvp,0); GLES20.glUniform4f(GLES20.glGetUniformLocation(program,"uColor"),r,g,b,1f)
        GLES20.glDrawArrays(GLES20.GL_TRIANGLES,0,36); GLES20.glDisableVertexAttribArray(pos)
    }
    private fun shader(type:Int,src:String)=GLES20.glCreateShader(type).also { GLES20.glShaderSource(it,src); GLES20.glCompileShader(it) }
}
