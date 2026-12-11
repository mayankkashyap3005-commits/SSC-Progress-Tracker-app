package com.sssc.tracker

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class StudyWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val bg = widgetData.getInt("bgColor", 0xFF17171D.toInt())
        val alpha = widgetData.getInt("bgAlpha", 230)
        val darkText = widgetData.getBoolean("darkText", false)
        val scale = widgetData.getInt("textScalePct", 100) / 100f
        val main = if (darkText) Color.parseColor("#FF1A1A1A") else Color.parseColor("#FFEFEFEF")
        val muted = if (darkText) Color.parseColor("#FF555555") else Color.parseColor("#FFB0B0B0")

        for (id in appWidgetIds) {
            val v = RemoteViews(context.packageName, R.layout.study_widget)
            v.setInt(R.id.w_bg, "setColorFilter", bg or 0xFF000000.toInt())
            v.setInt(R.id.w_bg, "setImageAlpha", alpha)

            v.setTextViewText(R.id.w_streak, widgetData.getString("streak", "🔥 0 din streak"))
            v.setTextViewText(R.id.w_studied, widgetData.getString("studied", "Aaj 0m"))
            v.setTextViewText(R.id.w_days, widgetData.getString("daysLeft", ""))
            v.setTextViewText(R.id.w_targets_title, widgetData.getString("targetsTitle", "Today's targets"))
            v.setTextColor(R.id.w_streak, main)
            v.setTextColor(R.id.w_studied, muted)
            v.setTextColor(R.id.w_empty, muted)
            v.setTextViewTextSize(R.id.w_streak, TypedValue.COMPLEX_UNIT_SP, 17f * scale)
            v.setTextViewTextSize(R.id.w_studied, TypedValue.COMPLEX_UNIT_SP, 12f * scale)
            v.setTextViewTextSize(R.id.w_targets_title, TypedValue.COMPLEX_UNIT_SP, 12f * scale)

            val showStreak = widgetData.getBoolean("showStreak", true)
            val showTargets = widgetData.getBoolean("showTargets", true)
            v.setViewVisibility(R.id.w_top, if (showStreak) View.VISIBLE else View.GONE)
            v.setViewVisibility(R.id.w_targets_box, if (showTargets) View.VISIBLE else View.GONE)

            // scrollable list with every target
            val svc = Intent(context, TodoListService::class.java)
            svc.putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
            svc.data = Uri.parse(svc.toUri(Intent.URI_INTENT_SCHEME))
            v.setRemoteAdapter(R.id.w_list, svc)
            v.setEmptyView(R.id.w_list, R.id.w_empty)

            var flags = PendingIntent.FLAG_UPDATE_CURRENT
            if (Build.VERSION.SDK_INT >= 31) flags = flags or PendingIntent.FLAG_MUTABLE
            val tpl = Intent(context, TodoTapReceiver::class.java).setAction(TodoTapReceiver.ACTION_TOGGLE)
            v.setPendingIntentTemplate(R.id.w_list, PendingIntent.getBroadcast(context, 1, tpl, flags))

            var imm = PendingIntent.FLAG_UPDATE_CURRENT
            if (Build.VERSION.SDK_INT >= 23) imm = imm or PendingIntent.FLAG_IMMUTABLE
            val ci = Intent(context, TodoTapReceiver::class.java).setAction(TodoTapReceiver.ACTION_CHECKIN)
            v.setOnClickPendingIntent(R.id.w_streak_box, PendingIntent.getBroadcast(context, 2, ci, imm))
            v.setOnClickPendingIntent(R.id.w_add, HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("sssc://addtarget")))
            v.setOnClickPendingIntent(R.id.w_targets_title, HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java))
            v.setOnClickPendingIntent(R.id.w_days, HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java))
            appWidgetManager.updateAppWidget(id, v)
        }
        appWidgetManager.notifyAppWidgetViewDataChanged(appWidgetIds, R.id.w_list)
    }
}
