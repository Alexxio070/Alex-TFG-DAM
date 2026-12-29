package io.github.alexxio070.sysmote

import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

/** Pantalla de la app. Usa el motor de [AppEngine], que puede seguir en marcha al cerrarla. */
class MainActivity : FlutterActivity() {
    override fun provideFlutterEngine(context: Context): FlutterEngine {
        AppEngine.activity = this
        return AppEngine.obtain(context)
    }

    override fun shouldDestroyEngineWithHost() = false

    override fun onDestroy() {
        super.onDestroy()
        if (AppEngine.activity === this) AppEngine.activity = null
        AppEngine.releaseIfUnused()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        NoticeChannel.onPermissionResult(requestCode, grantResults)
    }
}
