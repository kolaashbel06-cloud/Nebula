package PKG_PLACEHOLDER

import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.MediaStore
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var pendingSpeech: String? = null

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
