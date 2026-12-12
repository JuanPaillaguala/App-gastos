package cl.appgastos.app

/**
 * Lee los avisos de compra de CMR Falabella, por ejemplo:
 *   título: "Compraste $4.180 en TUU VERDULERIA"
 *   texto:  "Con tu CMR Mastercard Clásica terminada en 3459. Si no la realizaste tú, revisa ..."
 * Todo se procesa en el teléfono; nada se envía a ningún lado.
 */
object BankParser {
    data class Parsed(val amount: Long, val merchant: String, val card: String?)

    private val buy = Regex(
        """Compraste\s+(?:por\s+)?\$\s?([0-9][0-9.]*)\s+en\s+(.+)""",
        setOf(RegexOption.IGNORE_CASE, RegexOption.DOT_MATCHES_ALL)
    )
    private val cut = Regex("""\s+con\s+tu\s|\n|\.\s|\s+el\s+\d""", RegexOption.IGNORE_CASE)
    private val cardRe = Regex("""terminada\s+en\s+(\d{4})""", RegexOption.IGNORE_CASE)

    /** ¿El aviso viene del banco principal (CMR Falabella)? */
    fun isBank(pkg: String, all: String): Boolean {
        val p = pkg.lowercase()
        return p.contains("falabella") || p.contains("cmr") ||
            all.contains("CMR", ignoreCase = true)
    }

    fun parse(pkg: String, title: String?, text: String?): Parsed? {
        val all = listOfNotNull(title, text).joinToString("\n")
        if (!isBank(pkg, all)) return null
        for (src in listOfNotNull(title, text)) {
            val m = buy.find(src) ?: continue
            val amount = m.groupValues[1].trimEnd('.').replace(".", "").toLongOrNull() ?: continue
            if (amount <= 0) continue
            val merchant = m.groupValues[2].split(cut)[0].trim().trimEnd('.', ',').trim()
            if (merchant.isEmpty()) continue
            val card = cardRe.find(all)?.groupValues?.get(1)
            return Parsed(amount, merchant.take(80), card)
        }
        return null
    }
}
