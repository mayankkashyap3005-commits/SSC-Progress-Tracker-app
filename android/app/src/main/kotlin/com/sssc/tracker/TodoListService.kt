package com.sssc.tracker

import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.text.SpannableString
import android.text.Spanned
import android.text.style.StrikethroughSpan
import android.util.TypedValue
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import es.antonborri.home_widget.HomeWidgetPlugin

/** Feeds every target to the scrollable list on the home-screen widget. */
class TodoListService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory = Factory(applicationContext)

    class Factory(private val ctx: Context) : RemoteViewsFactory {
        private data class Item(val id: String, val title: String, val done: Boolean)
        private var items = listOf<Item>()
        private var main = Color.WHITE
        private var muted = Color.LTGRAY
        private var scale = 1f

        override fun onCreate() {}
        override fun onDestroy() {}

        override fun onDataSetChanged() {
            val d = HomeWidgetPlugin.getData(ctx)
            val dark = d.getBoolean("darkText", false)
            main = if (dark) Color.parseColor("#FF1A1A1A") else Color.parseColor("#FFEFEFEF")
            muted = if (dark) Color.parseColor("#FF666666") else Color.parseColor("#FF8C8C8C")
            scale = d.getInt("textScalePct", 100) / 100f
            val n = d.getInt("tCount", 0)
            items = (0 until n).map {
                Item(d.getString("t${it}_id", "") ?: "", d.getString("t${it}_title", "") ?: "", d.getBoolean("t${it}_done", false))
            }
        }

        override fun getCount() = items.size
        override fun getViewTypeCount() = 1
        override fun getItemId(position: Int) = position.toLong()
        override fun hasStableIds() = false
        override fun getLoadingView(): RemoteViews? = null

        override fun getViewAt(position: Int): RemoteViews {
            val v = RemoteViews(ctx.packageName, R.layout.widget_item)
            if (position >= items.size) return v
            val it = items[position]
            val text = (if (it.done) "✅  " else "⬜  ") + it.title
            val sp = SpannableString(text)
            if (it.done) sp.setSpan(StrikethroughSpan(), 3, text.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            v.setTextViewText(R.id.wi_text, sp)
            v.setTextColor(R.id.wi_text, if (it.done) muted else main)
            v.setTextViewTextSize(R.id.wi_text, TypedValue.COMPLEX_UNIT_SP, 14f * scale)
            val fill = Intent()
            fill.putExtra(TodoTapReceiver.EXTRA_ID, it.id)
            fill.putExtra(TodoTapReceiver.EXTRA_INDEX, position)
            v.setOnClickFillInIntent(R.id.wi_text, fill)
            return v
        }
    }
}
