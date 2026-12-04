import 'dart:math';

import '../core/constants.dart';
import '../core/french_dates.dart';
import '../data/models/settings.dart';
import '../data/models/weather.dart';
import 'phrases/cloudy_lines.dart';
import 'phrases/cold_lines.dart';
import 'phrases/night_lines.dart';
import 'phrases/rain_lines.dart';
import 'phrases/snow_lines.dart';
import 'phrases/storm_lines.dart';
import 'phrases/sunny_lines.dart';
import 'units.dart';
import 'weather_mapping.dart';

/// Bulletin mis en forme pour les widgets d'écran d'accueil (Android).
/// Les textes sont prêts à afficher : le code natif ne fait que les poser.
abstract final class WidgetSnapshot {
  /// Les widgets n'ont la place que pour des répliques courtes.
  static const maxPhraseLength = 90;

  /// « sunCloud » → « sun_cloud » (noms des images wx_*.png des widgets).
  static String iconKey(WeatherIconType type) =>
      type.name.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');

  /// Type de réplique, comme dans TobooPhrases (froid sec sous 5 °C).
  static String kindKey(WeatherLook look, double celsius) {
    final calm = look.kind == WeatherKind.sunny || look.kind == WeatherKind.cloudy;
    if (calm && celsius <= AppConstants.shiverThreshold) return 'cold';
    return look.kind.name;
  }

  /// Répliques courtes par type, envoyées une fois aux widgets pour que le
  /// rafraîchissement en arrière-plan puisse aussi faire parler Toboo.
  static Map<String, List<String>> shortPhrases() {
    List<String> short(List<String> lines) => [for (final l in lines) if (l.length <= maxPhraseLength) l];
    return {
      'sunny': short(sunnyLines),
      'cloudy': short(cloudyLines),
      'rain': short(rainLines),
      'snow': short(snowLines),
      'storm': short(stormLines),
      'night': short(nightLines),
      'cold': short(coldLines),
    };
  }

  static Map<String, Object?> build(WeatherReport r, TempUnit unit, {Random? random}) {
    final c = r.current;
    final look = WeatherMapping.of(c.weatherCode, isDay: c.isDay, temperature: c.temperature);
    final today = r.today;
    final phrases = shortPhrases()[kindKey(look, c.temperature)] ?? const [];
    final nowHour = DateTime(c.time.year, c.time.month, c.time.day, c.time.hour);
    final next = r.hours.where((h) => !h.time.isBefore(nowHour)).take(6).toList();
    String t(double v) => Units.temp(v, unit);
    return {
      'city': r.city.name,
      'temp': t(c.temperature),
      'label': look.label,
      'icon': iconKey(look.icon),
      'night': !c.isDay,
      'min': today == null ? '' : t(today.tempMin),
      'max': today == null ? '' : t(today.tempMax),
      'date': FrenchDates.longDate(c.time),
      'updated': FrenchDates.time(r.fetchedAt),
      'phrase': phrases.isEmpty ? '' : phrases[(random ?? Random()).nextInt(phrases.length)],
      'hours': [
        for (var i = 0; i < next.length; i++)
          {
            't': i == 0 ? 'MAINT.' : '${next[i].time.hour}H',
            'icon': iconKey(WeatherMapping.of(next[i].weatherCode, isDay: next[i].isDay).icon),
            'temp': t(next[i].temperature),
          },
      ],
      'days': [
        for (final d in r.days.skip(1).take(5))
          {
            'd': FrenchDates.shortDay(d.date).toUpperCase(),
            'icon': iconKey(WeatherMapping.of(d.weatherCode).icon),
            'max': t(d.tempMax),
            'min': t(d.tempMin),
          },
      ],
      // pour le rafraîchissement horaire fait par Android
      'lat': r.city.latitude,
      'lon': r.city.longitude,
      'unit': unit.name,
    };
  }
}
