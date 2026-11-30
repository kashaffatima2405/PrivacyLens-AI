package com.privacylens.app

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.pdf.PdfRenderer
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.provider.OpenableColumns
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import com.google.android.gms.tasks.Tasks
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.TimeUnit

/**
 * Phase 5 — document and screenshot scanner (native side).
 *
 * What it does, and what it deliberately does NOT do:
 *  - Picks an image or a PDF with the Android system picker
 *    (ACTION_OPEN_DOCUMENT). The user chooses the file; nothing
 *    is read without that choice. No storage permission is needed
 *    for the picker on Android 13+.
 *  - OCR runs ON THE DEVICE with ML Kit (com.google.mlkit:
 *    text-recognition, bundled model). Extracted text is returned
 *    to the Flutter UI for the user to review and edit. It is
 *    only sent to the backend / Gemini after a separate consent
 *    dialog in the app.
 *  - PDFs are rendered page by page with Android's built-in
 *    PdfRenderer and OCR'd the same way. Limits: 10 MB file,
 *    20 pages. Encrypted or unreadable PDFs return an error
 *    instead of invented text.
 *  - Scan history is a small local list in SharedPreferences
 *    (title, kind, summary, time). It never leaves the phone,
 *    and the user can clear it from the Scanner tab.
 *  - Screen capture (MediaProjection) is NOT implemented here.
 *    It needs a foreground service and a system consent dialog,
 *    and could not be made reliable within the deadline. The
 *    Scanner tab says so honestly instead of faking it.
 */
