package com.example.finance.daily_finance_app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

class DhanPusthakWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateAppWidget(context, appWidgetManager, appWidgetId)
        }
    }

    companion object {
        const val PREFS_NAME = "DhanPusthakWidgetPrefs"
        const val KEY_TODAY_SPEND = "today_spend"
        const val KEY_MONTHLY_BALANCE = "monthly_balance"

        fun updateAppWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val todaySpend = prefs.getString(KEY_TODAY_SPEND, "₹0.00") ?: "₹0.00"
            val monthlyBalance = prefs.getString(KEY_MONTHLY_BALANCE, "₹0.00") ?: "₹0.00"

            val views = RemoteViews(context.packageName, R.layout.dhanpusthak_widget)
            views.setTextViewText(R.id.widget_today_spend, todaySpend)
            views.setTextViewText(R.id.widget_monthly_balance, monthlyBalance)

            val intent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pendingIntent = PendingIntent.getActivity(
                context,
                0,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_add_btn, pendingIntent)
            views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)

            val aiIntent = Intent(context, AiVoiceOverlayActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val aiPendingIntent = PendingIntent.getActivity(
                context,
                1,
                aiIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_ai_btn, aiPendingIntent)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
