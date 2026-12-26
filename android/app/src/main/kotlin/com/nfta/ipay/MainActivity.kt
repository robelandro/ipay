package com.nfta.ipay

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.RingtoneManager
import android.media.ToneGenerator
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.speech.tts.TextToSpeech
import android.telephony.SubscriptionManager
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.util.Locale
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private var permissionResult: MethodChannel.Result? = null
    private var permissionRequestCode: Int? = null
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var pendingSpeech: Pair<String, String>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SMS_METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasReceivePermission" -> result.success(hasPermission(Manifest.permission.RECEIVE_SMS))
                    "requestReceivePermission" -> requestPermission(
                        Manifest.permission.RECEIVE_SMS,
                        SMS_PERMISSION_REQUEST,
                        result,
                    )
                    "hasReadPermission" -> result.success(hasPermission(Manifest.permission.READ_SMS))
                    "requestReadPermission" -> requestPermission(
                        Manifest.permission.READ_SMS,
                        READ_SMS_PERMISSION_REQUEST,
                        result,
                    )
                    "isListeningEnabled" -> result.success(
                        preferences().getBoolean(LISTENING_ENABLED_KEY, false),
                    )
                    "setListeningEnabled" -> {
                        val enabled = call.arguments as? Boolean ?: false
                        preferences().edit().putBoolean(LISTENING_ENABLED_KEY, enabled).apply()
                        result.success(null)
                    }
                    "setDisplayAwake" -> {
                        val enabled = call.arguments as? Boolean ?: false
                        if (enabled) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        }
                        result.success(null)
                    }
                    "getEnabledProviders" -> result.success(enabledProviders())
                    "setEnabledProviders" -> {
                        val requested = (call.arguments as? List<*>)
                            ?.mapNotNull { it as? String }
                            ?.filter { it in ProviderCatalog.allIds }
                            ?.toSet()
                            .orEmpty()
                        val current = readProviderDirections(preferences())
                        val fallbackDirs = current.values.flatten().toSet().ifEmpty { DEFAULT_DIRECTIONS }
                        val updated = ProviderCatalog.allIds.associateWith { id ->
                            if (id in requested) current[id]?.ifEmpty { fallbackDirs } ?: fallbackDirs else emptySet()
                        }
                        writeProviderDirections(updated)
                        result.success(null)
                    }
                    "getEnabledDirections" -> result.success(enabledDirections())
                    "getProviderDirections" -> {
                        val map = readProviderDirections(preferences())
                            .mapValues { (_, dirs) -> dirs.toList() }
                        result.success(map)
                    }
                    "setProviderDirections" -> {
                        val raw = call.arguments as? Map<*, *>
                        val updated = mutableMapOf<String, Set<String>>()
                        for (id in ProviderCatalog.allIds) {
                            val list = (raw?.get(id) as? List<*>)
                                ?.mapNotNull { it as? String }
                                ?.filter { it in SUPPORTED_DIRECTIONS }
                                ?.toSet()
                                .orEmpty()
                            updated[id] = list
                        }
                        writeProviderDirections(updated)
                        result.success(null)
                    }
                    "isFocusModeEnabled" -> result.success(
                        preferences().getBoolean(FOCUS_MODE_ENABLED_KEY, false),
                    )
                    "setFocusModeEnabled" -> {
                        val enabled = call.arguments as? Boolean ?: false
                        preferences().edit().putBoolean(FOCUS_MODE_ENABLED_KEY, enabled).apply()
                        result.success(null)
                    }
                    "isSlideshowPaused" -> result.success(
                        preferences().getBoolean(SLIDESHOW_PAUSED_KEY, false),
                    )
                    "setSlideshowPaused" -> {
                        val paused = call.arguments as? Boolean ?: false
                        preferences().edit().putBoolean(SLIDESHOW_PAUSED_KEY, paused).apply()
                        result.success(null)
                    }
                    "isPaymentSoundEnabled" -> result.success(
                        preferences().getBoolean(PAYMENT_SOUND_ENABLED_KEY, false),
                    )
                    "setPaymentSoundEnabled" -> {
                        val enabled = call.arguments as? Boolean ?: false
                        preferences().edit().putBoolean(PAYMENT_SOUND_ENABLED_KEY, enabled).apply()
                        result.success(null)
                    }
                    "playPaymentSound" -> {
                        playPaymentSound()
                        result.success(null)
                    }
                    "speakPayment" -> {
                        val args = call.arguments as? Map<*, *>
                        val text = (args?.get("text") as? String).orEmpty().trim()
                        val language = (args?.get("language") as? String)?.lowercase() ?: "en"
                        if (text.isNotEmpty()) {
                            speakPayment(text, language)
                        }
                        result.success(null)
                    }
                    "getAppLanguage" -> {
                        val lang = preferences().getString(APP_LANGUAGE_KEY, "en") ?: "en"
                        result.success(if (lang in SUPPORTED_LANGUAGES) lang else "en")
                    }
                    "setAppLanguage" -> {
                        val lang = (call.arguments as? String)?.lowercase().orEmpty()
                        val safe = if (lang in SUPPORTED_LANGUAGES) lang else "en"
                        preferences().edit().putString(APP_LANGUAGE_KEY, safe).apply()
                        result.success(null)
                    }
                    "isBatteryOptimizationIgnored" -> result.success(
                        isBatteryOptimizationIgnored(),
                    )
                    "requestBatteryOptimizationExemption" -> {
                        requestBatteryOptimizationExemption(result)
                    }
                    "setEnabledDirections" -> {
                        val requested = (call.arguments as? List<*>)
                            ?.mapNotNull { it as? String }
                            ?.filter { it in SUPPORTED_DIRECTIONS }
                            ?.toSet()
                            .orEmpty()
                        val current = readProviderDirections(preferences())
                        val updated = ProviderCatalog.allIds.associateWith { id ->
                            if (!current[id].isNullOrEmpty()) requested else emptySet()
                        }
                        writeProviderDirections(updated)
                        result.success(null)
                    }
                    "getPendingMessages" -> result.success(readPendingMessages())
                    "acknowledgeMessages" -> {
                        val keys = (call.arguments as? List<*>)
                            ?.mapNotNull { it as? String }
                            ?.toSet()
                            .orEmpty()
                        acknowledgeMessages(keys)
                        result.success(null)
                    }
                    "queryInbox" -> {
                        val arguments = call.arguments as? Map<*, *>
                        if (arguments == null) {
                            result.error("invalid_arguments", "Scan date range is missing", null)
                        } else {
                            queryInbox(arguments, result)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, SMS_EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            })
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == permissionRequestCode) {
            val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
            permissionResult?.success(granted)
            permissionResult = null
            permissionRequestCode = null
        }
    }

    private fun hasPermission(permission: String): Boolean =
        checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    private fun requestPermission(
        permission: String,
        requestCode: Int,
        result: MethodChannel.Result,
    ) {
        if (hasPermission(permission)) {
            result.success(true)
            return
        }
        if (permissionResult != null) {
            result.error("permission_request_in_progress", "An SMS permission request is already open", null)
            return
        }
        permissionResult = result
        permissionRequestCode = requestCode
        requestPermissions(arrayOf(permission), requestCode)
    }

    private fun isBatteryOptimizationIgnored(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val powerManager = getSystemService(POWER_SERVICE) as PowerManager
        return powerManager.isIgnoringBatteryOptimizations(packageName)
    }

    private fun requestBatteryOptimizationExemption(result: MethodChannel.Result) {
        if (isBatteryOptimizationIgnored()) {
            result.success(true)
            return
        }
        try {
            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                Intent(
                    Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                    Uri.parse("package:$packageName"),
                )
            } else {
                Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
            }
            startActivity(intent)
            result.success(false)
        } catch (error: Exception) {
            result.error(
                "battery_settings_unavailable",
                "Could not open battery optimization settings",
                null,
            )
        }
    }

    private fun enabledProviders(): List<String> {
        return readProviderDirections(preferences())
            .filterValues { it.isNotEmpty() }
            .keys
            .toList()
    }

    private fun enabledDirections(): List<String> {
        return readProviderDirections(preferences())
            .values
            .flatten()
            .toSet()
            .toList()
    }

    private fun writeProviderDirections(map: Map<String, Set<String>>) {
        val json = JSONObject()
        val enabledIds = mutableSetOf<String>()
        val unionDirs = mutableSetOf<String>()
        for (id in ProviderCatalog.allIds) {
            val dirs = map[id].orEmpty().filter { it in SUPPORTED_DIRECTIONS }.toSet()
            if (dirs.isNotEmpty()) {
                enabledIds.add(id)
                unionDirs.addAll(dirs)
            }
            val arr = JSONArray()
            dirs.forEach { arr.put(it) }
            json.put(id, arr)
        }
        preferences().edit()
            .putString(PROVIDER_DIRECTIONS_KEY, json.toString())
            .putStringSet(ENABLED_PROVIDERS_KEY, enabledIds)
            .putStringSet(ENABLED_DIRECTIONS_KEY, unionDirs)
            .apply()
    }

    private fun queryInbox(arguments: Map<*, *>, result: MethodChannel.Result) {
        if (!hasPermission(Manifest.permission.READ_SMS)) {
            result.error("read_sms_permission_denied", "Read SMS permission is required for history analysis", null)
            return
        }

        val startMillis = (arguments["startMillis"] as? Number)?.toLong()
        val endMillis = (arguments["endMillisExclusive"] as? Number)?.toLong()
        if (startMillis == null || endMillis == null || endMillis <= startMillis) {
            result.error("invalid_date_range", "The selected date range is invalid", null)
            return
        }

        val requestedIds = (arguments["providerIds"] as? List<*>)
            ?.mapNotNull { it as? String }
            ?.filter { it in ProviderCatalog.allIds }
            ?.toSet()
            .orEmpty()
        val enabledIds = requestedIds.intersect(enabledProviders().toSet())
        val senders = enabledIds.flatMap { ProviderCatalog.sendersById[it].orEmpty() }.distinct()
        if (senders.isEmpty()) {
            result.success(mapOf("messages" to emptyList<Map<String, Any?>>(), "truncated" to false))
            return
        }

        val selection = buildString {
            append("date >= ? AND date < ? AND address IN (")
            append(senders.joinToString(",") { "?" })
            append(")")
        }
        val selectionArgs = listOf(startMillis.toString(), endMillis.toString()) + senders
        inboxQueryExecutor.execute {
            try {
                val collected = mutableListOf<Map<String, Any?>>()
                var truncated = false
                contentResolver.query(
                    Uri.parse("content://sms/inbox"),
                    arrayOf("address", "date", "body", "sub_id"),
                    selection,
                    selectionArgs.toTypedArray(),
                    "date DESC",
                )?.use { cursor ->
                    val addressColumn = cursor.getColumnIndex("address")
                    val dateColumn = cursor.getColumnIndex("date")
                    val bodyColumn = cursor.getColumnIndex("body")
                    val subscriptionColumn = cursor.getColumnIndex("sub_id")
                    while (cursor.moveToNext()) {
                        if (collected.size >= MAX_HISTORY_SCAN) {
                            truncated = true
                            break
                        }
                        if (addressColumn < 0 || dateColumn < 0 || bodyColumn < 0) continue
                        val sender = cursor.getString(addressColumn).orEmpty()
                        val body = cursor.getString(bodyColumn).orEmpty()
                        val date = cursor.getLong(dateColumn)
                        val subscriptionId = if (
                            subscriptionColumn >= 0 && !cursor.isNull(subscriptionColumn)
                        ) {
                            cursor.getInt(subscriptionColumn)
                        } else {
                            null
                        }
                        collected.add(
                            mapOf(
                                "key" to SmsReceiver.messageKey(sender, date, body),
                                "sender" to sender,
                                "body" to body,
                                "receivedAtMillis" to date,
                                "subscriptionId" to subscriptionId,
                            ),
                        )
                    }
                }
                mainHandler.post {
                    result.success(mapOf("messages" to collected, "truncated" to truncated))
                }
            } catch (error: SecurityException) {
                mainHandler.post {
                    result.error("sms_query_denied", "Android denied access to the SMS inbox", null)
                }
            } catch (error: Exception) {
                mainHandler.post {
                    result.error("sms_query_failed", "Could not scan the selected SMS range", null)
                }
            }
        }
    }

    override fun onDestroy() {
        tts?.stop()
        tts?.shutdown()
        tts = null
        ttsReady = false
        super.onDestroy()
    }

    private fun ensureTtsInitialized(onReady: (() -> Unit)? = null) {
        if (tts != null) {
            if (ttsReady) onReady?.invoke()
            return
        }
        tts = TextToSpeech(applicationContext) { status ->
            ttsReady = status == TextToSpeech.SUCCESS
            if (ttsReady) {
                tts?.setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build(),
                )
                val queued = pendingSpeech
                pendingSpeech = null
                if (queued != null) {
                    speakNow(queued.first, queued.second)
                }
                onReady?.invoke()
            } else {
                pendingSpeech = null
                playPaymentSound()
            }
        }
    }

    private fun speakPayment(text: String, languageCode: String) {
        if (tts == null || !ttsReady) {
            pendingSpeech = text to languageCode
            ensureTtsInitialized()
            return
        }
        speakNow(text, languageCode)
    }

    private fun speakNow(text: String, languageCode: String) {
        val engine = tts ?: return
        val preferredLocale = if (languageCode == "am") Locale("am", "ET") else Locale.US
        var langResult = engine.setLanguage(preferredLocale)
        if (langResult == TextToSpeech.LANG_MISSING_DATA ||
            langResult == TextToSpeech.LANG_NOT_SUPPORTED
        ) {
            langResult = engine.setLanguage(Locale.US)
        }
        if (langResult == TextToSpeech.LANG_MISSING_DATA ||
            langResult == TextToSpeech.LANG_NOT_SUPPORTED
        ) {
            playPaymentSound()
            return
        }
        engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, "ipay-payment-${System.currentTimeMillis()}")
    }

    private fun playPaymentSound() {
        try {
            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
            if (uri != null) {
                val ringtone = RingtoneManager.getRingtone(applicationContext, uri)
                if (ringtone != null) {
                    ringtone.play()
                    return
                }
            }
        } catch (_: Exception) {
            // Fall through to tone generator below.
        }
        try {
            val tone = ToneGenerator(AudioManager.STREAM_NOTIFICATION, 100)
            tone.startTone(ToneGenerator.TONE_PROP_BEEP2, 260)
            mainHandler.postDelayed({ tone.release() }, 400)
        } catch (_: Exception) {
            // Ignore if audio hardware is unavailable.
        }
    }

    private fun preferences() = getSharedPreferences(SMS_PREFERENCES, MODE_PRIVATE)

    private fun readPendingMessages(): List<Map<String, Any?>> = synchronized(SmsReceiver.pendingLock) {
        val pending = JSONArray(preferences().getString(PENDING_MESSAGES_KEY, "[]"))
        buildList {
            for (index in 0 until pending.length()) {
                val item = pending.optJSONObject(index) ?: continue
                add(item.toPlatformMap())
            }
        }
    }

    private fun acknowledgeMessages(keys: Set<String>) = synchronized(SmsReceiver.pendingLock) {
        if (keys.isEmpty()) return@synchronized
        val prefs = preferences()
        val pending = JSONArray(prefs.getString(PENDING_MESSAGES_KEY, "[]"))
        val retained = JSONArray()
        for (index in 0 until pending.length()) {
            val item = pending.optJSONObject(index) ?: continue
            if (item.optString("key") !in keys) retained.put(item)
        }
        prefs.edit().putString(PENDING_MESSAGES_KEY, retained.toString()).commit()
    }

    companion object {
        const val SMS_PREFERENCES = "ipay_sms_preferences"
        const val LISTENING_ENABLED_KEY = "listening_enabled"
        const val PENDING_MESSAGES_KEY = "pending_messages"
        const val ENABLED_PROVIDERS_KEY = "enabled_providers"
        const val ENABLED_DIRECTIONS_KEY = "enabled_directions"
        const val PROVIDER_DIRECTIONS_KEY = "provider_directions"
        const val FOCUS_MODE_ENABLED_KEY = "focus_mode_enabled"
        const val SLIDESHOW_PAUSED_KEY = "slideshow_paused"
        const val PAYMENT_SOUND_ENABLED_KEY = "payment_sound_enabled"
        const val APP_LANGUAGE_KEY = "app_language"
        private val SUPPORTED_LANGUAGES = setOf("en", "am")
        private val SUPPORTED_DIRECTIONS = setOf("incoming", "outgoing")
        private val DEFAULT_DIRECTIONS = setOf("incoming")

        fun readProviderDirections(
            preferences: android.content.SharedPreferences,
        ): Map<String, Set<String>> {
            val raw = preferences.getString(PROVIDER_DIRECTIONS_KEY, null)
            if (!raw.isNullOrBlank()) {
                val json = try {
                    JSONObject(raw)
                } catch (_: Exception) {
                    null
                }
                if (json != null) {
                    return ProviderCatalog.allIds.associateWith { id ->
                        val arr = json.optJSONArray(id)
                        if (arr == null) {
                            DEFAULT_DIRECTIONS
                        } else {
                            buildSet {
                                for (i in 0 until arr.length()) {
                                    val dir = arr.optString(i)
                                    if (dir in SUPPORTED_DIRECTIONS) add(dir)
                                }
                            }
                        }
                    }
                }
            }
            val legacyProviders = preferences.getStringSet(ENABLED_PROVIDERS_KEY, null)
                ?: ProviderCatalog.allIds
            val legacyDirections = preferences.getStringSet(ENABLED_DIRECTIONS_KEY, null)
                ?.filter { it in SUPPORTED_DIRECTIONS }
                ?.toSet()
                ?: DEFAULT_DIRECTIONS
            return ProviderCatalog.allIds.associateWith { id ->
                if (id in legacyProviders) legacyDirections else emptySet()
            }
        }
        const val SMS_METHOD_CHANNEL = "et.ipay.live/sms"
        const val SMS_EVENT_CHANNEL = "et.ipay.live/sms_events"
        private const val SMS_PERMISSION_REQUEST = 7142
        private const val READ_SMS_PERMISSION_REQUEST = 7143
        private const val MAX_HISTORY_SCAN = 5000
        private val inboxQueryExecutor = Executors.newSingleThreadExecutor()
        private val mainHandler = Handler(Looper.getMainLooper())

        @Volatile
        var eventSink: EventChannel.EventSink? = null

        fun publishSms(message: Map<String, Any?>) {
            Handler(Looper.getMainLooper()).post {
                eventSink?.success(message)
            }
        }
    }
}

private fun JSONObject.toPlatformMap(): Map<String, Any?> {
    val result = mutableMapOf<String, Any?>()
    val keys = keys()
    while (keys.hasNext()) {
        val key = keys.next()
        val value = opt(key)
        result[key] = if (value == JSONObject.NULL) null else value
    }
    return result
}
