package io.github.rahulsh21.calculatorconvertertools

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Home-screen widget: the last calculation. Tapping opens the calculator.
 * Shows calculator data only, never anything from the vault.
 */
class CalculatorWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val expression = widgetData.getString(KEY_EXPRESSION, "") ?: ""
        val result = widgetData.getString(KEY_RESULT, "0") ?: "0"
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.calculator_widget).apply {
                setTextViewText(R.id.widget_expression, expression)
                setTextViewText(R.id.widget_result, result)
                setOnClickPendingIntent(
                    R.id.widget_root,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
                )
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    companion object {
        // Keep in sync with lib/features/widget/home_widget_sync.dart.
        const val KEY_EXPRESSION = "widget_expression"
        const val KEY_RESULT = "widget_result"
    }
}
