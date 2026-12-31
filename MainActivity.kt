package PKG_PLACEHOLDER

import android.app.KeyguardManager
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.ParcelFileDescriptor
import android.provider.AlarmClock
import android.provider.CalendarContract
import android.provider.OpenableColumns
import android.provider.MediaStore
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.Locale

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var pendingSpeech: String? = null
    private var initialData: Map<String, Any?>? = null
    private var pendingAuth: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (savedInstanceState == null) {
            initialData = parseIntent(intent)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val d = parseIntent(intent)
        if (d != null) {
            channel?.invokeMethod("incoming", d)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ulysse/background")
        channel = ch
        ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        startKeepAlive(call.argument<String>("title"), call.argument<String>("text"))
                        result.success(true)
                    }
                    "stop" -> {
                        try {
                            stopService(Intent(this, KeepAliveService::class.java))
                        } catch (e: Exception) {
                        }
                        result.success(true)
                    }
                    "notify" -> {
                        val title = call.argument<String>("title") ?: "Ulysse"
                        val body = call.argument<String>("body") ?: ""
                        try {
                            UlysseNotif.showDone(this, title, body)
                        } catch (e: Exception) {
                        }
                        result.success(true)
                    }
                    "speak" -> {
                        speak(call.argument<String>("text") ?: "")
                        result.success(true)
                    }
                    "stopSpeaking" -> {
                        try {
                            tts?.stop()
                        } catch (e: Exception) {
                        }
                        result.success(true)
                    }
                    "share" -> {
                        val text = call.argument<String>("text") ?: ""
                        try {
                            val send = Intent(Intent.ACTION_SEND)
                            send.type = "text/plain"
                            send.putExtra(Intent.EXTRA_TEXT, text)
                            startActivity(Intent.createChooser(send, null))
                        } catch (e: Exception) {
                        }
                        result.success(true)
                    }
                    "saveImage" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val name = call.argument<String>("name") ?: "ulysse.jpg"
                        val mime = call.argument<String>("mime") ?: "image/jpeg"
                        result.success(if (bytes != null) saveImage(bytes, name, mime) else false)
                    }
                    "getInitial" -> {
                        val d = initialData
                        initialData = null
                        result.success(d)
                    }
                    "renderPdf" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val maxPages = call.argument<Int>("maxPages") ?: 4
                        result.success(if (bytes != null) renderPdf(bytes, maxPages) else ArrayList<ByteArray>())
                    }
                    "phoneAction" -> {
                        @Suppress("UNCHECKED_CAST")
                        val args = (call.arguments as? Map<String, Any?>) ?: HashMap<String, Any?>()
                        result.success(phoneAction(args))
                    }
                    "deviceAuth" -> {
                        if (Build.VERSION.SDK_INT < 23) {
                            result.success(false)
                        } else {
                            val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
                            if (!km.isDeviceSecure) {
                                result.success(false)
                            } else {
                                val i = km.createConfirmDeviceCredentialIntent("Ulysse", "Déverrouille Ulysse")
                                if (i == null) {
                                    result.success(false)
                                } else {
                                    pendingAuth = result
                                    startActivityForResult(i, 7788)
                                }
                            }
                        }
                    }
                    "requestPermission" -> {
                        if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission("android.permission.POST_NOTIFICATIONS") !=
                            PackageManager.PERMISSION_GRANTED
                        ) {
                            requestPermissions(arrayOf("android.permission.POST_NOTIFICATIONS"), 4242)
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == 7788) {
            pendingAuth?.success(resultCode == RESULT_OK)
            pendingAuth = null
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    @Suppress("DEPRECATION")
    private fun parseIntent(i: Intent?): Map<String, Any?>? {
        if (i == null) return null
        val shortcut = i.getStringExtra("shortcut")
        if (shortcut != null) {
            return mapOf("type" to "shortcut", "action" to shortcut)
        }
        val action = i.action
        if (action != Intent.ACTION_SEND && action != Intent.ACTION_SEND_MULTIPLE) return null
        val uris = ArrayList<Uri>()
        if (action == Intent.ACTION_SEND) {
            val u = i.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
            if (u != null) uris.add(u)
        } else {
            val list = i.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)
            if (list != null) uris.addAll(list)
        }
        val files = ArrayList<Map<String, Any?>>()
        for (u in uris.take(5)) {
            val f = readUri(u)
            if (f != null) files.add(f)
        }
        val text = i.getStringExtra(Intent.EXTRA_TEXT)
        if (text == null && files.isEmpty()) return null
        return mapOf("type" to "share", "text" to text, "files" to files)
    }

    private fun readUri(u: Uri): Map<String, Any?>? {
        return try {
            val stream = contentResolver.openInputStream(u)
            if (stream == null) {
                null
            } else {
                val bytes = stream.use { it.readBytes() }
                if (bytes.size > 9 * 1024 * 1024) {
                    null
                } else {
                    var name = "fichier"
                    val c = contentResolver.query(u, null, null, null, null)
                    if (c != null) {
                        if (c.moveToFirst()) {
                            val idx = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                            if (idx >= 0) {
                                val n = c.getString(idx)
                                if (n != null) name = n
                            }
                        }
                        c.close()
                    }
                    mapOf("name" to name, "mime" to (contentResolver.getType(u) ?: ""), "bytes" to bytes)
                }
            }
        } catch (e: Exception) {
            null
        }
    }

    private fun phoneAction(args: Map<String, Any?>): Boolean {
        return try {
            val type = args["type"] as? String ?: ""
            val intent: Intent
            when (type) {
                "alarm" -> {
                    intent = Intent(AlarmClock.ACTION_SET_ALARM)
                    intent.putExtra(AlarmClock.EXTRA_HOUR, (args["hour"] as? Number)?.toInt() ?: 7)
                    intent.putExtra(AlarmClock.EXTRA_MINUTES, (args["minute"] as? Number)?.toInt() ?: 0)
                    intent.putExtra(AlarmClock.EXTRA_MESSAGE, args["label"] as? String ?: "")
                    intent.putExtra(AlarmClock.EXTRA_SKIP_UI, false)
                }
                "timer" -> {
                    intent = Intent(AlarmClock.ACTION_SET_TIMER)
                    intent.putExtra(AlarmClock.EXTRA_LENGTH, (args["seconds"] as? Number)?.toInt() ?: 60)
                    intent.putExtra(AlarmClock.EXTRA_MESSAGE, args["label"] as? String ?: "")
                    intent.putExtra(AlarmClock.EXTRA_SKIP_UI, false)
                }
                else -> {
                    intent = Intent(Intent.ACTION_INSERT)
                    intent.data = CalendarContract.Events.CONTENT_URI
                    intent.putExtra(CalendarContract.Events.TITLE, args["title"] as? String ?: "")
                    intent.putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, (args["begin"] as? Number)?.toLong() ?: 0L)
                    intent.putExtra(CalendarContract.EXTRA_EVENT_END_TIME, (args["end"] as? Number)?.toLong() ?: 0L)
                    intent.putExtra(CalendarContract.Events.EVENT_LOCATION, args["location"] as? String ?: "")
                    intent.putExtra(CalendarContract.Events.DESCRIPTION, args["description"] as? String ?: "")
                }
            }
            startActivity(intent)
            true
        } catch (e: Exception) {
            false
        }
    }

    private fun renderPdf(bytes: ByteArray, maxPages: Int): ArrayList<ByteArray> {
        val out = ArrayList<ByteArray>()
        val file = File.createTempFile("ulysse_pdf", ".pdf", cacheDir)
        try {
            file.writeBytes(bytes)
            val fd = ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
            val renderer = PdfRenderer(fd)
            val count = if (renderer.pageCount < maxPages) renderer.pageCount else maxPages
            for (i in 0 until count) {
                val page = renderer.openPage(i)
                val w = 1100
                val h = (page.height.toFloat() * w.toFloat() / page.width.toFloat()).toInt()
                val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
                bmp.eraseColor(Color.WHITE)
                page.render(bmp, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                page.close()
                val stream = ByteArrayOutputStream()
                bmp.compress(Bitmap.CompressFormat.JPEG, 80, stream)
                out.add(stream.toByteArray())
                bmp.recycle()
            }
            renderer.close()
            fd.close()
        } catch (e: Exception) {
        } finally {
            file.delete()
        }
        return out
    }

    private fun notifyTtsDone() {
        runOnUiThread {
            channel?.invokeMethod("ttsDone", null)
        }
    }

    private fun speak(text: String) {
        if (text.isBlank()) {
            notifyTtsDone()
            return
        }
        if (!ttsReady) {
            pendingSpeech = text
            if (tts == null) {
                tts = TextToSpeech(this) { status ->
                    val engine = tts
                    if (status == TextToSpeech.SUCCESS && engine != null) {
                        val r = engine.setLanguage(Locale.FRENCH)
                        if (r == TextToSpeech.LANG_MISSING_DATA || r == TextToSpeech.LANG_NOT_SUPPORTED) {
                            engine.setLanguage(Locale.getDefault())
                        }
                        engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                            override fun onStart(utteranceId: String?) {}
                            override fun onDone(utteranceId: String?) {
                                if (utteranceId == "ulysse_last") notifyTtsDone()
                            }
                            override fun onError(utteranceId: String?) {
                                notifyTtsDone()
                            }
                        })
                        ttsReady = true
                        val p = pendingSpeech
                        pendingSpeech = null
                        if (p != null) speakNow(engine, p)
                    } else {
                        notifyTtsDone()
                    }
                }
            }
            return
        }
        val engine = tts
        if (engine != null) speakNow(engine, text)
    }

    private fun speakNow(engine: TextToSpeech, text: String) {
        val chunks = ArrayList<String>()
        var rest = text.trim()
        while (rest.length > 3000) {
            var cut = rest.lastIndexOf('.', 3000)
            if (cut < 1000) cut = rest.lastIndexOf(' ', 3000)
            if (cut < 1) cut = 3000
            chunks.add(rest.substring(0, cut + 1))
            rest = rest.substring(cut + 1).trim()
        }
        if (rest.isNotEmpty()) chunks.add(rest)
        for (i in chunks.indices) {
            val id = if (i == chunks.size - 1) "ulysse_last" else "ulysse_part"
            val mode = if (i == 0) TextToSpeech.QUEUE_FLUSH else TextToSpeech.QUEUE_ADD
            engine.speak(chunks[i], mode, null, id)
        }
    }

    override fun onDestroy() {
        try {
            tts?.stop()
            tts?.shutdown()
        } catch (e: Exception) {
        }
        super.onDestroy()
    }

    private fun saveImage(bytes: ByteArray, name: String, mime: String): Boolean {
        return try {
            val values = ContentValues()
            values.put(MediaStore.Images.Media.DISPLAY_NAME, name)
            values.put(MediaStore.Images.Media.MIME_TYPE, mime)
            if (Build.VERSION.SDK_INT >= 29) {
                values.put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/Ulysse")
            }
            val uri = contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
            if (uri == null) {
                false
            } else {
                val out = contentResolver.openOutputStream(uri)
                if (out == null) {
                    false
                } else {
                    out.write(bytes)
                    out.close()
                    true
                }
            }
        } catch (e: Exception) {
            false
        }
    }

    private fun startKeepAlive(title: String?, text: String?) {
        try {
            val intent = Intent(this, KeepAliveService::class.java)
            if (title != null) intent.putExtra("title", title)
            if (text != null) intent.putExtra("text", text)
            if (Build.VERSION.SDK_INT >= 26) {
                startForegroundService(intent)
            } else {
                startService(intent)
            }
        } catch (e: Exception) {
            // Service impossible à démarrer : la réponse continue tant que l'appli reste ouverte.
        }
    }
}
