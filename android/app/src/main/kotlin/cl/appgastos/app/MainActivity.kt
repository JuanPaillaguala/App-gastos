package cl.appgastos.app

import android.Manifest
import android.content.ComponentName
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.service.notification.NotificationListenerService
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var openRequested = false

    // Avisa a la app cuando el servicio guarda un aviso nuevo (mismo proceso).
    private val prefsListener = SharedPreferences.OnSharedPreferenceChangeListener { _, key ->
        if (key == BankStore.KEY_ITEMS) runOnUiThread { channel?.invokeMethod("changed", null) }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cl.appgastos/bank")
        channel!!.setMethodCallHandler { call, result -> onCall(call, result) }
        if (intent?.getBooleanExtra(BankListenerService.EXTRA_OPEN, false) == true) openRequested = true
        BankStore.prefs(this).registerOnSharedPreferenceChangeListener(prefsListener)
    }

    override fun onDestroy() {
        BankStore.prefs(this).unregisterOnSharedPreferenceChangeListener(prefsListener)
        super.onDestroy()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.getBooleanExtra(BankListenerService.EXTRA_OPEN, false)) {
            channel?.invokeMethod("open", null)
        }
    }

    private fun hasAccess(): Boolean {
        val flat = Settings.Secure.getString(contentResolver, "enabled_notification_listeners") ?: ""
        return flat.split(":").any {
            ComponentName.unflattenFromString(it)?.packageName == packageName
        }
    }

    private fun canNotify(): Boolean =
        Build.VERSION.SDK_INT < 33 ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED

    private fun onCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "status" -> result.success(mapOf(
                    "access" to hasAccess(),
                    "enabled" to BankStore.isEnabled(this),
                    "canNotify" to canNotify(),
                    "sdk" to Build.VERSION.SDK_INT,
                ))
                "setEnabled" -> {
                    val on = call.argument<Boolean>("on") == true
                    BankStore.setEnabled(this, on)
                    if (on) {
                        if (!canNotify() && Build.VERSION.SDK_INT >= 33) {
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 41)
                        }
                        if (hasAccess()) {
                            try {
                                NotificationListenerService.requestRebind(
                                    ComponentName(this, BankListenerService::class.java))
                            } catch (_: Exception) {}
                        }
                    }
                    result.success(null)
                }
                "openAccessSettings" -> {
                    var ok = false
                    if (Build.VERSION.SDK_INT >= 30) {
                        try {
                            startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_DETAIL_SETTINGS)
                                .putExtra(Settings.EXTRA_NOTIFICATION_LISTENER_COMPONENT_NAME,
                                    ComponentName(this, BankListenerService::class.java).flattenToString()))
                            ok = true
                        } catch (_: Exception) {}
                    }
                    if (!ok) startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
                    result.success(null)
                }
                "openAppSettings" -> {
                    startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.fromParts("package", packageName, null)))
                    result.success(null)
                }
                "requestNotify" -> {
                    if (Build.VERSION.SDK_INT >= 33 && !canNotify()) {
                        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 41)
                    }
                    result.success(null)
                }
                "pending" -> result.success(BankStore.pendingJson(this))
                "setStatus" -> {
                    val id = call.argument<String>("id") ?: ""
                    val status = call.argument<String>("status") ?: "done"
                    BankStore.setStatus(this, id, status)
                    if (status != "pending") BankListenerService.cancel(this, id)
                    result.success(null)
                }
                "takeOpenRequest" -> {
                    val r = openRequested
                    openRequested = false
                    result.success(r)
                }
                // Simula un aviso de ejemplo para probar el flujo completo.
                "test" -> {
                    val title = call.argument<String>("title") ?: ""
                    val text = call.argument<String>("text") ?: ""
                    val p = BankParser.parse("test", title, text)
                    if (p == null) { result.success(false); return }
                    val item = BankStore.add(this, p, System.currentTimeMillis(), title, text)
                    if (item != null) {
                        BankListenerService.showPending(this, item.optString("id"), p.amount, p.merchant)
                    }
                    result.success(item != null)
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("bank", e.message, null)
        }
    }
}
