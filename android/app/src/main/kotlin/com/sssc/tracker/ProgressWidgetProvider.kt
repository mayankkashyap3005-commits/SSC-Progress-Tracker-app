package com.sssc.tracker

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import android.os.Bundle
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONObject
import java.util.Calendar
import kotlin.math.ceil
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sqrt

/** Pretty-progress style widgets (dots / bars / squares / ring), drawn as a picture. */
class ProgressWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
        for (id in appWidgetIds) draw(context, appWidgetManager, id, widgetData)
    }

    override fun onAppWidgetOptionsChanged(context: Context, appWidgetManager: AppWidgetManager, appWidgetId: Int, newOptions: Bundle) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        draw(context, appWidgetManager, appWidgetId, HomeWidgetPlugin.getData(context))
    }

    private fun dayStart(ms: Long): Long {
        val c = Calendar.getInstance()
        c.timeInMillis = ms
        c.set(Calendar.HOUR_OF_DAY, 0); c.set(Calendar.MINUTE, 0); c.set(Calendar.SECOND, 0); c.set(Calendar.MILLISECOND, 0)
        return c.timeInMillis
    }

    private fun draw(context: Context, mgr: AppWidgetManager, id: Int, data: SharedPreferences) {
        var designId = data.getString("pw_$id", null)
        if (designId == null || data.getString("pwd_$designId", null) == null) {
            designId = data.getString("pw_pending", null) ?: data.getString("pw_first", null)
            if (designId != null) data.edit().putString("pw_$id", designId).apply()
        }
        val json = designId?.let { data.getString("pwd_$it", null) }
        val d = if (json != null) JSONObject(json) else JSONObject("{\"title\":\"SSSC Tracker\",\"label\":\"App mein widget banao\",\"filled\":0,\"total\":20}")

        val opts = mgr.getAppWidgetOptions(id)
        val dens = context.resources.displayMetrics.density
        val wDp = max(110, opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 250))
        val hDp = max(80, opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 150))
        val scale = min(2f, dens)
        val w = (wDp * scale).toInt()
        val h = (hDp * scale).toInt()

        var filled = d.optInt("filled", 0)
        var total = max(1, d.optInt("total", 1))
        var label = d.optString("label", "")
        if (d.has("endMs")) {
            val today = dayStart(System.currentTimeMillis())
            val start = dayStart(d.optLong("startMs", today))
            val end = dayStart(d.getLong("endMs"))
            val day = 86400000.0
            total = max(1, Math.round((end - start) / day).toInt())
            filled = min(total, max(0, Math.round((today - start) / day).toInt()))
            val left = Math.round((end - today) / day).toInt()
            label = when {
                left > 1 -> "$left din bache"
                left == 1 -> "Kal hai!"
                left == 0 -> "Aaj hai! 💪"
                else -> "Ho gaya ✓"
            }
        }

        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val cv = Canvas(bmp)
        val bg = d.optInt("bg", 0x2B3A4A) or 0xFF000000.toInt()
        val fg = d.optInt("fg", 0xFFD54F) or 0xFF000000.toInt()
        val alpha = d.optInt("alpha", 255)
        val txt = d.optInt("txt", 0xFFFFFF) or 0xFF000000.toInt()
        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        p.color = bg; p.alpha = alpha
        val r = 22f * scale
        cv.drawRoundRect(RectF(0f, 0f, w.toFloat(), h.toFloat()), r, r, p)

        val pad = 14f * scale
        val titleSize = min(18f * scale, w / 11f)
        p.alpha = 255
        p.color = txt; p.textSize = titleSize; p.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        val title = d.optString("title", "")
        cv.drawText(ellipsize(title, p, w - 2 * pad), pad, pad + titleSize, p)
        p.typeface = Typeface.DEFAULT
        p.color = txt; p.alpha = 150; p.textSize = titleSize * 0.82f
        val style = d.optString("style", "dots")
        val pct = (100.0 * filled / total).toInt()
        val sub = if (style == "ring" && !d.has("endMs")) "$pct%  $label".trim() else label
        cv.drawText(ellipsize(sub, p, w - 2 * pad), pad, pad + titleSize * 2.1f, p)
        p.alpha = 255

        val top = pad + titleSize * 2.6f
        val area = RectF(pad, top, w - pad, h - pad)
        if (area.height() > 8 && area.width() > 8) {
            when (style) {
                "ring" -> drawRing(cv, area, filled, total, fg, txt, scale)
                "bars" -> drawBars(cv, area, filled, total, fg, scale)
                "squares" -> drawGrid(cv, area, filled, total, fg, scale, square = true)
                else -> drawGrid(cv, area, filled, total, fg, scale, square = false)
            }
        }

        val views = RemoteViews(context.packageName, R.layout.progress_widget)
        views.setImageViewBitmap(R.id.pw_img, bmp)
        views.setOnClickPendingIntent(R.id.pw_img, HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, android.net.Uri.parse("sssc://widgets")))
        mgr.updateAppWidget(id, views)
    }

    private fun ellipsize(s: String, p: Paint, maxW: Float): String {
        if (p.measureText(s) <= maxW) return s
        var t = s
        while (t.isNotEmpty() && p.measureText("$t…") > maxW) t = t.dropLast(1)
        return "$t…"
    }

    /** Groups units so the grid never gets too crowded. */
    private fun units(filled: Int, total: Int, cap: Int): Pair<Int, Int> {
        if (total <= cap) return Pair(filled, total)
        val per = ceil(total / cap.toDouble()).toInt()
        return Pair(filled / per, ceil(total / per.toDouble()).toInt())
    }

    private fun drawGrid(cv: Canvas, a: RectF, filled0: Int, total0: Int, fg: Int, s: Float, square: Boolean) {
        val (filled, n) = units(filled0, total0, 160)
        val ratio = a.width() / a.height()
        var cols = max(1, ceil(sqrt(n * ratio.toDouble())).toInt())
        var rows = ceil(n / cols.toDouble()).toInt()
        while (rows > 1 && (cols - 1) * rows >= n) cols--
        rows = ceil(n / cols.toDouble()).toInt()
        val cell = min(a.width() / cols, a.height() / rows)
        val gap = cell * 0.22f
        val sz = cell - gap
        val ox = a.left + (a.width() - cols * cell) / 2 + gap / 2
        val oy = a.top + (a.height() - rows * cell) / 2 + gap / 2
        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        for (i in 0 until n) {
            val x = ox + (i % cols) * cell
            val y = oy + (i / cols) * cell
            val done = i < filled
            p.color = fg
            if (square) {
                if (done) { p.style = Paint.Style.FILL; p.alpha = 255 } else { p.style = Paint.Style.STROKE; p.strokeWidth = max(1f, sz * 0.09f); p.alpha = 200 }
                val inset = if (done) 0f else p.strokeWidth / 2
                cv.drawRoundRect(RectF(x + inset, y + inset, x + sz - inset, y + sz - inset), sz * 0.22f, sz * 0.22f, p)
            } else {
                p.style = Paint.Style.FILL
                p.alpha = if (done) 255 else 70
                cv.drawCircle(x + sz / 2, y + sz / 2, sz / 2, p)
            }
        }
    }

    private fun drawBars(cv: Canvas, a: RectF, filled0: Int, total0: Int, fg: Int, s: Float) {
        val (filled, n) = units(filled0, total0, 24)
        val bw = a.width() / n
        val gap = bw * 0.28f
        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        p.color = fg
        for (i in 0 until n) {
            val x = a.left + i * bw + gap / 2
            val rect = RectF(x, a.top, x + bw - gap, a.bottom)
            val rr = (bw - gap) / 2
            if (i < filled) { p.style = Paint.Style.FILL; p.alpha = 255; cv.drawRoundRect(rect, rr, rr, p) } else {
                p.style = Paint.Style.STROKE; p.strokeWidth = max(1.2f, 1.4f * s); p.alpha = 170
                cv.drawRoundRect(RectF(rect.left + 1, rect.top + 1, rect.right - 1, rect.bottom - 1), rr, rr, p)
            }
        }
    }

    private fun drawRing(cv: Canvas, a: RectF, filled: Int, total: Int, fg: Int, txt: Int, s: Float) {
        val d = min(a.width(), a.height())
        val stroke = d * 0.16f
        val cx = a.right - d / 2
        val cy = a.centerY()
        val rect = RectF(cx - d / 2 + stroke / 2, cy - d / 2 + stroke / 2, cx + d / 2 - stroke / 2, cy + d / 2 - stroke / 2)
        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        p.style = Paint.Style.STROKE; p.strokeWidth = stroke; p.strokeCap = Paint.Cap.ROUND
        p.color = fg; p.alpha = 60
        cv.drawArc(rect, 0f, 360f, false, p)
        p.alpha = 255
        val sweep = 360f * filled / max(1, total)
        if (sweep > 0) cv.drawArc(rect, -90f, sweep, false, p)
        p.style = Paint.Style.FILL; p.color = txt; p.textSize = d * 0.22f; p.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        val t = "${(100.0 * filled / max(1, total)).toInt()}%"
        cv.drawText(t, a.left, a.bottom - d * 0.05f, p)
    }
}
