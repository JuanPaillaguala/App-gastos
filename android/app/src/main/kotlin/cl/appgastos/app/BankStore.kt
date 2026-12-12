package cl.appgastos.app

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject

/** Avisos del banco guardados solo en este teléfono, hasta que se confirman o descartan. */
object BankStore {
    const val PREFS = "bank_notifications"
    const val KEY_ENABLED = "enabled"
    const val KEY_ITEMS = "items"
    private const val DUP_WINDOW_MS = 3 * 60 * 1000L
    private const val KEEP_DONE_MS = 10L * 24 * 60 * 60 * 1000

    fun prefs(c: Context): SharedPreferences =
        c.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun isEnabled(c: Context) = prefs(c).getBoolean(KEY_ENABLED, false)

    fun setEnabled(c: Context, on: Boolean) {
        prefs(c).edit().putBoolean(KEY_ENABLED, on).apply()
    }

    @Synchronized
    fun all(c: Context): MutableList<JSONObject> {
        val raw = prefs(c).getString(KEY_ITEMS, "[]") ?: "[]"
        val arr = try { JSONArray(raw) } catch (e: Exception) { JSONArray() }
        return MutableList(arr.length()) { arr.getJSONObject(it) }
    }

    @Synchronized
    private fun save(c: Context, items: List<JSONObject>) {
        val now = System.currentTimeMillis()
        val kept = items.filter {
            it.optString("status") == "pending" || now - it.optLong("postedAt") < KEEP_DONE_MS
        }
        prefs(c).edit().putString(KEY_ITEMS, JSONArray(kept).toString()).apply()
    }

    fun pendingJson(c: Context): String =
        JSONArray(all(c).filter { it.optString("status") == "pending" }).toString()

    /** Agrega un aviso. Devuelve null si ya estaba (el banco a veces repite o actualiza el aviso). */
    @Synchronized
    fun add(c: Context, p: BankParser.Parsed, postedAt: Long, title: String, text: String): JSONObject? {
        val items = all(c)
        val dup = items.any {
            it.optLong("amount") == p.amount &&
                it.optString("merchant").equals(p.merchant, ignoreCase = true) &&
                kotlin.math.abs(it.optLong("postedAt") - postedAt) < DUP_WINDOW_MS
        }
        if (dup) return null
        val o = JSONObject()
            .put("id", "$postedAt-${p.amount}")
            .put("amount", p.amount)
            .put("merchant", p.merchant)
            .put("card", p.card ?: "")
            .put("postedAt", postedAt)
            .put("title", title)
            .put("text", text)
            .put("status", "pending")
        items.add(o)
        save(c, items)
        return o
    }

    /** status: "done" (confirmado), "discarded" o "pending" (deshacer). */
    @Synchronized
    fun setStatus(c: Context, id: String, status: String) {
        val items = all(c)
        items.filter { it.optString("id") == id }.forEach { it.put("status", status) }
        save(c, items)
    }
}
