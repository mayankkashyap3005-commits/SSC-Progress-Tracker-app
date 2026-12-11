package com.sssc.tracker

import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.widget.Toast
import es.antonborri.home_widget.HomeWidgetBackgroundReceiver
import es.antonborri.home_widget.HomeWidgetPlugin

/** Widget taps: ticks the row at once (strike-through), buzzes, cheers, then lets the app save it. */
class TodoTapReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_TOGGLE = "com.sssc.tracker.TODO_TOGGLE"
        const val ACTION_CHECKIN = "com.sssc.tracker.CHECKIN"
        const val EXTRA_ID = "tid"
        const val EXTRA_INDEX = "idx"
        private val cheers = listOf(
            "🎉 Shabash! Ek aur target done!", "🔥 Zabardast! Aise hi chalte raho", "💪 Wah! Selection ki taraf ek kadam",
            "🏆 Kamaal kar diya!", "⭐ Bahut badhiya! Next wala bhi kar do", "🚀 Rukna mat, aaj ka din tumhara hai",
        )
    }

    override fun onReceive(context: Context, intent: Intent) {
        val data = HomeWidgetPlugin.getData(context)
        val uri: Uri
        if (intent.action == ACTION_CHECKIN) {
            buzz(context, longArrayOf(0, 40, 60, 40))
            Toast.makeText(context, "🔥 Aaj ka din streak mein count ho gaya!", Toast.LENGTH_SHORT).show()
            uri = Uri.parse("sssc://checkin")
        } else {
            val id = intent.getStringExtra(EXTRA_ID) ?: return
            val idx = intent.getIntExtra(EXTRA_INDEX, -1)
            var nowDone = true
            if (idx >= 0 && data.getString("t${idx}_id", null) == id) {
                nowDone = !data.getBoolean("t${idx}_done", false)
                data.edit().putBoolean("t${idx}_done", nowDone).apply()
                refresh(context)
            }
            if (nowDone) {
                buzz(context, longArrayOf(0, 30, 70, 60))
                Toast.makeText(context, cheers.random(), Toast.LENGTH_SHORT).show()
            } else {
                buzz(context, longArrayOf(0, 20))
            }
            uri = Uri.parse("sssc://toggle?id=" + Uri.encode(id))
        }
        // hand over to the app's background code, which saves it and syncs
        val fwd = Intent(context, HomeWidgetBackgroundReceiver::class.java)
        fwd.action = "es.antonborri.home_widget.action.BACKGROUND"
        fwd.data = uri
        context.sendBroadcast(fwd)
    }

    private fun refresh(context: Context) {
        val mgr = AppWidgetManager.getInstance(context)
        val ids = mgr.getAppWidgetIds(ComponentName(context, StudyWidgetProvider::class.java))
        mgr.notifyAppWidgetViewDataChanged(ids, R.id.w_list)
    }

    private fun buzz(context: Context, pattern: LongArray) {
        try {
            val vib = if (Build.VERSION.SDK_INT >= 31) {
                (context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
            } else {
                @Suppress("DEPRECATION") context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            }
            if (Build.VERSION.SDK_INT >= 26) vib.vibrate(VibrationEffect.createWaveform(pattern, -1))
            else @Suppress("DEPRECATION") vib.vibrate(pattern, -1)
        } catch (_: Exception) {}
    }
}
