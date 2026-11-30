package com.privacylens.app

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.content.ContentValues
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.provider.Settings
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import java.util.Locale

/**
 * Phase 8 — voice output (TTS) and voice commands (STT, beta).
 *
 * What it does, and what it deliberately does NOT do:
 *  - Text-to-speech uses Android's TextToSpeech. The text is
 *    spoken on the device; nothing is sent anywhere. Urdu
 *    (ur-PK) works only when the phone has an Urdu voice
 *    installed (Google TTS voice data). When it is missing,
 *    isLanguageAvailable returns "missingData" and the Flutter
 *    UI offers Roman Urdu with the English voice instead.
 *  - Speech recognition (beta) uses Android's SpeechRecognizer.
 *    It needs the microphone permission (asked at listen time)
 *    and a recognition service on the device (usually the
 *    Google app). When either is missing, listenOnce returns a
 *    plain-language error — the feature is labelled beta in the
 *    UI and never pretends to work when it cannot.
 *  - Preferences (explanation language, voice toggles, app scan
 *    history JSON) live in SharedPreferences "privacylens_prefs"
 *    on the phone only.
 */
class VoicePlugin :
    FlutterPlugin,
    MethodChannel.MethodCallHandler,
    ActivityAware,
    PluginRegistry.RequestPermissionsResultListener {

    companion object {
        private const val PREFS_NAME = "privacylens_prefs"
        private const val REQUEST_RECORD_AUDIO = 3001
        private const val LISTEN_TIMEOUT_MS = 12000L
    }

    private lateinit var channel: MethodChannel
    private lateinit var context: Context
    private var activity: Activity? = null
    private var binding: ActivityPluginBinding? = null

    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var pendingSpeak: (() -> Unit)? = null

    // Premium Edition — sentence-level speech (VoiceController).
    // One pending speakAndWait result at a time; completed by the
    // UtteranceProgressListener with "done" / "error" / "stopped".
    private var pendingSpeakResult: MethodChannel.Result? = null
    private var pendingUtteranceId: String? = null
    private var speechRate: Float = 1.0f

    private var pendingListenResult: MethodChannel.Result? = null
    private var recognizer: SpeechRecognizer? = null
    private var listenTimeout: Runnable? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "com.privacylens/voice")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        shutdownTts()
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
        this.binding = binding
        binding.addRequestPermissionsResultListener(this)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activity = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
        this.binding = binding
        binding.addRequestPermissionsResultListener(this)
    }

    override fun onDetachedFromActivity() {
        binding?.removeRequestPermissionsResultListener(this)
        binding = null
        activity = null
        cancelListen()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isTtsAvailable" -> result.success(ttsEnginePresent())
            "isLanguageAvailable" -> {
                val locale = localeFromTag(call.argument<String>("locale"))
                result.success(languageAvailability(locale))
            }
            "speak" -> {
                val text = call.argument<String>("text")
                val locale = localeFromTag(call.argument<String>("locale"))
                if (text.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENT", "Nothing to speak.", null)
                } else {
                    speak(text, locale, result)
                }
            }
            "stopSpeaking" -> {
                tts?.stop()
                completePendingSpeak("stopped")
                result.success(true)
            }
            "speakAndWait" -> {
                val text = call.argument<String>("text")
                val locale = localeFromTag(call.argument<String>("locale"))
                val rate = call.argument<Double>("rate")?.toFloat() ?: speechRate
                if (text.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENT", "Nothing to speak.", null)
                } else {
                    speakAndWait(text, locale, rate, result)
                }
            }
            "setSpeechRate" -> {
                val rate = call.argument<Double>("rate")?.toFloat() ?: 1.0f
                speechRate = rate.coerceIn(0.5f, 2.0f)
                tts?.setSpeechRate(speechRate)
                result.success(true)
            }
            "openTtsSettings" -> {
                val act = activity
                if (act == null) {
                    result.error("NO_ACTIVITY", "Open PrivacyLens and try again.", null)
                } else {
                    val intent = Intent("com.android.settings.TTS_SETTINGS")
                    if (intent.resolveActivity(act.packageManager) != null) {
                        act.startActivity(intent)
                    } else {
                        act.startActivity(Intent(Settings.ACTION_SETTINGS))
                    }
                    result.success(true)
                }
            }
            "saveImage" -> {
                val name = call.argument<String>("name")
                val bytes = call.argument<ByteArray>("bytes")
                if (name.isNullOrBlank() || bytes == null) {
                    result.error("INVALID_ARGUMENT", "Image name and data are required.", null)
                } else {
                    result.success(saveImageToGallery(name, bytes))
                }
            }
            "isSttAvailable" -> result.success(SpeechRecognizer.isRecognitionAvailable(context))
            "listenOnce" -> startListening(result)
            "getPreference" -> {
                val key = call.argument<String>("key")
                if (key.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENT", "key is required.", null)
                } else {
                    val value = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                        .getString(key, null)
                    result.success(value)
                }
            }
            "setPreference" -> {
                val key = call.argument<String>("key")
                val value = call.argument<String>("value")
                if (key.isNullOrBlank() || value == null) {
                    result.error("INVALID_ARGUMENT", "key and value are required.", null)
                } else {
                    context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                        .edit().putString(key, value).apply()
                    result.success(true)
                }
            }
            else -> result.notImplemented()
        }
    }

    // ---- Text-to-speech ----

    private fun ttsEnginePresent(): Boolean {
        // Synchronous check: does the system have any app that
        // answers the TTS data check? That is the TTS engine.
        val intent = Intent(TextToSpeech.Engine.ACTION_CHECK_TTS_DATA)
        val activities =
            context.packageManager.queryIntentActivities(intent, 0)
        return activities.isNotEmpty()
    }

    private fun ensureTts(onReady: () -> Unit) {
        if (ttsReady) {
            onReady()
            return
        }
        if (tts != null) {
            // Init in progress — queue behind it.
            pendingSpeak = onReady
            return
        }
        pendingSpeak = onReady
        tts = TextToSpeech(context) { status ->
            ttsReady = status == TextToSpeech.SUCCESS
            if (ttsReady) {
                installUtteranceListener(tts!!)
                tts!!.setSpeechRate(speechRate)
            }
            val pending = pendingSpeak
            pendingSpeak = null
            // Runs exactly once: the callback is the only caller.
            pending?.invoke()
        }
    }

    private fun speak(text: String, locale: Locale, result: MethodChannel.Result) {
        ensureTts {
            val engine = tts
            if (engine == null || !ttsReady) {
                mainHandler.post {
                    result.error(
                        "TTS_UNAVAILABLE",
                        "Voice output is not available on this phone.",
                        null,
                    )
                }
                return@ensureTts
            }
            val availability = engine.isLanguageAvailable(locale)
            if (availability == TextToSpeech.LANG_MISSING_DATA ||
                availability == TextToSpeech.LANG_NOT_SUPPORTED
            ) {
                mainHandler.post {
                    result.error(
                        "LANGUAGE_UNAVAILABLE",
                        "This language voice is not installed on this phone. Try Roman Urdu instead.",
                        null,
                    )
                }
                return@ensureTts
            }
            engine.language = locale
            engine.setSpeechRate(0.95f)
            val status = engine.speak(
                text,
                TextToSpeech.QUEUE_FLUSH,
                null,
                "privacylens-${System.currentTimeMillis()}",
            )
            mainHandler.post { result.success(status == TextToSpeech.SUCCESS) }
        }
    }

    private fun languageAvailability(locale: Locale): String {
        val engine = tts
        if (engine == null || !ttsReady) {
            // Without an engine we cannot ask; report unknown and
            // let speak() give the real answer when it tries.
            ensureTts {}
            return "unknown"
        }
        return when (engine.isLanguageAvailable(locale)) {
            TextToSpeech.LANG_AVAILABLE,
            TextToSpeech.LANG_COUNTRY_AVAILABLE,
            TextToSpeech.LANG_COUNTRY_VAR_AVAILABLE -> "available"
            TextToSpeech.LANG_MISSING_DATA -> "missingData"
            TextToSpeech.LANG_NOT_SUPPORTED -> "notSupported"
            else -> "unknown"
        }
    }

    private fun shutdownTts() {
        completePendingSpeak("stopped")
        tts?.stop()
        tts?.shutdown()
        tts = null
        ttsReady = false
        pendingSpeak = null
    }

    /** Speaks one sentence and completes the result only when the
     * utterance finishes, errors, or is stopped. The Dart
     * VoiceController awaits this per sentence, which is what makes
     * Pause (stop + remember the sentence) and Resume (continue
     * from the next sentence) real instead of fake. */
    private fun speakAndWait(
        text: String,
        locale: Locale,
        rate: Float,
        result: MethodChannel.Result,
    ) {
        ensureTts {
            val engine = tts
            if (engine == null || !ttsReady) {
                mainHandler.post {
                    result.error("TTS_UNAVAILABLE", "Voice output is not available on this phone.", null)
                }
                return@ensureTts
            }
            val availability = engine.isLanguageAvailable(locale)
            if (availability == TextToSpeech.LANG_MISSING_DATA ||
                availability == TextToSpeech.LANG_NOT_SUPPORTED
            ) {
                mainHandler.post {
                    result.error(
                        "LANGUAGE_UNAVAILABLE",
                        "This language voice is not installed on this phone. Try Roman Urdu instead.",
                        null,
                    )
                }
                return@ensureTts
            }
            engine.language = locale
            engine.setSpeechRate(rate)
            val utteranceId = "pl-${System.currentTimeMillis()}"
            pendingSpeakResult = result
            pendingUtteranceId = utteranceId
            engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, utteranceId)
        }
    }

    private fun completePendingSpeak(status: String) {
        val pending = pendingSpeakResult ?: return
        pendingSpeakResult = null
        pendingUtteranceId = null
        mainHandler.post { pending.success(status) }
    }

    private fun installUtteranceListener(engine: TextToSpeech) {
        engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(utteranceId: String?) = Unit
            override fun onDone(utteranceId: String?) {
                if (utteranceId == pendingUtteranceId) completePendingSpeak("done")
            }
            override fun onError(utteranceId: String?) {
                if (utteranceId == pendingUtteranceId) completePendingSpeak("error")
            }
            override fun onStop(utteranceId: String?, interrupted: Boolean) {
                if (utteranceId == pendingUtteranceId) completePendingSpeak("stopped")
            }
        })
    }

    /** Saves a PNG into Pictures/PrivacyLens via MediaStore
     * (API 29+: no storage permission needed for the app's own
     * inserts). Returns the display name, or null on failure. */
    private fun saveImageToGallery(name: String, bytes: ByteArray): String? {
        return try {
            val values = ContentValues().apply {
                put(MediaStore.Images.Media.DISPLAY_NAME, name)
                put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/PrivacyLens")
                    put(MediaStore.Images.Media.IS_PENDING, 1)
                }
            }
            val resolver = context.contentResolver
            val uri: Uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                ?: return null
            resolver.openOutputStream(uri)?.use { it.write(bytes) }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                values.clear()
                values.put(MediaStore.Images.Media.IS_PENDING, 0)
                resolver.update(uri, values, null, null)
            }
            name
        } catch (_: Exception) {
            null
        }
    }

    private fun localeFromTag(tag: String?): Locale {
        return when (tag) {
            "ur-PK" -> Locale("ur", "PK")
            "en-US" -> Locale.US
            else -> Locale.US
        }
    }

    // ---- Speech recognition (beta) ----

    private fun startListening(result: MethodChannel.Result) {
        val act = activity
        if (act == null) {
            result.error(
                "NO_ACTIVITY",
                "Open PrivacyLens and try again — voice commands need a visible screen.",
                null,
            )
            return
        }
        if (pendingListenResult != null) {
            result.error("IN_PROGRESS", "Already listening. Please wait.", null)
            return
        }
        if (!SpeechRecognizer.isRecognitionAvailable(context)) {
            result.error(
                "NOT_AVAILABLE",
                "Voice commands are not available on this phone — no speech recognition service was found.",
                null,
            )
            return
        }
        if (ContextCompat.checkSelfPermission(act, Manifest.permission.RECORD_AUDIO)
            != PackageManager.PERMISSION_GRANTED
        ) {
            pendingListenResult = result
            ActivityCompat.requestPermissions(
                act,
                arrayOf(Manifest.permission.RECORD_AUDIO),
                REQUEST_RECORD_AUDIO,
            )
            return
        }
        beginRecognition(result)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != REQUEST_RECORD_AUDIO) return false
        val result = pendingListenResult ?: return false
        pendingListenResult = null
        if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
            beginRecognition(result)
        } else {
            result.error(
                "PERMISSION_DENIED",
                "Microphone permission was not allowed, so voice commands cannot listen.",
                null,
            )
        }
        return true
    }

    private fun beginRecognition(result: MethodChannel.Result) {
        pendingListenResult = result
        val rec = SpeechRecognizer.createSpeechRecognizer(context)
        recognizer = rec
        val timeout = Runnable {
            finishListenError(
                "NO_SPEECH",
                "Nothing was heard. Try again and speak clearly.",
            )
        }
        listenTimeout = timeout
        mainHandler.postDelayed(timeout, LISTEN_TIMEOUT_MS)
        rec.setRecognitionListener(object : RecognitionListener {
            override fun onReadyForSpeech(params: Bundle?) = Unit
            override fun onBeginningOfSpeech() = Unit
            override fun onRmsChanged(rmsdB: Float) = Unit
            override fun onBufferReceived(buffer: ByteArray?) = Unit
            override fun onEndOfSpeech() = Unit
            override fun onPartialResults(partialResults: Bundle?) = Unit
            override fun onEvent(eventType: Int, params: Bundle?) = Unit
            override fun onError(error: Int) {
                val message = when (error) {
                    SpeechRecognizer.ERROR_NO_MATCH ->
                        "Nothing was understood. Try one of the example phrases."
                    SpeechRecognizer.ERROR_SPEECH_TIMEOUT ->
                        "Nothing was heard. Try again and speak clearly."
                    SpeechRecognizer.ERROR_NETWORK,
                    SpeechRecognizer.ERROR_NETWORK_TIMEOUT ->
                        "Speech recognition needs internet on this phone and could not reach it."
                    SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS ->
                        "Microphone permission was not allowed, so voice commands cannot listen."
                    else -> "Voice commands could not listen right now."
                }
                finishListenError("RECOGNITION_ERROR", message)
            }

            override fun onResults(results: Bundle?) {
                val matches =
                    results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                finishListenSuccess(matches?.firstOrNull())
            }
        })
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(
                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM,
            )
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "en-US")
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 3)
        }
        rec.startListening(intent)
    }

    private fun finishListenSuccess(text: String?) {
        val result = pendingListenResult ?: return
        pendingListenResult = null
        cancelTimeout()
        runCatching { recognizer?.destroy() }
        recognizer = null
        result.success(text)
    }

    private fun finishListenError(code: String, message: String) {
        val result = pendingListenResult ?: return
        pendingListenResult = null
        cancelTimeout()
        runCatching { recognizer?.destroy() }
        recognizer = null
        result.error(code, message, null)
    }

    private fun cancelTimeout() {
        listenTimeout?.let { mainHandler.removeCallbacks(it) }
        listenTimeout = null
    }

    private fun cancelListen() {
        if (pendingListenResult != null) {
            finishListenError("CANCELLED", "Listening was stopped.")
        }
    }
}

