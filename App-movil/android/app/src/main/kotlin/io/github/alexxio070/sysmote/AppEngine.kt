package io.github.alexxio070.sysmote

import android.content.Context
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor

/**
 * Motor de Flutter que comparten la pantalla y [NoticeService]: así hay una sola conexión con el PC
 * y una sola sesión. Vive mientras lo use uno de los dos.
 */
object AppEngine {
    var activity: MainActivity? = null

    private var engine: FlutterEngine? = null

    fun obtain(context: Context): FlutterEngine =
        engine ?: FlutterEngine(context.applicationContext).also {
            engine = it
            NoticeChannel.register(context.applicationContext, it)
            ShareChannel.register(it)
            it.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault())
        }

    fun releaseIfUnused() {
        if (activity != null || NoticeService.running) return
        engine?.destroy()
        ShareChannel.onCancel(null)
        engine = null
    }
}
