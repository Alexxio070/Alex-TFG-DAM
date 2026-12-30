package io.github.alexxio070.sysmote

import android.app.ActivityManager
import android.content.Context
import android.os.Build
import androidx.core.content.edit

private const val STARTED = "inicio"
private const val CUT_FROM = "corte_desde"
private const val CUT_TO = "corte_hasta"

// Android recrea el servicio en segundos: un corte tan breve no merece un aviso.
private const val MIN_CUT_MS = 60 * 1000L

/** Recuerda desde cuándo funciona [NoticeService], para saber si lo han cerrado sin pararlo. */
object NoticeCuts {
    private fun prefs(context: Context) = context.getSharedPreferences("avisos", Context.MODE_PRIVATE)

    fun serviceStarted(context: Context) {
        check(context)
        prefs(context).edit { putLong(STARTED, System.currentTimeMillis()) }
    }

    fun serviceStopped(context: Context) = prefs(context).edit { remove(STARTED) }

    /** El último corte sin entregar, como inicio y fin en milisegundos, o `null`. */
    fun take(context: Context): List<Long>? {
        if (!NoticeService.running) check(context)
        val prefs = prefs(context)
        val from = prefs.getLong(CUT_FROM, 0)
        if (from == 0L) return null
        val cut = listOf(from, prefs.getLong(CUT_TO, 0))
        prefs.edit {
            remove(CUT_FROM)
            remove(CUT_TO)
        }
        return cut
    }

    // Si seguía apuntado como iniciado, el proceso murió con el servicio en marcha.
    private fun check(context: Context) {
        val prefs = prefs(context)
        val started = prefs.getLong(STARTED, 0)
        if (started == 0L) return
        val from = firstExitAfter(context, started)
        val now = System.currentTimeMillis()
        prefs.edit {
            remove(STARTED)
            if (from != null && now - from >= MIN_CUT_MS) {
                putLong(CUT_FROM, from)
                putLong(CUT_TO, now)
            }
        }
    }

    private fun firstExitAfter(context: Context, time: Long): Long? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return null
        return context
            .getSystemService(ActivityManager::class.java)
            .getHistoricalProcessExitReasons(null, 0, 0)
            .map { it.timestamp }
            .filter { it >= time }
            .minOrNull()
    }
}
