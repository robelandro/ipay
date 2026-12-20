package com.nfta.ipay

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony
import android.telephony.SubscriptionManager
import org.json.JSONArray
import org.json.JSONObject
import java.security.MessageDigest

class SmsReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return

        val preferences = context.getSharedPreferences(MainActivity.SMS_PREFERENCES, Context.MODE_PRIVATE)
        if (!preferences.getBoolean(MainActivity.LISTENING_ENABLED_KEY, false)) return

        val messages = Telephony.Sms.Intents.getMessagesFromIntent(intent)
        if (messages.isNullOrEmpty()) return

        val sender = messages.firstOrNull()?.originatingAddress?.trim().orEmpty()
        if (sender.isEmpty()) return

        val body = messages.joinToString(separator = "") { it.messageBody.orEmpty() }.trim()
        val providerDirections = MainActivity.readProviderDirections(preferences)
        if (body.isEmpty() || !isSupportedTransaction(sender, body, providerDirections)) return

        val receivedAtMillis = messages.firstOrNull()?.timestampMillis
            ?: System.currentTimeMillis()
        val subscriptionId = intent.getIntExtra(
            SubscriptionManager.EXTRA_SUBSCRIPTION_INDEX,
            SubscriptionManager.INVALID_SUBSCRIPTION_ID,
        ).takeIf { it != SubscriptionManager.INVALID_SUBSCRIPTION_ID }
        val key = messageKey(sender, receivedAtMillis, body)
        val message = JSONObject().apply {
            put("key", key)
            put("sender", sender)
            put("body", body)
            put("receivedAtMillis", receivedAtMillis)
            put("subscriptionId", subscriptionId ?: JSONObject.NULL)
        }

        synchronized(pendingLock) {
            val pending = JSONArray(preferences.getString(MainActivity.PENDING_MESSAGES_KEY, "[]"))
            for (index in 0 until pending.length()) {
                if (pending.optJSONObject(index)?.optString("key") == key) {
                    MainActivity.publishSms(message.toPlatformMap())
                    return
                }
            }
            pending.put(message)
            while (pending.length() > MAX_PENDING_MESSAGES) pending.remove(0)
            preferences.edit()
                .putString(MainActivity.PENDING_MESSAGES_KEY, pending.toString())
                .commit()
        }

        MainActivity.publishSms(message.toPlatformMap())
    }

    private fun isSupportedTransaction(
        sender: String,
        body: String,
        providerDirections: Map<String, Set<String>>,
    ): Boolean {
        val providerId = ProviderCatalog.idForSender(sender) ?: return false
        val enabledDirs = providerDirections[providerId].orEmpty()
        if (enabledDirs.isEmpty()) return false
        val normalizedBody = body.lowercase()
        if (IGNORED_PHRASES.any { normalizedBody.contains(it) }) return false
        return when (providerId) {
            "cbe" -> Regex("(?:credited|debited)\\s+with\\s+etb\\s*[0-9]")
                .containsMatchIn(normalizedBody)
            "cbe_birr" -> Regex("(?:credited\\s+with|debited\\s+with\\s+etb|withdrawn)\\s*(?:etb\\s*)?[0-9]")
                .containsMatchIn(normalizedBody)
            "awash" -> Regex(
                "(?:credited\\s+with\\s+etb|transferred\\s+to\\s+other\\s+bank\\s+etb|you\\s+have\\s+sent\\s+etb|for\\s+etb|your\\s+payment\\s+of)\\s*[0-9]",
            ).containsMatchIn(normalizedBody)
            "zamzam" -> Regex(
                "(?:credited|debited)\\s+with\\s+etb\\s*[0-9]|etb\\s*[0-9][0-9,]*(?:\\.[0-9]{1,2})?\\s+is\\s+debited\\s+from",
            ).containsMatchIn(normalizedBody)
            "telebirr", "mpesa", "boa" -> Regex(
                "(?:etb|birr|br\\.?|ብር)\\s*[0-9]|[0-9][0-9,]*(?:\\.[0-9]{1,2})?\\s*(?:etb|birr|br\\.?|ብር)",
            ).containsMatchIn(normalizedBody)
            else -> false
        }
    }

    companion object {
        val pendingLock = Any()
        private const val MAX_PENDING_MESSAGES = 300
        private val IGNORED_PHRASES = listOf(
            "one-time password",
            "otp",
            "activation code",
            "wrong pin",
            "pin is locked",
            "pin or password is incorrect",
            "security credential",
            "atm cash out voucher",
            "withdrawal secret code",
            "የሚስጥር ቁጥርዎ",
            "የቫውቸር ቁጥር",
            "request to pay",
            "lottery ticket",
            "አልተሳካም",
            "insufficient",
            "unsuccessful",
            "special offer",
            "don't miss out",
            "bonus airtime",
            "dial *",
            "top-up",
        )

        fun messageKey(sender: String, receivedAtMillis: Long, body: String): String {
            val value = "$sender|$receivedAtMillis|$body"
            return MessageDigest.getInstance("SHA-256")
                .digest(value.toByteArray(Charsets.UTF_8))
                .joinToString(separator = "") { byte -> "%02x".format(byte) }
        }
    }
}

private fun JSONObject.toPlatformMap(): Map<String, Any?> = mapOf(
    "key" to optString("key"),
    "sender" to optString("sender"),
    "body" to optString("body"),
    "receivedAtMillis" to optLong("receivedAtMillis"),
    "subscriptionId" to if (isNull("subscriptionId")) null else optInt("subscriptionId"),
)
