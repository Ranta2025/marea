package com.ranta2025.marea

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Calendar
import java.util.TimeZone

/**
 * The days left, on the home screen. The app sends the text of the next days
 * (lib/domain/widget_days.dart); this only picks the one for today.
 */
class CycleWidget : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action in REFRESH) refresh(context)
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { manager.updateAppWidget(it, views(context)) }
        scheduleMidnight(context)
    }

    companion object {
        private const val NEW_DAY = "com.ranta2025.marea.NEW_DAY"
        private const val DAY_MS = 24L * 60 * 60 * 1000
        private val REFRESH = setOf(
            NEW_DAY,
            Intent.ACTION_TIMEZONE_CHANGED,
            Intent.ACTION_TIME_CHANGED,
        )

        private fun prefs(context: Context) =
            context.getSharedPreferences("widget", Context.MODE_PRIVATE)

        fun save(context: Context, data: Map<String, Any?>) {
            prefs(context).edit().putString("data", JSONObject(data).toString()).apply()
            refresh(context)
        }

        /** Shows the system question to place the widget. */
        fun add(context: Context): Boolean {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
            val manager = AppWidgetManager.getInstance(context)
            return manager.isRequestPinAppWidgetSupported &&
                manager.requestPinAppWidget(component(context), null, null)
        }

        private fun component(context: Context) =
            ComponentName(context, CycleWidget::class.java)

        private fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(component(context))
            if (ids.isEmpty()) return
            manager.updateAppWidget(ids, views(context))
            scheduleMidnight(context)
        }

        private fun views(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.cycle_widget)
            views.setOnClickPendingIntent(
                R.id.widget_root,
                PendingIntent.getActivity(
                    context,
                    0,
                    Intent(context, MainActivity::class.java)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                ),
            )
            val text = prefs(context).getString("data", null) ?: return views
            val data = JSONObject(text)
            val day = daysSince(data.getString("from"))
            val big = data.getJSONArray("big")
            val known = day in 0 until big.length()
            // After weeks without opening the app the count means nothing.
            val small = if (known) data.getJSONArray("small").getString(day) else "Abre la app"
            views.setTextViewText(R.id.widget_big, if (known) big.getString(day) else "Marea")
            views.setTextViewText(R.id.widget_small, small)
            views.setViewVisibility(
                R.id.widget_small,
                if (small.isEmpty()) View.GONE else View.VISIBLE,
            )
            views.setTextColor(R.id.widget_big, data.getInt("ink"))
            views.setTextColor(R.id.widget_small, data.getInt("muted"))
            views.setInt(R.id.widget_background, "setColorFilter", data.getInt("background"))
            views.setInt(R.id.widget_sea, "setColorFilter", data.getInt("sea"))
            return views
        }

        /** Whole days from [from], a yyyy-mm-dd date, to today here. */
        private fun daysSince(from: String): Int {
            val (year, month, day) = from.split("-").map { it.toInt() }
            val now = Calendar.getInstance()
            return ((utcDay(now.get(Calendar.YEAR), now.get(Calendar.MONTH), now.get(Calendar.DAY_OF_MONTH)) -
                utcDay(year, month - 1, day)) / DAY_MS).toInt()
        }

        private fun utcDay(year: Int, month: Int, day: Int): Long =
            Calendar.getInstance(TimeZone.getTimeZone("UTC")).apply {
                clear()
                set(year, month, day)
            }.timeInMillis

        /** Without waking the phone: it is enough that it is right when looked at. */
        private fun scheduleMidnight(context: Context) {
            val midnight = Calendar.getInstance().apply {
                add(Calendar.DAY_OF_MONTH, 1)
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 5)
            }
            context.getSystemService(AlarmManager::class.java).set(
                AlarmManager.RTC,
                midnight.timeInMillis,
                PendingIntent.getBroadcast(
                    context,
                    0,
                    Intent(context, CycleWidget::class.java).setAction(NEW_DAY),
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                ),
            )
        }
    }
}
