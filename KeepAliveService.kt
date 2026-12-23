package PKG_PLACEHOLDER

import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager

/**
 * Service au premier plan : garde l'appli active pendant qu'Ulysse écrit sa réponse,
 * même si tu quittes l'écran. Il s'arrête dès que la réponse est terminée.
 */
class KeepAliveService : Service() {
    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val title = intent?.getStringExtra("title") ?: "Ulysse écrit sa réponse…"
        val text = intent?.getStringExtra("text") ?: "Touche pour revenir à la conversation."
        UlysseNotif.ensureChannels(this)
        val notification = UlysseNotif.build(this, UlysseNotif.CHANNEL_WORK, title, text, true)
        if (Build.VERSION.SDK_INT >= 29) {
            startForeground(
                UlysseNotif.ID_WORK,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
            )
        } else {
            startForeground(UlysseNotif.ID_WORK, notification)
        }
        if (wakeLock == null) {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            val lock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "ulysse:generation")
            lock.acquire(5 * 60 * 1000L)
            wakeLock = lock
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        val lock = wakeLock
        if (lock != null && lock.isHeld) lock.release()
        wakeLock = null
        super.onDestroy()
    }
}
