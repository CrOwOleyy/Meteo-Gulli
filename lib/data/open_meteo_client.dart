import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../core/constants.dart';
import '../core/france_geo.dart';
import 'failures.dart';
import 'models/city.dart';
import 'models/map_weather.dart';
import 'models/weather.dart';

/// Client des endpoints forecast et geocoding d'Open-Meteo (sans clé).
class OpenMeteoClient {
  OpenMeteoClient({http.Client? httpClient}) : _http = httpClient ?? http.Client();

  final http.Client _http;

  Future<WeatherReport> fetchReport(City city) async {
    final lat = city.latitude.toStringAsFixed(4), lon = city.longitude.toStringAsFixed(4);
    final uri = Uri.parse(AppConstants.forecastUrl).replace(queryParameters: {
      'latitude': lat,
      'longitude': lon,
      'current': 'temperature_2m,apparent_temperature,is_day,weather_code,wind_speed_10m',
      'daily': 'weather_code,temperature_2m_max,temperature_2m_min,'
          'precipitation_probability_max,wind_speed_10m_max,'
          'sunrise,sunset,daylight_duration,uv_index_max',
      'hourly': 'temperature_2m,weather_code,precipitation_probability,is_day,'
          'apparent_temperature,relative_humidity_2m,wind_speed_10m,wind_direction_10m,'
          'wind_gusts_10m,pressure_msl,visibility,uv_index,cloud_cover,precipitation',
      'timezone': 'auto',
      'forecast_days': '${AppConstants.forecastDays}',
      'wind_speed_unit': 'kmh',
    });
    // Qualité de l'air : API à part, facultative (le bulletin s'affiche sans).
    final air = _airQuality(lat, lon);
    final json = await _getJson(uri);
    final WeatherReport report;
    try {
      report = WeatherReport.fromOpenMeteo(city, json, DateTime.now());
    } catch (e) {
      throw AppFailure(FailureKind.server, 'Réponse inattendue : $e');
    }
    return report.withAirQuality(await air);
  }

  Future<Map<String, dynamic>?> _airQuality(String lat, String lon) async {
    final uri = Uri.parse(AppConstants.airQualityUrl).replace(queryParameters: {
      'latitude': lat,
      'longitude': lon,
      'hourly': 'european_aqi',
      'timezone': 'auto',
      'forecast_days': '${AppConstants.forecastDays}',
    });
    try {
      return await _getJson(uri);
    } on AppFailure {
      return null;
    }
  }

  /// Recherche de villes. Liste vide si rien ne correspond.
  Future<List<City>> searchCities(String query) async {
    final uri = Uri.parse(AppConstants.geocodingUrl).replace(queryParameters: {
      'name': query.trim(),
      'count': '8',
      'language': 'fr',
      'format': 'json',
    });
    final json = await _getJson(uri);
    final results = json['results'];
    if (results is! List) return const [];
    return [
      for (final r in results.whereType<Map<String, dynamic>>())
        if (r['latitude'] is num && r['longitude'] is num) City.fromGeocoding(r),
    ];
  }

  /// Météo du moment de plusieurs villes en un seul appel (carte de France).
  Future<List<CityWeatherNow>> fetchMany(List<MapCity> cities) async {
    final uri = Uri.parse(AppConstants.forecastUrl).replace(queryParameters: {
      'latitude': cities.map((c) => c.latitude.toStringAsFixed(3)).join(','),
      'longitude': cities.map((c) => c.longitude.toStringAsFixed(3)).join(','),
      'current': 'temperature_2m,is_day,weather_code',
      'daily': 'temperature_2m_max,temperature_2m_min',
      'timezone': 'auto',
      'forecast_days': '1',
    });
    final decoded = await _getDecoded(uri);
    // Une seule ville : objet ; plusieurs : liste dans le même ordre.
    final list = decoded is List ? decoded : [decoded];
    if (list.length != cities.length) {
      throw const AppFailure(FailureKind.server, 'nombre de villes inattendu');
    }
    try {
      return [
        for (var i = 0; i < cities.length; i++)
          CityWeatherNow.fromOpenMeteo(cities[i], list[i] as Map<String, dynamic>),
      ];
    } catch (e) {
      throw AppFailure(FailureKind.server, 'Réponse inattendue : $e');
    }
  }

  Future<Map<String, dynamic>> _getJson(Uri uri) async {
    final decoded = await _getDecoded(uri);
    if (decoded is Map<String, dynamic>) return decoded;
    throw const AppFailure(FailureKind.server, 'JSON inattendu');
  }

  Future<Object?> _getDecoded(Uri uri) async {
    final http.Response res;
    try {
      res = await _http.get(uri).timeout(AppConstants.httpTimeout);
    } on TimeoutException {
      throw const AppFailure(FailureKind.noNetwork, 'délai dépassé');
    } on SocketException catch (e) {
      throw AppFailure(FailureKind.noNetwork, e.message);
    } on http.ClientException catch (e) {
      throw AppFailure(FailureKind.noNetwork, e.message);
    }
    if (res.statusCode != 200) {
      throw AppFailure(FailureKind.server, 'HTTP ${res.statusCode}');
    }
    try {
      return jsonDecode(utf8.decode(res.bodyBytes));
    } on FormatException {
      throw const AppFailure(FailureKind.server, 'JSON illisible');
    }
  }

  void close() => _http.close();
}
