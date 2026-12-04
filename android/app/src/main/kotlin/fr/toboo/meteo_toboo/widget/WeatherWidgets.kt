package fr.toboo.meteo_toboo.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import fr.toboo.meteo_toboo.MainActivity
import fr.toboo.meteo_toboo.R
import org.json.JSONObject

/**
 * Base des widgets d'écran d'accueil. Chaque forme dit quelle mise en page
 * utiliser et quels champs remplir ; un toucher ouvre l'appli.
 */
abstract class BaseWeatherWidget : AppWidgetProvider() {
    abstract val layout: Int

    /** Remplit la mise en page avec le bulletin [d]. */
    abstract fun fill(context: Context, views: RemoteViews, d: JSONObject)

    /** Fond jour ou nuit. */
    open fun background(night: Boolean) = if (night) R.drawable.bg_widget_night else R.drawable.bg_widget_day

    /** Vue qui porte le fond (la racine, ou le disque du widget rond). */
    open val backgroundView = R.id.widget_root

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) manager.updateAppWidget(id, build(context))
        WidgetRefreshWorker.schedule(context)
    }

    override fun onEnabled(context: Context) = WidgetRefreshWorker.schedule(context)

    override fun onDisabled(context: Context) {
        if (!WeatherWidgets.anyInstalled(context)) WidgetRefreshWorker.cancel(context)
    }

    fun build(context: Context): RemoteViews {
        val views = RemoteViews(context.packageName, layout)
        val d = WidgetStore.data(context)
        if (d == null) {
            views.setTextViewText(R.id.w_temp, "--°")
            views.setTextViewText(R.id.w_city, context.getString(R.string.widget_empty))
        } else {
            views.setInt(backgroundView, "setBackgroundResource", background(d.optBoolean("night")))
            fill(context, views, d)
        }
        val open = Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val pending = PendingIntent.getActivity(
            context, 0, open, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        views.setOnClickPendingIntent(R.id.widget_root, pending)
        return views
    }

    // ---- aides communes
    protected fun main(views: RemoteViews, d: JSONObject) {
        views.setImageViewResource(R.id.w_icon, WeatherCodes.iconRes(d.optString("icon")))
        views.setTextViewText(R.id.w_temp, d.optString("temp", "--°"))
        views.setTextViewText(R.id.w_city, d.optString("city"))
    }

    protected fun minMax(d: JSONObject, multiline: Boolean): String {
        val sep = if (multiline) "\n" else "   "
        return "↑ ${d.optString("max")}$sep↓ ${d.optString("min")}"
    }

    /** Remplit une rangée de cases (heures ou jours). */
    protected fun cells(
        context: Context,
        views: RemoteViews,
        row: Int,
        items: org.json.JSONArray?,
        max: Int,
        top: String,
        bottom: (JSONObject) -> String,
    ) {
        views.removeAllViews(row)
        if (items == null) return
        for (i in 0 until minOf(max, items.length())) {
            val item = items.optJSONObject(i) ?: continue
            val cell = RemoteViews(context.packageName, R.layout.widget_cell)
            cell.setTextViewText(R.id.cell_top, item.optString(top))
            cell.setImageViewResource(R.id.cell_icon, WeatherCodes.iconRes(item.optString("icon")))
            cell.setTextViewText(R.id.cell_bottom, bottom(item))
            views.addView(row, cell)
        }
    }
}

/** 2x1 : icône, température, ville. */
class MiniWidget : BaseWeatherWidget() {
    override val layout = R.layout.widget_mini
    override fun fill(context: Context, views: RemoteViews, d: JSONObject) = main(views, d)
}

/** 2x2 rond : un hublot. */
class RoundWidget : BaseWeatherWidget() {
    override val layout = R.layout.widget_round
    override val backgroundView = R.id.w_disc
    override fun background(night: Boolean) =
        if (night) R.drawable.bg_widget_round_night else R.drawable.bg_widget_round_day
    override fun fill(context: Context, views: RemoteViews, d: JSONObject) = main(views, d)
}

/** 2x2 carré : ville, icône, température, ciel, min et max. */
class SquareWidget : BaseWeatherWidget() {
    override val layout = R.layout.widget_square
    override fun fill(context: Context, views: RemoteViews, d: JSONObject) {
        main(views, d)
        views.setTextViewText(R.id.w_label, d.optString("label"))
        views.setTextViewText(R.id.w_minmax, minMax(d, multiline = false))
    }
}

/** 4x1 : la météo du jour sur une ligne. */
class BannerWidget : BaseWeatherWidget() {
    override val layout = R.layout.widget_banner
    override fun fill(context: Context, views: RemoteViews, d: JSONObject) {
        main(views, d)
        views.setTextViewText(R.id.w_label, d.optString("label"))
        views.setTextViewText(R.id.w_minmax, minMax(d, multiline = true))
    }
}

/** 4x2 : le moment présent et les six prochaines heures. */
class HoursWidget : BaseWeatherWidget() {
    override val layout = R.layout.widget_hours
    override fun fill(context: Context, views: RemoteViews, d: JSONObject) {
        main(views, d)
        views.setTextViewText(R.id.w_label, d.optString("label"))
        views.setTextViewText(R.id.w_minmax, minMax(d, multiline = true))
        cells(context, views, R.id.w_hours, d.optJSONArray("hours"), 6, "t") { it.optString("temp") }
    }
}

/** 4x3 : aujourd'hui, cinq jours, un mot de Toboo. */
class WeekWidget : BaseWeatherWidget() {
    override val layout = R.layout.widget_week
    override fun fill(context: Context, views: RemoteViews, d: JSONObject) {
        main(views, d)
        views.setTextViewText(R.id.w_label, d.optString("label"))
        views.setTextViewText(R.id.w_minmax, minMax(d, multiline = true))
        views.setTextViewText(R.id.w_date, d.optString("date").uppercase())
        views.setTextViewText(R.id.w_updated, d.optString("updated"))
        views.setTextViewText(R.id.w_phrase, d.optString("phrase"))
        cells(context, views, R.id.w_days, d.optJSONArray("days"), 5, "d") {
            "${it.optString("max")} ${it.optString("min")}"
        }
    }
}

/** 2x3 : Toboo, sa bulle, la météo du moment. */
class TobooWidget : BaseWeatherWidget() {
    override val layout = R.layout.widget_toboo
    override fun fill(context: Context, views: RemoteViews, d: JSONObject) {
        main(views, d)
        views.setTextViewText(R.id.w_phrase, d.optString("phrase"))
    }
}

/** Tous les widgets de l'appli. */
object WeatherWidgets {
    private val providers = listOf(
        MiniWidget::class.java,
        RoundWidget::class.java,
        SquareWidget::class.java,
        BannerWidget::class.java,
        HoursWidget::class.java,
        WeekWidget::class.java,
        TobooWidget::class.java,
    )

    private fun ids(context: Context, cls: Class<out BaseWeatherWidget>): IntArray =
        AppWidgetManager.getInstance(context).getAppWidgetIds(ComponentName(context, cls))

    fun anyInstalled(context: Context) = providers.any { ids(context, it).isNotEmpty() }

    /** Redessine tous les widgets posés sur l'écran d'accueil. */
    fun updateAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        for (cls in providers) {
            val ids = ids(context, cls)
            if (ids.isEmpty()) continue
            val provider = cls.getDeclaredConstructor().newInstance()
            for (id in ids) manager.updateAppWidget(id, provider.build(context))
        }
    }
}
