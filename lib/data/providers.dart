import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/france_geo.dart';
import 'local_store.dart';
import 'location_service.dart';
import 'models/city.dart';
import 'models/map_weather.dart';
import 'models/weather.dart';
import 'open_meteo_client.dart';
import 'speech_service.dart';

/// Initialisé dans main() avec les SharedPreferences déjà chargées.
final localStoreProvider = Provider<LocalStore>(
  (ref) => throw UnimplementedError('localStoreProvider doit être surchargé dans main()'),
);

final openMeteoClientProvider = Provider<OpenMeteoClient>((ref) {
  final client = OpenMeteoClient();
  ref.onDispose(client.close);
  return client;
});

final locationServiceProvider = Provider<LocationService>((ref) => LocationService());

final speechServiceProvider = Provider<SpeechService>((ref) {
  final speech = SpeechService();
  ref.onDispose(speech.stop);
  return speech;
});

final weatherRepositoryProvider = Provider<WeatherRepository>(
  (ref) => WeatherRepository(ref.watch(openMeteoClientProvider), ref.watch(localStoreProvider)),
);

/// Récupère la météo et garde le dernier bulletin pour le mode hors ligne.
class WeatherRepository {
  WeatherRepository(this._client, this._store);

  final OpenMeteoClient _client;
  final LocalStore _store;

  WeatherReport? cached() => _store.loadReport();

  Future<WeatherReport> fetch(City city) async {
    final report = await _client.fetchReport(city);
    await _store.saveReport(report);
    return report;
  }

  Future<List<City>> search(String query) => _client.searchCities(query);

  /// Carte : météo du moment des villes affichées.
  Future<List<CityWeatherNow>> citiesNow(List<MapCity> cities) => _client.fetchMany(cities);
}
