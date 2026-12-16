package com.tusdefterim.tus_defterim

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/** Ana ekran widget'ı: TUS geri sayımı, bugünkü süre, tekrar bekleyen ve seri. */
class TusWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.tus_widget).apply {
                setTextViewText(R.id.w_days, widgetData.getString("days", "—"))
                setTextViewText(R.id.w_days_label, widgetData.getString("days_label", "TUS'a kalan gün"))
                setTextViewText(R.id.w_today, widgetData.getString("today", "0 dk"))
                setTextViewText(R.id.w_due, widgetData.getString("due", "0"))
                setTextViewText(R.id.w_streak, widgetData.getString("streak", "0"))
                setOnClickPendingIntent(R.id.w_root, HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java))
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
