package io.github.alexxio070.sysmote

import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel

/** Entrega a la parte Dart (`AndroidSharedTextSource`) el texto compartido desde otras apps. */
object ShareChannel : EventChannel.StreamHandler {
    private val pending = mutableListOf<String>()
    private var sink: EventChannel.EventSink? = null

    fun register(engine: FlutterEngine) {
        EventChannel(engine.dartExecutor.binaryMessenger, "sysmote/share").setStreamHandler(this)
    }

    /** Con la app cerrada, el texto espera aquí a que arranque la parte Dart. */
    fun receive(text: String) {
        sink?.success(text) ?: pending.add(text)
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        sink = events
        pending.forEach(events::success)
        pending.clear()
    }

    override fun onCancel(arguments: Any?) {
        sink = null
    }
}
