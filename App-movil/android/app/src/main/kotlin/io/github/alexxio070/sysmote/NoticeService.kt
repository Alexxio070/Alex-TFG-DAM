package io.github.alexxio070.sysmote

import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.PowerManager
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat

/**
 * Servicio en primer plano que mantiene viva la app para recibir los avisos del PC. La conexión la
 * lleva la parte Dart (`NoticeReceiver`), en el motor de [AppEngine].
 */
class NoticeService : Service() {
    companion object {
        var running = false
            private set

        private var connected = false

        fun start(context: Context) {
            NoticeCheckJob.schedule(context)
            try {
                ContextCompat.startForegroundService(context, intent(context))
            } catch (_: IllegalStateException) {
                // Android no lo permite con la app en segundo plano: se vuelve a pedir al abrirla.
            }
        }

        fun stop(context: Context) {
            NoticeCheckJob.cancel(context)
            NoticeCuts.serviceStopped(context)
            context.stopService(intent(context))
        }

        private fun intent(context: Context) = Intent(context, NoticeService::class.java)

        fun setConnected(context: Context, value: Boolean) {
            connected = value
            if (!running) return
            Notifications.notify(
                context, Notifications.SERVICE_ID, Notifications.service(context, value)
            )
        }
    }

    private lateinit var wakeLock: PowerManager.WakeLock

    override fun onBind(intent: Intent?) = null

    override fun onCreate() {
        super.onCreate()
        // Con el procesador dormido se perdería la conexión: iroh la da por muerta a los 15 segundos.
        wakeLock =
            getSystemService(PowerManager::class.java)
                .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "sysmote:avisos")
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        try {
            ServiceCompat.startForeground(
                this,
                Notifications.SERVICE_ID,
                Notifications.service(this, connected),
                ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE,
            )
        } catch (_: IllegalStateException) {
            // Android lo ha vuelto a crear con la app en segundo plano y no lo deja continuar.
            stopSelf()
            return START_NOT_STICKY
        }
        if (!running) {
            NoticeCuts.serviceStarted(this)
            running = true
            wakeLock.acquire()
            AppEngine.obtain(this)
        }
        return START_STICKY
    }

    override fun onDestroy() {
        super.onDestroy()
        if (!running) return
        running = false
        connected = false
        wakeLock.release()
        AppEngine.releaseIfUnused()
    }
}
