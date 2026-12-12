package com.yemg.racing

import java.io.PrintWriter
import java.net.Socket

object RaceNetwork {
    @Volatile private var socket: Socket? = null
    @Volatile private var writer: PrintWriter? = null
    @Volatile var listener: ((String) -> Unit)? = null

    fun attach(connection: Socket, output: PrintWriter) {
        socket = connection
        writer = output
    }

    fun send(packet: String): Boolean {
        val out = writer ?: return false
        return try {
            synchronized(out) {
                out.println(packet)
                !out.checkError()
            }
        } catch (_: Exception) { false }
    }

    fun receive(packet: String) { listener?.invoke(packet) }
    fun isConnected(): Boolean = socket?.isConnected == true && socket?.isClosed == false
    fun detach(connection: Socket? = null) {
        if(connection == null || socket === connection) {
            socket = null
            writer = null
            listener = null
        }
    }
}
