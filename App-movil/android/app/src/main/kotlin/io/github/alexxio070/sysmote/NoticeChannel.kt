package io.github.alexxio070.sysmote

import android.Manifest
import android.annotation.SuppressLint
import android.content.ActivityNotFoundException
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
                    "permissions" -> return@setMethodCallHandler result.success(permissions(context))
                    "takeCut" -> return@setMethodCallHandler result.success(NoticeCuts.take(context))
                    "manufacturer" -> return@setMethodCallHandler result.success(Build.MANUFACTURER)
                    "openAutostartSettings" -> openAutostartSettings(context)
                    "openAppSettings" -> openAppSettings(context)
                    "start" -> NoticeService.start(context)
                    "stop" -> NoticeService.stop(context)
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

    private fun permissions(context: Context) =
        mapOf(
            "notifications" to NotificationManagerCompat.from(context).areNotificationsEnabled(),
            "battery" to batteryUnrestricted(context),
        )

    private fun batteryUnrestricted(context: Context) =
        context
            .getSystemService(PowerManager::class.java)
            .isIgnoringBatteryOptimizations(context.packageName)

    // Pantalla de Xiaomi sin documentar, que cambia entre versiones: si no está, la ficha de la app.
    private fun openAutostartSettings(context: Context) {
        val autostart =
            Intent()
                .setClassName(
                    "com.miui.securitycenter",
                    "com.miui.permcenter.autostart.AutoStartManagementActivity",
                )
        try {
            AppEngine.activity?.startActivity(autostart)
        } catch (_: ActivityNotFoundException) {
            openAppSettings(context)
        } catch (_: SecurityException) {
            openAppSettings(context)
        }
    }

    private fun openAppSettings(context: Context) {
        AppEngine.activity?.startActivity(
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, packageUri(context))
        )
    }

    private fun packageUri(context: Context) = Uri.parse("package:${context.packageName}")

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
        if (batteryUnrestricted(context)) return
        AppEngine.activity?.startActivity(
            Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, packageUri(context))
        )
    }
}
