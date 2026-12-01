import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import 'models/city.dart';
import 'models/settings.dart';
import 'models/weather.dart';

/// Stockage local : dernière météo (mode hors ligne), historique, réglages.
class LocalStore {
  LocalStore(this._prefs);

  final SharedPreferences _prefs;

  static const _kReport = 'last_report';
  static const _kHistory = 'city_history';
  static const _kSettings = 'settings';
  static const _kCity = 'selected_city';

  WeatherReport? loadReport() => _read(_kReport, WeatherReport.fromJson);

  Future<void> saveReport(WeatherReport report) => _prefs.setString(_kReport, jsonEncode(report.toJson()));

  City? loadSelectedCity() => _read(_kCity, City.fromJson);

  Future<void> saveSelectedCity(City city) => _prefs.setString(_kCity, jsonEncode(city.toJson()));

  AppSettings loadSettings() => _read(_kSettings, AppSettings.fromJson) ?? const AppSettings();

  Future<void> saveSettings(AppSettings s) => _prefs.setString(_kSettings, jsonEncode(s.toJson()));

  List<City> loadHistory() {
    final raw = _prefs.getStringList(_kHistory) ?? const [];
    final cities = <City>[];
    for (final item in raw) {
      try {
        cities.add(City.fromJson(jsonDecode(item) as Map<String, dynamic>));
      } catch (_) {
        // entrée corrompue : ignorée
      }
    }
    return cities;
  }

  /// Ajoute une ville en tête de l'historique (sans doublon).
  Future<List<City>> pushHistory(City city) async {
    final list = [city, ...loadHistory().where((c) => !c.sameAs(city))].take(AppConstants.historySize).toList();
    await _prefs.setStringList(_kHistory, [for (final c in list) jsonEncode(c.toJson())]);
    return list;
  }

  Future<void> clearHistory() => _prefs.remove(_kHistory);

  T? _read<T>(String key, T Function(Map<String, dynamic>) parse) {
    final raw = _prefs.getString(key);
    if (raw == null) return null;
    try {
      return parse(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }
}
