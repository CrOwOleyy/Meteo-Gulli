import 'city.dart';

/// Conditions actuelles (températures toujours stockées en °C, vent en km/h).
class CurrentWeather {
  const CurrentWeather({
    required this.time,
    required this.temperature,
    required this.apparentTemperature,
    required this.weatherCode,
    required this.isDay,
    required this.windSpeed,
  });

  final DateTime time;
  final double temperature;
  final double apparentTemperature;
  final int weatherCode;
  final bool isDay;
  final double windSpeed;

  factory CurrentWeather.fromJson(Map<String, dynamic> j) => CurrentWeather(
        time: DateTime.parse(j['time'] as String),
        temperature: _num(j['temperature_2m']),
        apparentTemperature: _num(j['apparent_temperature'] ?? j['temperature_2m']),
        weatherCode: (j['weather_code'] as num?)?.toInt() ?? 0,
        isDay: ((j['is_day'] as num?) ?? 1) == 1,
        windSpeed: _num(j['wind_speed_10m']),
      );

  Map<String, dynamic> toJson() => {
        'time': time.toIso8601String(),
        'temperature_2m': temperature,
        'apparent_temperature': apparentTemperature,
        'weather_code': weatherCode,
        'is_day': isDay ? 1 : 0,
        'wind_speed_10m': windSpeed,
      };
}

/// Prévision d'une journée.
class DailyForecast {
  const DailyForecast({
    required this.date,
    required this.weatherCode,
    required this.tempMax,
    required this.tempMin,
    required this.precipitationProbability,
    required this.windSpeedMax,
  });

  final DateTime date;
  final int weatherCode;
  final double tempMax;
  final double tempMin;
  final int? precipitationProbability;
  final double windSpeedMax;

  double get tempMean => (tempMax + tempMin) / 2;

  Map<String, dynamic> toJson() => {
        'date': date.toIso8601String(),
        'code': weatherCode,
        'max': tempMax,
        'min': tempMin,
        'rain': precipitationProbability,
        'wind': windSpeedMax,
      };

  factory DailyForecast.fromJson(Map<String, dynamic> j) => DailyForecast(
        date: DateTime.parse(j['date'] as String),
        weatherCode: (j['code'] as num).toInt(),
        tempMax: _num(j['max']),
        tempMin: _num(j['min']),
        precipitationProbability: (j['rain'] as num?)?.toInt(),
        windSpeedMax: _num(j['wind']),
      );
}

/// Bulletin complet pour une ville.
class WeatherReport {
  const WeatherReport({
    required this.city,
    required this.current,
    required this.days,
    required this.fetchedAt,
  });

  final City city;
  final CurrentWeather current;
  final List<DailyForecast> days;
  final DateTime fetchedAt;

  /// Identifiant d'un bulletin : sert à ne jamais le présenter deux fois.
  String get key => '${city.latitude},${city.longitude},${fetchedAt.millisecondsSinceEpoch}';

  DailyForecast? get today => days.isEmpty ? null : days.first;

  /// Probabilité de pluie du jour (Open-Meteo : maximum journalier).
  int? get rainChanceToday => today?.precipitationProbability;

  /// Lit la réponse brute de l'endpoint forecast d'Open-Meteo.
  factory WeatherReport.fromOpenMeteo(City city, Map<String, dynamic> json, DateTime fetchedAt) {
    final current = CurrentWeather.fromJson(json['current'] as Map<String, dynamic>);
    final daily = json['daily'] as Map<String, dynamic>;
    final times = (daily['time'] as List).cast<String>();
    List<dynamic> col(String name) => (daily[name] as List?) ?? List<dynamic>.filled(times.length, null);
    final codes = col('weather_code');
    final maxs = col('temperature_2m_max');
    final mins = col('temperature_2m_min');
    final rains = col('precipitation_probability_max');
    final winds = col('wind_speed_10m_max');
    final days = <DailyForecast>[
      for (var i = 0; i < times.length; i++)
        if (maxs[i] != null && mins[i] != null)
          DailyForecast(
            date: DateTime.parse(times[i]),
            weatherCode: (codes[i] as num?)?.toInt() ?? 0,
            tempMax: _num(maxs[i]),
            tempMin: _num(mins[i]),
            precipitationProbability: (rains[i] as num?)?.toInt(),
            windSpeedMax: _num(winds[i]),
          ),
    ];
    return WeatherReport(city: city, current: current, days: days, fetchedAt: fetchedAt);
  }

  factory WeatherReport.fromJson(Map<String, dynamic> j) => WeatherReport(
        city: City.fromJson(j['city'] as Map<String, dynamic>),
        current: CurrentWeather.fromJson(j['current'] as Map<String, dynamic>),
        days: [
          for (final d in (j['days'] as List).cast<Map<String, dynamic>>()) DailyForecast.fromJson(d),
        ],
        fetchedAt: DateTime.parse(j['fetchedAt'] as String),
      );

  Map<String, dynamic> toJson() => {
        'city': city.toJson(),
        'current': current.toJson(),
        'days': [for (final d in days) d.toJson()],
        'fetchedAt': fetchedAt.toIso8601String(),
      };
}

double _num(Object? v) => (v as num?)?.toDouble() ?? 0;
