package PKG_PLACEHOLDER

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build

/** Notifications d'Ulysse : « réponse en cours » (service) et « Ulysse a répondu ». */
object UlysseNotif {
    const val CHANNEL_WORK = "ulysse_working"
    const val CHANNEL_DONE = "ulysse_done"
    const val ID_WORK = 4201
    const val ID_DONE = 4202

    fun ensureChannels(ctx: Context) {
        if (Build.VERSION.SDK_INT < 26) return
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val work = NotificationChannel(CHANNEL_WORK, "Réponse en cours", NotificationManager.IMPORTANCE_LOW)
        work.description = "Garde Ulysse actif pendant qu'il écrit sa réponse."
        val done = NotificationChannel(CHANNEL_DONE, "Réponses d'Ulysse", NotificationManager.IMPORTANCE_HIGH)
        done.description = "Te prévient quand Ulysse a fini de répondre."
        nm.createNotificationChannel(work)
        nm.createNotificationChannel(done)
    }

    private fun smallIcon(ctx: Context): Int {
        val id = ctx.resources.getIdentifier("ic_stat_ulysse", "drawable", ctx.packageName)
        return if (id != 0) id else ctx.applicationInfo.icon
    }

    private fun openApp(ctx: Context): PendingIntent {
        val launch = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName) ?: Intent()
        launch.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED
        return PendingIntent.getActivity(
            ctx, 0, launch,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
    }

    fun build(ctx: Context, channel: String, title: String, text: String, ongoing: Boolean): Notification {
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            Notification.Builder(ctx, channel)
        } else {
            Notification.Builder(ctx)
        }
        builder.setSmallIcon(smallIcon(ctx))
        builder.setContentTitle(title)
        builder.setContentText(text)
        builder.setContentIntent(openApp(ctx))
        builder.setOngoing(ongoing)
        builder.setAutoCancel(!ongoing)
        if (text.length > 40) {
            builder.setStyle(Notification.BigTextStyle().bigText(text))
        }
        return builder.build()
    }

    fun showDone(ctx: Context, title: String, text: String) {
        ensureChannels(ctx)
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.notify(ID_DONE, build(ctx, CHANNEL_DONE, title, text, false))
    }
}
