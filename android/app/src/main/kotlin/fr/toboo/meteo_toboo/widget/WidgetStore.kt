package fr.toboo.meteo_toboo.widget

import android.content.Context
import fr.toboo.meteo_toboo.R
import org.json.JSONObject
import kotlin.random.Random

/**
 * Données partagées entre l'appli Flutter et les widgets : le dernier
 * bulletin (déjà mis en forme par l'appli) et des répliques courtes de Toboo
 * par type de temps, pour que le rafraîchissement en arrière-plan parle juste.
 */
object WidgetStore {
    private const val PREFS = "toboo_widgets"

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun data(context: Context): JSONObject? =
        prefs(context).getString("data", null)?.let { runCatching { JSONObject(it) }.getOrNull() }

    fun save(context: Context, data: String?, phrases: String?) {
        prefs(context).edit().apply {
            if (data != null) putString("data", data)
            if (phrases != null) putString("phrases", phrases)
        }.apply()
    }

    /** Une réplique au hasard pour ce type de temps (sunny, rain, cold…). */
    fun phrase(context: Context, kind: String): String? {
        val raw = prefs(context).getString("phrases", null) ?: return null
        val list = runCatching { JSONObject(raw).optJSONArray(kind) }.getOrNull() ?: return null
        if (list.length() == 0) return null
        return list.optString(Random.nextInt(list.length()))
    }
}

/** Correspondance code météo WMO → ciel, comme lib/domain/weather_mapping.dart. */
object WeatherCodes {
    data class Look(val kind: String, val label: String, val icon: String)

    private val table: Map<Int, Triple<String, String, String>> = mapOf(
        0 to Triple("sunny", "Grand soleil", "sun"),
        1 to Triple("sunny", "Plutôt ensoleillé", "sun_cloud"),
        2 to Triple("cloudy", "Quelques nuages", "sun_cloud"),
        3 to Triple("cloudy", "Ciel tout gris", "cloud"),
        45 to Triple("cloudy", "Brouillard", "fog"),
        48 to Triple("cloudy", "Brouillard givrant", "fog"),
        51 to Triple("rain", "Petite bruine", "drizzle"),
        53 to Triple("rain", "Bruine", "drizzle"),
        55 to Triple("rain", "Grosse bruine", "drizzle"),
        56 to Triple("rain", "Bruine verglaçante", "drizzle"),
        57 to Triple("rain", "Bruine verglaçante", "drizzle"),
        61 to Triple("rain", "Petite pluie", "rain"),
        63 to Triple("rain", "Pluie", "rain"),
        65 to Triple("rain", "Grosse pluie", "rain"),
        66 to Triple("rain", "Pluie verglaçante", "rain"),
        67 to Triple("rain", "Forte pluie verglaçante", "rain"),
        71 to Triple("snow", "Petite neige", "snow"),
        73 to Triple("snow", "Neige", "snow"),
        75 to Triple("snow", "Grosse neige", "snow"),
        77 to Triple("snow", "Grains de neige", "snow"),
        80 to Triple("rain", "Petites averses", "rain"),
        81 to Triple("rain", "Averses", "rain"),
        82 to Triple("rain", "Grosses averses", "rain"),
        85 to Triple("snow", "Averses de neige", "snow"),
        86 to Triple("snow", "Fortes averses de neige", "snow"),
        95 to Triple("storm", "Orage", "storm"),
        96 to Triple("storm", "Orage et grêle", "storm"),
        99 to Triple("storm", "Gros orage et grêle", "storm"),
    )

    /** [celsius] : sous 5 °C par ciel clair ou gris, Toboo parle du froid. */
    fun of(code: Int, isDay: Boolean, celsius: Double?): Look {
        var (kind, label, icon) = table[code] ?: Triple("cloudy", "Temps variable", "cloud")
        if (!isDay) {
            if (kind == "sunny") {
                kind = "night"
                label = if (code == 0) "Nuit étoilée" else "Nuit plutôt claire"
            }
            if (icon == "sun") icon = "moon"
            if (icon == "sun_cloud") icon = "moon_cloud"
        }
        if (celsius != null && celsius <= 5.0 && (kind == "sunny" || kind == "cloudy")) kind = "cold"
        return Look(kind, label, icon)
    }

    fun iconRes(name: String?): Int = when (name) {
        "sun" -> R.drawable.wx_sun
        "sun_cloud" -> R.drawable.wx_sun_cloud
        "cloud" -> R.drawable.wx_cloud
        "fog" -> R.drawable.wx_fog
        "drizzle" -> R.drawable.wx_drizzle
        "rain" -> R.drawable.wx_rain
        "snow" -> R.drawable.wx_snow
        "storm" -> R.drawable.wx_storm
        "moon" -> R.drawable.wx_moon
        "moon_cloud" -> R.drawable.wx_moon_cloud
        else -> R.drawable.wx_cloud
    }
}
