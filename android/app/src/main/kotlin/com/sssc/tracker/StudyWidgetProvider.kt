package com.sssc.tracker

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Color
import android.net.Uri
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class StudyWidgetProvider : HomeWidgetProvider() {
    private val rowIds = intArrayOf(R.id.w_t0, R.id.w_t1, R.id.w_t2, R.id.w_t3, R.id.w_t4, R.id.w_t5)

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

            val count = widgetData.getInt("tCount", 0)
            v.setViewVisibility(R.id.w_empty, if (count == 0) View.VISIBLE else View.GONE)
            for (i in rowIds.indices) {
                val row = rowIds[i]
                if (i < count) {
                    val done = widgetData.getBoolean("t${i}_done", false)
                    val title = widgetData.getString("t${i}_title", "") ?: ""
                    val tid = widgetData.getString("t${i}_id", "") ?: ""
                    v.setViewVisibility(row, View.VISIBLE)
                    v.setTextViewText(row, (if (done) "☑  " else "☐  ") + title)
                    v.setTextColor(row, if (done) muted else main)
                    v.setTextViewTextSize(row, TypedValue.COMPLEX_UNIT_SP, 14f * scale)
                    v.setOnClickPendingIntent(
                        row,
                        HomeWidgetBackgroundIntent.getBroadcast(context, Uri.parse("sssc://toggle?id=" + Uri.encode(tid)))
                    )
                } else {
                    v.setViewVisibility(row, View.GONE)
                }
            }
            v.setOnClickPendingIntent(R.id.w_top, HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java))
            v.setOnClickPendingIntent(R.id.w_targets_title, HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java))
            appWidgetManager.updateAppWidget(id, v)
        }
    }
}
