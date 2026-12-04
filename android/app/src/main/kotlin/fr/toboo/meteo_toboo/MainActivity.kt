package fr.toboo.meteo_toboo

import fr.toboo.meteo_toboo.widget.WeatherWidgets
import fr.toboo.meteo_toboo.widget.WidgetRefreshWorker
import fr.toboo.meteo_toboo.widget.WidgetStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // L'appli envoie son dernier bulletin aux widgets d'écran d'accueil.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fr.toboo/widgets").setMethodCallHandler { call, result ->
            when (call.method) {
                "update" -> {
                    WidgetStore.save(this, call.argument<String>("data"), call.argument<String>("phrases"))
                    WeatherWidgets.updateAll(this)
                    WidgetRefreshWorker.schedule(this)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }
}