class ScannerPlugin :
    FlutterPlugin,
    MethodChannel.MethodCallHandler,
    ActivityAware,
    PluginRegistry.ActivityResultListener {

    companion object {
        private const val REQUEST_PICK_IMAGE = 2001
        private const val REQUEST_PICK_PDF = 2002
        private const val MAX_FILE_BYTES = 10L * 1024L * 1024L // 10 MB
        private const val MAX_PDF_PAGES = 20
        private const val OCR_TIMEOUT_SECONDS = 30L
        private const val HISTORY_PREFS = "privacylens_scans"
        private const val HISTORY_KEY = "history"
        private const val MAX_HISTORY_ITEMS = 50
    }

    private lateinit var channel: MethodChannel
    private lateinit var context: Context
    private var activity: Activity? = null
    private var binding: ActivityPluginBinding? = null
    private var pendingPickResult: MethodChannel.Result? = null
    private var pendingPickKind: String? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "com.privacylens/scanner")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
        this.binding = binding
        binding.addActivityResultListener(this)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activity = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
        this.binding = binding
        binding.addActivityResultListener(this)
    }

    override fun onDetachedFromActivity() {
        binding?.removeActivityResultListener(this)
        binding = null
        activity = null
        pendingPickResult = null
        pendingPickKind = null
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST_PICK_IMAGE && requestCode != REQUEST_PICK_PDF) {
            return false
        }
        val result = pendingPickResult ?: return false
        pendingPickResult = null
        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            // Cancelled: null means "no file chosen", not an error.
            result.success(null)
            return true
        }
        val uri = data.data!!
        val kind = pendingPickKind ?: "image"
        pendingPickKind = null
        runInBackground(result) { copyPickedFile(uri, kind) }
        return true
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "pickImage" -> pickFile(result, "image/*", REQUEST_PICK_IMAGE, "image")
            "pickPdf" -> pickFile(result, "application/pdf", REQUEST_PICK_PDF, "pdf")
            "extractTextFromImage" -> {
                val path = call.argument<String>("path")
                if (path.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENT", "path is required.", null)
                } else {
                    runInBackground(result) {
                        mapOf<String, Any?>(
                            "text" to ocrImage(File(path)),
                            "pagesProcessed" to 1,
                            "totalPages" to 1,
                            "truncated" to false,
                        )
                    }
                }
            }
            "extractTextFromPdf" -> {
                val path = call.argument<String>("path")
                if (path.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENT", "path is required.", null)
                } else {
                    runInBackground(result) { ocrPdf(File(path)) }
                }
            }
            "getScanHistory" -> result.success(readHistory())
            "saveScanHistoryItem" -> {
                val item = call.argument<Map<String, Any?>>("item")
                if (item == null) {
                    result.error("INVALID_ARGUMENT", "item is required.", null)
                } else {
                    result.success(saveHistoryItem(item))
                }
            }
            "clearScanHistory" -> {
                context.getSharedPreferences(HISTORY_PREFS, Context.MODE_PRIVATE)
                    .edit().remove(HISTORY_KEY).apply()
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private fun pickFile(
        result: MethodChannel.Result,
        mimeType: String,
        requestCode: Int,
        kind: String,
    ) {
        val act = activity
        if (act == null) {
            result.error(
                "NO_ACTIVITY",
                "Open PrivacyLens and try again — Android needs a visible screen to open the file picker.",
                null,
            )
            return
        }
        if (pendingPickResult != null) {
            result.error("IN_PROGRESS", "A file picker is already open.", null)
            return
        }
        pendingPickResult = result
        pendingPickKind = kind
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = mimeType
        }
        act.startActivityForResult(Intent.createChooser(intent, "Choose a file"), requestCode)
    }

    /** Copies the picked content URI into the app cache and returns its path. */
    private fun copyPickedFile(uri: Uri, kind: String): String {
        val resolver = context.contentResolver
        val size = runCatching {
            resolver.query(uri, arrayOf(OpenableColumns.SIZE), null, null, null)?.use { cursor ->
                if (cursor.moveToFirst()) cursor.getLong(0) else -1L
            } ?: -1L
        }.getOrDefault(-1L)
        if (size > MAX_FILE_BYTES) {
            throw IllegalArgumentException(
                "That file is over 10 MB. Choose a smaller file.",
            )
        }
        val displayName = runCatching {
            resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
                if (cursor.moveToFirst()) cursor.getString(0) else null
            }
        }.getOrNull()
        val dir = File(context.cacheDir, "scans").apply { mkdirs() }
        val safeName = (displayName ?: "scan").replace(Regex("[^A-Za-z0-9._-]"), "_")
        val out = File(dir, "${System.currentTimeMillis()}_$safeName")
        var copied = 0L
        resolver.openInputStream(uri)?.use { input ->
            FileOutputStream(out).use { output ->
                val buffer = ByteArray(8192)
                var read: Int
                while (input.read(buffer).also { read = it } != -1) {
                    copied += read
                    if (copied > MAX_FILE_BYTES) {
                        out.delete()
                        throw IllegalArgumentException(
                            "That file is over 10 MB. Choose a smaller file.",
                        )
                    }
                    output.write(buffer, 0, read)
                }
            }
        } ?: throw IllegalStateException("Could not read the selected file.")
        return out.absolutePath
    }

    /** Runs ML Kit OCR on one image file, on a background thread. */
    private fun ocrImage(file: File): String {
        val recognizer = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
        try {
            val image = InputImage.fromFilePath(context, Uri.fromFile(file))
            val visionText = Tasks.await(recognizer.process(image), OCR_TIMEOUT_SECONDS, TimeUnit.SECONDS)
            return visionText.text.trim()
        } finally {
            recognizer.close()
        }
    }

    /** Renders PDF pages to bitmaps and OCRs each one. */
    private fun ocrPdf(file: File): Map<String, Any?> {
        val pfd = ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
        val renderer = PdfRenderer(pfd)
        val totalPages = renderer.pageCount
        val pagesToRead = minOf(totalPages, MAX_PDF_PAGES)
        val texts = mutableListOf<String>()
        try {
            for (index in 0 until pagesToRead) {
                renderer.openPage(index).use { page ->
                    val scale = 2.0f
                    val width = (page.width * scale).toInt().coerceAtMost(2048)
                    val height = (page.height * scale).toInt().coerceAtMost(2048)
                    val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                    page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                    val recognizer = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
                    try {
                        val image = InputImage.fromBitmap(bitmap, 0)
                        val visionText = Tasks.await(
                            recognizer.process(image), OCR_TIMEOUT_SECONDS, TimeUnit.SECONDS,
                        )
                        val pageText = visionText.text.trim()
                        if (pageText.isNotEmpty()) {
                            texts.add("--- Page ${index + 1} ---\n$pageText")
                        }
                    } finally {
                        recognizer.close()
                        bitmap.recycle()
                    }
                }
            }
        } finally {
            renderer.close()
            pfd.close()
        }
        return mapOf<String, Any?>(
            "text" to texts.joinToString("\n\n"),
            "pagesProcessed" to pagesToRead,
            "totalPages" to totalPages,
            "truncated" to (totalPages > MAX_PDF_PAGES),
        )
    }

    private fun readHistory(): List<Map<String, Any?>> {
        val raw = context.getSharedPreferences(HISTORY_PREFS, Context.MODE_PRIVATE)
            .getString(HISTORY_KEY, null) ?: return emptyList()
        return runCatching {
            val array = JSONArray(raw)
            (0 until array.length()).mapNotNull { i ->
                val obj = array.optJSONObject(i) ?: return@mapNotNull null
                mapOf<String, Any?>(
                    "id" to obj.optString("id"),
                    "kind" to obj.optString("kind"),
                    "title" to obj.optString("title"),
                    "summary" to obj.optString("summary"),
                    "timestamp" to obj.optString("timestamp"),
                )
            }
        }.getOrDefault(emptyList())
    }

    private fun saveHistoryItem(item: Map<String, Any?>): Boolean {
        val prefs = context.getSharedPreferences(HISTORY_PREFS, Context.MODE_PRIVATE)
        val current = readHistory().toMutableList()
        val obj = JSONObject()
        obj.put("id", item["id"] ?: System.currentTimeMillis().toString())
        obj.put("kind", item["kind"] ?: "")
        obj.put("title", item["title"] ?: "")
        obj.put("summary", item["summary"] ?: "")
        obj.put("timestamp", item["timestamp"] ?: java.time.Instant.now().toString())
        current.add(0, mapOf<String, Any?>(
            "id" to obj.optString("id"),
            "kind" to obj.optString("kind"),
            "title" to obj.optString("title"),
            "summary" to obj.optString("summary"),
            "timestamp" to obj.optString("timestamp"),
        ))
        val trimmed = current.take(MAX_HISTORY_ITEMS)
        val array = JSONArray()
        for (entry in trimmed) {
            val o = JSONObject()
            o.put("id", entry["id"])
            o.put("kind", entry["kind"])
            o.put("title", entry["title"])
            o.put("summary", entry["summary"])
            o.put("timestamp", entry["timestamp"])
            array.put(o)
        }
        prefs.edit().putString(HISTORY_KEY, array.toString()).apply()
        return true
    }

    /** Runs [block] off the main thread and delivers its value/error on the main thread. */
    private fun runInBackground(result: MethodChannel.Result, block: () -> Any?) {
        val mainHandler = Handler(Looper.getMainLooper())
        Thread {
            try {
                val value = block()
                mainHandler.post { result.success(value) }
            } catch (e: IllegalArgumentException) {
                mainHandler.post { result.error("INVALID_FILE", e.message, null) }
            } catch (e: Exception) {
                mainHandler.post {
                    result.error("CHANNEL_ERROR", e.message ?: "Unknown native error.", null)
                }
            }
        }.start()
    }
}
