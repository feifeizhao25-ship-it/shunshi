package com.shunshi.app

import android.content.Context

object HomeWidgetStore {
    const val PREFS = "shunshi_home_widget"
    const val KEY_TERM = "solar_term"
    const val KEY_ONE_THING = "today_one_thing"
    const val KEY_STREAK_LABEL = "streak_label"
    const val KEY_EMPTY_HINT = "empty_hint"
    const val KEY_DEEP_LINK = "deep_link"
    const val KEY_DAYS_TO_NEXT = "days_to_next"
    const val KEY_LAUNCH_ROUTE = "launch_route"

    fun save(context: Context, data: Map<*, *>) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        prefs.edit()
            .putString(KEY_TERM, data["solar_term"]?.toString().orEmpty())
            .putString(KEY_ONE_THING, data["today_one_thing"]?.toString().orEmpty())
            .putString(KEY_STREAK_LABEL, data["streak_label"]?.toString().orEmpty())
            .putString(KEY_EMPTY_HINT, data["empty_hint"]?.toString().orEmpty())
            .putString(KEY_DEEP_LINK, data["deep_link"]?.toString() ?: "/solar")
            .putInt(KEY_DAYS_TO_NEXT, (data["days_to_next"] as? Number)?.toInt() ?: 0)
            .apply()
    }

    fun rememberLaunchRoute(context: Context, route: String?) {
        if (route.isNullOrBlank()) return
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_LAUNCH_ROUTE, route)
            .apply()
    }

    fun consumeLaunchRoute(context: Context): String? {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val route = prefs.getString(KEY_LAUNCH_ROUTE, null)
        prefs.edit().remove(KEY_LAUNCH_ROUTE).apply()
        return route
    }
}
