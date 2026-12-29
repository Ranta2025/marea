package com.ranta2025.marea

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Calendar
import java.util.TimeZone

/**
 * The essentials on the home screen: days left, likely date and next dose. The
 * app sends the text of the next days (lib/domain/widget_days.dart); this only
 * picks what is right for now.
 */
class CycleWidget : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action in REFRESH) refresh(context)
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        refresh(context)

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        options: Bundle,
    ) = refresh(context)

    companion object {
        private const val REFRESH_NOW = "com.ranta2025.marea.REFRESH_WIDGET"
        private const val WIDE_DP = 170
        private const val DAY_MS = 24L * 60 * 60 * 1000
        private val REFRESH = setOf(
            REFRESH_NOW,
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
            ids.forEach { manager.updateAppWidget(it, views(context, isWide(manager, it))) }
            if (ids.isNotEmpty()) scheduleNext(context)
        }

        /** Room for the date beside the number, not only under it. */
        private fun isWide(manager: AppWidgetManager, id: Int): Boolean =
            manager.getAppWidgetOptions(id)
                .getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0) >= WIDE_DP

        private fun data(context: Context): JSONObject? =
            prefs(context).getString("data", null)?.let(::JSONObject)

        /** What the app worked out for today; null after weeks without it. */
        private fun today(data: JSONObject): JSONObject? =
            data.getJSONArray("days").optJSONObject(daysSince(data.getString("from")))

        private fun minutesNow(): Int = Calendar.getInstance().run {
            get(Calendar.HOUR_OF_DAY) * 60 + get(Calendar.MINUTE)
        }

        private fun nextDose(day: JSONObject?): JSONObject? {
            val doses = day?.getJSONArray("doses") ?: return null
            val now = minutesNow()
            return (0 until doses.length()).map(doses::getJSONObject)
                .firstOrNull { it.getInt("minutes") >= now }
        }

        /** Hers, or the dark ones during her night. */
        private fun colors(data: JSONObject): JSONObject {
            // Version 1.2 saved them beside the text, and the widget is redrawn
            // after an update before the app sends them again.
            val hers = data.optJSONObject("colors") ?: data
            val night = data.optJSONObject("night") ?: return hers
            val from = night.getInt("from")
            val to = night.getInt("to")
            val now = minutesNow()
            val dark = if (from <= to) now in from until to else now >= from || now < to
            return if (dark) night.getJSONObject("colors") else hers
        }

        private fun views(context: Context, wide: Boolean): RemoteViews {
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
            val data = data(context) ?: return views
            val colors = colors(data)
            val day = today(data)
            val date = day?.getString("date") ?: "Abre la app"
            val caption = day?.getString("caption").orEmpty()
            fun line(id: Int, text: String, color: String) {
                views.setTextViewText(id, text)
                views.setTextColor(id, colors.getInt(color))
                views.setViewVisibility(id, if (text.isEmpty()) View.GONE else View.VISIBLE)
            }
            line(R.id.widget_big, day?.getString("big") ?: "Marea", "ink")
            line(R.id.widget_under, if (wide) caption else date, "muted")
            views.setViewVisibility(R.id.widget_side, if (wide) View.VISIBLE else View.GONE)
            line(R.id.widget_date, date, "ink")
            line(R.id.widget_range, day?.getString("range").orEmpty(), "muted")
            line(R.id.widget_dose, nextDose(day)?.getString("text").orEmpty(), "ink")
            views.setInt(R.id.widget_background, "setColorFilter", colors.getInt("background"))
            views.setInt(R.id.widget_sea, "setColorFilter", colors.getInt("sea"))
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

        /**
         * At midnight, when the dose it shows is past or when the night starts
         * or ends. Without waking the phone: it is enough that it is right when looked at.
         */
        private fun scheduleNext(context: Context) {
            val data = data(context)
            val night = data?.optJSONObject("night")
            val now = minutesNow()
            val minute = listOfNotNull(
                data?.let { nextDose(today(it)) }?.let { it.getInt("minutes") + 1 },
                night?.getInt("from"),
                night?.getInt("to"),
                24 * 60,
            ).filter { it > now }.min()
            val next = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, minute)
                set(Calendar.SECOND, 5)
            }
            context.getSystemService(AlarmManager::class.java).set(
                AlarmManager.RTC,
                next.timeInMillis,
                PendingIntent.getBroadcast(
                    context,
                    0,
                    Intent(context, CycleWidget::class.java).setAction(REFRESH_NOW),
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                ),
            )
        }
    }
}
