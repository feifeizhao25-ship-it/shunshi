package com.shunshi.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

class ShunshiHomeWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        appWidgetIds.forEach { id ->
            appWidgetManager.updateAppWidget(id, buildViews(context))
        }
    }

    companion object {
        fun buildViews(context: Context): RemoteViews {
            val prefs = context.getSharedPreferences(HomeWidgetStore.PREFS, Context.MODE_PRIVATE)
            val term = prefs.getString(HomeWidgetStore.KEY_TERM, "").orEmpty().ifBlank { "暖时禾" }
            val oneThing = prefs.getString(HomeWidgetStore.KEY_ONE_THING, "").orEmpty()
                .ifBlank { "打开暖时禾，看看今天的一件小事。" }
            val streak = prefs.getString(HomeWidgetStore.KEY_STREAK_LABEL, "").orEmpty()
                .ifBlank { "还没有连续记录。打开暖时禾，记下今天的一件小事。" }
            val days = prefs.getInt(HomeWidgetStore.KEY_DAYS_TO_NEXT, 0)
            val route = prefs.getString(HomeWidgetStore.KEY_DEEP_LINK, "/solar") ?: "/solar"

            val views = RemoteViews(context.packageName, R.layout.shunshi_home_widget)
            views.setTextViewText(R.id.widget_term, term)
            views.setTextViewText(
                R.id.widget_countdown,
                if (days > 0) "距下一节气 ${days} 天" else "跟着节气过日子",
            )
            views.setTextViewText(R.id.widget_one_thing, oneThing)
            views.setTextViewText(R.id.widget_streak, streak)

            val intent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
                putExtra(HomeWidgetStore.KEY_LAUNCH_ROUTE, route)
                data = android.net.Uri.parse("shunshi://open$route")
            }
            val pending = PendingIntent.getActivity(
                context,
                0,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.widget_root, pending)
            return views
        }

        fun reloadAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                android.content.ComponentName(context, ShunshiHomeWidgetProvider::class.java),
            )
            ids.forEach { id -> manager.updateAppWidget(id, buildViews(context)) }
        }
    }
}
