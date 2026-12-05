package app.ondetour.goroute_fe

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.widget.RemoteViews

/// Widget màn hình chính Android (P2-4): chuyến đi sắp tới + số sao.
/// Dữ liệu do Flutter ghi qua `home_widget` (`saveWidgetData`) và được đọc
/// ở đây qua `HomeWidgetPlugin.getData`. Chạm vào widget sẽ mở app.
/// Dùng RemoteViews/AppWidgetProvider truyền thống (không phải Jetpack
/// Glance) — xem ghi chú trong `lib/features/home_widget/data/home_widget_service.dart`.
class HomeWidgetProvider : es.antonborri.home_widget.HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.home_widget)
            views.setTextViewText(
                R.id.widget_trip_title,
                widgetData.getString("trip_title", "Chưa có chuyến đi"),
            )
            views.setTextViewText(
                R.id.widget_trip_dates,
                widgetData.getString("trip_dates", ""),
            )
            val stars = widgetData.getInt("stars", 0)
            views.setTextViewText(R.id.widget_stars, "★ $stars")

            // Chạm vào widget -> mở app.
            val intent = Intent(context, MainActivity::class.java)
            val pending = PendingIntent.getActivity(
                context,
                0,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.widget_root, pending)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
