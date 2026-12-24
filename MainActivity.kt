package PKG_PLACEHOLDER

import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ulysse/background")
            .setMethodCallHandler { call, result ->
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
