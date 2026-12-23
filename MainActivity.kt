package PKG_PLACEHOLDER

import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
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
