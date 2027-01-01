package com.example.finance.daily_finance_app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

class DhanPusthakAiWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.dhanpusthak_ai_widget)
            val aiIntent = Intent(context, AiVoiceOverlayActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val aiPendingIntent = PendingIntent.getActivity(
                context,
                2,
                aiIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.ai_widget_root, aiPendingIntent)
            views.setOnClickPendingIntent(R.id.ai_widget_btn, aiPendingIntent)
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
