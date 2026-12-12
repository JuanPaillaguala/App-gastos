package cl.appgastos.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import java.text.NumberFormat
import java.util.Locale

/**
 * Android le entrega a este servicio las notificaciones del teléfono, solo si
 * el usuario dio "Acceso a notificaciones" y activó la opción en la app.
 * Se ignora todo salvo los avisos de compra de CMR Falabella.
 */
class BankListenerService : NotificationListenerService() {

    override fun onListenerConnected() {
        super.onListenerConnected()
        // Revisa los avisos que ya están en la barra (llegados mientras estaba apagado).
        try {
            activeNotifications?.forEach { handle(it, notify = false) }
        } catch (_: Exception) {}
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn != null) handle(sbn, notify = true)
    }

    private fun handle(sbn: StatusBarNotification, notify: Boolean) {
        try {
            if (!BankStore.isEnabled(this)) return
            if (sbn.packageName == packageName) return
            val n = sbn.notification ?: return
            if ((n.flags and Notification.FLAG_GROUP_SUMMARY) != 0) return
            val ex = n.extras ?: return
            val title = ex.getCharSequence(Notification.EXTRA_TITLE)?.toString() ?: ""
            val big = ex.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()
            val text = big ?: ex.getCharSequence(Notification.EXTRA_TEXT)?.toString() ?: ""
            val p = BankParser.parse(sbn.packageName, title, text) ?: return
            val item = BankStore.add(this, p, sbn.postTime, title, text) ?: return
            if (notify) showPending(this, item.optString("id"), p.amount, p.merchant)
        } catch (_: Exception) {}
    }

    companion object {
        const val CHANNEL = "bank_pending"
        const val EXTRA_OPEN = "openBankPending"

        fun notifId(id: String) = id.hashCode()

        fun showPending(c: Context, id: String, amount: Long, merchant: String) {
            val nm = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= 26) {
                nm.createNotificationChannel(
                    NotificationChannel(CHANNEL, "Gastos pendientes del banco",
                        NotificationManager.IMPORTANCE_DEFAULT)
                )
            }
            val open = Intent(c, MainActivity::class.java)
                .putExtra(EXTRA_OPEN, true)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            val pi = PendingIntent.getActivity(c, 7001, open,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            val nf = NumberFormat.getIntegerInstance(Locale.forLanguageTag("es-CL"))
            val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(c, CHANNEL)
                    else Notification.Builder(c)
            val notif = b.setSmallIcon(R.drawable.ic_stat_pending)
                .setContentTitle("Nuevo gasto pendiente: $${nf.format(amount)}")
                .setContentText("En $merchant. Toca para confirmarlo.")
                .setContentIntent(pi)
                .setAutoCancel(true)
                .build()
            try { nm.notify(notifId(id), notif) } catch (_: SecurityException) {}
        }

        fun cancel(c: Context, id: String) {
            val nm = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(notifId(id))
        }
    }
}
