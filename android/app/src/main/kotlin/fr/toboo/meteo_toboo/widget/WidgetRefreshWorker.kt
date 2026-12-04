package fr.toboo.meteo_toboo.widget

import android.content.Context
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.NetworkType
import androidx.work.PeriodicWorkRequest
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.util.Calendar
import java.util.concurrent.TimeUnit
import kotlin.math.roundToInt

/**
 * Rafraîchit les widgets toutes les heures, même sans ouvrir l'appli :
 * relit la ville enregistrée par l'appli et interroge Open-Meteo (sans clé).
 */
class WidgetRefreshWorker(context: Context, params: WorkerParameters) : Worker(context, params) {

    override fun doWork(): Result {
        val old = WidgetStore.data(applicationContext) ?: return Result.success()
        val lat = old.optDouble("lat", Double.NaN)
        val lon = old.optDouble("lon", Double.NaN)
        if (lat.isNaN() || lon.isNaN()) return Result.success()
        return try {
            val fresh = fetch(lat, lon, old)
            WidgetStore.save(applicationContext, fresh.toString(), null)
            WeatherWidgets.updateAll(applicationContext)
            Result.success()
        } catch (e: Exception) {
            Result.retry()
        }
    }

    private fun fetch(lat: Double, lon: Double, old: JSONObject): JSONObject {
        val fahrenheit = old.optString("unit") == "fahrenheit"
        val url = URL(
            "https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon" +
                "&current=temperature_2m,is_day,weather_code,wind_speed_10m" +
                "&hourly=temperature_2m,weather_code,is_day&forecast_hours=7" +
                "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max" +
                "&timezone=auto&forecast_days=6" + if (fahrenheit) "&temperature_unit=fahrenheit" else "",
        )
        val conn = url.openConnection() as HttpURLConnection
        conn.connectTimeout = 10_000
        conn.readTimeout = 10_000
        val body = try {
            conn.inputStream.bufferedReader().use { it.readText() }
        } finally {
            conn.disconnect()
        }
        val json = JSONObject(body)
        val current = json.getJSONObject("current")
        val daily = json.getJSONObject("daily")
        val hourly = json.getJSONObject("hourly")

        fun deg(v: Double) = "${v.roundToInt()}°"
        val temp = current.getDouble("temperature_2m")
        val celsius = if (fahrenheit) (temp - 32) * 5 / 9 else temp
        val isDay = current.optInt("is_day", 1) == 1
        val look = WeatherCodes.of(current.optInt("weather_code"), isDay, celsius)

        val hours = JSONArray()
        val hTimes = hourly.getJSONArray("time")
        for (i in 0 until minOf(6, hTimes.length())) {
            val l = WeatherCodes.of(
                hourly.getJSONArray("weather_code").optInt(i),
                hourly.getJSONArray("is_day").optInt(i, 1) == 1,
                null,
            )
            hours.put(JSONObject().apply {
                put("t", if (i == 0) "MAINT." else "${hourOf(hTimes.getString(i))}H")
                put("icon", l.icon)
                put("temp", deg(hourly.getJSONArray("temperature_2m").optDouble(i)))
            })
        }

        val days = JSONArray()
        val dTimes = daily.getJSONArray("time")
        for (i in 1 until minOf(6, dTimes.length())) {
            val l = WeatherCodes.of(daily.getJSONArray("weather_code").optInt(i), true, null)
            days.put(JSONObject().apply {
                put("d", DAYS[weekday(dTimes.getString(i))])
                put("icon", l.icon)
                put("max", deg(daily.getJSONArray("temperature_2m_max").optDouble(i)))
                put("min", deg(daily.getJSONArray("temperature_2m_min").optDouble(i)))
            })
        }

        val now = current.getString("time")
        val today = dTimes.getString(0)
        return JSONObject(old.toString()).apply {
            put("temp", deg(temp))
            put("label", look.label)
            put("icon", look.icon)
            put("night", !isDay)
            put("max", deg(daily.getJSONArray("temperature_2m_max").optDouble(0)))
            put("min", deg(daily.getJSONArray("temperature_2m_min").optDouble(0)))
            put("date", "${LONG_DAYS[weekday(today)]} ${dayNumber(today.substring(8, 10).toInt())} ${MONTHS[today.substring(5, 7).toInt() - 1]}")
            put("updated", "${hourOf(now)} h ${now.substring(14, 16)}")
            WidgetStore.phrase(applicationContext, look.kind)?.let { put("phrase", it) }
            put("hours", hours)
            put("days", days)
        }
    }

    companion object {
        private const val WORK = "toboo_widgets"
        private val DAYS = listOf("LUN", "MAR", "MER", "JEU", "VEN", "SAM", "DIM")
        private val LONG_DAYS = listOf("Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi", "Samedi", "Dimanche")
        private val MONTHS = listOf(
            "janvier", "février", "mars", "avril", "mai", "juin",
            "juillet", "août", "septembre", "octobre", "novembre", "décembre",
        )

        private fun dayNumber(d: Int) = if (d == 1) "1er" else "$d"

        /** Heure d'un horodatage Open-Meteo « 2026-12-04T21:00 ». */
        private fun hourOf(iso: String) = iso.substring(11, 13).toInt()

        /** Jour de la semaine (0 = lundi) d'une date « 2026-12-05 » (sans java.time : Android 7). */
        private fun weekday(isoDate: String): Int {
            val cal = Calendar.getInstance().apply {
                clear()
                set(isoDate.substring(0, 4).toInt(), isoDate.substring(5, 7).toInt() - 1, isoDate.substring(8, 10).toInt())
            }
            return (cal.get(Calendar.DAY_OF_WEEK) + 5) % 7
        }

        /** Rafraîchissement horaire, seulement si un widget est posé. */
        fun schedule(context: Context) {
            if (!WeatherWidgets.anyInstalled(context)) return
            val request = PeriodicWorkRequest.Builder(WidgetRefreshWorker::class.java, 1, TimeUnit.HOURS)
                .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
                .build()
            WorkManager.getInstance(context)
                .enqueueUniquePeriodicWork(WORK, ExistingPeriodicWorkPolicy.KEEP, request)
        }

        fun cancel(context: Context) {
            WorkManager.getInstance(context).cancelUniqueWork(WORK)
        }
    }
}
