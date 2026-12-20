package com.nfta.ipay

object ProviderCatalog {
    val sendersById = mapOf(
        "cbe" to listOf("CBE"),
        "cbe_birr" to listOf("CBEBirr"),
        "awash" to listOf("Awash Bank"),
        "zamzam" to listOf("ZamZam Bank"),
        "telebirr" to listOf("telebirr", "127"),
        "mpesa" to listOf(
            "MPESA", "M-PESA", "MPESA Info", "M-PESA Info", "Mpesa Info", "Safaricom", "SAFARICOM",
        ),
        "boa" to listOf(
            "BOA", "Bank of Abyssinia", "Abyssinia Bank", "Abissiniya Bank",
        ),
    )

    val allIds: Set<String>
        get() = sendersById.keys

    fun idForSender(sender: String): String? {
        val normalized = sender.trim().lowercase()
        return sendersById.entries.firstOrNull { (_, senders) ->
            senders.any { it.lowercase() == normalized }
        }?.key
    }
}
