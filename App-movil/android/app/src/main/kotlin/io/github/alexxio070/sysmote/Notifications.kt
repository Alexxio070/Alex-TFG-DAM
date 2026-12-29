package io.github.alexxio070.sysmote

import android.Manifest
import android.app.Notification
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationChannelCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat

private const val SERVICE_CHANNEL = "servicio"
private const val NOTICE_CHANNEL = "avisos"

/** Notificaciones de la app: la fija del servicio y los avisos del PC. */
object Notifications {
    /** Los avisos usan su propio id del agente, que empieza en 1. */
    const val SERVICE_ID = Int.MAX_VALUE

    fun service(context: Context, connected: Boolean): Notification {
        createChannel(
            context, SERVICE_CHANNEL, "Conexión con el PC", NotificationManagerCompat.IMPORTANCE_LOW
        )
        return builder(context, SERVICE_CHANNEL)
            .setContentTitle(if (connected) "Conectado con el PC" else "Sin conexión con el PC")
            .setContentText(
                if (connected) "Recibirás aquí sus avisos" else "Se volverá a intentar en unos minutos"
            )
            .setOngoing(true)
            .build()
    }

    fun showNotice(context: Context, id: Int, title: String, message: String) {
        createChannel(
            context, NOTICE_CHANNEL, "Avisos del PC", NotificationManagerCompat.IMPORTANCE_DEFAULT
        )
        notify(
            context,
            id,
            builder(context, NOTICE_CHANNEL)
                .setContentTitle(title)
                .setContentText(message)
                .setStyle(NotificationCompat.BigTextStyle().bigText(message))
                .setAutoCancel(true)
                .build(),
        )
    }

    fun notify(context: Context, id: Int, notification: Notification) {
        val permission =
            ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS)
        if (
            Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
                permission == PackageManager.PERMISSION_GRANTED
        ) {
            NotificationManagerCompat.from(context).notify(id, notification)
        }
    }

    private fun createChannel(context: Context, id: String, name: String, importance: Int) {
        NotificationManagerCompat.from(context)
            .createNotificationChannel(
                NotificationChannelCompat.Builder(id, importance).setName(name).build()
            )
    }

    private fun builder(context: Context, channel: String) =
        NotificationCompat.Builder(context, channel)
            .setSmallIcon(R.drawable.ic_notice)
            .setContentIntent(
                PendingIntent.getActivity(
                    context,
                    0,
                    Intent(context, MainActivity::class.java),
                    PendingIntent.FLAG_IMMUTABLE,
                )
            )
}
