import '../../core/france_geo.dart';

/// Météo du moment d'une ville de la carte de France.
class CityWeatherNow {
  const CityWeatherNow({
    required this.city,
    required this.temperature,
    required this.weatherCode,
    required this.isDay,
    required this.tempMax,
    required this.tempMin,
  });

  final MapCity city;
  final double temperature;
  final int weatherCode;
  final bool isDay;
  final double tempMax;
  final double tempMin;

  factory CityWeatherNow.fromOpenMeteo(MapCity city, Map<String, dynamic> json) {
    final current = json['current'] as Map<String, dynamic>;
    final daily = json['daily'] as Map<String, dynamic>? ?? const {};
    double first(String key, double fallback) {
      final list = daily[key];
      return list is List && list.isNotEmpty && list.first is num ? (list.first as num).toDouble() : fallback;
    }

    final temp = (current['temperature_2m'] as num?)?.toDouble() ?? 0;
    return CityWeatherNow(
      city: city,
      temperature: temp,
      weatherCode: (current['weather_code'] as num?)?.toInt() ?? 0,
      isDay: ((current['is_day'] as num?) ?? 1) == 1,
      tempMax: first('temperature_2m_max', temp),
      tempMin: first('temperature_2m_min', temp),
    );
  }
}
