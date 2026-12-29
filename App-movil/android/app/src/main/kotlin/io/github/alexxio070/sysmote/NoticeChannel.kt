package io.github.alexxio070.sysmote

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

private const val PERMISSION_REQUEST = 1

/** Lo que la parte Dart (`AndroidNoticeService`) pide a Android para recibir y mostrar avisos. */
object NoticeChannel {
    private var pendingPermission: MethodChannel.Result? = null

    fun register(context: Context, engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, "sysmote/notices")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestPermission" -> return@setMethodCallHandler requestPermission(context, result)
                    "requestBatteryExemption" -> requestBatteryExemption(context)
                    "start" -> startService(context)
                    "stop" -> context.stopService(Intent(context, NoticeService::class.java))
                    "setConnected" -> NoticeService.setConnected(context, call.arguments as Boolean)
                    "show" ->
                        Notifications.showNotice(
                            context,
                            call.argument<Int>("id")!!,
                            call.argument<String>("title")!!,
                            call.argument<String>("message")!!,
                        )
                    else -> return@setMethodCallHandler result.notImplemented()
                }
                result.success(null)
            }
    }

    private fun startService(context: Context) {
        try {
            ContextCompat.startForegroundService(context, Intent(context, NoticeService::class.java))
        } catch (_: IllegalStateException) {
            // Android no lo permite con la app en segundo plano: se vuelve a pedir al abrirla.
        }
    }

    private fun requestPermission(context: Context, result: MethodChannel.Result) {
        val activity = AppEngine.activity
        val missing =
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED
        if (!missing || activity == null || pendingPermission != null) {
            return result.success(NotificationManagerCompat.from(context).areNotificationsEnabled())
        }
        pendingPermission = result
        activity.requestPermissions(
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            PERMISSION_REQUEST,
        )
    }

    fun onPermissionResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode != PERMISSION_REQUEST) return
        pendingPermission?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
        pendingPermission = null
    }

    // Google Play limita esta petición, pero la app necesita una conexión permanente sin Firebase.
    @SuppressLint("BatteryLife")
    private fun requestBatteryExemption(context: Context) {
        val power = context.getSystemService(PowerManager::class.java)
        if (power.isIgnoringBatteryOptimizations(context.packageName)) return
        AppEngine.activity?.startActivity(
            Intent(
                Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                Uri.parse("package:${context.packageName}"),
            )
        )
    }
}
